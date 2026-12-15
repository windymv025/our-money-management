package com.ourmoney.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/** The store the app writes and the widget reads (Story 12.4). The widget never writes the ledger. */
object QuickRecordStore {
    private const val PREFS = "quick_record_widget"
    private const val KEY = "data"

    fun read(context: Context): JSONObject? {
        val source = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null)
        if (source.isNullOrEmpty()) return null
        return try {
            JSONObject(source)
        } catch (e: Exception) {
            null
        }
    }

    fun write(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY, json).apply()
    }

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().remove(KEY).apply()
    }
}

internal class Palette(
    val primary: Int,
    val onPrimary: Int,
    val outline: Int,
    val surface: Int,
    val onSurface: Int,
) {
    companion object {
        fun from(json: JSONObject?): Palette? {
            if (json == null) return null
            return try {
                Palette(
                    json.getLong("primary").toInt(),
                    json.getLong("on_primary").toInt(),
                    json.getLong("outline").toInt(),
                    json.getLong("surface").toInt(),
                    json.getLong("on_surface").toInt(),
                )
            } catch (e: Exception) {
                null
            }
        }
    }
}

/**
 * The quick-record widget (Story 12.4): 4x1 with the Chi, Thu and Chuyen khoan buttons, 4x2 with up to
 * four Mau under them. It only reads the store and opens [MainActivity] with a location; the colours
 * come from the store (the colour theme the user chose), none is fixed here.
 */
class QuickRecordWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) update(context, manager, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        newOptions: Bundle,
    ) {
        update(context, manager, id)
    }

    companion object {
        const val EXTRA_LOCATION = "com.ourmoney.app.QUICK_RECORD_LOCATION"
        private const val MIN_HEIGHT_FOR_TEMPLATES_DP = 100

        private val mainButtons = listOf(
            Triple("btn_expense", "expense", true),
            Triple("btn_income", "income", false),
            Triple("btn_transfer", "transfer", false),
        )

        /** Draws every widget again, after the app wrote or cleared the store. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, QuickRecordWidgetProvider::class.java),
            )
            for (id in ids) update(context, manager, id)
        }

        private fun update(context: Context, manager: AppWidgetManager, id: Int) {
            val views = try {
                build(context, manager, id)
            } catch (e: Exception) {
                messageViews(context, null, null, null)
            }
            manager.updateAppWidget(id, views)
        }

        /** The alpha (0-255) of the widget background from the stored percent; opaque without one. */
        private fun backgroundAlpha(data: JSONObject?): Int {
            val percent = data?.optInt("opacity", 100) ?: 100
            return Math.round(percent.coerceIn(0, 100) * 255 / 100f)
        }

        private fun idOf(context: Context, name: String): Int =
            context.resources.getIdentifier(name, "id", context.packageName)

        private fun open(context: Context, code: Int, location: String?): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                if (location != null) putExtra(EXTRA_LOCATION, location)
            }
            return PendingIntent.getActivity(
                context,
                code,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun isNight(context: Context): Boolean =
            (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES

        // With no store the widget has no theme colours; a neutral background keeps the name readable.
        private fun neutralSurface(context: Context): Int =
            if (isNight(context)) 0xFF1F1F1F.toInt() else 0xFFF5F5F5.toInt()

        private fun neutralOnSurface(context: Context): Int =
            if (isNight(context)) 0xFFEDEDED.toInt() else 0xFF1A1A1A.toInt()

        /** The app name alone (no store, a broken store) or with a note such as "Chi xem". Tapping opens the app. */
        private fun messageViews(
            context: Context,
            palette: Palette?,
            appName: String?,
            note: String?,
            alpha: Int = 255,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_record)
            val name = appName ?: context.getString(R.string.app_name)
            views.setViewVisibility(R.id.widget_message, View.VISIBLE)
            views.setViewVisibility(R.id.row_main, View.GONE)
            views.setViewVisibility(R.id.row_templates, View.GONE)
            views.setTextViewText(
                R.id.widget_message,
                if (note.isNullOrEmpty()) name else name + "\n" + note,
            )
            views.setInt(
                R.id.widget_background,
                "setColorFilter",
                palette?.surface ?: neutralSurface(context),
            )
            views.setInt(R.id.widget_background, "setImageAlpha", alpha)
            views.setTextColor(R.id.widget_message, palette?.onSurface ?: neutralOnSurface(context))
            views.setOnClickPendingIntent(R.id.widget_root, open(context, 0, null))
            return views
        }

        private fun build(context: Context, manager: AppWidgetManager, id: Int): RemoteViews {
            val data = QuickRecordStore.read(context)
                ?: return messageViews(context, null, null, null)
            val appName = data.optString("app_name").ifEmpty { null }
            val palette = Palette.from(
                data.optJSONObject(if (isNight(context)) "dark" else "light"),
            ) ?: return messageViews(context, null, appName, null, backgroundAlpha(data))
            if (!data.optBoolean("can_record", false)) {
                return messageViews(
                    context,
                    palette,
                    appName,
                    data.optString("view_only"),
                    backgroundAlpha(data),
                )
            }
            val views = RemoteViews(context.packageName, R.layout.widget_quick_record)
            views.setViewVisibility(R.id.widget_message, View.GONE)
            views.setViewVisibility(R.id.row_main, View.VISIBLE)
            views.setInt(R.id.widget_background, "setColorFilter", palette.surface)
            views.setInt(R.id.widget_background, "setImageAlpha", backgroundAlpha(data))
            var code = 1
            for ((name, key, primary) in mainButtons) {
                bindButton(context, views, name, data.optJSONObject(key), palette, primary, code++)
            }
            val templates = data.optJSONArray("templates")
            val height = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val count = templates?.length() ?: 0
            val showTemplates = count > 0 && height >= MIN_HEIGHT_FOR_TEMPLATES_DP
            views.setViewVisibility(R.id.row_templates, if (showTemplates) View.VISIBLE else View.GONE)
            for (i in 0 until 4) {
                val name = "btn_template_$i"
                val template = if (showTemplates && i < count) templates?.optJSONObject(i) else null
                bindButton(context, views, name, template, palette, false, 10 + i)
            }
            return views
        }

        /** [primary] at 10% over [surface], opaque. */
        private fun tonal(primary: Int, surface: Int): Int {
            val share = 0.10f
            fun mix(shift: Int): Int {
                val a = (primary shr shift) and 0xFF
                val b = (surface shr shift) and 0xFF
                return (a * share + b * (1 - share)).toInt().coerceIn(0, 255)
            }
            return (0xFF shl 24) or (mix(16) shl 16) or (mix(8) shl 8) or mix(0)
        }

        private fun bindButton(
            context: Context,
            views: RemoteViews,
            name: String,
            button: JSONObject?,
            palette: Palette,
            primary: Boolean,
            code: Int,
        ) {
            val root = idOf(context, name)
            val location = button?.optString("location").orEmpty()
            if (button == null || location.isEmpty()) {
                views.setViewVisibility(root, View.INVISIBLE)
                return
            }
            views.setViewVisibility(root, View.VISIBLE)
            val outer = idOf(context, name + "_outer")
            val inner = idOf(context, name + "_inner")
            val text = idOf(context, name + "_text")
            // The expense button is filled with primary; the others are tonal
            // (primary at 10% over the surface, no border).
            val fill = if (primary) palette.primary else tonal(palette.primary, palette.surface)
            views.setInt(outer, "setColorFilter", fill)
            views.setInt(inner, "setColorFilter", fill)
            views.setTextColor(text, if (primary) palette.onPrimary else palette.primary)
            views.setTextViewText(text, button.optString("text"))
            views.setContentDescription(root, button.optString("description"))
            views.setOnClickPendingIntent(root, open(context, code, location))
        }
    }
}

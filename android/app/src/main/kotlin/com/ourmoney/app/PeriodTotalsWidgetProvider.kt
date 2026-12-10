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

/** The store the app writes and the Period totals widget reads (Story 12.5). The widget never writes the ledger. */
object PeriodTotalsStore {
    private const val PREFS = "period_totals_widget"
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

/**
 * The Period totals widget (Story 12.5): the Period line and Thu, Chi, Con lai of the current Period, as
 * the app wrote them. With the app lock on the store holds no figures and the widget shows only the
 * "unlock to view" note. It only reads the store and opens [MainActivity] at Home; the colours come from
 * the store.
 */
class PeriodTotalsWidgetProvider : AppWidgetProvider() {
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
        private const val HOME = "/home"

        // Under this width (a 2x1 cell) three columns cut the amounts, so the figures stack on
        // single lines and the Period line is left out.
        private const val MIN_WIDTH_FOR_COLUMNS_DP = 180

        /** Draws every widget again, after the app wrote or cleared the store. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, PeriodTotalsWidgetProvider::class.java),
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

        private fun openHome(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(QuickRecordWidgetProvider.EXTRA_LOCATION, HOME)
            }
            return PendingIntent.getActivity(
                context,
                100,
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

        /** The app name alone (no store, a broken store) or with a note (the app lock is on). */
        private fun messageViews(
            context: Context,
            palette: Palette?,
            appName: String?,
            note: String?,
            alpha: Int = 255,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_period_totals)
            val name = appName ?: context.getString(R.string.app_name)
            views.setViewVisibility(R.id.totals_message, View.VISIBLE)
            views.setViewVisibility(R.id.totals_content, View.GONE)
            views.setTextViewText(
                R.id.totals_message,
                if (note.isNullOrEmpty()) name else name + "\n" + note,
            )
            views.setInt(
                R.id.totals_background,
                "setColorFilter",
                palette?.surface ?: neutralSurface(context),
            )
            views.setInt(R.id.totals_background, "setImageAlpha", alpha)
            views.setTextColor(R.id.totals_message, palette?.onSurface ?: neutralOnSurface(context))
            views.setOnClickPendingIntent(R.id.totals_root, openHome(context))
            return views
        }

        private fun build(context: Context, manager: AppWidgetManager, id: Int): RemoteViews {
            val data = PeriodTotalsStore.read(context)
                ?: return messageViews(context, null, null, null)
            val appName = data.optString("app_name").ifEmpty { null }
            val palette = Palette.from(
                data.optJSONObject(if (isNight(context)) "dark" else "light"),
            ) ?: return messageViews(context, null, appName, null, backgroundAlpha(data))
            val alpha = backgroundAlpha(data)
            val figures = data.optJSONObject("figures")
                ?: return messageViews(context, palette, appName, data.optString("note"), alpha)
            if (!figures.has("income") || !figures.has("expense") || !figures.has("remaining")) {
                return messageViews(context, palette, appName, null, alpha)
            }
            val views = RemoteViews(context.packageName, R.layout.widget_period_totals)
            views.setViewVisibility(R.id.totals_message, View.GONE)
            views.setViewVisibility(R.id.totals_content, View.VISIBLE)
            views.setInt(R.id.totals_background, "setColorFilter", palette.surface)
            views.setInt(R.id.totals_background, "setImageAlpha", alpha)
            val width = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val narrow = width in 1 until MIN_WIDTH_FOR_COLUMNS_DP
            val income = data.optString("income_label") + "  " + figures.optString("income")
            val expense = data.optString("expense_label") + "  " + figures.optString("expense")
            val remaining = data.optString("remaining_label") + "  " + figures.optString("remaining")
            views.setViewVisibility(R.id.totals_period, if (narrow) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.totals_wide, if (narrow) View.GONE else View.VISIBLE)
            val narrowViews = intArrayOf(
                R.id.totals_narrow_income,
                R.id.totals_narrow_expense,
                R.id.totals_narrow_remaining,
            )
            for (view in narrowViews) {
                views.setViewVisibility(view, if (narrow) View.VISIBLE else View.GONE)
                views.setTextColor(view, palette.onSurface)
            }
            views.setTextColor(R.id.totals_narrow_remaining, palette.primary)
            views.setTextViewText(R.id.totals_narrow_income, income)
            views.setTextViewText(R.id.totals_narrow_expense, expense)
            views.setTextViewText(R.id.totals_narrow_remaining, remaining)
            views.setTextViewText(R.id.totals_period, data.optString("period"))
            views.setTextViewText(R.id.totals_income_label, data.optString("income_label"))
            views.setTextViewText(R.id.totals_expense_label, data.optString("expense_label"))
            views.setTextViewText(R.id.totals_remaining_label, data.optString("remaining_label"))
            views.setTextViewText(R.id.totals_income, figures.optString("income"))
            views.setTextViewText(R.id.totals_expense, figures.optString("expense"))
            views.setTextViewText(R.id.totals_remaining, figures.optString("remaining"))
            // No income or expense colours: everything is on-surface, what remains is primary.
            val onSurface = intArrayOf(
                R.id.totals_period,
                R.id.totals_income_label,
                R.id.totals_expense_label,
                R.id.totals_remaining_label,
                R.id.totals_income,
                R.id.totals_expense,
            )
            for (view in onSurface) views.setTextColor(view, palette.onSurface)
            views.setTextColor(R.id.totals_remaining, palette.primary)
            views.setContentDescription(R.id.totals_content, data.optString("description"))
            views.setOnClickPendingIntent(R.id.totals_root, openHome(context))
            return views
        }
    }
}

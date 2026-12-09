package com.ourmoney.app

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import org.json.JSONObject

/**
 * The words and the flag of the Quick Settings tile "Ghi Chi" (Story 12.7), kept in
 * `SharedPreferences` `quick_tile`. The app writes them; this side only reads them. They hold no
 * ledger data: a label, the "Chỉ xem" line, whether the user may record, and one location.
 */
object QuickTileStore {
    private const val PREFS = "quick_tile"
    private const val KEY_DATA = "data"

    fun write(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY_DATA, json).apply()
        refresh(context)
    }

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply()
        refresh(context)
    }

    fun read(context: Context): JSONObject? {
        val source = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_DATA, null) ?: return null
        return try {
            JSONObject(source)
        } catch (e: Exception) {
            null
        }
    }

    /** Asks the system to draw a listening tile again. */
    private fun refresh(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return
        try {
            TileService.requestListeningState(
                context,
                ComponentName(context, QuickTileService::class.java),
            )
        } catch (e: Exception) {
            // No tile to redraw.
        }
    }
}

/**
 * The Quick Settings tile "Ghi Chi" (Story 12.7). A tap only opens [MainActivity] with a location
 * (AD-28), after the device is unlocked; nothing is written to the ledger here. The tile is an
 * action button: always inactive, never on. While the user cannot record (or nobody is signed in)
 * it shows "Chỉ xem", yet a tap still opens the app, where the router decides the screen.
 */
class QuickTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        render()
    }

    override fun onTileAdded() {
        super.onTileAdded()
        render()
    }

    private fun render() {
        val tile = qsTile ?: return
        val data = QuickTileStore.read(applicationContext)
        tile.label = data?.optString("label")?.takeIf { it.isNotEmpty() }
            ?: getString(R.string.quick_tile_label)
        val canRecord = data?.optBoolean("can_record", false) ?: false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = if (canRecord) {
                null
            } else {
                data?.optString("view_only")?.takeIf { it.isNotEmpty() }
                    ?: getString(R.string.quick_tile_view_only)
            }
        }
        tile.icon = Icon.createWithResource(this, R.drawable.ic_tile_record)
        tile.state = Tile.STATE_INACTIVE
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        val location = QuickTileStore.read(applicationContext)?.optString("location")
            ?.takeIf { it.isNotEmpty() } ?: DEFAULT_LOCATION
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(QuickRecordWidgetProvider.EXTRA_LOCATION, location)
        }
        unlockAndRun {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startActivityAndCollapse(
                    PendingIntent.getActivity(
                        this,
                        // Apart from the widget's and the notification's request codes.
                        2000,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(intent)
            }
        }
    }

    private companion object {
        const val DEFAULT_LOCATION = "/transaction/new/expense?source=tile"
    }
}

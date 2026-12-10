package com.ourmoney.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import org.json.JSONObject

/**
 * The ongoing quick-record notification (Story 12.6). The app hands over the words and the three
 * locations; they are kept in `SharedPreferences` `quick_notification` with the on flag, so
 * [QuickNotificationBootReceiver] can post it again after a restart or an update without Dart.
 * It holds no ledger data, and a tap only opens [MainActivity] with a location (AD-28): nothing is
 * written to the ledger here.
 */
object QuickNotification {
    private const val PREFS = "quick_notification"
    private const val KEY_DATA = "data"
    private const val KEY_ENABLED = "enabled"
    private const val CHANNEL_ID = "quick_record"
    private const val NOTIFICATION_ID = 12006

    fun isEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_ENABLED, false)

    /** Keeps [json] and the on flag, then posts the notification. */
    fun show(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY_DATA, json).putBoolean(KEY_ENABLED, true).apply()
        post(context)
    }

    /** Removes the notification and empties the store. */
    fun cancel(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply()
        manager(context).cancel(NOTIFICATION_ID)
    }

    /** Whether the system lets the notification show: notifications on, and the channel not off. */
    fun isAllowedBySystem(context: Context): Boolean {
        val manager = manager(context)
        ensureChannel(context, manager)
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = manager.getNotificationChannel(CHANNEL_ID)
        return channel == null || channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    /** Opens the notification settings of the app, or of the channel when only it is off. */
    fun openSystemSettings(context: Context) {
        val manager = manager(context)
        val channelOff = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.areNotificationsEnabled() &&
            (manager.getNotificationChannel(CHANNEL_ID)?.importance
                == NotificationManager.IMPORTANCE_NONE)
        val intent = Intent(
            if (channelOff) Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS
            else Settings.ACTION_APP_NOTIFICATION_SETTINGS,
        ).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            if (channelOff) putExtra(Settings.EXTRA_CHANNEL_ID, CHANNEL_ID)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    /**
     * Posts the notification from the store when it is on and allowed; a missing or broken store
     * shows nothing.
     */
    fun post(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return
        val data = try {
            JSONObject(prefs.getString(KEY_DATA, null) ?: return)
        } catch (e: Exception) {
            return
        }
        try {
            val title = data.getString("title")
            val body = data.getString("body")
            val expense = data.getJSONObject("expense")
            val income = data.getJSONObject("income")
            val transfer = data.getJSONObject("transfer")
            val manager = manager(context)
            if (!isAllowedBySystem(context)) return
            val builder = newBuilder(context)
                .setSmallIcon(R.drawable.ic_stat_notification)
                .setContentTitle(title)
                .setContentText(body)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .setCategory(Notification.CATEGORY_SERVICE)
                .setContentIntent(open(context, 0, expense.getString("location")))
            val buttons = listOf(expense, income, transfer)
            for ((index, button) in buttons.withIndex()) {
                builder.addAction(
                    Notification.Action.Builder(
                        null,
                        button.getString("text"),
                        open(context, index + 1, button.getString("location")),
                    ).build(),
                )
            }
            manager.notify(NOTIFICATION_ID, builder.build())
        } catch (e: Exception) {
            // A broken store shows nothing.
        }
    }

    private fun manager(context: Context): NotificationManager =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    @Suppress("DEPRECATION")
    private fun newBuilder(context: Context): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }

    private fun ensureChannel(context: Context, manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.quick_notification_channel),
            NotificationManager.IMPORTANCE_LOW,
        )
        channel.setShowBadge(false)
        manager.createNotificationChannel(channel)
    }

    private fun open(context: Context, code: Int, location: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(QuickRecordWidgetProvider.EXTRA_LOCATION, location)
        }
        return PendingIntent.getActivity(
            context,
            // Apart from the widget's request codes.
            1000 + code,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

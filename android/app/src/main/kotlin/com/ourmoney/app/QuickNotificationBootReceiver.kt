package com.ourmoney.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Posts the quick-record notification again after a restart or an app update (Story 12.6), from the
 * store the app wrote, without starting Dart. A missing or broken store shows nothing.
 */
class QuickNotificationBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            -> try {
                QuickNotification.post(context)
            } catch (e: Exception) {
                // Nothing to show.
            }
        }
    }
}

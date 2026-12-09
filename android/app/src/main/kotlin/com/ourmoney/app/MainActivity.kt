package com.ourmoney.app

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity: the biometric prompt of local_auth needs a
// FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    private var quickRecordChannel: MethodChannel? = null

    // The widget (Story 12.4) starts the app with a location; while the app runs it arrives here.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val location = intent.getStringExtra(QuickRecordWidgetProvider.EXTRA_LOCATION)
        if (!location.isNullOrEmpty()) {
            intent.removeExtra(QuickRecordWidgetProvider.EXTRA_LOCATION)
            quickRecordChannel?.invokeMethod("onLocation", location)
        }
    }

    // The Quick Settings tile (Story 12.7): Android 13 and higher shows the system dialog; an
    // older Android answers "manual" and the app explains how to add the tile by hand.
    private fun requestAddTile(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success("manual")
            return
        }
        try {
            val manager = getSystemService(StatusBarManager::class.java)
            manager.requestAddTileService(
                ComponentName(this, QuickTileService::class.java),
                getString(R.string.quick_tile_label),
                Icon.createWithResource(this, R.drawable.ic_tile_record),
                mainExecutor,
            ) { code ->
                result.success(
                    when (code) {
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "added"
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "already_added"
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> "declined"
                        else -> "failed"
                    },
                )
            }
        } catch (e: Exception) {
            result.success("failed")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The quick-record widget: the app writes its store here, and takes the location that
        // started it. The native side never writes the ledger.
        val quickRecord = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.ourmoney.app/quick_record",
        )
        quickRecordChannel = quickRecord
        quickRecord.setMethodCallHandler { call, result ->
            when (call.method) {
                "write" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_arguments", "A JSON string is expected", null)
                    } else {
                        QuickRecordStore.write(applicationContext, json)
                        QuickRecordWidgetProvider.refreshAll(applicationContext)
                        result.success(null)
                    }
                }
                "writePeriodTotals" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_arguments", "A JSON string is expected", null)
                    } else {
                        PeriodTotalsStore.write(applicationContext, json)
                        PeriodTotalsWidgetProvider.refreshAll(applicationContext)
                        result.success(null)
                    }
                }
                "writeTile" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_arguments", "A JSON string is expected", null)
                    } else {
                        QuickTileStore.write(applicationContext, json)
                        result.success(null)
                    }
                }
                "requestAddTile" -> requestAddTile(result)
                "clear" -> {
                    QuickTileStore.clear(applicationContext)
                    QuickRecordStore.clear(applicationContext)
                    QuickRecordWidgetProvider.refreshAll(applicationContext)
                    PeriodTotalsStore.clear(applicationContext)
                    PeriodTotalsWidgetProvider.refreshAll(applicationContext)
                    result.success(null)
                }
                "takeLaunchLocation" -> {
                    val fromHistory =
                        (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
                    val location = intent.getStringExtra(QuickRecordWidgetProvider.EXTRA_LOCATION)
                    intent.removeExtra(QuickRecordWidgetProvider.EXTRA_LOCATION)
                    result.success(if (fromHistory) null else location)
                }
                else -> result.notImplemented()
            }
        }
        // The ongoing quick-record notification (Story 12.6): the app hands over its words, and the
        // native side posts it. A tap arrives through the quick-record channel above.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.ourmoney.app/quick_notification",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_arguments", "A JSON string is expected", null)
                    } else {
                        QuickNotification.show(applicationContext, json)
                        result.success(null)
                    }
                }
                "cancel" -> {
                    QuickNotification.cancel(applicationContext)
                    result.success(null)
                }
                "isEnabled" -> result.success(QuickNotification.isEnabled(applicationContext))
                "isAllowedBySystem" ->
                    result.success(QuickNotification.isAllowedBySystem(applicationContext))
                "openSystemSettings" -> {
                    try {
                        QuickNotification.openSystemSettings(this)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("no_settings", "The settings screen cannot open", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        // FLAG_SECURE while the app lock is on (AD-15): no content in the
        // recent apps screen or screenshots.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.ourmoney.app/secure_window",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}

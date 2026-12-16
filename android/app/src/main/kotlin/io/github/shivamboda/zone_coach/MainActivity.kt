package io.github.shivamboda.zone_coach

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingNotification: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Android 13+ needs permission to *show* the "recording your run"
        // notification. Recording works either way; this just makes it visible.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zone_coach/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestNotificationPermission" -> askForNotifications(result)
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Replies only once the user has answered. Android allows one permission
     * request at a time and cancels a second one made while the first is
     * still open, so the caller must be able to wait for this.
     */
    private fun askForNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(null)
            return
        }
        pendingNotification?.success(null)
        pendingNotification = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            NOTIFICATION_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        // Plugins (location, Bluetooth) get their own results through super.
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_REQUEST) {
            pendingNotification?.success(null)
            pendingNotification = null
        }
    }

    private companion object {
        const val NOTIFICATION_REQUEST = 41
    }
}

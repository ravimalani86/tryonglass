package com.tryonglass.try_on_glass

import android.Manifest
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingPermission: MethodChannel.Result? = null
    private var pendingAt = 0L
    private var pendingWeek = 1

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WeeklyNotifications.createChannel(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "try_on_glass/weekly_notifications")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(WeeklyNotifications.enabled(this) && WeeklyNotifications.allowed(this))
                    "disable" -> { WeeklyNotifications.disable(this); result.success(false) }
                    "sync", "enable" -> {
                        val at = call.argument<Number>("nextAt")?.toLong() ?: 0L
                        val week = call.argument<Int>("nextWeek") ?: 1
                        if (at <= System.currentTimeMillis()) {
                            result.error("invalid_schedule", "Invalid weekly date", null)
                        } else if (call.method == "sync" && !WeeklyNotifications.enabled(this)) {
                            result.success(false)
                        } else if (WeeklyNotifications.allowed(this)) {
                            result.success(WeeklyNotifications.set(this, at, week))
                        } else if (call.method == "enable" && Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                            if (pendingPermission != null) result.error("busy", "Permission request already active", null)
                            else {
                                pendingPermission = result; pendingAt = at; pendingWeek = week
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7303)
                            }
                        } else {
                            WeeklyNotifications.disable(this)
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7303) {
            val result = pendingPermission ?: return
            pendingPermission = null
            result.success(WeeklyNotifications.set(this, pendingAt, pendingWeek))
        }
    }
}

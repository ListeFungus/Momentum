package com.example.momentum

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var calendar: DeviceCalendarChannel? = null
    private var permissionResult: ((Boolean) -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        calendar = DeviceCalendarChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "momentum/reminders")
            .setMethodCallHandler { call, result ->
                val scope = call.argument<String>("scope")
                if (scope == null) {
                    result.error("invalid-scope", null, null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "activate" -> {
                        ReminderReceiver.activate(this, scope)
                        result.success(null)
                    }
                    "scheduled" -> result.success(ReminderReceiver.entries(this, scope))
                    "cancel" -> {
                        call.argument<List<String>>("entries").orEmpty().forEach { entry ->
                            ReminderReceiver.cancel(this, scope, entry)
                        }
                        result.success(null)
                    }
                    "forget" -> {
                        ReminderReceiver.entries(this, scope).forEach { entry ->
                            ReminderReceiver.cancel(this, scope, entry)
                        }
                        result.success(null)
                    }
                    "schedule" -> {
                        val entry = call.argument<String>("entry")
                        val whenAt = call.argument<Number>("whenAt")?.toLong()
                        if (entry == null || whenAt == null || whenAt <= System.currentTimeMillis()) {
                            result.error("invalid-date", null, null)
                        } else {
                            allowNotifications { allowed ->
                                if (allowed) ReminderReceiver.schedule(this, scope, entry, whenAt)
                                result.success(allowed)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        calendar?.close()
        calendar = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun allowNotifications(done: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            done(true)
        } else if (permissionResult == null) {
            permissionResult = done
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 81)
        } else {
            done(false)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == DeviceCalendarChannel.REQUEST) calendar?.onPermission()
        if (requestCode == 81) {
            val callback = permissionResult
            permissionResult = null
            callback?.invoke(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        }
    }
}

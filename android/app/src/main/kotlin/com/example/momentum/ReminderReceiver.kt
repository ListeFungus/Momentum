package com.example.momentum

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val active = settings(context).getString("active", null) ?: return
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            restore(context, active)
            return
        }
        val scope = intent.data?.pathSegments?.getOrNull(0) ?: return
        val entry = intent.data?.pathSegments?.getOrNull(1) ?: return
        val planned = jobs(context, scope).getLong(entry, 0)
        if (scope != active || planned == 0L || planned > System.currentTimeMillis()) return
        jobs(context, scope).edit().remove(entry).apply()
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val channel = "personal-reminders"
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(channel, "Erinnerungen", NotificationManager.IMPORTANCE_DEFAULT)
            )
            Notification.Builder(context, channel)
        } else {
            Notification.Builder(context)
        }
        val open = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE
        )
        manager.notify("$scope/$entry", 1, builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle("Momentum")
            .setContentText("Du hast eine Erinnerung.")
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build())
    }

    companion object {
        private fun settings(context: Context) =
            context.getSharedPreferences("momentum.reminders", Context.MODE_PRIVATE)

        private fun jobs(context: Context, scope: String) =
            context.getSharedPreferences("momentum.reminders.$scope", Context.MODE_PRIVATE)

        fun entries(context: Context, scope: String) = jobs(context, scope).all.keys.toList()

        private fun alarm(context: Context, scope: String, entry: String): PendingIntent {
            val address = Uri.Builder().scheme("momentum-reminder")
                .authority(context.packageName).appendPath(scope).appendPath(entry).build()
            return PendingIntent.getBroadcast(
                context, 0, Intent(context, ReminderReceiver::class.java).setData(address),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun restore(context: Context, scope: String) {
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            val now = System.currentTimeMillis()
            for ((entry, millis) in jobs(context, scope).all) {
                if (millis is Long && millis > now) {
                    alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, alarm(context, scope, entry))
                } else {
                    jobs(context, scope).edit().remove(entry).apply()
                }
            }
        }

        fun activate(context: Context, scope: String) {
            val prefs = settings(context)
            val previous = prefs.getString("active", null)
            if (previous != null && previous != scope) {
                val alarms = context.getSystemService(AlarmManager::class.java)
                entries(context, previous).forEach { entry -> alarms?.cancel(alarm(context, previous, entry)) }
                context.getSystemService(NotificationManager::class.java)?.cancelAll()
            }
            prefs.edit().putString("active", scope).apply()
            restore(context, scope)
        }

        fun schedule(context: Context, scope: String, entry: String, millis: Long) {
            jobs(context, scope).edit().putLong(entry, millis).apply()
            if (settings(context).getString("active", null) == scope) {
                context.getSystemService(AlarmManager::class.java)?.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP, millis, alarm(context, scope, entry)
                )
            }
        }

        fun cancel(context: Context, scope: String, entry: String) {
            jobs(context, scope).edit().remove(entry).apply()
            context.getSystemService(AlarmManager::class.java)?.cancel(alarm(context, scope, entry))
            context.getSystemService(NotificationManager::class.java)?.cancel("$scope/$entry", 1)
        }
    }
}

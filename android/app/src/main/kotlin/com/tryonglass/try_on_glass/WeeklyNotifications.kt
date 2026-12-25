package com.tryonglass.try_on_glass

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
import android.os.Build
import kotlin.math.max

/** Local, opt-in weekly alerts. No push service, network or exact-alarm permission. */
object WeeklyNotifications {
    const val CHANNEL = "weekly_collection"
    private const val PREFS = "weekly_notifications"
    private const val ACTION = "com.tryonglass.try_on_glass.WEEKLY_COLLECTION"
    private const val WEEK = 604800000L
    private const val REQUEST = 7301
    private const val NOTIFICATION_ID = 7302

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun manager(context: Context) = context.getSystemService(NotificationManager::class.java)
    fun enabled(context: Context) = prefs(context).getBoolean("enabled", false)

    fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            manager(context).createNotificationChannel(NotificationChannel(
                CHANNEL, "Weekly glasses collection", NotificationManager.IMPORTANCE_DEFAULT
            ).apply { description = "A reminder when your weekly collection changes" })
        }
    }

    fun allowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val nm = manager(context)
        if (!nm.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        return true
    }

    private fun alarmIntent(context: Context) = PendingIntent.getBroadcast(
        context, REQUEST, Intent(context, WeeklyNotificationReceiver::class.java).setAction(ACTION),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun disable(context: Context) {
        prefs(context).edit().putBoolean("enabled", false).apply()
        context.getSystemService(AlarmManager::class.java).cancel(alarmIntent(context))
        manager(context).cancel(NOTIFICATION_ID)
    }

    fun set(context: Context, nextAt: Long, nextWeek: Int): Boolean {
        createChannel(context)
        if (!allowed(context)) return false
        prefs(context).edit().putBoolean("enabled", true).putLong("nextAt", nextAt)
            .putInt("week", max(1, nextWeek)).apply()
        schedule(context)
        return true
    }

    fun schedule(context: Context) {
        if (!enabled(context) || !allowed(context)) return
        val p = prefs(context)
        var at = p.getLong("nextAt", 0L)
        var week = p.getInt("week", 1)
        if (at <= 0L) return
        val now = System.currentTimeMillis()
        // Skip expired events on reboot or device-clock changes, rather than spam.
        if (at <= now) {
            val skipped = (now - at) / WEEK + 1
            at += skipped * WEEK
            week += skipped.coerceAtMost(100000L).toInt()
            p.edit().putLong("nextAt", at).putInt("week", week).apply()
        }
        context.getSystemService(AlarmManager::class.java)
            .setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarmIntent(context))
    }

    fun onBroadcast(context: Context, intent: Intent) {
        if (!enabled(context)) return
        if (intent.action != ACTION) {
            schedule(context)
            return
        }
        val p = prefs(context)
        val at = p.getLong("nextAt", 0L)
        val now = System.currentTimeMillis()
        if (at <= 0 || now < at) { schedule(context); return }
        val elapsedWeeks = (now - at) / WEEK
        val week = p.getInt("week", 1) + elapsedWeeks.coerceAtMost(100000L).toInt()
        p.edit().putLong("nextAt", at + (elapsedWeeks + 1) * WEEK).putInt("week", week + 1).apply()
        if (allowed(context)) {
            createChannel(context)
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            launch.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            val tap = PendingIntent.getActivity(context, REQUEST + 1, launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            val title = if (week <= 8) "New glasses are here" else "Your weekly collection is ready"
            val body = if (week <= 8) "Two new frames are unlocked. Try your new look!"
                else "Explore this week's featured frames."
            try {
                manager(context).notify(NOTIFICATION_ID, builder
                    .setSmallIcon(R.drawable.ic_notification)
                    .setContentTitle(title).setContentText(body)
                    .setAutoCancel(true).setContentIntent(tap).build())
            } catch (_: SecurityException) { /* Permission may have changed. */ }
        }
        schedule(context)
    }
}

class WeeklyNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        WeeklyNotifications.onBroadcast(context, intent)
    }
}

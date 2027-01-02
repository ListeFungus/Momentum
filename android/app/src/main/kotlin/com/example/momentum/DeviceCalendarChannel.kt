package com.example.momentum

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.CalendarContract
import android.provider.CalendarContract.Calendars
import android.provider.CalendarContract.Instances
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar
import java.util.TimeZone
import java.util.concurrent.Executors

/** Read-only projection. No titles or other event details are stored or logged. */
class DeviceCalendarChannel(private val activity: Activity, messenger: BinaryMessenger) {
    companion object { const val REQUEST = 82 }
    private val worker = Executors.newSingleThreadExecutor()
    private var requested: MethodChannel.Result? = null
    private val channel = MethodChannel(messenger, "momentum/device-calendar")

    init { channel.setMethodCallHandler(::handle) }

    fun close() {
        channel.setMethodCallHandler(null)
        worker.shutdownNow()
        requested = null
    }

    private fun allowed() =
        activity.checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "calendars" -> when {
                    allowed() -> read(result, ::calendars)
                    requested != null -> result.error("busy", null, null)
                    else -> {
                        requested = result
                        activity.requestPermissions(arrayOf(Manifest.permission.READ_CALENDAR), REQUEST)
                    }
                }
                "events" -> read(result) { events(call) }
                "open" -> {
                    if (!allowed()) return result.error("denied", null, null)
                    val id = call.argument<String>("id")!!.toLong()
                    val allDay = call.argument<Boolean>("allDay") == true
                    val start = call.argument<Number>("start")!!.toLong()
                    val end = call.argument<Number>("end")!!.toLong()
                    val uri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, id)
                    activity.startActivity(Intent(Intent.ACTION_VIEW, uri).apply {
                        putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, if (allDay) midnight(start, false) else start)
                        putExtra(CalendarContract.EXTRA_EVENT_END_TIME, if (allDay) midnight(end, false) else end)
                    })
                    result.success(null)
                }
                "settings" -> {
                    activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:" + activity.packageName)))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            if (requested === result) requested = null
            result.error("unavailable", null, null)
        }
    }

    fun onPermission() {
        val result = requested ?: return
        requested = null
        read(result, ::calendars)
    }

    private fun read(result: MethodChannel.Result, query: () -> Any) {
        if (!allowed()) return result.error("denied", null, null)
        worker.execute {
            try {
                val rows = query()
                activity.runOnUiThread {
                    if (allowed()) result.success(rows) else result.error("denied", null, null)
                }
            } catch (_: SecurityException) {
                activity.runOnUiThread { result.error("denied", null, null) }
            } catch (_: Exception) {
                activity.runOnUiThread { result.error("unavailable", null, null) }
            }
        }
    }

    private fun calendars(): List<Map<String, Any>> {
        val rows = mutableListOf<Map<String, Any>>()
        activity.contentResolver.query(Calendars.CONTENT_URI, arrayOf(
            Calendars._ID, Calendars.CALENDAR_DISPLAY_NAME, Calendars.CALENDAR_COLOR
        ), null, null, Calendars.CALENDAR_DISPLAY_NAME + " ASC")?.use { cursor ->
            while (cursor.moveToNext()) {
                rows.add(mapOf(
                    "id" to cursor.getLong(0).toString(),
                    "name" to (cursor.getString(1) ?: "Kalender"),
                    "color" to cursor.getInt(2)
                ))
            }
        }
        return rows
    }

    private fun events(call: MethodCall): List<Map<String, Any>> {
        val selected = call.argument<List<String>>("ids").orEmpty().filter { it.toLongOrNull() != null }
        val start = call.argument<Number>("start")!!.toLong()
        val end = call.argument<Number>("end")!!.toLong()
        if (selected.isEmpty() || end <= start) return emptyList()
        val uri = Instances.CONTENT_URI.buildUpon()
        // All-day dates are UTC midnight, so request one day of padding.
        ContentUris.appendId(uri, start - 86400000L)
        ContentUris.appendId(uri, end + 86400000L)
        val rows = mutableListOf<Map<String, Any>>()
        val columns = arrayOf(Instances.EVENT_ID, Instances.CALENDAR_ID,
            Instances.CALENDAR_DISPLAY_NAME, Instances.CALENDAR_COLOR, Instances.TITLE,
            Instances.BEGIN, Instances.END, Instances.ALL_DAY)
        val selection = Instances.CALENDAR_ID + " IN (" + selected.joinToString(",") { "?" } +
            ") AND (" + Instances.STATUS + " IS NULL OR " + Instances.STATUS +
            " != " + CalendarContract.Events.STATUS_CANCELED + ")"
        activity.contentResolver.query(uri.build(), columns, selection, selected.toTypedArray(),
            Instances.BEGIN + " ASC")?.use { cursor ->
            while (cursor.moveToNext()) {
                val allDay = cursor.getInt(7) != 0
                val begin = if (allDay) midnight(cursor.getLong(5), true) else cursor.getLong(5)
                val stop = if (allDay) midnight(cursor.getLong(6), true) else cursor.getLong(6)
                if (begin >= end || (begin < start && stop <= start)) continue
                rows.add(mapOf(
                    "id" to cursor.getLong(0).toString(),
                    "calendarId" to cursor.getLong(1).toString(),
                    "calendarName" to (cursor.getString(2) ?: "Kalender"),
                    "color" to cursor.getInt(3),
                    "title" to (cursor.getString(4) ?: ""),
                    "start" to begin, "end" to stop, "allDay" to allDay
                ))
            }
        }
        return rows
    }

    private fun midnight(millis: Long, local: Boolean): Long {
        val utc = TimeZone.getTimeZone("UTC")
        val zone = TimeZone.getDefault()
        val source = Calendar.getInstance(if (local) utc else zone)
        source.timeInMillis = millis
        return Calendar.getInstance(if (local) zone else utc).apply {
            clear()
            set(source.get(Calendar.YEAR), source.get(Calendar.MONTH), source.get(Calendar.DAY_OF_MONTH))
        }.timeInMillis
    }
}

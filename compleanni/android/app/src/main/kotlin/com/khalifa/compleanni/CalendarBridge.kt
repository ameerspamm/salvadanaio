package com.khalifa.compleanni

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.os.Build
import android.provider.CalendarContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar
import java.util.TimeZone

/**
 * Crea eventi "tutto il giorno" nel calendario Android con ricorrenza annuale.
 *
 * Il canale è volutamente minimale: Flutter chiede i permessi e passa i dati,
 * Android usa CalendarContract per inserire e cancellare gli eventi.
 */
class CalendarBridge(
    private val activity: android.app.Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)
    private var pendingPermissionResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> result.success(hasCalendarPermission())
            "requestPermission" -> requestPermission(result)
            "listCalendars" -> listCalendars(result)
            "addBirthday" -> addBirthday(call, result)
            "deleteEvent" -> deleteEvent(call, result)
            else -> result.notImplemented()
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) {
            return false
        }

        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
        return true
    }

    private fun hasCalendarPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return true
        }
        return activity.checkSelfPermission(Manifest.permission.READ_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED &&
            activity.checkSelfPermission(Manifest.permission.WRITE_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasCalendarPermission()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error(
                "permission_in_corso",
                "È già in corso una richiesta di accesso al calendario.",
                null,
            )
            return
        }

        pendingPermissionResult = result
        activity.requestPermissions(
            arrayOf(
                Manifest.permission.READ_CALENDAR,
                Manifest.permission.WRITE_CALENDAR,
            ),
            PERMISSION_REQUEST_CODE,
        )
    }

    private fun listCalendars(result: MethodChannel.Result) {
        if (!hasCalendarPermission()) {
            result.error(
                "permesso_calendario",
                "Serve l'accesso al calendario per cercare i calendari del telefono.",
                null,
            )
            return
        }

        try {
            val projection = arrayOf(
                CalendarContract.Calendars._ID,
                CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
                CalendarContract.Calendars.ACCOUNT_NAME,
                CalendarContract.Calendars.CALENDAR_COLOR,
                CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
                CalendarContract.Calendars.IS_PRIMARY,
            )
            val selection =
                "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ? AND " +
                    "${CalendarContract.Calendars.DELETED} = 0"
            val selectionArgs = arrayOf(
                CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR.toString(),
            )

            val calendars = mutableListOf<Map<String, Any>>()
            activity.contentResolver.query(
                CalendarContract.Calendars.CONTENT_URI,
                projection,
                selection,
                selectionArgs,
                null,
            )?.use { cursor ->
                val idIndex = cursor.getColumnIndexOrThrow(CalendarContract.Calendars._ID)
                val nameIndex =
                    cursor.getColumnIndexOrThrow(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME)
                val accountIndex =
                    cursor.getColumnIndexOrThrow(CalendarContract.Calendars.ACCOUNT_NAME)
                val colorIndex =
                    cursor.getColumnIndexOrThrow(CalendarContract.Calendars.CALENDAR_COLOR)
                val primaryIndex =
                    cursor.getColumnIndexOrThrow(CalendarContract.Calendars.IS_PRIMARY)

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idIndex)
                    val name = cursor.getString(nameIndex) ?: "Calendario"
                    val account = cursor.getString(accountIndex) ?: ""
                    val color = if (cursor.isNull(colorIndex)) {
                        0xFFE85D75.toInt()
                    } else {
                        cursor.getInt(colorIndex)
                    }
                    val isPrimary = !cursor.isNull(primaryIndex) &&
                        cursor.getInt(primaryIndex) == 1

                    calendars.add(
                        mapOf(
                            "id" to id.toString(),
                            "name" to name,
                            "account" to account,
                            "color" to color,
                            "isPrimary" to isPrimary,
                        ),
                    )
                }
            }

            calendars.sortWith(
                compareByDescending<Map<String, Any>> { it["isPrimary"] == true }
                    .thenBy { (it["name"] as? String)?.lowercase() ?: "" },
            )
            result.success(calendars)
        } catch (error: SecurityException) {
            result.error(
                "permesso_calendario",
                "L'accesso al calendario è stato negato.",
                null,
            )
        } catch (error: Exception) {
            result.error(
                "lettura_calendario",
                error.localizedMessage ?: "Impossibile leggere i calendari.",
                null,
            )
        }
    }

    private fun addBirthday(call: MethodCall, result: MethodChannel.Result) {
        if (!hasCalendarPermission()) {
            result.error(
                "permesso_calendario",
                "Serve l'accesso al calendario per creare il promemoria.",
                null,
            )
            return
        }

        val name = call.argument<String>("name")?.trim().orEmpty()
        val month = call.argument<Number>("month")?.toInt() ?: 0
        val day = call.argument<Number>("day")?.toInt() ?: 0
        val birthYear = call.argument<Number>("year")?.toInt()
        val note = call.argument<String>("note")?.trim().orEmpty()
        val reminderMinutes = call.argument<Number>("reminderMinutes")?.toInt() ?: 0
        val requestedCalendarId = call.argument<String>("calendarId")

        if (name.isEmpty()) {
            result.error("dati_non_validi", "Il nome del compleanno è vuoto.", null)
            return
        }
        if (month !in 1..12 || day !in 1..31) {
            result.error("dati_non_validi", "La data del compleanno non è valida.", null)
            return
        }

        try {
            val calendarId = requestedCalendarId?.toLongOrNull()
                ?: firstWritableCalendarId()
            if (calendarId == null) {
                result.error(
                    "nessun_calendario",
                    "Nessun calendario scrivibile trovato. Aggiungi un account Google o un calendario locale.",
                    null,
                )
                return
            }

            val oggi = Calendar.getInstance()
            val oggiUtc = utcDate(
                oggi.get(Calendar.YEAR),
                oggi.get(Calendar.MONTH) + 1,
                oggi.get(Calendar.DAY_OF_MONTH),
            )

            var annoEvento = oggi.get(Calendar.YEAR)
            var inizio = utcDate(annoEvento, month, safeDay(annoEvento, month, day))
            if (inizio.before(oggiUtc)) {
                annoEvento += 1
                inizio = utcDate(annoEvento, month, safeDay(annoEvento, month, day))
            }
            val fine = inizio + 24L * 60L * 60L * 1000L

            val descrizione = buildString {
                append("Compleanno di ")
                append(name)
                if (birthYear != null && birthYear > 0) {
                    append("\nAnno di nascita: ")
                    append(birthYear)
                    append("\nCompie ")
                    append(annoEvento - birthYear)
                    append(" anni nel ")
                    append(annoEvento)
                }
                if (note.isNotEmpty()) {
                    append("\n\n")
                    append(note)
                }
                append("\n\nEvento ricorrente ogni anno creato con Compleanni.")
            }

            // Per il 29 febbraio si usa l'ultimo giorno di febbraio, così
            // l'evento esiste anche negli anni non bisestili.
            val regola = if (month == 2 && day == 29) {
                "FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=-1"
            } else {
                "FREQ=YEARLY"
            }

            val values = ContentValues().apply {
                put(CalendarContract.Events.CALENDAR_ID, calendarId)
                put(CalendarContract.Events.TITLE, "Compleanno di $name")
                put(CalendarContract.Events.DESCRIPTION, descrizione)
                put(CalendarContract.Events.DTSTART, inizio)
                put(CalendarContract.Events.DTEND, fine)
                put(CalendarContract.Events.ALL_DAY, 1)
                put(CalendarContract.Events.EVENT_TIMEZONE, "UTC")
                put(CalendarContract.Events.RRULE, regola)
                put(CalendarContract.Events.HAS_ALARM, if (reminderMinutes >= 0) 1 else 0)
            }

            val uri = activity.contentResolver.insert(
                CalendarContract.Events.CONTENT_URI,
                values,
            ) ?: run {
                result.error(
                    "inserimento_evento",
                    "Il calendario non ha creato l'evento.",
                    null,
                )
                return
            }

            val eventId = ContentUris.parseId(uri)
            if (reminderMinutes >= 0) {
                val reminder = ContentValues().apply {
                    put(CalendarContract.Reminders.EVENT_ID, eventId)
                    put(CalendarContract.Reminders.MINUTES, reminderMinutes)
                    put(
                        CalendarContract.Reminders.METHOD,
                        CalendarContract.Reminders.METHOD_ALERT,
                    )
                }
                try {
                    activity.contentResolver.insert(
                        CalendarContract.Reminders.CONTENT_URI,
                        reminder,
                    )
                } catch (error: Exception) {
                    // Se il promemoria non viene salvato, evita di lasciare
                    // un evento che sembra a posto ma non avvisa.
                    activity.contentResolver.delete(uri, null, null)
                    throw error
                }
            }

            result.success(eventId.toString())
        } catch (error: SecurityException) {
            result.error(
                "permesso_calendario",
                "L'accesso al calendario è stato negato.",
                null,
            )
        } catch (error: Exception) {
            result.error(
                "creazione_evento",
                error.localizedMessage ?: "Impossibile creare l'evento nel calendario.",
                null,
            )
        }
    }

    private fun deleteEvent(call: MethodCall, result: MethodChannel.Result) {
        if (!hasCalendarPermission()) {
            result.error(
                "permesso_calendario",
                "Serve l'accesso al calendario per rimuovere il promemoria.",
                null,
            )
            return
        }

        val rawEventId = call.argument<Any>("eventId")
        val eventId = when (rawEventId) {
            is Number -> rawEventId.toLong()
            is String -> rawEventId.toLongOrNull()
            else -> null
        }
        if (eventId == null) {
            result.error("dati_non_validi", "Evento del calendario non valido.", null)
            return
        }

        try {
            val uri = ContentUris.withAppendedId(
                CalendarContract.Events.CONTENT_URI,
                eventId,
            )
            val eliminated = activity.contentResolver.delete(uri, null, null)
            result.success(eliminated > 0)
        } catch (error: SecurityException) {
            result.error(
                "permesso_calendario",
                "L'accesso al calendario è stato negato.",
                null,
            )
        } catch (error: Exception) {
            result.error(
                "eliminazione_evento",
                error.localizedMessage ?: "Impossibile rimuovere l'evento dal calendario.",
                null,
            )
        }
    }

    private fun firstWritableCalendarId(): Long? {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.IS_PRIMARY,
        )
        val selection =
            "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ? AND " +
                "${CalendarContract.Calendars.DELETED} = 0"
        val args = arrayOf(
            CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR.toString(),
        )

        var firstId: Long? = null
        var primaryId: Long? = null

        activity.contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            selection,
            args,
            null,
        )?.use { cursor ->
            val idIndex = cursor.getColumnIndexOrThrow(CalendarContract.Calendars._ID)
            val primaryIndex =
                cursor.getColumnIndexOrThrow(CalendarContract.Calendars.IS_PRIMARY)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idIndex)
                if (firstId == null) {
                    firstId = id
                }
                if (!cursor.isNull(primaryIndex) && cursor.getInt(primaryIndex) == 1) {
                    primaryId = id
                    break
                }
            }
        }

        return primaryId ?: firstId
    }

    private fun safeDay(year: Int, month: Int, day: Int): Int {
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
        calendar.clear()
        calendar.set(year, month - 1, 1)
        val lastDay = calendar.getActualMaximum(Calendar.DAY_OF_MONTH)
        return day.coerceAtMost(lastDay)
    }

    private fun utcDate(year: Int, month: Int, day: Int): Long {
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
        calendar.clear()
        calendar.set(year, month - 1, day, 0, 0, 0)
        return calendar.timeInMillis
    }

    companion object {
        private const val CHANNEL = "com.khalifa.compleanni/calendar"
        private const val PERMISSION_REQUEST_CODE = 4712
    }
}

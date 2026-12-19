package com.khalifa.compleanni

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
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.util.Calendar

/**
 * Notifiche locali annuali per i compleanni.
 *
 * Ogni compleanno con notifica attiva ha una sveglia (AlarmManager) che
 * mostra la notifica alle 9:00 e riprogramma quella dell'anno successivo.
 * I dati dei promemoria restano in SharedPreferences per ritrovarli dopo
 * un riavvio del telefono.
 */
class NotificationBridge(
    private val activity: android.app.Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)
    private var pendingPermissionResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
        ensureChannel(activity)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> result.success(hasNotificationPermission(activity))
            "requestPermission" -> requestPermission(result)
            "scheduleBirthday" -> scheduleBirthday(call, result)
            "cancelBirthday" -> cancelBirthday(call, result)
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

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasNotificationPermission(activity)) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error(
                "permission_in_corso",
                "È già in corso una richiesta di accesso alle notifiche.",
                null,
            )
            return
        }
        pendingPermissionResult = result
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            PERMISSION_REQUEST_CODE,
        )
    }

    private fun scheduleBirthday(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        val name = call.argument<String>("name")
        val day = call.argument<Int>("day")
        val month = call.argument<Int>("month")
        val reminderMinutes = call.argument<Int>("reminderMinutes")
        val hour = call.argument<Int>("hour") ?: 9
        val minute = call.argument<Int>("minute") ?: 0
        if (id.isNullOrBlank() || name.isNullOrBlank() || day == null ||
            month == null || reminderMinutes == null ||
            day !in 1..31 || month !in 1..12 ||
            hour !in 0..23 || minute !in 0..59
        ) {
            result.error(
                "dati_non_validi",
                "Dati del promemoria mancanti o non validi.",
                null,
            )
            return
        }

        try {
            val record = JSONObject()
                .put("nome", name)
                .put("giorno", day)
                .put("mese", month)
                .put("promemoria", reminderMinutes)
                .put("ora", hour)
                .put("minuto", minute)
            salvaRecord(activity, id, record)
            if (reminderMinutes < 0) {
                cancelAlarm(activity, id)
            } else {
                scheduleNext(activity, id, record, System.currentTimeMillis())
            }
            result.success(true)
        } catch (errore: Exception) {
            result.error(
                "programmazione",
                "Impossibile programmare la notifica.",
                errore.message,
            )
        }
    }

    private fun cancelBirthday(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        if (id.isNullOrBlank()) {
            result.success(false)
            return
        }
        rimuoviRecord(activity, id)
        cancelAlarm(activity, id)
        val manager =
            activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(id.hashCode())
        result.success(true)
    }

    companion object {
        const val CHANNEL = "com.khalifa.compleanni/notifications"
        const val CHANNEL_ID = "compleanni_promemoria"
        private const val PREFS = "compleanni_notifiche"
        private const val KEY = "promemoria"
        private const val PERMISSION_REQUEST_CODE = 4102

        fun hasNotificationPermission(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                return true
            }
            return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        }

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                return
            }
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL_ID) != null) {
                return
            }
            val canale = NotificationChannel(
                CHANNEL_ID,
                "Compleanni",
                NotificationManager.IMPORTANCE_DEFAULT,
            )
            canale.description = "Promemoria dei compleanni"
            manager.createNotificationChannel(canale)
        }

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        @Synchronized
        fun leggiTutti(context: Context): Map<String, JSONObject> {
            val grezzo = prefs(context).getString(KEY, null) ?: return emptyMap()
            val risultato = mutableMapOf<String, JSONObject>()
            try {
                val json = JSONObject(grezzo)
                val chiavi = json.keys()
                while (chiavi.hasNext()) {
                    val chiave = chiavi.next()
                    val valore = json.optJSONObject(chiave)
                    if (valore != null) {
                        risultato[chiave] = valore
                    }
                }
            } catch (_: Exception) {
                // Dati non leggibili: si riparte da un elenco vuoto.
            }
            return risultato
        }

        @Synchronized
        private fun scriviTutti(context: Context, mappa: Map<String, JSONObject>) {
            val json = JSONObject()
            for ((chiave, valore) in mappa) {
                json.put(chiave, valore)
            }
            prefs(context).edit().putString(KEY, json.toString()).apply()
        }

        fun leggi(context: Context, id: String): JSONObject? = leggiTutti(context)[id]

        fun salvaRecord(context: Context, id: String, record: JSONObject) {
            val mappa = leggiTutti(context).toMutableMap()
            mappa[id] = record
            scriviTutti(context, mappa)
        }

        fun rimuoviRecord(context: Context, id: String) {
            val mappa = leggiTutti(context).toMutableMap()
            if (mappa.remove(id) != null) {
                scriviTutti(context, mappa)
            }
        }

        private fun pendingIntent(context: Context, id: String): PendingIntent {
            val intent = Intent(context, ReminderReceiver::class.java).apply {
                action = "com.khalifa.compleanni.PROMEMORIA"
                putExtra("id", id)
            }
            return PendingIntent.getBroadcast(
                context,
                id.hashCode(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun cancelAlarm(context: Context, id: String) {
            val alarmManager =
                context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.cancel(pendingIntent(context, id))
        }

        fun scheduleNext(
            context: Context,
            id: String,
            record: JSONObject,
            adesso: Long,
        ) {
            val giorno = record.optInt("giorno", 1)
            val mese = record.optInt("mese", 1)
            val ora = record.optInt("ora", 9)
            val minuto = record.optInt("minuto", 0)
            val promemoria = record.optInt("promemoria", 0)
            if (promemoria < 0) {
                return
            }
            val quando = prossimoTrigger(giorno, mese, ora, minuto, promemoria, adesso)
            val alarmManager =
                context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                quando,
                pendingIntent(context, id),
            )
        }

        /**
         * Prossima data in cui mostrare la notifica: compleanno alle
         * oraNotifica:minutoNotifica, spostato indietro di giorniPrima
         * giorni. Il 29 febbraio diventa il 28 negli anni non bisestili.
         */
        fun prossimoTrigger(
            giorno: Int,
            mese: Int,
            oraNotifica: Int,
            minutoNotifica: Int,
            promemoriaMinuti: Int,
            adesso: Long,
        ): Long {
            val ora = Calendar.getInstance()
            ora.timeInMillis = adesso
            val annoCorrente = ora.get(Calendar.YEAR)
            val giorniPrima = promemoriaMinuti / 1440
            for (anno in annoCorrente..(annoCorrente + 5)) {
                val data = Calendar.getInstance()
                data.clear()
                data.set(Calendar.YEAR, anno)
                data.set(Calendar.MONTH, mese - 1)
                data.set(Calendar.DAY_OF_MONTH, 1)
                val ultimoGiorno = data.getActualMaximum(Calendar.DAY_OF_MONTH)
                data.set(Calendar.DAY_OF_MONTH, minOf(giorno, ultimoGiorno))
                data.set(Calendar.HOUR_OF_DAY, oraNotifica)
                data.set(Calendar.MINUTE, minutoNotifica)
                data.set(Calendar.SECOND, 0)
                data.set(Calendar.MILLISECOND, 0)
                if (giorniPrima > 0) {
                    data.add(Calendar.DAY_OF_YEAR, -giorniPrima)
                }
                val trigger = data.timeInMillis
                if (trigger > adesso) {
                    return trigger
                }
            }
            // Non dovrebbe succedere: il ciclo copre cinque anni.
            return adesso + 365L * 24L * 60L * 60L * 1000L
        }

        fun mostraNotifica(context: Context, id: String, record: JSONObject) {
            if (!hasNotificationPermission(context)) {
                return
            }
            ensureChannel(context)
            val nome = record.optString("nome", "")
            val giorni = record.optInt("promemoria", 0) / 1440
            val titolo: String
            val testo: String
            when {
                giorni <= 0 -> {
                    titolo = "Oggi è il compleanno di $nome!"
                    testo = "Fagli gli auguri!"
                }
                giorni == 1 -> {
                    titolo = "Domani è il compleanno di $nome"
                    testo = "Preparati a fargli gli auguri!"
                }
                else -> {
                    titolo = "Compleanno di $nome"
                    testo = "Mancano $giorni giorni al suo compleanno."
                }
            }

            val apertura = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val contentIntent = PendingIntent.getActivity(
                context,
                id.hashCode(),
                apertura,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val notifica = creaBuilder(context)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(titolo)
                .setContentText(testo)
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .build()
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(id.hashCode(), notifica)
        }

        @Suppress("DEPRECATION")
        private fun creaBuilder(context: Context): Notification.Builder {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                Notification.Builder(context)
            }
        }
    }
}

/// Riceve la sveglia del compleanno: mostra la notifica e programma l'anno dopo.
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        val record = NotificationBridge.leggi(context, id) ?: return
        NotificationBridge.mostraNotifica(context, id, record)
        NotificationBridge.scheduleNext(context, id, record, System.currentTimeMillis())
    }
}

/// Dopo un riavvio o un cambio di ora/time zone rimette le sveglie attive.
class NotificationBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val adesso = System.currentTimeMillis()
        for ((id, record) in NotificationBridge.leggiTutti(context)) {
            if (record.optInt("promemoria", 0) >= 0) {
                NotificationBridge.scheduleNext(context, id, record, adesso)
            }
        }
    }
}

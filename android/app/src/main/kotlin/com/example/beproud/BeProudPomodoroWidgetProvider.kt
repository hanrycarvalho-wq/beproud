package com.example.beproud

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver
import org.json.JSONArray

class BeProudPomodoroWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_MINUS = "com.example.beproud.POMO_MINUS"
        const val ACTION_PLUS = "com.example.beproud.POMO_PLUS"
        const val ACTION_PREV_TASK = "com.example.beproud.POMO_PREV_TASK"
        const val ACTION_NEXT_TASK = "com.example.beproud.POMO_NEXT_TASK"
        const val ACTION_TOGGLE = "com.example.beproud.POMO_TOGGLE"
        const val ACTION_RESET = "com.example.beproud.POMO_RESET"
        const val ACTION_FINISH = "com.example.beproud.POMO_FINISH"
        const val ACTION_TICK = "com.example.beproud.POMO_TICK"
        const val ACTION_PLAY_SOUND = "com.example.beproud.POMO_PLAY_SOUND"
        const val CHANNEL_ID = "beproud_pomodoro_done"
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            atualizarWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action == AppWidgetManager.ACTION_APPWIDGET_UPDATE) return

        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val editor = prefs.edit()

        val rodando = prefs.getBoolean("pomo_rodando", false)
        val emDescanso = prefs.getBoolean("pomo_em_descanso", false)
        var minutos = prefs.getInt("pomo_minutos", 25)
        var segRestantes = prefs.getInt("pomo_seg_restantes", minutos * 60)
        val fimMs = prefs.getString("pomo_fim_ms_str", "0")?.toLongOrNull() ?: 0L
        var tarefaId = prefs.getInt("pomo_tarefa_id", -1)

        val tarefasPendentes = carregarTarefasPendentes(context)

        when (action) {
            ACTION_PLAY_SOUND -> {
                val somAtivo = prefs.getBoolean("cfg_som_pomodoro", true)
                if (somAtivo) dispararNotificacaoComSom(context)
                return
            }
            ACTION_MINUS -> {
                if (!rodando) {
                    minutos = (minutos - 5).coerceAtLeast(5)
                    segRestantes = minutos * 60
                    editor.putInt("pomo_minutos", minutos).putInt("pomo_seg_restantes", segRestantes).apply()
                }
            }
            ACTION_PLUS -> {
                if (!rodando) {
                    minutos = (minutos + 5).coerceAtMost(60)
                    segRestantes = minutos * 60
                    editor.putInt("pomo_minutos", minutos).putInt("pomo_seg_restantes", segRestantes).apply()
                }
            }
            ACTION_PREV_TASK, ACTION_NEXT_TASK -> {
                if (!rodando && tarefasPendentes.isNotEmpty()) {
                    val idxAtual = tarefasPendentes.indexOfFirst { it.first == tarefaId }
                    val novoIdx = if (action == ACTION_NEXT_TASK) {
                        if (idxAtual == -1 || idxAtual >= tarefasPendentes.size - 1) 0 else idxAtual + 1
                    } else {
                        if (idxAtual <= 0) tarefasPendentes.size - 1 else idxAtual - 1
                    }
                    tarefaId = tarefasPendentes[novoIdx].first
                    editor.putInt("pomo_tarefa_id", tarefaId)
                        .putString("pomo_tarefa_titulo", tarefasPendentes[novoIdx].second)
                        .apply()
                }
            }
            ACTION_TOGGLE -> {
                if (rodando) {
                    cancelarAlarmes(context)
                    val agoraMs = System.currentTimeMillis()
                    val restante = ((fimMs - agoraMs) / 1000L).toInt().coerceAtLeast(0)
                    editor.putBoolean("pomo_rodando", false)
                        .putInt("pomo_seg_restantes", restante)
                        .putString("pomo_fim_ms_str", "0")
                        .apply()
                } else {
                    if (segRestantes <= 0) segRestantes = minutos * 60
                    val novoFimMs = System.currentTimeMillis() + (segRestantes * 1000L)
                    editor.putBoolean("pomo_rodando", true)
                        .putInt("pomo_seg_restantes", segRestantes)
                        .putString("pomo_fim_ms_str", novoFimMs.toString())
                        .apply()
                    agendarAlarmeFim(context, novoFimMs)
                    agendarProximoTick(context, novoFimMs)
                }
            }
            ACTION_RESET -> {
                cancelarAlarmes(context)
                val agoraMs = System.currentTimeMillis()
                val restante = if (rodando) ((fimMs - agoraMs) / 1000L).toInt().coerceAtLeast(0) else segRestantes
                val totalSeg = minutos * 60
                val decorridos = (totalSeg - restante).coerceAtLeast(0)

                if (decorridos >= 15) {
                    val bgIntent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
                        this.action = "es.antonborri.home_widget.action.BACKGROUND"
                        data = Uri.parse("beproud://pomo_save?segundos=$decorridos&total=$totalSeg&tarefa_id=$tarefaId&concluido=0")
                    }
                    context.sendBroadcast(bgIntent)
                }

                editor.putBoolean("pomo_rodando", false)
                    .putInt("pomo_seg_restantes", minutos * 60)
                    .putString("pomo_fim_ms_str", "0")
                    .apply()
            }
            ACTION_TICK -> {
                if (rodando) {
                    val agoraMs = System.currentTimeMillis()
                    if (fimMs > agoraMs) {
                        agendarProximoTick(context, fimMs)
                    } else {
                        finalizarNoWidget(context, prefs, minutos, tarefaId)
                        return
                    }
                }
            }
            ACTION_FINISH -> {
                finalizarNoWidget(context, prefs, minutos, tarefaId)
                return
            }
            else -> return
        }

        atualizarTodosWidgets(context)
    }

    private fun finalizarNoWidget(
        context: Context,
        prefs: android.content.SharedPreferences,
        minutos: Int,
        tarefaId: Int
    ) {
        cancelarAlarmes(context)
        val somAtivo = prefs.getBoolean("cfg_som_pomodoro", true)
        if (somAtivo) {
            dispararNotificacaoComSom(context)
        }

        val totalSeg = minutos * 60
        val bgIntent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
            this.action = "es.antonborri.home_widget.action.BACKGROUND"
            data = Uri.parse("beproud://pomo_save?segundos=$totalSeg&total=$totalSeg&tarefa_id=$tarefaId&concluido=1")
        }
        context.sendBroadcast(bgIntent)

        if (tarefaId > 0) {
            marcarTarefaConcluidaLocal(prefs, tarefaId)
        }

        prefs.edit()
            .putBoolean("pomo_rodando", false)
            .putInt("pomo_seg_restantes", totalSeg)
            .putString("pomo_fim_ms_str", "0")
            .apply()

        atualizarTodosWidgets(context)
        atualizarWidgetLista(context)
    }

    private fun dispararNotificacaoComSom(context: Context) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val uriSom = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val attrs = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                    .build()
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Pomodoro Concluído",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Avisa com som suave quando o tempo de foco termina."
                    setSound(uriSom, attrs)
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }

            val notif = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle("Pomodoro concluído! 🎉")
                .setContentText("Seu tempo de foco acabou. Hora de fazer uma pausa!")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setSound(uriSom)
                .setVibrate(longArrayOf(0, 250, 150, 250))
                .setAutoCancel(true)
                .build()

            nm.notify(1001, notif)
        } catch (_: Exception) {}
    }

    private fun marcarTarefaConcluidaLocal(prefs: android.content.SharedPreferences, tarefaId: Int) {
        try {
            val jsonStr = prefs.getString("tarefas_hoje", "[]") ?: "[]"
            val arr = JSONArray(jsonStr)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                if (obj.optInt("id", -1) == tarefaId) {
                    obj.put("concluida", true)
                }
            }
            prefs.edit().putString("tarefas_hoje", arr.toString()).apply()
        } catch (_: Exception) {}
    }

    private fun atualizarWidgetLista(context: Context) {
        try {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, BeProudWidgetProvider::class.java))
            if (ids.isNotEmpty()) {
                val intent = Intent(context, BeProudWidgetProvider::class.java).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                context.sendBroadcast(intent)
            }
        } catch (_: Exception) {}
    }

    private fun agendarAlarmeFim(context: Context, triggerAtMs: Long) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, BeProudPomodoroWidgetProvider::class.java).apply {
            this.action = ACTION_FINISH
            setPackage(context.packageName)
        }
        val pi = PendingIntent.getBroadcast(
            context, 99, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            }
        } catch (_: SecurityException) {
            alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
        }
    }

    private fun agendarProximoTick(context: Context, fimMs: Long) {
        val agoraMs = System.currentTimeMillis()
        if (fimMs <= agoraMs) return
        val proximoMs = (agoraMs + 5_000L).coerceAtMost(fimMs)

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, BeProudPomodoroWidgetProvider::class.java).apply {
            this.action = ACTION_TICK
            setPackage(context.packageName)
        }
        val pi = PendingIntent.getBroadcast(
            context, 98, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, proximoMs, pi)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, proximoMs, pi)
            }
        } catch (_: SecurityException) {
            alarmManager.set(AlarmManager.RTC_WAKEUP, proximoMs, pi)
        }
    }

    private fun cancelarAlarmes(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val piFinish = PendingIntent.getBroadcast(
            context, 99,
            Intent(context, BeProudPomodoroWidgetProvider::class.java).apply {
                action = ACTION_FINISH
                setPackage(context.packageName)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val piTick = PendingIntent.getBroadcast(
            context, 98,
            Intent(context, BeProudPomodoroWidgetProvider::class.java).apply {
                action = ACTION_TICK
                setPackage(context.packageName)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(piFinish)
        alarmManager.cancel(piTick)
    }

    private fun carregarTarefasPendentes(context: Context): List<Pair<Int, String>> {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val jsonStr = prefs.getString("tarefas_hoje", "[]") ?: "[]"
        val lista = mutableListOf<Pair<Int, String>>()
        try {
            val arr = JSONArray(jsonStr)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                if (!obj.optBoolean("concluida", false)) {
                    lista.add(Pair(obj.getInt("id"), obj.getString("titulo")))
                }
            }
        } catch (_: Exception) {}
        return lista
    }

    private fun criarPendingIntent(context: Context, action: String, reqCode: Int): PendingIntent {
        val intent = Intent(context, BeProudPomodoroWidgetProvider::class.java).apply {
            this.action = action
            setClass(context, BeProudPomodoroWidgetProvider::class.java)
            setPackage(context.packageName)
        }
        return PendingIntent.getBroadcast(
            context, reqCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun atualizarTodosWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, BeProudPomodoroWidgetProvider::class.java))
        for (id in ids) {
            atualizarWidget(context, manager, id)
        }
    }

    private fun atualizarWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int
    ) {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val rodando = prefs.getBoolean("pomo_rodando", false)
        val emDescanso = prefs.getBoolean("pomo_em_descanso", false)
        val minutos = prefs.getInt("pomo_minutos", 25)
        val totalSeg = (minutos * 60).coerceAtLeast(1)
        val segRestantes = prefs.getInt("pomo_seg_restantes", totalSeg)
        val fimMs = prefs.getString("pomo_fim_ms_str", "0")?.toLongOrNull() ?: 0L
        val tituloSalvo = prefs.getString("pomo_tarefa_titulo", "Foco livre") ?: "Foco livre"

        val views = RemoteViews(context.packageName, R.layout.widget_pomodoro)
        views.setTextViewText(R.id.pomo_task_title, tituloSalvo)

        val agoraMs = System.currentTimeMillis()
        if (rodando && fimMs > agoraMs) {
            val restanteMs = fimMs - agoraMs
            val restanteSeg = (restanteMs / 1000L).toInt().coerceIn(0, totalSeg)
            val progresso = ((restanteSeg.toFloat() / totalSeg.toFloat()) * 100f).toInt().coerceIn(0, 100)
            val base = SystemClock.elapsedRealtime() + restanteMs

            views.setProgressBar(R.id.pomo_progress_circle, 100, progresso, false)
            views.setViewVisibility(R.id.pomo_timer_static, View.GONE)
            views.setViewVisibility(R.id.pomo_chronometer, View.VISIBLE)
            views.setChronometerCountDown(R.id.pomo_chronometer, true)
            views.setChronometer(R.id.pomo_chronometer, base, null, true)
            views.setTextViewText(R.id.pomo_btn_toggle, "PAUSAR")
            views.setInt(R.id.pomo_btn_toggle, "setBackgroundColor", 0xFFF59E0B.toInt())

            views.setTextColor(R.id.pomo_btn_prev_task, 0x44FFFFFF)
            views.setTextColor(R.id.pomo_btn_next_task, 0x44FFFFFF)
        } else {
            val segMostrar = segRestantes.coerceIn(0, totalSeg)
            val progresso = ((segMostrar.toFloat() / totalSeg.toFloat()) * 100f).toInt().coerceIn(0, 100)
            val mm = (segMostrar / 60).toString().padStart(2, '0')
            val ss = (segMostrar % 60).toString().padStart(2, '0')

            views.setProgressBar(R.id.pomo_progress_circle, 100, progresso, false)
            views.setViewVisibility(R.id.pomo_chronometer, View.GONE)
            views.setViewVisibility(R.id.pomo_timer_static, View.VISIBLE)
            views.setTextViewText(R.id.pomo_timer_static, "$mm:$ss")
            views.setTextViewText(R.id.pomo_btn_toggle, if (segMostrar in 1 until totalSeg) "RETOMAR" else "INICIAR")
            views.setInt(R.id.pomo_btn_toggle, "setBackgroundColor", 0xFF8B5CF6.toInt())

            views.setTextColor(R.id.pomo_btn_prev_task, 0xFFFFFFFF.toInt())
            views.setTextColor(R.id.pomo_btn_next_task, 0xFFFFFFFF.toInt())
        }

        views.setOnClickPendingIntent(R.id.pomo_btn_minus, criarPendingIntent(context, ACTION_MINUS, 10))
        views.setOnClickPendingIntent(R.id.pomo_btn_plus, criarPendingIntent(context, ACTION_PLUS, 11))
        views.setOnClickPendingIntent(R.id.pomo_btn_prev_task, criarPendingIntent(context, ACTION_PREV_TASK, 12))
        views.setOnClickPendingIntent(R.id.pomo_btn_next_task, criarPendingIntent(context, ACTION_NEXT_TASK, 13))
        views.setOnClickPendingIntent(R.id.pomo_btn_toggle, criarPendingIntent(context, ACTION_TOGGLE, 14))
        views.setOnClickPendingIntent(R.id.pomo_btn_reset, criarPendingIntent(context, ACTION_RESET, 15))

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}



package com.example.beproud

import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class BeProudWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return BeProudRemoteViewsFactory(this.applicationContext)
    }
}

class BeProudRemoteViewsFactory(private val context: Context) : RemoteViewsService.RemoteViewsFactory {
    private var itens = mutableListOf<JSONObject>()
    private var totalConcluidas = 0
    private var primeiraConcluidaIndex = -1

    override fun onCreate() {
        carregarDados()
    }

    override fun onDataSetChanged() {
        carregarDados()
    }

    private fun carregarDados() {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val dataSalva = prefs.getString("tarefas_hoje_data", "") ?: ""
        val dataHoje = SimpleDateFormat("yyyy-MM-dd", Locale.getDefault()).format(Date())
        val jsonString = if (dataSalva == dataHoje) {
            prefs.getString("tarefas_hoje", "[]") ?: "[]"
        } else {
            "[]"
        }

        val todas = try {
            JSONArray(jsonString)
        } catch (e: Exception) {
            JSONArray()
        }

        val pendentes = mutableListOf<JSONObject>()
        val concluidas = mutableListOf<JSONObject>()

        for (i in 0 until todas.length()) {
            val item = todas.getJSONObject(i)
            if (item.optBoolean("concluida", false)) {
                concluidas.add(item)
            } else {
                pendentes.add(item)
            }
        }

        itens.clear()
        itens.addAll(pendentes)
        totalConcluidas = concluidas.size
        primeiraConcluidaIndex = if (concluidas.isNotEmpty()) pendentes.size else -1
        itens.addAll(concluidas)
    }

    override fun onDestroy() {
        itens.clear()
    }

    override fun getCount(): Int = itens.size

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_beproud_item)
        if (position < 0 || position >= itens.size) return views

        val item = itens[position]
        val id = item.getInt("id")
        val titulo = item.getString("titulo")
        val concluida = item.optBoolean("concluida", false)
        val tempoEstimado = item.optString("tempo_estimado", "")

        if (position == primeiraConcluidaIndex) {
            views.setViewVisibility(R.id.item_section_header, View.VISIBLE)
            views.setTextViewText(R.id.item_section_title, "CONCLUÍDAS ($totalConcluidas)")
        } else {
            views.setViewVisibility(R.id.item_section_header, View.GONE)
        }

        views.setTextViewText(R.id.item_text, titulo)

        if (tempoEstimado.isNotEmpty()) {
            views.setViewVisibility(R.id.item_tempo, View.VISIBLE)
            views.setTextViewText(R.id.item_tempo, tempoEstimado)
            views.setTextColor(
                R.id.item_tempo,
                if (concluida) 0xFF7B6B94.toInt() else 0xFFB3FFFFFF.toInt()
            )
        } else {
            views.setViewVisibility(R.id.item_tempo, View.GONE)
        }

        if (concluida) {
            views.setImageViewResource(R.id.item_icon, R.drawable.ic_checkbox_checked)
            views.setTextColor(R.id.item_text, 0xFF9F8FB8.toInt())
            views.setInt(
                R.id.item_text,
                "setPaintFlags",
                Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG
            )
        } else {
            views.setImageViewResource(R.id.item_icon, R.drawable.ic_checkbox_unchecked)
            views.setTextColor(R.id.item_text, 0xFFFFFFFF.toInt())
            views.setInt(R.id.item_text, "setPaintFlags", Paint.ANTI_ALIAS_FLAG)
        }

        val fillIntent = Intent().apply {
            data = Uri.parse("beproud://toggle?id=$id")
        }
        views.setOnClickFillInIntent(R.id.item_row, fillIntent)

        return views
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = itens[position].optInt("id", position).toLong()
    override fun hasStableIds(): Boolean = true
}


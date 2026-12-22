package com.example.beproud

import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.beproud/som"
    private var mediaPlayer: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "tocarPomodoro") {
                    try {
                        mediaPlayer?.release()
                        val mp = MediaPlayer().apply {
                            setAudioAttributes(
                                AudioAttributes.Builder()
                                    .setUsage(AudioAttributes.USAGE_ALARM)
                                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                    .build()
                            )
                            setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
                            val afd = resources.openRawResourceFd(R.raw.pomodoro_fim)
                            setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                            afd.close()
                            setOnCompletionListener {
                                it.release()
                                if (mediaPlayer == it) mediaPlayer = null
                            }
                            prepare()
                            start()
                        }
                        mediaPlayer = mp
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SOM_ERRO", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        mediaPlayer?.release()
        mediaPlayer = null
        super.onDestroy()
    }
}

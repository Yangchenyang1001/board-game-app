package com.cuphead.boardgame.boardgame_app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.net.wifi.WifiManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.sin
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val updates by lazy { UpdateInstaller(this) }
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boardgame/updates")
            .setMethodCallHandler(updates)
        // 局域网发现：WiFi 驱动默认丢弃广播/多播包，持有 MulticastLock 才能收到 UDP 信标。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boardgame/multicast")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "acquire" -> {
                        try {
                            if (multicastLock == null) {
                                val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                                multicastLock = wifi.createMulticastLock("boardgame_discovery").apply {
                                    setReferenceCounted(true)
                                }
                            }
                            multicastLock?.acquire()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("MC_LOCK", e.message, null)
                        }
                    }
                    "release" -> {
                        try {
                            if (multicastLock?.isHeld == true) multicastLock?.release()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("MC_LOCK", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // 极简合成音效：不依赖音频资产，按事件种类生成短音。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boardgame/sfx")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "music" -> {
                        music.update(call.argument<String>("scene"), call.argument<Double>("volume"))
                        result.success(true)
                    }
                    "play" -> {
                        val kind = call.argument<String>("kind") ?: "tap"
                        try {
                            playTone(kind, (call.argument<Double>("volume") ?: 0.45).toFloat().coerceIn(0f, 1f))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SFX_PLAY", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private val music by lazy { SceneMusic(applicationContext) }

    override fun onResume() {
        super.onResume()
        updates.resume()
        music.foreground = true
    }

    override fun onPause() {
        music.foreground = false
        super.onPause()
    }

    override fun onDestroy() {
        music.release()
        super.onDestroy()
    }

    private fun playTone(kind: String, volume: Float) {
        val (freq, ms) = when (kind) {
            "join" -> 660.0 to 110
            "card" -> 740.0 to 90
            "error" -> 180.0 to 220
            "win" -> 880.0 to 260
            "dice" -> 300.0 to 120
            else -> 520.0 to 70
        }
        thread(name = "boardgame-sfx") {
            try {
                val sr = 22050
                val count = sr * ms / 1000
                val buf = ShortArray(count)
                for (i in 0 until count) {
                    val env = 1.0 - (i.toDouble() / count)
                    // 轻微方波混合让音色更接近桌面提示音。
                    val s = sin(2.0 * PI * freq * i / sr)
                    val sq = if (s >= 0) 1.0 else -1.0
                    buf[i] = ((0.55 * s + 0.25 * sq) * env * 0.35 * Short.MAX_VALUE).toInt().toShort()
                }
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_GAME)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sr)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(buf.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.setVolume(volume)
                track.write(buf, 0, buf.size)
                track.setPlaybackHeadPosition(0)
                track.play()
                Thread.sleep((ms + 40).toLong())
                track.stop()
                track.release()
            } catch (_: Exception) {
                // 静默失败：音效不应影响游戏进行。
            }
        }
    }
}

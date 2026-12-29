package com.cuphead.boardgame.boardgame_app

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer

/** Owned by the activity. All callbacks and lifecycle changes run on its main thread. */
internal class SceneMusic(private val context: Context) {
    private var player: MediaPlayer? = null
    private var track = 0
    private var ready = false
    private var volume = 0f
    var foreground = false
        set(value) {
            field = value
            sync()
        }

    fun release() {
        player?.release()
        player = null
        ready = false
        track = 0
    }

    private fun sync() {
        val p = player ?: return
        if (!ready) return
        try {
            p.setVolume(volume, volume)
            if (foreground && volume > 0f) {
                if (!p.isPlaying) p.start()
            } else if (p.isPlaying) {
                p.pause()
            }
        } catch (_: IllegalStateException) {
            release()
        }
    }

    fun update(scene: String?, level: Double?) {
        volume = (level ?: 0.0).toFloat().coerceIn(0f, 1f)
        val id = when (scene) {
            "home" -> R.raw.bg_home
            "race" -> R.raw.bg_race
            "gems" -> R.raw.bg_gems
            else -> 0
        }
        if (id == track) {
            sync()
            return
        }
        release()
        if (id == 0 || volume == 0f) return
        try {
            val p = MediaPlayer()
            player = p
            track = id
            p.setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            context.resources.openRawResourceFd(id).use {
                p.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
            p.setOnErrorListener { failed, _, _ ->
                if (failed === player) release()
                true
            }
            p.setOnPreparedListener { prepared ->
                if (prepared === player) {
                    ready = true
                    prepared.isLooping = true
                    sync()
                }
            }
            p.prepareAsync()
        } catch (_: Exception) {
            release()
        }
    }
}

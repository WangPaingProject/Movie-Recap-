package com.yourapp.recap.onnx

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import com.yourapp.recap.util.WavWriter
import java.io.File
import java.security.MessageDigest
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class NaraVoiceEngine(private val ctx: Context) {
    private var tts: TextToSpeech? = null
    private var ready = false

    companion object {
        val SPEAKERS = listOf("Narrator Male", "Narrator Female", "Cinematic", "Energetic")
    }

    private fun ensureTts() {
        if (tts != null) return
        val latch = CountDownLatch(1)
        tts = TextToSpeech(ctx) { status ->
            ready = status == TextToSpeech.SUCCESS
            latch.countDown()
        }
        latch.await(5, TimeUnit.SECONDS)
    }

    fun synthesizeCached(text: String, speakerId: Int, speed: Float): String {
        val key = cacheKey(text, speakerId, speed)
        val dir = File(ctx.filesDir, "voice_cache").apply { mkdirs() }
        val wav = File(dir, "$key.wav")
        if (wav.exists() && wav.length() > 44) return wav.absolutePath

        ensureTts()
        if (!ready) return ""

        val locale = when {
            text.any { it.code in 0x1000..0x109F } -> Locale("my", "MM")
            text.any { it.code in 0x4E00..0x9FFF } -> Locale.CHINA
            else -> Locale.US
        }
        tts?.language = locale

        val pitch = when (speakerId) {
            0 -> 0.85f
            1 -> 1.15f
            2 -> 0.75f
            3 -> 1.25f
            else -> 1.0f
        }
        val rate = when (speakerId) {
            2 -> 0.85f
            3 -> 1.15f
            else -> speed.coerceIn(0.5f, 2.0f)
        }
        tts?.setPitch(pitch)
        tts?.setSpeechRate(rate)

        val latch = CountDownLatch(1)
        tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}
            override fun onDone(utteranceId: String?) { latch.countDown() }
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) { latch.countDown() }
        })

        val params = android.os.Bundle()
        val ok = tts?.synthesizeToFile(text, params, wav, key)
        if (ok != TextToSpeech.SUCCESS) return ""

        latch.await(15, TimeUnit.SECONDS)
        return if (wav.exists()) wav.absolutePath else ""
    }

    private fun cacheKey(text: String, spk: Int, speed: Float): String {
        val raw = "${text.trim()}|$spk|$speed"
        val md = MessageDigest.getInstance("SHA-256")
        return md.digest(raw.toByteArray()).joinToString("") { "%02x".format(it) }
    }
}

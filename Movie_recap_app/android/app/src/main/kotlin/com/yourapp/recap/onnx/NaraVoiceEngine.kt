package com.yourapp.recap.onnx

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import com.yourapp.recap.util.WavWriter
import java.io.File
import java.security.MessageDigest

class NaraVoiceEngine(private val ctx: Context) {
    private val env = OrtEnvironment.getEnvironment()
    private val session: OrtSession by lazy {
        env.createSession(copyModel("nara_voice.onnx"), OrtSession.SessionOptions())
    }

    companion object {
        val SPEAKERS = listOf("Narrator Male", "Narrator Female", "Cinematic", "Energetic")
    }

    fun synthesizeCached(text: String, speakerId: Int, speed: Float): String {
        val key = cacheKey(text, speakerId, speed)
        val dir = File(ctx.filesDir, "voice_cache").apply { mkdirs() }
        val wav = File(dir, "$key.wav")
        if (wav.exists() && wav.length() > 44) return wav.absolutePath

        val pcm = synthesize(text, speakerId, speed)
        WavWriter.write(wav, pcm, 22050)
        return wav.absolutePath
    }

    private fun synthesize(text: String, speakerId: Int, speed: Float): FloatArray {
        val cleaned = text.replace(Regex("\\[.*?\\]"), "").trim()
        val inputs = mutableMapOf<String, OnnxTensor>()
        try {
            inputs["text"] = OnnxTensor.createTensor(env, arrayOf(cleaned))
            inputs["speaker_id"] = OnnxTensor.createTensor(env, longArrayOf(speakerId.toLong()))
            inputs["speed"] = OnnxTensor.createTensor(env, floatArrayOf(speed))

            session.run(inputs).use { result ->
                val tensor = result.get(0)
                val value = tensor.value
                return when (value) {
                    is Array<*> -> {
                        val row = value[0] as? FloatArray ?: FloatArray(0)
                        row
                    }
                    is FloatArray -> value
                    else -> FloatArray(0)
                }
            }
        } finally {
            inputs.values.forEach { it.close() }
        }
    }

    private fun cacheKey(text: String, spk: Int, speed: Float): String {
        val raw = "${text.trim()}|$spk|$speed"
        val md = MessageDigest.getInstance("SHA-256")
        return md.digest(raw.toByteArray()).joinToString("") { "%02x".format(it) }
    }

    private fun copyModel(name: String): String {
        val dst = File(ctx.filesDir, name)
        if (!dst.exists()) {
            ctx.assets.open(name).use { input ->
                dst.outputStream().use { input.copyTo(it) }
            }
        }
        return dst.absolutePath
    }
}
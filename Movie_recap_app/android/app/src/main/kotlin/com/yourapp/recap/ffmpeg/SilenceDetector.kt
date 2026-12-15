package com.yourapp.recap.ffmpeg

import com.arthenica.ffmpegkit.FFmpegKit
import org.json.JSONArray
import org.json.JSONObject

object SilenceDetector {
    fun detect(inputPath: String, noiseDb: Int = -50, minDur: Double = 2.0): String {
        val cmd = "-i \"$inputPath\" -af silencedetect=noise=${noiseDb}dB:d=$minDur -f null -"
        val session = FFmpegKit.execute(cmd)
        val output = session.output ?: return "[]"

        val ranges = mutableListOf<JSONObject>()
        var curStart: Double? = null

        output.lines().forEach { line ->
            val sm = Regex("silence_start:\\s*([0-9.]+)").find(line)
            if (sm != null) curStart = sm.groupValues[1].toDoubleOrNull()
            val em = Regex("silence_end:\\s*([0-9.]+)\\s*\\|\\s*silence_duration:\\s*([0-9.]+)").find(line)
            if (em != null && curStart != null) {
                val end = em.groupValues[1].toDoubleOrNull() ?: return@forEach
                val dur = em.groupValues[2].toDoubleOrNull() ?: return@forEach
                ranges.add(JSONObject().apply {
                    put("start", curStart)
                    put("end", end)
                    put("duration", dur)
                })
                curStart = null
            }
        }
        return JSONArray(ranges).toString()
    }
}
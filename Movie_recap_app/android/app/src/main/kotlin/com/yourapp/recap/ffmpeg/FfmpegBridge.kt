package com.yourapp.recap.ffmpeg

import android.util.Log
import com.arthenica.ffmpegkit.FFmpegKit
import com.arthenica.ffmpegkit.FFmpegKitConfig
import com.arthenica.ffmpegkit.ReturnCode

object FfmpegBridge {
    private const val TAG = "FfmpegBridge"

    fun execute(
        cmd: String,
        onProgress: (Int) -> Unit,
        onDone: (Boolean, String) -> Unit
    ) {
        FFmpegKit.executeAsync(cmd, { session ->
            val ok = ReturnCode.isSuccess(session.returnCode)
            val out = session.output ?: ""
            Log.d(TAG, "FFmpeg done=$ok")
            onDone(ok, out)
        }, { statistics ->
            onProgress(statistics.time.toInt())
        }, { log ->
            Log.d(TAG, log.message ?: "")
        })
    }

    fun executeSync(cmd: String): String {
        val session = FFmpegKit.execute(cmd)
        return session.output ?: ""
    }

    fun cutScene(src: String, start: Double, dur: Double, out: String): String =
        "-y -ss $start -i \"$src\" -t $dur -c copy \"$out\""

    fun concatVideo(listFile: String, out: String): String =
        "-y -f concat -safe 0 -i \"$listFile\" -c copy \"$out\""

    fun concatAudio(listFile: String, out: String): String =
        "-y -f concat -safe 0 -i \"$listFile\" -c:a aac -b:a 128k \"$out\""

    fun muxAudioVideo(video: String, audio: String, out: String): String =
        "-y -i \"$video\" -i \"$audio\" -c:v copy -c:a aac -shortest \"$out\""
}
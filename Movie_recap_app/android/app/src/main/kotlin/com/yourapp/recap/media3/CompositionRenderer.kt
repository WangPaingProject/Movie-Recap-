package com.yourapp.recap.media3

import android.content.Context
import com.arthenica.ffmpegkit.FFmpegKit
import com.arthenica.ffmpegkit.ReturnCode
import java.io.File

object CompositionRenderer {
    fun render(
        ctx: Context,
        scenePaths: List<String>,
        outputPath: String,
        onProgress: (Int) -> Unit,
        onDone: (Boolean) -> Unit
    ) {
        Thread {
            try {
                if (scenePaths.isEmpty()) {
                    onDone(false)
                    return@Thread
                }

                if (scenePaths.size == 1) {
                    val src = File(scenePaths[0])
                    val dst = File(outputPath)
                    dst.parentFile?.mkdirs()
                    src.copyTo(dst, overwrite = true)
                    onProgress(100)
                    onDone(true)
                    return@Thread
                }

                val listFile = File(ctx.cacheDir, "concat_list.txt")
                listFile.writeText(
                    scenePaths.joinToString("\n") { "file '$it'" }
                )

                val cmd =
                    "-y -f concat -safe 0 -i \"${listFile.absolutePath}\" -c copy \"$outputPath\""

                val session = FFmpegKit.execute(cmd)
                val ok = ReturnCode.isSuccess(session.returnCode)
                onProgress(100)
                onDone(ok)
            } catch (e: Exception) {
                onDone(false)
            }
        }.start()
    }
}

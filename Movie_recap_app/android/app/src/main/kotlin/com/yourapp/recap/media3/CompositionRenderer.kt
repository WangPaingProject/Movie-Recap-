package com.yourapp.recap.media3

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import java.io.File

@OptIn(UnstableApi::class)
object CompositionRenderer {
    fun render(
        ctx: Context,
        scenePaths: List<String>,
        outputPath: String,
        onProgress: (Int) -> Unit,
        onDone: (Boolean) -> Unit
    ) {
        val items = scenePaths.map { path ->
            EditedMediaItem.Builder(MediaItem.fromUri(File(path).toUri())).build()
        }
        val sequence = EditedMediaItemSequence.Builder(items).build()
        val composition: Composition = Composition.Builder(listOf(sequence)).build()

        val transformer = Transformer.Builder(ctx)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, result: ExportResult) {
                    onProgress(100)
                    onDone(true)
                }
                override fun onError(
                    composition: Composition,
                    result: ExportResult,
                    ex: ExportException
                ) {
                    onDone(false)
                }
            })
            .build()

        val handler = Handler(Looper.getMainLooper())
        val holder = ProgressHolder()
        val poll = object : Runnable {
            override fun run() {
                val state = transformer.getProgress(holder)
                if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                    onProgress(holder.progress)
                }
                handler.postDelayed(this, 300)
            }
        }
        handler.post(poll)

        // Explicit cast to Composition avoids overload ambiguity
        transformer.start(composition as Composition, outputPath)
    }
}

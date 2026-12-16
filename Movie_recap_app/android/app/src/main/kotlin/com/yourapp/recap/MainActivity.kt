package com.yourapp.recap

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import com.yourapp.recap.ffmpeg.FfmpegBridge
import com.yourapp.recap.ffmpeg.SilenceDetector
import com.yourapp.recap.media3.CompositionRenderer
import com.yourapp.recap.media3.ProgressChannel
import com.yourapp.recap.onnx.NaraVoiceEngine

class MainActivity : FlutterActivity() {
    private lateinit var voice: NaraVoiceEngine

    override fun configureFlutterEngine(fe: FlutterEngine) {
        super.configureFlutterEngine(fe)
        voice = NaraVoiceEngine(applicationContext)

        MethodChannel(fe.dartExecutor.binaryMessenger, "recap/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ffmpeg" -> {
                        val cmd = call.argument<String>("cmd")!!
                        FfmpegBridge.execute(cmd,
                            { p -> ProgressChannel.progress(p) },
                            { ok, _ ->
                                ProgressChannel.done(ok, "")
                                result.success(ok)
                            })
                    }
                    "detectSilence" -> {
                        val path = call.argument<String>("path")!!
                        val noise = call.argument<Int>("noise") ?: -50
                        val dur = call.argument<Double>("duration") ?: 2.0
                        val json = SilenceDetector.detect(path, noise, dur)
                        result.success(json)
                    }
                    "voice" -> {
                        try {
                            val text = call.argument<String>("text")!!
                            val spk = call.argument<Int>("speaker")!!
                            val speed = (call.argument<Double>("speed") ?: 1.0).toFloat()
                            val path = voice.synthesizeCached(text, spk, speed)
                            result.success(path)
                        } catch (e: Exception) {
                            result.success("")
                        }
                    }
                    "renderComposition" -> {
                        val scenes = call.argument<List<String>>("scenes")!!
                        val out = call.argument<String>("output")!!
                        CompositionRenderer.render(
                            applicationContext, scenes, out,
                            { p -> ProgressChannel.progress(p) },
                            { ok ->
                                ProgressChannel.done(ok, out)
                                result.success(ok)
                            }
                        )
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(fe.dartExecutor.binaryMessenger, "recap/progress")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    ProgressChannel.setSink(sink)
                }
                override fun onCancel(args: Any?) {
                    ProgressChannel.setSink(null)
                }
            })
    }
}

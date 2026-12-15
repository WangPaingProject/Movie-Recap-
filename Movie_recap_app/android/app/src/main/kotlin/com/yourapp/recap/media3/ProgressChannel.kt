package com.yourapp.recap.media3

import io.flutter.plugin.common.EventChannel

object ProgressChannel {
    private var sink: EventChannel.EventSink? = null

    fun setSink(s: EventChannel.EventSink?) { sink = s }

    fun progress(percent: Int) {
        sink?.success(percent.coerceIn(0, 100))
    }

    fun done(success: Boolean, path: String) {
        sink?.success(mapOf(
            "done" to true,
            "success" to success,
            "path" to path
        ))
    }

    fun error(msg: String) {
        sink?.error("RECAP_ERROR", msg, null)
    }
}
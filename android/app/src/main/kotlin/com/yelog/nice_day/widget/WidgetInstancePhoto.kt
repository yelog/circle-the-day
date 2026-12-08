package com.yelog.nice_day.widget

import java.security.MessageDigest

internal data class PreparedWidgetPhoto(
    val id: String,
    val tone: WidgetBackgroundTone,
    val scrim: Int,
    val bytes: ByteArray,
)

internal object WidgetInstancePhoto {
    fun prepare(input: ByteArray): PreparedWidgetPhoto {
        return fromPrepared(WidgetBackgroundImage.preparePhoto(input))
    }

    fun prepareForPicker(input: ByteArray): PreparedWidgetPhoto {
        return fromPrepared(WidgetBackgroundImage.preparePickedPhoto(input))
    }

    private fun fromPrepared(prepared: PreparedWidgetImage): PreparedWidgetPhoto {
        return PreparedWidgetPhoto(
            id = "photo-${sha256(prepared.bytes)}",
            tone = prepared.tone,
            scrim = prepared.scrim,
            bytes = prepared.bytes,
        )
    }

    fun background(photo: PreparedWidgetPhoto): WidgetBackground =
        WidgetBackground(
            id = photo.id,
            tone = photo.tone,
            scrim = photo.scrim,
        )

    private fun sha256(bytes: ByteArray): String =
        MessageDigest
            .getInstance("SHA-256")
            .digest(bytes)
            .joinToString("") { "%02x".format(it.toInt() and 0xFF) }
}

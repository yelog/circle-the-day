package com.yelog.nice_day.widget

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.max
import kotlin.math.roundToInt

internal object WidgetBackgroundImage {
    const val MAX_INPUT_BYTES = 5 * 1024 * 1024
    const val MAX_INPUT_EDGE = 1024
    const val MAX_WIDGET_EDGE = 480

    fun isSupportedFormat(bytes: ByteArray): Boolean {
        val isPng =
            bytes.size >= PNG_SIGNATURE.size &&
                PNG_SIGNATURE.indices.all { bytes[it] == PNG_SIGNATURE[it] }
        val isJpeg =
            bytes.size >= 3 &&
                bytes[0] == 0xFF.toByte() &&
                bytes[1] == 0xD8.toByte() &&
                bytes[2] == 0xFF.toByte()
        return isPng || isJpeg
    }

    fun prepareForStorage(bytes: ByteArray): ByteArray {
        require(bytes.isNotEmpty()) { "Widget background image is empty" }
        require(bytes.size <= MAX_INPUT_BYTES) {
            "Widget background image exceeds 5 MiB"
        }
        require(isSupportedFormat(bytes)) {
            "Widget background image must be PNG or JPEG"
        }

        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0) {
            "Widget background image could not be decoded"
        }
        require(max(bounds.outWidth, bounds.outHeight) <= MAX_INPUT_EDGE) {
            "Widget background image long edge exceeds 1024 px"
        }

        val decodeOptions =
            BitmapFactory.Options().apply {
                inSampleSize = calculateSampleSize(bounds.outWidth, bounds.outHeight)
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
        val decoded =
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decodeOptions)
                ?: throw IllegalArgumentException(
                    "Widget background image could not be decoded",
                )

        val prepared = limitLongEdge(decoded)
        val format =
            if (prepared.hasAlpha()) {
                Bitmap.CompressFormat.PNG
            } else {
                Bitmap.CompressFormat.JPEG
            }
        val output = ByteArrayOutputStream()
        check(
            prepared.compress(
                format,
                if (format == Bitmap.CompressFormat.PNG) 100 else 92,
                output,
            ),
        ) {
            "Widget background image could not be encoded"
        }
        val result = output.toByteArray()
        require(result.size <= MAX_INPUT_BYTES) {
            "Prepared widget background image exceeds 5 MiB"
        }
        return result
    }

    fun loadForWidget(file: File): Bitmap? {
        if (!file.isFile) return null

        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        BitmapFactory.decodeFile(file.absolutePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        val options =
            BitmapFactory.Options().apply {
                inSampleSize = calculateSampleSize(bounds.outWidth, bounds.outHeight)
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
        val decoded = BitmapFactory.decodeFile(file.absolutePath, options) ?: return null
        return limitLongEdge(decoded)
    }

    private fun calculateSampleSize(width: Int, height: Int): Int {
        var sample = 1
        while (max(width / (sample * 2), height / (sample * 2)) >= MAX_WIDGET_EDGE) {
            sample *= 2
        }
        return sample
    }

    private fun limitLongEdge(bitmap: Bitmap): Bitmap {
        val longEdge = max(bitmap.width, bitmap.height)
        if (longEdge <= MAX_WIDGET_EDGE) return bitmap

        val scale = MAX_WIDGET_EDGE.toFloat() / longEdge
        val width = max(1, (bitmap.width * scale).roundToInt())
        val height = max(1, (bitmap.height * scale).roundToInt())
        val scaled = Bitmap.createScaledBitmap(bitmap, width, height, true)
        if (scaled !== bitmap) {
            bitmap.recycle()
        }
        return scaled
    }

    private val PNG_SIGNATURE =
        byteArrayOf(
            0x89.toByte(),
            0x50,
            0x4E,
            0x47,
            0x0D,
            0x0A,
            0x1A,
            0x0A,
        )
}

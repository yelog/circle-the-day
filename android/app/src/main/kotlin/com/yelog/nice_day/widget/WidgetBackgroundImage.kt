package com.yelog.nice_day.widget

import android.content.Context
import android.content.res.AssetManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Build
import androidx.annotation.RequiresApi
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

internal data class PreparedWidgetImage(
    val bytes: ByteArray,
    val tone: WidgetBackgroundTone,
    val scrim: Int,
)

internal object WidgetBackgroundImage {
    const val MAX_INPUT_BYTES = 5 * 1024 * 1024
    const val MAX_PICK_BYTES = 64 * 1024 * 1024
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
        return preparePhoto(bytes).bytes
    }

    fun preparePhoto(bytes: ByteArray): PreparedWidgetImage {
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

        return prepareBitmap(decoded)
    }

    fun preparePickedPhoto(bytes: ByteArray): PreparedWidgetImage {
        require(bytes.isNotEmpty()) { "Widget photo is empty" }
        require(bytes.size <= MAX_PICK_BYTES) {
            "Widget photo exceeds 64 MiB"
        }
        val decoded =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                decodePickedPhoto(bytes)
            } else {
                decodePickedPhotoLegacy(bytes)
            }
        return prepareBitmap(decoded)
    }

    @RequiresApi(Build.VERSION_CODES.P)
    private fun decodePickedPhoto(bytes: ByteArray): Bitmap {
        val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
        return ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val sampleSize =
                calculateSampleSize(
                    info.size.width,
                    info.size.height,
                )
            if (sampleSize > 1) {
                decoder.setTargetSampleSize(sampleSize)
            }
        }
    }

    private fun decodePickedPhotoLegacy(bytes: ByteArray): Bitmap {
        val orientation =
            runCatching {
                ExifInterface(ByteArrayInputStream(bytes)).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL,
                )
            }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)
        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0) {
            "Widget photo could not be decoded"
        }
        val options =
            BitmapFactory.Options().apply {
                inSampleSize = calculateSampleSize(bounds.outWidth, bounds.outHeight)
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
        val decoded =
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
                ?: throw IllegalArgumentException(
                    "Widget photo could not be decoded",
                )
        return applyExifOrientation(decoded, orientation)
    }

    internal fun applyExifOrientation(
        bitmap: Bitmap,
        orientation: Int,
    ): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.setScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.setRotate(90f)
                matrix.postScale(-1f, 1f)
            }

            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.setRotate(-90f)
                matrix.postScale(-1f, 1f)
            }

            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.setRotate(-90f)
            else -> return bitmap
        }
        val transformed =
            Bitmap.createBitmap(
                bitmap,
                0,
                0,
                bitmap.width,
                bitmap.height,
                matrix,
                true,
            )
        if (transformed !== bitmap) {
            bitmap.recycle()
        }
        return transformed
    }

    private fun prepareBitmap(bitmap: Bitmap): PreparedWidgetImage {
        val prepared = limitLongEdge(bitmap)
        try {
            val photoTone = photoTone(prepared)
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
            return PreparedWidgetImage(
                bytes = result,
                tone = photoTone.tone,
                scrim = photoTone.scrim,
            )
        } finally {
            if (!prepared.isRecycled) prepared.recycle()
            if (prepared !== bitmap && !bitmap.isRecycled) bitmap.recycle()
        }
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

    fun loadPresetForWidget(
        context: Context,
        id: String,
    ): Bitmap? {
        if (!WidgetBackground.isPresetId(id)) return null
        val assets = context.assets
        for (path in presetAssetPaths(id)) {
            val bitmap = runCatching { decodeAsset(assets, path) }.getOrNull()
            if (bitmap != null) return bitmap
        }
        return null
    }

    private fun decodeAsset(
        assets: AssetManager,
        path: String,
    ): Bitmap? {
        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        assets.open(path).use { input ->
            BitmapFactory.decodeStream(input, null, bounds)
        }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        val options =
            BitmapFactory.Options().apply {
                inSampleSize = calculateSampleSize(bounds.outWidth, bounds.outHeight)
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
        val decoded =
            assets.open(path).use { input ->
                BitmapFactory.decodeStream(input, null, options)
            } ?: return null
        return limitLongEdge(decoded)
    }

    private fun presetAssetPaths(id: String): List<String> =
        listOf(
            "flutter_assets/assets/backgrounds/$id.jpg",
            "assets/backgrounds/$id.jpg",
        )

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

    private fun photoTone(bitmap: Bitmap): PhotoTone {
        val width = bitmap.width
        val height = bitmap.height
        val pixels = IntArray(width * height)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)

        var sum = 0L
        var lowestLuma = 255
        var highestChannel = 0
        for (pixel in pixels) {
            val red = (pixel shr 16) and 0xFF
            val green = (pixel shr 8) and 0xFF
            val blue = pixel and 0xFF
            val luma = (54 * red + 183 * green + 19 * blue) shr 8
            sum += luma
            lowestLuma = min(lowestLuma, luma)
            highestChannel = max(highestChannel, max(red, max(green, blue)))
        }

        val dark = sum < pixels.size.toLong() * 134
        val opacity =
            if (dark) {
                if (highestChannel <= 100) 0.0 else 1.0 - 100.0 / highestChannel
            } else {
                if (lowestLuma >= 183) {
                    0.0
                } else {
                    (183 - lowestLuma).toDouble() / (255 - lowestLuma)
                }
            }
        return PhotoTone(
            tone = if (dark) WidgetBackgroundTone.DARK else WidgetBackgroundTone.LIGHT,
            scrim = max(32, ceil(255 * opacity).toInt()),
        )
    }

    private data class PhotoTone(
        val tone: WidgetBackgroundTone,
        val scrim: Int,
    )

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

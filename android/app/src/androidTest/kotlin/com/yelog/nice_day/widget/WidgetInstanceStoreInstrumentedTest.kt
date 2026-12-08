package com.yelog.nice_day.widget

import android.content.Context
import android.content.ContextWrapper
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Shader
import android.media.ExifInterface
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.ByteArrayOutputStream
import java.io.File
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetInstanceStoreInstrumentedTest {
    private val context =
        InstrumentationRegistry.getInstrumentation().targetContext
    private val firstId = 918_273_645
    private val secondId = 918_273_646

    @Before
    @After
    fun clearTestInstances() {
        WidgetInstanceStore.delete(context, firstId)
        WidgetInstanceStore.delete(context, secondId)
    }

    @Test
    fun storesEachWidgetInstanceIndependentlyAndDeletesOnlyThatInstance() {
        val first =
            WidgetInstanceConfig(
                mainItemId = "past",
                agendaItemIds = listOf("past"),
            )
        val second =
            WidgetInstanceConfig(
                mainItemId = "future",
                agendaItemIds = listOf("future", "lunar"),
            )

        assertTrue(WidgetInstanceStore.save(context, firstId, first))
        assertTrue(WidgetInstanceStore.save(context, secondId, second))
        assertEquals(first, WidgetInstanceStore.load(context, firstId))
        assertEquals(second, WidgetInstanceStore.load(context, secondId))

        assertTrue(WidgetInstanceStore.delete(context, firstId))
        assertEquals(
            WidgetInstanceConfig.default,
            WidgetInstanceStore.load(context, firstId),
        )
        assertEquals(second, WidgetInstanceStore.load(context, secondId))
    }

    @Test
    fun storesIndependentBackgroundsAndDeletesOnlyThatInstancesPhoto() {
        val photo = WidgetInstancePhoto.prepare(photoBytes(Color.rgb(24, 28, 24)))
        assertEquals(WidgetBackgroundTone.DARK, photo.tone)
        val first =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetInstancePhoto.background(photo),
                    ),
            )
        val second =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetBackground.fromPreset(WidgetBackgroundPreset.MOON),
                    ),
            )

        assertTrue(WidgetInstanceStore.save(context, firstId, first, photo))
        assertTrue(WidgetInstanceStore.save(context, secondId, second))

        val photoFile = File(photoDirectory(firstId), "${photo.id}.img")
        assertTrue(photoFile.isFile)
        assertTrue(
            WidgetInstanceStore.hasBackgroundImage(
                context,
                firstId,
                photo.id,
            ),
        )
        assertEquals(first, WidgetInstanceStore.load(context, firstId))
        assertEquals(second, WidgetInstanceStore.load(context, secondId))
        val state = WidgetStore.load(context)
        val firstAppearance =
            WidgetAppearance.resolve(context, state, first.background, firstId)
        val secondAppearance =
            WidgetAppearance.resolve(context, state, second.background, secondId)
        assertNotNull(firstAppearance.image)
        assertEquals(photo.tone, firstAppearance.tone)
        assertNotNull(secondAppearance.image)
        assertEquals(WidgetBackgroundTone.DARK, secondAppearance.tone)

        assertTrue(WidgetInstanceStore.delete(context, firstId))

        assertFalse(photoFile.exists())
        assertFalse(photoDirectory(firstId).exists())
        assertEquals(second, WidgetInstanceStore.load(context, secondId))
    }

    @Test
    fun switchingAwayFromPhotoCleansTheInstanceImage() {
        val photo = WidgetInstancePhoto.prepare(photoBytes(Color.rgb(240, 238, 230)))
        assertEquals(WidgetBackgroundTone.LIGHT, photo.tone)
        val photoConfig =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetInstancePhoto.background(photo),
                    ),
            )

        assertTrue(WidgetInstanceStore.save(context, firstId, photoConfig, photo))
        val photoFile = File(photoDirectory(firstId), "${photo.id}.img")
        assertTrue(photoFile.isFile)

        assertTrue(
            WidgetInstanceStore.save(
                context,
                firstId,
                WidgetInstanceConfig(background = WidgetInstanceBackground.Paper),
            ),
        )
        assertFalse(photoFile.exists())
        assertEquals(
            WidgetInstanceConfig(background = WidgetInstanceBackground.Paper),
            WidgetInstanceStore.load(context, firstId),
        )
    }

    @Test
    fun failedCommitKeepsTheOldPhotoAndRemovesOnlyTheNewOne() {
        val firstPhoto = WidgetInstancePhoto.prepare(photoBytes(Color.rgb(24, 28, 24)))
        val firstConfig =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetInstancePhoto.background(firstPhoto),
                    ),
            )
        assertTrue(WidgetInstanceStore.save(context, firstId, firstConfig, firstPhoto))
        val firstFile = File(photoDirectory(firstId), "${firstPhoto.id}.img")
        assertTrue(firstFile.isFile)

        val secondPhoto = WidgetInstancePhoto.prepare(photoBytes(Color.rgb(240, 238, 230)))
        val secondConfig =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetInstancePhoto.background(secondPhoto),
                    ),
            )
        val secondFile = File(photoDirectory(firstId), "${secondPhoto.id}.img")
        val failingContext = FailingPreferenceContext(context)

        assertFalse(WidgetInstanceStore.save(failingContext, firstId, secondConfig, secondPhoto))

        assertEquals(firstConfig, WidgetInstanceStore.load(context, firstId))
        assertTrue(firstFile.isFile)
        assertFalse(secondFile.exists())
    }

    @Test
    fun failedDeleteKeepsTheConfigurationAndPhoto() {
        val photo = WidgetInstancePhoto.prepare(photoBytes(Color.rgb(24, 28, 24)))
        val config =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetInstancePhoto.background(photo),
                    ),
            )
        assertTrue(WidgetInstanceStore.save(context, firstId, config, photo))
        val photoFile = File(photoDirectory(firstId), "${photo.id}.img")

        assertFalse(
            WidgetInstanceStore.delete(
                FailingPreferenceContext(context),
                firstId,
            ),
        )

        assertEquals(config, WidgetInstanceStore.load(context, firstId))
        assertTrue(photoFile.isFile)
    }

    @Test
    fun highResolutionPickerPhotosAreSampledBeforeStorage() {
        val input = largePhotoBytes(2400, 1600)
        val photo = WidgetInstancePhoto.prepareForPicker(input)
        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        BitmapFactory.decodeByteArray(photo.bytes, 0, photo.bytes.size, bounds)

        assertTrue(bounds.outWidth in 1..WidgetBackgroundImage.MAX_WIDGET_EDGE)
        assertTrue(bounds.outHeight in 1..WidgetBackgroundImage.MAX_WIDGET_EDGE)
        assertTrue(
            WidgetInstanceStore.save(
                context,
                firstId,
                WidgetInstanceConfig(
                    background =
                        WidgetInstanceBackground.Image(
                            WidgetInstancePhoto.background(photo),
                        ),
                ),
                photo,
            ),
        )
        assertTrue(File(photoDirectory(firstId), "${photo.id}.img").isFile)
    }

    @Test
    fun pickerPhotoAppliesExifRotation() {
        val file = File(context.cacheDir, "widget-orientation-${System.nanoTime()}.jpg")
        file.writeBytes(jpegBytes(120, 90))
        try {
            ExifInterface(file.absolutePath).apply {
                setAttribute(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_ROTATE_90.toString(),
                )
                saveAttributes()
            }
            val photo = WidgetInstancePhoto.prepareForPicker(file.readBytes())
            val bounds =
                BitmapFactory.Options().apply {
                    inJustDecodeBounds = true
                }
            BitmapFactory.decodeByteArray(photo.bytes, 0, photo.bytes.size, bounds)

            assertEquals(90, bounds.outWidth)
            assertEquals(120, bounds.outHeight)
        } finally {
            file.delete()
        }
    }

    @Test
    fun legacyOrientationMatrixRotatesTheBitmap() {
        val bitmap = Bitmap.createBitmap(3, 1, Bitmap.Config.ARGB_8888)
        bitmap.eraseColor(Color.WHITE)
        val rotated =
            WidgetBackgroundImage.applyExifOrientation(
                bitmap,
                ExifInterface.ORIENTATION_ROTATE_90,
            )

        assertEquals(1, rotated.width)
        assertEquals(3, rotated.height)
        rotated.recycle()
    }

    @Test
    fun pickerPhotoAcceptsWebP() {
        val photo = WidgetInstancePhoto.prepareForPicker(webpBytes(80, 60))
        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        BitmapFactory.decodeByteArray(photo.bytes, 0, photo.bytes.size, bounds)

        assertEquals(80, bounds.outWidth)
        assertEquals(60, bounds.outHeight)
    }

    @Test
    fun pickerPhotoAcceptsHeif() {
        val bytes =
            InstrumentationRegistry
                .getInstrumentation()
                .context
                .assets
                .open("widget-test.heic")
                .use { it.readBytes() }
        val photo = WidgetInstancePhoto.prepareForPicker(bytes)
        val bounds =
            BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
        BitmapFactory.decodeByteArray(photo.bytes, 0, photo.bytes.size, bounds)

        assertTrue(bounds.outWidth > 0)
        assertTrue(bounds.outHeight > 0)
    }

    private fun photoDirectory(appWidgetId: Int): File =
        File(
            File(context.filesDir, "widget-instance-backgrounds"),
            appWidgetId.toString(),
        )

    private fun photoBytes(color: Int): ByteArray {
        val bitmap = Bitmap.createBitmap(120, 90, Bitmap.Config.ARGB_8888)
        bitmap.eraseColor(color)
        val output = ByteArrayOutputStream()
        assertTrue(bitmap.compress(Bitmap.CompressFormat.PNG, 100, output))
        bitmap.recycle()
        return output.toByteArray()
    }

    private fun largePhotoBytes(
        width: Int,
        height: Int,
    ): ByteArray {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawPaint(
            Paint().apply {
                shader =
                    LinearGradient(
                        0f,
                        0f,
                        width.toFloat(),
                        height.toFloat(),
                        intArrayOf(
                            0xFF2E5D62.toInt(),
                            0xFFD4A35C.toInt(),
                            0xFF7A3E32.toInt(),
                        ),
                        null,
                        Shader.TileMode.CLAMP,
                    )
            },
        )
        val output = ByteArrayOutputStream()
        assertTrue(bitmap.compress(Bitmap.CompressFormat.JPEG, 90, output))
        bitmap.recycle()
        return output.toByteArray()
    }

    @Suppress("DEPRECATION")
    private fun jpegBytes(
        width: Int,
        height: Int,
    ): ByteArray {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        bitmap.eraseColor(Color.rgb(46, 93, 98))
        val output = ByteArrayOutputStream()
        assertTrue(bitmap.compress(Bitmap.CompressFormat.JPEG, 90, output))
        bitmap.recycle()
        return output.toByteArray()
    }

    @Suppress("DEPRECATION")
    private fun webpBytes(
        width: Int,
        height: Int,
    ): ByteArray {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        bitmap.eraseColor(Color.rgb(212, 163, 92))
        val output = ByteArrayOutputStream()
        assertTrue(bitmap.compress(Bitmap.CompressFormat.WEBP, 90, output))
        bitmap.recycle()
        return output.toByteArray()
    }

    private class FailingPreferenceContext(base: Context) : ContextWrapper(base) {
        override fun getSharedPreferences(
            name: String?,
            mode: Int,
        ): SharedPreferences =
            FailingPreferences(
                super.getSharedPreferences(name, mode),
            )
    }

    private class FailingPreferences(
        private val delegate: SharedPreferences,
    ) : SharedPreferences by delegate {
        override fun edit(): SharedPreferences.Editor = FailingEditor(delegate.edit())
    }

    private class FailingEditor(
        private val delegate: SharedPreferences.Editor,
    ) : SharedPreferences.Editor by delegate {
        override fun putString(
            key: String?,
            value: String?,
        ): SharedPreferences.Editor {
            delegate.putString(key, value)
            return this
        }

        override fun remove(key: String?): SharedPreferences.Editor {
            delegate.remove(key)
            return this
        }

        override fun commit(): Boolean = false

        override fun apply() = Unit
    }
}

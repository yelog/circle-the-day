package com.yelog.nice_day.widget

import android.content.Context
import android.content.ContextWrapper
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.ColorDrawable
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.TextView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.yelog.nice_day.R
import java.io.ByteArrayOutputStream
import java.io.File
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetBackgroundInstrumentedTest {
    private val context =
        InstrumentationRegistry.getInstrumentation().targetContext
    private val today = CalendarDate(2026, 12, 7)

    @Before
    fun resetToPaper() {
        assertTrue(WidgetStore.save(context, paperPayload()))
    }

    @After
    fun restorePaper() {
        WidgetInstanceStore.delete(context, presetInstanceId)
        WidgetInstanceStore.delete(context, photoInstanceId)
        WidgetStore.save(context, paperPayload())
    }

    @Test
    fun storesImagePrivatelyAndRendersItOnTheMainCard() {
        val raw = payload(photoId, WidgetBackgroundTone.DARK, 128)

        assertTrue(WidgetStore.save(context, raw, imageBytes()))

        val state = WidgetStore.load(context)
        val appearance = WidgetAppearance.resolve(context, state)
        val bitmap = requireNotNull(appearance.image)
        assertEquals(480, maxOf(bitmap.width, bitmap.height))
        assertEquals(0x80, (appearance.scrimColor() ushr 24) and 0xFF)

        val content = buildWidgetContent(state.main, today)
        val views =
            NiceDayWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                appearance = appearance,
                height = 220,
            ).apply(context, FrameLayout(context))

        val image = views.findViewById<ImageView>(R.id.widget_background_image)
        val scrim = views.findViewById<View>(R.id.widget_background_scrim)
        val title = views.findViewById<TextView>(R.id.widget_title)

        assertEquals(View.VISIBLE, image.visibility)
        assertEquals(View.VISIBLE, scrim.visibility)
        assertTrue(image.drawable is BitmapDrawable)
        assertEquals(0x80000000.toInt(), (scrim.background as ColorDrawable).color)
        assertEquals(0xFFFFFCF3.toInt(), title.currentTextColor)
        assertEquals(content.accessibleText, views.contentDescription)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, image.importantForAccessibility)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, scrim.importantForAccessibility)
    }

    @Test
    fun rendersImageAndAccessibleRowsOnTheAgenda() {
        val raw = agendaPayload(photoId, WidgetBackgroundTone.LIGHT, 96)
        assertTrue(WidgetStore.save(context, raw, imageBytes()))

        val state = WidgetStore.load(context)
        val appearance = WidgetAppearance.resolve(context, state)
        val content = buildAgendaContent(state.agenda, today)
        val views =
            AgendaWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                heightDp = 250,
                fontScale = 1f,
                appearance = appearance,
            ).apply(context, FrameLayout(context))

        val image = views.findViewById<ImageView>(R.id.agenda_widget_background_image)
        val scrim = views.findViewById<View>(R.id.agenda_widget_background_scrim)
        val description = views.contentDescription.toString()

        assertEquals(View.VISIBLE, image.visibility)
        assertEquals(View.VISIBLE, scrim.visibility)
        assertEquals(0x60FFFFFF, (scrim.background as ColorDrawable).color)
        assertTrue(description.startsWith("日子，共 2 项"))
        assertTrue(description.contains("冬季旅行"))
        assertTrue(description.contains("今天"))
    }

    @Test
    fun missingImageFallsBackToPaperColorsAndHidesTheLayer() {
        val raw = payload(photoId, WidgetBackgroundTone.DARK, 128)
        assertTrue(WidgetStore.save(context, raw, imageBytes()))
        imageFiles().forEach { it.delete() }

        val state = WidgetStore.load(context)
        val appearance = WidgetAppearance.resolve(context, state)
        assertNull(appearance.image)
        assertEquals(context.getColor(R.color.widget_ink), appearance.palette.primary)

        val content = buildWidgetContent(state.main, today)
        val views =
            NiceDayWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                appearance = appearance,
                height = 220,
            ).apply(context, FrameLayout(context))
        val image = views.findViewById<ImageView>(R.id.widget_background_image)
        val scrim = views.findViewById<View>(R.id.widget_background_scrim)
        val title = views.findViewById<TextView>(R.id.widget_title)

        assertEquals(View.GONE, image.visibility)
        assertEquals(View.GONE, scrim.visibility)
        assertEquals(context.getColor(R.color.widget_ink), title.currentTextColor)
    }

    @Test
    fun failedImageUpdatePreservesThePreviousStateAndFile() {
        val raw = payload(photoId, WidgetBackgroundTone.DARK, 128)
        assertTrue(WidgetStore.save(context, raw, imageBytes()))
        val previousBytes = imageFile(photoId).readBytes()

        assertThrows(IllegalArgumentException::class.java) {
            WidgetStore.save(
                context,
                payload(photoId, WidgetBackgroundTone.LIGHT, 40),
                byteArrayOf(1, 2, 3),
            )
        }

        val state = WidgetStore.load(context)
        assertEquals(WidgetBackgroundTone.DARK, state.background?.tone)
        assertEquals(128, state.background?.scrim)
        assertTrue(previousBytes.contentEquals(imageFile(photoId).readBytes()))
    }

    @Test
    fun failedPreferenceCommitKeepsOldJsonAndImageAndRemovesTheNewOrphan() {
        val raw = payload(photoId, WidgetBackgroundTone.DARK, 128)
        assertTrue(WidgetStore.save(context, raw, imageBytes()))
        val previousBytes = imageFile(photoId).readBytes()
        val failingContext = FailingPreferenceContext(context)

        assertTrue(
            !WidgetStore.save(
                failingContext,
                payload(firstPhotoId, WidgetBackgroundTone.LIGHT, 40),
                imageBytes(),
            ),
        )

        val state = WidgetStore.load(context)
        assertEquals(WidgetBackgroundTone.DARK, state.background?.tone)
        assertEquals(128, state.background?.scrim)
        assertTrue(previousBytes.contentEquals(imageFile(photoId).readBytes()))
        assertTrue(!imageFile(firstPhotoId).exists())
    }

    @Test
    fun paperAndReplacementUpdatesCleanupInactiveImages() {
        assertTrue(WidgetStore.save(context, payload(firstPhotoId, WidgetBackgroundTone.LIGHT, 80), imageBytes()))
        assertTrue(imageFile(firstPhotoId).isFile)

        assertTrue(WidgetStore.save(context, payload(secondPhotoId, WidgetBackgroundTone.DARK, 80), imageBytes()))
        assertTrue(!imageFile(firstPhotoId).exists())
        assertTrue(imageFile(secondPhotoId).isFile)

        assertTrue(WidgetStore.save(context, paperPayload()))
        assertTrue(imageFiles().isEmpty())
        assertNull(WidgetStore.load(context).background)
    }

    @Test
    fun resolvesPresetAndPaperBackgroundsPerInstance() {
        val state = WidgetStore.load(context)
        val content = buildWidgetContent(state.main, today)
        val presetConfig =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetBackground.fromPreset(WidgetBackgroundPreset.MOON),
                    ),
            )
        val paperConfig =
            WidgetInstanceConfig(background = WidgetInstanceBackground.Paper)

        val preset =
            WidgetAppearance.resolve(
                context,
                state,
                presetConfig.background,
                presetInstanceId,
            )
        val paper =
            WidgetAppearance.resolve(
                context,
                state,
                paperConfig.background,
                presetInstanceId,
            )
        assertEquals(WidgetBackgroundTone.DARK, preset.tone)
        assertEquals(65, preset.scrim)
        assertNotNull(preset.image)
        assertEquals(0x41000000, preset.scrimColor())
        assertNull(paper.image)
        assertEquals(context.getColor(R.color.widget_ink), paper.palette.primary)

        val presetViews =
            NiceDayWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                appearance = preset,
                height = 220,
            ).apply(context, FrameLayout(context))
        val paperViews =
            NiceDayWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                appearance = paper,
                height = 220,
            ).apply(context, FrameLayout(context))
        assertEquals(
            View.VISIBLE,
            presetViews.findViewById<View>(R.id.widget_background_image).visibility,
        )
        assertEquals(
            View.GONE,
            paperViews.findViewById<View>(R.id.widget_background_image).visibility,
        )
    }

    @Test
    fun rendersAnInstancePhotoOnBothWidgetTypes() {
        val state = WidgetStore.load(context)
        val photo = WidgetInstancePhoto.prepare(imageBytes())
        val config =
            WidgetInstanceConfig(
                background =
                    WidgetInstanceBackground.Image(
                        WidgetInstancePhoto.background(photo),
                    ),
            )
        assertTrue(
            WidgetInstanceStore.save(
                context,
                photoInstanceId,
                config,
                photo,
            ),
        )
        val appearance =
            WidgetAppearance.resolve(
                context,
                state,
                config.background,
                photoInstanceId,
            )
        assertEquals(photo.tone, appearance.tone)
        assertEquals(photo.scrim, appearance.scrim)
        assertNotNull(appearance.image)

        val mainViews =
            NiceDayWidgetProvider.buildRemoteViews(
                context = context,
                content = buildWidgetContent(state.main, today),
                appearance = appearance,
                height = 220,
            ).apply(context, FrameLayout(context))
        val agendaViews =
            AgendaWidgetProvider.buildRemoteViews(
                context = context,
                content = buildAgendaContent(state.agenda, today),
                heightDp = 250,
                fontScale = 1f,
                appearance = appearance,
            ).apply(context, FrameLayout(context))

        assertEquals(
            View.VISIBLE,
            mainViews.findViewById<View>(R.id.widget_background_image).visibility,
        )
        assertEquals(
            View.VISIBLE,
            agendaViews.findViewById<View>(R.id.agenda_widget_background_image).visibility,
        )
    }

    @Test
    fun missingInitialSnapshotUsesMoonNight() {
        val appearance =
            WidgetAppearance.resolve(
                context,
                WidgetState.empty,
            )

        assertEquals(WidgetBackgroundTone.DARK, appearance.tone)
        assertEquals(65, appearance.scrim)
        assertNotNull(appearance.image)
        assertEquals(0x41000000, appearance.scrimColor())
    }

    private fun payload(
        id: String,
        tone: WidgetBackgroundTone,
        scrim: Int,
    ): String =
        """
        {
          "version": 2,
          "main": {
            "kind": "countdown",
            "title": "冬日旅行",
            "date": "2026-12-20"
          },
          "agenda": [
            {
              "kind": "countdown",
              "title": "冬日旅行",
              "date": "2026-12-20"
            }
          ],
          "background": {
            "id": "$id",
            "tone": "${tone.wireName}",
            "scrim": $scrim
          }
        }
        """.trimIndent()

    private fun agendaPayload(
        id: String,
        tone: WidgetBackgroundTone,
        scrim: Int,
    ): String =
        """
        {
          "version": 2,
          "main": {"kind": "year"},
          "agenda": [
            {
              "kind": "countdown",
              "title": "冬季旅行",
              "date": "2026-12-07"
            },
            {
              "kind": "countdown",
              "title": "读书会",
              "date": "2026-12-12"
            }
          ],
          "background": {
            "id": "$id",
            "tone": "${tone.wireName}",
            "scrim": $scrim
          }
        }
        """.trimIndent()

    private fun paperPayload(): String =
        """
        {
          "version": 2,
          "main": {"kind": "year"},
          "agenda": []
        }
        """.trimIndent()

    private fun imageBytes(): ByteArray {
        val bitmap = Bitmap.createBitmap(1000, 600, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint =
            Paint().apply {
                shader =
                    LinearGradient(
                        0f,
                        0f,
                        bitmap.width.toFloat(),
                        bitmap.height.toFloat(),
                        intArrayOf(0xFF2E5D62.toInt(), 0xFFD4A35C.toInt(), 0xFF7A3E32.toInt()),
                        null,
                        Shader.TileMode.CLAMP,
                    )
            }
        canvas.drawRect(0f, 0f, bitmap.width.toFloat(), bitmap.height.toFloat(), paint)
        val output = ByteArrayOutputStream()
        assertTrue(bitmap.compress(Bitmap.CompressFormat.PNG, 100, output))
        bitmap.recycle()
        return output.toByteArray()
    }

    private fun imageFiles(): List<File> =
        File(context.filesDir, "widget-backgrounds")
            .listFiles()
            .orEmpty()
            .filter { it.isFile && it.name.endsWith(".img") }

    private fun imageFile(id: String): File =
        File(File(context.filesDir, "widget-backgrounds"), "$id.img")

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

        override fun commit(): Boolean = false

        override fun apply() = Unit
    }

    companion object {
        private val photoId = "photo-" + "a".repeat(64)
        private val firstPhotoId = "photo-" + "b".repeat(64)
        private val secondPhotoId = "photo-" + "c".repeat(64)
        private const val presetInstanceId = 918_273_647
        private const val photoInstanceId = 918_273_648
    }
}

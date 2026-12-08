package com.yelog.nice_day.widget

import org.json.JSONObject
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetBackgroundTest {
    private val photoId = "photo-" + "a".repeat(64)

    @Test
    fun parsesPresetAndPhotoBackgroundsInVersionTwo() {
        val state =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "main": {"kind": "year"},
                  "agenda": [],
                  "background": {
                    "id": "coast",
                    "tone": "dark",
                    "scrim": 168
                  }
                }
                """.trimIndent(),
            )

        assertEquals(
            WidgetBackground(
                id = "coast",
                tone = WidgetBackgroundTone.DARK,
                scrim = 168,
            ),
            state.background,
        )

        val photo =
            WidgetBackground.parse(
                JSONObject(
                    """{"id":"$photoId","tone":"light","scrim":255}""",
                ),
            )
        assertEquals(photoId, photo.id)
        assertEquals(WidgetBackgroundTone.LIGHT, photo.tone)
        assertEquals(255, photo.scrim)
    }

    @Test
    fun backgroundIsOptionalAndVersionOneKeepsItsLegacyShape() {
        val noBackground =
            WidgetState.parse(
                """{"version":2,"main":{"kind":"year"},"agenda":[]}""",
            )
        val versionOne =
            WidgetState.parse(
                """{"kind":"countdown","title":"旅行","date":"2026-12-20"}""",
            )
        val explicitNull =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "main": {"kind": "year"},
                  "agenda": [],
                  "background": null
                }
                """.trimIndent(),
            )

        assertNull(noBackground.background)
        assertNull(versionOne.background)
        assertNull(explicitNull.background)
    }

    @Test
    fun rejectsUnsupportedBackgroundIdsTonesAndScrims() {
        val invalidIds =
            listOf(
                "",
                "Mist",
                "mist ",
                "../moon",
                "photo-${"A".repeat(64)}",
                "photo-${"a".repeat(63)}",
                "photo-${"a".repeat(65)}",
            )
        for (id in invalidIds) {
            assertThrows(IllegalArgumentException::class.java) {
                WidgetBackground.parse(
                    JSONObject("""{"id":"$id","tone":"light","scrim":80}"""),
                )
            }
        }

        assertThrows(IllegalArgumentException::class.java) {
            WidgetBackground.parse(
                JSONObject(
                    """{"id":"mist","tone":"sepia","scrim":80}""",
                ),
            )
        }
        for (scrim in listOf("-1", "256", "12.5", "\"80\"")) {
            assertThrows(IllegalArgumentException::class.java) {
                WidgetBackground.parse(
                    JSONObject(
                        """{"id":"mist","tone":"light","scrim":$scrim}""",
                    ),
                )
            }
        }
    }

    @Test
    fun rejectsMalformedBackgroundContainers() {
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "main": {"kind": "year"},
                  "agenda": [],
                  "background": "mist"
                }
                """.trimIndent(),
            )
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "main": {"kind": "year"},
                  "agenda": [],
                  "background": {"id": "mist", "tone": "light"}
                }
                """.trimIndent(),
            )
        }
    }

    @Test
    fun parsesStringAndImageMethodChannelArguments() {
        val raw =
            """{"version":2,"main":{"kind":"year"},"agenda":[]}"""
        val image = byteArrayOf(0x01, 0x02)

        val paper = WidgetUpdateRequest.parse(raw)
        val photo =
            WidgetUpdateRequest.parse(
                mapOf(
                    "json" to raw,
                    "image" to image,
                ),
            )

        assertEquals(raw, paper.rawJson)
        assertNull(paper.image)
        assertEquals(raw, photo.rawJson)
        assertArrayEquals(image, photo.image)
    }

    @Test
    fun rejectsMalformedMethodChannelArguments() {
        assertThrows(IllegalArgumentException::class.java) {
            WidgetUpdateRequest.parse(null)
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetUpdateRequest.parse(mapOf("json" to 1, "image" to byteArrayOf(1)))
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetUpdateRequest.parse(mapOf("json" to "{}"))
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetUpdateRequest.parse(
                mapOf("json" to "{}", "image" to byteArrayOf()),
            )
        }
    }

    @Test
    fun imageFormatsOnlyAcceptPngAndJpegPixels() {
        val png =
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
        val jpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte())

        assertTrue(WidgetBackgroundImage.isSupportedFormat(png))
        assertTrue(WidgetBackgroundImage.isSupportedFormat(jpeg))
        assertTrue(!WidgetBackgroundImage.isSupportedFormat(byteArrayOf(1, 2, 3)))
    }

    @Test
    fun imagePaletteAndScrimUseTheRequestedValues() {
        val light = WidgetPalette.forImage(WidgetBackgroundTone.LIGHT)
        val dark = WidgetPalette.forImage(WidgetBackgroundTone.DARK)

        assertEquals(0xFF20241F.toInt(), light.primary)
        assertEquals(0xFF343A32.toInt(), light.secondary)
        assertEquals(0xFF772F23.toInt(), light.accent)
        assertEquals(0xFFFFFCF3.toInt(), dark.primary)
        assertEquals(0xFFF5F0E5.toInt(), dark.secondary)
        assertEquals(0xFFFFEBCB.toInt(), dark.accent)

        assertEquals(0x80FFFFFF.toInt(), backgroundScrimColor(WidgetBackgroundTone.LIGHT, 128))
        assertEquals(0x55000000, backgroundScrimColor(WidgetBackgroundTone.DARK, 85))
    }
}

package com.yelog.nice_day.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetInstanceConfigTest {
    private val state =
        WidgetState.parse(
            """
            {
              "version": 2,
              "main": {
                "id": "future",
                "kind": "countdown",
                "title": "未来",
                "date": "2026-12-20"
              },
              "agenda": [
                {
                  "id": "past",
                  "kind": "countdown",
                  "title": "过去",
                  "date": "2026-12-01"
                },
                {
                  "id": "future",
                  "kind": "countdown",
                  "title": "未来",
                  "date": "2026-12-20"
                },
                {
                  "id": "lunar",
                  "kind": "lunar",
                  "title": "农历",
                  "dates": ["2026-12-09"]
                }
              ]
            }
            """.trimIndent(),
        )

    @Test
    fun keepsSnapshotIdsAndDefaultsToHomeMainAndAllAgendaItems() {
        assertEquals(listOf("past", "future", "lunar"), state.agenda.map { it.id })
        assertEquals("future", resolveMainConfig(state, WidgetInstanceConfig.default)?.id)
        assertEquals(
            listOf("past", "future", "lunar"),
            resolveAgendaConfigs(state, WidgetInstanceConfig.default).map { it.id },
        )
    }

    @Test
    fun selectsPastOrFutureItemsPerMainAndAgendaInstance() {
        val pastMain =
            resolveMainConfig(
                state,
                WidgetInstanceConfig(mainItemId = "past"),
            )
        val subset =
            resolveAgendaConfigs(
                state,
                WidgetInstanceConfig(agendaItemIds = listOf("lunar", "past")),
            )
        val content = buildAgendaContent(subset, CalendarDate(2026, 12, 7))
        val otherMain =
            resolveMainConfig(
                state,
                WidgetInstanceConfig(mainItemId = "lunar"),
            )

        assertEquals("past", pastMain?.id)
        assertEquals("已过", buildWidgetContent(pastMain, CalendarDate(2026, 12, 7)).eyebrow)
        assertEquals(listOf("past", "lunar"), subset.map { it.id })
        assertEquals(listOf("农历", "过去"), content.rows.map { it.title })
        assertTrue(content.rows.last().isPast)
        assertEquals("lunar", otherMain?.id)
        assertNotEquals(pastMain?.id, otherMain?.id)
    }

    @Test
    fun missingSelectionsFallBackWithoutResettingOtherChoices() {
        val missingMain =
            resolveMainConfig(
                state,
                WidgetInstanceConfig(mainItemId = "removed"),
            )
        val partialAgenda =
            resolveAgendaConfigs(
                state,
                WidgetInstanceConfig(agendaItemIds = listOf("removed", "past")),
            )
        val emptyAgenda =
            resolveAgendaConfigs(
                state,
                WidgetInstanceConfig(agendaItemIds = listOf("removed")),
            )

        assertEquals("future", missingMain?.id)
        assertEquals(listOf("past"), partialAgenda.map { it.id })
        assertTrue(emptyAgenda.isEmpty())
    }

    @Test
    fun emptyAgendaSelectionFallsBackToAll() {
        val custom =
            WidgetInstanceConfig(
                mainItemId = "future",
                agendaItemIds = listOf("past", "lunar", "past"),
            )
        val empty = WidgetInstanceConfig(agendaItemIds = emptyList())

        assertEquals(
            WidgetInstanceConfig(
                mainItemId = "future",
                agendaItemIds = listOf("past", "lunar"),
            ),
            WidgetInstanceConfig.parse(custom.toJson()),
        )
        assertEquals(
            WidgetInstanceConfig.default,
            WidgetInstanceConfig.parse(empty.toJson()),
        )
        assertEquals(
            state.agenda,
            resolveAgendaConfigs(state, empty),
        )
        assertEquals(
            WidgetInstanceConfig.default,
            WidgetInstanceConfig.parse("""{"version":1}"""),
        )
        assertThrows(IllegalArgumentException::class.java) {
            WidgetInstanceConfig.parse("""{"agendaItemIds":"past"}""")
        }
    }

    @Test
    fun legacySnapshotsWithoutIdsKeepWorkingAsUnconfiguredWidgets() {
        val legacy =
            WidgetState.parse(
                """
                {
                  "kind": "countdown",
                  "title": "旧日子",
                  "date": "2026-12-20"
                }
                """.trimIndent(),
            )

        assertNull(legacy.agenda.single().id)
        assertEquals(legacy.main, resolveMainConfig(legacy, WidgetInstanceConfig.default))
        assertEquals(
            legacy.agenda,
            resolveAgendaConfigs(legacy, WidgetInstanceConfig.default),
        )
    }
}

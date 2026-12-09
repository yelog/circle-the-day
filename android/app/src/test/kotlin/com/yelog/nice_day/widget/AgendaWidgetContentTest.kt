package com.yelog.nice_day.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class AgendaWidgetContentTest {
    private fun date(year: Int, month: Int, day: Int) = CalendarDate(year, month, day)

    private fun config(
        kind: WidgetKind,
        title: String,
        date: CalendarDate? = null,
        dates: List<CalendarDate> = emptyList(),
    ) = WidgetConfig(kind, title, date, dates)

    @Test
    fun filtersAndSortsWhileKeepingInputOrderForTheSameDay() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.COUNTDOWN, "已经过去", date(2026, 12, 1)),
                        config(WidgetKind.DUE, "今天出生", date(2026, 12, 7)),
                        config(WidgetKind.ANNIVERSARY, "今天纪念", date(2020, 12, 7)),
                        config(
                            WidgetKind.LUNAR,
                            "农历冬月初一",
                            dates = listOf(date(2026, 12, 6), date(2026, 12, 9)),
                        ),
                        config(WidgetKind.COUNTDOWN, "冬日旅行", date(2026, 12, 9)),
                        config(WidgetKind.ANNIVERSARY, "未来起点", date(2030, 1, 1)),
                    ),
                today = date(2026, 12, 7),
            )

        assertEquals(
            listOf(
                "今天出生",
                "今天纪念",
                "农历冬月初一",
                "冬日旅行",
                "未来起点",
                "已经过去",
            ),
            content.rows.map { it.title },
        )
        assertEquals(6, content.count)
        assertEquals(6, content.savedCount)
        assertEquals("12/07", content.rows.first().dateLabel)
        assertEquals("今天", content.rows.first().remainingLabel)
        assertEquals("", content.rows.first().directionLabel)
        assertTrue(content.rows.first().metricSegments.isEmpty())
        assertEquals("今天", content.rows.first().spokenRemainingLabel)
        assertTrue(content.rows.first().isToday)
    }

    @Test
    fun expiredDaysStayVisibleAfterUpcomingRows() {
        val today = date(2026, 12, 7)
        val past = config(WidgetKind.COUNTDOWN, "旅行", date(2026, 10, 26))
        val content = buildAgendaContent(listOf(past), today)

        assertEquals(1, content.count)
        assertEquals(1, content.savedCount)
        assertEquals("已过 42 天", content.rows.single().remainingLabel)
        assertEquals("已过", content.rows.single().directionLabel)
        assertEquals(listOf(DurationSegment("42", "天")), content.rows.single().metricSegments)
        assertEquals("已过 42 天", content.rows.single().spokenRemainingLabel)
        assertTrue(content.rows.single().isPast)
        assertEquals(0, buildAgendaContent(emptyList(), today).savedCount)
    }

    @Test
    fun dueDateUsesDaysThenWeeksAndRemainingDays() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.DUE, "今天", date(2026, 12, 7)),
                        config(WidgetKind.DUE, "三天", date(2026, 12, 10)),
                        config(WidgetKind.DUE, "一周", date(2026, 12, 14)),
                        config(WidgetKind.DUE, "一周三天", date(2026, 12, 17)),
                        config(WidgetKind.COUNTDOWN, "普通十天", date(2026, 12, 17)),
                    ),
                today = date(2026, 12, 7),
            )

        assertEquals(
            listOf("今天", "3 天", "1 周", "1 周 3 天", "10 天"),
            content.rows.map { it.remainingLabel },
        )
        assertEquals(
            listOf("还有", "还有", "还有", "还有"),
            content.rows.drop(1).map { it.directionLabel },
        )
        assertEquals(
            listOf(
                DurationSegment("1", "周"),
                DurationSegment("3", "天"),
            ),
            content.rows[3].metricSegments,
        )
    }

    @Test
    fun anniversariesRollForwardButNeverBeforeTheirStartYear() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.ANNIVERSARY, "闰日", date(2020, 2, 29)),
                        config(WidgetKind.ANNIVERSARY, "年末", date(2020, 12, 1)),
                        config(WidgetKind.ANNIVERSARY, "未来起点", date(2030, 5, 1)),
                    ),
                today = date(2026, 12, 7),
            )

        assertEquals(listOf("闰日", "年末", "未来起点"), content.rows.map { it.title })
        assertEquals("2027/02/28", content.rows[0].dateLabel)
        assertEquals("2027/12/01", content.rows[1].dateLabel)
        assertEquals("2030/05/01", content.rows[2].dateLabel)
    }

    @Test
    fun lunarUsesNextDateThenFallsBackToItsLatestKnownDate() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(
                            WidgetKind.LUNAR,
                            "耗尽",
                            dates = listOf(date(2026, 12, 6)),
                        ),
                        config(
                            WidgetKind.LUNAR,
                            "有下一次",
                            dates = listOf(date(2026, 12, 8), date(2027, 1, 8)),
                        ),
                        config(WidgetKind.COUNTDOWN, "过期", date(2026, 12, 6)),
                    ),
                today = date(2026, 12, 7),
            )

        assertEquals(listOf("有下一次", "耗尽", "过期"), content.rows.map { it.title })
        assertEquals("12/08", content.rows[0].dateLabel)
        assertEquals("1 天", content.rows[0].remainingLabel)
        assertEquals("已过 1 天", content.rows[2].remainingLabel)
    }

    @Test
    fun countIncludesEveryValidItemEvenWhenRowsAreCutOff() {
        val configs =
            (1..8).map { index ->
                config(WidgetKind.COUNTDOWN, "日子 $index", date(2026, 12, 20))
            }

        val content = buildAgendaContent(configs, date(2026, 12, 7))
        val layout =
            calculateAgendaLayout(
                heightDp = 168,
                fontScale = 1f,
                itemCount = content.count,
            )

        assertEquals(8, content.count)
        assertEquals(3, layout.visibleRows)
        assertTrue(layout.showOverflow)
        assertEquals(3, content.rows.take(layout.visibleRows).size)
    }

    @Test
    fun rowsAndMainCardKeepEventIdForDeepLinks() {
        val event =
            WidgetConfig(
                kind = WidgetKind.COUNTDOWN,
                title = "旅行",
                date = date(2026, 12, 9),
                dates = emptyList(),
                id = "trip",
            )
        val today = date(2026, 12, 7)

        assertEquals("trip", buildAgendaContent(listOf(event), today).rows.single().eventId)
        assertEquals("trip", buildWidgetContent(event, today).eventId)
    }

    @Test
    fun regularHeightShowsThreeRowsAndTallHeightShowsSix() {
        assertEquals(3, calculateAgendaLayout(heightDp = 168, fontScale = 1f).visibleRows)
        assertEquals(6, calculateAgendaLayout(heightDp = 250, fontScale = 1f).visibleRows)
        assertEquals(3, calculateAgendaLayout(heightDp = 140, fontScale = 1f).visibleRows)
        assertTrue(
            calculateAgendaLayout(heightDp = 250, fontScale = 1.3f).visibleRows < 6,
        )
    }

    @Test
    fun oneAndTwoRowsFillTheAvailableCardHeight() {
        val one = calculateAgendaLayout(168, 1f, itemCount = 1)
        val two = calculateAgendaLayout(168, 1f, itemCount = 2)
        val three = calculateAgendaLayout(168, 1f, itemCount = 3)

        assertEquals(1, one.visibleRows)
        assertEquals(2, two.visibleRows)
        assertEquals(3, three.visibleRows)
        assertEquals(140, one.rowHeightDp)
        assertEquals(70, two.rowHeightDp)
        assertEquals(46, three.rowHeightDp)
        assertFalse(one.showOverflow)
        assertFalse(two.showOverflow)
        assertTrue(one.enlargeRowText)
        assertTrue(two.enlargeRowText)
    }

    @Test
    fun overflowReservesOnlyALightRemainderLine() {
        val overflow = calculateAgendaLayout(168, 1f, itemCount = 8)
        val exact = calculateAgendaLayout(168, 1f, itemCount = 3)

        assertEquals(3, overflow.visibleRows)
        assertEquals(40, overflow.rowHeightDp)
        assertEquals(11f, overflow.overflowTextSizeSp)
        assertTrue(overflow.showOverflow)
        assertFalse(exact.showOverflow)
    }

    @Test
    fun narrowOrLargeTypeRowsHideOnlyTheDate() {
        assertTrue(calculateAgendaLayout(250, 1f, widthDp = 220).showDateInRows)
        assertFalse(calculateAgendaLayout(250, 1f, widthDp = 180).showDateInRows)
        assertFalse(calculateAgendaLayout(250, 1.3f, widthDp = 220).showDateInRows)
    }

    @Test
    fun narrowOrLargeTypeRowsStackCopyAboveFullWidthMetrics() {
        val narrow = calculateAgendaLayout(250, 1f, widthDp = 180)
        val large = calculateAgendaLayout(250, 2f, widthDp = 180)
        val regular = calculateAgendaLayout(250, 1f, widthDp = 220)

        assertTrue(narrow.stackedRows)
        assertTrue(large.stackedRows)
        assertFalse(regular.stackedRows)
        assertTrue(large.rowMetricValueTextSizeSp < narrow.rowMetricValueTextSizeSp)
        assertEquals(
            2,
            calculateAgendaLayout(250, 2f, widthDp = 180, itemCount = 2).visibleRows,
        )

        val tight =
            calculateAgendaLayout(
                heightDp = 168,
                fontScale = 2f,
                widthDp = 220,
                itemCount = 2,
            )
        assertEquals(1, tight.visibleRows)
        assertTrue(tight.showOverflow)

        val minimumCard =
            calculateAgendaLayout(
                heightDp = 140,
                fontScale = 2f,
                widthDp = 220,
                itemCount = 2,
            )
        assertEquals(1, minimumCard.visibleRows)
        assertEquals(112, minimumCard.rowHeightDp)
        assertFalse(minimumCard.showOverflow)

        val narrowFooter =
            calculateAgendaLayout(
                heightDp = 342,
                fontScale = 1f,
                widthDp = 180,
                itemCount = 2,
            )
        assertTrue(narrowFooter.showYearFooter)
    }

    @Test
    fun compactSquareCapsAtFourRowsWithoutVisualOverflowOrFooter() {
        val minimum = calculateAgendaLayout(110, 1f, widthDp = 110, itemCount = 8)
        val medium = calculateAgendaLayout(140, 1f, widthDp = 140, itemCount = 8)
        val roomy = calculateAgendaLayout(164, 1f, widthDp = 164, itemCount = 8)
        val maximum = calculateAgendaLayout(200, 1f, widthDp = 200, itemCount = 8)

        assertTrue(minimum.compactSquare)
        assertEquals(4, minimum.visibleRows)
        assertEquals(25, minimum.rowHeightDp)
        assertEquals(4, minimum.contentPaddingHorizontalDp)
        assertEquals(4, minimum.contentPaddingVerticalDp)
        assertFalse(minimum.showOverflow)
        assertFalse(minimum.showYearFooter)
        assertFalse(minimum.stackedRows)
        assertFalse(minimum.showDateInRows)
        assertEquals(10f, minimum.rowTitleTextSizeSp)
        assertEquals(7f, minimum.rowDateTextSizeSp)
        assertEquals(14f, minimum.rowMetricValueTextSizeSp)
        assertEquals(7f, minimum.rowMetricUnitTextSizeSp)

        assertEquals(4, medium.visibleRows)
        assertEquals(33, medium.rowHeightDp)
        assertEquals(5, medium.contentPaddingHorizontalDp)
        assertEquals(13f, medium.rowTitleTextSizeSp)
        assertEquals(18f, medium.rowMetricValueTextSizeSp)
        assertEquals(9.5f, medium.rowMetricUnitTextSizeSp)

        assertEquals(4, roomy.visibleRows)
        assertEquals(39, roomy.rowHeightDp)
        assertEquals(8, roomy.contentPaddingHorizontalDp)
        assertEquals(15f, roomy.rowTitleTextSizeSp)
        assertEquals(21f, roomy.rowMetricValueTextSizeSp)
        assertEquals(10.5f, roomy.rowMetricUnitTextSizeSp)
        assertFalse(roomy.showOverflow)
        assertFalse(roomy.showYearFooter)
        assertFalse(roomy.stackedRows)
        assertFalse(roomy.splitMetricGroups)

        assertEquals(4, maximum.visibleRows)
        assertEquals(48, maximum.rowHeightDp)
        assertEquals(15f, maximum.rowTitleTextSizeSp)
        assertEquals(21f, maximum.rowMetricValueTextSizeSp)
        assertEquals(10.5f, maximum.rowMetricUnitTextSizeSp)
    }

    @Test
    fun compactLargeTypeStacksAndShrinksLongMetricsToKeepOneRow() {
        val longMetric =
            listOf(
                listOf(
                    DurationSegment("1523", "个月"),
                    DurationSegment("6", "天"),
                ),
            )
        val large =
            calculateAgendaLayout(
                140,
                1.5f,
                widthDp = 140,
                itemCount = 8,
                rowMetrics = longMetric,
            )
        val huge =
            calculateAgendaLayout(
                140,
                2f,
                widthDp = 140,
                itemCount = 8,
                rowMetrics = longMetric,
            )
        val roomyHuge =
            calculateAgendaLayout(
                164,
                2f,
                widthDp = 164,
                itemCount = 8,
                rowMetrics = longMetric,
            )
        val maximum =
            calculateAgendaLayout(
                110,
                2.5f,
                widthDp = 110,
                itemCount = 8,
                rowMetrics = longMetric,
            )

        assertTrue(large.stackedRows)
        assertTrue(large.splitMetricGroups)
        assertEquals(1, large.visibleRows)
        assertFalse(large.showOverflow)
        assertTrue("value=${huge.rowMetricValueTextSizeSp}", huge.rowMetricValueTextSizeSp > 15f)
        assertEquals(1, huge.visibleRows)
        assertEquals(132, huge.rowHeightDp)
        assertTrue(
            "value=${roomyHuge.rowMetricValueTextSizeSp}",
            roomyHuge.rowMetricValueTextSizeSp > 18f,
        )
        assertEquals(1, roomyHuge.visibleRows)
        assertEquals(156, roomyHuge.rowHeightDp)
        assertEquals(1, maximum.visibleRows)
        assertEquals(102, maximum.rowHeightDp)
        assertTrue(maximum.rowTitleTextSizeSp > 6f)
    }

    @Test
    fun compactLongMetricsFitFourRowsAtDefaultType() {
        val longMetric =
            listOf(
                listOf(
                    DurationSegment("1523", "个月"),
                    DurationSegment("6", "天"),
                ),
            )
        val roomyMinimum =
            calculateAgendaLayout(
                158,
                1f,
                widthDp = 158,
                itemCount = 8,
                rowMetrics = longMetric,
            )
        val roomy =
            calculateAgendaLayout(
                164,
                1f,
                widthDp = 164,
                itemCount = 8,
                rowMetrics = longMetric,
            )
        val roomyMaximum =
            calculateAgendaLayout(
                180,
                1f,
                widthDp = 180,
                itemCount = 8,
                rowMetrics = longMetric,
            )

        assertEquals(4, roomyMinimum.visibleRows)
        assertEquals(4, roomy.visibleRows)
        assertEquals(4, roomyMaximum.visibleRows)
        assertFalse(roomyMinimum.stackedRows)
        assertFalse(roomy.stackedRows)
        assertFalse(roomyMaximum.stackedRows)
        assertFalse(roomyMinimum.splitMetricGroups)
        assertFalse(roomy.splitMetricGroups)
        assertFalse(roomyMaximum.splitMetricGroups)
    }

    @Test
    fun compactLayoutOnlyAppliesWhenBothDimensionsAreSmall() {
        assertTrue(isCompactAgendaSize(110, 110))
        assertTrue(isCompactAgendaSize(200, 200))
        assertFalse(isCompactAgendaSize(201, 200))
        assertFalse(isCompactAgendaSize(200, 201))
        assertFalse(isCompactAgendaSize(220, 110))

        val wide = calculateAgendaLayout(168, 1f, widthDp = 220, itemCount = 8)
        assertFalse(wide.compactSquare)
        assertEquals(3, wide.visibleRows)
        assertTrue(wide.showOverflow)
    }

    @Test
    fun rowsShareHeightAfterTheFooterWithoutCompressingIt() {
        val medium = calculateAgendaLayout(168, 1f)
        assertEquals(3, medium.visibleRows)
        assertEquals(46, medium.rowHeightDp)
        assertFalse(medium.enlargeRowText)

        val justBeforeFooter = calculateAgendaLayout(265, 1f)
        val justFitsFooter = calculateAgendaLayout(266, 1f)
        assertFalse(justBeforeFooter.showYearFooter)
        assertTrue(justFitsFooter.showYearFooter)
        assertEquals(6, justFitsFooter.visibleRows)
        assertEquals(39, justBeforeFooter.rowHeightDp)
        assertEquals(36, justFitsFooter.rowHeightDp)
        assertFalse(justFitsFooter.enlargeRowText)

        for ((height, rowHeight, enlarged) in
            listOf(
                Triple(290, 40, false),
                Triple(314, 44, false),
                Triple(342, 48, true),
                Triple(480, 71, true),
            )
        ) {
            val layout = calculateAgendaLayout(height, 1f)
            assertEquals(6, layout.visibleRows)
            assertTrue(layout.showYearFooter)
            assertEquals(rowHeight, layout.rowHeightDp)
            assertEquals(enlarged, layout.enlargeRowText)
            assertTrue(28 + 6 * rowHeight + 22 <= height)
        }
    }

    @Test
    fun largerSystemFontsReduceCapacityAndKeepAllocatedRows() {
        val large = calculateAgendaLayout(342, 1.5f)
        assertTrue(large.stackedRows)
        assertEquals(3, large.visibleRows)
        assertFalse(large.showYearFooter)
        assertFalse(large.enlargeRowText)
        assertEquals(104, large.rowHeightDp)

        val short = calculateAgendaLayout(342, 2f)
        assertEquals(3, short.visibleRows)
        assertFalse(short.showYearFooter)
        assertFalse(short.enlargeRowText)
        assertEquals(104, short.rowHeightDp)

        val tall = calculateAgendaLayout(420, 2f)
        assertEquals(4, tall.visibleRows)
        assertFalse(tall.showYearFooter)
        assertFalse(tall.enlargeRowText)
        assertEquals(98, tall.rowHeightDp)

        val roomy = calculateAgendaLayout(480, 2f)
        assertEquals(4, roomy.visibleRows)
        assertFalse(roomy.showYearFooter)
        assertEquals(113, roomy.rowHeightDp)
    }

    @Test
    fun legacyHeightFallbackUsesTheShorterAxisAndSafeDefault() {
        assertEquals(168, conservativeAgendaHeightDp(minHeightDp = 250, maxHeightDp = 168))
        assertEquals(168, conservativeAgendaHeightDp(minHeightDp = 168, maxHeightDp = 250))
        assertEquals(250, conservativeAgendaHeightDp(minHeightDp = 0, maxHeightDp = 250))
        assertEquals(140, conservativeAgendaHeightDp(minHeightDp = 0, maxHeightDp = 0))
        assertEquals(140, conservativeAgendaHeightDp(minHeightDp = -1, maxHeightDp = 0))
    }

    @Test
    fun yearFooterNeedsLargeSpareHeightAndPersonalRows() {
        val today = date(2026, 12, 31)
        val content =
            buildAgendaContent(
                listOf(config(WidgetKind.COUNTDOWN, "跨年", date(2026, 12, 31))),
                today,
            )
        val empty = buildAgendaContent(emptyList(), today)

        assertTrue(content.shouldShowYearFooter(calculateAgendaLayout(280, 1f)))
        assertTrue(!content.shouldShowYearFooter(calculateAgendaLayout(250, 1f)))
        assertTrue(!content.shouldShowYearFooter(calculateAgendaLayout(220, 1f)))
        assertTrue(!empty.shouldShowYearFooter(calculateAgendaLayout(280, 1f)))
        assertEquals(0, content.yearRemainingDays)
        assertEquals(1, daysLeftInYear(date(2026, 12, 30)))
    }

    @Test
    fun emptyAgendaHasNoRowsCountOrSubtitleWhenSpaceIsTight() {
        val content = buildAgendaContent(emptyList(), date(2026, 12, 7))
        val layout = calculateAgendaLayout(heightDp = 140, fontScale = 2.5f)

        assertEquals(0, content.count)
        assertTrue(content.rows.isEmpty())
        assertTrue(!layout.showEmptySubtitle)
    }

    @Test
    fun parsesVersionTwoAgendaAndLegacySingleCardPayloads() {
        val versionTwo =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "main": {"kind": "due", "title": "预产期", "date": "2027-02-03"},
                  "agenda": [
                    {"kind": "countdown", "title": "冬日旅行", "date": "2026-12-20"},
                    {"kind": "year"},
                    {"kind": "due", "title": "缺少日期"},
                    {"kind": "unknown", "title": "未知"}
                  ]
                }
                """.trimIndent(),
            )
        val legacy =
            WidgetState.parse(
                """{"kind":"lunar","title":"生日","dates":["2026-12-09"]}""",
            )

        assertEquals(WidgetKind.DUE, versionTwo.main?.kind)
        assertEquals("预产期", versionTwo.main?.title)
        assertEquals(listOf("冬日旅行"), versionTwo.agenda.map { it.title })
        assertEquals(WidgetKind.LUNAR, legacy.main?.kind)
        assertEquals(listOf("生日"), legacy.agenda.map { it.title })
        assertEquals(listOf(date(2026, 12, 9)), legacy.main?.dates)
    }

    @Test
    fun legacyPersonalCardStaysVisibleWhenItsDateHasPassed() {
        val legacy =
            WidgetState.parse(
                """{"kind":"countdown","title":"冬日旅行","date":"2026-12-20"}""",
            )
        val content = buildAgendaContent(legacy.agenda, date(2026, 12, 7))

        assertEquals(listOf("冬日旅行"), legacy.agenda.map { it.title })
        assertEquals(1, content.count)
        assertEquals("12/20", content.rows.single().dateLabel)
        val expired =
            buildAgendaContent(
                WidgetState.parse(
                    """{"kind":"countdown","title":"过期","date":"2026-12-06"}""",
                ).agenda,
                date(2026, 12, 7),
            )
        assertEquals("过期", expired.rows.single().title)
        assertEquals("已过 1 天", expired.rows.single().remainingLabel)
    }

    @Test
    fun legacyYearCardHasAnEmptyAgenda() {
        val legacy = WidgetState.parse("""{"kind":"year"}""")

        assertEquals(WidgetKind.YEAR, legacy.main?.kind)
        assertTrue(legacy.agenda.isEmpty())
    }

    @Test
    fun rejectsUnknownPayloadVersionsAndIncompleteVersionTwoShells() {
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse("""{"version":3,"main":{"kind":"year"},"agenda":[]}""")
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse("""{"version":2}""")
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse("""{"version":2,"agenda":[]}""")
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse("""{"version":2,"main":{"kind":"year"}}""")
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse("""{"version":2,"main":[],"agenda":[]}""")
        }
        assertThrows(IllegalArgumentException::class.java) {
            WidgetState.parse("""{"version":2,"main":{"kind":"year"},"agenda":{}}""")
        }
    }
}

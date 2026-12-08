package com.yelog.nice_day.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetFormatTest {
    private fun date(year: Int, month: Int, day: Int) = CalendarDate(year, month, day)

    private fun config(
        kind: WidgetKind,
        title: String,
        date: CalendarDate? = null,
        dates: List<CalendarDate> = emptyList(),
        format: WidgetFormat = WidgetFormat.AUTOMATIC,
    ) = WidgetConfig(
        kind = kind,
        title = title,
        date = date,
        dates = dates,
        format = format,
    )

    @Test
    fun parsesPerEventFormatsAndRootYearFormat() {
        val state =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "yearFormat": "weeks",
                  "main": {
                    "kind": "due",
                    "title": "宝宝",
                    "date": "2027-02-03",
                    "format": "months"
                  },
                  "agenda": [
                    {"kind":"countdown","title":"周","date":"2026-12-20","format":"weeks"},
                    {"kind":"countdown","title":"未知","date":"2026-12-20","format":"fortnights"},
                    {"kind":"countdown","title":"数字","date":"2026-12-20","format":2},
                    {"kind":"countdown","title":"空值","date":"2026-12-20","format":null},
                    {"kind":"anniversary","title":"天","date":"2020-12-20","format":"days"}
                  ],
                  "background": {
                    "id": "mist",
                    "tone": "light",
                    "scrim": 80
                  }
                }
                """.trimIndent(),
            )

        assertEquals(WidgetFormat.WEEKS, state.yearFormat)
        assertEquals(WidgetFormat.MONTHS, state.main?.format)
        assertEquals(
            listOf(
                WidgetFormat.WEEKS,
                WidgetFormat.AUTOMATIC,
                WidgetFormat.AUTOMATIC,
                WidgetFormat.AUTOMATIC,
                WidgetFormat.DAYS,
            ),
            state.agenda.map { it.format },
        )
        assertEquals("mist", state.background?.id)
    }

    @Test
    fun versionOneFormatsAreOptionalAndYearFormatStaysOnTheRoot() {
        val personal =
            WidgetState.parse(
                """
                {
                  "kind": "countdown",
                  "title": "旅行",
                  "date": "2026-12-20",
                  "format": "weeks"
                }
                """.trimIndent(),
            )
        val annual =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "yearFormat": "months",
                  "main": {"kind": "year", "format": "weeks"},
                  "agenda": []
                }
                """.trimIndent(),
            )
        val invalidYearFormat =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "yearFormat": 3,
                  "main": {"kind": "year"},
                  "agenda": []
                }
                """.trimIndent(),
            )

        assertEquals(WidgetFormat.WEEKS, personal.main?.format)
        assertEquals(WidgetFormat.AUTOMATIC, personal.yearFormat)
        assertEquals(WidgetKind.YEAR, annual.main?.kind)
        assertEquals(WidgetFormat.AUTOMATIC, annual.main?.format)
        assertEquals(WidgetFormat.MONTHS, annual.yearFormat)
        assertEquals(WidgetFormat.AUTOMATIC, invalidYearFormat.yearFormat)
    }

    @Test
    fun explicitWeeksUseAbsoluteDaysAndOmitZeroRemainders() {
        val today = date(2026, 12, 7)
        val tenDays =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "十天", date(2026, 12, 17), format = WidgetFormat.WEEKS),
                today,
            )
        val twoWeeks =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "两周", date(2026, 12, 21), format = WidgetFormat.WEEKS),
                today,
            )
        val fiveDays =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "五天", date(2026, 12, 12), format = WidgetFormat.WEEKS),
                today,
            )
        val past =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "已过十天", date(2026, 11, 27), format = WidgetFormat.WEEKS),
                today,
            )

        assertEquals("1", tenDays.value)
        assertEquals("周 3 天", tenDays.unit)
        assertEquals("2", twoWeeks.value)
        assertEquals("周", twoWeeks.unit)
        assertEquals("5", fiveDays.value)
        assertEquals("天", fiveDays.unit)
        assertEquals("已过", past.eyebrow)
        assertEquals("1", past.value)
        assertEquals("周 3 天", past.unit)
    }

    @Test
    fun explicitDaysOverrideAutomaticDueDateWeeks() {
        val content =
            buildWidgetContent(
                config(
                    WidgetKind.DUE,
                    "预产期",
                    date(2027, 2, 4),
                    format = WidgetFormat.DAYS,
                ),
                date(2026, 12, 7),
            )

        assertEquals("59", content.value)
        assertEquals("天", content.unit)

        val months =
            buildWidgetContent(
                config(
                    WidgetKind.DUE,
                    "预产期",
                    date(2026, 2, 28),
                    format = WidgetFormat.MONTHS,
                ),
                date(2026, 1, 31),
            )
        assertEquals("1", months.value)
        assertEquals("个月", months.unit)
    }

    @Test
    fun automaticDueDateFormattingRemainsTheLegacyBehavior() {
        val future =
            buildWidgetContent(
                config(WidgetKind.DUE, "预产期", date(2027, 2, 4)),
                date(2026, 12, 7),
            )
        val near =
            buildWidgetContent(
                config(WidgetKind.DUE, "预产期", date(2026, 12, 10)),
                date(2026, 12, 7),
            )
        val past =
            buildWidgetContent(
                config(WidgetKind.DUE, "预产期", date(2026, 12, 1)),
                date(2026, 12, 7),
            )

        assertEquals("8", future.value)
        assertEquals("周 3 天", future.unit)
        assertEquals("3", near.value)
        assertEquals("天", near.unit)
        assertEquals("6", past.value)
        assertEquals("天", past.unit)
    }

    @Test
    fun monthsUseTheEarlierDateAndClampToMonthEnds() {
        val january = date(2026, 1, 31)
        val february =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "二月", date(2026, 2, 28), format = WidgetFormat.MONTHS),
                january,
            )
        val march30 =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "三月", date(2026, 3, 30), format = WidgetFormat.MONTHS),
                january,
            )
        val march31 =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "三月末", date(2026, 3, 31), format = WidgetFormat.MONTHS),
                january,
            )
        val leapFebruary =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "闰二月", date(2028, 2, 29), format = WidgetFormat.MONTHS),
                date(2028, 1, 31),
            )

        assertEquals("1", february.value)
        assertEquals("个月", february.unit)
        assertEquals("1", march30.value)
        assertEquals("个月 30 天", march30.unit)
        assertEquals("2", march31.value)
        assertEquals("个月", march31.unit)
        assertEquals("1", leapFebruary.value)
        assertEquals("个月", leapFebruary.unit)
    }

    @Test
    fun monthFormattingHandlesTheLastSupportedCalendarYear() {
        val content =
            buildWidgetContent(
                config(
                    WidgetKind.COUNTDOWN,
                    "年末",
                    date(9999, 12, 31),
                    format = WidgetFormat.MONTHS,
                ),
                date(9999, 11, 30),
            )

        assertEquals("1", content.value)
        assertEquals("个月 1 天", content.unit)
    }

    @Test
    fun pastMonthDurationsKeepElapsedMonthsAndDays() {
        val content =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, "起点", date(2026, 1, 31), format = WidgetFormat.MONTHS),
                date(2026, 3, 30),
            )

        assertEquals("已过", content.eyebrow)
        assertEquals("1", content.value)
        assertEquals("个月 30 天", content.unit)
        assertEquals("1 个月 30 天", content.accessibleText.split("，")[2])
    }

    @Test
    fun anniversariesAndLunarDatesAreResolvedBeforeFormatting() {
        val anniversary =
            buildWidgetContent(
                config(
                    WidgetKind.ANNIVERSARY,
                    "纪念日",
                    date(2020, 1, 31),
                    format = WidgetFormat.MONTHS,
                ),
                date(2025, 12, 31),
            )
        val lunar =
            buildWidgetContent(
                config(
                    WidgetKind.LUNAR,
                    "农历",
                    dates = listOf(date(2026, 1, 15), date(2026, 2, 28)),
                    format = WidgetFormat.MONTHS,
                ),
                date(2026, 1, 31),
            )

        assertEquals("1", anniversary.value)
        assertEquals("个月", anniversary.unit)
        assertEquals("2026 年 1 月 31 日", anniversary.footerDate)
        assertEquals("1", lunar.value)
        assertEquals("个月", lunar.unit)
        assertEquals("2026 年 2 月 28 日", lunar.footerDate)
    }

    @Test
    fun personalTodayIsSpokenAsTodayForEveryFormat() {
        for (format in WidgetFormat.entries) {
            val content =
                buildWidgetContent(
                    config(WidgetKind.DUE, "今天", date(2026, 12, 7), format = format),
                    date(2026, 12, 7),
                )

            assertEquals("今天", content.value)
            assertEquals("", content.unit)
            assertTrue(content.accessibleText.contains("今天"))
        }
    }

    @Test
    fun annualFormattingAppliesToTheMainCardAndKeepsZeroDaysOnNewYearsEve() {
        val weeks =
            buildWidgetContent(
                null,
                date(2026, 12, 6),
                yearFormat = WidgetFormat.WEEKS,
            )
        val months =
            buildWidgetContent(
                null,
                date(2026, 1, 31),
                yearFormat = WidgetFormat.MONTHS,
            )

        assertEquals("3", weeks.value)
        assertEquals("周 4 天", weeks.unit)
        assertEquals("11", months.value)
        assertEquals("个月", months.unit)
        assertEquals("0", buildWidgetContent(null, date(2026, 12, 31)).value)
        assertEquals("天", buildWidgetContent(null, date(2026, 12, 31)).unit)

        for (format in WidgetFormat.entries) {
            val finalDay =
                buildWidgetContent(
                    config(WidgetKind.YEAR, "", format = WidgetFormat.WEEKS),
                    date(2026, 12, 31),
                    yearFormat = format,
                )

            assertEquals("0", finalDay.value)
            assertEquals("天", finalDay.unit)
        }
    }

    @Test
    fun agendaRowsFormatEachEventAndUseTheRootYearFormat() {
        val rows =
            buildAgendaContent(
                configs =
                    listOf(
                        config(
                            WidgetKind.COUNTDOWN,
                            "整月",
                            date(2027, 1, 7),
                            format = WidgetFormat.MONTHS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            "周和天",
                            date(2026, 12, 17),
                            format = WidgetFormat.WEEKS,
                        ),
                        config(WidgetKind.DUE, "自动", date(2026, 12, 19)),
                    ),
                today = date(2026, 12, 7),
                yearFormat = WidgetFormat.WEEKS,
            )

        assertEquals(
            listOf("1 周 3 天", "1 周 5 天", "1 个月"),
            rows.rows.map { it.remainingLabel },
        )
        assertEquals(
            listOf(DurationSegment("1", "周"), DurationSegment("3", "天")),
            rows.rows[0].metricSegments,
        )
        assertEquals(
            listOf(DurationSegment("1", "个月")),
            rows.rows[2].metricSegments,
        )
        assertEquals(24, rows.yearRemainingDays)
        assertEquals("3 周 3 天", rows.yearRemainingLabel)
    }

    @Test
    fun agendaMonthsAndYearFooterKeepCalendarBoundariesAndZeroDays() {
        val rows =
            buildAgendaContent(
                configs =
                    listOf(
                        config(
                            WidgetKind.COUNTDOWN,
                            "一个月",
                            date(2026, 2, 28),
                            format = WidgetFormat.MONTHS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            "一个月三十天",
                            date(2026, 3, 30),
                            format = WidgetFormat.MONTHS,
                        ),
                    ),
                today = date(2026, 1, 31),
                yearFormat = WidgetFormat.MONTHS,
            )
        val finalDay =
            buildAgendaContent(
                configs = listOf(config(WidgetKind.COUNTDOWN, "今天", date(2026, 12, 31))),
                today = date(2026, 12, 31),
                yearFormat = WidgetFormat.MONTHS,
            )

        assertEquals(
            listOf("1 个月", "1 个月 30 天"),
            rows.rows.map { it.remainingLabel },
        )
        assertEquals("11 个月", rows.yearRemainingLabel)
        assertEquals("0 天", finalDay.yearRemainingLabel)
    }

    @Test
    fun narrowWidthsShrinkValueAndAgendaLabelsWithoutChangingTheirContent() {
        val card =
            buildWidgetContent(
                config(
                    WidgetKind.COUNTDOWN,
                    "月末",
                    date(2026, 3, 30),
                    format = WidgetFormat.MONTHS,
                ),
                date(2026, 1, 31),
            )
        val narrowCard = calculateWidgetCardLayout(widthDp = 150, heightDp = 150, content = card)
        val regularCard = calculateWidgetCardLayout(widthDp = 220, heightDp = 150, content = card)
        val narrowAgenda =
            calculateAgendaLayout(
                heightDp = 250,
                fontScale = 1f,
                widthDp = 180,
            )
        val regularAgenda =
            calculateAgendaLayout(
                heightDp = 250,
                fontScale = 1f,
                widthDp = 220,
            )

        assertEquals("1 个月 30 天", card.value + " " + card.unit)
        assertEquals(30f, narrowCard.valueSizeSp)
        assertEquals(10f, narrowCard.unitSizeSp)
        assertEquals(40f, regularCard.valueSizeSp)
        assertEquals(13f, regularCard.unitSizeSp)
        assertTrue(narrowAgenda.narrowWidth)
        assertFalse(narrowAgenda.showDateInRows)
        assertEquals(10f, narrowAgenda.rowDateTextSizeSp)
        assertEquals(14f, narrowAgenda.rowTitleTextSizeSp)
        assertEquals(18f, narrowAgenda.rowMetricValueTextSizeSp)
        assertEquals(10f, narrowAgenda.rowMetricUnitTextSizeSp)
        assertEquals(10f, narrowAgenda.yearFooterTextSizeSp)
        assertFalse(regularAgenda.narrowWidth)
        assertTrue(regularAgenda.showDateInRows)
        assertEquals(11f, regularAgenda.rowDateTextSizeSp)
        assertEquals(15f, regularAgenda.rowTitleTextSizeSp)
        assertEquals(20f, regularAgenda.rowMetricValueTextSizeSp)
        assertEquals(11f, regularAgenda.rowMetricUnitTextSizeSp)
        assertEquals(11f, regularAgenda.yearFooterTextSizeSp)
    }
}

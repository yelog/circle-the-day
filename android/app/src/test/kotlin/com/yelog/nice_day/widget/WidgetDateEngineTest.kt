package com.yelog.nice_day.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetDateEngineTest {
    private fun date(year: Int, month: Int, day: Int) = CalendarDate(year, month, day)

    private fun config(
        kind: WidgetKind,
        date: CalendarDate? = null,
        dates: List<CalendarDate> = emptyList(),
        monthly: Boolean = false,
    ) = WidgetConfig(kind, "测试日子", date, dates, monthly = monthly)

    @Test
    fun annualDefaultsToDaysLeftExcludingToday() {
        val content = buildWidgetContent(null, date(2026, 12, 6))

        assertEquals("2026 年度进度", content.title)
        assertEquals("25", content.value)
        assertEquals("第 340 / 365 天", content.footerDate)
        assertEquals("93%", content.footerNote)
    }

    @Test
    fun annualIsZeroOnNewYearsEve() {
        val content = buildWidgetContent(config(WidgetKind.YEAR), date(2026, 12, 31))

        assertEquals("0", content.value)
        assertEquals("第 365 / 365 天", content.footerDate)
        assertEquals("100%", content.footerNote)
        assertEquals("99%", buildWidgetContent(null, date(2026, 12, 30)).footerNote)
    }

    @Test
    fun emptyKindPromptsToAddADay() {
        val content = buildWidgetContent(config(WidgetKind.EMPTY), date(2026, 12, 7))

        assertEquals("圈个日子", content.title)
        assertEquals("添加", content.value)
        assertEquals("打开 App 添加", content.footerDate)
    }

    @Test
    fun countdownHandlesTodayAndPast() {
        val today =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, date(2026, 12, 7)),
                date(2026, 12, 7),
            )
        val past =
            buildWidgetContent(
                config(WidgetKind.COUNTDOWN, date(2026, 12, 1)),
                date(2026, 12, 7),
            )

        assertEquals("今天", today.value)
        assertEquals("就是", today.eyebrow)
        assertEquals("已过", past.eyebrow)
        assertEquals("6", past.value)
        assertEquals("天", past.unit)
    }

    @Test
    fun dueDateUsesWeeksAndOmitsZeroDays() {
        val fiftyNineDays =
            buildWidgetContent(
                config(WidgetKind.DUE, date(2027, 2, 4)),
                date(2026, 12, 7),
            )
        val sevenDays =
            buildWidgetContent(
                config(WidgetKind.DUE, date(2026, 12, 14)),
                date(2026, 12, 7),
            )

        assertEquals("8", fiftyNineDays.value)
        assertEquals("周 3 天", fiftyNineDays.unit)
        assertEquals("1", sevenDays.value)
        assertEquals("周", sevenDays.unit)
    }

    @Test
    fun dueDateUnderOneWeekUsesTheSameDaysAsTheAgenda() {
        val target = date(2026, 12, 10)
        val today = date(2026, 12, 7)
        val main =
            buildWidgetContent(
                config(WidgetKind.DUE, date = target),
                today,
            )
        val agenda =
            buildAgendaContent(
                listOf(
                    WidgetConfig(
                        WidgetKind.DUE,
                        "测试日子",
                        target,
                        emptyList(),
                    ),
                ),
                today,
            )

        assertEquals("3", main.value)
        assertEquals("天", main.unit)
        assertEquals("3 天", agenda.rows.single().remainingLabel)
    }

    @Test
    fun dueDateOnTheDayShowsToday() {
        val content =
            buildWidgetContent(
                config(WidgetKind.DUE, date(2026, 12, 7)),
                date(2026, 12, 7),
            )

        assertEquals("今天", content.value)
        assertEquals("", content.unit)
    }

    @Test
    fun anniversaryRollsForwardAndClampsLeapDay() {
        val content =
            buildWidgetContent(
                config(WidgetKind.ANNIVERSARY, date(2020, 2, 29)),
                date(2027, 1, 1),
            )

        assertEquals("2027 年 2 月 28 日", content.footerDate)
        assertEquals("7 周年", content.footerNote)
        assertEquals("58", content.value)
    }

    @Test
    fun anniversaryKeepsFutureStartYear() {
        val content =
            buildWidgetContent(
                config(WidgetKind.ANNIVERSARY, date(2030, 5, 1)),
                date(2026, 12, 7),
            )

        assertEquals("2030 年 5 月 1 日", content.footerDate)
        assertEquals("起点", content.footerNote)
    }

    @Test
    fun lunarUsesFirstDateOnOrAfterToday() {
        val content =
            buildWidgetContent(
                config(
                    WidgetKind.LUNAR,
                    dates =
                        listOf(
                            date(2026, 12, 6),
                            date(2026, 12, 9),
                            date(2027, 1, 8),
                        ),
                ),
                date(2026, 12, 7),
            )

        assertEquals("2", content.value)
        assertEquals("2026 年 12 月 9 日", content.footerDate)
        assertEquals("农历", content.footerNote)
    }

    @Test
    fun lunarExhaustionPromptsToOpenApp() {
        val content =
            buildWidgetContent(
                config(WidgetKind.LUNAR, dates = listOf(date(2026, 12, 6))),
                date(2026, 12, 7),
            )

        assertEquals("打开圈个日子", content.value)
        assertEquals("农历日期已用完", content.eyebrow)
        assertTrue(content.footerNote.contains("更新"))
    }

    @Test
    fun lunarMonthlyUsesNextDateAndMonthlyCopy() {
        val content =
            buildWidgetContent(
                config(
                    WidgetKind.LUNAR,
                    dates = listOf(date(2026, 12, 6), date(2027, 1, 5)),
                    monthly = true,
                ),
                date(2026, 12, 7),
            )

        assertEquals("农历每月", content.kindLabel)
        assertEquals("农历每月 · 还有", content.eyebrow)
        assertEquals("29", content.value)
        assertEquals("2027 年 1 月 5 日", content.footerDate)
        assertEquals("农历每月", content.footerNote)
        assertFalse(content.accessibleText.contains("纪念"))
    }

    @Test
    fun lunarMonthlyExhaustionKeepsMonthlyWording() {
        val content =
            buildWidgetContent(
                config(
                    WidgetKind.LUNAR,
                    dates = listOf(date(2026, 12, 6)),
                    monthly = true,
                ),
                date(2026, 12, 7),
            )

        assertEquals("农历每月", content.kindLabel)
        assertEquals("农历每月已用完", content.eyebrow)
        assertFalse(content.accessibleText.contains("纪念"))
    }

    @Test
    fun lunarMonthlyFlagDefaultsToYearlyForLegacyPayloads() {
        val monthly =
            WidgetConfig.parse(
                """{"kind":"lunar","title":"初一","monthly":true,"dates":["2026-12-06"]}""",
            )
        val legacy =
            WidgetConfig.parse(
                """{"kind":"lunar","title":"生日","dates":["2026-12-06"]}""",
            )

        assertTrue(monthly.monthly)
        assertFalse(legacy.monthly)
    }

    @Test
    fun dateParsingRejectsInvalidDates() {
        assertEquals(date(2028, 2, 29), CalendarDate.parse("2028-02-29"))
        assertThrows(IllegalArgumentException::class.java) {
            CalendarDate.parse("2027-02-29")
        }
    }
}

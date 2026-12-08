package com.yelog.nice_day.widget

import java.util.Calendar

internal data class CalendarDate(
    val year: Int,
    val month: Int,
    val day: Int,
) : Comparable<CalendarDate> {
    init {
        require(year in 1..9999) { "Year is out of range" }
        require(month in 1..12) { "Month is out of range" }
        require(day in 1..daysInMonth(year, month)) { "Day is out of range" }
    }

    override fun compareTo(other: CalendarDate): Int =
        compareValuesBy(this, other, CalendarDate::year, CalendarDate::month, CalendarDate::day)

    override fun toString(): String =
        "${year.toString().padStart(4, '0')}-" +
            "${month.toString().padStart(2, '0')}-" +
            day.toString().padStart(2, '0')

    fun chineseLabel(): String = "$year 年 $month 月 $day 日"

    fun toEpochDay(): Long {
        val previousYear = year.toLong() - 1
        val daysBeforeYear =
            previousYear * 365 +
                previousYear / 4 -
                previousYear / 100 +
                previousYear / 400
        val daysBeforeMonth = daysBeforeMonth(month, isLeapYear(year))
        return daysBeforeYear + daysBeforeMonth + day - 1
    }

    companion object {
        private val isoDate = Regex("""^(\d{4})-(\d{2})-(\d{2})$""")
        private val monthOffsets =
            intArrayOf(0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334)

        fun parse(value: String): CalendarDate {
            val match = isoDate.matchEntire(value)
                ?: throw IllegalArgumentException("Date must use YYYY-MM-DD")
            val year = match.groupValues[1].toInt()
            val month = match.groupValues[2].toInt()
            val day = match.groupValues[3].toInt()
            return CalendarDate(year, month, day)
        }

        fun today(calendar: Calendar = Calendar.getInstance()): CalendarDate =
            CalendarDate(
                calendar.get(Calendar.YEAR),
                calendar.get(Calendar.MONTH) + 1,
                calendar.get(Calendar.DAY_OF_MONTH),
            )

        fun isLeapYear(year: Int): Boolean =
            (year % 4 == 0 && year % 100 != 0) || year % 400 == 0

        fun daysInMonth(year: Int, month: Int): Int =
            when (month) {
                2 -> if (isLeapYear(year)) 29 else 28
                4, 6, 9, 11 -> 30
                else -> 31
            }

        fun daysInYear(year: Int): Int = if (isLeapYear(year)) 366 else 365

        private fun daysBeforeMonth(month: Int, leapYear: Boolean): Int =
            monthOffsets[month - 1] + if (leapYear && month > 2) 1 else 0
    }
}

internal fun daysBetween(from: CalendarDate, to: CalendarDate): Int =
    (to.toEpochDay() - from.toEpochDay()).toInt()

internal fun dayOfYear(date: CalendarDate): Int =
    daysBetween(CalendarDate(date.year, 1, 1), date) + 1

internal fun daysLeftInYear(date: CalendarDate): Int =
    daysBetween(date, CalendarDate(date.year, 12, 31))

internal fun clampToMonth(year: Int, month: Int, day: Int): CalendarDate =
    CalendarDate(year, month, minOf(day, CalendarDate.daysInMonth(year, month)))

internal fun addCalendarMonths(date: CalendarDate, months: Int): CalendarDate {
    require(months >= 0) { "Month offset must not be negative" }
    val monthIndex = (date.year - 1) * 12 + date.month - 1 + months
    return clampToMonth(
        year = monthIndex / 12 + 1,
        month = monthIndex % 12 + 1,
        day = date.day,
    )
}

internal fun nextMonthlyDate(start: CalendarDate, today: CalendarDate): CalendarDate {
    if (start >= today) return start
    val months = (today.year - start.year) * 12 + today.month - start.month
    val candidate = addCalendarMonths(start, months)
    return if (candidate < today) addCalendarMonths(start, months + 1) else candidate
}

internal fun completedMonthsBetween(anchor: CalendarDate, target: CalendarDate): Int {
    require(anchor <= target) { "Anchor must be on or before target" }
    var months =
        (target.year - anchor.year) * 12 +
            target.month -
            anchor.month
    if (months > 0 && addCalendarMonths(anchor, months) > target) {
        months -= 1
    }
    return months.coerceAtLeast(0)
}

internal data class DurationSegment(
    val value: String,
    val unit: String,
)

internal data class DurationParts(
    val value: String,
    val unit: String,
    val segments: List<DurationSegment> = listOf(DurationSegment(value, unit)),
) {
    val label: String
        get() = listOf(value, unit).filter { it.isNotBlank() }.joinToString(" ")
}

internal fun formatDuration(
    from: CalendarDate,
    to: CalendarDate,
    format: WidgetFormat,
    automaticWeeks: Boolean = false,
    zeroIsToday: Boolean = true,
): DurationParts {
    val days = daysBetween(from, to)
    if (days == 0 && zeroIsToday) {
        return DurationParts("今天", "")
    }

    if (format == WidgetFormat.MONTHS && days != 0) {
        val anchor = if (days > 0) from else to
        val target = if (days > 0) to else from
        val months = completedMonthsBetween(anchor, target)
        if (months > 0) {
            val remainingDays = daysBetween(addCalendarMonths(anchor, months), target)
            val segments =
                buildList {
                    add(DurationSegment(months.toString(), "个月"))
                    if (remainingDays > 0) add(DurationSegment(remainingDays.toString(), "天"))
                }
            return DurationParts(
                value = months.toString(),
                unit = if (remainingDays == 0) "个月" else "个月 $remainingDays 天",
                segments = segments,
            )
        }
    }

    val absoluteDays = kotlin.math.abs(days)
    val useWeeks =
        format == WidgetFormat.WEEKS ||
            (format == WidgetFormat.AUTOMATIC && automaticWeeks && days >= 7)
    if (useWeeks && absoluteDays >= 7) {
        val weeks = absoluteDays / 7
        val remainingDays = absoluteDays % 7
        val segments =
            buildList {
                add(DurationSegment(weeks.toString(), "周"))
                if (remainingDays > 0) add(DurationSegment(remainingDays.toString(), "天"))
            }
        return DurationParts(
            value = weeks.toString(),
            unit = if (remainingDays == 0) "周" else "周 $remainingDays 天",
            segments = segments,
        )
    }

    return DurationParts(
        value = absoluteDays.toString(),
        unit = "天",
        segments = listOf(DurationSegment(absoluteDays.toString(), "天")),
    )
}

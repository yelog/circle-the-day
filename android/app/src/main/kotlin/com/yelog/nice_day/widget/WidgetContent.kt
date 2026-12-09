package com.yelog.nice_day.widget

internal data class WidgetContent(
    val kindLabel: String,
    val title: String,
    val eyebrow: String,
    val value: String,
    val unit: String,
    val footerDate: String,
    val footerNote: String,
    val valueSizeSp: Float = 40f,
    val progress: Int? = null,
    val progressMax: Int = 100,
    val eventId: String? = null,
) {
    val spokenValue: String
        get() =
            listOf(value, unit)
                .filter { it.isNotBlank() }
                .joinToString(" ")

    val accessibleText: String
        get() =
            listOf(title, eyebrow, spokenValue, footerDate, footerNote)
                .filter { it.isNotBlank() }
                .joinToString("，")
}

internal data class WidgetCardLayoutSpec(
    val valueSizeSp: Float,
    val unitSizeSp: Float,
)

internal fun calculateWidgetCardLayout(
    widthDp: Int,
    heightDp: Int,
    content: WidgetContent,
): WidgetCardLayoutSpec {
    val widthValueSize =
        when {
            widthDp < 160 -> 30f
            widthDp < 190 -> 34f
            else -> 40f
        }
    val widthUnitSize =
        when {
            widthDp < 160 -> 10f
            widthDp < 190 -> 11f
            else -> 13f
        }
    val heightValueCap = if (heightDp < 135) 34f else 40f
    return WidgetCardLayoutSpec(
        valueSizeSp = minOf(content.valueSizeSp, widthValueSize, heightValueCap),
        unitSizeSp = if (heightDp < 135) minOf(widthUnitSize, 12f) else widthUnitSize,
    )
}

internal fun conservativeWidgetWidthDp(
    minWidthDp: Int,
    maxWidthDp: Int,
    fallbackDp: Int,
): Int =
    listOf(minWidthDp, maxWidthDp)
        .filter { it > 0 }
        .minOrNull()
        ?: fallbackDp

internal fun buildWidgetContent(
    config: WidgetConfig?,
    today: CalendarDate,
    yearFormat: WidgetFormat = WidgetFormat.AUTOMATIC,
): WidgetContent =
    when (config?.kind) {
        null, WidgetKind.YEAR -> annualContent(today, yearFormat)
        WidgetKind.EMPTY -> emptyContent()
        WidgetKind.COUNTDOWN, WidgetKind.MONTHLY -> countdownContent(config, today)
        WidgetKind.DUE -> dueContent(config, today)
        WidgetKind.ANNIVERSARY -> anniversaryContent(config, today)
        WidgetKind.LUNAR -> lunarContent(config, today)
    }

private fun emptyContent(): WidgetContent =
    WidgetContent(
        kindLabel = "",
        title = "圈个日子",
        eyebrow = "还没有日子",
        value = "添加",
        unit = "",
        footerDate = "打开 App 添加",
        footerNote = "",
        valueSizeSp = 30f,
    )

private fun annualContent(
    today: CalendarDate,
    format: WidgetFormat,
): WidgetContent {
    val total = CalendarDate.daysInYear(today.year)
    val currentDay = dayOfYear(today)
    val percent = currentDay * 100 / total
    val duration =
        formatDuration(
            from = today,
            to = CalendarDate(today.year, 12, 31),
            format = format,
            zeroIsToday = false,
        )
    return WidgetContent(
        kindLabel = "年度",
        title = "${today.year} 年度进度",
        eyebrow = "今年还剩",
        value = duration.value,
        unit = duration.unit,
        footerDate = "第 $currentDay / $total 天",
        footerNote = "$percent%",
        progress = currentDay,
        progressMax = total,
    )
}

private fun countdownContent(config: WidgetConfig, today: CalendarDate): WidgetContent {
    val start = requireNotNull(config.date)
    val monthly = config.kind == WidgetKind.MONTHLY
    val target = if (monthly) nextMonthlyDate(start, today) else start
    val delta = daysBetween(today, target)
    return eventContent(
        kindLabel = if (monthly) "每月" else "倒数",
        title = config.title,
        eyebrow =
            when {
                delta == 0 -> "就是"
                delta > 0 -> "还有"
                else -> "已过"
            },
        duration =
            formatDuration(
                from = today,
                to = target,
                format = config.format,
            ),
        footerDate = target.chineseLabel(),
        footerNote = if (monthly) "每月 ${start.day} 日" else "目标日期",
        valueSizeSp = if (delta == 0) 32f else 40f,
        eventId = config.id,
    )
}

private fun dueContent(config: WidgetConfig, today: CalendarDate): WidgetContent {
    val target = requireNotNull(config.date)
    val delta = daysBetween(today, target)
    return eventContent(
        kindLabel = "预产",
        title = config.title,
        eyebrow =
            when {
                delta == 0 -> "就是"
                delta > 0 -> "还有"
                else -> "已过"
            },
        duration =
            formatDuration(
                from = today,
                to = target,
                format = config.format,
                automaticWeeks = true,
            ),
        footerDate = target.chineseLabel(),
        footerNote = "预产日期",
        valueSizeSp = if (delta == 0) 32f else 40f,
        eventId = config.id,
    )
}

private fun anniversaryContent(config: WidgetConfig, today: CalendarDate): WidgetContent {
    val original = requireNotNull(config.date)
    var year = maxOf(today.year, original.year)
    var target = clampToMonth(year, original.month, original.day)
    if (target < today) {
        year += 1
        target = clampToMonth(year, original.month, original.day)
    }
    val years = year - original.year
    val delta = daysBetween(today, target)
    return eventContent(
        kindLabel = "纪念",
        title = config.title,
        eyebrow = if (delta == 0) "就是" else "还有",
        duration =
            formatDuration(
                from = today,
                to = target,
                format = config.format,
            ),
        footerDate = target.chineseLabel(),
        footerNote = if (years > 0) "$years 周年" else "起点",
        valueSizeSp = if (delta == 0) 32f else 40f,
        eventId = config.id,
    )
}

private fun lunarContent(config: WidgetConfig, today: CalendarDate): WidgetContent {
    val monthly = config.monthly
    val kindLabel = if (monthly) "农历每月" else "农历"
    val target = config.dates.firstOrNull { it >= today }
        ?: return WidgetContent(
            kindLabel = kindLabel,
            title = config.title,
            eyebrow = if (monthly) "农历每月已用完" else "农历日期已用完",
            value = "打开圈个日子",
            unit = "",
            footerDate = "",
            footerNote = "更新农历日期",
            valueSizeSp = 26f,
            eventId = config.id,
        )
    val delta = daysBetween(today, target)
    return eventContent(
        kindLabel = kindLabel,
        title = config.title,
        eyebrow = if (delta == 0) "$kindLabel · 就是" else "$kindLabel · 还有",
        duration =
            formatDuration(
                from = today,
                to = target,
                format = config.format,
            ),
        footerDate = target.chineseLabel(),
        footerNote = kindLabel,
        valueSizeSp = if (delta == 0) 32f else 40f,
        eventId = config.id,
    )
}

private fun eventContent(
    kindLabel: String,
    title: String,
    eyebrow: String,
    duration: DurationParts,
    footerDate: String,
    footerNote: String,
    valueSizeSp: Float,
    eventId: String?,
): WidgetContent =
    WidgetContent(
        kindLabel = kindLabel,
        title = title,
        eyebrow = eyebrow,
        value = duration.value,
        unit = duration.unit,
        footerDate = footerDate,
        footerNote = footerNote,
        valueSizeSp = valueSizeSp,
        eventId = eventId,
    )

package com.yelog.nice_day.widget

import java.util.Locale
import kotlin.math.floor

internal data class AgendaRow(
    val dateLabel: String,
    val title: String,
    val remainingLabel: String,
    val metricSegments: List<DurationSegment>,
    val directionLabel: String,
    val isToday: Boolean,
    val isPast: Boolean,
    val eventId: String? = null,
) {
    val metricLabel: String
        get() =
            metricSegments
                .joinToString(" ") { segment ->
                    listOf(segment.value, segment.unit)
                        .filter { it.isNotBlank() }
                        .joinToString(" ")
                }

    val spokenRemainingLabel: String
        get() =
            when {
                isToday -> "今天"
                metricLabel.isBlank() -> directionLabel
                else -> "$directionLabel $metricLabel"
            }
}

internal data class AgendaContent(
    val rows: List<AgendaRow>,
    val savedCount: Int,
    val yearRemainingDays: Int,
    val yearRemainingLabel: String = "$yearRemainingDays 天",
) {
    val count: Int
        get() = rows.size

    fun shouldShowYearFooter(layout: AgendaLayoutSpec): Boolean =
        rows.isNotEmpty() && layout.showYearFooter
}

internal data class AgendaLayoutSpec(
    val visibleRows: Int,
    val rowHeightDp: Int,
    val showOverflow: Boolean,
    val overflowTextSizeSp: Float,
    val showEmptySubtitle: Boolean,
    val showYearFooter: Boolean,
    val enlargeRowText: Boolean,
    val narrowWidth: Boolean,
    val stackedRows: Boolean,
    val showDateInRows: Boolean,
    val rowDateTextSizeSp: Float,
    val rowTitleTextSizeSp: Float,
    val rowMetricValueTextSizeSp: Float,
    val rowMetricUnitTextSizeSp: Float,
    val yearFooterTextSizeSp: Float,
    val contentPaddingHorizontalDp: Int = 16,
    val contentPaddingVerticalDp: Int = 14,
    val emptyTitleTextSizeSp: Float = 15f,
    val emptySubtitleTextSizeSp: Float = 12f,
    val compactSquare: Boolean = false,
    val splitMetricGroups: Boolean = false,
)

internal fun buildAgendaContent(
    configs: List<WidgetConfig>,
    today: CalendarDate,
    yearFormat: WidgetFormat = WidgetFormat.AUTOMATIC,
    savedCount: Int = configs.size,
): AgendaContent {
    val occurrences =
        configs.mapIndexedNotNull { index, config ->
            occurrence(config, today)?.let { target ->
                IndexedOccurrence(index, config, target)
            }
        }
    val upcoming =
        occurrences
            .filter { it.target >= today }
            .sortedWith(compareBy<IndexedOccurrence>({ it.target }, { it.inputIndex }))
    val past =
        occurrences
            .filter { it.target < today }
            .sortedWith(
                compareByDescending<IndexedOccurrence> { it.target }
                    .thenBy { it.inputIndex },
            )

    return AgendaContent(
        rows =
            (upcoming + past).map { occurrence ->
                val delta = daysBetween(today, occurrence.target)
                val duration =
                    formatDuration(
                        from = today,
                        to = occurrence.target,
                        format = occurrence.config.format,
                        automaticWeeks = occurrence.config.kind == WidgetKind.DUE,
                    )
                val directionLabel =
                    when {
                        delta < 0 -> "已过"
                        delta > 0 -> "还有"
                        else -> ""
                    }
                AgendaRow(
                    dateLabel =
                        if (occurrence.target.year == today.year) {
                            String.format(
                                Locale.ROOT,
                                "%02d/%02d",
                                occurrence.target.month,
                                occurrence.target.day,
                            )
                        } else {
                            String.format(
                                Locale.ROOT,
                                "%04d/%02d/%02d",
                                occurrence.target.year,
                                occurrence.target.month,
                                occurrence.target.day,
                            )
                        },
                    title = occurrence.config.title,
                    remainingLabel =
                        if (delta < 0) {
                            "已过 ${duration.label}"
                        } else {
                            duration.label
                        },
                    metricSegments = if (delta == 0) emptyList() else duration.segments,
                    directionLabel = directionLabel,
                    isToday = delta == 0,
                    isPast = delta < 0,
                    eventId = occurrence.config.id,
                )
            },
        savedCount = savedCount,
        yearRemainingDays = daysLeftInYear(today),
        yearRemainingLabel =
            formatDuration(
                from = today,
                to = CalendarDate(today.year, 12, 31),
                format = yearFormat,
                zeroIsToday = false,
            ).label,
    )
}

internal fun calculateAgendaLayout(
    heightDp: Int,
    fontScale: Float,
    widthDp: Int = 220,
    itemCount: Int? = null,
    rowMetrics: List<List<DurationSegment>> = emptyList(),
): AgendaLayoutSpec {
    if (isCompactAgendaSize(widthDp, heightDp)) {
        return calculateCompactAgendaLayout(
            widthDp = widthDp,
            heightDp = heightDp,
            fontScale = fontScale,
            itemCount = itemCount,
            rowMetrics = rowMetrics,
        )
    }

    val scale = fontScale.coerceAtLeast(0.85f)
    val narrowWidth = widthDp < 200
    val stackedRows = widthDp < 220 || scale >= 1.5f
    val showDateInRows = !narrowWidth && scale < 1.3f
    val titleTextSize = if (narrowWidth) 14f else 15f
    val detailTextSize = if (narrowWidth) 10f else 11f
    val metricValueTextSize =
        if (stackedRows) {
            minOf(if (narrowWidth) 18f else 20f, 24f / scale)
                .coerceAtLeast(9f)
        } else {
            if (narrowWidth) 18f else 20f
        }
    val metricUnitTextSize =
        if (stackedRows) {
            minOf(if (narrowWidth) 10f else 11f, 16f / scale)
                .coerceAtLeast(6f)
        } else {
            if (narrowWidth) 10f else 11f
        }
    val minRowHeight =
        maxOf(
            MIN_ROW_HEIGHT_DP,
            if (stackedRows) {
                (titleTextSize + detailTextSize + metricValueTextSize) * scale * 1.2f + 4f
            } else {
                (titleTextSize + detailTextSize) * scale * 1.2f + 2f
            },
        )
    val contentHeight = heightDp - VERTICAL_PADDING_DP
    val footerHeight = maxOf(18f, 14f * scale + 4f) + FOOTER_MARGIN_DP
    val footerMinimumRows =
        if (itemCount == null) {
            MAX_VISIBLE_ROWS
        } else {
            maxOf(MIN_ROWS_FOR_FOOTER, itemCount).coerceAtMost(MAX_VISIBLE_ROWS)
        }
    val showYearFooter =
        itemCount != 0 &&
            contentHeight >= footerMinimumRows * minRowHeight + footerHeight
    val rowsAreaBeforeOverflow = contentHeight - if (showYearFooter) footerHeight else 0f
    val capacityBeforeOverflow =
        floor(rowsAreaBeforeOverflow / minRowHeight)
            .toInt()
            .coerceIn(0, MAX_VISIBLE_ROWS)
    val overflowTextSize = if (narrowWidth) 10f else 11f
    val overflowHeight = overflowTextSize * scale * 1.2f + 4f
    val capacityWithOverflow =
        floor((rowsAreaBeforeOverflow - overflowHeight) / minRowHeight)
            .toInt()
            .coerceIn(0, MAX_VISIBLE_ROWS)
    val showOverflow =
        itemCount != null &&
            itemCount > capacityBeforeOverflow &&
            capacityWithOverflow > 0
    val rowsArea = rowsAreaBeforeOverflow - if (showOverflow) overflowHeight else 0f
    val visibleRows =
        floor(rowsArea / minRowHeight)
            .toInt()
            .coerceIn(0, MAX_VISIBLE_ROWS)
            .let { capacity -> itemCount?.let { minOf(capacity, it) } ?: capacity }
    val rowHeightDp =
        if (visibleRows > 0) {
            floor(rowsArea / visibleRows).toInt().coerceAtLeast(1)
        } else {
            0
        }
    val enlargeRowText = rowHeightDp >= 48 && !stackedRows
    return AgendaLayoutSpec(
        visibleRows = visibleRows,
        rowHeightDp = rowHeightDp,
        showOverflow = showOverflow,
        overflowTextSizeSp = overflowTextSize,
        showEmptySubtitle = contentHeight - headerHeightDp(scale) >= 52f * scale,
        showYearFooter = showYearFooter,
        enlargeRowText = enlargeRowText,
        narrowWidth = narrowWidth,
        stackedRows = stackedRows,
        showDateInRows = showDateInRows,
        rowDateTextSizeSp = detailTextSize,
        rowTitleTextSizeSp =
            if (enlargeRowText) titleTextSize + 1f else titleTextSize,
        rowMetricValueTextSizeSp =
            if (enlargeRowText) metricValueTextSize + 2f else metricValueTextSize,
        rowMetricUnitTextSizeSp =
            if (enlargeRowText) metricUnitTextSize + 1f else metricUnitTextSize,
        yearFooterTextSizeSp = if (narrowWidth) 10f else 11f,
        contentPaddingHorizontalDp = 16,
        contentPaddingVerticalDp = 14,
        emptyTitleTextSizeSp = 15f,
        emptySubtitleTextSizeSp = 12f,
    )
}

internal fun isCompactAgendaSize(
    widthDp: Int,
    heightDp: Int,
): Boolean =
    widthDp in 1..COMPACT_MAX_SIZE_DP &&
        heightDp in 1..COMPACT_MAX_SIZE_DP

private fun calculateCompactAgendaLayout(
    widthDp: Int,
    heightDp: Int,
    fontScale: Float,
    itemCount: Int?,
    rowMetrics: List<List<DurationSegment>>,
): AgendaLayoutSpec {
    val scale = fontScale.coerceAtLeast(0.85f)
    val sizeDp = minOf(widthDp, heightDp)
    val type = compactTypeScale(sizeDp)
    val horizontalPadding = compactHorizontalPaddingDp(sizeDp)
    val verticalPadding = COMPACT_VERTICAL_PADDING_DP
    val contentHeight = heightDp - 2 * verticalPadding
    val availableWidth = widthDp - 2 * horizontalPadding
    var titleSize = type.titleSizeSp
    var statusSize = type.statusSizeSp
    var valueSize = type.valueSizeSp
    var unitSize = type.unitSizeSp

    val widestMetricGroup =
        estimateWidestMetricGroupWidthDp(
            rows = rowMetrics,
            valueSizeSp = valueSize,
            unitSizeSp = unitSize,
            scale = scale,
        )
    if (widestMetricGroup > availableWidth && widestMetricGroup > 0f) {
        val fit = availableWidth / widestMetricGroup
        titleSize *= fit
        statusSize *= fit
        valueSize *= fit
        unitSize *= fit
    }

    val combinedMetricWidth =
        estimateCombinedMetricWidthDp(
            rows = rowMetrics,
            valueSizeSp = valueSize,
            unitSizeSp = unitSize,
            scale = scale,
        )
    val stackedRows =
        scale >= COMPACT_STACKED_FONT_SCALE ||
            (availableWidth > 0 && combinedMetricWidth > availableWidth * COMPACT_STACKED_WIDTH_RATIO)
    val splitMetricGroups =
        stackedRows &&
            (
                scale >= COMPACT_SPLIT_METRIC_FONT_SCALE ||
                    combinedMetricWidth > availableWidth - 1f
            )
    val metricLineCount =
        if (splitMetricGroups) {
            rowMetrics.maxOfOrNull { it.size }
                ?.coerceIn(1, 2)
                ?: 2
        } else {
            1
        }
    var requiredRowHeight =
        requiredCompactRowHeightDp(
            stackedRows = stackedRows,
            titleSizeSp = titleSize,
            statusSizeSp = statusSize,
            valueSizeSp = valueSize,
            metricLineCount = metricLineCount,
            scale = scale,
        )
    if (requiredRowHeight > contentHeight && requiredRowHeight > 0f) {
        val scalableHeight = requiredRowHeight - COMPACT_ROW_CONTENT_GAP_DP
        val fit =
            if (scalableHeight > 0f) {
                (contentHeight - COMPACT_ROW_CONTENT_GAP_DP) / scalableHeight
            } else {
                0f
            }
        titleSize *= fit
        statusSize *= fit
        valueSize *= fit
        unitSize *= fit
        requiredRowHeight =
            requiredCompactRowHeightDp(
                stackedRows = stackedRows,
                titleSizeSp = titleSize,
                statusSizeSp = statusSize,
                valueSizeSp = valueSize,
                metricLineCount = metricLineCount,
                scale = scale,
            )
    }
    val capacity =
        floor(contentHeight / requiredRowHeight.coerceAtLeast(1f) + COMPACT_CAPACITY_EPSILON)
            .toInt()
            .coerceIn(0, COMPACT_MAX_ROWS)
    val visibleRows =
        itemCount?.let { minOf(capacity, it) } ?: capacity
    val rowHeightDp =
        if (visibleRows > 0) {
            (contentHeight / visibleRows).coerceAtLeast(1)
        } else {
            0
        }

    return AgendaLayoutSpec(
        visibleRows = visibleRows,
        rowHeightDp = rowHeightDp,
        showOverflow = false,
        overflowTextSizeSp = statusSize,
        showEmptySubtitle = contentHeight >= 44f * scale,
        showYearFooter = false,
        enlargeRowText = false,
        narrowWidth = true,
        stackedRows = stackedRows,
        showDateInRows = false,
        rowDateTextSizeSp = statusSize,
        rowTitleTextSizeSp = titleSize,
        rowMetricValueTextSizeSp = valueSize,
        rowMetricUnitTextSizeSp = unitSize,
        yearFooterTextSizeSp = statusSize,
        contentPaddingHorizontalDp = horizontalPadding,
        contentPaddingVerticalDp = verticalPadding,
        emptyTitleTextSizeSp = maxOf(12f, titleSize),
        emptySubtitleTextSizeSp = maxOf(9f, statusSize + 1f),
        compactSquare = true,
        splitMetricGroups = splitMetricGroups,
    )
}

private data class CompactTypeScale(
    val titleSizeSp: Float,
    val statusSizeSp: Float,
    val valueSizeSp: Float,
    val unitSizeSp: Float,
)

private fun compactTypeScale(sizeDp: Int): CompactTypeScale =
    when {
        sizeDp < COMPACT_MEDIUM_MIN_SIZE_DP ->
            CompactTypeScale(
                titleSizeSp = 10f,
                statusSizeSp = 7f,
                valueSizeSp = 14f,
                unitSizeSp = 7f,
            )

        sizeDp < COMPACT_ROOMY_MIN_SIZE_DP ->
            CompactTypeScale(
                titleSizeSp = 13f,
                statusSizeSp = 8f,
                valueSizeSp = 18f,
                unitSizeSp = 9.5f,
            )

        else ->
            CompactTypeScale(
                titleSizeSp = 15f,
                statusSizeSp = 9.5f,
                valueSizeSp = 21f,
                unitSizeSp = 10.5f,
            )
    }

private fun compactHorizontalPaddingDp(sizeDp: Int): Int =
    when {
        sizeDp < COMPACT_MEDIUM_MIN_SIZE_DP -> 4
        sizeDp < COMPACT_ROOMY_MIN_SIZE_DP -> 5
        else -> 8
    }

private fun requiredCompactRowHeightDp(
    stackedRows: Boolean,
    titleSizeSp: Float,
    statusSizeSp: Float,
    valueSizeSp: Float,
    metricLineCount: Int,
    scale: Float,
): Float {
    val titleHeight = titleSizeSp * scale * COMPACT_LINE_HEIGHT_FACTOR
    val statusHeight = statusSizeSp * scale * COMPACT_LINE_HEIGHT_FACTOR
    val metricHeight =
        valueSizeSp *
            scale *
            COMPACT_LINE_HEIGHT_FACTOR *
            metricLineCount
    return if (stackedRows) {
        titleHeight + statusHeight + metricHeight + COMPACT_ROW_CONTENT_GAP_DP
    } else {
        maxOf(titleHeight + statusHeight, metricHeight) + COMPACT_ROW_CONTENT_GAP_DP
    }
}

private fun estimateWidestMetricGroupWidthDp(
    rows: List<List<DurationSegment>>,
    valueSizeSp: Float,
    unitSizeSp: Float,
    scale: Float,
): Float =
    rows
        .asSequence()
        .flatten()
        .maxOfOrNull {
            estimateMetricSegmentWidthDp(
                segment = it,
                valueSizeSp = valueSizeSp,
                unitSizeSp = unitSizeSp,
                scale = scale,
            )
        }
        ?: 0f

private fun estimateCombinedMetricWidthDp(
    rows: List<List<DurationSegment>>,
    valueSizeSp: Float,
    unitSizeSp: Float,
    scale: Float,
): Float =
    rows.maxOfOrNull { segments ->
        segments
            .sumOf {
                estimateMetricSegmentWidthDp(
                    segment = it,
                    valueSizeSp = valueSizeSp,
                    unitSizeSp = unitSizeSp,
                    scale = scale,
                ).toDouble()
            }.toFloat() +
            COMPACT_METRIC_GROUP_GAP_DP *
            (segments.size - 1).coerceAtLeast(0).toFloat()
    } ?: 0f

private fun estimateMetricSegmentWidthDp(
    segment: DurationSegment,
    valueSizeSp: Float,
    unitSizeSp: Float,
    scale: Float,
): Float {
    val valueWidth = segment.value.length * valueSizeSp * scale * COMPACT_NUMBER_EM
    val unitWidth =
        segment.unit.sumOf { character ->
            if (character.code < 128) {
                COMPACT_LATIN_UNIT_EM.toDouble()
            } else {
                COMPACT_CJK_UNIT_EM.toDouble()
            }
        }.toFloat() * unitSizeSp * scale
    return valueWidth + unitWidth + if (segment.unit.isBlank()) 0f else 1f
}

internal fun conservativeAgendaHeightDp(
    minHeightDp: Int,
    maxHeightDp: Int,
): Int =
    listOf(minHeightDp, maxHeightDp)
        .filter { it > 0 }
        .minOrNull()
        ?: DEFAULT_AGENDA_HEIGHT_DP

private data class IndexedOccurrence(
    val inputIndex: Int,
    val config: WidgetConfig,
    val target: CalendarDate,
)

private fun occurrence(
    config: WidgetConfig,
    today: CalendarDate,
): CalendarDate? =
    when (config.kind) {
        WidgetKind.COUNTDOWN, WidgetKind.DUE ->
            config.date

        WidgetKind.ANNIVERSARY ->
            config.date?.let { nextAnniversary(it, today) }

        WidgetKind.MONTHLY ->
            config.date?.let { nextMonthlyDate(it, today) }

        WidgetKind.LUNAR ->
            config.dates.firstOrNull { it >= today } ?: config.dates.lastOrNull()

        WidgetKind.YEAR, WidgetKind.EMPTY -> null
    }

private fun nextAnniversary(
    original: CalendarDate,
    today: CalendarDate,
): CalendarDate {
    var year = maxOf(today.year, original.year)
    var target = clampToMonth(year, original.month, original.day)
    if (target < today) {
        year += 1
        target = clampToMonth(year, original.month, original.day)
    }
    return target
}

private fun headerHeightDp(fontScale: Float): Float = 34f + 14f * fontScale

private const val VERTICAL_PADDING_DP = 28f
private const val MIN_ROW_HEIGHT_DP = 36f
private const val MAX_VISIBLE_ROWS = 6
private const val MIN_ROWS_FOR_FOOTER = 4
private const val DEFAULT_AGENDA_HEIGHT_DP = 140
private const val FOOTER_MARGIN_DP = 4f
private const val COMPACT_MAX_SIZE_DP = 200
internal const val COMPACT_MAX_ROWS = 4
private const val COMPACT_MEDIUM_MIN_SIZE_DP = 126
private const val COMPACT_ROOMY_MIN_SIZE_DP = 158
private const val COMPACT_VERTICAL_PADDING_DP = 4
private const val COMPACT_STACKED_FONT_SCALE = 1.45f
private const val COMPACT_SPLIT_METRIC_FONT_SCALE = 1.8f
private const val COMPACT_STACKED_WIDTH_RATIO = 0.76f
private const val COMPACT_LINE_HEIGHT_FACTOR = 1.2f
private const val COMPACT_ROW_CONTENT_GAP_DP = 1f
private const val COMPACT_CAPACITY_EPSILON = 0.0001f
private const val COMPACT_METRIC_GROUP_GAP_DP = 4f
private const val COMPACT_NUMBER_EM = 0.62f
private const val COMPACT_LATIN_UNIT_EM = 0.6f
private const val COMPACT_CJK_UNIT_EM = 1f

package com.yelog.nice_day.widget

import android.content.res.Configuration
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.view.View.MeasureSpec
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.RemoteViews
import android.widget.TextView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.yelog.nice_day.R
import kotlin.math.abs
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AgendaWidgetLayoutInstrumentedTest {
    private val context =
        InstrumentationRegistry.getInstrumentation().targetContext
    private val today = CalendarDate(2026, 12, 7)
    private val appearance =
        WidgetAppearance.resolve(
            context,
            WidgetState.parse(
                """{"version":2,"main":{"kind":"year"},"agenda":[]}""",
            ),
        )

    @Test
    fun nonEmptyRowsRemoveTheHeaderAndRenderTodayOnTheRight() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.COUNTDOWN, "已经过去", date(2026, 12, 1)),
                        config(WidgetKind.COUNTDOWN, "今天项目", date(2026, 12, 7)),
                        config(WidgetKind.COUNTDOWN, "未来计划", date(2026, 12, 9)),
                    ),
                today = today,
            )
        val root = render(content, heightDp = 342, widthDp = 260, fontScale = 1f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)

        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_header).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_count).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_divider).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_overflow).visibility)
        assertEquals(3, rows.childCount)

        val todayRow = rowByTitle(rows, "今天项目")
        assertEquals("12/07", todayRow.findViewById<TextView>(R.id.agenda_row_date).text.toString())
        assertEquals(View.GONE, todayRow.findViewById<View>(R.id.agenda_row_status).visibility)
        assertEquals(
            "今天",
            todayRow.findViewById<TextView>(R.id.agenda_row_metric_today).text.toString(),
        )
        assertEquals(
            appearance.palette.accent,
            todayRow.findViewById<TextView>(R.id.agenda_row_metric_today).currentTextColor,
        )

        val futureRow = rowByTitle(rows, "未来计划")
        assertEquals("12/09", futureRow.findViewById<TextView>(R.id.agenda_row_date).text.toString())
        assertEquals("还有", futureRow.findViewById<TextView>(R.id.agenda_row_status).text.toString())
        assertEquals("2", futureRow.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("天", futureRow.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())

        val pastRow = rowByTitle(rows, "已经过去")
        assertEquals("已过", pastRow.findViewById<TextView>(R.id.agenda_row_status).text.toString())
        assertEquals("6", pastRow.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("天", pastRow.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())

        for (index in 0 until rows.childCount) {
            val row = rows.getChildAt(index)
            assertNoHorizontalOverlap(row)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val description = root.contentDescription.toString()
            assertTrue(description.contains("12/07，今天项目，今天"))
            assertTrue(description.contains("12/09，未来计划，还有 2 天"))
            assertTrue(description.contains("12/01，已经过去，已过 6 天"))
        }
    }

    @Test
    fun mixedUnitsUseSeparateLargeNumbersAndSmallUnitLabels() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(
                            WidgetKind.COUNTDOWN,
                            "周和天",
                            date(2026, 2, 10),
                            format = WidgetFormat.WEEKS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            "月和天",
                            date(2026, 3, 2),
                            format = WidgetFormat.MONTHS,
                        ),
                    ),
                today = CalendarDate(2026, 1, 31),
            )
        val root = render(content, heightDp = 342, widthDp = 260, fontScale = 1f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
        val layout = calculateAgendaLayout(342, 1f, widthDp = 260, itemCount = 2)
        val metrics = context.resources.displayMetrics
        val expectedValueSize =
            TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_SP,
                layout.rowMetricValueTextSizeSp,
                metrics,
            )
        val expectedUnitSize =
            TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_SP,
                layout.rowMetricUnitTextSizeSp,
                metrics,
            )

        val weeks = rowByTitle(rows, "周和天")
        val weekValue1 = weeks.findViewById<TextView>(R.id.agenda_row_value_1)
        assertEquals("1", weekValue1.text.toString())
        assertEquals("周", weeks.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertEquals("3", weeks.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
        assertEquals("天", weeks.findViewById<TextView>(R.id.agenda_row_unit_2).text.toString())
        assertEquals(expectedValueSize, weekValue1.textSize, 0.1f)
        assertEquals(
            expectedUnitSize,
            weeks.findViewById<TextView>(R.id.agenda_row_unit_1).textSize,
            0.1f,
        )
        assertEquals(
            appearance.palette.primary,
            weeks.findViewById<TextView>(R.id.agenda_row_title).currentTextColor,
        )
        assertNoHorizontalOverlap(weeks)

        val months = rowByTitle(rows, "月和天")
        assertEquals("1", months.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("个月", months.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertEquals("2", months.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
        assertEquals("天", months.findViewById<TextView>(R.id.agenda_row_unit_2).text.toString())
        assertNoHorizontalOverlap(months)
    }

    @Test
    fun compactSquareRemoteViewsRenderFourRowsWithoutVisualOverflow() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.COUNTDOWN, "今天项目", date(2026, 12, 7)),
                        config(WidgetKind.COUNTDOWN, "冬日旅行", date(2026, 12, 9)),
                        config(
                            WidgetKind.COUNTDOWN,
                            "周和天",
                            date(2026, 12, 17),
                            format = WidgetFormat.WEEKS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            "月和天",
                            date(2027, 2, 10),
                            format = WidgetFormat.MONTHS,
                        ),
                    ) +
                        (1..4).map { index ->
                            config(WidgetKind.COUNTDOWN, "溢出 $index", date(2027, 3, index))
                        },
                today = today,
            )
        val root = render(content, heightDp = 140, widthDp = 140, fontScale = 1f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)

        assertEquals(4, rows.childCount)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_header).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_divider).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_overflow).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_year_footer).visibility)
        for (index in 0 until rows.childCount) {
            assertWithinOnePixel(dp(33), rows.getChildAt(index).height)
            assertNoHorizontalOverlap(rows.getChildAt(index))
        }
        assertRowsFit(rows)

        val todayRow = rowByTitle(rows, "今天项目")
        assertEquals(View.GONE, todayRow.findViewById<View>(R.id.agenda_row_detail).visibility)
        assertEquals(
            "今天",
            todayRow.findViewById<TextView>(R.id.agenda_row_metric_today).text.toString(),
        )

        val futureRow = rowByTitle(rows, "冬日旅行")
        assertEquals(View.GONE, futureRow.findViewById<View>(R.id.agenda_row_date).visibility)
        assertEquals(
            View.GONE,
            futureRow.findViewById<View>(R.id.agenda_row_detail_separator).visibility,
        )
        assertEquals("还有", futureRow.findViewById<TextView>(R.id.agenda_row_status).text.toString())
        assertEquals("2", futureRow.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("天", futureRow.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertTrue(
            futureRow.findViewById<TextView>(R.id.agenda_row_status).textSize <
                futureRow.findViewById<TextView>(R.id.agenda_row_title).textSize,
        )

        val weeks = rowByTitle(rows, "周和天")
        assertEquals("1", weeks.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("周", weeks.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertEquals("3", weeks.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
        assertEquals("天", weeks.findViewById<TextView>(R.id.agenda_row_unit_2).text.toString())

        val months = rowByTitle(rows, "月和天")
        assertEquals("2", months.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("个月", months.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertEquals("3", months.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
        assertEquals("天", months.findViewById<TextView>(R.id.agenda_row_unit_2).text.toString())

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val description = root.contentDescription.toString()
            assertTrue(description.contains("另 4 项"))
            assertTrue(description.contains("1 周 3 天"))
            assertTrue(description.contains("2 个月 3 天"))
        }
    }

    @Test
    fun compactSquareLargeTypeDropsRowsButKeepsOverflowAccessible() {
        val content =
            buildAgendaContent(
                configs =
                    (1..8).map { index ->
                        config(
                            WidgetKind.COUNTDOWN,
                            "日子 $index",
                            date(2026, 12, 20),
                            format = WidgetFormat.WEEKS,
                        )
                    },
                today = today,
            )
        val root = render(content, heightDp = 140, widthDp = 140, fontScale = 1.5f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
        val layout = calculateAgendaLayout(140, 1.5f, widthDp = 140, itemCount = content.count)

        assertEquals(1, layout.visibleRows)
        assertEquals(layout.visibleRows, rows.childCount)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_overflow).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_year_footer).visibility)
        for (index in 0 until rows.childCount) {
            assertWithinOnePixel(dp(layout.rowHeightDp), rows.getChildAt(index).height)
            assertNoHorizontalOverlap(rows.getChildAt(index))
        }
        assertRowsFit(rows)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertTrue(
                root.contentDescription
                    .toString()
                    .contains("另 ${content.count - layout.visibleRows} 项"),
            )
        }
    }

    @Test
    fun compactRemoteViewsUseOneRootAndResetPaddingAfterResize() {
        val content =
            buildAgendaContent(
                listOf(config(WidgetKind.COUNTDOWN, "冬日旅行", date(2026, 12, 9))),
                today,
            )
        val renderContext = configuredContext(fontScale = 1f)
        val compact =
            remoteViews(
                renderContext = renderContext,
                content = content,
                heightDp = 140,
                widthDp = 140,
                fontScale = 1f,
            )
        val wide =
            remoteViews(
                renderContext = renderContext,
                content = content,
                heightDp = 168,
                widthDp = 220,
                fontScale = 1f,
            )

        assertEquals(R.layout.nice_day_agenda_widget, compact.layoutId)
        assertEquals(R.layout.nice_day_agenda_widget, wide.layoutId)

        val root = compact.apply(renderContext, FrameLayout(renderContext))
        val contentView = root.findViewById<View>(R.id.agenda_widget_content)
        assertEquals(dp(5), contentView.paddingLeft)
        assertEquals(dp(5), contentView.paddingRight)
        assertEquals(dp(4), contentView.paddingTop)
        assertEquals(dp(4), contentView.paddingBottom)
        assertEquals(
            dp(13).toFloat(),
            root.findViewById<TextView>(R.id.agenda_empty_title).textSize,
            0.5f,
        )

        wide.reapply(renderContext, root)
        assertEquals(dp(16), contentView.paddingLeft)
        assertEquals(dp(16), contentView.paddingRight)
        assertEquals(dp(14), contentView.paddingTop)
        assertEquals(dp(14), contentView.paddingBottom)
        assertEquals(
            dp(15).toFloat(),
            root.findViewById<TextView>(R.id.agenda_empty_title).textSize,
            0.5f,
        )
    }

    @Test
    fun compactRemoteViewsKeepLongNameAndFullMetricGlyphsInsideBoundsAtDoubleFontScale() {
        val longTitle = "跨年长途旅行与家庭聚会计划"
        val content =
            buildAgendaContent(
                listOf(
                    config(
                        WidgetKind.COUNTDOWN,
                        longTitle,
                        date(2153, 11, 13),
                        format = WidgetFormat.MONTHS,
                    ),
                    config(
                        WidgetKind.COUNTDOWN,
                        "稍后计划",
                        date(2153, 11, 14),
                        format = WidgetFormat.MONTHS,
                    ),
                ),
                today = today,
            )

        for (sizeDp in listOf(140, 164)) {
            val renderContext = configuredContext(fontScale = 2f)
            val views =
                remoteViews(
                    renderContext = renderContext,
                    content = content,
                    heightDp = sizeDp,
                    widthDp = sizeDp,
                    fontScale = 2f,
                )
            assertEquals(R.layout.nice_day_agenda_widget, views.layoutId)

            val root = render(views, renderContext, widthDp = sizeDp, heightDp = sizeDp)
            val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
            val row = rowByTitle(rows, longTitle)
            val title = row.findViewById<TextView>(R.id.agenda_row_title)
            val metric = row.findViewById<LinearLayout>(R.id.agenda_row_metric)
            val lastUnit = row.findViewById<TextView>(R.id.agenda_row_unit_2)
            val layout =
                calculateAgendaLayout(
                    heightDp = sizeDp,
                    fontScale = 2f,
                    widthDp = sizeDp,
                    itemCount = content.count,
                    rowMetrics = content.rows.map { it.metricSegments },
                )

            assertEquals(1, layout.visibleRows)
            assertEquals(1, rows.childCount)
            assertEquals(LinearLayout.VERTICAL, metric.orientation)
            assertEquals("1523", row.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
            assertEquals("个月", row.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
            assertEquals("6", row.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
            assertEquals("天", lastUnit.text.toString())
            assertTrue(row.bottom <= rows.height + 1)

            assertNameGlyphsVisible(
                title = title,
                row = row,
                widthDp = sizeDp,
            )
            assertLastGlyphVisible(
                textView = lastUnit,
                row = row,
                rows = rows,
                widthDp = sizeDp,
            )
        }
    }

    @Test
    fun compactNormalTypeIgnoresMetricsOfHiddenRowsAfterFourthCandidate() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.COUNTDOWN, "短读数一", date(2026, 12, 8)),
                        config(WidgetKind.COUNTDOWN, "短读数二", date(2026, 12, 9)),
                        config(WidgetKind.COUNTDOWN, "短读数三", date(2026, 12, 10)),
                        config(WidgetKind.COUNTDOWN, "短读数四", date(2026, 12, 11)),
                        config(
                            WidgetKind.COUNTDOWN,
                            "隐藏超长五",
                            date(9999, 12, 30),
                            format = WidgetFormat.MONTHS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            "隐藏超长六",
                            date(9999, 12, 31),
                            format = WidgetFormat.MONTHS,
                        ),
                    ),
                today = today,
            )
        val candidateMetrics =
            content.rows
                .take(COMPACT_MAX_ROWS)
                .map { it.metricSegments }
        val candidateLayout =
            calculateAgendaLayout(
                heightDp = 164,
                fontScale = 1f,
                widthDp = 164,
                itemCount = content.count,
                rowMetrics = candidateMetrics,
            )
        val allMetricsLayout =
            calculateAgendaLayout(
                heightDp = 164,
                fontScale = 1f,
                widthDp = 164,
                itemCount = content.count,
                rowMetrics = content.rows.map { it.metricSegments },
            )

        assertFalse(candidateLayout.stackedRows)
        assertEquals(4, candidateLayout.visibleRows)
        assertTrue(allMetricsLayout.stackedRows)
        assertTrue(allMetricsLayout.visibleRows < COMPACT_MAX_ROWS)

        val renderContext = configuredContext(fontScale = 1f)
        val root =
            render(
                remoteViews(
                    renderContext = renderContext,
                    content = content,
                    heightDp = 164,
                    widthDp = 164,
                    fontScale = 1f,
                ),
                renderContext,
                widthDp = 164,
                heightDp = 164,
            )
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
        val expectedTitleSize =
            TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_SP,
                candidateLayout.rowTitleTextSizeSp,
                renderContext.resources.displayMetrics,
            )
        val expectedMetricSize =
            TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_SP,
                candidateLayout.rowMetricValueTextSizeSp,
                renderContext.resources.displayMetrics,
            )

        assertEquals(COMPACT_MAX_ROWS, rows.childCount)
        for (title in listOf("短读数一", "短读数二", "短读数三", "短读数四")) {
            val row = rowByTitle(rows, title)
            assertEquals(
                expectedTitleSize,
                row.findViewById<TextView>(R.id.agenda_row_title).textSize,
                0.1f,
            )
            assertEquals(
                expectedMetricSize,
                row.findViewById<TextView>(R.id.agenda_row_value_1).textSize,
                0.1f,
            )
            assertEquals(
                LinearLayout.HORIZONTAL,
                row.findViewById<LinearLayout>(R.id.agenda_row_metric).orientation,
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertTrue(root.contentDescription.toString().contains("另 2 项"))
        }
    }

    @Test
    fun compactMinimumSquareStillRendersFourRowsAtNormalType() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.COUNTDOWN, "今天", date(2026, 12, 7)),
                        config(WidgetKind.COUNTDOWN, "两天后", date(2026, 12, 9)),
                        config(WidgetKind.COUNTDOWN, "五天后", date(2026, 12, 12)),
                        config(WidgetKind.COUNTDOWN, "上周", date(2026, 11, 30)),
                        config(WidgetKind.COUNTDOWN, "溢出", date(2026, 12, 20)),
                    ),
                today = today,
            )
        val root = render(content, heightDp = 110, widthDp = 110, fontScale = 1f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)

        assertEquals(4, rows.childCount)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_overflow).visibility)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_year_footer).visibility)
        for (index in 0 until rows.childCount) {
            assertWithinOnePixel(dp(25), rows.getChildAt(index).height)
            assertNoHorizontalOverlap(rows.getChildAt(index))
        }
        assertRowsFit(rows)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertTrue(root.contentDescription.toString().contains("另 1 项"))
        }
    }

    @Test
    fun overflowReplacesTheNormalCountWithOneSmallLine() {
        val content =
            buildAgendaContent(
                configs =
                    (1..8).map { index ->
                        config(WidgetKind.COUNTDOWN, "日子 $index", date(2026, 12, 20))
                    },
                today = today,
            )
        val root = render(content, heightDp = 168, widthDp = 220, fontScale = 1f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
        val overflow = root.findViewById<TextView>(R.id.agenda_widget_overflow)

        assertEquals(3, rows.childCount)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_header).visibility)
        assertEquals(View.VISIBLE, overflow.visibility)
        assertEquals("另 5 项", overflow.text.toString())
        assertEquals(dp(40), rows.getChildAt(0).minimumHeight)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertTrue(root.contentDescription.toString().contains("另 5 项"))
        }
    }

    @Test
    fun narrowLargeTypeRowsKeepDirectionAndFullMetricsButHideDates() {
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(WidgetKind.COUNTDOWN, "未来计划", date(2026, 12, 9)),
                        config(WidgetKind.COUNTDOWN, "已经过去", date(2026, 12, 1)),
                    ),
                today = today,
            )
        val root = render(content, heightDp = 250, widthDp = 180, fontScale = 1.3f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)

        for (title in listOf("未来计划", "已经过去")) {
            val row = rowByTitle(rows, title)
            assertEquals(View.GONE, row.findViewById<View>(R.id.agenda_row_date).visibility)
            assertEquals(View.GONE, row.findViewById<View>(R.id.agenda_row_detail_separator).visibility)
            assertEquals(View.VISIBLE, row.findViewById<View>(R.id.agenda_row_status).visibility)
            assertEquals(View.VISIBLE, row.findViewById<View>(R.id.agenda_row_value_1).visibility)
            assertNoHorizontalOverlap(row)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val description = root.contentDescription.toString()
            assertTrue(description.contains("12/09，未来计划，还有 2 天"))
            assertTrue(description.contains("12/01，已经过去，已过 6 天"))
        }
    }

    @Test
    fun narrowDoubleFontScaleTypeStacksLongNamesAndTheFullMonthMetric() {
        val futureTitle = "跨年长途旅行与家庭聚会计划"
        val pastTitle = "去年跨年长途旅行与家庭聚会计划"
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(
                            WidgetKind.COUNTDOWN,
                            futureTitle,
                            date(2153, 11, 13),
                            format = WidgetFormat.MONTHS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            pastTitle,
                            date(2025, 1, 2),
                            format = WidgetFormat.MONTHS,
                        ),
                    ),
                today = today,
            )
        val root = render(content, heightDp = 250, widthDp = 180, fontScale = 2f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
        val row = rowByTitle(rows, futureTitle)

        assertEquals(2, rows.childCount)
        assertEquals(LinearLayout.VERTICAL, (row as LinearLayout).orientation)
        assertEquals("1523", row.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("个月", row.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertEquals("6", row.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
        assertEquals("天", row.findViewById<TextView>(R.id.agenda_row_unit_2).text.toString())
        assertEquals(View.GONE, row.findViewById<View>(R.id.agenda_row_date).visibility)
        assertEquals(View.GONE, row.findViewById<View>(R.id.agenda_row_detail_separator).visibility)
        assertEquals(View.VISIBLE, row.findViewById<View>(R.id.agenda_row_status).visibility)

        val copy = row.findViewById<View>(R.id.agenda_row_copy)
        val title = row.findViewById<TextView>(R.id.agenda_row_title)
        val status = row.findViewById<TextView>(R.id.agenda_row_status)
        val metric = row.findViewById<View>(R.id.agenda_row_metric)
        val lastUnit = row.findViewById<TextView>(R.id.agenda_row_unit_2)
        assertTrue(copy.width >= dp(140))
        assertTrue(title.width >= dp(140))
        assertTrue(status.width > 0)
        assertTrue(status.right <= row.right)
        assertTrue(metric.top >= copy.bottom)
        assertTrue(metric.right <= row.right)
        assertTrue(lastUnit.width > 0)
        assertTrue(lastUnit.left >= row.left)
        assertTrue(lastUnit.right <= metric.right)
        assertTrue(lastUnit.right <= row.right)
        assertTrue(lastUnit.bottom <= metric.bottom)
        assertTrue(lastUnit.bottom <= row.bottom)
    }

    @Test
    fun minimumCardStillShowsTheFirstStackedRowAtDoubleFontScale() {
        val firstTitle = "最早跨年长途旅行与家庭聚会计划"
        val content =
            buildAgendaContent(
                configs =
                    listOf(
                        config(
                            WidgetKind.COUNTDOWN,
                            firstTitle,
                            date(2153, 11, 13),
                            format = WidgetFormat.MONTHS,
                        ),
                        config(
                            WidgetKind.COUNTDOWN,
                            "稍后跨年计划",
                            date(2153, 11, 14),
                            format = WidgetFormat.MONTHS,
                        ),
                    ),
                today = today,
            )
        val root = render(content, heightDp = 140, widthDp = 220, fontScale = 2f)
        val rows = root.findViewById<LinearLayout>(R.id.agenda_rows)
        val row = rowByTitle(rows, firstTitle)

        assertEquals(1, rows.childCount)
        assertEquals(View.GONE, root.findViewById<View>(R.id.agenda_widget_overflow).visibility)
        assertEquals(View.GONE, row.findViewById<View>(R.id.agenda_row_date).visibility)
        assertEquals(View.VISIBLE, row.findViewById<View>(R.id.agenda_row_status).visibility)
        assertEquals("1523", row.findViewById<TextView>(R.id.agenda_row_value_1).text.toString())
        assertEquals("个月", row.findViewById<TextView>(R.id.agenda_row_unit_1).text.toString())
        assertEquals("6", row.findViewById<TextView>(R.id.agenda_row_value_2).text.toString())
        assertEquals("天", row.findViewById<TextView>(R.id.agenda_row_unit_2).text.toString())

        val title = row.findViewById<TextView>(R.id.agenda_row_title)
        val lastUnit = row.findViewById<TextView>(R.id.agenda_row_unit_2)
        assertTrue(title.width >= dp(140))
        assertTrue(lastUnit.width > 0)
        assertTrue(lastUnit.right <= row.right)
        assertTrue(lastUnit.bottom <= row.bottom)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertTrue(root.contentDescription.toString().contains("另 1 项"))
        }
    }

    @Test
    fun oneAndTwoRowsFillTheMeasuredCardHeight() {
        val one =
            buildAgendaContent(
                listOf(config(WidgetKind.COUNTDOWN, "唯一", date(2026, 12, 9))),
                today,
            )
        val two =
            buildAgendaContent(
                listOf(
                    config(WidgetKind.COUNTDOWN, "第一", date(2026, 12, 9)),
                    config(WidgetKind.COUNTDOWN, "第二", date(2026, 12, 10)),
                ),
                today,
            )
        val oneRows =
            render(one, heightDp = 168, widthDp = 220, fontScale = 1f)
                .findViewById<LinearLayout>(R.id.agenda_rows)
        val twoRows =
            render(two, heightDp = 168, widthDp = 220, fontScale = 1f)
                .findViewById<LinearLayout>(R.id.agenda_rows)

        assertWithinOnePixel(dp(140), oneRows.getChildAt(0).height)
        assertWithinOnePixel(dp(70), twoRows.getChildAt(0).height)
        assertWithinOnePixel(dp(70), twoRows.getChildAt(1).height)
    }

    private fun render(
        content: AgendaContent,
        heightDp: Int,
        widthDp: Int,
        fontScale: Float,
    ): View {
        val renderContext = configuredContext(fontScale)
        return render(
            views =
                remoteViews(
                    renderContext = renderContext,
                    content = content,
                    heightDp = heightDp,
                    widthDp = widthDp,
                    fontScale = fontScale,
                ),
            renderContext = renderContext,
            widthDp = widthDp,
            heightDp = heightDp,
        )
    }

    private fun configuredContext(fontScale: Float) =
        context.createConfigurationContext(
            Configuration(context.resources.configuration).apply {
                this.fontScale = fontScale
            },
        )

    private fun remoteViews(
        renderContext: android.content.Context,
        content: AgendaContent,
        heightDp: Int,
        widthDp: Int,
        fontScale: Float,
    ): RemoteViews =
        AgendaWidgetProvider.buildRemoteViews(
            context = renderContext,
            content = content,
            heightDp = heightDp,
            fontScale = fontScale,
            appearance = appearance,
            widthDp = widthDp,
        )

    private fun render(
        views: RemoteViews,
        renderContext: android.content.Context,
        widthDp: Int,
        heightDp: Int,
    ): View {
        val root = views.apply(renderContext, FrameLayout(renderContext))
        val width = dp(widthDp)
        val height = dp(heightDp)
        root.measure(
            MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY),
        )
        root.layout(0, 0, width, height)
        return root
    }

    private fun assertNameGlyphsVisible(
        title: TextView,
        row: View,
        widthDp: Int,
    ) {
        val textLayout = requireNotNull(title.layout)
        val firstCharacterWidth = title.paint.measureText(title.text.first().toString())

        assertEquals(View.VISIBLE, title.visibility)
        assertTrue("${widthDp}dp title width", title.width > 0)
        assertTrue("${widthDp}dp title height", title.height > 0)
        assertTrue("${widthDp}dp title line", textLayout.lineCount > 0)
        assertTrue("${widthDp}dp title visible end", textLayout.getLineVisibleEnd(0) > 0)
        assertTrue("${widthDp}dp title width for first glyph", title.width >= firstCharacterWidth)
        assertTrue("${widthDp}dp title right", title.right <= row.right + 1)
        assertTrue("${widthDp}dp title bottom", title.bottom <= row.bottom + 1)
    }

    private fun assertLastGlyphVisible(
        textView: TextView,
        row: View,
        rows: LinearLayout,
        widthDp: Int,
    ) {
        val text = textView.text.toString()
        val textLayout = requireNotNull(textView.layout)
        val lastIndex = text.lastIndex
        val glyphStart = textLayout.getPrimaryHorizontal(lastIndex)
        val glyphEnd = textLayout.getPrimaryHorizontal(lastIndex + 1)
        val glyphTop = textView.top + textLayout.getLineTop(0)
        val glyphBottom = textView.top + textLayout.getLineBottom(0)

        assertEquals(View.VISIBLE, textView.visibility)
        assertTrue("${widthDp}dp last unit width", textView.width > 0)
        assertEquals("${widthDp}dp last unit line", 1, textLayout.lineCount)
        assertTrue("${widthDp}dp glyph start", glyphStart >= 0f)
        assertTrue("${widthDp}dp glyph width", glyphEnd > glyphStart)
        assertTrue("${widthDp}dp glyph inside text view", glyphEnd <= textView.width + 0.5f)
        assertTrue("${widthDp}dp text view right", textView.right <= row.right + 1)
        assertTrue("${widthDp}dp glyph horizontal right", textView.left + glyphEnd <= row.right + 1)
        assertTrue("${widthDp}dp text view bottom", textView.bottom <= row.bottom + 1)
        assertTrue("${widthDp}dp glyph vertical", glyphTop >= 0 && glyphBottom <= row.bottom + 1)
        assertTrue("${widthDp}dp row inside rows", row.bottom <= rows.height + 1)
    }

    private fun assertNoHorizontalOverlap(row: View) {
        val copy = row.findViewById<View>(R.id.agenda_row_copy)
        val todayMetric = row.findViewById<View>(R.id.agenda_row_metric_today)
        val metric: View =
            if (todayMetric?.visibility == View.VISIBLE) {
                requireNotNull(todayMetric)
            } else {
                requireNotNull(row.findViewById(R.id.agenda_row_metric))
            }
        assertTrue(copy.width > 0)
        assertTrue(metric.width > 0)
        if ((row as LinearLayout).orientation == LinearLayout.VERTICAL) {
            assertTrue(metric.top >= copy.bottom)
            assertTrue(metric.left >= row.left)
            assertTrue(metric.right <= row.right)
        } else {
            assertTrue(copy.right <= metric.left)
        }
    }

    private fun assertRowsFit(rows: LinearLayout) {
        assertTrue(rows.height > 0)
        for (index in 0 until rows.childCount) {
            val row = rows.getChildAt(index)
            assertTrue(row.top >= 0)
            assertTrue(row.bottom <= rows.height)
        }
    }

    private fun rowByTitle(
        rows: LinearLayout,
        title: String,
    ): View =
        (0 until rows.childCount)
            .map(rows::getChildAt)
            .first { row ->
                row.findViewById<TextView>(R.id.agenda_row_title).text.toString() == title
            }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            context.resources.displayMetrics,
        ).roundToInt()

    private fun assertWithinOnePixel(
        expected: Int,
        actual: Int,
    ) {
        assertTrue(abs(expected - actual) <= 1)
    }

    private fun date(
        year: Int,
        month: Int,
        day: Int,
    ) = CalendarDate(year, month, day)

    private fun config(
        kind: WidgetKind,
        title: String,
        date: CalendarDate,
        format: WidgetFormat = WidgetFormat.AUTOMATIC,
    ) = WidgetConfig(
        kind = kind,
        title = title,
        date = date,
        dates = emptyList(),
        format = format,
    )
}

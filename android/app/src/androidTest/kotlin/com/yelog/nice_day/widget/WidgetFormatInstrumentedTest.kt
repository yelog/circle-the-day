package com.yelog.nice_day.widget

import android.os.Build
import android.util.TypedValue
import android.widget.FrameLayout
import android.widget.TextView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.yelog.nice_day.R
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetFormatInstrumentedTest {
    private val context =
        InstrumentationRegistry.getInstrumentation().targetContext
    private val today = CalendarDate(2026, 12, 7)

    @Test
    fun rendersAndSpeaksFormattedMonthUnitOnANarrowMainCard() {
        val state =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "main": {
                    "kind": "countdown",
                    "title": "月末",
                    "date": "2026-03-30",
                    "format": "months"
                  },
                  "agenda": []
                }
                """.trimIndent(),
            )
        val content = buildWidgetContent(state.main, CalendarDate(2026, 1, 31), state.yearFormat)
        val views =
            NiceDayWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                appearance = WidgetAppearance.resolve(context, state),
                height = 150,
                width = 150,
            ).apply(context, FrameLayout(context))
        val value = views.findViewById<TextView>(R.id.widget_value)
        val unit = views.findViewById<TextView>(R.id.widget_unit)
        val metrics = context.resources.displayMetrics

        assertEquals("1", value.text.toString())
        assertEquals("个月 30 天", unit.text.toString())
        assertEquals(2, unit.maxLines)
        assertEquals(
            TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, 30f, metrics),
            value.textSize,
            0.1f,
        )
        assertEquals(
            TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, 10f, metrics),
            unit.textSize,
            0.1f,
        )
        assertTrue(content.accessibleText.contains("1 个月 30 天"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertEquals(content.accessibleText, views.contentDescription.toString())
        }
    }

    @Test
    fun rendersFormattedAgendaRowsAndYearFooterAtNarrowWidth() {
        val state =
            WidgetState.parse(
                """
                {
                  "version": 2,
                  "yearFormat": "weeks",
                  "main": {"kind": "year"},
                  "agenda": [
                    {
                      "kind": "countdown",
                      "title": "周和天",
                      "date": "2026-12-17",
                      "format": "weeks"
                    },
                    {
                      "kind": "countdown",
                      "title": "整月",
                      "date": "2027-01-07",
                      "format": "months"
                    }
                  ]
                }
                """.trimIndent(),
            )
        val content = buildAgendaContent(state.agenda, today, state.yearFormat)
        val views =
            AgendaWidgetProvider.buildRemoteViews(
                context = context,
                content = content,
                heightDp = 342,
                fontScale = 1f,
                appearance = WidgetAppearance.resolve(context, state),
                widthDp = 180,
            ).apply(context, FrameLayout(context))
        val footer = views.findViewById<TextView>(R.id.agenda_year_footer)

        assertEquals("3 周 3 天", content.yearRemainingLabel)
        assertEquals("今年还剩 3 周 3 天", footer.text.toString())
        assertTrue(content.rows.map { it.remainingLabel }.contains("1 周 3 天"))
        assertTrue(content.rows.map { it.remainingLabel }.contains("1 个月"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val description = views.contentDescription.toString()
            assertTrue(description.contains("1 周 3 天"))
            assertTrue(description.contains("1 个月"))
            assertTrue(description.contains("今年还剩 3 周 3 天"))
        }
    }
}

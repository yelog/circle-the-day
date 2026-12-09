package com.yelog.nice_day.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import com.yelog.nice_day.R
import kotlin.math.roundToInt

class AgendaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
        WidgetRefresh.syncSchedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        updateWidget(
            context,
            appWidgetManager,
            appWidgetId,
            newOptions,
            WidgetStore.load(context),
            CalendarDate.today(),
        )
        WidgetRefresh.syncSchedule(context)
    }

    override fun onEnabled(context: Context) {
        WidgetRefresh.refresh(context)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        appWidgetIds.forEach { WidgetInstanceStore.delete(context, it) }
        WidgetRefresh.syncSchedule(context)
    }

    override fun onDisabled(context: Context) {
        WidgetRefresh.syncSchedule(context)
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids =
                manager.getAppWidgetIds(
                    ComponentName(context, AgendaWidgetProvider::class.java),
                )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray,
        ) {
            if (ids.isEmpty()) return
            val state = WidgetStore.load(context)
            val today = CalendarDate.today()
            for (id in ids) {
                updateWidget(
                    context = context,
                    manager = manager,
                    id = id,
                    options = manager.getAppWidgetOptions(id),
                    state = state,
                    today = today,
                    instanceConfig = WidgetInstanceStore.load(context, id),
                )
            }
        }

        internal fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            id: Int,
            options: Bundle,
            state: WidgetState,
            today: CalendarDate,
            instanceConfig: WidgetInstanceConfig = WidgetInstanceStore.load(context, id),
            appearance: WidgetAppearance =
                WidgetAppearance.resolve(
                    context = context,
                    state = state,
                    background = instanceConfig.background,
                    appWidgetId = id,
                ),
        ) {
            val minWidth =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val maxWidth =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0)
            val minHeight =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val maxHeight =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            val content =
                buildAgendaContent(
                    configs = resolveAgendaConfigs(state, instanceConfig),
                    today = today,
                    yearFormat = state.yearFormat,
                    savedCount = state.agenda.size,
                )
            val fontScale = context.resources.configuration.fontScale

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val sizedViews =
                    buildSizedRemoteViews(
                        context = context,
                        content = content,
                        options = options,
                        fontScale = fontScale,
                        appearance = appearance,
                    )
                if (sizedViews != null) {
                    manager.updateAppWidget(id, sizedViews)
                    return
                }
            }

            val width =
                conservativeWidgetWidthDp(minWidth, maxWidth, fallbackDp = 220)
            val height = conservativeAgendaHeightDp(minHeight, maxHeight)
            manager.updateAppWidget(
                id,
                buildRemoteViews(context, content, height, fontScale, appearance, width),
            )
        }

        @RequiresApi(Build.VERSION_CODES.S)
        @Suppress("DEPRECATION")
        private fun buildSizedRemoteViews(
            context: Context,
            content: AgendaContent,
            options: Bundle,
            fontScale: Float,
            appearance: WidgetAppearance,
        ): RemoteViews? {
            val sizes =
                options.getParcelableArrayList<SizeF>(
                    AppWidgetManager.OPTION_APPWIDGET_SIZES,
                ) ?: return null
            val mapping = linkedMapOf<SizeF, RemoteViews>()
            for (size in sizes) {
                if (
                    !size.width.isFinite() ||
                        !size.height.isFinite() ||
                        size.width <= 0f ||
                        size.height <= 0f
                ) {
                    continue
                }
                mapping[size] =
                    buildRemoteViews(
                        context = context,
                        content = content,
                        heightDp = size.height.toInt(),
                        fontScale = fontScale,
                        appearance = appearance,
                        widthDp = size.width.toInt(),
                    )
            }
            return if (mapping.isEmpty()) null else RemoteViews(mapping)
        }

        internal fun buildRemoteViews(
            context: Context,
            content: AgendaContent,
            heightDp: Int,
            fontScale: Float,
            appearance: WidgetAppearance,
            widthDp: Int = 220,
        ): RemoteViews {
            val layout =
                calculateAgendaLayout(
                    heightDp = heightDp,
                    fontScale = fontScale,
                    widthDp = widthDp,
                    itemCount = content.count,
                    rowMetrics =
                        content.rows
                            .take(COMPACT_MAX_ROWS)
                            .map { it.metricSegments },
                )
            val visibleRows = content.rows.take(layout.visibleRows)
            val overflowCount = content.count - visibleRows.size
            val palette = appearance.palette
            val views =
                RemoteViews(
                    context.packageName,
                    R.layout.nice_day_agenda_widget,
                )

            views.applyWidgetBackground(
                appearance = appearance,
                imageViewId = R.id.agenda_widget_background_image,
                scrimViewId = R.id.agenda_widget_background_scrim,
            )
            val displayMetrics = context.resources.displayMetrics
            views.setViewPadding(
                R.id.agenda_widget_content,
                dpToPixels(layout.contentPaddingHorizontalDp, displayMetrics),
                dpToPixels(layout.contentPaddingVerticalDp, displayMetrics),
                dpToPixels(layout.contentPaddingHorizontalDp, displayMetrics),
                dpToPixels(layout.contentPaddingVerticalDp, displayMetrics),
            )
            views.setTextViewText(
                R.id.agenda_widget_title,
                context.getString(R.string.agenda_widget_title),
            )
            views.setTextColor(R.id.agenda_widget_title, palette.primary)
            views.setTextColor(R.id.agenda_widget_count, palette.faint)
            views.setTextColor(R.id.agenda_empty_title, palette.primary)
            views.setTextColor(R.id.agenda_empty_subtitle, palette.secondary)
            views.setTextColor(R.id.agenda_year_footer, palette.faint)
            views.setTextViewTextSize(
                R.id.agenda_year_footer,
                TypedValue.COMPLEX_UNIT_SP,
                layout.yearFooterTextSizeSp,
            )
            views.setTextViewTextSize(
                R.id.agenda_empty_title,
                TypedValue.COMPLEX_UNIT_SP,
                layout.emptyTitleTextSizeSp,
            )
            views.setTextViewTextSize(
                R.id.agenda_empty_subtitle,
                TypedValue.COMPLEX_UNIT_SP,
                layout.emptySubtitleTextSizeSp,
            )
            views.setInt(
                R.id.agenda_widget_divider,
                "setBackgroundColor",
                palette.rule,
            )
            val yearFooter =
                if (content.shouldShowYearFooter(layout)) {
                    context.getString(
                        R.string.agenda_widget_year_remaining_formatted,
                        content.yearRemainingLabel,
                    )
                } else {
                    null
                }
            if (content.rows.isEmpty()) {
                val title =
                    if (content.savedCount > 0) {
                        context.getString(R.string.agenda_widget_saved_count, content.savedCount)
                    } else {
                        context.getString(R.string.agenda_widget_empty_title)
                    }
                val subtitle =
                    context.getString(
                        if (content.savedCount > 0) {
                            R.string.agenda_widget_date_filter
                        } else {
                            R.string.agenda_widget_empty_subtitle
                        },
                    )
                views.setViewVisibility(
                    R.id.agenda_widget_header,
                    if (layout.compactSquare) View.GONE else View.VISIBLE,
                )
                views.setViewVisibility(
                    R.id.agenda_widget_divider,
                    if (layout.compactSquare) View.GONE else View.VISIBLE,
                )
                views.setViewVisibility(R.id.agenda_widget_count, View.GONE)
                views.setViewVisibility(R.id.agenda_empty, View.VISIBLE)
                views.setViewVisibility(R.id.agenda_widget_overflow, View.GONE)
                views.setViewVisibility(R.id.agenda_year_footer, View.GONE)
                views.setTextViewText(R.id.agenda_empty_title, title)
                views.setTextViewText(R.id.agenda_empty_subtitle, subtitle)
                views.setViewVisibility(
                    R.id.agenda_empty_subtitle,
                    if (layout.showEmptySubtitle) View.VISIBLE else View.GONE,
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setContentDescription(
                        R.id.nice_day_agenda_widget_root,
                        context.getString(R.string.agenda_widget_accessibility_empty, title, subtitle),
                    )
                }
            } else {
                views.setViewVisibility(R.id.agenda_widget_header, View.GONE)
                views.setViewVisibility(R.id.agenda_widget_divider, View.GONE)
                views.setViewVisibility(R.id.agenda_widget_count, View.GONE)
                views.setViewVisibility(R.id.agenda_empty, View.GONE)
                if (layout.showOverflow && overflowCount > 0) {
                    views.setViewVisibility(R.id.agenda_widget_overflow, View.VISIBLE)
                    views.setTextViewText(
                        R.id.agenda_widget_overflow,
                        context.getString(R.string.agenda_widget_overflow, overflowCount),
                    )
                    views.setTextViewTextSize(
                        R.id.agenda_widget_overflow,
                        TypedValue.COMPLEX_UNIT_SP,
                        layout.overflowTextSizeSp,
                    )
                    views.setTextColor(R.id.agenda_widget_overflow, palette.faint)
                } else {
                    views.setViewVisibility(R.id.agenda_widget_overflow, View.GONE)
                }
                if (yearFooter == null) {
                    views.setViewVisibility(R.id.agenda_year_footer, View.GONE)
                } else {
                    views.setViewVisibility(R.id.agenda_year_footer, View.VISIBLE)
                    views.setTextViewText(R.id.agenda_year_footer, yearFooter)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val spokenRows =
                        visibleRows.joinToString("，") {
                            "${it.dateLabel}，${it.title}，${it.spokenRemainingLabel}"
                        }
                    val overflow =
                        if (overflowCount > 0) {
                            context.getString(R.string.agenda_widget_overflow, overflowCount)
                        } else {
                            null
                        }
                    val details =
                        listOfNotNull(spokenRows.takeIf { it.isNotBlank() }, overflow, yearFooter)
                            .joinToString("，")
                    views.setContentDescription(
                        R.id.nice_day_agenda_widget_root,
                        context.getString(R.string.agenda_widget_accessibility, content.count, details),
                    )
                }
            }

            views.removeAllViews(R.id.agenda_rows)
            val minimumRowHeightPixels =
                if (layout.compactSquare && layout.visibleRows > 0) {
                    val totalHeightPixels =
                        TypedValue.applyDimension(
                            TypedValue.COMPLEX_UNIT_DIP,
                            heightDp.toFloat(),
                            displayMetrics,
                        ).roundToInt()
                    val verticalPaddingPixels =
                        2 *
                            TypedValue.applyDimension(
                                TypedValue.COMPLEX_UNIT_DIP,
                                layout.contentPaddingVerticalDp.toFloat(),
                                displayMetrics,
                            ).roundToInt()
                    ((totalHeightPixels - verticalPaddingPixels).coerceAtLeast(0) /
                        layout.visibleRows)
                } else {
                    TypedValue.applyDimension(
                        TypedValue.COMPLEX_UNIT_DIP,
                        layout.rowHeightDp.toFloat(),
                        displayMetrics,
                    ).roundToInt()
                }
            for (row in visibleRows) {
                val rowLayout =
                    when {
                        layout.splitMetricGroups -> R.layout.nice_day_agenda_widget_row_metric_split
                        layout.stackedRows -> R.layout.nice_day_agenda_widget_row_stacked
                        row.isToday -> R.layout.nice_day_agenda_widget_row_today
                        else -> R.layout.nice_day_agenda_widget_row
                    }
                val rowView =
                    RemoteViews(
                        context.packageName,
                        rowLayout,
                    )
                rowView.setInt(
                    R.id.agenda_row,
                    "setMinimumHeight",
                    minimumRowHeightPixels,
                )
                rowView.setTextViewText(R.id.agenda_row_title, row.title)
                rowView.setTextViewTextSize(
                    R.id.agenda_row_title,
                    TypedValue.COMPLEX_UNIT_SP,
                    layout.rowTitleTextSizeSp,
                )
                rowView.setTextColor(
                    R.id.agenda_row_title,
                    if (row.isToday) palette.accent else palette.primary,
                )
                rowView.setTextViewTextSize(
                    R.id.agenda_row_date,
                    TypedValue.COMPLEX_UNIT_SP,
                    layout.rowDateTextSizeSp,
                )
                rowView.setTextViewTextSize(
                    R.id.agenda_row_status,
                    TypedValue.COMPLEX_UNIT_SP,
                    layout.rowDateTextSizeSp,
                )
                if (row.isToday) {
                    rowView.setTextColor(R.id.agenda_row_date, palette.accent)
                    rowView.setTextViewText(R.id.agenda_row_date, row.dateLabel)
                    rowView.setViewVisibility(
                        R.id.agenda_row_date,
                        if (layout.showDateInRows) View.VISIBLE else View.GONE,
                    )
                    rowView.setViewVisibility(R.id.agenda_row_detail_separator, View.GONE)
                    rowView.setViewVisibility(R.id.agenda_row_status, View.GONE)
                    rowView.setViewVisibility(
                        R.id.agenda_row_detail,
                        if (layout.showDateInRows) View.VISIBLE else View.GONE,
                    )
                    rowView.setTextViewText(
                        R.id.agenda_row_metric_today,
                        context.getString(R.string.agenda_widget_today),
                    )
                    rowView.setTextViewTextSize(
                        R.id.agenda_row_metric_today,
                        TypedValue.COMPLEX_UNIT_SP,
                        layout.rowMetricValueTextSizeSp,
                    )
                    rowView.setTextColor(R.id.agenda_row_metric_today, palette.accent)
                    if (layout.stackedRows) {
                        rowView.setViewVisibility(R.id.agenda_row_metric_today, View.VISIBLE)
                        rowView.setViewVisibility(R.id.agenda_row_metric, View.GONE)
                    }
                } else {
                    rowView.setTextColor(R.id.agenda_row_date, palette.faint)
                    rowView.setTextColor(R.id.agenda_row_detail_separator, palette.faint)
                    rowView.setTextColor(R.id.agenda_row_status, palette.secondary)
                    rowView.setTextViewText(R.id.agenda_row_date, row.dateLabel)
                    rowView.setTextViewText(R.id.agenda_row_status, row.directionLabel)
                    rowView.setViewVisibility(
                        R.id.agenda_row_date,
                        if (layout.showDateInRows) View.VISIBLE else View.GONE,
                    )
                    rowView.setViewVisibility(
                        R.id.agenda_row_detail_separator,
                        if (layout.showDateInRows) View.VISIBLE else View.GONE,
                    )
                    rowView.setViewVisibility(R.id.agenda_row_status, View.VISIBLE)
                    rowView.setViewVisibility(R.id.agenda_row_detail, View.VISIBLE)
                    if (layout.stackedRows) {
                        rowView.setViewVisibility(R.id.agenda_row_metric_today, View.GONE)
                        rowView.setViewVisibility(R.id.agenda_row_metric, View.VISIBLE)
                    }

                    val segments =
                        row.metricSegments.ifEmpty {
                            listOf(DurationSegment(row.remainingLabel, ""))
                        }
                    val first = segments[0]
                    val second = segments.getOrNull(1)
                    rowView.setTextViewText(R.id.agenda_row_value_1, first.value)
                    rowView.setTextViewText(R.id.agenda_row_unit_1, first.unit)
                    rowView.setTextViewTextSize(
                        R.id.agenda_row_value_1,
                        TypedValue.COMPLEX_UNIT_SP,
                        layout.rowMetricValueTextSizeSp,
                    )
                    rowView.setTextViewTextSize(
                        R.id.agenda_row_unit_1,
                        TypedValue.COMPLEX_UNIT_SP,
                        layout.rowMetricUnitTextSizeSp,
                    )
                    rowView.setTextColor(R.id.agenda_row_value_1, palette.primary)
                    rowView.setTextColor(R.id.agenda_row_unit_1, palette.secondary)
                    rowView.setViewVisibility(
                        R.id.agenda_row_unit_1,
                        if (first.unit.isBlank()) View.GONE else View.VISIBLE,
                    )
                    if (second == null) {
                        rowView.setViewVisibility(R.id.agenda_row_metric_group_2, View.GONE)
                        rowView.setViewVisibility(R.id.agenda_row_value_2, View.GONE)
                        rowView.setViewVisibility(R.id.agenda_row_unit_2, View.GONE)
                    } else {
                        rowView.setViewVisibility(R.id.agenda_row_metric_group_2, View.VISIBLE)
                        rowView.setViewVisibility(R.id.agenda_row_value_2, View.VISIBLE)
                        rowView.setViewVisibility(R.id.agenda_row_unit_2, View.VISIBLE)
                        rowView.setTextViewText(R.id.agenda_row_value_2, second.value)
                        rowView.setTextViewText(R.id.agenda_row_unit_2, second.unit)
                        rowView.setTextViewTextSize(
                            R.id.agenda_row_value_2,
                            TypedValue.COMPLEX_UNIT_SP,
                            layout.rowMetricValueTextSizeSp,
                        )
                        rowView.setTextViewTextSize(
                            R.id.agenda_row_unit_2,
                            TypedValue.COMPLEX_UNIT_SP,
                            layout.rowMetricUnitTextSizeSp,
                        )
                        rowView.setTextColor(R.id.agenda_row_value_2, palette.primary)
                        rowView.setTextColor(R.id.agenda_row_unit_2, palette.secondary)
                    }
                }
                rowView.setOnClickPendingIntent(
                    R.id.agenda_row,
                    WidgetRefresh.launchPendingIntent(context, row.eventId),
                )
                views.addView(R.id.agenda_rows, rowView)
            }

            views.setOnClickPendingIntent(
                R.id.nice_day_agenda_widget_root,
                WidgetRefresh.launchPendingIntent(context),
            )
            return views
        }

        private fun dpToPixels(
            dp: Int,
            displayMetrics: android.util.DisplayMetrics,
        ): Int =
            TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP,
                dp.toFloat(),
                displayMetrics,
            ).roundToInt()
    }
}

package com.yelog.nice_day.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import com.yelog.nice_day.R

class NiceDayWidgetProvider : AppWidgetProvider() {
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

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (
            intent.action == WidgetRefreshScheduler.ACTION_REFRESH ||
                intent.action == Intent.ACTION_DATE_CHANGED ||
                intent.action == Intent.ACTION_TIME_CHANGED ||
                intent.action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            WidgetRefresh.refresh(context)
        }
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
                    ComponentName(context, NiceDayWidgetProvider::class.java),
                )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray,
        ) {
            if (ids.isEmpty()) {
                return
            }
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
            val content =
                buildWidgetContent(
                    resolveMainConfig(state, instanceConfig),
                    today,
                    state.yearFormat,
                )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val sizedViews =
                    buildSizedRemoteViews(
                        context = context,
                        content = content,
                        options = options,
                        appearance = appearance,
                    )
                if (sizedViews != null) {
                    manager.updateAppWidget(id, sizedViews)
                    return
                }
            }

            val minWidth =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val maxWidth =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0)
            val minHeight =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val maxHeight =
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            val width = conservativeWidgetWidthDp(minWidth, maxWidth, fallbackDp = 180)
            val height = maxOf(minHeight, maxHeight).takeIf { it > 0 } ?: 150
            manager.updateAppWidget(
                id,
                buildRemoteViews(context, content, appearance, height, width),
            )
        }

        @RequiresApi(Build.VERSION_CODES.S)
        @Suppress("DEPRECATION")
        private fun buildSizedRemoteViews(
            context: Context,
            content: WidgetContent,
            options: Bundle,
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
                        appearance = appearance,
                        height = size.height.toInt(),
                        width = size.width.toInt(),
                    )
            }
            return if (mapping.isEmpty()) null else RemoteViews(mapping)
        }

        internal fun buildRemoteViews(
            context: Context,
            content: WidgetContent,
            appearance: WidgetAppearance,
            height: Int,
            width: Int = 220,
        ): RemoteViews {
            val layout = calculateWidgetCardLayout(width, height, content)
            val palette = appearance.palette
            val views = RemoteViews(context.packageName, R.layout.nice_day_widget)

            views.applyWidgetBackground(
                appearance = appearance,
                imageViewId = R.id.widget_background_image,
                scrimViewId = R.id.widget_background_scrim,
            )
            views.setTextViewText(R.id.widget_kind, content.kindLabel)
            views.setTextViewText(R.id.widget_title, content.title)
            views.setTextViewText(R.id.widget_eyebrow, content.eyebrow)
            views.setTextViewText(R.id.widget_value, content.value)
            views.setTextViewText(R.id.widget_unit, content.unit)
            views.setTextViewText(R.id.widget_footer_date, content.footerDate)
            views.setTextViewText(R.id.widget_footer_note, content.footerNote)
            views.setTextViewTextSize(
                R.id.widget_value,
                TypedValue.COMPLEX_UNIT_SP,
                layout.valueSizeSp,
            )
            views.setTextViewTextSize(
                R.id.widget_unit,
                TypedValue.COMPLEX_UNIT_SP,
                layout.unitSizeSp,
            )
            views.setTextColor(R.id.widget_brand, palette.faint)
            views.setTextColor(R.id.widget_kind, palette.faint)
            views.setTextColor(R.id.widget_title, palette.primary)
            views.setTextColor(R.id.widget_eyebrow, palette.secondary)
            views.setTextColor(R.id.widget_value, palette.primary)
            views.setTextColor(R.id.widget_unit, palette.accent)
            views.setTextColor(R.id.widget_footer_date, palette.faint)
            views.setTextColor(R.id.widget_footer_note, palette.accent)
            views.setInt(
                R.id.widget_accent_dot,
                "setBackgroundColor",
                palette.accent,
            )

            views.setViewVisibility(
                R.id.widget_brand_row,
                if (height >= 142) View.VISIBLE else View.GONE,
            )
            views.setViewVisibility(
                R.id.widget_title,
                if (height >= 100) View.VISIBLE else View.GONE,
            )
            views.setViewVisibility(
                R.id.widget_footer_row,
                if (height >= 126) View.VISIBLE else View.GONE,
            )

            val progress = content.progress
            if (progress != null && height >= 150) {
                views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
                views.setProgressBar(
                    R.id.widget_progress,
                    content.progressMax,
                    progress,
                    false,
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setColorStateList(
                        R.id.widget_progress,
                        "setProgressTintList",
                        ColorStateList.valueOf(palette.accent),
                    )
                    views.setColorStateList(
                        R.id.widget_progress,
                        "setProgressBackgroundTintList",
                        ColorStateList.valueOf(palette.rule),
                    )
                }
            } else {
                views.setViewVisibility(R.id.widget_progress, View.GONE)
            }

            views.setOnClickPendingIntent(
                R.id.nice_day_widget_root,
                WidgetRefresh.launchPendingIntent(context, content.eventId),
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setContentDescription(
                    R.id.nice_day_widget_root,
                    content.accessibleText,
                )
            }
            return views
        }
    }
}

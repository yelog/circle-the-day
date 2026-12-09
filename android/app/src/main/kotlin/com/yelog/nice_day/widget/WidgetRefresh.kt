package com.yelog.nice_day.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import com.yelog.nice_day.MainActivity

internal object WidgetRefresh {
    fun refresh(context: Context) {
        updateAll(context)
        syncSchedule(context)
    }

    fun updateAll(context: Context) {
        NiceDayWidgetProvider.updateAll(context)
        AgendaWidgetProvider.updateAll(context)
    }

    fun updateWidget(
        context: Context,
        appWidgetId: Int,
    ) {
        val manager = AppWidgetManager.getInstance(context)
        val provider = manager.getAppWidgetInfo(appWidgetId)?.provider ?: return
        val options = manager.getAppWidgetOptions(appWidgetId)
        val state = WidgetStore.load(context)
        val today = CalendarDate.today()
        when (provider.className) {
            NiceDayWidgetProvider::class.java.name ->
                NiceDayWidgetProvider.updateWidget(
                    context = context,
                    manager = manager,
                    id = appWidgetId,
                    options = options,
                    state = state,
                    today = today,
                )

            AgendaWidgetProvider::class.java.name ->
                AgendaWidgetProvider.updateWidget(
                    context = context,
                    manager = manager,
                    id = appWidgetId,
                    options = options,
                    state = state,
                    today = today,
                )
        }
    }

    fun syncSchedule(context: Context) {
        if (hasAnyWidget(context)) {
            WidgetRefreshScheduler.schedule(context)
        } else {
            WidgetRefreshScheduler.cancel(context)
        }
    }

    fun launchPendingIntent(
        context: Context,
        eventId: String? = null,
    ): PendingIntent {
        val intent =
            Intent(context, MainActivity::class.java).apply {
                if (eventId == null) {
                    action = Intent.ACTION_MAIN
                    addCategory(Intent.CATEGORY_LAUNCHER)
                } else {
                    action = Intent.ACTION_VIEW
                    data =
                        Uri.Builder()
                            .scheme("niceday")
                            .authority("event")
                            .appendQueryParameter("id", eventId)
                            .build()
                }
                flags =
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
        return PendingIntent.getActivity(
            context,
            eventId?.hashCode() ?: 0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun hasAnyWidget(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        return manager.getAppWidgetIds(
            ComponentName(context, NiceDayWidgetProvider::class.java),
        ).isNotEmpty() ||
            manager.getAppWidgetIds(
                ComponentName(context, AgendaWidgetProvider::class.java),
            ).isNotEmpty()
    }
}

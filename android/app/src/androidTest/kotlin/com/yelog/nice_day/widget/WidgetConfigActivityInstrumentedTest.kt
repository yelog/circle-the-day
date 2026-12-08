package com.yelog.nice_day.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.os.Build
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.yelog.nice_day.R
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetConfigActivityInstrumentedTest {
    private val context =
        InstrumentationRegistry.getInstrumentation().targetContext

    @Test
    fun bothWidgetsExposeTheSystemConfigurationEntry() {
        val providers =
            AppWidgetManager.getInstance(context)
                .getInstalledProviders()
                .filter { it.provider.packageName == context.packageName }

        assertEquals(2, providers.size)
        for (provider in providers) {
            assertEquals(
                WidgetConfigActivity::class.java.name,
                provider.configure?.className,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                assertTrue(
                    provider.widgetFeatures and
                        AppWidgetProviderInfo.WIDGET_FEATURE_RECONFIGURABLE != 0,
                )
                assertTrue(
                    provider.widgetFeatures and
                        AppWidgetProviderInfo.WIDGET_FEATURE_CONFIGURATION_OPTIONAL != 0,
                )
            }
        }
    }

    @Test
    fun agendaGalleryAndCardLabelsMatchTheFlutterEntryPoint() {
        assertEquals("圈个日子 · 清单", context.getString(R.string.agenda_widget_name))
        assertEquals("日子", context.getString(R.string.agenda_widget_title))
        assertEquals("还没有日子", context.getString(R.string.agenda_widget_empty_title))
        assertEquals(
            "长按组件，重新选择要显示的日子",
            context.getString(R.string.agenda_widget_date_filter),
        )
    }
}

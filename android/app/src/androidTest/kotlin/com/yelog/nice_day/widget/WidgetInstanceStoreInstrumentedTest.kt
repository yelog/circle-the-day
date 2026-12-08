package com.yelog.nice_day.widget

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetInstanceStoreInstrumentedTest {
    private val context =
        InstrumentationRegistry.getInstrumentation().targetContext
    private val firstId = 918_273_645
    private val secondId = 918_273_646

    @Before
    @After
    fun clearTestInstances() {
        WidgetInstanceStore.delete(context, firstId)
        WidgetInstanceStore.delete(context, secondId)
    }

    @Test
    fun storesEachWidgetInstanceIndependentlyAndDeletesOnlyThatInstance() {
        val first =
            WidgetInstanceConfig(
                mainItemId = "past",
                agendaItemIds = listOf("past"),
            )
        val second =
            WidgetInstanceConfig(
                mainItemId = "future",
                agendaItemIds = listOf("future", "lunar"),
            )

        assertTrue(WidgetInstanceStore.save(context, firstId, first))
        assertTrue(WidgetInstanceStore.save(context, secondId, second))
        assertEquals(first, WidgetInstanceStore.load(context, firstId))
        assertEquals(second, WidgetInstanceStore.load(context, secondId))

        assertTrue(WidgetInstanceStore.delete(context, firstId))
        assertEquals(
            WidgetInstanceConfig.default,
            WidgetInstanceStore.load(context, firstId),
        )
        assertEquals(second, WidgetInstanceStore.load(context, secondId))
    }
}

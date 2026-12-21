package com.tntlikely.beecount

import android.appwidget.AppWidgetManager
import android.os.Build
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetGridTest {
    @Test fun quickBillingRequestsTwoColumnsAndOneRow() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val info = AppWidgetManager.getInstance(context).installedProviders.single {
            it.provider.packageName == context.packageName &&
                it.provider.className == QuickBillingWidgetProvider::class.java.name
        }
        val density = context.resources.displayMetrics.density
        assertEquals(110f, info.minWidth / density, 1f)
        assertEquals(40f, info.minHeight / density, 1f)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertEquals(2, info.targetCellWidth)
            assertEquals(1, info.targetCellHeight)
        }
    }

    @Test fun largeWidgetsRequestFourRowsEvenWhenTheLauncherIgnoresTargetCells() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val providers = AppWidgetManager.getInstance(context).installedProviders
            .filter { it.provider.packageName == context.packageName }
            .associateBy { it.provider.className }
        val density = context.resources.displayMetrics.density
        for (type in listOf(
            BeeCountDashboardWidgetProvider::class.java,
            BeeCountNetWorthLargeWidgetProvider::class.java,
            BeeCountRecentLargeWidgetProvider::class.java
        )) {
            val info = providers.getValue(type.name)
            assertEquals(type.name, 250f, info.minHeight / density, 1f)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                assertEquals(type.name, 4, info.targetCellWidth)
                assertEquals(type.name, 4, info.targetCellHeight)
            }
        }
    }
}

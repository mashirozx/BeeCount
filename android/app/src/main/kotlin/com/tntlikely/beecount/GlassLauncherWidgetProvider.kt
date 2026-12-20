package com.tntlikely.beecount

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import kotlin.math.roundToInt

/** A transparent launcher, independent of ledger snapshots and refresh timers. */
class GlassLauncherWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        if (appWidgetIds.isEmpty()) return
        val config = runCatching {
            JSONObject(widgetData.getString("glassLauncher.v1", "{}") ?: "{}")
        }.getOrDefault(JSONObject())
        val density = context.resources.displayMetrics.density
        val size = (config.optInt("size", 63).coerceIn(32, 76) * density).roundToInt()
        val gap = (config.optInt("gap", 3).coerceIn(0, 16) * density).roundToInt()
        val launch = Intent.makeMainActivity(ComponentName(context, MainActivity::class.java))
        val views = RemoteViews(context.packageName, R.layout.glass_launcher_widget).apply {
            setOnClickPendingIntent(R.id.glass_launch, PendingIntent.getActivity(
                context, R.id.glass_launch, launch, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            setInt(R.id.glass_icon, "setMaxWidth", size)
            setInt(R.id.glass_icon, "setMaxHeight", size)
            // ImageView.setMaxWidth/Height alone do not request a layout on reapply.
            // A zero minimum remeasures the image without forcing a minimum cell size.
            setInt(R.id.glass_icon, "setMinimumWidth", 0)
            // Opposing padding shifts the centered content without changing its
            // measured space. Keep the host's whole cell as the tap target.
            val offset = (config.optInt("offset", 8).coerceIn(-12, 16) * density).roundToInt()
            setViewPadding(R.id.glass_launch, 0, offset, 0, -offset)
            val show = config.optBoolean("show", true)
            val shadow = config.optInt("shadow", 1).coerceIn(0, 3)
            val text = config.optInt("text", 12).coerceIn(9, 18).toFloat()
            val labels = intArrayOf(R.id.glass_label_0, R.id.glass_label_1, R.id.glass_label_2, R.id.glass_label_3)
            labels.forEachIndexed { index, id ->
                val visible = show && index == shadow
                setViewVisibility(id, if (visible) View.VISIBLE else View.GONE)
                if (visible) {
                    setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, text)
                    setViewPadding(id, 0, gap, 0, 0)
                }
            }
        }
        appWidgetManager.updateAppWidget(appWidgetIds, views)
    }
}

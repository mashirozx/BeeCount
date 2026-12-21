package com.tntlikely.beecount

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import kotlin.math.min
import kotlin.math.roundToInt

/** Mirrors QuickBillingSettings. Render from bundled Flutter assets even on cold launcher updates. */
class QuickBillingWidgetProvider : HomeWidgetProvider() {
    private val slots = intArrayOf(R.id.quick_slot_0, R.id.quick_slot_1, R.id.quick_slot_2, R.id.quick_slot_3)
    private val labels = mapOf(
        "home" to R.string.quick_billing_home, "image" to R.string.quick_billing_image,
        "camera" to R.string.quick_billing_camera, "voice" to R.string.quick_billing_voice
    )

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        super.onAppWidgetOptionsChanged(context, manager, id, options)
        onUpdate(context, manager, intArrayOf(id))
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray, widgetData: SharedPreferences) {
        val json = runCatching { JSONObject(widgetData.getString("quickBilling.v1", "{}") ?: "{}") }
            .getOrDefault(JSONObject())
        fun keys(field: String): List<String> {
            val values = json.optJSONArray(field) ?: return emptyList()
            return (0 until values.length()).map { values.optString(it) }.filter { it in labels }
        }
        val order = (keys("order") + labels.keys).distinct()
        val actions = (order - keys("hidden").toSet()).ifEmpty { order }
        val height = (json.opt("height") as? Int ?: 63).coerceIn(48, 84)
        val config = context.resources.configuration
        val images = mutableMapOf<String, Bitmap>()
        fun asset(name: String) = images.getOrPut(name) {
            context.assets.open("flutter_assets/assets/quick_billing/$name.png").use { BitmapFactory.decodeStream(it)!! }
        }
        val density = context.resources.displayMetrics.density
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        for (id in ids) {
            val options = manager.getAppWidgetOptions(id)
            val landscape = config.orientation == Configuration.ORIENTATION_LANDSCAPE
            val w = options.getInt(if (landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            val h = options.getInt(if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            val widthDp = w.takeIf { it > 0 } ?: 216
            val heightDp = min(height, h.takeIf { it > 0 } ?: height)
            // Limit the RemoteViews payload on high-density screens and wide tablets.
            val scale = min(density, 864f / widthDp)
            val views = RemoteViews(context.packageName, R.layout.quick_billing_widget)
            // The launcher selects the day/night view ID when it reinflates the layout.
            fun render(tone: String, target: Int) {
                val bitmap = Bitmap.createBitmap((widthDp * scale).roundToInt(), (heightDp * scale).roundToInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bitmap)
                val slot = bitmap.width.toFloat() / actions.size
                val mid = bitmap.height / 2f
                canvas.drawBitmap(asset("$tone-base"), null, RectF(0f, 0f, bitmap.width.toFloat(), bitmap.height.toFloat()), paint)
                actions.forEachIndexed { index, key ->
                    val x = (index + .5f) * slot
                    fun draw(name: String, fraction: Float) {
                        val image = asset(name)
                        val ratio = image.width.toFloat() / image.height
                        val half = min(mid * fraction, slot * .48f / ratio)
                        canvas.drawBitmap(image, null, RectF(x - half * ratio, mid - half, x + half * ratio, mid + half), paint)
                    }
                    when {
                        key == "home" -> draw("bee", .92f)
                        index == 0 && "home" !in actions -> {
                            draw("circle", .76f)
                            draw("white-$key", .52f)
                        }
                        else -> draw("$tone-$key", .62f)
                    }
                }
                views.setInt(target, "setMaxHeight", (heightDp * density).roundToInt())
                views.setImageViewBitmap(target, bitmap)
            }
            render("light", R.id.widget_image)
            render("dark", R.id.widget_image_dark)
            slots.forEachIndexed { index, view ->
                val key = actions.getOrNull(index)
                views.setViewVisibility(view, if (key == null) View.GONE else View.VISIBLE)
                if (key == null) return@forEachIndexed
                val path = if (key == "home") "open?page=transactions" else key
                val launch = Intent(context, MainActivity::class.java).apply {
                    action = Intent.ACTION_VIEW
                    data = Uri.parse("beecount://$path")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                }
                views.setContentDescription(view, context.getString(labels.getValue(key)))
                views.setOnClickPendingIntent(view, PendingIntent.getActivity(context, view, launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            }
            manager.updateAppWidget(id, views)
        }
    }
}

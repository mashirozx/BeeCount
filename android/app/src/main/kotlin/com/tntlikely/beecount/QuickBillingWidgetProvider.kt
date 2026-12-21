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
import android.graphics.Rect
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

    // The glass is a 4x Flutter asset. Keep its 22dp corners intact even on wide launchers.
    private fun drawGlass(canvas: Canvas, base: Bitmap, scale: Float, paint: Paint) {
        val edge = minOf((22 * scale).roundToInt(), canvas.width / 2, canvas.height / 2)
        fun cuts(size: Int, inset: Int) = intArrayOf(0, inset, size - inset, size)
        val sx = cuts(base.width, 88)
        val sy = cuts(base.height, 88)
        val dx = cuts(canvas.width, edge)
        val dy = cuts(canvas.height, edge)
        for (row in 0..2) for (col in 0..2) {
            val src = Rect(sx[col], sy[row], sx[col + 1], sy[row + 1])
            val dst = Rect(dx[col], dy[row], dx[col + 1], dy[row + 1])
            canvas.drawBitmap(base, src, dst, paint)
        }
    }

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
        val width = (json.opt("width") as? Int ?: 159).coerceIn(128, 160)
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
            // Some launchers report a smaller grid minimum than the measured cell.
            // Render the requested width and let the host constrain the centered ImageView.
            val h = options.getInt(if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            val heightDp = min(height, h.takeIf { it > 0 } ?: height)
            // Limit the RemoteViews payload on high-density screens and wide tablets.
            val scale = min(density, 864f / width)
            val views = RemoteViews(context.packageName, R.layout.quick_billing_widget)
            // The launcher selects the day/night view ID when it reinflates the layout.
            fun render(tone: String, target: Int) {
                val bitmap = Bitmap.createBitmap((width * scale).roundToInt(), (heightDp * scale).roundToInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bitmap)
                val slot = bitmap.width.toFloat() / actions.size
                val mid = bitmap.height / 2f
                drawGlass(canvas, asset("$tone-base"), scale, paint)
                actions.forEachIndexed { index, key ->
                    // Inset the artwork by 4% per side, not the equal-width tap targets.
                    val x = bitmap.width * .04f + (index + .5f) * slot * .92f
                    fun draw(name: String, size: Float) {
                        val image = asset(name)
                        val half = size / 2f
                        val halfWidth = half * image.width / image.height
                        canvas.drawBitmap(image, null, RectF(x - halfWidth, mid - half, x + halfWidth, mid + half), paint)
                    }
                    when {
                        key == "home" -> draw("bee", min(bitmap.height * .92f, slot * .99f))
                        index == 0 && "home" !in actions -> {
                            val diameter = min(bitmap.height * .76f, slot * .89f)
                            draw("circle", diameter)
                            draw("white-$key", diameter * .68f)
                        }
                        else -> draw("$tone-$key", min(bitmap.height * .62f, slot * .81f))
                    }
                }
                views.setInt(target, "setMaxWidth", (width * density).roundToInt())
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

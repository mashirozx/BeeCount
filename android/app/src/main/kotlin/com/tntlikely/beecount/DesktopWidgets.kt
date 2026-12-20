package com.tntlikely.beecount

import android.app.WallpaperManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.graphics.ColorUtils
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.min

/** No wallpaper image or storage permission. Only the home wallpaper palette is used. */
internal object DesktopWidgets {
    private var preview: EventChannel.EventSink? = null
    private var watching = false

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        MethodChannel(messenger, "beecount/desktopWidgets").setMethodCallHandler { call, result ->
            if (call.method != "pin") return@setMethodCallHandler result.notImplemented()
            val name = call.arguments as? String
            result.success(runCatching {
                if (Build.VERSION.SDK_INT < 26 || name == null) return@runCatching false
                val manager = AppWidgetManager.getInstance(app)
                val provider = ComponentName(app, name)
                manager.isRequestPinAppWidgetSupported &&
                    manager.installedProviders.any { it.provider == provider } &&
                    manager.requestPinAppWidget(provider, null, null)
            }.getOrDefault(false))
        }
        EventChannel(messenger, "beecount/widgetWallpaper").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                preview = events
                events.success(accent(app))
            }
            override fun onCancel(arguments: Any?) { preview = null }
        })
    }

    fun detach() { preview = null }

    // The listener uses only application context, and survives closing the activity.
    // If Android kills this process, the next provider update samples the palette again.
    fun accent(context: Context): Int? {
        if (Build.VERSION.SDK_INT < 27) return null
        val app = context.applicationContext
        return runCatching {
            val manager = WallpaperManager.getInstance(app)
            if (!watching) {
                manager.addOnColorsChangedListener({ colors, which ->
                    if (which and WallpaperManager.FLAG_SYSTEM != 0) {
                        preview?.success(colors?.primaryColor?.toArgb()?.let(::readableAccent))
                        refreshWidgets(app, dynamicOnly = true)
                    }
                }, Handler(Looper.getMainLooper()))
                watching = true
            }
            manager.getWallpaperColors(WallpaperManager.FLAG_SYSTEM)?.primaryColor?.toArgb()?.let(::readableAccent)
        }.getOrNull()
    }

    // Flutter paints the dynamic template with dark button labels. Keep contrast
    // even for nearly black wallpapers, and avoid white-on-white chart lines.
    fun readableAccent(color: Int): Int {
        val hsl = FloatArray(3)
        ColorUtils.colorToHSL(color, hsl)
        hsl[2] = hsl[2].coerceIn(.42f, .72f)
        var rgb = ColorUtils.HSLToColor(hsl)
        while (ColorUtils.calculateLuminance(rgb) < .23 && hsl[2] < .85f) {
            hsl[2] += .035f
            rgb = ColorUtils.HSLToColor(hsl)
        }
        return rgb
    }

    fun refreshWidgets(context: Context, dynamicOnly: Boolean) {
        val manager = AppWidgetManager.getInstance(context)
        for (provider in manager.installedProviders) {
            if (provider.provider.packageName != context.packageName) continue
            if (dynamicOnly && provider.provider.className == GlassLauncherWidgetProvider::class.java.name) continue
            val ids = manager.getAppWidgetIds(provider.provider)
            if (ids.isEmpty()) continue
            context.sendBroadcast(Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                component = provider.provider
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            })
        }
    }
}

/** Only dynamic PNGs contain the reserved magenta accent. Recover its coverage
 * against neutral surfaces so chart gradients and anti-aliased edges follow too.
 * Preserve alpha and leave the red/green accounting colors untouched. */
internal fun Bitmap.applyWidgetAccent(accent: Int) {
    val dr = Color.red(accent) - 255
    val dg = Color.green(accent)
    val db = Color.blue(accent) - 255
    val rows = IntArray(width * 32)
    for (y in 0 until height step 32) {
        val count = min(32, height - y)
        getPixels(rows, 0, width, 0, y, width, count)
        var changed = false
        for (i in 0 until width * count) {
            val pixel = rows[i]
            val r = Color.red(pixel)
            val g = Color.green(pixel)
            val b = Color.blue(pixel)
            val weight = min(r, b) - g
            if (weight < 12) continue
            rows[i] = Color.argb(Color.alpha(pixel), r + dr * weight / 255,
                g + dg * weight / 255, b + db * weight / 255)
            changed = true
        }
        if (changed) setPixels(rows, 0, width, 0, y, width, count)
    }
}

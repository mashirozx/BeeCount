package com.tntlikely.beecount

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import kotlin.math.roundToInt

/** Selection belongs to one launcher instance; ledger snapshots are shared. */
class BeeCountMonthlyEntryWidgetProvider : HomeWidgetProvider() {
    private val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    private fun preferences(context: Context) =
        context.getSharedPreferences("monthly_entry", Context.MODE_PRIVATE)

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action !in setOf("open", "close", "income", "expense")) {
            super.onReceive(context, intent)
            return
        }
        val manager = AppWidgetManager.getInstance(context)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, -1)
        if (manager.getAppWidgetInfo(id)?.provider != ComponentName(context, javaClass)) return
        if (action == "income" || action == "expense") {
            preferences(context).edit().putBoolean(id.toString(), action == "income").apply()
        }
        render(context, manager, id, HomeWidgetPlugin.getData(context), action == "open")
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val editor = preferences(context).edit()
        ids.forEach { editor.remove(it.toString()) }
        editor.apply()
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray, data: SharedPreferences) {
        ids.forEach { render(context, manager, it, data, false) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        onUpdate(context, manager, intArrayOf(id))
    }

    private fun render(context: Context, manager: AppWidgetManager, id: Int, data: SharedPreferences, open: Boolean) {
        val income = preferences(context).getBoolean(id.toString(), false)
        val type = if (income) "income" else "expense"
        val key = "monthly_$type" + if (open) "_open" else ""
        fun command(action: String) = PendingIntent.getBroadcast(context, id,
            Intent(context, javaClass).setAction(action).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id), flags)
        val toggle = command(if (open) "close" else "open")
        val launch = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            setData(Uri.parse("beecount://new?type=$type"))
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val home = PendingIntent.getActivity(context, id, Intent(launch).apply {
            setData(Uri.parse("beecount://open?page=transactions"))
        }, flags)
        val options = manager.getAppWidgetOptions(id)
        val portrait = context.resources.configuration.orientation != Configuration.ORIENTATION_LANDSCAPE
        val width = options.getInt(if (portrait) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH)
        val height = options.getInt(if (portrait) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
        val views = RemoteViews(context.packageName, R.layout.monthly_entry_widget).apply {
            setWidgetArtwork(context, data, key)
            // Centre the click regions on the square fitCenter artwork.
            if (width > 0 && height > 0) {
                val inset = ((width - height) * context.resources.displayMetrics.density / 2).roundToInt()
                val x = inset.coerceAtLeast(0)
                val y = (-inset).coerceAtLeast(0)
                setViewPadding(R.id.monthly_actions, x, y, x, y)
            }
            setOnClickPendingIntent(R.id.monthly_switch, toggle)
            setOnClickPendingIntent(R.id.monthly_actions, home)
            setViewVisibility(R.id.monthly_options, if (open) View.VISIBLE else View.GONE)
            setOnClickPendingIntent(R.id.monthly_expense, command("expense"))
            setOnClickPendingIntent(R.id.monthly_income, command("income"))
            setContentDescription(R.id.monthly_add, context.getString(if (income)
                R.string.widget_monthly_add_income else R.string.widget_monthly_add_expense))
            setOnClickPendingIntent(R.id.monthly_add, PendingIntent.getActivity(context, id, launch, flags))
        }
        manager.updateAppWidget(id, views)
    }
}

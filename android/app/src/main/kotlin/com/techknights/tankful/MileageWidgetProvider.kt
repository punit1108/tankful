package com.techknights.tankful

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.format.DateUtils
import android.util.SizeF
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: latest mileage on a gauge. Tapping anywhere opens the
 * refuel form (tankful://refuel).
 *
 * The Flutter side (lib/services/widget_sync.dart) writes pre-formatted
 * strings, so this class only lays them out.
 */
class MileageWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    for (id in appWidgetIds) {
      appWidgetManager.updateAppWidget(
          id, build(context, widgetData, appWidgetManager.getAppWidgetOptions(id)))
    }
  }

  /** Before Android 12 the launcher doesn't pick a layout by size; we do. */
  override fun onAppWidgetOptionsChanged(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetId: Int,
      newOptions: Bundle,
  ) {
    super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
    appWidgetManager.updateAppWidget(
        appWidgetId, build(context, HomeWidgetPlugin.getData(context), newOptions))
  }

  private fun build(context: Context, data: SharedPreferences, options: Bundle?): RemoteViews {
    val small = views(context, data, R.layout.mileage_widget_small)
    val wide = views(context, data, R.layout.mileage_widget_wide)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
      return RemoteViews(mapOf(SizeF(110f, 110f) to small, SizeF(230f, 110f) to wide))
    }
    val minWidth = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) ?: 0
    return if (minWidth >= 230) wide else small
  }

  private fun views(context: Context, data: SharedPreferences, layout: Int): RemoteViews {
    val hasData = data.getBoolean("tf_has_data", false)
    val trend = data.getString("tf_trend", "none")
    val trendColor =
        when (trend) {
          "better" -> COLOR_GOOD
          "worse" -> COLOR_WARN
          else -> COLOR_MUTED
        }
    val arrow =
        when (trend) {
          "better" -> "▲ "
          "worse" -> "▼ "
          else -> ""
        }

    return RemoteViews(context.packageName, layout).apply {
      setTextViewText(R.id.tf_value, data.getString("tf_value", "--"))
      setTextViewText(R.id.tf_unit, data.getString("tf_unit", ""))
      setTextViewText(R.id.tf_trend, arrow + data.getString("tf_trend_text", "Tap to log a fill-up"))
      setTextColor(R.id.tf_trend, trendColor)
      setProgressBar(R.id.tf_gauge, GAUGE_MAX, if (hasData) data.getInt("tf_gauge", 0) else 0, false)

      // Which vehicle this is: the one selected in the app.
      val vehicle = data.getString("tf_vehicle", null)?.uppercase()
      if (layout == R.layout.mileage_widget_small && vehicle != null) {
        setTextViewText(R.id.tf_label, vehicle)
      }
      if (layout == R.layout.mileage_widget_wide) {
        setTextViewText(R.id.tf_vehicle, vehicle ?: "MY CAR")
        setTextViewText(
            R.id.tf_stats,
            "${data.getString("tf_avg", "Avg --")}  ·  ${data.getString("tf_best", "Best --")}")
        setTextViewText(R.id.tf_last, lastFill(data))
        setOnClickPendingIntent(R.id.tf_log_button, refuelIntent(context))
      }
      setOnClickPendingIntent(R.id.widget_root, refuelIntent(context))
    }
  }

  /** "Last fill: 3 days ago", recomputed on every update so it never goes stale. */
  private fun lastFill(data: SharedPreferences): String {
    val ms = data.getString("tf_last_ms", "")?.toLongOrNull()
        ?: return data.getString("tf_last", "No fill-ups yet") ?: ""
    val relative =
        DateUtils.getRelativeTimeSpanString(
            ms, System.currentTimeMillis(), DateUtils.DAY_IN_MILLIS)
    return "Last fill: $relative"
  }

  private fun refuelIntent(context: Context) =
      HomeWidgetLaunchIntent.getActivity(
          context, MainActivity::class.java, Uri.parse("tankful://refuel?homeWidget"))

  private companion object {
    /** The ring drawable sweeps 360° at full level; 133 makes 100% = 270°. */
    const val GAUGE_MAX = 133
    const val COLOR_GOOD = 0xFFD7FF3C.toInt()
    const val COLOR_WARN = 0xFFFF7A45.toInt()
    const val COLOR_MUTED = 0xFF98A1B3.toInt()
  }
}

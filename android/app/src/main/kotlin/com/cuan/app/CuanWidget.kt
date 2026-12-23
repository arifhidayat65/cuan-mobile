package com.cuan.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class CuanWidget : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager,
                          appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val views = RemoteViews(context.packageName, R.layout.cuan_widget)
        views.setTextViewText(R.id.widget_balance, widgetData.getString("balance", "Cuan"))
        views.setOnClickPendingIntent(R.id.widget_balance,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
        views.setOnClickPendingIntent(R.id.widget_add,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("cuan://add")))
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, views) }
    }
}

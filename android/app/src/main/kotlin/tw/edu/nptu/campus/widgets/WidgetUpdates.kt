package tw.edu.nptu.campus.widgets

import android.content.Context

object WidgetUpdates {
    fun updateAll(context: Context) {
        CalendarWidgetProvider.updateAll(context)
        TimetableWidgetProvider.updateAll(context)
        MonthCalendarWidgetProvider.updateAll(context)
    }
}

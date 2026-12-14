package tw.edu.nptu.campus.widgets

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** 系統深色模式改變時，讓「跟隨系統」的小工具立即重畫。 */
class WidgetThemeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == Intent.ACTION_CONFIGURATION_CHANGED) {
            WidgetUpdates.updateAll(context)
        }
    }
}

package joel.scripturememory.system

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import joel.scripturememory.widget.WidgetBridge

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        NotificationManager.post(intent)
    }
}

class RearmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_TIME_CHANGED -> Unit
            else -> return
        }
        val pending = goAsync()
        Background.launch {
            try {
                NotificationManager.refreshFromSettings()
                WidgetBridge.sync().join()
            } finally {
                pending.finish()
            }
        }
    }
}

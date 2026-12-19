package tech.lolli.toolbox

import android.content.Context
import androidx.core.app.NotificationManagerCompat

internal object AppNotifications {
    fun areAllowed(context: Context): Boolean =
        NotificationManagerCompat.from(context).areNotificationsEnabled()
}

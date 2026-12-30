package joel.scripturememory.ui.study

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import joel.scripturememory.system.SpeechRecognizer
import joel.scripturememory.ui.components.AlertAction
import joel.scripturememory.ui.components.AppAlert

@Composable
fun SpeechErrorAlert(speech: SpeechRecognizer, onDismissed: () -> Unit = {}) {
    val message = speech.errorMessage ?: return
    val context = LocalContext.current
    AppAlert(
        title = "Dictation unavailable",
        message = message,
        actions = if (speech.needsPermission) {
            listOf(
                AlertAction("Cancel", isCancel = true),
                AlertAction("Open Settings", onClick = {
                    context.startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)),
                    )
                }),
            )
        } else {
            listOf(AlertAction("OK", isCancel = true))
        },
        onDismiss = {
            speech.errorMessage = null
            onDismissed()
        },
    )
}

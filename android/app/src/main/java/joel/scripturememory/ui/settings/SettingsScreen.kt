package joel.scripturememory.ui.settings

import android.Manifest
import android.content.Intent
import android.provider.Settings
import android.text.format.DateFormat
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import java.io.File
import joel.scripturememory.BuildConfig
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsEvent
import joel.scripturememory.model.AnalyticsScreen
import joel.scripturememory.model.AnkiExporter
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.BibleVersion
import joel.scripturememory.model.CardAppearance
import joel.scripturememory.model.Catalogue
import joel.scripturememory.model.LearningStore
import joel.scripturememory.model.NewCapUnit
import joel.scripturememory.model.NewCardCap
import joel.scripturememory.model.PackPreferencesStore
import joel.scripturememory.model.SRSQueueBuilder
import joel.scripturememory.model.SRSStore
import joel.scripturememory.model.StudyMode
import joel.scripturememory.model.WordHints
import joel.scripturememory.system.Analytics
import joel.scripturememory.system.AppIconManager
import joel.scripturememory.system.Background
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.system.NotificationManager
import joel.scripturememory.ui.components.AlertAction
import joel.scripturememory.ui.components.AppAlert
import joel.scripturememory.ui.components.AppMenu
import joel.scripturememory.ui.components.AppSheet
import joel.scripturememory.ui.components.CloseButton
import joel.scripturememory.ui.components.GroupedSection
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.ListRow
import joel.scripturememory.ui.components.LocalNavigator
import joel.scripturememory.ui.components.MenuAction
import joel.scripturememory.ui.components.PageColumn
import joel.scripturememory.ui.components.PickerSheet
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.SegmentedControl
import joel.scripturememory.ui.components.SelectionMark
import joel.scripturememory.ui.components.SheetHeader
import joel.scripturememory.ui.components.Stepper
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.TimeWheelPicker
import joel.scripturememory.ui.components.ToggleRow
import joel.scripturememory.ui.components.TrackScreen
import joel.scripturememory.ui.components.textActionStyle
import joel.scripturememory.ui.onboarding.LearningSetupScreen
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private val iconRowInset = 36.dp

private fun logSetting(setting: String, value: String) {
    Analytics.log(AnalyticsEvent.SettingChanged(setting, value))
}

private val settlingLogs = mutableMapOf<String, Job>()

private fun logSettingOnceSettled(setting: String, value: String) {
    settlingLogs[setting]?.cancel()
    settlingLogs[setting] = Background.launch {
        delay(settledLogMillis)
        logSetting(setting, value)
    }
}

private const val settledLogMillis = 1500L

private const val privacyPolicyUrl = "https://joelwongjy.github.io/scripture-memory-privacy/"

@Composable
fun SettingsScreen() {
    val defaults = AppDefaults.standard
    val context = LocalContext.current
    val uriHandler = LocalUriHandler.current
    val navigator = LocalNavigator.current

    val studyMode = StudyMode.saved()
    val wordHints = WordHints.saved(defaults)
    val bibleVersion = BibleVersion.saved()
    val cap = NewCardCap.current()
    val dailyReviewCap = defaults.getInt(NewCardCap.dailyReviewCapKey) ?: NewCardCap.dailyReviewCapDefault
    val reviewsKnown = defaults.getBool(SRSQueueBuilder.NewCardPolicy.reviewsKnownKey)
        ?: SRSQueueBuilder.NewCardPolicy.reviewsKnownDefault
    val cardAppearance = CardAppearance.saved()
    val reminderEnabled = defaults.getBool(NotificationManager.Keys.enabled) ?: false
    val reminderHour = defaults.getInt(NotificationManager.Keys.hour) ?: NotificationManager.defaultHour
    val reminderMinute = defaults.getInt(NotificationManager.Keys.minute) ?: NotificationManager.defaultMinute

    var showResetAlert by rememberSaveable { mutableStateOf(false) }
    val exportScope = rememberCoroutineScope()
    var exporting by remember { mutableStateOf(false) }
    var showsExportMenu by remember { mutableStateOf(false) }
    var pendingExport by rememberSaveable { mutableStateOf<String?>(null) }
    var exportFailed by rememberSaveable { mutableStateOf(false) }
    var failedExport by remember { mutableStateOf<(suspend () -> Unit)?>(null) }
    var nothingToExport by rememberSaveable { mutableStateOf(false) }
    var showNotificationsDenied by rememberSaveable { mutableStateOf(false) }
    var showLearningSetup by rememberSaveable { mutableStateOf(false) }
    var showTimePicker by rememberSaveable { mutableStateOf(false) }
    var showsCardsPicker by rememberSaveable { mutableStateOf(false) }

    fun exportWork(work: suspend () -> Unit) {
        if (exporting) return
        exporting = true
        exportScope.launch {
            try {
                work()
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                failedExport = work
                exportFailed = true
            } finally {
                exporting = false
            }
        }
    }

    val saveDeck = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream")) { uri ->
        val path = pendingExport
        pendingExport = null
        if (uri != null && path != null) {
            exportWork {
                withContext(Dispatchers.IO) {
                    val output = checkNotNull(context.contentResolver.openOutputStream(uri, "wt"))
                    output.use { out -> File(path).inputStream().use { it.copyTo(out) } }
                }
            }
        }
    }

    fun exportDeck(share: Boolean) {
        val decks = AnkiExporter.decks(bibleVersion)
        if (decks.isEmpty()) {
            nothingToExport = true
            return
        }
        exportWork {
            val file = withContext(Dispatchers.IO) { AnkiExporter.exportFile(decks, context.cacheDir) }
            if (share) {
                val uri = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
                val send = Intent(Intent.ACTION_SEND)
                    .setType("application/octet-stream")
                    .putExtra(Intent.EXTRA_STREAM, uri)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                context.startActivity(Intent.createChooser(send, null))
            } else {
                pendingExport = file.path
                saveDeck.launch(AnkiExporter.filename)
            }
        }
    }

    fun setReminderEnabled(on: Boolean) {
        defaults.putBool(NotificationManager.Keys.enabled, on)
        logSetting("dailyReminder", on.toString())
    }

    fun refuseReminders() {
        setReminderEnabled(false)
        showNotificationsDenied = true
    }

    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) NotificationManager.refreshFromSettings() else refuseReminders()
    }

    fun handleReminderToggle(on: Boolean) {
        setReminderEnabled(on)
        when {
            !on -> NotificationManager.cancelDailyReminder()
            NotificationManager.isAuthorized -> NotificationManager.refreshFromSettings()
            NotificationManager.needsPermissionPrompt -> permission.launch(Manifest.permission.POST_NOTIFICATIONS)
            else -> refuseReminders()
        }
    }

    val ordered = Catalogue.verses(PackPreferencesStore.shared.visible(bibleVersion.packs))
    val currentLearningLabel = when {
        ordered.isEmpty() -> "None"
        else -> LearningStore.shared.current(ordered)?.let { "${it.verse.book} ${it.verse.reference}" } ?: "All learnt"
    }

    TrackScreen(AnalyticsScreen.settings)

    PageColumn("Settings") {
        GroupedSection(
            title = "Study",
        ) {
            StudyMode.entries.forEachIndexed { index, mode ->
                if (index > 0) RowDivider()
                ListRow(
                    title = mode.displayName,
                    subtitle = mode.instructions,
                    modifier = Modifier.semantics {
                        selected = mode == studyMode
                        role = Role.RadioButton
                    },
                    onClick = {
                        if (mode != studyMode) {
                            HapticEngine.light()
                            defaults.putString(StudyMode.storageKey, mode.rawValue)
                            if (mode == StudyMode.flashcards) defaults.putBool(StudyMode.flashcardsNoticeKey, true)
                            logSetting("studyMode", mode.rawValue)
                        }
                    },
                    trailing = { SelectionMark(mode == studyMode) },
                )
            }
        }

        if (studyMode.usesWordBlanks) {
            GroupedSection(title = "Word blanks") {
                WordHints.entries.forEachIndexed { index, hints ->
                    if (index > 0) RowDivider()
                    ListRow(
                        title = hints.displayName,
                        subtitle = hints.explanation,
                        modifier = Modifier.semantics {
                            selected = hints == wordHints
                            role = Role.RadioButton
                        },
                        onClick = {
                            if (hints != wordHints) {
                                HapticEngine.light()
                                defaults.putString(WordHints.storageKey, hints.name)
                                logSetting("wordHints", hints.name)
                            }
                        },
                        trailing = { SelectionMark(hints == wordHints) },
                    )
                }
            }
        }

        GroupedSection(title = "Learning") {
            ListRow(
                title = "Current verse",
                subtitle = currentLearningLabel,
                onClick = { showLearningSetup = true },
                trailing = { Text("Change", style = textActionStyle(AppType.body), color = AppTheme.colors.label) },
            )
        }

        GroupedSection(title = "Daily review") {
            CapRow(
                icon = R.drawable.ic_sparkle,
                title = cap.unit.settingTitle,
                value = cap.amount,
                range = 0..50,
                onValueChange = {
                    defaults.putInt(NewCardCap.amountKey, it)
                    logSettingOnceSettled("newCards", it.toString())
                },
            )
            RowDivider(iconRowInset)
            val capUnit = @Composable { modifier: Modifier ->
                SegmentedControl(
                    options = NewCapUnit.entries.map { it.pickerLabel },
                    selected = NewCapUnit.entries.indexOf(cap.unit),
                    onSelect = {
                        val unit = NewCapUnit.entries[it]
                        if (unit != cap.unit) {
                            defaults.putString(NewCardCap.unitKey, unit.rawValue)
                            logSetting("newCardsPer", unit.rawValue)
                        }
                    },
                    modifier = modifier,
                )
            }
            if (isAccessibilityTextSize()) {
                Column(Modifier.fillMaxWidth().padding(vertical = 9.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    RowLabel("Limit new verses by", R.drawable.ic_calendar)
                    capUnit(Modifier.fillMaxWidth())
                }
            } else {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .defaultMinSize(minHeight = 52.dp)
                        .padding(vertical = 9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    RowLabel("Limit new verses by", R.drawable.ic_calendar, Modifier.weight(1f))
                    capUnit(Modifier.width(150.dp))
                }
            }
            RowDivider(iconRowInset)
            CapRow(
                icon = R.drawable.ic_arrow_clockwise,
                title = "Reviews per day",
                value = dailyReviewCap,
                range = 0..500,
                onValueChange = {
                    defaults.putInt(NewCardCap.dailyReviewCapKey, it)
                    logSettingOnceSettled("reviewsPerDay", it.toString())
                },
            )
            RowDivider(iconRowInset)
            ToggleRow(
                "Review learnt verses",
                reviewsKnown,
                onCheckedChange = {
                    defaults.putBool(SRSQueueBuilder.NewCardPolicy.reviewsKnownKey, it)
                    logSetting("reviewEarlierVerses", it.toString())
                },
                leading = { RowIcon(R.drawable.ic_check_circle) },
            )
        }

        GroupedSection(title = "Reminders") {
            ToggleRow(
                "Daily reminder",
                reminderEnabled,
                onCheckedChange = ::handleReminderToggle,
                leading = { RowIcon(R.drawable.ic_bell) },
            )
            AnimatedVisibility(
                visible = reminderEnabled,
                enter = expandVertically(AppMotion.content()) + fadeIn(AppMotion.content()),
                exit = shrinkVertically(AppMotion.content()) + fadeOut(AppMotion.content()),
            ) {
                Column {
                    RowDivider()
                    ListRow(
                        title = "Time",
                        onClick = { showTimePicker = true },
                        trailing = {
                            Box(
                                Modifier
                                    .background(AppTheme.colors.fill, RoundedCornerShape(8.dp))
                                    .padding(horizontal = 10.dp, vertical = 5.dp),
                            ) {
                                Text(reminderTimeLabel(context, reminderHour, reminderMinute), style = AppType.body)
                            }
                        },
                    )
                }
            }
        }

        GroupedSection(title = "Display") {
            ValueRow(
                title = "Cards",
                icon = R.drawable.ic_cards,
                value = cardAppearance.displayName,
                trailingIcon = R.drawable.ic_caret_up_down,
                onClick = { showsCardsPicker = true },
            )
            RowDivider(iconRowInset)
            ValueRow(
                title = "App icon",
                icon = R.drawable.ic_squares_four,
                value = AppIconManager.settingsSummary,
                trailingIcon = R.drawable.ic_caret_right,
                onClick = { navigator.push("appIcon") { AppIconPickerScreen() } },
            )
        }

        GroupedSection(title = "Privacy") {
            ToggleRow(
                "Share anonymous usage",
                Analytics.isEnabled,
                onCheckedChange = Analytics::setEnabled,
                leading = { RowIcon(R.drawable.ic_chart_bar) },
            )
        }

        GroupedSection(title = "Your data") {
            Box {
                ListRow(
                    if (exporting) "Preparing deck…" else "Export to Anki",
                    leading = { RowIcon(R.drawable.ic_export) },
                    enabled = !exporting,
                    onClick = { showsExportMenu = true },
                )
                if (showsExportMenu) {
                    AppMenu(
                        actions = listOf(
                            MenuAction("Save file", R.drawable.ic_download) { exportDeck(share = false) },
                            MenuAction("Share", R.drawable.ic_export) { exportDeck(share = true) },
                        ),
                        onDismiss = { showsExportMenu = false },
                    )
                }
            }
            RowDivider(iconRowInset)
            ListRow(
                "Reset review progress",
                leading = { RowIcon(R.drawable.ic_arrow_counter_clockwise, AppTheme.colors.red) },
                titleColor = AppTheme.colors.red,
                onClick = { showResetAlert = true },
            )
        }

        Column {
            GroupedSection(title = "About") {
                ListRow(title = "Version", value = appVersionString)
                RowDivider()
                ListRow(
                    title = "Acknowledgements",
                    showsChevron = true,
                    onClick = { navigator.push("acknowledgments") { AcknowledgmentsScreen() } },
                )
                RowDivider()
                ListRow(
                    title = "Privacy policy",
                    showsChevron = true,
                    onClick = { runCatching { uriHandler.openUri(privacyPolicyUrl) } },
                )
            }
            Text(
                "Made with God's ❤️ for The Navigators",
                Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp, bottom = 28.dp),
                style = AppType.footnote,
                color = AppTheme.colors.secondaryLabel,
                textAlign = TextAlign.Center,
            )
        }
    }

    if (showsCardsPicker) {
        PickerSheet(
            title = "Cards",
            options = CardAppearance.entries,
            selected = cardAppearance,
            label = { it.displayName },
            onSelect = {
                if (it != cardAppearance) {
                    defaults.putString(CardAppearance.storageKey, it.rawValue)
                    logSetting("cardAppearance", it.rawValue)
                }
            },
            onDismiss = { showsCardsPicker = false },
        )
    }

    if (showTimePicker) {
        AppSheet(onDismiss = { showTimePicker = false }) { sheet ->
            SheetHeader(
                title = "Time",
                leading = { CloseButton(sheet.dismiss) },
            )
            TimeWheelPicker(
                hour = reminderHour,
                minute = reminderMinute,
                is24Hour = DateFormat.is24HourFormat(context),
                onChange = { hour, minute ->
                    defaults.putInt(NotificationManager.Keys.hour, hour)
                    defaults.putInt(NotificationManager.Keys.minute, minute)
                    NotificationManager.refreshFromSettings()
                },
                modifier = Modifier.padding(top = 4.dp, bottom = 20.dp),
            )
        }
    }

    if (showLearningSetup) {
        AppSheet(onDismiss = { showLearningSetup = false }, fullHeight = true) { sheet ->
            LearningSetupScreen(isOnboarding = false, showsWelcome = false, onComplete = sheet.dismiss)
        }
    }

    if (showNotificationsDenied) {
        AppAlert(
            title = "Notifications are off",
            message = "Turn on notifications for Scripture Memory in Settings.",
            actions = listOf(
                AlertAction("Cancel", isCancel = true),
                AlertAction("Open Settings", onClick = {
                    context.startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
                    )
                }),
            ),
            onDismiss = { showNotificationsDenied = false },
        )
    }

    if (exportFailed) {
        AppAlert(
            title = "Couldn’t export deck",
            message = "Check that you have enough free space and try again.",
            actions = listOf(AlertAction("Cancel", isCancel = true), AlertAction("Try again", onClick = { failedExport?.let(::exportWork) })),
            onDismiss = { exportFailed = false },
        )
    }

    if (nothingToExport) {
        AppAlert(
            title = "Nothing to export yet",
            message = "Start a pack or make your own, and it will be included.",
            actions = listOf(AlertAction("OK", isCancel = true)),
            onDismiss = { nothingToExport = false },
        )
    }

    if (showResetAlert) {
        AppAlert(
            title = "Reset review progress?",
            message = "This clears the review schedule and last practice date for every verse. Verses you've learnt stay marked as learnt. You can't undo this.",
            actions = listOf(
                AlertAction("Cancel", isCancel = true),
                AlertAction("Reset progress", isDestructive = true, onClick = { SRSStore.shared.resetAll() }),
            ),
            onDismiss = { showResetAlert = false },
        )
    }
}

private val appVersionString: String
    get() {
        val build = BuildConfig.VERSION_CODE % 100
        return if (build == 0) BuildConfig.VERSION_NAME else "${BuildConfig.VERSION_NAME} ($build)"
    }

private fun reminderTimeLabel(context: android.content.Context, hour: Int, minute: Int): String {
    val time = java.util.Calendar.getInstance().apply {
        set(java.util.Calendar.HOUR_OF_DAY, hour)
        set(java.util.Calendar.MINUTE, minute)
    }.time
    return DateFormat.getTimeFormat(context).format(time)
}

@Composable
private fun RowIcon(icon: Int, tint: Color = AppTheme.colors.label) {
    Box(Modifier.width(24.dp), contentAlignment = Alignment.Center) {
        Icon(icon, size = 22.dp, tint = tint)
    }
}

@Composable
private fun RowLabel(title: String, icon: Int, modifier: Modifier = Modifier) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        RowIcon(icon)
        Text(title, style = AppType.body, color = AppTheme.colors.label)
    }
}

@Composable
private fun ValueRow(title: String, icon: Int, value: String, trailingIcon: Int, onClick: () -> Unit) {
    val colors = AppTheme.colors
    ListRow(
        title = title,
        value = value,
        leading = { RowIcon(icon) },
        onClick = onClick,
        trailing = { Icon(trailingIcon, size = 13.dp, tint = colors.tertiaryLabel) },
    )
}

@Composable
private fun CapRow(icon: Int, title: String, value: Int, range: IntRange, onValueChange: (Int) -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 52.dp)
            .padding(vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        RowLabel(title, icon, Modifier.weight(1f))
        Spacer(Modifier.width(8.dp))
        Stepper(value, range, title, onValueChange)
    }
}

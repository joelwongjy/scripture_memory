package joel.scripturememory.ui.packs

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import java.io.File
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsEvent
import joel.scripturememory.model.AnkiImport
import joel.scripturememory.model.AnkiImportException
import joel.scripturememory.model.AnkiImportPlan
import joel.scripturememory.model.AnkiImportSummary
import joel.scripturememory.model.AnkiImporter
import joel.scripturememory.model.UserPack
import joel.scripturememory.model.UserPackStore
import joel.scripturememory.model.read
import joel.scripturememory.system.Analytics
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.system.OpenedFile
import joel.scripturememory.ui.components.AppSheet
import joel.scripturememory.ui.components.CloseButton
import joel.scripturememory.ui.components.ContentUnavailable
import joel.scripturememory.ui.components.DisclosureRow
import joel.scripturememory.ui.components.GroupedSection
import joel.scripturememory.ui.components.LabelledField
import joel.scripturememory.ui.components.ListRow
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.ProgressPanel
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.SheetAction
import joel.scripturememory.ui.components.SheetHeader
import joel.scripturememory.ui.components.SymbolDisc
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.ToggleRow
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private sealed class Stage {
    data object Intro : Stage()
    data object Reading : Stage()
    data class Review(val plan: AnkiImportPlan) : Stage()
    data class Failed(val message: String) : Stage()
    data class Done(val summary: AnkiImportSummary) : Stage()
}

private val documentTypes = arrayOf(
    "application/octet-stream",
    "application/zip",
    "application/x-zip-compressed",
    "application/apkg",
    "application/vnd.anki",
    "text/plain",
    "text/csv",
    "text/comma-separated-values",
    "text/tab-separated-values",
)

@Composable
fun AnkiImportSheet(initialFile: File? = null, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var stage by remember { mutableStateOf(if (initialFile != null) Stage.Reading else Stage.Intro) }
    val includes = remember { mutableStateListOf<Boolean>() }
    val names = remember { mutableStateListOf<TextFieldValue>() }
    val schedules = remember { mutableStateListOf<Boolean>() }
    var includeMatches by remember { mutableStateOf(true) }
    var showsSkipped by remember { mutableStateOf(false) }

    fun read(load: () -> File) {
        stage = Stage.Reading
        scope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching {
                    val file = load()
                    try {
                        val source = AnkiImport.read(file)
                        AnkiImporter.plan(source)
                    } finally {
                        file.delete()
                    }
                }
            }
            stage = result.fold(
                onSuccess = { plan ->
                    if (plan.decks.isEmpty() && plan.matches.isEmpty()) {
                        Stage.Failed("We couldn't find any verses. Each note needs a reference, such as Romans 8:28.")
                    } else {
                        includes.clear()
                        includes.addAll(plan.decks.map { true })
                        schedules.clear()
                        schedules.addAll(plan.decks.map { true })
                        names.clear()
                        val available = UserPackStore.shared.availableNames(plan.decks.map { it.name })
                        names.addAll(available.map { TextFieldValue(it, TextRange(it.length)) })
                        Stage.Review(plan)
                    }
                },
                onFailure = { Stage.Failed(message(it)) },
            )
        }
    }

    val chooser = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) read { OpenedFile.copyToCache(context, uri) }
    }

    LaunchedEffect(Unit) { initialFile?.let { file -> read { file } } }

    fun apply(plan: AnkiImportPlan) {
        val choices = plan.decks.indices.map { AnkiImporter.DeckChoice(includes[it], names[it].text, schedules[it]) }
        val summary = AnkiImporter.apply(plan, choices, includeMatches)
        Analytics.log(AnalyticsEvent.AnkiImported(summary.versesAdded, summary.progressCarried, summary.matchedBundled))
        HapticEngine.success()
        stage = Stage.Done(summary)
    }

    AppSheet(onDismiss = onDismiss, fullHeight = true, dismissDisabled = stage is Stage.Review) { sheet ->
        val current = stage
        SheetHeader(
            "Import from Anki",
            leading = { CloseButton(sheet.dismiss) },
        )
        when (current) {
            Stage.Reading -> Box(Modifier.weight(1f).fillMaxSize(), contentAlignment = Alignment.Center) {
                ProgressPanel("Reading…")
            }
            Stage.Intro -> {
                ScrollingSections { Intro() }
                SheetAction("Choose file") { chooser.launch(documentTypes) }
            }
            is Stage.Failed -> Box(Modifier.weight(1f).fillMaxSize(), contentAlignment = Alignment.Center) {
                ContentUnavailable(
                    icon = R.drawable.ic_file,
                    title = "Couldn’t read this file",
                    description = current.message,
                    actions = {
                        PrimaryButton(
                            "Choose another file",
                            Modifier.width(IntrinsicSize.Max),
                            onClick = { chooser.launch(documentTypes) },
                        )
                    },
                )
            }
            is Stage.Review -> {
                ScrollingSections {
                    Review(
                        plan = current.plan,
                        includes = includes,
                        names = names,
                        schedules = schedules,
                        includeMatches = includeMatches,
                        onIncludeMatches = { includeMatches = it },
                        showsSkipped = showsSkipped,
                        onToggleSkipped = { showsSkipped = !showsSkipped },
                    )
                }
                SheetAction(
                    "Import",
                    enabled = includes.any { it } || (includeMatches && current.plan.matches.isNotEmpty()),
                ) { apply(current.plan) }
            }
            is Stage.Done -> {
                ScrollingSections { Done(current.summary) }
                SheetAction("Done", onClick = sheet.dismiss)
            }
        }
    }
}

@Composable
private fun ColumnScope.ScrollingSections(content: @Composable () -> Unit) {
    Column(
        Modifier
            .weight(1f)
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = AppLayout.screenMargin)
            .padding(top = 8.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(AppLayout.spacing * 1.5f),
    ) { content() }
}

@Composable
private fun Intro() {
    val colors = AppTheme.colors
    Column(
        Modifier.fillMaxWidth().padding(vertical = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        SymbolDisc(R.drawable.ic_download)
        Text(
            "Import your Anki deck",
            Modifier.semantics { heading() },
            style = AppType.title2,
            color = colors.label,
            textAlign = TextAlign.Center,
        )
        Text(
            "Your verses and review schedule come with it.",
            style = AppType.body,
            color = colors.secondaryLabel,
            textAlign = TextAlign.Center,
        )
    }
    GroupedSection(
        title = "Export from Anki",
        footer = "Works with AnkiMobile, AnkiDroid and desktop Anki.",
    ) {
        val steps = listOf(
            "Choose your deck, then Export.",
            "Choose Anki Deck Package and include scheduling.",
            "Save the file, then choose it below.",
        )
        steps.forEachIndexed { i, step ->
            if (i > 0) RowDivider()
            ListRow(step, leading = { Text("${i + 1}", style = AppType.body, color = AppTheme.colors.secondaryLabel) })
        }
    }
}

@Composable
private fun Review(
    plan: AnkiImportPlan,
    includes: MutableList<Boolean>,
    names: MutableList<TextFieldValue>,
    schedules: MutableList<Boolean>,
    includeMatches: Boolean,
    onIncludeMatches: (Boolean) -> Unit,
    showsSkipped: Boolean,
    onToggleSkipped: () -> Unit,
) {
    val colors = AppTheme.colors
    plan.decks.forEachIndexed { i, deck ->
        if (i >= includes.size || i >= names.size || i >= schedules.size) return@forEachIndexed
        val withProgress = remember(deck) { deck.verses.count { it.hasProgress } }
        val count = if (deck.verses.size == 1) "1 verse" else "${deck.verses.size} verses"
        GroupedSection(
            title = deck.name,
            footer = count + when {
                withProgress == 0 -> ""
                schedules[i] -> " · $withProgress scheduled"
                else -> " · Start fresh"
            },
        ) {
            ToggleRow("Import as pack", checked = includes[i], onCheckedChange = { includes[i] = it })
            if (includes[i]) {
                LabelledField(
                    label = "Pack name",
                    example = UserPack.defaultName,
                    keepsExample = true,
                    value = names[i],
                    onValueChange = { names[i] = it },
                    modifier = Modifier.padding(vertical = 6.dp),
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words),
                )
                if (withProgress > 0) {
                    ToggleRow("Use Anki schedule", checked = schedules[i], onCheckedChange = { schedules[i] = it })
                }
                deck.verses.firstOrNull()?.let { first ->
                    RowDivider()
                    Column(
                        Modifier
                            .fillMaxWidth()
                            .padding(vertical = 12.dp),
                        verticalArrangement = Arrangement.spacedBy(2.dp),
                    ) {
                        Text(listOfNotNull(first.reference.display, first.version).joinToString(" "), style = AppType.body, color = colors.label)
                        Text(first.text, style = AppType.subheadline, color = colors.secondaryLabel, maxLines = 2)
                    }
                }
            }
        }
    }
    if (plan.matches.isNotEmpty()) {
        GroupedSection(
            title = if (plan.matches.size == 1) "1 verse already in the app" else "${plan.matches.size} verses already in the app",
            footer = "These won't be added again. Any newer reviews in this app are kept.",
        ) {
            ToggleRow("Use Anki schedule", checked = includeMatches, onCheckedChange = onIncludeMatches)
        }
    }
    if (plan.skipped.isNotEmpty()) {
        GroupedSection {
            DisclosureRow(
                if (plan.skipped.size == 1) "1 note could not be read" else "${plan.skipped.size} notes could not be read",
                expanded = showsSkipped,
                onToggle = onToggleSkipped,
            )
            if (showsSkipped) {
                plan.skipped.take(50).forEach { front ->
                    RowDivider()
                    Text(
                        front.ifEmpty { "Empty note" },
                        Modifier.fillMaxWidth().padding(vertical = 10.dp),
                        style = AppType.subheadline,
                        color = colors.secondaryLabel,
                        maxLines = 2,
                    )
                }
            }
        }
    }
}

@Composable
private fun Done(summary: AnkiImportSummary) {
    GroupedSection(title = "Imported", footer = "Verses with a schedule come up in daily review when due.") {
        val rows = buildList {
            if (summary.versesAdded > 0) {
                add("Verses added" to "${summary.versesAdded}")
                add((if (summary.packsCreated == 1) "New pack" else "New packs") to "${summary.packsCreated}")
            }
            if (summary.matchedBundled > 0) add("Built-in verses matched" to "${summary.matchedBundled}")
            add("Schedules imported" to "${summary.progressCarried}")
        }
        rows.forEachIndexed { i, (title, value) ->
            if (i > 0) RowDivider()
            ListRow(title, value = value)
        }
    }
}

private fun message(error: Throwable): String = when (error) {
    AnkiImportException.Empty -> "This deck is empty. Choose one with verses in it."
    else -> "Export it again as an Anki Deck Package (.apkg)."
}

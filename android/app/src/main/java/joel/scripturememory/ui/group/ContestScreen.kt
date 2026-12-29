package joel.scripturememory.ui.group

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsScreen
import joel.scripturememory.model.BibleVersion
import joel.scripturememory.model.ContestStore
import joel.scripturememory.model.ContestTest
import joel.scripturememory.model.LearningStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Verse
import joel.scripturememory.model.VerseNumbering
import joel.scripturememory.model.Wording
import joel.scripturememory.model.identity
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.AlertAction
import joel.scripturememory.ui.components.AppAlert
import joel.scripturememory.ui.components.BorderedButton
import joel.scripturememory.ui.components.BottomActionBar
import joel.scripturememory.ui.components.ChromeIconButton
import joel.scripturememory.ui.components.ChromeTextButton
import joel.scripturememory.ui.components.DismissOnBack
import joel.scripturememory.ui.components.ListRow
import joel.scripturememory.ui.components.LocalBottomBarPadding
import joel.scripturememory.ui.components.LocalNavigator
import joel.scripturememory.ui.components.Navigator
import joel.scripturememory.ui.components.PackRowLabel
import joel.scripturememory.ui.components.PackVerseMarker
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.ReadableList
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.SelectionCircle
import joel.scripturememory.ui.components.StackHost
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.TrackScreen
import joel.scripturememory.ui.components.VersePickList
import joel.scripturememory.ui.components.groupedRow
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.pouch.PouchVerseCard
import joel.scripturememory.ui.pouch.listCardShadow
import joel.scripturememory.ui.quiz.QuizCountEntry
import joel.scripturememory.ui.quiz.QuizCountKeyboardBar
import joel.scripturememory.ui.quiz.QuizCountPicker
import joel.scripturememory.ui.quiz.SectionHeader
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

@Composable
internal fun ContestScreen(onClose: () -> Unit) {
    TrackScreen(AnalyticsScreen.contest)
    DismissOnBack(onBack = onClose)
    val store = ContestStore.shared
    val packs = BibleVersion.saved().bundledPacks
    val test = store.test
    val navigator = remember { Navigator() }
    var confirmsNewTest by remember { mutableStateOf(false) }

    when {
        test == null -> StackHost(navigator, Modifier.fillMaxSize()) {
            CompositionLocalProvider(LocalBottomBarPadding provides 0.dp) { Setup(packs, onClose) }
        }
        test.showsAnswers -> Answers(test, packs, onClose) { confirmsNewTest = true }
        else -> TestPaper(test, packs, onClose) { confirmsNewTest = true }
    }

    if (confirmsNewTest) {
        AppAlert(
            title = "Discard this test?",
            message = "This list of verses and its answers will be gone.",
            actions = listOf(
                AlertAction("Cancel", isCancel = true),
                AlertAction("Discard Test", isDestructive = true) { store.test = null },
            ),
            onDismiss = { confirmsNewTest = false },
        )
    }
}

@Composable
private fun ContestPage(
    title: String,
    state: LazyListState,
    onClose: () -> Unit,
    onNewTest: (() -> Unit)?,
    showsLargeTitle: Boolean = false,
    bar: @Composable () -> Unit,
    content: LazyListScope.() -> Unit,
) {
    Column(Modifier.fillMaxSize().background(AppTheme.colors.background)) {
        CompositionLocalProvider(LocalBottomBarPadding provides 0.dp) {
            ReadableList(
                title = title,
                modifier = Modifier.weight(1f),
                state = state,
                showsLargeTitle = showsLargeTitle,
                verticalSpacing = 0.dp,
                leading = { ChromeIconButton(R.drawable.ic_x, "Close", iconSize = 16.dp, onClick = onClose) },
                actions = onNewTest?.let { { ChromeTextButton("New Test", onClick = it) } },
                content = content,
            )
        }
        BottomActionBar(Modifier.background(AppTheme.colors.chrome).imePadding().navigationBarsPadding()) {
            Box(Modifier.readableColumn()) { bar() }
        }
    }
}

@Composable
private fun Setup(packs: List<Pack>, onClose: () -> Unit) {
    val store = ContestStore.shared
    var lastKey by rememberSaveable {
        val start = packs.firstOrNull { it.name == LearningStore.shared.currentVerse?.packName }
            ?: packs.firstOrNull { it.verses.size >= ContestStore.defaultCount }
        val saved = store.lastVerse?.takeIf { key -> packs.any { pack -> pack.verses.any { it.srsKey == key } } }
        mutableStateOf(saved ?: start?.verses?.lastOrNull()?.srsKey)
    }
    var count by rememberSaveable { mutableIntStateOf(ContestStore.defaultCount) }
    val entry = remember { QuizCountEntry() }
    val included = remember(packs, lastKey) { ContestStore.verses(lastKey, packs) }
    val lastVerse = included.lastOrNull()
    val last = packs.indexOfFirst { it.name == lastVerse?.packName }
    val available = remember(included) { included.map { it.identity }.toSet().size }
    val navigator = LocalNavigator.current
    val state = rememberLazyListState(initialFirstVisibleItemIndex = if (last > 5) last - 2 else 0)

    ContestPage(
        title = "Scripture Memory Contest",
        state = state,
        onClose = onClose,
        onNewTest = null,
        showsLargeTitle = true,
        bar = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (available > 1) QuizCountPicker(count, available, { count = it }, entry)
                PrimaryButton("Create Test", enabled = available > 0) {
                    if (lastVerse != null) store.create(lastVerse, packs, count.coerceAtMost(available))
                    HapticEngine.success()
                }
                if (available > 1) QuizCountKeyboardBar(available, entry)
            }
        },
    ) {
        item(key = "header") { SectionHeader("Test up to") }
        items(packs.size, key = { packs[it].id }) { i ->
            val pack = packs[i]
            val isIncluded = i <= last
            Column(Modifier.groupedRow(i, packs.size)) {
                if (i > 0) RowDivider()
                PackRowLabel(
                    pack,
                    Modifier
                        .semantics(mergeDescendants = true) {
                            contentDescription = "${pack.name}, ${Wording.verses(pack.verses.size)}"
                            stateDescription = if (isIncluded) "Included" else "Not included"
                            selected = i == last
                        }
                        .pressable(pressedScale = 1f, pressedAlpha = 0.55f) {
                            lastKey = pack.verses.lastOrNull()?.srsKey
                            HapticEngine.light()
                        }
                        .padding(horizontal = AppLayout.panelPadding, vertical = 10.dp),
                    showsBadge = true,
                ) { SelectionCircle(isIncluded) }
                if (i == last && lastVerse != null) {
                    RowDivider()
                    ListRow(
                        "Last verse",
                        value = heading(lastVerse),
                        showsChevron = true,
                        onClick = {
                            navigator.push("lastVerse") {
                                Box(Modifier.fillMaxSize().navigationBarsPadding()) {
                                    VersePickList(pack, lastVerse.srsKey, PackVerseMarker.Checkmark) { lastKey = it.srsKey }
                                }
                            }
                        },
                    )
                }
            }
        }
        item(key = "footer") { Footer("Choose the last pack they’ve memorized, then the last verse if they’re partway through it.") }
    }
}

@Composable
private fun Footer(text: String) {
    Text(
        text,
        Modifier.padding(start = AppLayout.panelPadding, end = AppLayout.panelPadding, top = 8.dp),
        style = AppType.footnote,
        color = AppTheme.colors.secondaryLabel,
    )
}

@Composable
private fun rememberVerses(test: ContestTest, packs: List<Pack>): List<Verse?> = remember(test.keys, packs) {
    val byKey = packs.flatMap { it.verses }.associateBy { it.srsKey }
    test.keys.map(byKey::get)
}

private fun heading(verse: Verse?): String =
    verse?.let { "${it.book} ${it.reference}" } ?: "Verse no longer available"

@Composable
private fun KeepScreenOn() {
    val view = LocalView.current
    DisposableEffect(view) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }
}

@Composable
private fun TestPaper(test: ContestTest, packs: List<Pack>, onClose: () -> Unit, onNewTest: () -> Unit) {
    KeepScreenOn()
    val verses = rememberVerses(test, packs)
    ContestPage(
        title = "Test Paper",
        state = rememberLazyListState(),
        onClose = onClose,
        onNewTest = onNewTest,
        bar = { PrimaryButton("Show Answers") { ContestStore.shared.test = test.copy(showsAnswers = true) } },
    ) {
        item(key = "header") { SectionHeader("Up to ${test.upTo}") }
        items(verses.size) { i ->
            Column(Modifier.groupedRow(i, verses.size)) {
                if (i > 0) RowDivider()
                Row(
                    Modifier
                        .fillMaxWidth()
                        .semantics(mergeDescendants = true) {}
                        .padding(horizontal = AppLayout.panelPadding, vertical = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Text(
                        "${i + 1}",
                        Modifier.widthIn(min = 28.dp).alignByBaseline(),
                        style = AppType.title3.copy(fontFeatureSettings = "tnum", textAlign = TextAlign.End),
                        color = AppTheme.colors.secondaryLabel,
                    )
                    Text(
                        heading(verses[i]),
                        Modifier.weight(1f).alignByBaseline(),
                        style = AppType.title3.copy(fontWeight = FontWeight.SemiBold),
                        color = AppTheme.colors.label,
                    )
                }
            }
        }
        item(key = "footer") { Footer("Copy these onto the test paper. They stay here until you start a new test.") }
    }
}

@Composable
private fun Answers(test: ContestTest, packs: List<Pack>, onClose: () -> Unit, onNewTest: () -> Unit) {
    KeepScreenOn()
    val verses = rememberVerses(test, packs)
    val sources = remember(test, packs) {
        ContestStore.verses(test.lastKey, packs).map { it.identity to (VerseNumbering.code(it) ?: it.packName) }
            .groupBy({ it.first }, { it.second })
    }
    ContestPage(
        title = "Answers",
        state = rememberLazyListState(),
        onClose = onClose,
        onNewTest = onNewTest,
        bar = {
            BorderedButton("Show Test Paper", Modifier.fillMaxWidth()) {
                ContestStore.shared.test = test.copy(showsAnswers = false)
            }
        },
    ) {
        items(verses.size) { i ->
            val verse = verses[i]
            Column(
                Modifier.readableColumn(AppLayout.studyColumnWidth).padding(top = if (i == 0) 8.dp else 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Column(
                    Modifier.semantics(mergeDescendants = true) { heading() },
                    verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    Text(
                        "${i + 1}. ${heading(verse)}",
                        style = AppType.title3.copy(fontWeight = FontWeight.Bold),
                        color = AppTheme.colors.label,
                    )
                    if (verse != null) {
                        Text(
                            sources[verse.identity].orEmpty().joinToString(" · "),
                            style = AppType.subheadline,
                            color = AppTheme.colors.secondaryLabel,
                        )
                    }
                }
                if (verse != null) {
                    BoxWithConstraints(Modifier.fillMaxWidth()) {
                        PaperAppearance {
                            PouchVerseCard(verse, isLearnt = false, width = maxWidth, modifier = Modifier.listCardShadow())
                        }
                    }
                }
            }
        }
    }
}

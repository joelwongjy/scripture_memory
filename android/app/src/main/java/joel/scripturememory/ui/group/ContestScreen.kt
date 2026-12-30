package joel.scripturememory.ui.group

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.AnalyticsEvent
import joel.scripturememory.model.AnalyticsScreen
import joel.scripturememory.model.BibleVersion
import joel.scripturememory.model.ContestStore
import joel.scripturememory.model.ContestTest
import joel.scripturememory.model.LearningStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Verse
import joel.scripturememory.model.Wording
import joel.scripturememory.model.VersePassage
import joel.scripturememory.model.identity
import joel.scripturememory.model.passage
import joel.scripturememory.system.Analytics
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.AlertAction
import joel.scripturememory.ui.components.AppAlert
import joel.scripturememory.ui.components.BottomActionBar
import joel.scripturememory.ui.components.CloseButton
import joel.scripturememory.ui.components.DismissOnBack
import joel.scripturememory.ui.components.ListNote
import joel.scripturememory.ui.components.ListRow
import joel.scripturememory.ui.components.LocalBottomBarPadding
import joel.scripturememory.ui.components.LocalNavigator
import joel.scripturememory.ui.components.Navigator
import joel.scripturememory.ui.components.PackRowLabel
import joel.scripturememory.ui.components.PackVerseMarker
import joel.scripturememory.ui.components.ReadableList
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.TitleTabs
import joel.scripturememory.ui.components.StackHost
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.TextButton
import joel.scripturememory.ui.components.ToggleTrack
import joel.scripturememory.ui.components.TrackScreen
import joel.scripturememory.ui.components.VersePickList
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.packs.PackBadge
import joel.scripturememory.ui.pouch.PaperAppearance
import joel.scripturememory.ui.pouch.PouchVerseCard
import joel.scripturememory.ui.pouch.listCardShadow
import joel.scripturememory.ui.quiz.CountActions
import joel.scripturememory.ui.quiz.QuizCountEntry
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
    val ownPacks = ContestStore.ownPacks
    val test = store.test
    val navigator = remember { Navigator() }
    var confirmsNewTest by remember { mutableStateOf(false) }

    when {
        test == null -> StackHost(navigator, Modifier.fillMaxSize()) {
            CompositionLocalProvider(LocalBottomBarPadding provides 0.dp) { Setup(packs, ownPacks, onClose) }
        }
        test.showsAnswers -> Answers(test, packs, ownPacks, onClose) { confirmsNewTest = true }
        else -> TestPaper(test, packs, ownPacks, onClose) { confirmsNewTest = true }
    }

    if (confirmsNewTest) {
        AppAlert(
            title = "Discard this test?",
            message = "You won't be able to see this list or its answers again.",
            actions = listOf(
                AlertAction("Cancel", isCancel = true),
                AlertAction("Discard test", isDestructive = true) { store.test = null },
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
    bar: (@Composable () -> Unit)? = null,
    content: LazyListScope.() -> Unit,
) {
    Column(Modifier.fillMaxSize().background(AppTheme.colors.background)) {
        val navigationBar = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
        CompositionLocalProvider(LocalBottomBarPadding provides if (bar == null) navigationBar else 0.dp) {
            ReadableList(
                title = title,
                modifier = Modifier.weight(1f),
                state = state,
                verticalSpacing = 0.dp,
                leading = { CloseButton(onClose) },
                tabs = if (onNewTest == null) null else ({ PageTabs() }),
                actions = onNewTest?.let {
                    { TextButton("New", Modifier.semantics { contentDescription = "New test" }, onClick = it) }
                },
                content = content,
            )
        }
        if (bar != null) {
            BottomActionBar(Modifier.background(AppTheme.colors.chrome).imePadding().navigationBarsPadding()) {
                Box(Modifier.readableColumn()) { bar() }
            }
        }
    }
}

@Composable
private fun PageTabs() {
    val store = ContestStore.shared
    val shown = if (store.test?.showsAnswers == true) 1 else 0
    TitleTabs(listOf("Verse list", "Answers"), shown) {
        if (it != shown) {
            if (it == 1) Analytics.log(AnalyticsEvent.ContestAnswersViewed)
            store.test = store.test?.copy(showsAnswers = it == 1)
            HapticEngine.light()
        }
    }
}

private val packStripWidth = 60.dp
private val packTileHeight = 42.dp
private val packTextInset = 74.dp

@Composable
private fun Modifier.packStrip(index: Int, last: Int): Modifier {
    val fill = AppTheme.colors.line
    val rule = AppTheme.colors.separator
    return drawBehind {
        if (index > 0) {
            drawRect(rule, Offset(packTextInset.toPx(), 0f), Size(size.width - packTextInset.toPx(), AppLayout.outline.toPx()))
        }
        if (index > last) return@drawBehind
        val end = (size.height - packTileHeight.toPx()) / 2
        val top = if (index == 0) end else 0f
        val bottom = if (index == last) size.height - end else size.height
        val corner = CornerRadius(12.dp.toPx())
        val head = if (index == 0) corner else CornerRadius.Zero
        val tail = if (index == last) corner else CornerRadius.Zero
        drawPath(
            Path().apply {
                addRoundRect(RoundRect(0f, top, packStripWidth.toPx(), bottom, head, head, tail, tail))
            },
            fill,
        )
    }
}

@Composable
private fun Setup(packs: List<Pack>, ownPacks: List<Pack>, onClose: () -> Unit) {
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
    val own = ownPacks.filter(store::includes)
    val available = remember(included, own) {
        VersePassage.separateCount((included + own.flatMap(ContestStore::testable)).map { it.passage })
    }
    val navigator = LocalNavigator.current
    val state = rememberLazyListState(initialFirstVisibleItemIndex = if (last > 5) last - 2 else 0)

    ContestPage(
        title = "Scripture Memory Contest",
        state = state,
        onClose = onClose,
        onNewTest = null,
        bar = {
            CountActions(count, available, { count = it }, entry, "Create test") {
                if (lastVerse != null) {
                    val verses = count.coerceAtMost(available)
                    store.create(lastVerse, packs, own, verses)
                    Analytics.log(
                        AnalyticsEvent.ContestCreated(
                            verses, lastVerse.packName, packs.any { it.verses.lastOrNull()?.srsKey == lastVerse.srsKey },
                            own.size,
                        ),
                    )
                }
                HapticEngine.success()
            }
        },
    ) {
        item(key = "header") { SectionHeader("Test up to", note = "Every pack before the one you pick is included.") }
        items(packs.size, key = { packs[it].id }) { i ->
            val pack = packs[i]
            val isIncluded = i <= last
            Column(Modifier) {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .semantics(mergeDescendants = true) {
                            contentDescription = "${pack.name}, ${Wording.verses(pack.verses.size)}"
                            stateDescription = if (i == last) "Up to here" else if (isIncluded) "Included" else "Not included"
                            selected = i == last
                        }
                        .pressable(pressedScale = 1f, pressedAlpha = 0.55f) {
                            lastKey = pack.verses.lastOrNull()?.srsKey
                            HapticEngine.light()
                        }
                        .packStrip(i, last)
                        .padding(vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(packTextInset - packStripWidth),
                ) {
                    Box(
                        Modifier
                            .size(packStripWidth, packTileHeight),
                        contentAlignment = Alignment.Center,
                    ) {
                        PackBadge(pack)
                        if (i == last) Box(Modifier.size(50.dp, 31.6.dp).border(1.dp, AppTheme.colors.label, RoundedCornerShape(6.dp)))
                    }
                    PackRowLabel(pack, Modifier.weight(1f))
                }
                if (i == last && lastVerse != null) {
                    RowDivider(packTextInset)
                    ListRow(
                        "Last verse",
                        Modifier.padding(start = packTextInset),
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
        if (ownPacks.isNotEmpty()) {
            item(key = "ownHeader") { SectionHeader("Your packs", note = "Turn off any you don't want in the test.") }
            items(ownPacks.size, key = { "own ${ownPacks[it].id}" }) { i ->
                Column {
                    if (i > 0) RowDivider(packTextInset)
                    OwnPackRow(ownPacks[i])
                }
            }
        }
    }
}

@Composable
private fun OwnPackRow(pack: Pack) {
    val store = ContestStore.shared
    val isIncluded = store.includes(pack)
    val detail = Wording.verses(ContestStore.testable(pack).size)
    Row(
        Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { contentDescription = "${pack.name}, $detail" }
            .toggleable(
                value = isIncluded,
                role = Role.Switch,
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                onValueChange = { store.include(pack, it) },
            )
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(packTextInset - packStripWidth),
    ) {
        Box(Modifier.size(packStripWidth, packTileHeight), contentAlignment = Alignment.Center) { PackBadge(pack) }
        PackRowLabel(pack, Modifier.weight(1f), detail = detail) { ToggleTrack(isIncluded) }
    }
}

@Composable
private fun rememberSources(test: ContestTest, packs: List<Pack>, ownPacks: List<Pack>): Map<String, List<Pack>> =
    remember(test, packs, ownPacks) {
        val own = ownPacks.filter { it.userPackID in test.ownPacks }
        val byName = (packs + own).associateBy { it.name }
        (ContestStore.verses(test.lastKey, packs) + own.flatMap(ContestStore::testable)).groupBy({ it.identity }, { it.packName })
            .mapValues { (_, names) -> names.distinct().mapNotNull(byName::get) }
    }

private fun spoken(verse: Verse?, number: Int, sources: List<Pack>): String =
    (listOf("$number. ${heading(verse)}") + sources.map { it.name }).joinToString(", ")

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
private fun TestPaper(test: ContestTest, packs: List<Pack>, ownPacks: List<Pack>, onClose: () -> Unit, onNewTest: () -> Unit) {
    KeepScreenOn()
    val verses = rememberVerses(test, packs + ownPacks)
    val sources = rememberSources(test, packs, ownPacks)
    ContestPage(
        title = "Scripture Memory Contest",
        state = rememberLazyListState(),
        onClose = onClose,
        onNewTest = onNewTest,
    ) {
        item(key = "header") { SectionHeader("Up to ${test.upTo}") }
        items(verses.size) { i ->
            val printedIn = verses[i]?.let { sources[it.identity] }.orEmpty()
            Column(Modifier) {
                if (i > 0) RowDivider()
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clearAndSetSemantics { contentDescription = spoken(verses[i], i + 1, printedIn) }
                        .padding(vertical = 12.dp),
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
                    if (printedIn.isNotEmpty()) {
                        Row(Modifier.align(Alignment.CenterVertically), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            printedIn.forEach { PackBadge(it) }
                        }
                    }
                }
            }
        }
        item(key = "footer") { ListNote("Write each verse on paper. This list stays here for marking later.", Modifier.padding(top = 8.dp)) }
    }
}

@Composable
private fun Answers(test: ContestTest, packs: List<Pack>, ownPacks: List<Pack>, onClose: () -> Unit, onNewTest: () -> Unit) {
    KeepScreenOn()
    val verses = rememberVerses(test, packs + ownPacks)
    val sources = rememberSources(test, packs, ownPacks)
    ContestPage(
        title = "Scripture Memory Contest",
        state = rememberLazyListState(),
        onClose = onClose,
        onNewTest = onNewTest,
    ) {
        items(verses.size) { i ->
            val verse = verses[i]
            Column(
                Modifier.readableColumn(AppLayout.studyColumnWidth).padding(top = if (i == 0) 8.dp else 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                val printedIn = verse?.let { sources[it.identity] }.orEmpty()
                Row(
                    Modifier.fillMaxWidth().clearAndSetSemantics {
                        heading()
                        contentDescription = spoken(verse, i + 1, printedIn)
                    },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Text(
                        "${i + 1}. ${heading(verse)}",
                        Modifier.weight(1f),
                        style = AppType.title3.copy(fontWeight = FontWeight.Bold),
                        color = AppTheme.colors.label,
                    )
                    printedIn.forEach { PackBadge(it) }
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

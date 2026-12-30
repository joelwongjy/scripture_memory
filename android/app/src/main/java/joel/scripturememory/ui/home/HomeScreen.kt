package joel.scripturememory.ui.home

import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsEvent
import joel.scripturememory.model.AnalyticsScreen
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.BibleVersion
import joel.scripturememory.model.Catalogue
import joel.scripturememory.model.DrawMemory
import joel.scripturememory.model.LearningStore
import joel.scripturememory.model.Pack
import joel.scripturememory.model.PackListLayout
import joel.scripturememory.model.PackPreferencesStore
import joel.scripturememory.model.PackSource
import joel.scripturememory.model.SRSStore
import joel.scripturememory.model.StudyMode
import joel.scripturememory.model.TestSession
import joel.scripturememory.model.Verse
import joel.scripturememory.system.Analytics
import joel.scripturememory.system.AppIconManager
import joel.scripturememory.system.AppIconOption
import joel.scripturememory.ui.components.Covers
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.LargeTitleColumn
import joel.scripturememory.ui.components.LocalCovers
import joel.scripturememory.ui.components.LocalNavigator
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.TrackScreen
import joel.scripturememory.ui.components.outlined
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.softShadow
import joel.scripturememory.ui.components.textActionStyle
import joel.scripturememory.ui.group.ContestScreen
import joel.scripturememory.ui.group.VerseDrawScreen
import joel.scripturememory.ui.pouch.PouchScreen
import joel.scripturememory.ui.settings.AppIconPickerScreen
import joel.scripturememory.ui.study.DailyReviewScreen
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

private fun spot(packs: List<Pack>, verse: Verse, isPinned: Boolean): LearningSpot? {
    val pack = packs.firstOrNull { it.name == verse.packName } ?: return null
    val index = pack.verses.indexOfFirst { it.srsKey == verse.srsKey }
    if (index < 0) return null
    return LearningSpot(verse, pack, index, isPinned)
}

private fun presentReview(covers: Covers, session: TestSession) {
    covers.present("review-${session.id}") { dismiss -> DailyReviewScreen(session, onFinished = dismiss) }
}

private fun openLearning(covers: Covers, spot: LearningSpot) {
    Analytics.log(AnalyticsEvent.PackOpened(spot.pack.name, PackSource.homeCard))
    covers.present("pack-${spot.pack.id}-${spot.indexInPack}") { dismiss ->
        PouchScreen(spot.pack, spot.indexInPack, onClosed = dismiss)
    }
}

@Composable
fun HomeScreen() {
    TrackScreen(AnalyticsScreen.home)
    val navigator = LocalNavigator.current
    val covers = LocalCovers.current
    val store = SRSStore.shared
    val learning = LearningStore.shared
    val packs = PackPreferencesStore.shared.visible(BibleVersion.saved().packs)
    val activePacks = store.activePacks(packs)
    val ordered = Catalogue.verses(packs)
    var showsPinPicker by rememberSaveable { mutableStateOf(false) }

    val featured = learning.displayed(ordered)?.let { spot(packs, it.verse, it.isPinned) }
    val current = learning.current(ordered)?.let { spot(packs, it.verse, false) }

    val dailyReview: @Composable (Boolean) -> Unit = { isTall ->
        DailyReviewCard(
            activePacks = activePacks,
            packsLabel = if (activePacks.size == packs.size) "All ${packs.size} packs" else "${activePacks.size} of ${packs.size} packs",
            onPacks = { navigator.push("packsReview") { PacksReviewScreen() } },
            isTall = isTall,
        ) { presentReview(covers, it) }
    }
    val learningSection: @Composable (Boolean) -> Unit = { fillsWidth ->
        LearningSection(
            featured = featured,
            cursor = current,
            hasVerses = ordered.isNotEmpty(),
            onOpen = { spot -> openLearning(covers, spot) },
            onChangePin = { showsPinPicker = true },
            fillsWidth = fillsWidth,
        )
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val contentWidth = maxWidth.value - 2 * AppLayout.screenMargin.value
        val isSideBySide = PackListLayout.homeIsSideBySide(contentWidth, maxHeight.value)
        LargeTitleColumn(
            "Home",
            actions = { StreakBadge { navigator.push("streak") { StreakScreen() } } },
            maxContentWidth = if (isSideBySide) Dp.Infinity else AppLayout.readableWidth,
            verticalSpacing = 24.dp,
        ) {
            if (AppDefaults.standard.getBool(StudyMode.flashcardsNoticeKey) != true && StudyMode.saved() != StudyMode.flashcards) {
                FlashcardsNotice()
            }
            if (isSideBySide) {
                MatchedHeights({ learningSection(true) }, { dailyReview(true) })
            } else {
                learningSection(false)
                dailyReview(false)
            }
            if (packs.isNotEmpty()) {
                val last = DrawMemory.load().packs.mapNotNull { name -> packs.firstOrNull { it.name == name } }
                GroupCard(
                    packs = last + packs.filter { it !in last },
                    onContest = { covers.present("contest") { dismiss -> ContestScreen(dismiss) } },
                    onDraw = { covers.present("verseDraw") { dismiss -> VerseDrawScreen(packs, dismiss) } },
                )
            }
            if (AppDefaults.standard.getBool(AppIconManager.noticeKey) != true &&
                !AppIconManager.matchCurrentPack &&
                AppIconManager.activeIcon == AppIconOption.Default
            ) {
                AppIconNotice {
                    navigator.push("appIcon") { AppIconPickerScreen() }
                }
            }
        }
    }

    if (showsPinPicker) {
        PinVersePicker(
            packs = packs,
            pinnedKey = learning.pinnedKey,
            onPick = learning::pin,
            onUnpin = learning::unpin,
            onDismiss = { showsPinPicker = false },
        )
    }
}

@Composable
private fun MatchedHeights(leading: @Composable () -> Unit, trailing: @Composable () -> Unit) {
    Layout(contents = listOf(leading, trailing), modifier = Modifier.fillMaxWidth()) { (first, second), constraints ->
        val gap = AppLayout.spacing.roundToPx()
        val width = (constraints.maxWidth - gap) / 2
        val start = first.first().measure(Constraints.fixedWidth(width))
        val end = second.first().measure(Constraints(minWidth = width, maxWidth = width, minHeight = start.height))
        layout(constraints.maxWidth, maxOf(start.height, end.height)) {
            start.placeRelative(0, 0)
            end.placeRelative(width + gap, 0)
        }
    }
}

@Composable
private fun LearningSection(
    featured: LearningSpot?,
    cursor: LearningSpot?,
    hasVerses: Boolean,
    onOpen: (LearningSpot) -> Unit,
    onChangePin: () -> Unit,
    fillsWidth: Boolean,
) {
    val learning = LearningStore.shared
    Column(
        Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(AppLayout.spacing),
    ) {
        if (featured != null) {
            ContinueLearningCard(
                spot = featured,
                fillsWidth = fillsWidth,
                onOpen = { onOpen(featured) },
                onChangePin = onChangePin,
            )
            if (featured.isPinned && !learning.isCurrent(featured.verse) && cursor != null) {
                GoToCurrentVerseCard(cursor.verse) { onOpen(cursor) }
            }
        } else if (hasVerses) {
            AllLearntCard()
        }
    }
}

@Composable
private fun FlashcardsNotice() {
    val colors = AppTheme.colors
    val defaults = AppDefaults.standard
    Column(Modifier.fillMaxWidth().outlined().padding(vertical = 4.dp).padding(start = AppLayout.panelPadding)) {
        Row(Modifier.fillMaxWidth().padding(end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(R.drawable.ic_cards, size = 20.dp, tint = colors.accent)
            Text(
                "Review without typing",
                Modifier.weight(1f).padding(start = 8.dp),
                style = AppType.headline,
                color = colors.label,
            )
            RoundSymbolButton(R.drawable.ic_x, "Dismiss Flashcards tip") { defaults.putBool(StudyMode.flashcardsNoticeKey, true) }
        }
        Text(
            StudyMode.flashcards.instructions,
            Modifier.padding(end = AppLayout.panelPadding),
            style = AppType.subheadline,
            color = colors.secondaryLabel,
        )
        Text(
            "Use Flashcards",
            Modifier.pressable {
                defaults.putBool(StudyMode.flashcardsNoticeKey, true)
                defaults.putString(StudyMode.storageKey, StudyMode.flashcards.rawValue)
                Analytics.log(AnalyticsEvent.SettingChanged("studyMode", StudyMode.flashcards.rawValue))
            }.padding(vertical = 14.dp, horizontal = 0.dp),
            style = textActionStyle(),
            color = colors.accent,
        )
    }
}

private data class SampleAppIcon(
    val option: AppIconOption,
    val angle: Float,
    val yOffset: Dp,
    val scale: Float,
    val z: Float,
)

private val sampleAppIcons = listOf(
    SampleAppIcon(AppIconOption.FiveAssurances, -6f, 5.dp, 0.95f, 1f),
    SampleAppIcon(AppIconOption.Dep2, -3f, 1.5.dp, 0.98f, 2f),
    SampleAppIcon(AppIconOption.PouchDark, 0f, 0.dp, 1.04f, 3f),
    SampleAppIcon(AppIconOption.Dep6, 3f, 1.5.dp, 0.98f, 2f),
    SampleAppIcon(AppIconOption.Tms180S1, 6f, 5.dp, 0.95f, 1f),
)

@Composable
private fun AppIconNotice(modifier: Modifier = Modifier, onOpenPicker: () -> Unit) {
    val colors = AppTheme.colors
    val defaults = AppDefaults.standard
    val iconShape = RoundedCornerShape(11.dp)
    val borderColor = colors.line
    Column(modifier.fillMaxWidth().outlined().padding(vertical = 4.dp).padding(start = AppLayout.panelPadding)) {
        Row(Modifier.fillMaxWidth().padding(end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(
                "Change your app icon",
                Modifier.weight(1f),
                style = AppType.headline,
                color = colors.label,
            )
            RoundSymbolButton(R.drawable.ic_x, "Dismiss App Icon tip") { defaults.putBool(AppIconManager.noticeKey, true) }
        }
        Row(
            Modifier
                .fillMaxWidth()
                .padding(end = AppLayout.panelPadding, top = 6.dp, bottom = 16.dp)
                .semantics { hideFromAccessibility() },
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            sampleAppIcons.forEach { item ->
                Image(
                    painter = painterResource(item.option.previewRes),
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .zIndex(item.z)
                        .offset(y = item.yOffset)
                        .graphicsLayer {
                            rotationZ = item.angle
                            scaleX = item.scale
                            scaleY = item.scale
                        }
                        .size(48.dp)
                        .softShadow(iconShape, elevation = 4.dp)
                        .clip(iconShape)
                        .border(0.5.dp, borderColor, iconShape),
                )
            }
        }
        Text(
            "Pick any pack cover, or match the pack you’re learning.",
            Modifier.padding(end = AppLayout.panelPadding),
            style = AppType.subheadline,
            color = colors.secondaryLabel,
        )
        Text(
            "Choose App Icon",
            Modifier.pressable(onClick = onOpenPicker).padding(vertical = 14.dp),
            style = textActionStyle(),
            color = colors.label,
        )
    }
}

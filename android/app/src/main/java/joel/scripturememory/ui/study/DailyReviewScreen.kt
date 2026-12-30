package joel.scripturememory.ui.study

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.AppClock
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.BibleVersion
import joel.scripturememory.model.Date
import joel.scripturememory.model.NewCardCap
import joel.scripturememory.model.Pack
import joel.scripturememory.model.PackPreferencesStore
import joel.scripturememory.model.SRSGrade
import joel.scripturememory.model.SRSQueueBuilder
import joel.scripturememory.model.SRSStore
import joel.scripturememory.model.SessionKind
import joel.scripturememory.model.StreakStore
import joel.scripturememory.model.TestSession
import joel.scripturememory.model.Verse
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.home.PackFan
import joel.scripturememory.ui.home.StatRow
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlin.math.roundToInt

@Composable
fun DailyReviewScreen(session: TestSession, onFinished: () -> Unit, onClose: (() -> Unit)? = null) {
    var current by remember { mutableStateOf(session) }
    var firstRound by remember { mutableStateOf(emptyList<SRSGrade>()) }
    var finished by remember { mutableStateOf(false) }
    val close = rememberSessionClose(onClose)

    val reviewedPacks = remember {
        val keys = session.verses.map { it.srsKey }.toSet()
        BibleVersion.saved().packs
            .map { pack -> pack to pack.verses.count { it.srsKey in keys } }
            .filter { it.second > 0 }
            .sortedByDescending { it.second }
            .take(3).map { it.first }
    }

    fun roundEnded(grades: List<SRSGrade>, missed: List<Verse>) {
        if (current.round == 1) firstRound = grades
        if (missed.isEmpty()) {
            HapticEngine.success()
            finished = true
        } else {
            current = TestSession(missed, SessionKind.srs, round = current.round + 1)
        }
    }

    AnimatedContent(
        targetState = if (finished) null else current,
        contentKey = { it?.id },
        transitionSpec = { fadeIn(AppMotion.content()).togetherWith(fadeOut(AppMotion.content())) },
        label = "dailyReview",
    ) { shown ->
        if (shown == null) {
            ReviewCompleteView(reviewedPacks, firstRound) {
                onFinished()
                close()
            }
        } else {
            TestSessionScreen(
                session = shown,
                onSessionEnded = onFinished,
                onRoundEnded = ::roundEnded,
                onClose = close,
            )
        }
    }
}

@Composable
fun ReviewCompleteView(packs: List<Pack>, grades: List<SRSGrade>, onContinue: () -> Unit) {
    val colors = AppTheme.colors
    val density = LocalDensity.current.density
    val appeared = remember { Animatable(0f) }
    val remembered = grades.count { it != SRSGrade.again }
    val percent = if (grades.isEmpty()) 0 else (remembered.toDouble() / grades.size * 100).roundToInt()
    val tomorrow = remember { tomorrowLine() }

    BackHandler(onBack = onContinue)
    LaunchedEffect(Unit) {
        kotlinx.coroutines.delay(50)
        appeared.animateTo(1f, AppMotion.movement())
    }

    Box(
        Modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding()
            .navigationBarsPadding(),
    ) {
        Column(
            Modifier.readableColumn(520.dp).fillMaxHeight(),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
                Column(
                    Modifier
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState())
                        .heightIn(min = maxHeight)
                        .padding(vertical = 24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    PackFan(
                        packs,
                        Modifier
                            .padding(bottom = 36.dp)
                            .graphicsLayer {
                                val scale = if (AppMotion.reduceMotion) 1f else 0.8f + 0.2f * appeared.value
                                scaleX = scale
                                scaleY = scale
                            },
                        width = 150.dp,
                    )
                    Text("Review complete", style = AppType.title1, color = colors.label)
                    Text(
                        tomorrow,
                        Modifier.padding(top = 6.dp).padding(horizontal = 32.dp),
                        style = AppType.body,
                        color = colors.secondaryLabel,
                        textAlign = TextAlign.Center,
                    )
                    StatRow(
                        listOf(
                            (if (grades.size == 1) "card" else "cards") to "${grades.size}",
                            "remembered" to "$percent%",
                            "day streak" to "${StreakStore.shared.current}",
                        ),
                        Modifier
                            .padding(top = 32.dp)
                            .padding(horizontal = AppLayout.screenMargin)
                            .graphicsLayer {
                                alpha = appeared.value
                                if (!AppMotion.reduceMotion) translationY = (1f - appeared.value) * 12f * density
                            },
                    )
                }
            }
            PrimaryButton(
                "Continue",
                Modifier.padding(horizontal = AppLayout.screenMargin).padding(vertical = 24.dp),
                onClick = onContinue,
            )
        }
    }
}

private fun tomorrowLine(): String {
    val zone = AppClock.current.zone
    val endOfTomorrow = Date.from(
        Date.now().localDate(zone).plusDays(2).atStartOfDay(zone).toInstant(),
    ).addingTimeInterval(-1.0)
    val store = SRSStore.shared
    val version = BibleVersion.saved()
    val active = store.activePacks(PackPreferencesStore.shared.visible(version.packs))
    val cap = AppDefaults.standard.getInt(NewCardCap.dailyReviewCapKey) ?: NewCardCap.dailyReviewCapDefault
    val n = SRSQueueBuilder.dueSummary(
        activePacks = active,
        store = store,
        newCap = NewCardCap.current(),
        dailyReviewCap = cap,
        now = endOfTomorrow,
    ).total
    return when (n) {
        0 -> "That's everything for now. Nothing is due tomorrow."
        1 -> "That's it for today. 1 card is waiting tomorrow."
        else -> "That's it for today. $n cards are waiting tomorrow."
    }
}

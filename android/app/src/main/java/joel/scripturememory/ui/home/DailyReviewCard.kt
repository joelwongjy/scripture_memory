package joel.scripturememory.ui.home

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import joel.scripturememory.R
import joel.scripturememory.model.AppClock
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.Date
import joel.scripturememory.model.NewCapUnit
import joel.scripturememory.model.NewCardCap
import joel.scripturememory.model.Pack
import joel.scripturememory.model.SRSPhase
import joel.scripturememory.model.SRSQueueBuilder
import joel.scripturememory.model.SRSStore
import joel.scripturememory.model.SessionKind
import joel.scripturememory.model.StudyMode
import joel.scripturememory.model.TestSession
import joel.scripturememory.model.TestSessionViewModel
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.NumericText
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.floatingCard
import joel.scripturememory.ui.components.symbolBounce
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import kotlin.math.min
import kotlinx.coroutines.delay

private const val refreshMillis = 60_000L

private data class DueCounts(
    val learning: Int,
    val review: Int,
    val newToday: Int,
    val newCandidates: Int,
    val overLimit: Int,
    val packs: List<Pack>,
) {
    val total: Int get() = learning + review + newToday
}

private enum class ReviewPanelState { NoActivePacks, Due, CaughtUp }

@Composable
fun DailyReviewCard(
    activePacks: List<Pack>,
    packsLabel: String,
    onPacks: () -> Unit,
    isTall: Boolean = false,
    onStart: (TestSession) -> Unit,
) {
    val store = SRSStore.shared
    val newCap = NewCardCap.current()
    val dailyReviewCap = AppDefaults.standard.getInt(NewCardCap.dailyReviewCapKey) ?: NewCardCap.dailyReviewCapDefault
    var tick by remember { mutableIntStateOf(0) }

    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { tick += 1 }
    LaunchedEffect(Unit) {
        while (true) {
            delay(refreshMillis)
            tick += 1
        }
    }

    val now = remember(tick, store.states, store.reviewedByDate, store.dailyNewByDate) { Date.now() }
    val counts = dueCounts(activePacks, store, newCap, dailyReviewCap, now)
    val state = when {
        activePacks.isEmpty() -> ReviewPanelState.NoActivePacks
        counts.total > 0 -> ReviewPanelState.Due
        else -> ReviewPanelState.CaughtUp
    }

    val packsLink = @Composable {
        RoundSymbolButton(R.drawable.ic_sliders, "Packs in review, $packsLabel", onClick = onPacks)
    }
    Box(Modifier.fillMaxWidth().floatingCard().padding(16.dp), contentAlignment = Alignment.Center) {
        AnimatedContent(
            targetState = state,
            modifier = Modifier.fillMaxWidth(),
            transitionSpec = {
                fadeIn(AppMotion.smooth(240, 130)) togetherWith fadeOut(AppMotion.smooth(130)) using
                    SizeTransform(clip = true) { _, _ -> AppMotion.content() }
            },
            contentAlignment = Alignment.TopCenter,
            label = "dailyReviewState",
        ) { shown ->
            when (shown) {
                ReviewPanelState.NoActivePacks -> StateRow(
                    "No active packs",
                    "Turn on a pack to start your daily review.",
                    packsLink,
                ) { Icon(R.drawable.ic_cards_slash, size = 28.dp, tint = AppTheme.colors.secondaryLabel) }
                ReviewPanelState.Due -> Due(counts, isTall, packsLink) {
                    val session = TestSession.dailyReview(activePacks, newCap, dailyReviewCap)
                    if (session != null) {
                        TestSessionViewModel.clearPersistedProgress(SessionKind.srs)
                        onStart(session)
                    }
                }
                ReviewPanelState.CaughtUp -> StatePanel(
                    isTall,
                    if (store.reviewedToday(now) > 0) "Done for today" else "All caught up",
                    caughtUpMessage(counts, activePacks, store, newCap, dailyReviewCap, now),
                    packsLink,
                ) {
                    Icon(
                        R.drawable.ic_seal_check_fill,
                        Modifier.symbolBounce(onAppear = true),
                        size = if (isTall) 56.dp else 32.dp,
                        tint = AppTheme.colors.green,
                    )
                }
            }
        }
    }
}

@Composable
private fun StatePanel(
    isTall: Boolean,
    title: String,
    message: String,
    packsLink: @Composable () -> Unit,
    icon: @Composable () -> Unit,
) {
    if (!isTall) return StateRow(title, message, packsLink, icon)
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        icon()
        Spacer(Modifier.height(10.dp))
        Title(title)
        Text(
            message,
            Modifier.padding(top = 2.dp, bottom = 10.dp).widthIn(max = 280.dp),
            style = AppType.subheadline.copy(textAlign = TextAlign.Center),
            color = AppTheme.colors.secondaryLabel,
        )
        packsLink()
    }
}

@Composable
private fun StateRow(title: String, message: String, packsLink: @Composable () -> Unit, icon: @Composable () -> Unit) {
    val colors = AppTheme.colors
    Row(
        Modifier.fillMaxWidth().padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        icon()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Title(title)
            Text(message, style = AppType.subheadline, color = colors.secondaryLabel)
        }
        packsLink()
    }
}

@Composable
private fun Title(text: String) {
    Text(
        text,
        Modifier.semantics { heading() },
        style = AppType.title3.copy(fontWeight = FontWeight.Bold),
        color = AppTheme.colors.label,
    )
}

@Composable
private fun Due(counts: DueCounts, isTall: Boolean, packsLink: @Composable () -> Unit, onStart: () -> Unit) {
    val action = if (StudyMode.saved() == StudyMode.flashcards) "Review with Flashcards" else "Start review"
    val label = "$action, ${counts.total} ${if (counts.total == 1) "card" else "cards"}"
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        if (isTall) {
            PackFan(counts.packs, Modifier.align(Alignment.CenterHorizontally).padding(vertical = 20.dp), width = 140.dp)
        }
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            if (!isTall) PackFan(counts.packs)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Title("Daily review")
                FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Count("new", counts.newToday, ReviewColor.new, ReviewCountsTip.newHint)
                    Count("learn", counts.learning, ReviewColor.learn, ReviewCountsTip.learnHint)
                    Count("due", counts.review, ReviewColor.due, ReviewCountsTip.dueHint)
                }
            }
            packsLink()
        }
        PrimaryButton(action, Modifier.semantics { contentDescription = label }, onClick = onStart)
    }
}

@Composable
private fun Count(label: String, value: Int, color: Color, hint: String) {
    val colors = AppTheme.colors
    Row(
        Modifier.semantics(mergeDescendants = true) { contentDescription = "$value $label. $hint" },
        horizontalArrangement = Arrangement.spacedBy(3.dp),
    ) {
        NumericText(
            value,
            style = AppType.subheadline.copy(fontWeight = FontWeight.SemiBold),
            color = if (value > 0) color else colors.secondaryLabel,
        )
        Text(label, style = AppType.subheadline, color = colors.secondaryLabel, maxLines = 1)
    }
}

private fun dueCounts(
    activePacks: List<Pack>,
    store: SRSStore,
    newCap: NewCardCap,
    dailyReviewCap: Int,
    now: Date,
): DueCounts {
    val policy = SRSQueueBuilder.NewCardPolicy.current
    val served = SRSQueueBuilder.reviewCards(activePacks, store, dailyReviewCap, policy, now)
    val learning = served.count { store.state(it)?.phase == SRSPhase.learning }
    val newCandidates = activePacks.sumOf { policy.fresh(it.verses, store).size }
    val unlimited = SRSQueueBuilder.reviewCards(activePacks, store, Int.MAX_VALUE, policy, now)
    val cards = SRSQueueBuilder.buildAllPacksSession(activePacks, store, newCap, dailyReviewCap, policy, now)
        .groupingBy { it.packName }.eachCount()
    return DueCounts(
        learning = learning,
        review = served.size - learning,
        newToday = min(SRSQueueBuilder.globalNewRemaining(store, newCap, now), newCandidates),
        newCandidates = newCandidates,
        overLimit = unlimited.size - served.size,
        packs = activePacks.filter { it.name in cards }.sortedByDescending { cards.getValue(it.name) },
    )
}

private fun caughtUpMessage(
    counts: DueCounts,
    activePacks: List<Pack>,
    store: SRSStore,
    newCap: NewCardCap,
    dailyReviewCap: Int,
    now: Date,
): String {
    val zone = AppClock.current.zone
    val next = activePacks.flatMap { it.verses }.mapNotNull { store.state(it)?.due }.filter { it > now }.minOrNull()
    val tomorrow = Date.from(now.localDate(zone).plusDays(1).atStartOfDay(zone).toInstant())

    if (counts.overLimit > 0) {
        return "You've reached today's limit of $dailyReviewCap reviews. " +
            "${counts.overLimit} more ${if (counts.overLimit == 1) "is" else "are"} waiting for tomorrow."
    }
    if (next != null && next < tomorrow) return "Your next review is in ${formatRelative(next, now)}."
    if (counts.newCandidates > 0 && newCap.amount > 0) {
        val n = min(newCap.amount, counts.newCandidates)
        val whenBack = if (newCap.unit == NewCapUnit.day) "tomorrow" else "next week"
        return if (n == 1) "Come back $whenBack for a new verse." else "Come back $whenBack for $n new verses."
    }
    if (next != null) return "Your next review is in ${formatRelative(next, now)}."
    if (counts.newCandidates > 0) return "Raise your daily new verses in Settings to keep going."
    return "You've reviewed every verse in your active packs."
}

private fun formatRelative(date: Date, now: Date): String {
    val dt = date.timeIntervalSince(now)
    if (dt <= 0) return "now"
    if (dt < 60) return "<1m"
    if (dt < 3_600) return "${(dt / 60).toInt()}m"
    if (dt < SRSStore.secondsPerDay) return "${(dt / 3_600).toInt()}h"
    val days = (dt / SRSStore.secondsPerDay).toInt()
    return if (days == 1) "1 day" else "$days days"
}

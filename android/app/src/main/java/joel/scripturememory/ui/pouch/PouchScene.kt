package joel.scripturememory.ui.pouch

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.addOutline
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.packs.ShadowRadiusScale
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

@Immutable
internal sealed interface PouchCard {
    data class Verse(val index: Int) : PouchCard
    data object BackPage : PouchCard
    data object CoverBack : PouchCard
    data object None : PouchCard
}

@Immutable
internal data class PouchSlots(
    val top: PouchCard,
    val bottom: PouchCard,
    val topEdges: Int,
    val bottomEdges: Int,
)

private const val perspective = 0.35f
private const val pointsPerInch = 72f

@Composable
internal fun PouchScene(
    m: PouchMetrics,
    style: PlasticStyle,
    slots: PouchSlots,
    openness: () -> Float,
    lift: () -> Float,
    modifier: Modifier = Modifier,
    face: @Composable (PouchCard) -> Unit,
    cover: @Composable () -> Unit,
) {
    val geometry = remember(m) { PlasticGeometry(m) }
    val shine = { min(1f, max(0f, 0.35f + (1f - openness()) * 0.3f)) }
    Box(
        modifier
            .size(m.pouchWidth.dp, (m.halfHeight * 2).dp)
            .graphicsLayer { translationY = -(1f - openness()) * (m.halfHeight / 2).dp.toPx() },
    ) {
        PouchShadow(m, openness)
        Box(
            Modifier
                .offset(y = m.halfHeight.dp)
                .size(m.pouchWidth.dp, m.halfHeight.dp)
                .graphicsLayer {
                    val lidAngle = (1f - openness()) * 180f
                    alpha = if (lidAngle > 90f) max(0f, (180f - lidAngle) / 60f - 0.5f) else 1f
                },
        ) {
            PouchPocket(
                geometry,
                style,
                slots.bottomEdges,
                shine = shine,
                stackAlpha = { if (lift() > 0.02f) 0f else 1f },
            ) { face(slots.bottom) }
            Canvas(Modifier.matchParentSize().graphicsLayer { alpha = lean(openness()) }) {
                scale(density, density, Offset.Zero) {
                    drawPath(
                        geometry.sheet,
                        Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.14f), Color.Transparent), 0f, m.halfHeight * 0.9f),
                    )
                }
            }
        }

        Box(
            Modifier
                .size(m.pouchWidth.dp, m.halfHeight.dp)
                .graphicsLayer {
                    rotationX = -(1f - openness()) * 180f
                    transformOrigin = TransformOrigin(0.5f, 1f)
                    cameraDistance = m.pouchWidth.dp.toPx() / perspective / pointsPerInch
                },
        ) {
            Box(
                Modifier
                    .matchParentSize()
                    .graphicsLayer {
                        alpha = if ((1f - openness()) * 180f > 90f) 1f else 0f
                        scaleY = -1f
                    },
            ) {
                PouchExterior(geometry, style, shine = { 1f - shine() }) { cover() }
            }
            Box(
                Modifier
                    .matchParentSize()
                    .graphicsLayer {
                        alpha = if ((1f - openness()) * 180f > 90f) 0f else 1f
                        rotationZ = 180f
                    },
            ) {
                PouchPocket(
                    geometry,
                    style,
                    slots.topEdges,
                    shine = { 1f - shine() },
                    stackAlpha = { 1f },
                ) { face(slots.top) }
            }
            Canvas(
                Modifier.matchParentSize().graphicsLayer {
                    rotationZ = 180f
                    alpha = lean(openness())
                },
            ) {
                scale(density, density, Offset.Zero) { drawPath(geometry.sheet, Color.Black.copy(alpha = 0.1f)) }
            }
        }
    }
}

private fun lean(openness: Float): Float = sin((1f - openness) * PI.toFloat()).coerceIn(0f, 1f)

@Composable
private fun PouchShadow(m: PouchMetrics, openness: () -> Float) {
    val flat = { (2f * openness() - 1f).coerceIn(0f, 1f) }
    val corner = m.corner.dp
    ShadowRing(
        RoundedCornerShape(bottomStart = corner, bottomEnd = corner),
        Modifier.offset(y = m.halfHeight.dp).size(m.pouchWidth.dp, m.halfHeight.dp),
        Shadow(radius = 12.dp * ShadowRadiusScale, color = Color.Black, alpha = 0.10f, offset = DpOffset(0.dp, 6.dp)),
    ) { 1f - flat() }
    ShadowRing(
        RoundedCornerShape(corner),
        Modifier.size(m.pouchWidth.dp, (m.halfHeight * 2).dp).graphicsLayer {
            scaleY = 0.5f + 0.5f * sin(flat() * PI.toFloat() / 2f)
            transformOrigin = TransformOrigin(0.5f, 1f)
        },
        Shadow(radius = 8.dp * ShadowRadiusScale, color = Color.Black, alpha = 0.06f, offset = DpOffset(0.dp, 3.dp)),
        flat,
    )
}

@Composable
private fun ShadowRing(shape: RoundedCornerShape, modifier: Modifier, shadow: Shadow, amount: () -> Float) {
    Box(
        modifier
            .graphicsLayer { alpha = amount() }
            .drawWithCache {
                val outline = Path().apply { addOutline(shape.createOutline(size, layoutDirection, this@drawWithCache)) }
                onDrawWithContent {
                    clipPath(outline, ClipOp.Difference) { this@onDrawWithContent.drawContent() }
                }
            }
            .dropShadow(shape, shadow),
    )
}

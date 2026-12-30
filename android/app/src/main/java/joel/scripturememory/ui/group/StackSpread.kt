package joel.scripturememory.ui.group

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos

internal class StackSpread(strips: List<Float>, fullHeight: Float, private val spreadsAll: Boolean) {
    private val extras = strips.dropLast(1).map { (fullHeight - it).coerceAtLeast(0f) }
    private val drift = if (spreadsAll) 0f else extras.sum() / 2
    val tail: Float = drift + shift(extras.size, extras.size.toFloat())

    fun headerOffset(progress: Float): Float = drift * progress

    fun offset(index: Int, progress: Float): Float = drift * progress + shift(index, progress * extras.size)

    private fun shift(index: Int, focus: Float): Float {
        var total = 0f
        for (i in 0 until index) {
            val distance = abs(i - focus)
            total += extras[i] * when {
                spreadsAll -> 1f
                distance < REACH -> (1 + cos(PI.toFloat() * distance / REACH)) / 2
                else -> 0f
            }
        }
        return total
    }

    private companion object {
        const val REACH = 2f
    }
}

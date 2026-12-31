package joel.scripturememory.model

import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

object StudyWindow {
    const val shortHeight = 320f
    const val largestGrowth = 2f
    const val accessibilityGrowth = 1.5f

    fun dropsTitle(height: Float, topInset: Float): Boolean = height + topInset < shortHeight

    fun pannedHeight(normal: Float, growth: Float): Float = grownHeight(normal, growth, 2 * normal)

    fun pans(normal: Float, growth: Float, room: Float, isShort: Boolean): Boolean =
        (isShort && room < normal) || (growth >= accessibilityGrowth && room < pannedHeight(normal, growth))

    fun grownHeight(normal: Float, growth: Float, room: Float): Float =
        min(normal * max(1f, growth * growth), room)

    fun printScale(height: Float, normal: Float, growth: Float): Float =
        if (growth <= 1f || normal <= 0f) 1f else min(growth, max(1f, sqrt(height / normal)))

    fun pan(lineTop: Float, lineBottom: Float, cardHeight: Float, room: Float): Float {
        val wanted = min(2 * lineBottom - lineTop - room, lineTop)
        return min(max(0f, max(wanted, lineBottom - room)), max(0f, cardHeight - room))
    }
}

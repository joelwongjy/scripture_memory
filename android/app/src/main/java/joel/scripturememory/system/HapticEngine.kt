package joel.scripturememory.system

import android.content.Context
import android.os.Build
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

data class Beat(
    val timeMillis: Int,
    val intensity: Float,
    val sharpness: Float,
)

object HapticEngine {
    val packOpen = listOf(
        Beat(0, 0.25f, 0.5f),
        Beat(300, 0.7f, 0.3f),
        Beat(340, 0.2f, 0.3f),
        Beat(600, 0.55f, 0.75f),
        Beat(660, 0.42f, 0.8f),
        Beat(720, 0.3f, 0.85f),
    )

    val packClose = listOf(
        Beat(0, 0.3f, 0.85f),
        Beat(60, 0.42f, 0.8f),
        Beat(120, 0.55f, 0.75f),
        Beat(220, 0.2f, 0.3f),
        Beat(660, 0.85f, 0.3f),
    )

    private var vibrator: Vibrator? = null
    private var lastPlayed = 0L
    private val supportedEffects = mutableMapOf<Int, Boolean>()

    fun start(context: Context) {
        supportedEffects.clear()
        vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Vibrator::class.java)
        }
    }

    private fun predefined(effect: Int) {
        lastPlayed = SystemClock.uptimeMillis()
        val v = vibrator ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        val supported = supportedEffects.getOrPut(effect) {
            v.hasVibrator() && (v.areAllEffectsSupported(effect) == Vibrator.VIBRATION_EFFECT_SUPPORT_YES || hasPrimitives(v))
        }
        if (supported) v.vibrate(VibrationEffect.createPredefined(effect))
    }

    private fun hasPrimitives(v: Vibrator): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            v.areAllPrimitivesSupported(
                VibrationEffect.Composition.PRIMITIVE_CLICK,
                VibrationEffect.Composition.PRIMITIVE_LOW_TICK,
            )

    fun light() = predefined(EFFECT_TICK)
    fun soft() = predefined(EFFECT_TICK)
    fun medium() = predefined(EFFECT_CLICK)
    fun success() = predefined(EFFECT_DOUBLE_CLICK)
    fun error() = predefined(EFFECT_HEAVY_CLICK)

    fun closed() {
        if (SystemClock.uptimeMillis() - lastPlayed > 400) light()
    }

    fun play(beats: List<Beat>) {
        stop()
        lastPlayed = SystemClock.uptimeMillis() + (beats.lastOrNull()?.timeMillis ?: 0)
        val v = vibrator ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || !v.hasVibrator() || !hasPrimitives(v)) return
        val composition = VibrationEffect.startComposition()
        var previous = 0
        for (beat in beats) {
            val primitive = if (beat.sharpness >= 0.6f) {
                VibrationEffect.Composition.PRIMITIVE_CLICK
            } else {
                VibrationEffect.Composition.PRIMITIVE_LOW_TICK
            }
            composition.addPrimitive(primitive, beat.intensity, beat.timeMillis - previous)
            previous = beat.timeMillis
        }
        v.vibrate(composition.compose())
    }

    fun stop() {
        vibrator?.cancel()
    }

    private const val EFFECT_CLICK = 0
    private const val EFFECT_DOUBLE_CLICK = 1
    private const val EFFECT_TICK = 2
    private const val EFFECT_HEAVY_CLICK = 5
}

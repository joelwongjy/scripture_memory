package joel.scripturememory.system

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import androidx.annotation.DrawableRes
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import joel.scripturememory.R
import joel.scripturememory.model.AnalyticsEvent
import joel.scripturememory.model.AppDefaults
import joel.scripturememory.model.LearningStore

enum class AppIconOption(
    val id: String,
    val aliasClassName: String,
    val packName: String?,
    @DrawableRes val previewRes: Int,
) {
    Default("default", "joel.scripturememory.MainActivityAliasDefault", null, R.drawable.icon_preview_default),
    PouchDark("pouch_dark", "joel.scripturememory.MainActivityAliasPouchDark", null, R.drawable.icon_preview_pouch_dark),
    PouchLight("pouch_light", "joel.scripturememory.MainActivityAliasPouchLight", null, R.drawable.icon_preview_pouch_light),
    FiveAssurances("five_assurances", "joel.scripturememory.MainActivityAliasFiveAssurances", "5 Assurances", R.drawable.icon_preview_five_assurances),
    Tms60("tms_60", "joel.scripturememory.MainActivityAliasTms60", "TMS 60", R.drawable.icon_preview_tms_60),
    Dep1("dep_1", "joel.scripturememory.MainActivityAliasDep1", "DEP 1: Assurance of Salvation", R.drawable.icon_preview_dep_1),
    Dep2("dep_2", "joel.scripturememory.MainActivityAliasDep2", "DEP 2: Quiet Time", R.drawable.icon_preview_dep_2),
    Dep3("dep_3", "joel.scripturememory.MainActivityAliasDep3", "DEP 3: The Word", R.drawable.icon_preview_dep_3),
    Dep4("dep_4", "joel.scripturememory.MainActivityAliasDep4", "DEP 4: Prayer", R.drawable.icon_preview_dep_4),
    Dep5("dep_5", "joel.scripturememory.MainActivityAliasDep5", "DEP 5: Fellowship", R.drawable.icon_preview_dep_5),
    Dep6("dep_6", "joel.scripturememory.MainActivityAliasDep6", "DEP 6: Witnessing", R.drawable.icon_preview_dep_6),
    Dep7("dep_7", "joel.scripturememory.MainActivityAliasDep7", "DEP 7: The Lordship of Christ", R.drawable.icon_preview_dep_7),
    Dep8("dep_8", "joel.scripturememory.MainActivityAliasDep8", "DEP 8: World Vision", R.drawable.icon_preview_dep_8),
    Tms180S1("tms_180_s1", "joel.scripturememory.MainActivityAliasTms180S1", "TMS 180 · Getting to Know God", R.drawable.icon_preview_tms_180_s1),
    Tms180S2("tms_180_s2", "joel.scripturememory.MainActivityAliasTms180S2", "TMS 180 · Growing in Love", R.drawable.icon_preview_tms_180_s2),
    Tms180S3("tms_180_s3", "joel.scripturememory.MainActivityAliasTms180S3", "TMS 180 · Growing in Faith", R.drawable.icon_preview_tms_180_s3),
    Tms180S4("tms_180_s4", "joel.scripturememory.MainActivityAliasTms180S4", "TMS 180 · Walking in Victory", R.drawable.icon_preview_tms_180_s4),
    Tms180S5("tms_180_s5", "joel.scripturememory.MainActivityAliasTms180S5", "TMS 180 · Sharing Christ with Others", R.drawable.icon_preview_tms_180_s5);

    val displayName: String
        get() = when (this) {
            Default -> "Default"
            PouchDark -> "Obsidian"
            PouchLight -> "White"
            else -> packName ?: "Default"
        }

    val shortLabel: String
        get() = when (this) {
            Default -> "Default"
            PouchDark -> "Obsidian"
            PouchLight -> "White"
            Tms180S1 -> "TMS 180 S1"
            Tms180S2 -> "TMS 180 S2"
            Tms180S3 -> "TMS 180 S3"
            Tms180S4 -> "TMS 180 S4"
            Tms180S5 -> "TMS 180 S5"
            else -> {
                val p = packName
                if (p != null && p.startsWith("DEP ") && ':' in p) p.substringBefore(':') else displayName
            }
        }

    companion object {
        val pouchOptions = listOf(Default, PouchDark, PouchLight)
        val coreOptions = listOf(FiveAssurances, Tms60)
        val depOptions = listOf(Dep1, Dep2, Dep3, Dep4, Dep5, Dep6, Dep7, Dep8)
        val tms180Options = listOf(Tms180S1, Tms180S2, Tms180S3, Tms180S4, Tms180S5)

        fun forPackName(packName: String?): AppIconOption {
            if (packName.isNullOrEmpty()) return Default
            return entries.firstOrNull { it.packName == packName } ?: Default
        }

        fun byId(id: String?): AppIconOption = entries.firstOrNull { it.id == id } ?: Default
    }
}

object AppIconManager {

    private const val selectionKey = "appIcon.selection"
    private const val matchCurrentPackKey = "appIcon.matchCurrentPack"
    const val noticeKey = "appIcon.homeNoticeSeen.v1"

    private var appContext: Context? = null

    var activeIcon: AppIconOption by mutableStateOf(AppIconOption.Default)
        private set

    var matchCurrentPack: Boolean by mutableStateOf(false)
        private set

    val settingsSummary: String
        get() = if (matchCurrentPack) "Current Pack" else activeIcon.shortLabel

    fun configure(context: Context) {
        appContext = context.applicationContext
        val defaults = AppDefaults.standard
        matchCurrentPack = defaults.getBool(matchCurrentPackKey) ?: false
        activeIcon = readActiveFromPackageManager(context.applicationContext)
            ?: AppIconOption.byId(defaults.getString(selectionKey))
        if (matchCurrentPack) {
            syncWithCurrentPack()
        }
    }

    fun select(option: AppIconOption) {
        val defaults = AppDefaults.standard
        defaults.putBool(noticeKey, true)
        if (matchCurrentPack) {
            matchCurrentPack = false
            defaults.putBool(matchCurrentPackKey, false)
        }
        defaults.putString(selectionKey, option.id)
        apply(option)
        Analytics.log(AnalyticsEvent.SettingChanged("appIcon", option.id))
    }

    fun updateMatchCurrentPack(enabled: Boolean) {
        if (enabled == matchCurrentPack) return
        AppDefaults.standard.putBool(noticeKey, true)
        matchCurrentPack = enabled
        AppDefaults.standard.putBool(matchCurrentPackKey, enabled)
        Analytics.log(AnalyticsEvent.SettingChanged("appIconMatchPack", enabled.toString()))
        if (enabled) {
            syncWithCurrentPack()
        }
    }

    fun syncWithCurrentPack() {
        val ctx = appContext ?: return
        if (!matchCurrentPack) return
        val target = AppIconOption.forPackName(LearningStore.shared.currentVerse?.packName)
        apply(target, ctx)
    }

    private fun apply(target: AppIconOption, context: Context? = appContext) {
        val ctx = context ?: return
        val current = readActiveFromPackageManager(ctx)
        if (current == target) {
            activeIcon = target
            return
        }
        val pm = ctx.packageManager
        val pkg = ctx.packageName
        // Enable the new alias first so the launcher never sees zero active entries.
        pm.setComponentEnabledSetting(
            ComponentName(pkg, target.aliasClassName),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP,
        )
        for (option in AppIconOption.entries) {
            if (option == target) continue
            pm.setComponentEnabledSetting(
                ComponentName(pkg, option.aliasClassName),
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
        activeIcon = target
    }

    private fun readActiveFromPackageManager(context: Context): AppIconOption? {
        val pm = context.packageManager
        val pkg = context.packageName
        for (option in AppIconOption.entries) {
            val state = pm.getComponentEnabledSetting(ComponentName(pkg, option.aliasClassName))
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) return option
            if (state == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT && option == AppIconOption.Default) {
                return option
            }
        }
        return null
    }
}

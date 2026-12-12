package com.taskmitra.application.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build

data class WidgetPalette(
    val isDark: Boolean,
    val background: Int,
    val card: Int,
    val secondary: Int,
    val foreground: Int,
    val mutedForeground: Int,
    val border: Int,
    val primary: Int,
    val onPrimary: Int,
    val destructive: Int,
    val success: Int,
    val warning: Int,
    val info: Int
) {
    fun priorityColor(priority: Int): Int = when (priority) {
        4 -> destructive
        3 -> warning
        2 -> info
        1 -> mutedForeground
        else -> border
    }
}

/**
 * Resolves Wrapup design tokens (matching design-system/mobile/tokens.json)
 * plus optional Material You dynamic colors on Android 12+.
 */
object WidgetThemeTokens {

    private const val FLUTTER_PREFS = "FlutterSharedPreferences"

    fun resolve(context: Context, config: WidgetConfig? = null): WidgetPalette {
        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        // Flutter SharedPreferences stores ints as Long in Android SharedPreferences
        val appThemeIdx = readIntCompat(prefs, "flutter.theme_mode", 0)
        val appAccent = prefs.getString("flutter.accent_v2", "pink") ?: "pink"

        val systemDark = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

        val themeChoice = config?.themeChoice ?: WidgetThemeChoice.APP_DEFAULT
        val isDark = when (themeChoice) {
            WidgetThemeChoice.LIGHT -> false
            WidgetThemeChoice.DARK -> true
            WidgetThemeChoice.MATERIAL_YOU -> systemDark
            WidgetThemeChoice.APP_DEFAULT -> when (appThemeIdx) {
                1 -> false // ThemeMode.light
                2 -> true  // ThemeMode.dark
                else -> systemDark // ThemeMode.system
            }
        }

        val opacityPct = (config?.backgroundOpacity ?: 95).coerceIn(20, 100)
        val alpha = (opacityPct * 255) / 100

        if (themeChoice == WidgetThemeChoice.MATERIAL_YOU && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val bgBase = context.getColor(
                if (isDark) android.R.color.system_neutral1_900 else android.R.color.system_neutral1_50
            )
            val cardBase = context.getColor(
                if (isDark) android.R.color.system_neutral1_800 else android.R.color.system_neutral1_100
            )
            val primary = context.getColor(
                if (isDark) android.R.color.system_accent1_200 else android.R.color.system_accent1_600
            )
            val onPrimary = context.getColor(
                if (isDark) android.R.color.system_accent1_900 else android.R.color.system_neutral1_0
            )
            val fg = context.getColor(
                if (isDark) android.R.color.system_neutral1_50 else android.R.color.system_neutral1_900
            )
            val mutedFg = context.getColor(
                if (isDark) android.R.color.system_neutral2_300 else android.R.color.system_neutral2_600
            )
            val border = context.getColor(
                if (isDark) android.R.color.system_neutral2_700 else android.R.color.system_neutral2_200
            )
            return WidgetPalette(
                isDark = isDark,
                background = withAlpha(bgBase, alpha),
                card = cardBase,
                secondary = cardBase,
                foreground = fg,
                mutedForeground = mutedFg,
                border = border,
                primary = primary,
                onPrimary = onPrimary,
                destructive = Color.parseColor(if (isDark) "#DF4949" else "#CA2121"),
                success = Color.parseColor(if (isDark) "#5EC997" else "#218355"),
                warning = Color.parseColor(if (isDark) "#F5B547" else "#AE6C09"),
                info = Color.parseColor(if (isDark) "#63C4EE" else "#107FB2")
            )
        }

        val (primary, onPrimary) = resolveAccent(appAccent, isDark)

        return if (isDark) {
            WidgetPalette(
                isDark = true,
                background = withAlpha(Color.parseColor("#1E1C1A"), alpha),
                card = Color.parseColor("#272321"),
                secondary = Color.parseColor("#2B2826"),
                foreground = Color.parseColor("#F7F5F3"),
                mutedForeground = Color.parseColor("#BFB8B0"),
                border = Color.parseColor("#363230"),
                primary = primary,
                onPrimary = onPrimary,
                destructive = Color.parseColor("#DF4949"),
                success = Color.parseColor("#5EC997"),
                warning = Color.parseColor("#F5B547"),
                info = Color.parseColor("#63C4EE")
            )
        } else {
            WidgetPalette(
                isDark = false,
                background = withAlpha(Color.parseColor("#F5F3EF"), alpha),
                card = Color.parseColor("#ECE9E4"),
                secondary = Color.parseColor("#E1DCD6"),
                foreground = Color.parseColor("#231E1A"),
                mutedForeground = Color.parseColor("#5F554E"),
                border = Color.parseColor("#D2CCC6"),
                primary = primary,
                onPrimary = onPrimary,
                destructive = Color.parseColor("#CA2121"),
                success = Color.parseColor("#218355"),
                warning = Color.parseColor("#AE6C09"),
                info = Color.parseColor("#107FB2")
            )
        }
    }

    fun resolveAccent(accentName: String, isDark: Boolean): Pair<Int, Int> {
        return when (accentName.lowercase()) {
            "violet" -> if (isDark) {
                Color.parseColor("#AF88F2") to Color.parseColor("#1B122B")
            } else {
                Color.parseColor("#6425D0") to Color.parseColor("#FFFFFF")
            }
            "skyblue" -> if (isDark) {
                Color.parseColor("#63C4EE") to Color.parseColor("#0F1D24")
            } else {
                Color.parseColor("#107FB2") to Color.parseColor("#FFFFFF")
            }
            "yellow" -> if (isDark) {
                Color.parseColor("#F5C147") to Color.parseColor("#261E0D")
            } else {
                Color.parseColor("#B8780A") to Color.parseColor("#241D0F")
            }
            "monochrome" -> if (isDark) {
                Color.parseColor("#E9E6E2") to Color.parseColor("#1C1917")
            } else {
                Color.parseColor("#2C2826") to Color.parseColor("#FFFFFF")
            }
            else -> if (isDark) { // pink default
                Color.parseColor("#F26989") to Color.parseColor("#320B14")
            } else {
                Color.parseColor("#CA2148") to Color.parseColor("#FFFFFF")
            }
        }
    }

    fun withAlpha(color: Int, alpha: Int): Int {
        return (color and 0x00FFFFFF) or ((alpha.coerceIn(0, 255)) shl 24)
    }

    private fun readIntCompat(
        prefs: android.content.SharedPreferences,
        key: String,
        defaultValue: Int
    ): Int {
        return try {
            prefs.getLong(key, defaultValue.toLong()).toInt()
        } catch (_: ClassCastException) {
            try {
                prefs.getInt(key, defaultValue)
            } catch (_: Exception) {
                defaultValue
            }
        }
    }
}

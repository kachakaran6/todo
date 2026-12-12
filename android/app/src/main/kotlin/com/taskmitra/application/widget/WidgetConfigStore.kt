package com.taskmitra.application.widget

import android.content.Context

object WidgetConfigStore {
    private const val PREFS = "taskmitra_widget_config"

    fun load(context: Context, appWidgetId: Int): WidgetConfig {
        val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val themeOrd = p.getInt("theme_$appWidgetId", WidgetThemeChoice.APP_DEFAULT.ordinal)
        val opacity = p.getInt("opacity_$appWidgetId", 95)
        val densityOrd = p.getInt("density_$appWidgetId", WidgetDensity.COMFORTABLE.ordinal)
        val showCompleted = p.getBoolean("show_completed_$appWidgetId", false)
        val projectId = p.getString("project_$appWidgetId", null)
        return WidgetConfig(
            appWidgetId = appWidgetId,
            themeChoice = WidgetThemeChoice.entries.getOrElse(themeOrd) { WidgetThemeChoice.APP_DEFAULT },
            backgroundOpacity = opacity,
            density = WidgetDensity.entries.getOrElse(densityOrd) { WidgetDensity.COMFORTABLE },
            showCompleted = showCompleted,
            projectId = projectId
        )
    }

    fun save(context: Context, config: WidgetConfig) {
        val id = config.appWidgetId
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putInt("theme_$id", config.themeChoice.ordinal)
            .putInt("opacity_$id", config.backgroundOpacity)
            .putInt("density_$id", config.density.ordinal)
            .putBoolean("show_completed_$id", config.showCompleted)
            .apply {
                if (config.projectId != null) putString("project_$id", config.projectId)
                else remove("project_$id")
            }
            .apply()
    }

    fun delete(context: Context, appWidgetId: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .remove("theme_$appWidgetId")
            .remove("opacity_$appWidgetId")
            .remove("density_$appWidgetId")
            .remove("show_completed_$appWidgetId")
            .remove("project_$appWidgetId")
            .remove("edit_mode_$appWidgetId")
            .apply()
    }

    fun isEditMode(context: Context, appWidgetId: Int): Boolean {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean("edit_mode_$appWidgetId", false)
    }

    fun toggleEditMode(context: Context, appWidgetId: Int): Boolean {
        val next = !isEditMode(context, appWidgetId)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putBoolean("edit_mode_$appWidgetId", next)
            .apply()
        return next
    }
}

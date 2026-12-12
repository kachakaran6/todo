package com.taskmitra.application.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.CheckBox
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.Spinner
import android.widget.TextView
import androidx.activity.ComponentActivity
import com.taskmitra.application.R

class WidgetConfigActivity : ComponentActivity() {

    private var appWidgetId: Int = AppWidgetManager.INVALID_APPWIDGET_ID
    private var projects: List<WidgetProject> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(Activity.RESULT_CANCELED)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        setContentView(R.layout.activity_widget_config)

        val palette = WidgetThemeTokens.resolve(this)
        val root = findViewById<ScrollView>(R.id.config_root)
        root.setBackgroundColor(palette.background or (0xFF shl 24))

        val titleView = findViewById<TextView>(R.id.config_title)
        titleView.setTextColor(palette.foreground)

        val manager = AppWidgetManager.getInstance(this)
        val info = manager.getAppWidgetInfo(appWidgetId)
        val isProjectWidget = info?.provider?.className?.contains("ProjectListWidgetProvider") == true

        val existing = WidgetConfigStore.load(this, appWidgetId)

        val projectSection = findViewById<LinearLayout>(R.id.config_project_section)
        val projectSpinner = findViewById<Spinner>(R.id.config_project_spinner)
        if (isProjectWidget) {
            projectSection.visibility = View.VISIBLE
            findViewById<TextView>(R.id.config_project_label).setTextColor(palette.foreground)
            projects = WidgetDbHelper.forContext(this).getProjects()
            val names = if (projects.isEmpty()) {
                listOf("No projects yet (create one in TaskMitra)")
            } else {
                projects.map { "${it.name} (${it.openCount})" }
            }
            projectSpinner.adapter = ArrayAdapter(this, android.R.layout.simple_spinner_dropdown_item, names)
            val preIdx = projects.indexOfFirst { it.id == existing.projectId }
            if (preIdx >= 0) projectSpinner.setSelection(preIdx)
        }

        val themeGroup = findViewById<RadioGroup>(R.id.config_theme_group)
        val materialYouBtn = findViewById<RadioButton>(R.id.theme_material_you)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            materialYouBtn.visibility = View.GONE
        }
        when (existing.themeChoice) {
            WidgetThemeChoice.LIGHT -> themeGroup.check(R.id.theme_light)
            WidgetThemeChoice.DARK -> themeGroup.check(R.id.theme_dark)
            WidgetThemeChoice.MATERIAL_YOU -> themeGroup.check(R.id.theme_material_you)
            WidgetThemeChoice.APP_DEFAULT -> themeGroup.check(R.id.theme_app_default)
        }

        val opacityLabel = findViewById<TextView>(R.id.config_opacity_label)
        val opacitySeek = findViewById<SeekBar>(R.id.config_opacity_seek)
        opacityLabel.setTextColor(palette.foreground)
        val initialOpacity = existing.backgroundOpacity.coerceIn(20, 100)
        opacitySeek.progress = initialOpacity - 20
        opacityLabel.text = "Background opacity: $initialOpacity%"
        opacitySeek.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(seekBar: SeekBar?, progress: Int, fromUser: Boolean) {
                opacityLabel.text = "Background opacity: ${progress + 20}%"
            }
            override fun onStartTrackingTouch(seekBar: SeekBar?) {}
            override fun onStopTrackingTouch(seekBar: SeekBar?) {}
        })

        val densityGroup = findViewById<RadioGroup>(R.id.config_density_group)
        densityGroup.check(
            if (existing.density == WidgetDensity.COMPACT) R.id.density_compact else R.id.density_comfortable
        )

        val showCompleted = findViewById<CheckBox>(R.id.config_show_completed)
        showCompleted.isChecked = existing.showCompleted
        showCompleted.setTextColor(palette.foreground)

        listOf(
            R.id.config_theme_label, R.id.config_density_label,
            R.id.theme_app_default, R.id.theme_light, R.id.theme_dark, R.id.theme_material_you,
            R.id.density_comfortable, R.id.density_compact
        ).forEach { id ->
            findViewById<TextView>(id).setTextColor(palette.foreground)
        }

        val saveBtn = findViewById<Button>(R.id.config_save_btn)
        saveBtn.setBackgroundColor(palette.primary)
        saveBtn.setTextColor(palette.onPrimary)
        saveBtn.setOnClickListener {
            val themeChoice = when (themeGroup.checkedRadioButtonId) {
                R.id.theme_light -> WidgetThemeChoice.LIGHT
                R.id.theme_dark -> WidgetThemeChoice.DARK
                R.id.theme_material_you -> WidgetThemeChoice.MATERIAL_YOU
                else -> WidgetThemeChoice.APP_DEFAULT
            }
            val density = if (densityGroup.checkedRadioButtonId == R.id.density_compact) {
                WidgetDensity.COMPACT
            } else {
                WidgetDensity.COMFORTABLE
            }
            val selectedProjectId = if (isProjectWidget && projects.isNotEmpty()) {
                projects.getOrNull(projectSpinner.selectedItemPosition)?.id
            } else {
                existing.projectId
            }

            WidgetConfigStore.save(
                this,
                WidgetConfig(
                    appWidgetId = appWidgetId,
                    themeChoice = themeChoice,
                    backgroundOpacity = opacitySeek.progress + 20,
                    density = density,
                    showCompleted = showCompleted.isChecked,
                    projectId = selectedProjectId
                )
            )
            WidgetSyncBridge.refreshAllWidgets(this)
            val resultValue = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            setResult(Activity.RESULT_OK, resultValue)
            finish()
        }
    }
}

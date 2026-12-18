package com.taskmitra.application.widget

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.speech.RecognizerIntent
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import com.taskmitra.application.R

class QuickAddDialogActivity : ComponentActivity() {

    companion object {
        const val EXTRA_START_VOICE = "extra_start_voice"
        const val EXTRA_DEFAULT_DUE_TODAY = "extra_default_due_today"
        const val EXTRA_DEFAULT_PROJECT_ID = "extra_default_project_id"
    }

    private lateinit var input: EditText
    private lateinit var chipToday: TextView
    private lateinit var chipTomorrow: TextView
    private lateinit var chipPriority: TextView
    private lateinit var chipProject: TextView
    private lateinit var submitBtn: TextView
    private lateinit var cancelBtn: TextView
    private lateinit var voiceBtn: ImageButton
    private lateinit var card: LinearLayout
    private lateinit var palette: WidgetPalette

    private var dueMode: Int = 0 // 0=none, 1=today, 2=tomorrow
    private var priority: Int = 0 // 0..4
    private var selectedProjectId: String? = null
    private var selectedProjectName: String = "Inbox"

    private val voiceLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { result ->
        if (result.resultCode == Activity.RESULT_OK) {
            val matches = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            val spoken = matches?.firstOrNull()?.trim()
            if (!spoken.isNullOrEmpty()) {
                val existing = input.text.toString().trim()
                val combined = if (existing.isEmpty()) spoken else "$existing $spoken"
                input.setText(combined)
                input.setSelection(combined.length)
            }
        }
        focusKeyboard()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        setContentView(R.layout.activity_quick_add_dialog)

        palette = WidgetThemeTokens.resolve(this)
        val db = WidgetDbHelper.forContext(this)

        if (intent.getBooleanExtra(EXTRA_DEFAULT_DUE_TODAY, false)) {
            dueMode = 1
        }
        val presetProject = intent.getStringExtra(EXTRA_DEFAULT_PROJECT_ID)
        if (!presetProject.isNullOrBlank()) {
            val p = db.getProject(presetProject)
            if (p != null) {
                selectedProjectId = p.id
                selectedProjectName = p.name
            }
        }

        val scrim = findViewById<View>(R.id.quick_add_scrim)
        val basePad = (16 * resources.displayMetrics.density).toInt()
        ViewCompat.setOnApplyWindowInsetsListener(scrim) { v, insets ->
            val bars = insets.getInsets(
                WindowInsetsCompat.Type.ime() or WindowInsetsCompat.Type.systemBars()
            )
            v.setPadding(
                basePad + bars.left,
                basePad + bars.top,
                basePad + bars.right,
                basePad + bars.bottom
            )
            insets
        }
        ViewCompat.requestApplyInsets(scrim)
        card = findViewById(R.id.quick_add_card)
        input = findViewById(R.id.quick_add_input)
        voiceBtn = findViewById(R.id.quick_add_voice_btn)
        chipToday = findViewById(R.id.chip_today)
        chipTomorrow = findViewById(R.id.chip_tomorrow)
        chipPriority = findViewById(R.id.chip_priority)
        chipProject = findViewById(R.id.chip_project)
        cancelBtn = findViewById(R.id.quick_add_cancel)
        submitBtn = findViewById(R.id.quick_add_submit)

        applyTheme()
        refreshChips()

        scrim.setOnClickListener { finish() }
        card.setOnClickListener { /* consume */ }
        cancelBtn.setOnClickListener { finish() }

        chipToday.setOnClickListener {
            dueMode = if (dueMode == 1) 0 else 1
            refreshChips()
        }
        chipTomorrow.setOnClickListener {
            dueMode = if (dueMode == 2) 0 else 2
            refreshChips()
        }
        chipPriority.setOnClickListener {
            priority = (priority + 1) % 5
            refreshChips()
        }
        chipProject.setOnClickListener { showProjectPicker(db) }
        voiceBtn.setOnClickListener { launchVoiceInput() }
        submitBtn.setOnClickListener { submitTask(db) }

        input.setOnEditorActionListener { _, actionId, _ ->
            if (actionId == EditorInfo.IME_ACTION_DONE) {
                submitTask(db)
                true
            } else {
                false
            }
        }

        if (intent.getBooleanExtra(EXTRA_START_VOICE, false)) {
            launchVoiceInput()
        } else {
            focusKeyboard()
        }
    }

    private fun applyTheme() {
        val cardBg = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = resources.displayMetrics.density * 20f
            setColor(palette.card or (0xFF shl 24))
            setStroke((resources.displayMetrics.density * 1f).toInt().coerceAtLeast(1), palette.border)
        }
        card.background = cardBg

        input.setTextColor(palette.foreground)
        input.setHintTextColor(palette.mutedForeground)
        voiceBtn.setColorFilter(palette.primary)
        cancelBtn.setTextColor(palette.mutedForeground)

        val submitBg = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = resources.displayMetrics.density * 999f
            setColor(palette.primary)
        }
        submitBtn.background = submitBg
        submitBtn.setTextColor(palette.onPrimary)
    }

    private fun refreshChips() {
        styleChip(chipToday, active = dueMode == 1, activeColor = palette.primary)
        styleChip(chipTomorrow, active = dueMode == 2, activeColor = palette.primary)

        val priorityLabel = when (priority) {
            4 -> "P1 Urgent"
            3 -> "P2 High"
            2 -> "P3 Med"
            1 -> "P4 Low"
            else -> "Priority"
        }
        chipPriority.text = priorityLabel
        val pColor = if (priority > 0) palette.priorityColor(priority) else palette.primary
        styleChip(chipPriority, active = priority > 0, activeColor = pColor)

        chipProject.text = selectedProjectName
        styleChip(chipProject, active = selectedProjectId != null, activeColor = palette.primary)
    }

    private fun styleChip(view: TextView, active: Boolean, activeColor: Int) {
        val bg = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = resources.displayMetrics.density * 999f
            if (active) {
                setColor(WidgetThemeTokens.withAlpha(activeColor, 42))
                setStroke((resources.displayMetrics.density * 1f).toInt().coerceAtLeast(1), activeColor)
            } else {
                setColor(palette.secondary)
                setStroke((resources.displayMetrics.density * 1f).toInt().coerceAtLeast(1), palette.border)
            }
        }
        view.background = bg
        view.setTextColor(if (active) activeColor else palette.foreground)
    }

    private fun showProjectPicker(db: WidgetDbHelper) {
        val projects = db.getProjects()
        val labels = mutableListOf("Inbox")
        val ids = mutableListOf<String?>(null)
        for (p in projects) {
            labels.add(p.name)
            ids.add(p.id)
        }
        AlertDialog.Builder(this)
            .setTitle("Select project")
            .setItems(labels.toTypedArray()) { _, which ->
                selectedProjectId = ids[which]
                selectedProjectName = labels[which]
                refreshChips()
            }
            .show()
    }

    private fun launchVoiceInput() {
        val speechIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak your task")
        }
        if (speechIntent.resolveActivity(packageManager) != null) {
            voiceLauncher.launch(speechIntent)
        } else {
            Toast.makeText(this, "Voice input unavailable on this device", Toast.LENGTH_SHORT).show()
            focusKeyboard()
        }
    }

    private fun focusKeyboard() {
        input.requestFocus()
        input.postDelayed({
            val imm = getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager
            imm?.showSoftInput(input, InputMethodManager.SHOW_IMPLICIT)
        }, 120)
    }

    private fun submitTask(db: WidgetDbHelper) {
        val title = input.text.toString().trim()
        if (title.isEmpty()) {
            Toast.makeText(this, "Enter a task title", Toast.LENGTH_SHORT).show()
            return
        }
        val dueEpoch = when (dueMode) {
            1 -> db.startOfDayEpochSec()
            2 -> db.tomorrowStartEpochSec()
            else -> null
        }
        val createdId = db.insertTask(
            title = title,
            dueDateEpochSec = dueEpoch,
            priority = priority,
            projectId = selectedProjectId
        )
        if (createdId != null) {
            WidgetSyncBridge.refreshAllWidgets(this)
            WidgetSyncBridge.notifyFlutterDataChanged("widget_quick_add")
            Toast.makeText(this, "Task added", Toast.LENGTH_SHORT).show()
            finish()
        } else {
            Toast.makeText(this, "Could not save task", Toast.LENGTH_SHORT).show()
        }
    }
}

package com.dannstone.notelink

import android.app.Activity
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

/**
 * Small dialog opened by the widget's + button: one line of text, over the home
 * screen, without opening the app.
 */
class QuickAddActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val data = WidgetData(this)

        fun rounded(color: Int, radius: Int) = GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius).toFloat()
        }

        val title = TextView(this).apply {
            text = data.add
            textSize = 17f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(data.textColor)
        }
        val field = EditText(this).apply {
            id = R.id.quick_add_field
            hint = data.hint
            textSize = 17f
            typeface = Typeface.MONOSPACE
            setTextColor(data.textColor)
            setHintTextColor(data.secondary)
            background = rounded(data.field, 12)
            setPadding(dp(14), dp(13), dp(14), dp(13))
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            setSingleLine()
            imeOptions = EditorInfo.IME_ACTION_DONE
            setOnEditorActionListener { _, _, _ ->
                submit(this, data)
                true
            }
        }
        val target = TextView(this).apply {
            text = data.target
            textSize = 12.5f
            setTextColor(data.secondary)
        }

        fun button(label: String, textColor: Int, color: Int?, onClick: () -> Unit) = Button(this).apply {
            text = label
            isAllCaps = false
            textSize = 15f
            stateListAnimator = null
            setTextColor(textColor)
            background = color?.let { rounded(it, 12) }
            setPadding(dp(18), 0, dp(18), 0)
            minHeight = dp(46)
            setOnClickListener { onClick() }
        }

        val buttons = LinearLayout(this).apply {
            gravity = Gravity.END
            addView(button(data.cancel, data.secondary, null) { finishAndRemoveTask() })
            addView(button(data.save, data.onAccent, data.accent) { submit(field, data) })
        }
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = rounded(data.bg, 22)
            setPadding(dp(20), dp(18), dp(20), dp(14))
            isClickable = true
            addView(title)
            addView(field, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(12) })
            if (data.target.isNotEmpty()) {
                addView(target, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(8) })
            }
            addView(buttons, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(12) })
        }
        val root = FrameLayout(this).apply {
            setPadding(dp(12), dp(12), dp(12), dp(12))
            setOnClickListener { finishAndRemoveTask() }
            addView(card, FrameLayout.LayoutParams(minOf(resources.displayMetrics.widthPixels - dp(24), dp(460)), WRAP_CONTENT, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL))
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // Stay above the keyboard and the navigation bar.
            window.setDecorFitsSystemWindows(false)
            root.setOnApplyWindowInsetsListener { view, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.ime())
                view.setPadding(dp(12), bars.top + dp(12), dp(12), bars.bottom + dp(12))
                insets
            }
        }
        setContentView(root)
        field.requestFocus()
    }

    private fun submit(field: EditText, data: WidgetData) {
        val text = field.text.toString().trim()
        if (text.isEmpty() || isFinishing) return
        data.addToInbox(text)
        WidgetChannel.inboxChanged(this)
        Toast.makeText(applicationContext, data.saved, Toast.LENGTH_SHORT).show()
        finishAndRemoveTask()
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()
}

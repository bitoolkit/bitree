package dev.so1ve.bitree

import android.app.Activity
import android.os.Bundle

/**
 * Trampoline activity for launcher shortcuts (dynamic & pinned).
 *
 * Android's ShortcutManager strips Intent flags and launchers often resume an
 * existing task without delivering onNewIntent when a shortcut targets
 * MainActivity directly. Launching this no-history activity ensures every tap
 * runs onCreate and forwards an explicit intent with CLEAR_TOP | SINGLE_TOP to
 * MainActivity.
 */
class CampusCardShortcutActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(CampusCardShortcuts.launchIntent(this))
        finish()
    }
}

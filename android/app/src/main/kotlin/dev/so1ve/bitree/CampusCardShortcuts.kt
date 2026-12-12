package dev.so1ve.bitree

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat

object CampusCardShortcuts {
    const val ACTION_OPEN_CAMPUS_CARD = "dev.so1ve.bitree.action.OPEN_CAMPUS_CARD"
    const val SHORTCUT_ID = "campus_card_pay"

    fun launchIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_CAMPUS_CARD
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        }

    fun shortcutIntent(context: Context): Intent =
        Intent(context, CampusCardShortcutActivity::class.java).apply {
            action = ACTION_OPEN_CAMPUS_CARD
        }

    fun shortcutInfo(context: Context): ShortcutInfoCompat =
        ShortcutInfoCompat.Builder(context, SHORTCUT_ID)
            .setShortLabel(context.getString(R.string.campus_card_shortcut_short))
            .setLongLabel(context.getString(R.string.campus_card_shortcut_long))
            .setIcon(IconCompat.createWithResource(context, R.drawable.ic_shortcut_campus_card))
            .setIntent(shortcutIntent(context))
            .build()

    fun syncDynamicShortcuts(context: Context) {
        val shortcuts = listOf(shortcutInfo(context))
        ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts)
        // Also refresh any existing pinned home screen shortcuts with the latest label & trampoline intent.
        ShortcutManagerCompat.updateShortcuts(context, shortcuts)
    }

    fun isPinSupported(context: Context): Boolean =
        ShortcutManagerCompat.isRequestPinShortcutSupported(context)

    fun requestPin(context: Context): Boolean {
        if (!isPinSupported(context)) return false
        return ShortcutManagerCompat.requestPinShortcut(context, shortcutInfo(context), null)
    }

    fun canRequestAddTile(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU

    fun requestAddTile(context: Context, onResult: (String) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            onResult("unsupported")
            return
        }
        val statusBar = context.getSystemService(StatusBarManager::class.java)
        if (statusBar == null) {
            onResult("failed")
            return
        }
        statusBar.requestAddTileService(
            ComponentName(context, CampusCardTileService::class.java),
            context.getString(R.string.campus_card_tile_label),
            Icon.createWithResource(context, R.drawable.ic_qs_campus_card),
            context.mainExecutor,
        ) { resultCode ->
            val status = when (resultCode) {
                StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "added"
                StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "alreadyAdded"
                StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> "dismissed"
                else -> "failed"
            }
            onResult(status)
        }
    }
}

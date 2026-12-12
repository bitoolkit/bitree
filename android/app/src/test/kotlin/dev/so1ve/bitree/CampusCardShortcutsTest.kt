package dev.so1ve.bitree

import android.content.Context
import android.content.Intent
import androidx.core.content.pm.ShortcutManagerCompat
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class CampusCardShortcutsTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()

    @Test
    fun launchIntentTargetsMainActivityWithCampusCardAction() {
        val intent = CampusCardShortcuts.launchIntent(context)

        assertEquals(CampusCardShortcuts.ACTION_OPEN_CAMPUS_CARD, intent.action)
        assertEquals(MainActivity::class.java.name, intent.component?.className)
        assertTrue((intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK) != 0)
        assertTrue((intent.flags and Intent.FLAG_ACTIVITY_CLEAR_TOP) != 0)
        assertTrue((intent.flags and Intent.FLAG_ACTIVITY_SINGLE_TOP) != 0)
    }

    @Test
    fun syncDynamicShortcutsPublishesTrampolineShortcut() {
        CampusCardShortcuts.syncDynamicShortcuts(context)

        val shortcuts = ShortcutManagerCompat.getDynamicShortcuts(context)
        assertEquals(1, shortcuts.size)
        val shortcut = shortcuts.single()
        assertEquals(CampusCardShortcuts.SHORTCUT_ID, shortcut.id)
        assertEquals(
            context.getString(R.string.campus_card_shortcut_short),
            shortcut.shortLabel.toString(),
        )
        assertEquals(
            CampusCardShortcutActivity::class.java.name,
            shortcut.intent.component?.className,
        )
        assertEquals(
            CampusCardShortcuts.ACTION_OPEN_CAMPUS_CARD,
            shortcut.intent.action,
        )
    }

    @Test
    fun trampolineActivityForwardsToMainActivityAndFinishesImmediately() {
        val controller = Robolectric.buildActivity(
            CampusCardShortcutActivity::class.java,
            CampusCardShortcuts.shortcutIntent(context),
        ).create()
        val activity = controller.get()

        assertTrue(activity.isFinishing)
        val forwarded = shadowOf(activity).nextStartedActivity
        assertEquals(MainActivity::class.java.name, forwarded.component?.className)
        assertEquals(CampusCardShortcuts.ACTION_OPEN_CAMPUS_CARD, forwarded.action)
        assertTrue((forwarded.flags and Intent.FLAG_ACTIVITY_CLEAR_TOP) != 0)
        assertTrue((forwarded.flags and Intent.FLAG_ACTIVITY_SINGLE_TOP) != 0)
    }
}

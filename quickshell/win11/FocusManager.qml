import QtQuick
import Quickshell

Scope {
    id: focusMgr

    Timer {
        id: tickTimer
        interval: 1000
        repeat: true
        running: ShellState.focusActive && !ShellState.focusPaused
        onTriggered: {
            if (ShellState.focusRemainingSec > 1) {
                ShellState.focusRemainingSec -= 1
            } else {
                const wasBreak = ShellState.focusOnBreak
                ShellState.completeFocusSession()
                ShellState.playSound("focus-done", false)

                const title = wasBreak ? "Break finished" : "Focus session complete"
                const body = wasBreak
                    ? "Ready to jump back into your next focus block."
                    : ("Completed " + ShellState.focusDurationMin + " min focus session. Do Not Disturb restored.")
                Quickshell.execDetached(["notify-send", "-a", "Focus Sessions", title, body])
            }
        }
    }
}

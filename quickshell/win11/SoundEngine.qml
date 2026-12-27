import QtQuick
import Quickshell
import Quickshell.Services.UPower

Scope {
    id: soundEngine

    property bool _ready: false
    property real _lastVolMs: 0
    property bool _prevOnBattery: UPower.onBattery
    property bool _prevLocked: ShellState.screenLocked

    readonly property string _scriptPath: Quickshell.env("HOME") + "/.config/quickshell/win11/scripts/play-sound.sh"

    Timer {
        interval: 2200
        running: true
        repeat: false
        onTriggered: {
            soundEngine._prevOnBattery = UPower.onBattery
            soundEngine._prevLocked = ShellState.screenLocked
            soundEngine._ready = true
        }
    }

    function playCue(cue, force) {
        if (!cue) return
        if (!ShellState.soundsEnabled && !force) return
        if (cue === "volume" && !ShellState.volumeSoundEnabled && !force) return

        if (cue === "volume") {
            const now = Date.now()
            if (now - _lastVolMs < 130) return
            _lastVolMs = now
        }

        const vol = Math.max(0.1, Math.min(1.0, ShellState.soundVolume)).toFixed(2)
        Quickshell.execDetached(["sh", "-c", "[ -x \"$1\" ] && \"$1\" \"$2\" \"$3\"", "_", _scriptPath, cue, vol])
    }

    Connections {
        target: ShellState

        function onSoundCueRequested(cue, force) {
            soundEngine.playCue(cue, !!force)
        }

        function onOsdRevisionChanged() {
            if (!soundEngine._ready) return
            if (ShellState.osdMode === "volume" && !ShellState.osdMuted) {
                soundEngine.playCue("volume", false)
            }
        }

        function onScreenLockedChanged() {
            if (!soundEngine._ready) return
            if (ShellState.screenLocked === soundEngine._prevLocked) return
            soundEngine._prevLocked = ShellState.screenLocked
            soundEngine.playCue(ShellState.screenLocked ? "lock" : "unlock", false)
        }
    }

    Connections {
        target: UPower

        function onOnBatteryChanged() {
            if (!soundEngine._ready) return
            if (UPower.onBattery === soundEngine._prevOnBattery) return
            soundEngine._prevOnBattery = UPower.onBattery
            soundEngine.playCue(UPower.onBattery ? "power-disconnect" : "power-connect", false)
        }
    }
}

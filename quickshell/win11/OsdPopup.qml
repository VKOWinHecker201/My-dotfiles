import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire

Scope {
    id: osdRoot

    property bool _ready: false
    property bool _showAfterBrightRead: false
    property bool _queuedBrightRead: false

    Timer {
        interval: 900
        running: true
        repeat: false
        onTriggered: osdRoot._ready = true
    }

    PwObjectTracker {
        objects: [ Pipewire.defaultAudioSink, Pipewire.defaultAudioSource ]
    }

    Connections {
        target: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio)
                ? Pipewire.defaultAudioSink.audio : null

        function onVolumeChanged() {
            if (!osdRoot._ready || ShellState.actionOpen) return
            osdRoot.showVolume()
        }
        function onMutedChanged() {
            if (!osdRoot._ready || ShellState.actionOpen) return
            osdRoot.showVolume()
        }
    }

    Connections {
        target: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio)
                ? Pipewire.defaultAudioSource.audio : null

        function onMutedChanged() {
            if (!osdRoot._ready) return
            osdRoot.showMic()
        }
    }

    Process {
        id: brightProc
        command: ["brightnessctl", "-m"]

        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(",")
                if (parts.length >= 4) {
                    const pct = parseInt(parts[3], 10)
                    if (!isNaN(pct)) {
                        const normalized = Math.max(0, Math.min(1, pct / 100))
                        ShellState.brightness = normalized
                        if (osdRoot._showAfterBrightRead && !ShellState.actionOpen) {
                            ShellState.showOsd("brightness", normalized, false)
                        }
                    }
                }
            }
        }

        onRunningChanged: {
            if (!running && osdRoot._queuedBrightRead) {
                osdRoot._queuedBrightRead = false
                running = true
            }
        }
    }

    Component.onCompleted: refreshBrightness(false)

    function showVolume() {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio || ShellState.actionOpen) return
        ShellState.showOsd("volume", sink.audio.volume, sink.audio.muted)
    }

    function showMic() {
        const src = Pipewire.defaultAudioSource
        if (!src || !src.audio) return
        ShellState.showOsd("mic", src.audio.volume, src.audio.muted)
    }

    function refreshBrightness(showPopup) {
        _showAfterBrightRead = !!showPopup
        if (brightProc.running) {
            _queuedBrightRead = true
        } else {
            brightProc.running = true
        }
    }

    Timer {
        id: hideTimer
        interval: 2000
        repeat: false
        onTriggered: ShellState.osdVisible = false
    }

    Connections {
        target: ShellState
        function onOsdRevisionChanged() {
            hideTimer.restart()
        }
    }

    PanelWindow {
        id: osdWin
        visible: ShellState.osdVisible

        anchors { bottom: true }
        margins { bottom: 42 }
        implicitWidth: 280
        implicitHeight: 88
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}

        WlrLayershell.namespace: "win11-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        readonly property int pct: Math.round(ShellState.osdValue * 100)
        readonly property bool isMic: ShellState.osdMode === "mic"
        readonly property bool isMutedBar: ShellState.osdMode === "volume" && (ShellState.osdMuted || pct === 0)

        readonly property string osdIcon: {
            if (ShellState.osdMode === "brightness") {
                if (pct <= 33) return "󰃞"
                if (pct <= 66) return "󰃟"
                return "󰃠"
            }
            if (ShellState.osdMode === "mic") {
                return ShellState.osdMuted ? "󰍭" : "󰍬"
            }
            if (ShellState.osdMuted || pct === 0) return "󰝟"
            if (pct <= 33) return "󰕿"
            if (pct <= 66) return "󰖀"
            return "󰕾"
        }

        AcrylicSurface {
            anchors { fill: parent; margins: 18 }
            cornerRadius: Theme.radiusCard
            elevated: true

            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                spacing: 12

                Text {
                    text: osdWin.osdIcon
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                    color: (osdWin.isMic && ShellState.osdMuted) || osdWin.isMutedBar
                           ? Theme.textSecondary : Theme.textPrimary
                }

                Item {
                    visible: !osdWin.isMic
                    Layout.fillWidth: true
                    implicitHeight: 16

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Theme.cardHover

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, parent.width * (osdWin.isMutedBar ? 0 : ShellState.osdValue)))
                            height: parent.height
                            radius: 2
                            color: osdWin.isMutedBar ? Theme.textTertiary : Theme.accent

                            Behavior on width {
                                NumberAnimation { duration: 85; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }

                Text {
                    visible: !osdWin.isMic
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: osdWin.pct.toString()
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: osdWin.isMutedBar ? Theme.textSecondary : Theme.textPrimary
                }

                Text {
                    visible: osdWin.isMic
                    Layout.fillWidth: true
                    text: ShellState.osdMuted ? "Microphone muted" : "Microphone on"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                }
            }
        }
    }
}

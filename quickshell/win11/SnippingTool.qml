import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: snipRoot

    property bool copyToClipboard: true
    property bool openMarkup: false
    property bool stoppingRec: false
    property int recSeconds: 0

    function resetRecordingUi() {
        stopFallbackTimer.stop()
        recTimer.stop()
        snipRoot.stoppingRec = false
        snipRoot.recSeconds = 0
        ShellState.recordingActive = false
    }

    Process {
        id: recProc
        onExited: (exitCode, exitStatus) => {
            const wasStopping = snipRoot.stoppingRec
            const elapsed = snipRoot.recSeconds
            snipRoot.resetRecordingUi()

            if (exitCode === 127) {
                Quickshell.execDetached([
                    "notify-send", "Snipping Tool", "wf-recorder is not installed. Run: sudo pacman -S wf-recorder"
                ])
            } else if (wasStopping || exitCode === 0 || elapsed >= 2) {
                Quickshell.execDetached([
                    "notify-send", "Snipping Tool", "Screen recording saved to ~/Videos/Recordings"
                ])
            }
        }
    }

    Timer {
        id: recTimer
        interval: 1000
        repeat: true
        onTriggered: snipRoot.recSeconds += 1
    }

    // Fallback: if wf-recorder hangs waiting for a Hyprland frame after SIGINT, escalate cleanly
    Timer {
        id: stopFallbackTimer
        interval: 2500
        repeat: false
        onTriggered: {
            if (ShellState.recordingActive) {
                Quickshell.execDetached(["pkill", "-TERM", "-x", "wf-recorder"])
                Quickshell.execDetached(["pkill", "-x", "slurp"])
                recProc.running = false
                snipRoot.resetRecordingUi()
            }
        }
    }

    function formatElapsed(sec) {
        const m = Math.floor(sec / 60)
        const s = sec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function capture(mode) {
        ShellState.closeAll()
        const copyFlag = copyToClipboard ? "1" : "0"
        const markupFlag = openMarkup ? "1" : "0"

        const script = [
            "sleep 0.18",
            "DIR=\"$HOME/Pictures/Screenshots\"; mkdir -p \"$DIR\"",
            "FILE=\"$DIR/Screenshot-$(date +%Y%m%d-%H%M%S).png\"",
            "MODE=\"$1\"; COPY=\"$2\"; MARKUP=\"$3\"",
            "if [ \"$MODE\" = 'region' ]; then",
            "  GEOM=$(slurp) || exit 0",
            "  grim -g \"$GEOM\" \"$FILE\" || exit 1",
            "elif [ \"$MODE\" = 'window' ]; then",
            "  GEOM=$(hyprctl activewindow -j | jq -r '\"\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])\"')",
            "  [ -n \"$GEOM\" ] && grim -g \"$GEOM\" \"$FILE\" || exit 1",
            "else",
            "  grim \"$FILE\" || exit 1",
            "fi",
            "[ \"$COPY\" = '1' ] && wl-copy < \"$FILE\"",
            "notify-send -i \"$FILE\" 'Snipping Tool' \"Saved $(basename \"$FILE\")\"",
            "if [ \"$MARKUP\" = '1' ] && command -v satty >/dev/null; then satty --filename \"$FILE\" --output-filename \"$FILE\" & fi"
        ].join("\n")

        Quickshell.execDetached(["sh", "-c", script, "_", mode, copyFlag, markupFlag])
    }

    function extractTextOcr() {
        ShellState.closeAll()
        const script = [
            "sleep 0.18",
            "if ! command -v tesseract >/dev/null 2>&1; then",
            "  notify-send 'Text Extractor (OCR)' 'Install tesseract & tesseract-data-eng to enable OCR.'",
            "  exit 1",
            "fi",
            "GEOM=$(slurp) || exit 0",
            "TEXT=$(grim -g \"$GEOM\" - | tesseract stdin stdout --psm 6 2>/dev/null | sed '/^[[:space:]]*$/d')",
            "if [ -n \"$TEXT\" ]; then",
            "  printf '%s' \"$TEXT\" | wl-copy",
            "  PREVIEW=$(printf '%s' \"$TEXT\" | tr '\\n' ' ' | cut -c1-120)",
            "  notify-send 'Text Extractor (OCR)' \"Copied to clipboard: $PREVIEW\"",
            "else",
            "  notify-send 'Text Extractor (OCR)' 'No readable text detected in selection.'",
            "fi"
        ].join("\n")

        Quickshell.execDetached(["sh", "-c", script])
    }

    function toggleRecording() {
        if (ShellState.recordingActive) {
            // Second click while already stopping -> force stop immediately
            if (stoppingRec || !recProc.running) {
                Quickshell.execDetached(["pkill", "-KILL", "-x", "wf-recorder"])
                Quickshell.execDetached(["pkill", "-x", "slurp"])
                recProc.running = false
                resetRecordingUi()
                return
            }

            // First click -> graceful SIGINT so wf-recorder finalizes the MP4 file
            stoppingRec = true
            Quickshell.execDetached(["pkill", "-x", "slurp"])
            recProc.signal(2)
            Quickshell.execDetached(["pkill", "-INT", "-x", "wf-recorder"])
            stopFallbackTimer.restart()
            return
        }

        ShellState.closeAll()
        stoppingRec = false
        recSeconds = 0
        ShellState.recordingActive = true
        recTimer.start()
        recProc.command = [
            "sh", "-c",
            "command -v wf-recorder >/dev/null 2>&1 || exit 127; " +
            "DIR=\"$HOME/Videos/Recordings\"; mkdir -p \"$DIR\"; " +
            "GEOM=$(slurp) || exit 1; " +
            "exec wf-recorder -g \"$GEOM\" -f \"$DIR/Recording-$(date +%Y%m%d-%H%M%S).mp4\""
        ]
        recProc.running = true
    }

    PanelWindow {
        id: snipBar
        visible: ShellState.snipOpen || ShellState.recordingActive

        anchors { top: true }
        margins { top: 0 }
        implicitWidth: barRow.implicitWidth + 60
        implicitHeight: 88
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "win11-snip"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: ShellState.snipOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        onVisibleChanged: {
            if (ShellState.snipOpen) barSurface.forceActiveFocus()
        }

        AcrylicSurface {
            id: barSurface
            anchors { fill: parent; margins: 18 }
            cornerRadius: Theme.radiusFlyout
            elevated: true
            focus: ShellState.snipOpen
            Keys.onEscapePressed: ShellState.closeAll()

            RowLayout {
                id: barRow
                anchors.centerIn: parent
                spacing: 6

                RowLayout {
                    visible: ShellState.recordingActive
                    spacing: 10

                    Rectangle {
                        implicitWidth: 10; implicitHeight: 10; radius: 5
                        color: snipRoot.stoppingRec ? "#F59E0B" : "#EF4444"
                    }
                    Text {
                        text: (snipRoot.stoppingRec ? "Saving  " : "REC  ") + snipRoot.formatElapsed(snipRoot.recSeconds)
                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Rectangle {
                        implicitWidth: snipRoot.stoppingRec ? 82 : 68
                        implicitHeight: 32
                        radius: Theme.radiusControl
                        color: stopMa.containsMouse ? "#DC2626" : "#EF4444"
                        Text {
                            anchors.centerIn: parent
                            text: snipRoot.stoppingRec ? "Force stop" : "Stop"
                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            id: stopMa
                            anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: snipRoot.toggleRecording()
                        }
                    }
                }

                Repeater {
                    model: ShellState.recordingActive ? [] : [
                        { icon: "󰩭", label: "Region",     action: "region" },
                        { icon: "󰖯", label: "Window",     action: "window" },
                        { icon: "󰍹", label: "Fullscreen", action: "full" },
                        { icon: "󰗊", label: "Text OCR",   action: "ocr" },
                        { icon: "󰕧", label: "Record",     action: "record" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: btnRow.implicitWidth + 18
                        implicitHeight: 36
                        radius: Theme.radiusCard
                        color: mMa.containsMouse ? Theme.cardHover : "transparent"

                        RowLayout {
                            id: btnRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: modelData.icon
                                font.family: Theme.iconFont; font.pixelSize: 16
                                color: modelData.action === "record" ? "#F87171" : Theme.accent
                            }
                            Text {
                                text: modelData.label
                                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }

                        MouseArea {
                            id: mMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                if (modelData.action === "record") snipRoot.toggleRecording()
                                else if (modelData.action === "ocr") snipRoot.extractTextOcr()
                                else snipRoot.capture(modelData.action)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: !ShellState.recordingActive
                    implicitWidth: 1; implicitHeight: 24; color: Theme.divider
                }

                Rectangle {
                    visible: !ShellState.recordingActive
                    implicitWidth: 34; implicitHeight: 34; radius: Theme.radiusControl
                    color: snipRoot.copyToClipboard ? Theme.accentSoft : (cpMa.containsMouse ? Theme.cardHover : "transparent")
                    Text {
                        anchors.centerIn: parent
                        text: "󰅌"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: snipRoot.copyToClipboard ? Theme.accent : Theme.textSecondary
                    }
                    MouseArea {
                        id: cpMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: snipRoot.copyToClipboard = !snipRoot.copyToClipboard
                    }
                }

                Rectangle {
                    visible: !ShellState.recordingActive
                    implicitWidth: 34; implicitHeight: 34; radius: Theme.radiusControl
                    color: snipRoot.openMarkup ? Theme.accentSoft : (mkMa.containsMouse ? Theme.cardHover : "transparent")
                    Text {
                        anchors.centerIn: parent
                        text: "󰏫"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: snipRoot.openMarkup ? Theme.accent : Theme.textSecondary
                    }
                    MouseArea {
                        id: mkMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: snipRoot.openMarkup = !snipRoot.openMarkup
                    }
                }

                Rectangle {
                    visible: !ShellState.recordingActive
                    implicitWidth: 32; implicitHeight: 32; radius: Theme.radiusControl
                    color: clMa.containsMouse ? "#CCDC2626" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: Theme.iconFont; font.pixelSize: 14
                        color: clMa.containsMouse ? "#FFFFFF" : Theme.textSecondary
                    }
                    MouseArea {
                        id: clMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: ShellState.closeAll()
                    }
                }
            }
        }
    }
}

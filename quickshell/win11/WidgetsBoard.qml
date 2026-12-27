import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "components"

PanelWindow {
    id: widgetsWin
    visible: ShellState.widgetsOpen

    anchors { top: true; bottom: true; left: true }
    margins { top: 0; bottom: 42; left: 0 }
    implicitWidth: 428
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "win11-widgets"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property string locationLabel: "Local Weather"
    property string feelsLike: "--"
    property string humidity: "--"
    property string windSpeed: "--"
    property bool weatherLoading: false

    property int cpuPct: 0
    property int ramPct: 0
    property string ramLabel: "-- / -- GiB"
    property int diskPct: 0
    property string diskLabel: "--"
    property string cpuTemp: "--°C"

    SystemClock {
        id: wClock
        precision: SystemClock.Minutes
    }

    HyprlandFocusGrab {
        active: widgetsWin.visible
        windows: [ widgetsWin ]
        onCleared: { ShellState.widgetsOpen = false }
    }

    function greetingText() {
        const h = wClock.date.getHours()
        if (h < 12) return "Good morning"
        if (h < 17) return "Good afternoon"
        return "Good evening"
    }

    function glyphForWeatherCode(code) {
        const c = parseInt(code, 10)
        if (c === 113) return "󰖙"
        if (c === 116) return "󰖕"
        if (c === 119 || c === 122) return "󰖐"
        if (c === 143 || c === 248 || c === 260) return "󰖑"
        if ([176, 263, 266, 293, 296, 299, 302, 305, 308, 353, 356, 359].indexOf(c) !== -1) return "󰖗"
        if ([200, 386, 389, 392, 395].indexOf(c) !== -1) return "󰖓"
        if ([179, 227, 230, 323, 326, 329, 332, 335, 338, 368, 371].indexOf(c) !== -1) return "󰖘"
        return "󰖐"
    }

    Process {
        id: weatherProc
        stdout: StdioCollector {
            onStreamFinished: {
                widgetsWin.weatherLoading = false
                try {
                    const data = JSON.parse(text)
                    const cur = data.current_condition && data.current_condition[0]
                    const area = data.nearest_area && data.nearest_area[0]
                    if (cur) {
                        ShellState.weatherTemp = cur.temp_C + "°C"
                        ShellState.weatherIcon = widgetsWin.glyphForWeatherCode(cur.weatherCode)
                        ShellState.weatherDesc = (cur.weatherDesc && cur.weatherDesc[0]) ? cur.weatherDesc[0].value : ""
                        widgetsWin.feelsLike = cur.FeelsLikeC + "°C"
                        widgetsWin.humidity = cur.humidity + "%"
                        widgetsWin.windSpeed = cur.windspeedKmph + " km/h"
                    }
                    if (area && area.areaName && area.areaName[0]) {
                        widgetsWin.locationLabel = area.areaName[0].value
                    }
                } catch (e) {
                    ShellState.weatherDesc = "Offline"
                }
            }
        }
    }

    function refreshWeather() {
        if (weatherProc.running) return
        weatherLoading = true
        const city = encodeURIComponent(ShellState.weatherCity.trim())
        weatherProc.command = ["curl", "-sf", "--max-time", "8", "https://wttr.in/" + city + "?format=j1"]
        weatherProc.running = true
    }

    Connections {
        target: ShellState
        function onWeatherCityChanged() {
            widgetsWin.refreshWeather()
        }
    }

    Timer {
        interval: 1800000
        repeat: true
        running: true
        onTriggered: widgetsWin.refreshWeather()
    }

    Component.onCompleted: refreshWeather()

    Process {
        id: statsProc
        command: [
            "sh", "-c",
            "S1=$(head -n1 /proc/stat); sleep 0.2; S2=$(head -n1 /proc/stat); " +
            "CPU=$(printf '%s\\n%s\\n' \"$S1\" \"$S2\" | awk 'NR==1{u1=$2+$4;t1=$2+$4+$5} NR==2{u2=$2+$4;t2=$2+$4+$5; d=t2-t1; printf \"%d\", (d>0?(u2-u1)*100/d:0)}'); " +
            "MEM=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{u=t-a; printf \"%d|%.1f / %.1f GiB\", (t>0?u*100/t:0), u/1048576, t/1048576}' /proc/meminfo); " +
            "DISK=$(df -BG --output=pcent,used,size / | awk 'NR==2{gsub(/%|G/,\"\"); printf \"%d|%s / %s GB\", $1, $2, $3}'); " +
            "TEMP=$(awk '{printf \"%d°C\", $1/1000}' /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo '--°C'); " +
            "printf '%s\\n%s\\n%s\\n%s\\n' \"$CPU\" \"$MEM\" \"$DISK\" \"$TEMP\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length >= 4) {
                    widgetsWin.cpuPct = Math.max(0, Math.min(100, parseInt(lines[0], 10) || 0))
                    const mem = lines[1].split("|")
                    if (mem.length >= 2) {
                        widgetsWin.ramPct = Math.max(0, Math.min(100, parseInt(mem[0], 10) || 0))
                        widgetsWin.ramLabel = mem[1]
                    }
                    const dsk = lines[2].split("|")
                    if (dsk.length >= 2) {
                        widgetsWin.diskPct = Math.max(0, Math.min(100, parseInt(dsk[0], 10) || 0))
                        widgetsWin.diskLabel = dsk[1]
                    }
                    widgetsWin.cpuTemp = lines[3]
                }
            }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: widgetsWin.visible
        triggeredOnStart: true
        onTriggered: if (!statsProc.running) statsProc.running = true
    }

    component StatRow: ColumnLayout {
        id: sRow
        property string label
        property string detail
        property int percent: 0

        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: sRow.label
                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                color: Theme.textPrimary
            }
            Item { Layout.fillWidth: true }
            Text {
                text: sRow.detail
                font.family: Theme.fontFamily; font.pixelSize: 11
                color: Theme.textSecondary
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6
            radius: 3
            color: Theme.cardHover

            Rectangle {
                width: Math.max(0, Math.min(parent.width, parent.width * (sRow.percent / 100.0)))
                height: parent.height
                radius: 3
                color: sRow.percent > 85 ? "#F87171" : Theme.accent
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            }
        }
    }

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        cornerRadius: Theme.radiusFlyout
        elevated: true

        ColumnLayout {
            anchors { fill: parent; margins: 18 }
            spacing: 14

            RowLayout {
                Layout.fillWidth: true

                Column {
                    Text {
                        text: widgetsWin.greetingText() + ", " + (Quickshell.env("USER") || "User")
                        font.family: Theme.fontFamily; font.pixelSize: 18; font.weight: Font.SemiBold
                        color: Theme.textPrimary
                    }
                    Text {
                        text: Qt.formatDate(wClock.date, "dddd, MMMM d")
                        font.family: Theme.fontFamily; font.pixelSize: 12
                        color: Theme.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                FluentButton {
                    icon: "󰑐"
                    loading: widgetsWin.weatherLoading
                    tooltip: "Refresh weather & stats"
                    tooltipEdge: "bottom"
                    onClicked: {
                        widgetsWin.refreshWeather()
                        if (!statsProc.running) statsProc.running = true
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 132
                radius: Theme.radiusCard
                color: Theme.cardBg
                border.width: 1; border.color: Theme.divider

                ColumnLayout {
                    anchors { fill: parent; margins: 14 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: ShellState.weatherIcon
                            font.family: Theme.iconFont; font.pixelSize: 38
                            color: Theme.accent
                        }

                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: ShellState.weatherTemp.length > 0 ? ShellState.weatherTemp : "--°C"
                                font.family: Theme.fontFamily; font.pixelSize: 26; font.weight: Font.SemiBold
                                color: Theme.textPrimary
                            }
                            Text {
                                text: widgetsWin.locationLabel + "  •  " + ShellState.weatherDesc
                                font.family: Theme.fontFamily; font.pixelSize: 12
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Feels " + widgetsWin.feelsLike
                            font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "Humidity " + widgetsWin.humidity
                            font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: "Wind " + widgetsWin.windSpeed
                            font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: perfCol.implicitHeight + 28
                radius: Theme.radiusCard
                color: Theme.cardBg
                border.width: 1; border.color: Theme.divider

                ColumnLayout {
                    id: perfCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "System monitor"
                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "CPU " + widgetsWin.cpuTemp
                            font.family: Theme.fontFamily; font.pixelSize: 11
                            color: Theme.accent
                        }
                    }

                    StatRow { label: "CPU"; detail: widgetsWin.cpuPct + "%"; percent: widgetsWin.cpuPct }
                    StatRow { label: "Memory"; detail: widgetsWin.ramLabel; percent: widgetsWin.ramPct }
                    StatRow { label: "Disk (/)"; detail: widgetsWin.diskLabel; percent: widgetsWin.diskPct }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.radiusCard
                color: Theme.cardBg
                border.width: 1; border.color: noteEdit.activeFocus ? Theme.accent : Theme.divider

                ColumnLayout {
                    anchors { fill: parent; margins: 14 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "󰠮"
                            font.family: Theme.iconFont; font.pixelSize: 14; color: Theme.accent
                        }
                        Text {
                            text: "Sticky Notes"
                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Auto-saved"
                            font.family: Theme.fontFamily; font.pixelSize: 10; color: Theme.textTertiary
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: Math.max(height, noteEdit.paintedHeight + 8)
                        clip: true

                        TextEdit {
                            id: noteEdit
                            width: parent.width
                            height: Math.max(parent.height, paintedHeight + 8)
                            wrapMode: TextEdit.Wrap
                            text: ShellState.stickyNote
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            onTextChanged: ShellState.updateStickyNote(text)
                            Keys.onEscapePressed: ShellState.closeAll()

                            Text {
                                visible: noteEdit.text.length === 0
                                text: "Jot down quick notes, commands, or reminders..."
                                font: noteEdit.font
                                color: Theme.textTertiary
                            }
                        }
                    }
                }
            }
        }
    }
}

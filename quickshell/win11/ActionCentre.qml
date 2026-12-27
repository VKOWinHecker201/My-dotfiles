import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import "components"

PanelWindow {
    id: actionWin
    HyprlandFocusGrab {
        active: actionWin.visible
        windows: [ actionWin ]
        onCleared: { ShellState.actionOpen = false; ShellState.actionSubPage = "" }
    }

    visible: ShellState.actionOpen

    anchors { bottom: true; right: true }
    margins { bottom: 42; right: -6 }
    implicitWidth: 396
    implicitHeight: actionStack.implicitHeight + 36
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "win11-action"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (visible && ShellState.actionSubPage === "wifi")
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    PwObjectTracker {
        objects: [ Pipewire.defaultAudioSink ]
    }

    component QuickTile: Column {
        id: tileRoot
        property string icon
        property string label
        property bool active: false
        signal clicked()

        spacing: 6
        width: 98

        Rectangle {
            width: parent.width; height: 48
            radius: Theme.radiusCard
            color: tileRoot.active
                ? (tileMouse.containsMouse ? Theme.accentHover : Theme.accent)
                : (tileMouse.containsMouse ? Theme.cardHover : Theme.cardBg)
            border.width: tileRoot.active ? 0 : 1
            border.color: Theme.strokeOuter

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: tileRoot.icon
                font.family: Theme.iconFont; font.pixelSize: 18
                color: tileRoot.active ? Theme.accentText : Theme.textPrimary
            }

            MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: tileRoot.clicked()
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: tileRoot.label
            font.family: Theme.fontFamily; font.pixelSize: 11
            color: Theme.textPrimary
            elide: Text.ElideRight
        }
    }

    component SplitQuickTile: Column {
        id: splitRoot
        property string icon
        property string label
        property bool active: false
        signal toggled()
        signal expanded()

        spacing: 6
        width: 98

        Rectangle {
            width: parent.width; height: 48
            radius: Theme.radiusCard
            color: splitRoot.active ? Theme.accent : Theme.cardBg
            border.width: splitRoot.active ? 0 : 1
            border.color: Theme.strokeOuter
            clip: true

            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: leftMa.containsMouse
                        ? (splitRoot.active ? Theme.accentHover : Theme.cardHover)
                        : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: splitRoot.icon
                        font.family: Theme.iconFont; font.pixelSize: 17
                        color: splitRoot.active ? Theme.accentText : Theme.textPrimary
                    }

                    MouseArea {
                        id: leftMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: splitRoot.toggled()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    Layout.topMargin: 8; Layout.bottomMargin: 8
                    color: splitRoot.active ? "#33000000" : Theme.divider
                }

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.fillHeight: true
                    color: rightMa.containsMouse
                        ? (splitRoot.active ? Theme.accentHover : Theme.cardHover)
                        : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰅂"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: splitRoot.active ? Theme.accentText : Theme.textPrimary
                    }

                    MouseArea {
                        id: rightMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: splitRoot.expanded()
                    }
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: splitRoot.label
            font.family: Theme.fontFamily; font.pixelSize: 11
            color: Theme.textPrimary
            elide: Text.ElideRight
        }
    }

    component FluentSlider: RowLayout {
        id: sliderRoot
        property string icon
        property real value: 0.5
        property bool showExpand: false
        property string iconTooltip: ""
        property string expandTooltip: ""
        signal moved(real newValue)
        signal iconClicked()
        signal expanded()

        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            implicitWidth: 32; implicitHeight: 32; radius: Theme.radiusControl
            color: iconMa.containsMouse ? Theme.cardHover : "transparent"
            Text {
                anchors.centerIn: parent
                text: sliderRoot.icon
                font.family: Theme.iconFont; font.pixelSize: 16
                color: Theme.textPrimary
            }
            MouseArea {
                id: iconMa
                anchors.fill: parent; hoverEnabled: true
                onClicked: sliderRoot.iconClicked()
            }
            FluentToolTip {
                text: sliderRoot.iconTooltip
                active: iconMa.containsMouse
            }
        }

        Item {
            id: track
            Layout.fillWidth: true
            implicitHeight: 24

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4; radius: 2
                color: Theme.cardHover

                Rectangle {
                    width: Math.max(0, Math.min(parent.width, parent.width * sliderRoot.value))
                    height: parent.height; radius: 2
                    color: Theme.accent
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(track.width - width, track.width * sliderRoot.value - width / 2))
                width: 18; height: 18; radius: 9
                color: Theme.sliderThumbBg
                border.width: 1; border.color: Theme.strokeOuter

                Rectangle {
                    anchors.centerIn: parent
                    width: sliderMa.pressed ? 8 : (sliderMa.containsMouse ? 12 : 10)
                    height: width; radius: width / 2
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: 100 } }
                }
            }

            MouseArea {
                id: sliderMa
                anchors.fill: parent
                hoverEnabled: true
                function update(mx) {
                    const v = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                    sliderRoot.moved(v)
                }
                onPressed: (m) => update(m.x)
                onPositionChanged: (m) => { if (pressed) update(m.x) }
            }
        }

        Rectangle {
            visible: sliderRoot.showExpand
            implicitWidth: 30; implicitHeight: 30; radius: Theme.radiusControl
            color: expMa.containsMouse ? Theme.cardHover : "transparent"

            Text {
                anchors.centerIn: parent
                text: "󰅂"
                font.family: Theme.iconFont; font.pixelSize: 15
                color: Theme.textSecondary
            }
            MouseArea {
                id: expMa
                anchors.fill: parent; hoverEnabled: true
                onClicked: sliderRoot.expanded()
            }
            FluentToolTip {
                text: sliderRoot.expandTooltip
                active: expMa.containsMouse
            }
        }
    }

    ColumnLayout {
        id: actionStack
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12

        MediaCard {
            Layout.fillWidth: true
            elevated: true
            visible: ShellState.actionSubPage === "" && player !== null
        }

        AcrylicSurface {
            Layout.fillWidth: true
            Layout.preferredHeight: 446
            elevated: true

            // --- VIEW 1: MAIN QUICK SETTINGS ---
            ColumnLayout {
                anchors.fill: parent
                visible: ShellState.actionSubPage === ""
                spacing: 0

                GridLayout {
                    Layout.fillWidth: true
                    Layout.margins: 20
                    columns: 3
                    columnSpacing: 12
                    rowSpacing: 14

                    SplitQuickTile {
                        icon: ShellState.wifiEnabled ? "󰤨" : "󰤭"
                        label: (ShellState.wifiEnabled && ShellState.wifiSsid.length > 0) ? ShellState.wifiSsid : "Wi-Fi"
                        active: ShellState.wifiEnabled
                        onToggled: {
                            ShellState.wifiEnabled = !ShellState.wifiEnabled
                            Quickshell.execDetached(["nmcli", "radio", "wifi", ShellState.wifiEnabled ? "on" : "off"])
                        }
                        onExpanded: ShellState.actionSubPage = "wifi"
                    }

                    SplitQuickTile {
                        readonly property var adapter: Bluetooth.defaultAdapter
                        readonly property bool powered: !!(adapter && adapter.enabled)
                        readonly property var connectedDevs: [...Bluetooth.devices.values].filter(d => d && d.connected)

                        icon: powered ? (connectedDevs.length > 0 ? "󰂱" : "󰂯") : "󰂲"
                        label: {
                            if (!powered) return "Bluetooth"
                            if (connectedDevs.length === 1) return connectedDevs[0].name || connectedDevs[0].deviceName || "Connected"
                            if (connectedDevs.length > 1) return connectedDevs.length + " connected"
                            return "Bluetooth"
                        }
                        active: powered
                        onToggled: {
                            if (adapter) {
                                adapter.enabled = !adapter.enabled
                                ShellState.btEnabled = adapter.enabled
                            }
                        }
                        onExpanded: ShellState.actionSubPage = "bluetooth"
                    }

                    QuickTile {
                        icon: ShellState.dndEnabled ? "󰂛" : "󰂚"
                        label: "Focus / DND"
                        active: ShellState.dndEnabled
                        onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
                    }

                    QuickTile {
                        icon: "󰖔"
                        label: "Night light"
                        active: ShellState.nightLight
                        onClicked: {
                            ShellState.nightLight = !ShellState.nightLight
                            if (ShellState.nightLight)
                                Quickshell.execDetached(["hyprsunset", "-t", ShellState.nightLightTemp.toString()])
                            else
                                Quickshell.execDetached(["pkill", "hyprsunset"])
                        }
                    }

                    QuickTile {
                        icon: "󰌪"
                        label: "Power saver"
                        active: PowerProfiles.profile === PowerProfile.PowerSaver || ShellState.powerSaver
                        onClicked: {
                            const nextSaver = !(PowerProfiles.profile === PowerProfile.PowerSaver)
                            ShellState.powerSaver = nextSaver
                            PowerProfiles.profile = nextSaver ? PowerProfile.PowerSaver : PowerProfile.Balanced
                        }
                    }

                    QuickTile {
                        icon: "󰹑"
                        label: "Snipping"
                        active: ShellState.snipOpen || ShellState.recordingActive
                        onClicked: ShellState.toggleSnip()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.bottomMargin: 16
                    implicitHeight: 38
                    radius: Theme.radiusCard
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.strokeOuter

                    RowLayout {
                        anchors { fill: parent; margins: 3 }
                        spacing: 4

                        Repeater {
                            model: [
                                { icon: "󰖔", label: "Dark Acrylic", light: false },
                                { icon: "󰖨", label: "Light Mica",   light: true  }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool selected: ShellState.lightMode === modelData.light

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.radiusControl + 2
                                color: selected
                                    ? (modeMa.containsMouse ? Theme.accentHover : Theme.accent)
                                    : (modeMa.containsMouse ? Theme.cardHover : "transparent")

                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        text: modelData.icon
                                        font.family: Theme.iconFont; font.pixelSize: 14
                                        color: selected ? Theme.accentText : Theme.textPrimary
                                    }
                                    Text {
                                        text: modelData.label
                                        font.family: Theme.fontFamily; font.pixelSize: 12
                                        font.weight: selected ? Font.DemiBold : Font.Normal
                                        color: selected ? Theme.accentText : Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: modeMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: {
                                        if (ShellState.lightMode !== modelData.light)
                                            ShellState.setLightMode(modelData.light, true)
                                    }
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 20; Layout.rightMargin: 20; Layout.bottomMargin: 16
                    spacing: 10

                    FluentSlider {
                        icon: "󰃠"
                        iconTooltip: "Display brightness"
                        value: ShellState.brightness
                        onMoved: (v) => {
                            ShellState.brightness = v
                            Quickshell.execDetached(["brightnessctl", "set", Math.max(5, Math.round(v * 100)) + "%"])
                        }
                    }

                    FluentSlider {
                        readonly property var sink: Pipewire.defaultAudioSink
                        icon: (!sink || !sink.audio || sink.audio.muted) ? "󰝟" : "󰕾"
                        value: (sink && sink.audio) ? sink.audio.volume : 0.5
                        showExpand: true
                        iconTooltip: "Mute / Unmute"
                        expandTooltip: "Sound output & volume mixer"
                        onIconClicked: {
                            if (sink && sink.audio) sink.audio.muted = !sink.audio.muted
                        }
                        onMoved: (v) => {
                            if (sink && sink.audio) {
                                sink.audio.muted = false
                                sink.audio.volume = v
                            }
                        }
                        onExpanded: ShellState.actionSubPage = "audio"
                    }
                }

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    color: Theme.footerBg

                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right }
                        height: 1; color: Theme.divider
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 20; rightMargin: 16 }

                        Rectangle {
                            readonly property var bat: UPower.displayDevice
                            readonly property bool hasBat: !!(bat && bat.isLaptopBattery)
                            readonly property int pct: hasBat
                                ? (bat.percentage <= 1 ? Math.round(bat.percentage * 100) : Math.round(bat.percentage))
                                : 100
                            readonly property bool charging: hasBat && bat.state === UPowerDeviceState.Charging

                            implicitWidth: batPillRow.implicitWidth + 16
                            implicitHeight: 32
                            radius: Theme.radiusControl
                            color: batMa.containsMouse ? Theme.cardHover : "transparent"

                            RowLayout {
                                id: batPillRow
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: parent.parent.hasBat
                                        ? (parent.parent.charging ? "󰂄" : (parent.parent.pct > 75 ? "󰁹" : (parent.parent.pct > 40 ? "󰁾" : "󰁻")))
                                        : "󰚥"
                                    font.family: Theme.iconFont; font.pixelSize: 15
                                    color: parent.parent.charging ? Theme.accent : Theme.textPrimary
                                }
                                Text {
                                    text: parent.parent.hasBat
                                        ? (parent.parent.pct + "%")
                                        : (PowerProfiles.profile === PowerProfile.Performance ? "Performance"
                                           : (PowerProfiles.profile === PowerProfile.PowerSaver ? "Power Saver" : "Balanced"))
                                    font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                    color: Theme.textSecondary
                                }
                                Text {
                                    text: "󰅂"
                                    font.family: Theme.iconFont; font.pixelSize: 12
                                    color: Theme.textTertiary
                                }
                            }

                            MouseArea {
                                id: batMa
                                anchors.fill: parent; hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.actionSubPage = "power"
                            }

                            FluentToolTip {
                                text: "Battery & power details"
                                active: batMa.containsMouse
                            }
                        }

                        Item { Layout.fillWidth: true }

                        FluentButton {
                            variant: ShellState.keepAwake ? "accent" : "subtle"
                            icon: "󰅶"
                            text: ShellState.keepAwake ? "Awake" : ""
                            iconSize: 15
                            pixelSize: 11
                            tooltip: ShellState.keepAwake
                                ? "Keep Awake active (click to allow sleep)"
                                : "Keep Awake / Caffeine (Win+Shift+K)"
                            onClicked: ShellState.toggleKeepAwake()
                        }

                        FluentButton {
                            variant: "subtle"
                            icon: "󰒓"
                            iconSize: 16
                            tooltip: "All settings (Win+I)"
                            onClicked: ShellState.openSettings("personalization")
                        }
                    }
                }
            }

            // --- VIEW 2: EXPANDABLE SUB-PAGES (Wi-Fi / Bluetooth / Sound) ---
            ActionSubPages {
                anchors.fill: parent
                visible: ShellState.actionSubPage !== ""
            }
        }
    }
}

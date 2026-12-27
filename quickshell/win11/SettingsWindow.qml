import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "components"

FloatingWindow {
    id: settingsWin
    visible: ShellState.settingsOpen
    title: "Settings"
    implicitWidth: 880
    implicitHeight: 620
    minimumSize: Qt.size(740, 500)
    color: "transparent"

    onVisibleChanged: {
        if (visible) {
            Hyprland.refreshMonitors()
            darkWallInput.text = ShellState.darkWallpaperPath
            lightWallInput.text = ShellState.lightWallpaperPath
            cityInput.text = ShellState.weatherCity
        } else {
            ShellState.settingsOpen = false
        }
    }

    readonly property var navItems: [
        { id: "personalization", icon: "󰏘", label: "Personalization" },
        { id: "display",         icon: "󰍹", label: "Display" },
        { id: "effects",         icon: "󰓅", label: "Effects & Performance" },
        { id: "about",           icon: "󰋼", label: "Shortcuts & System" }
    ]

    readonly property var accentSwatches: [
        { name: "Default",  hex: "" },
        { name: "Sky",      hex: "#60CDFF" },
        { name: "Cobalt",   hex: "#0078D4" },
        { name: "Violet",   hex: "#A78BFA" },
        { name: "Rose",     hex: "#F472B6" },
        { name: "Coral",    hex: "#FB7185" },
        { name: "Amber",    hex: "#FBBF24" },
        { name: "Emerald",  hex: "#34D399" }
    ]

    readonly property var scaleOptions: [
        { label: "100%", value: 1.0 },
        { label: "125%", value: 1.25 },
        { label: "150%", value: 1.5 },
        { label: "175%", value: 1.75 },
        { label: "200%", value: 2.0 }
    ]

    readonly property var alignOptions: [
        { label: "Center", value: "center" },
        { label: "Left",   value: "left" }
    ]

    readonly property var blurOptions: [
        { label: "4 px (Subtle)",    value: 4 },
        { label: "8 px (Balanced)",  value: 8 },
        { label: "10 px (Acrylic)",  value: 10 },
        { label: "14 px (Deep)",     value: 14 },
        { label: "18 px (Mica)",     value: 18 }
    ]

    readonly property var roundingOptions: [
        { label: "0 px (Square)",    value: 0 },
        { label: "4 px (Tight)",     value: 4 },
        { label: "8 px (Win11)",     value: 8 },
        { label: "12 px (Rounded)",  value: 12 },
        { label: "16 px (Pill)",     value: 16 }
    ]

    readonly property var soundVolumeOptions: [
        { label: "25% (Quiet)",   value: 0.25 },
        { label: "50% (Soft)",    value: 0.50 },
        { label: "70% (Default)", value: 0.70 },
        { label: "100% (Full)",   value: 1.00 }
    ]

    readonly property var nightTempOptions: [
        { label: "3200 K (Warm)",     value: 3200 },
        { label: "3800 K (Evening)",  value: 3800 },
        { label: "4200 K (Default)",  value: 4200 },
        { label: "4800 K (Subtle)",   value: 4800 },
        { label: "5500 K (Cool)",     value: 5500 }
    ]

    function indexForValue(opts, val, tol) {
        for (let i = 0; i < opts.length; i++) {
            if (tol !== undefined && typeof val === "number") {
                if (Math.abs(opts[i].value - val) <= tol) return i
            } else if (opts[i].value === val) {
                return i
            }
        }
        return 0
    }

    component SettingCard: Rectangle {
        default property alias body: innerCol.data
        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 28
        radius: Theme.radiusCard
        color: Theme.cardBg
        border.width: 1
        border.color: Theme.divider

        ColumnLayout {
            id: innerCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
            spacing: 12
        }
    }

    AcrylicSurface {
        anchors.fill: parent
        cornerRadius: Theme.radiusCard

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // --- CUSTOM WINUI 3 DRAGGABLE TITLEBAR ---
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                color: "transparent"

                MouseArea {
                    anchors.fill: parent
                    onPressed: settingsWin.startSystemMove()
                    onDoubleClicked: settingsWin.maximized = !settingsWin.maximized
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 6 }
                    spacing: 10

                    Text {
                        text: "󰒓"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: Theme.accent
                    }
                    Text {
                        text: "Settings"
                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    FluentButton {
                        variant: "subtle"
                        icon: "󰖰"
                        iconSize: 13
                        implicitWidth: 38; implicitHeight: 30
                        tooltip: "Minimize"; tooltipEdge: "bottom"
                        onClicked: settingsWin.minimized = true
                    }
                    FluentButton {
                        variant: "subtle"
                        icon: "󰖯"
                        iconSize: 13
                        implicitWidth: 38; implicitHeight: 30
                        tooltip: settingsWin.maximized ? "Restore" : "Maximize"; tooltipEdge: "bottom"
                        onClicked: settingsWin.maximized = !settingsWin.maximized
                    }
                    FluentButton {
                        variant: "destructive"
                        icon: "󰅖"
                        iconSize: 13
                        implicitWidth: 38; implicitHeight: 30
                        tooltip: "Close"; tooltipEdge: "bottom"
                        onClicked: ShellState.settingsOpen = false
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

            // --- MAIN SPLIT: SIDEBAR + CONTENT ---
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: 224
                    Layout.fillHeight: true
                    color: Theme.footerBg

                    ColumnLayout {
                        anchors { fill: parent; margins: 12 }
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 12
                            spacing: 10

                            Rectangle {
                                implicitWidth: 38; implicitHeight: 38; radius: 19
                                color: Theme.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: (Quickshell.env("USER") || "U").charAt(0).toUpperCase()
                                    font.family: Theme.fontFamily; font.pixelSize: 16; font.weight: Font.Bold
                                    color: Theme.accentText
                                }
                            }
                            Column {
                                Text {
                                    text: Quickshell.env("USER") || "User"
                                    font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: "Hyprland • WinUI 3"
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        Repeater {
                            model: settingsWin.navItems
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: ShellState.settingsPage === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 38
                                radius: Theme.radiusControl + 2
                                color: active ? Theme.cardHover
                                     : (navMa.containsMouse ? Theme.cardBg : "transparent")

                                Rectangle {
                                    visible: active
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 3 }
                                    width: 3; height: 18; radius: 1.5
                                    color: Theme.accent
                                }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
                                    spacing: 10

                                    Text {
                                        text: modelData.icon
                                        font.family: Theme.iconFont; font.pixelSize: 15
                                        color: active ? Theme.accent : Theme.textSecondary
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: Theme.fontFamily; font.pixelSize: 12
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: ShellState.settingsPage = modelData.id
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.divider }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: pageStack.implicitHeight + 56
                    clip: true

                    ColumnLayout {
                        id: pageStack
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                        spacing: 14

                        // === PAGE 1: PERSONALIZATION ===
                        ColumnLayout {
                            visible: ShellState.settingsPage === "personalization"
                            Layout.fillWidth: true
                            spacing: 14

                            Text {
                                text: "Personalization"
                                font.family: Theme.fontFamily; font.pixelSize: 22; font.weight: Font.SemiBold
                                color: Theme.textPrimary
                            }

                            SettingCard {
                                Text {
                                    text: "Theme material"
                                    font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Repeater {
                                        model: [
                                            { icon: "󰖔", title: "Dark Acrylic", desc: "Frosted dark glass with fine grain", light: false },
                                            { icon: "󰖨", title: "Light Mica",   desc: "Wide luminous frosted material",     light: true }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool sel: ShellState.lightMode === modelData.light
                                            Layout.fillWidth: true; implicitHeight: 64
                                            radius: Theme.radiusCard
                                            color: sel ? Theme.cardSelected : (tMa.containsMouse ? Theme.cardHover : "transparent")
                                            border.width: sel ? 2 : 1
                                            border.color: sel ? Theme.accent : Theme.strokeOuter

                                            RowLayout {
                                                anchors { fill: parent; margins: 12 }
                                                spacing: 10
                                                Text {
                                                    text: modelData.icon
                                                    font.family: Theme.iconFont; font.pixelSize: 20
                                                    color: sel ? Theme.accent : Theme.textPrimary
                                                }
                                                Column {
                                                    Text {
                                                        text: modelData.title
                                                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                                        color: Theme.textPrimary
                                                    }
                                                    Text {
                                                        text: modelData.desc
                                                        font.family: Theme.fontFamily; font.pixelSize: 11
                                                        color: Theme.textSecondary
                                                    }
                                                }
                                            }
                                            MouseArea {
                                                id: tMa
                                                anchors.fill: parent; hoverEnabled: true
                                                onClicked: ShellState.setLightMode(modelData.light, true)
                                            }
                                        }
                                    }
                                }
                            }

                            SettingCard {
                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Accent color"
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Automatically pick an accent color from my background (ColorQuantizer)"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        checked: ShellState.autoWallpaperAccent
                                        onToggled: (next) => ShellState.setAutoWallpaperAccent(next)
                                    }
                                }

                                RowLayout {
                                    spacing: 10
                                    Repeater {
                                        model: settingsWin.accentSwatches
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool sel: !ShellState.autoWallpaperAccent && ShellState.customAccent === modelData.hex
                                            implicitWidth: 34; implicitHeight: 34; radius: 17
                                            color: modelData.hex.length > 0 ? modelData.hex : (Theme.isLight ? "#0067C0" : "#60CDFF")
                                            border.width: sel ? 3 : 1
                                            border.color: sel ? Theme.textPrimary : Theme.strokeOuter

                                            Text {
                                                anchors.centerIn: parent
                                                visible: sel || modelData.hex === ""
                                                text: sel ? "󰄬" : "󰑐"
                                                font.family: Theme.iconFont; font.pixelSize: 14
                                                color: "#000000"
                                            }
                                            MouseArea {
                                                id: swMa
                                                anchors.fill: parent; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ShellState.setCustomAccent(modelData.hex)
                                            }
                                            FluentToolTip {
                                                text: modelData.name
                                                active: swMa.containsMouse
                                            }
                                        }
                                    }
                                }

                                // Live Extracted Swatches from Current Wallpaper
                                RowLayout {
                                    visible: ShellState.extractedPalette.length > 0
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Text {
                                        text: "From wallpaper:"
                                        font.family: Theme.fontFamily; font.pixelSize: 11
                                        color: Theme.textSecondary
                                    }

                                    Repeater {
                                        model: ShellState.extractedPalette
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool sel: (!ShellState.autoWallpaperAccent && ShellState.customAccent === modelData)
                                                                     || (ShellState.autoWallpaperAccent && ShellState.autoAccentColor === modelData)
                                            implicitWidth: 28; implicitHeight: 28; radius: 14
                                            color: modelData
                                            border.width: sel ? 2.5 : 1
                                            border.color: sel ? Theme.textPrimary : Theme.strokeOuter

                                            Text {
                                                anchors.centerIn: parent
                                                visible: sel
                                                text: "󰄬"
                                                font.family: Theme.iconFont; font.pixelSize: 12
                                                color: Theme.accentText
                                            }
                                            MouseArea {
                                                id: extMa
                                                anchors.fill: parent; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ShellState.setCustomAccent(modelData)
                                            }
                                            FluentToolTip {
                                                text: "Wallpaper tone " + modelData
                                                active: extMa.containsMouse
                                            }
                                        }
                                    }
                                }
                            }

                            SettingCard {
                                Text {
                                    text: "Dual Dark / Light Wallpapers (swww + Lock Screen)"
                                    font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Text {
                                        text: "Dark:"
                                        Layout.preferredWidth: 42
                                        font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary
                                    }
                                    FluentTextBox {
                                        id: darkWallInput
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        pixelSize: 12
                                        text: ShellState.darkWallpaperPath
                                        placeholderText: "/path/to/wallpaper-dark.jpg"
                                        onAccepted: ShellState.applyWallpaper(text, "dark")
                                    }
                                    FluentButton {
                                        variant: "accent"
                                        text: "Apply"
                                        onClicked: ShellState.applyWallpaper(darkWallInput.text, "dark")
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Text {
                                        text: "Light:"
                                        Layout.preferredWidth: 42
                                        font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary
                                    }
                                    FluentTextBox {
                                        id: lightWallInput
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        pixelSize: 12
                                        text: ShellState.lightWallpaperPath
                                        placeholderText: "/path/to/wallpaper-light.jpg"
                                        onAccepted: ShellState.applyWallpaper(text, "light")
                                    }
                                    FluentButton {
                                        variant: "accent"
                                        text: "Apply"
                                        onClicked: ShellState.applyWallpaper(lightWallInput.text, "light")
                                    }
                                }
                            }

                            SettingCard {
                                Text {
                                    text: "Taskbar & Widgets"
                                    font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Automatically hide the taskbar"
                                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Hides when windows are open on a monitor; hover bottom edge to reveal"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        checked: ShellState.taskbarAutoHide
                                        onToggled: (next) => ShellState.setTaskbarAutoHide(next)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Show desktop icons"
                                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Display clickable files, folders, and shortcuts from ~/Desktop"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        checked: ShellState.showDesktopIcons
                                        onToggled: (next) => ShellState.setShowDesktopIcons(next)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Turn on Do Not Disturb during Focus sessions"
                                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Silences non-critical notifications while the Calendar Focus timer runs"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        checked: ShellState.focusAutoDnd
                                        onToggled: (next) => ShellState.setFocusAutoDnd(next)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "Taskbar alignment"
                                        Layout.fillWidth: true
                                        font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                        color: Theme.textPrimary
                                    }
                                    FluentComboBox {
                                        implicitWidth: 140
                                        model: settingsWin.alignOptions
                                        currentIndex: settingsWin.indexForValue(settingsWin.alignOptions, ShellState.taskbarAlign)
                                        onActivated: (idx, val) => ShellState.setTaskbarAlign(val)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Text {
                                        text: "Weather city:"
                                        font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary
                                    }
                                    FluentTextBox {
                                        id: cityInput
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        pixelSize: 12
                                        text: ShellState.weatherCity
                                        placeholderText: "Auto-detect (leave blank)"
                                        onAccepted: ShellState.setWeatherCity(text)
                                    }
                                    FluentButton {
                                        variant: "accent"
                                        text: "Save"
                                        onClicked: ShellState.setWeatherCity(cityInput.text)
                                    }
                                }
                            }
                        }

                        // === PAGE 2: DISPLAY ===
                        ColumnLayout {
                            visible: ShellState.settingsPage === "display"
                            Layout.fillWidth: true
                            spacing: 14

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Display"
                                    font.family: Theme.fontFamily; font.pixelSize: 22; font.weight: Font.SemiBold
                                    color: Theme.textPrimary
                                }
                                Item { Layout.fillWidth: true }
                                FluentButton {
                                    icon: "󰑐"
                                    text: "Refresh"
                                    onClicked: Hyprland.refreshMonitors()
                                }
                            }

                            Repeater {
                                model: Hyprland.monitors
                                delegate: SettingCard {
                                    id: monCard
                                    required property var modelData
                                    readonly property var mon: modelData

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        Column {
                                            Layout.fillWidth: true
                                            Text {
                                                text: monCard.mon.name + (monCard.mon.focused ? "  (Primary)" : "")
                                                font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                                                color: Theme.textPrimary
                                            }
                                            Text {
                                                text: monCard.mon.width + " × " + monCard.mon.height + "  •  Position " + monCard.mon.x + ", " + monCard.mon.y + "  •  Scale " + monCard.mon.scale.toFixed(2)
                                                font.family: Theme.fontFamily; font.pixelSize: 11
                                                color: Theme.textSecondary
                                            }
                                        }

                                        FluentComboBox {
                                            implicitWidth: 112
                                            model: settingsWin.scaleOptions
                                            currentIndex: settingsWin.indexForValue(settingsWin.scaleOptions, monCard.mon.scale, 0.05)
                                            onActivated: (idx, val) => {
                                                ShellState.hyprEval("hl.monitor({ output = " + ShellState.luaQuote(monCard.mon.name) + ", mode = \"preferred\", position = " + ShellState.luaQuote(monCard.mon.x + "x" + monCard.mon.y) + ", scale = " + Number(val) + " })")
                                                Hyprland.refreshMonitors()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // === PAGE 3: EFFECTS & PERFORMANCE ===
                        ColumnLayout {
                            visible: ShellState.settingsPage === "effects"
                            Layout.fillWidth: true
                            spacing: 14

                            Text {
                                text: "Effects & Performance"
                                font.family: Theme.fontFamily; font.pixelSize: 22; font.weight: Font.SemiBold
                                color: Theme.textPrimary
                            }

                            SettingCard {
                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Game Mode"
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Disable Hyprland blur, shadows, and animations for maximum FPS"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        checked: ShellState.gameMode
                                        onToggled: (next) => {
                                            ShellState.gameMode = next
                                            ShellState.applyCompositorEffects()
                                        }
                                    }
                                }
                            }

                            SettingCard {
                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Acrylic blur radius"
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Controls frosted glass spread behind all Win11 flyouts"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentComboBox {
                                        implicitWidth: 164
                                        model: settingsWin.blurOptions
                                        currentIndex: settingsWin.indexForValue(settingsWin.blurOptions, ShellState.blurSize)
                                        onActivated: (idx, val) => {
                                            ShellState.blurSize = val
                                            ShellState.applyCompositorEffects()
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Window corner radius"
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Hyprland window rounding (Windows 11 default is 8 px)"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentComboBox {
                                        implicitWidth: 164
                                        model: settingsWin.roundingOptions
                                        currentIndex: settingsWin.indexForValue(settingsWin.roundingOptions, ShellState.windowRounding)
                                        onActivated: (idx, val) => {
                                            ShellState.windowRounding = val
                                            ShellState.applyCompositorEffects()
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Night light color temperature"
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Applied via hyprsunset when Night light is enabled in Action Centre"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentComboBox {
                                        implicitWidth: 164
                                        model: settingsWin.nightTempOptions
                                        currentIndex: settingsWin.indexForValue(settingsWin.nightTempOptions, ShellState.nightLightTemp)
                                        onActivated: (idx, val) => {
                                            ShellState.nightLightTemp = val
                                            ShellState.settingsChangedByUser()
                                            if (ShellState.nightLight) {
                                                Quickshell.execDetached(["sh", "-c", "pkill hyprsunset 2>/dev/null; hyprsunset -t \"$1\" &", "_", val.toString()])
                                            }
                                        }
                                    }
                                }
                            }
                            SettingCard {
                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Windows 11 system sounds"
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Soft Fluent audio cues for notifications, AC power, lock/unlock, and Focus sessions"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        checked: ShellState.soundsEnabled
                                        onToggled: (next) => ShellState.setSoundsEnabled(next)
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "Volume step feedback sound"
                                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                            color: Theme.textPrimary
                                        }
                                        Text {
                                            text: "Play a brief tactile blip when adjusting volume via media keys"
                                            font.family: Theme.fontFamily; font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }
                                    }
                                    FluentToggleSwitch {
                                        enabled: ShellState.soundsEnabled
                                        checked: ShellState.volumeSoundEnabled
                                        onToggled: (next) => ShellState.setVolumeSoundEnabled(next)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "System sound volume"
                                        font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                        color: Theme.textPrimary
                                    }

                                    FluentComboBox {
                                        implicitWidth: 148
                                        model: settingsWin.soundVolumeOptions
                                        currentIndex: settingsWin.indexForValue(settingsWin.soundVolumeOptions, ShellState.soundVolume, 0.08)
                                        onActivated: (idx, val) => {
                                            ShellState.setSoundVolume(val)
                                            ShellState.playSound("volume", true)
                                        }
                                    }

                                    FluentButton {
                                        icon: "󰕾"
                                        text: "Test chime"
                                        tooltip: "Preview notification chime"
                                        onClicked: ShellState.playSound("notification", true)
                                    }
                                }
                            }
                        }

                        // === PAGE 4: SHORTCUTS & SYSTEM ===
                        ColumnLayout {
                            visible: ShellState.settingsPage === "about"
                            Layout.fillWidth: true
                            spacing: 14

                            Text {
                                text: "Shortcuts & System"
                                font.family: Theme.fontFamily; font.pixelSize: 22; font.weight: Font.SemiBold
                                color: Theme.textPrimary
                            }

                            SettingCard {
                                Repeater {
                                    model: [
                                        { k: "Win",                   v: "Start Menu (Pinned, All Apps & Recommended)" },
                                        { k: "Win + A",               v: "Action Centre & Sub-Pages" },
                                        { k: "Win + N",               v: "Notification Centre & Calendar" },
                                        { k: "Win + W",               v: "Widgets Board (Weather, Stats & Notes)" },
                                        { k: "Win + V / .",           v: "Clipboard, Emoji, Kaomoji & Symbols" },
                                        { k: "Win + Tab",             v: "Task View & Virtual Desktops" },
                                        { k: "Alt + Tab",             v: "MRU Live Window Switcher" },
                                        { k: "Win + Z",               v: "Snap Layouts" },
                                        { k: "Print Screen",          v: "Full Screenshot (Save + Copy)" },
                                        { k: "Win + Shift + S",       v: "Snipping Tool & Recorder" },
                                        { k: "Alt + Space / Win + R", v: "PowerToys Run / Command Palette" },
                                        { k: "Win + I",               v: "Settings" },
                                        { k: "Ctrl + Shift + Esc",    v: "Task Manager" },
                                        { k: "Win + Shift + F",       v: "Start / Stop Focus Session" },
                                        { k: "Win + Shift + O",       v: "PowerToys Text Extractor (Screen OCR)" },
                                        { k: "Win + Shift + K",       v: "Toggle Keep Awake (Caffeine)" },
                                        { k: "Win + = / - / 0",       v: "Screen Magnifier Zoom In / Out / Reset" },
                                        { k: "Win + L",               v: "Lock Screen" }
                                    ]
                                    delegate: RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Text {
                                            text: modelData.v
                                            Layout.fillWidth: true
                                            font.family: Theme.fontFamily; font.pixelSize: 12
                                            color: Theme.textPrimary
                                        }
                                        Rectangle {
                                            implicitWidth: kTxt.implicitWidth + 14; implicitHeight: 22; radius: 4
                                            color: Theme.inputBg; border.width: 1; border.color: Theme.divider
                                            Text {
                                                id: kTxt; anchors.centerIn: parent
                                                text: modelData.k
                                                font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium
                                                color: Theme.accent
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

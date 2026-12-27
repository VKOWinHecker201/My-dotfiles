import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: snapWin
    visible: ShellState.snapOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "win11-snap"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    readonly property int outerGap: 10
    readonly property int innerGap: 10

    property int selectedLayout: -1
    property int hoveredLayout: -1
    property int hoveredZone: -1

    onVisibleChanged: {
        if (visible) {
            selectedLayout = -1
            hoveredLayout = -1
            hoveredZone = -1
            keyCatcher.forceActiveFocus()
        }
    }

    readonly property var layouts: [
        {
            name: "50 / 50 Split",
            zones: [
                { x: 0.0, y: 0.0, w: 0.5, h: 1.0 },
                { x: 0.5, y: 0.0, w: 0.5, h: 1.0 }
            ]
        },
        {
            name: "65 / 35 Split",
            zones: [
                { x: 0.0,  y: 0.0, w: 0.65, h: 1.0 },
                { x: 0.65, y: 0.0, w: 0.35, h: 1.0 }
            ]
        },
        {
            name: "Three Columns",
            zones: [
                { x: 0.0,   y: 0.0, w: 1 / 3, h: 1.0 },
                { x: 1 / 3, y: 0.0, w: 1 / 3, h: 1.0 },
                { x: 2 / 3, y: 0.0, w: 1 / 3, h: 1.0 }
            ]
        },
        {
            name: "Left + Right Split",
            zones: [
                { x: 0.0, y: 0.0, w: 0.5, h: 1.0 },
                { x: 0.5, y: 0.0, w: 0.5, h: 0.5 },
                { x: 0.5, y: 0.5, w: 0.5, h: 0.5 }
            ]
        },
        {
            name: "Four Quadrants",
            zones: [
                { x: 0.0, y: 0.0, w: 0.5, h: 0.5 },
                { x: 0.5, y: 0.0, w: 0.5, h: 0.5 },
                { x: 0.0, y: 0.5, w: 0.5, h: 0.5 },
                { x: 0.5, y: 0.5, w: 0.5, h: 0.5 }
            ]
        },
        {
            name: "Focus Center",
            zones: [
                { x: 0.0,  y: 0.0, w: 0.25, h: 1.0 },
                { x: 0.25, y: 0.0, w: 0.50, h: 1.0 },
                { x: 0.75, y: 0.0, w: 0.25, h: 1.0 }
            ]
        }
    ]

    readonly property var previewRect: {
        let li = hoveredLayout
        let zi = hoveredZone
        if (li < 0 && selectedLayout >= 0) {
            li = selectedLayout
            zi = 0
        }
        if (li < 0 || zi < 0 || li >= layouts.length || zi >= layouts[li].zones.length) {
            return null
        }
        return computeZoneGeometry(layouts[li].zones[zi])
    }

    function computeZoneGeometry(zone) {
        const mon = Hyprland.focusedMonitor
        const ipc = (mon && mon.lastIpcObject) ? mon.lastIpcObject : null

        const scale = (mon && mon.scale > 0) ? mon.scale : 1.0
        const transform = ipc ? (ipc.transform || 0) : 0
        const rotated = (transform % 2) === 1

        const rawW = mon ? mon.width : snapWin.width
        const rawH = mon ? mon.height : snapWin.height
        const monW = Math.round((rotated ? rawH : rawW) / scale)
        const monH = Math.round((rotated ? rawW : rawH) / scale)
        const monX = mon ? mon.x : 0
        const monY = mon ? mon.y : 0

        const res = (ipc && ipc.reserved && ipc.reserved.length === 4)
            ? ipc.reserved
            : [0, 0, 0, 48]

        const workX = res[0] + outerGap
        const workY = res[1] + outerGap
        const workW = Math.max(100, monW - res[0] - res[2] - outerGap * 2)
        const workH = Math.max(100, monH - res[1] - res[3] - outerGap * 2)

        const padL = zone.x > 0.001 ? innerGap / 2 : 0
        const padR = (zone.x + zone.w) < 0.999 ? innerGap / 2 : 0
        const padT = zone.y > 0.001 ? innerGap / 2 : 0
        const padB = (zone.y + zone.h) < 0.999 ? innerGap / 2 : 0

        const localX = Math.round(workX + zone.x * workW + padL)
        const localY = Math.round(workY + zone.y * workH + padT)
        const w = Math.round(zone.w * workW - padL - padR)
        const h = Math.round(zone.h * workH - padT - padB)

        return {
            localX: localX,
            localY: localY,
            globalX: monX + localX,
            globalY: monY + localY,
            w: w,
            h: h
        }
    }

    function applySnap(layoutIdx, zoneIdx) {
        if (layoutIdx < 0 || layoutIdx >= layouts.length) return
        const zones = layouts[layoutIdx].zones
        if (zoneIdx < 0 || zoneIdx >= zones.length) return

        const addr = ShellState.snapTargetAddress
        if (!addr) {
            ShellState.closeAll()
            return
        }

        const g = computeZoneGeometry(zones[zoneIdx])
        const winArg = ShellState.luaQuote("address:" + addr)
        const stmts = []
        if (ShellState.snapTargetFullscreen) {
            stmts.push("hl.dispatch(hl.dsp.window.fullscreen_state({ window = " + winArg + ", action = \"set\", internal = 0, client = 0 }))")
        }
        stmts.push("hl.dispatch(hl.dsp.window.float({ window = " + winArg + ", action = \"on\" }))")
        stmts.push("hl.dispatch(hl.dsp.window.resize({ window = " + winArg + ", x = " + g.w + ", y = " + g.h + ", relative = false }))")
        stmts.push("hl.dispatch(hl.dsp.window.move({ window = " + winArg + ", x = " + g.globalX + ", y = " + g.globalY + ", relative = false }))")
        stmts.push("hl.dispatch(hl.dsp.focus({ window = " + winArg + " }))")

        ShellState.closeAll()
        ShellState.hyprEval(stmts.join("; "))
    }

    function retileTarget() {
        const addr = ShellState.snapTargetAddress
        ShellState.closeAll()
        if (!addr) return
        const winArg = ShellState.luaQuote("address:" + addr)
        ShellState.hyprEval(
            "hl.dispatch(hl.dsp.window.float({ window = " + winArg + ", action = \"off\" })); " +
            "hl.dispatch(hl.dsp.focus({ window = " + winArg + " }))"
        )
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                ShellState.closeAll()
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Backspace && snapWin.selectedLayout >= 0) {
                snapWin.selectedLayout = -1
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_T) {
                snapWin.retileTarget()
                event.accepted = true
                return
            }
            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && snapWin.selectedLayout >= 0) {
                snapWin.applySnap(snapWin.selectedLayout, 0)
                event.accepted = true
                return
            }
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6) {
                const idx = event.key - Qt.Key_1
                if (snapWin.selectedLayout < 0) {
                    if (idx < snapWin.layouts.length) {
                        snapWin.selectedLayout = idx
                    }
                } else {
                    const zones = snapWin.layouts[snapWin.selectedLayout].zones
                    if (idx < zones.length) {
                        snapWin.applySnap(snapWin.selectedLayout, idx)
                    }
                }
                event.accepted = true
            }
        }

        // --- LIVE DESKTOP GHOST PREVIEW ---
        Rectangle {
            id: ghostPreview
            visible: snapWin.previewRect !== null
            x: snapWin.previewRect ? snapWin.previewRect.localX : 0
            y: snapWin.previewRect ? snapWin.previewRect.localY : 0
            width: snapWin.previewRect ? snapWin.previewRect.w : 0
            height: snapWin.previewRect ? snapWin.previewRect.h : 0
            radius: Theme.radiusCard
            color: Theme.accentSoft
            border.width: 2
            border.color: Theme.accent

            Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }

        // --- TOP-RIGHT WINUI 3 SNAP LAYOUTS FLYOUT ---
        AcrylicSurface {
            id: flyout
            anchors {
                top: parent.top
                right: parent.right
                topMargin: 18
                rightMargin: 18
            }
            width: 396
            height: flyoutCol.implicitHeight
            cornerRadius: Theme.radiusFlyout
            elevated: true

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: flyoutCol
                width: parent.width
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 18
                    Layout.rightMargin: 18
                    Layout.topMargin: 14
                    Layout.bottomMargin: 10
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Snap  •  " + ShellState.snapTargetTitle
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }

                    Text {
                        text: snapWin.selectedLayout < 0 ? "Keys 1–6" : "Zone 1–" + snapWin.layouts[snapWin.selectedLayout].zones.length
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.accent
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.bottomMargin: 16
                    columns: 3
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: snapWin.layouts
                        delegate: Item {
                            id: layoutCard
                            required property var modelData
                            required property int index

                            readonly property bool isLocked: snapWin.selectedLayout === index
                            readonly property bool isDimmed: snapWin.selectedLayout >= 0 && !isLocked

                            Layout.fillWidth: true
                            implicitHeight: 68
                            opacity: isDimmed ? 0.35 : 1.0
                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            Item {
                                id: miniScreen
                                anchors.fill: parent

                                Repeater {
                                    model: layoutCard.modelData.zones
                                    delegate: Item {
                                        required property var modelData
                                        required property int index

                                        readonly property int pad: 2
                                        readonly property bool isHovered:
                                            snapWin.hoveredLayout === layoutCard.index &&
                                            snapWin.hoveredZone === index

                                        x: Math.round(modelData.x * miniScreen.width) + pad
                                        y: Math.round(modelData.y * miniScreen.height) + pad
                                        width: Math.round(modelData.w * miniScreen.width) - pad * 2
                                        height: Math.round(modelData.h * miniScreen.height) - pad * 2

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: Theme.radiusControl
                                            color: isHovered ? Theme.accent
                                                 : (layoutCard.isLocked ? Theme.cardSelected : Theme.cardHover)
                                            border.width: 1
                                            border.color: isHovered ? Theme.accent
                                                        : (layoutCard.isLocked ? Theme.accent : Theme.strokeOuter)

                                            Behavior on color { ColorAnimation { duration: 90 } }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: layoutCard.isLocked
                                                text: (index + 1).toString()
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                                color: isHovered ? Theme.accentText : Theme.textPrimary
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onEntered: {
                                                snapWin.hoveredLayout = layoutCard.index
                                                snapWin.hoveredZone = index
                                            }
                                            onExited: {
                                                if (snapWin.hoveredLayout === layoutCard.index && snapWin.hoveredZone === index) {
                                                    snapWin.hoveredLayout = -1
                                                    snapWin.hoveredZone = -1
                                                }
                                            }
                                            onClicked: snapWin.applySnap(layoutCard.index, index)
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: snapWin.selectedLayout < 0
                                anchors { top: parent.top; left: parent.left; margins: -3 }
                                width: 18; height: 18; radius: 4
                                color: Theme.badgeBg
                                border.width: 1; border.color: Theme.strokeOuter

                                Text {
                                    anchors.centerIn: parent
                                    text: (layoutCard.index + 1).toString()
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    color: Theme.footerBg

                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right }
                        height: 1; color: Theme.divider
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }

                        Rectangle {
                            implicitWidth: retileRow.implicitWidth + 16
                            implicitHeight: 28
                            radius: Theme.radiusControl
                            color: retileMa.containsMouse ? Theme.cardHover : Theme.cardBg
                            border.width: 1; border.color: Theme.strokeOuter

                            RowLayout {
                                id: retileRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: "󰕰"
                                    font.family: Theme.iconFont; font.pixelSize: 13
                                    color: Theme.accent
                                }
                                Text {
                                    text: "Re-tile window (T)"
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: retileMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: snapWin.retileTarget()
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: snapWin.selectedLayout >= 0 ? "Backspace: back" : "Esc: cancel"
                            font.family: Theme.fontFamily; font.pixelSize: 11
                            color: Theme.textTertiary
                        }
                    }
                }
            }
        }
    }
}

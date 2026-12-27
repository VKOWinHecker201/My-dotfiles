import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire

Scope {
    id: taskbarScope
    required property var notifServer

    PwObjectTracker {
        objects: [ Pipewire.defaultAudioSink ]
    }

    SystemClock {
        id: sysClock
        precision: SystemClock.Minutes
    }

    readonly property var dockItems: {
        const groups = {}
        const runningOrder = []

        const allWins = [...ToplevelManager.toplevels.values]
        for (let win of allWins) {
            if (!win) continue
            const entry = DesktopEntries.byId(win.appId) || DesktopEntries.heuristicLookup(win.appId)
            const key = entry ? entry.id : (win.appId || "unknown").toLowerCase().replace(/\.desktop$/, "")
            if (!groups[key]) {
                groups[key] = { key: key, entry: entry, windows: [] }
                runningOrder.push(key)
            }
            groups[key].windows.push(win)
        }

        const result = []
        const seen = {}

        for (let pinId of ShellState.pinnedApps) {
            const entry = DesktopEntries.byId(pinId) || DesktopEntries.heuristicLookup(pinId)
            const key = entry ? entry.id : pinId.toLowerCase().replace(/\.desktop$/, "")
            if (seen[key]) continue
            seen[key] = true

            const grp = groups[key]
            const wins = grp ? grp.windows : []
            const resolvedEntry = entry || (grp ? grp.entry : null)

            result.push({
                key: key,
                pinned: true,
                entry: resolvedEntry,
                name: resolvedEntry ? resolvedEntry.name : key,
                icon: resolvedEntry ? resolvedEntry.icon : (wins.length > 0 ? wins[0].appId : key),
                windows: wins,
                running: wins.length > 0,
                active: wins.some(w => w.activated)
            })
        }

        for (let key of runningOrder) {
            if (seen[key]) continue
            seen[key] = true
            const grp = groups[key]
            const wins = grp.windows
            const resolvedEntry = grp.entry

            result.push({
                key: key,
                pinned: false,
                entry: resolvedEntry,
                name: resolvedEntry ? resolvedEntry.name : (wins[0].title || wins[0].appId || key),
                icon: resolvedEntry ? resolvedEntry.icon : wins[0].appId,
                windows: wins,
                running: true,
                active: wins.some(w => w.activated)
            })
        }

        return result
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: taskbar
            required property var modelData
            readonly property int index: (Quickshell.screens.length > 0 && Quickshell.screens[0] === modelData) ? 0 : 1
            screen: modelData

            readonly property var hyprMonitor: Hyprland.monitorFor(screen)
            readonly property var activeWs: hyprMonitor ? hyprMonitor.activeWorkspace : null
            readonly property bool workspaceHasWindows: {
                if (!activeWs) return false
                return [...Hyprland.toplevels.values].some(
                    t => t && t.workspace && t.workspace.id === activeWs.id
                )
            }

            readonly property bool anyPopupOpen:
                ShellState.startOpen || ShellState.actionOpen || ShellState.notifOpen ||
                ShellState.widgetsOpen || ShellState.clipboardOpen || hoverPreview.visible ||
                contextMenu.visible || trayOverflow.visible

            property bool barHovered: false
            property bool _iconHovered: false
            property var _pendingHoverItem: null
            property real _pendingHoverX: 0
            property real _pendingHoverW: 40

            readonly property bool isHidden:
                ShellState.taskbarAutoHide && workspaceHasWindows && !barHovered && !anyPopupOpen

            anchors {
                bottom: true
                left: true
                right: true
            }
            implicitHeight: 48
            exclusiveZone: ShellState.taskbarAutoHide ? 0 : 48
            color: "transparent"

            mask: Region {
                item: taskbar.isHidden ? edgeSensor : barBody
            }

            WlrLayershell.namespace: "win11-taskbar"
            WlrLayershell.layer: WlrLayer.Top

            // Native Wayland IdleInhibitor (Keep Awake / Caffeine) attached to primary taskbar surface
            IdleInhibitor {
                window: taskbar
                enabled: taskbar.index === 0 && ShellState.keepAwake
            }

            Timer {
                id: hideDelayTimer
                interval: 380
                repeat: false
                onTriggered: {
                    if (!edgeHover.hovered && !bodyHover.hovered && !taskbar._iconHovered) {
                        taskbar.barHovered = false
                    }
                }
            }

            Timer {
                id: previewOpenTimer
                interval: 220
                repeat: false
                onTriggered: {
                    if (taskbar._iconHovered && !contextMenu.visible && !trayOverflow.visible && taskbar._pendingHoverItem) {
                        hoverPreview.showFor(taskbar._pendingHoverItem, taskbar._pendingHoverX, taskbar._pendingHoverW)
                    }
                }
            }

            Timer {
                id: previewCloseTimer
                interval: 220
                repeat: false
                onTriggered: {
                    if (!taskbar._iconHovered && !hoverPreview.hovered) {
                        hoverPreview.hidePreview()
                    }
                }
            }

            Connections {
                target: ShellState
                function onStartOpenChanged()     { if (ShellState.startOpen)     { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onActionOpenChanged()    { if (ShellState.actionOpen)    { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onNotifOpenChanged()     { if (ShellState.notifOpen)     { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onWidgetsOpenChanged()   { if (ShellState.widgetsOpen)   { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onTaskViewOpenChanged()  { if (ShellState.taskViewOpen)  { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onClipboardOpenChanged() { if (ShellState.clipboardOpen) { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onSnipOpenChanged()      { if (ShellState.snipOpen)      { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
                function onPaletteOpenChanged()   { if (ShellState.paletteOpen)   { hoverPreview.hidePreview(); contextMenu.closeMenu(); trayOverflow.closePopup() } }
            }

            TaskbarPreview {
                id: hoverPreview
                hostWindow: taskbar
                onHoveredChanged: {
                    if (!hovered && !taskbar._iconHovered) previewCloseTimer.restart()
                    else if (hovered) previewCloseTimer.stop()
                }
            }

            TaskbarContextMenu {
                id: contextMenu
                hostWindow: taskbar
            }

            TrayOverflow {
                id: trayOverflow
                hostWindow: taskbar
            }

            Item {
                id: edgeSensor
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 3

                HoverHandler {
                    id: edgeHover
                    onHoveredChanged: {
                        if (hovered) {
                            hideDelayTimer.stop()
                            taskbar.barHovered = true
                        } else {
                            hideDelayTimer.restart()
                        }
                    }
                }
            }

            Rectangle {
                id: barBody
                anchors.fill: parent
                color: Theme.taskbarBg
                Behavior on color { ColorAnimation { duration: 180 } }

                transform: Translate {
                    y: taskbar.isHidden ? 48 : 0
                    Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }

                HoverHandler {
                    id: bodyHover
                    onHoveredChanged: {
                        if (hovered) {
                            hideDelayTimer.stop()
                            taskbar.barHovered = true
                        } else {
                            hideDelayTimer.restart()
                        }
                    }
                }

                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 1
                    color: Theme.strokeOuter
                }

                RowLayout {
                    id: wsStrip
                    visible: ShellState.taskbarAlign !== "left"
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 10 }
                    spacing: 6

                    Rectangle {
                        implicitHeight: 36
                        implicitWidth: wPillRow.implicitWidth + 16
                        radius: Theme.radiusControl
                        color: ShellState.widgetsOpen ? Theme.cardHover
                             : (wPillMa.containsMouse ? Theme.cardBg : "transparent")

                        RowLayout {
                            id: wPillRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: ShellState.weatherIcon
                                font.family: Theme.iconFont; font.pixelSize: 16
                                color: Theme.accent
                            }
                            Text {
                                visible: ShellState.weatherTemp.length > 0
                                text: ShellState.weatherTemp
                                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }
                        MouseArea {
                            id: wPillMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: ShellState.toggleWidgets()
                        }
                    }

                    Rectangle {
                        implicitWidth: 1; implicitHeight: 18; color: Theme.divider
                    }

                    RowLayout {
                        spacing: 4
                        Repeater {
                            model: Hyprland.workspaces
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isActive: modelData.focused
                                implicitWidth: isActive ? 28 : 24
                                implicitHeight: 28
                                radius: Theme.radiusControl
                                color: isActive ? Theme.cardHover : (wsMouse.containsMouse ? Theme.cardBg : "transparent")

                                Behavior on implicitWidth { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.id
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: isActive ? Font.DemiBold : Font.Normal
                                    color: isActive ? Theme.accent : Theme.textSecondary
                                }

                                MouseArea {
                                    id: wsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: ShellState.hyprEval("hl.dispatch(hl.dsp.focus({ workspace = " + modelData.id + " }))")
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    id: mainDock
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: ShellState.taskbarAlign === "center" ? parent.horizontalCenter : undefined
                    anchors.left: ShellState.taskbarAlign === "left" ? parent.left : undefined
                    anchors.leftMargin: ShellState.taskbarAlign === "left" ? 10 : 0
                    spacing: 4

                    Rectangle {
                        implicitWidth: 40; implicitHeight: 40; radius: Theme.radiusControl
                        color: ShellState.startOpen ? Theme.cardHover
                             : (startMouse.containsMouse ? Theme.cardBg : "transparent")

                        Grid {
                            anchors.centerIn: parent
                            columns: 2; spacing: 2
                            scale: startMouse.pressed ? 0.88 : 1.0
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Repeater {
                                model: 4
                                Rectangle { width: 9; height: 9; radius: 1.5; color: Theme.accent }
                            }
                        }

                        MouseArea {
                            id: startMouse
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: ShellState.toggleStart()
                        }
                    }

                    Rectangle {
                        implicitWidth: 40; implicitHeight: 40; radius: Theme.radiusControl
                        color: ShellState.taskViewOpen ? Theme.cardHover
                             : (tvMouse.containsMouse ? Theme.cardBg : "transparent")

                        Item {
                            anchors.centerIn: parent
                            width: 20; height: 16
                            scale: tvMouse.pressed ? 0.88 : 1.0
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Rectangle {
                                x: 0; y: 3; width: 12; height: 11; radius: 2
                                color: "transparent"
                                border.width: 1.5
                                border.color: ShellState.taskViewOpen ? Theme.accent : Theme.textSecondary
                            }
                            Rectangle {
                                x: 6; y: 0; width: 14; height: 13; radius: 2
                                color: Theme.taskbarBg
                                border.width: 1.5
                                border.color: ShellState.taskViewOpen ? Theme.accent : Theme.textPrimary
                            }
                        }

                        MouseArea {
                            id: tvMouse
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: ShellState.toggleTaskView()
                        }
                    }

                    Rectangle {
                        visible: ShellState.taskbarAlign === "left"
                        implicitWidth: 40; implicitHeight: 40; radius: Theme.radiusControl
                        color: ShellState.widgetsOpen ? Theme.cardHover
                             : (wBtnMa.containsMouse ? Theme.cardBg : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: ShellState.weatherIcon
                            font.family: Theme.iconFont; font.pixelSize: 18
                            color: Theme.accent
                        }
                        MouseArea {
                            id: wBtnMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: ShellState.toggleWidgets()
                        }
                    }

                    Repeater {
                        model: taskbarScope.dockItems
                        delegate: Rectangle {
                            id: appBtn
                            required property var modelData

                            implicitWidth: 40; implicitHeight: 40; radius: Theme.radiusControl
                            color: modelData.active ? Theme.cardHover
                                 : (appMouse.containsMouse ? Theme.cardBg
                                 : (modelData.windows.length > 1 ? Theme.cardPressed : "transparent"))
                            border.width: modelData.active ? 1 : 0
                            border.color: Theme.divider

                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: 24
                                scale: appMouse.pressed ? 0.86 : 1.0
                                Behavior on scale { NumberAnimation { duration: 85 } }
                                source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                            }

                            Row {
                                visible: modelData.running
                                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 2 }
                                spacing: 2

                                Rectangle {
                                    height: 3
                                    width: modelData.active ? 16 : 6
                                    radius: 1.5
                                    color: modelData.active ? Theme.accent : Theme.textTertiary
                                    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    visible: modelData.windows.length > 1
                                    height: 3; width: 3; radius: 1.5
                                    color: modelData.active ? Theme.accent : Theme.textTertiary
                                }
                            }

                            MouseArea {
                                id: appMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                                onEntered: {
                                    taskbar._iconHovered = true
                                    previewCloseTimer.stop()
                                    if (modelData.running && !contextMenu.visible && !trayOverflow.visible) {
                                        const pos = appBtn.mapToItem(taskbar.contentItem, 0, 0)
                                        taskbar._pendingHoverItem = modelData
                                        taskbar._pendingHoverX = pos.x
                                        taskbar._pendingHoverW = appBtn.width
                                        if (hoverPreview.visible) hoverPreview.showFor(modelData, pos.x, appBtn.width)
                                        else previewOpenTimer.restart()
                                    } else {
                                        previewOpenTimer.stop()
                                        hoverPreview.hidePreview()
                                    }
                                }

                                onExited: {
                                    taskbar._iconHovered = false
                                    previewOpenTimer.stop()
                                    previewCloseTimer.restart()
                                }

                                onClicked: (mouse) => {
                                    const pos = appBtn.mapToItem(taskbar.contentItem, 0, 0)
                                    if (mouse.button === Qt.RightButton) {
                                        previewOpenTimer.stop()
                                        hoverPreview.hidePreview()
                                        trayOverflow.closePopup()
                                        contextMenu.openFor(modelData, pos.x, appBtn.width)
                                        return
                                    }

                                    contextMenu.closeMenu()
                                    trayOverflow.closePopup()

                                    if (mouse.button === Qt.MiddleButton) {
                                        if (modelData.entry) modelData.entry.execute()
                                        return
                                    }

                                    if (!modelData.running) {
                                        if (modelData.entry) modelData.entry.execute()
                                    } else if (modelData.windows.length === 1) {
                                        ShellState.activateToplevel(modelData.windows[0])
                                        hoverPreview.hidePreview()
                                    } else {
                                        const curIdx = modelData.windows.findIndex(w => w.activated)
                                        const nextIdx = (curIdx + 1) % modelData.windows.length
                                        ShellState.activateToplevel(modelData.windows[nextIdx])
                                        hoverPreview.showFor(modelData, pos.x, appBtn.width)
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 10 }
                    spacing: 4

                    Rectangle {
                        id: trayChevron
                        visible: SystemTray.items.values.length > 0
                        implicitWidth: 28; implicitHeight: 36; radius: Theme.radiusControl
                        color: trayOverflow.visible ? Theme.cardHover
                             : (chevMa.containsMouse ? Theme.cardBg : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: "󰅃"
                            font.family: Theme.iconFont; font.pixelSize: 15
                            color: trayOverflow.visible ? Theme.accent : Theme.textPrimary
                            rotation: trayOverflow.visible ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: chevMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                hoverPreview.hidePreview()
                                contextMenu.closeMenu()
                                const pos = trayChevron.mapToItem(taskbar.contentItem, 0, 0)
                                trayOverflow.toggleAt(pos.x, trayChevron.width)
                            }
                        }
                    }

                    Rectangle {
                        implicitHeight: 36
                        implicitWidth: qsRow.implicitWidth + 16
                        radius: Theme.radiusControl
                        color: ShellState.actionOpen ? Theme.cardHover
                             : (qsMouse.containsMouse ? Theme.cardBg : "transparent")

                        RowLayout {
                            id: qsRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                visible: ShellState.keepAwake
                                font.family: Theme.iconFont; font.pixelSize: 14
                                color: Theme.accent
                                text: "󰅶"
                            }
                            Text {
                                font.family: Theme.iconFont; font.pixelSize: 14
                                color: Theme.textPrimary
                                text: ShellState.wifiEnabled ? "󰤨" : "󰤭"
                            }
                            Text {
                                font.family: Theme.iconFont; font.pixelSize: 14
                                color: Theme.textPrimary
                                readonly property var sink: Pipewire.defaultAudioSink
                                text: (!sink || !sink.audio || sink.audio.muted) ? "󰝟"
                                    : (sink.audio.volume > 0.5 ? "󰕾" : "󰖀")
                            }
                        }

                        MouseArea {
                            id: qsMouse
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: ShellState.toggleAction()
                        }
                    }

                    // Active Focus / Break Countdown Pill
                    Rectangle {
                        visible: ShellState.focusActive
                        implicitHeight: 30
                        implicitWidth: focusPillRow.implicitWidth + 16
                        radius: 15
                        color: ShellState.focusPaused ? Theme.cardBg
                             : (ShellState.focusOnBreak ? "#2634D399" : Theme.accentSoft)
                        border.width: 1
                        border.color: ShellState.focusPaused ? Theme.strokeOuter
                                    : (ShellState.focusOnBreak ? "#34D399" : Theme.accent)

                        RowLayout {
                            id: focusPillRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: ShellState.focusPaused ? "󰏤" : (ShellState.focusOnBreak ? "󰅶" : "󰔟")
                                font.family: Theme.iconFont; font.pixelSize: 13
                                color: ShellState.focusOnBreak ? "#34D399" : Theme.accent
                            }
                            Text {
                                text: ShellState.formatFocusRemaining()
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.MiddleButton) ShellState.togglePauseFocus()
                                else ShellState.toggleNotif()
                            }
                        }
                    }

                    Rectangle {
                        implicitHeight: 36
                        implicitWidth: clockRow.implicitWidth + 16
                        radius: Theme.radiusControl
                        color: ShellState.notifOpen ? Theme.cardHover
                             : (clkMouse.containsMouse ? Theme.cardBg : "transparent")

                        RowLayout {
                            id: clockRow
                            anchors.centerIn: parent
                            spacing: 8

                            Column {
                                Text {
                                    anchors.right: parent.right
                                    text: Qt.formatTime(sysClock.date, "h:mm AP")
                                    font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                    color: Theme.textPrimary
                                }
                                Text {
                                    anchors.right: parent.right
                                    text: Qt.formatDate(sysClock.date, "M/d/yyyy")
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                    color: Theme.textSecondary
                                }
                            }

                            Rectangle {
                                id: notifBadge
                                readonly property int count: taskbarScope.notifServer.trackedNotifications.values.length
                                implicitWidth: 18; implicitHeight: 18; radius: 9
                                color: count > 0 ? Theme.accent : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: notifBadge.count > 0 ? notifBadge.count : (ShellState.dndEnabled ? "󰂛" : "󰂚")
                                    font.family: notifBadge.count > 0 ? Theme.fontFamily : Theme.iconFont
                                    font.pixelSize: notifBadge.count > 0 ? 10 : 14
                                    font.weight: Font.Bold
                                    color: notifBadge.count > 0 ? Theme.accentText : Theme.textSecondary
                                }
                            }
                        }

                        MouseArea {
                            id: clkMouse
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: ShellState.toggleNotif()
                        }
                    }
                }
            }
        }
    }
}

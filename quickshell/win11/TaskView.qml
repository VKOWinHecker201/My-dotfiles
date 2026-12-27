import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: taskViewWin
    visible: ShellState.taskViewOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "win11-taskview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property int inspectedWorkspaceId: 1

    onVisibleChanged: {
        if (visible) {
            Hyprland.refreshWorkspaces()
            Hyprland.refreshToplevels()
            inspectedWorkspaceId = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
            keyCatcher.forceActiveFocus()
        }
    }

    readonly property var desktopList: {
        const list = [...Hyprland.workspaces.values].filter(w => w && w.id > 0)
        list.sort((a, b) => a.id - b.id)
        return list
    }

    readonly property var inspectedWindows: {
        return [...Hyprland.toplevels.values].filter(
            t => t && t.wayland && t.workspace && t.workspace.id === inspectedWorkspaceId
        )
    }

    function nextWorkspaceId() {
        let maxId = 0
        for (let ws of desktopList) {
            if (ws.id > maxId) maxId = ws.id
        }
        return maxId + 1
    }

    function createNewDesktop() {
        const newId = nextWorkspaceId()
        ShellState.hyprEval("hl.dispatch(hl.dsp.focus({ workspace = " + newId + " }))")
        inspectedWorkspaceId = newId
        ShellState.closeAll()
    }

    function moveWindowToNextDesktop(win) {
        if (!win || !win.address) return
        const ids = desktopList.map(w => w.id)
        const currentPos = ids.indexOf(inspectedWorkspaceId)
        const targetId = (currentPos >= 0 && currentPos + 1 < ids.length)
            ? ids[currentPos + 1]
            : nextWorkspaceId()
        const addr = win.address.startsWith("0x") ? win.address : ("0x" + win.address)
        ShellState.hyprEval("hl.dispatch(hl.dsp.window.move({ workspace = " + targetId + ", follow = false, window = " + ShellState.luaQuote("address:" + addr) + " }))")
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
    }

    Rectangle {
        id: keyCatcher
        anchors.fill: parent
        color: Theme.scrimBg
        focus: true

        Keys.onEscapePressed: ShellState.closeAll()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // --- TOP HEADER BAR ---
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 44
                Layout.rightMargin: 44
                Layout.topMargin: 28
                Layout.bottomMargin: 12

                Text {
                    text: "Desktop " + taskViewWin.inspectedWorkspaceId
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }

                Text {
                    text: "  •  " + taskViewWin.inspectedWindows.length + (taskViewWin.inspectedWindows.length === 1 ? " window" : " windows")
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.textSecondary
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: closeLbl.implicitWidth + 20
                    implicitHeight: 30
                    radius: Theme.radiusControl
                    color: escMa.containsMouse ? Theme.cardHover : Theme.cardBg
                    border.width: 1; border.color: Theme.strokeOuter

                    Text {
                        id: closeLbl
                        anchors.centerIn: parent
                        text: "Esc to close"
                        font.family: Theme.fontFamily; font.pixelSize: 12
                        color: Theme.textSecondary
                    }
                    MouseArea {
                        id: escMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: ShellState.closeAll()
                    }
                }
            }

            // --- MAIN ZONE: OPEN WINDOWS GRID ---
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 44
                Layout.rightMargin: 44
                Layout.bottomMargin: 20

                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: taskViewWin.inspectedWindows.length === 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰍹"
                        font.family: Theme.iconFont; font.pixelSize: 36
                        color: Theme.textTertiary
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No open windows on Desktop " + taskViewWin.inspectedWorkspaceId
                        font.family: Theme.fontFamily; font.pixelSize: 14
                        color: Theme.textSecondary
                    }
                }

                GridView {
                    id: overviewGrid
                    anchors.fill: parent
                    visible: taskViewWin.inspectedWindows.length > 0
                    clip: true
                    readonly property int cols: Math.max(1, Math.min(4, Math.floor(width / 320)))
                    cellWidth: Math.floor(width / cols)
                    cellHeight: Math.min(280, Math.floor(cellWidth * 0.68))
                    model: taskViewWin.inspectedWindows

                    delegate: Item {
                        required property var modelData
                        readonly property var entry: modelData.wayland
                            ? DesktopEntries.heuristicLookup(modelData.wayland.appId)
                            : null

                        width: overviewGrid.cellWidth
                        height: overviewGrid.cellHeight

                        Rectangle {
                            anchors { fill: parent; margins: 10 }
                            radius: Theme.radiusCard
                            color: winMa.containsMouse ? Theme.cardHover : Theme.cardBg
                            border.width: winMa.containsMouse ? 2 : 1
                            border.color: winMa.containsMouse ? Theme.accent : Theme.strokeOuter

                            MouseArea {
                                id: winMa
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (modelData.workspace) modelData.workspace.activate()
                                    if (modelData.wayland) modelData.wayland.activate()
                                    ShellState.closeAll()
                                }
                            }

                            ColumnLayout {
                                anchors { fill: parent; margins: 10 }
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    IconImage {
                                        implicitSize: 18
                                        source: Quickshell.iconPath(
                                            entry ? entry.icon : (modelData.wayland ? modelData.wayland.appId : ""),
                                            "application-x-executable"
                                        )
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title || (entry ? entry.name : "Window")
                                        font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: 24; implicitHeight: 24; radius: 4
                                        visible: winMa.containsMouse || moveMa.containsMouse || xMa.containsMouse
                                        color: moveMa.containsMouse ? Theme.cardHover : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰁕"
                                            font.family: Theme.iconFont; font.pixelSize: 13
                                            color: Theme.textPrimary
                                        }
                                        MouseArea {
                                            id: moveMa
                                            anchors.fill: parent; hoverEnabled: true
                                            onClicked: taskViewWin.moveWindowToNextDesktop(modelData)
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: 24; implicitHeight: 24; radius: 4
                                        visible: winMa.containsMouse || moveMa.containsMouse || xMa.containsMouse
                                        color: xMa.containsMouse ? "#E81123" : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰅖"
                                            font.family: Theme.iconFont; font.pixelSize: 12
                                            color: xMa.containsMouse ? "#FFFFFF" : Theme.textPrimary
                                        }
                                        MouseArea {
                                            id: xMa
                                            anchors.fill: parent; hoverEnabled: true
                                            onClicked: {
                                                if (modelData.wayland) modelData.wayland.close()
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: tvThumb
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Theme.radiusControl
                                    color: Theme.thumbBg
                                    clip: true

                                    ScreencopyView {
                                        anchors.centerIn: parent
                                        captureSource: (taskViewWin.visible && modelData.wayland) ? modelData.wayland : null
                                        live: taskViewWin.visible
                                        constraintSize: Qt.size(tvThumb.width, tvThumb.height)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // --- BOTTOM STRIP: WINDOWS 11 VIRTUAL DESKTOPS ---
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 168
                color: Theme.taskbarBg

                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 1; color: Theme.strokeOuter
                }

                MouseArea { anchors.fill: parent }

                Flickable {
                    anchors { fill: parent; leftMargin: 36; rightMargin: 36 }
                    contentWidth: desktopRow.implicitWidth
                    contentHeight: height
                    clip: true

                    RowLayout {
                        id: desktopRow
                        height: parent.height
                        spacing: 18

                        Repeater {
                            model: taskViewWin.desktopList
                            delegate: Column {
                                required property var modelData
                                readonly property bool isInspected: modelData.id === taskViewWin.inspectedWorkspaceId
                                readonly property bool isFocused: modelData.focused
                                readonly property var wsWins: modelData.toplevels ? [...modelData.toplevels.values] : []

                                Layout.alignment: Qt.AlignVCenter
                                spacing: 6

                                Text {
                                    text: "Desktop " + modelData.id
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: isInspected ? Font.DemiBold : Font.Normal
                                    color: isInspected ? Theme.textPrimary : Theme.textSecondary
                                }

                                Rectangle {
                                    width: 196
                                    height: 112
                                    radius: Theme.radiusCard
                                    color: isInspected ? Theme.cardSelected
                                         : (deskMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                                    border.width: isInspected ? 2 : 1
                                    border.color: isInspected ? Theme.accent
                                                : (isFocused ? Theme.strokeTopHighlight : Theme.strokeOuter)
                                    clip: true

                                    Grid {
                                        anchors { fill: parent; margins: 8 }
                                        columns: wsWins.length > 1 ? 2 : 1
                                        spacing: 4
                                        visible: wsWins.length > 0

                                        Repeater {
                                            model: wsWins.slice(0, 4)
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: wsWins.length > 1 ? 88 : 180
                                                height: wsWins.length > 2 ? 46 : 96
                                                radius: 3
                                                color: Theme.thumbBg
                                                clip: true

                                                ScreencopyView {
                                                    anchors.centerIn: parent
                                                    captureSource: (taskViewWin.visible && modelData.wayland) ? modelData.wayland : null
                                                    live: false
                                                    constraintSize: Qt.size(parent.width, parent.height)
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: wsWins.length === 0
                                        text: "Empty"
                                        font.family: Theme.fontFamily; font.pixelSize: 11
                                        color: Theme.textTertiary
                                    }

                                    MouseArea {
                                        id: deskMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onEntered: taskViewWin.inspectedWorkspaceId = modelData.id
                                        onClicked: {
                                            modelData.activate()
                                            ShellState.closeAll()
                                        }
                                    }
                                }
                            }
                        }

                        // "+ New desktop" Card
                        Column {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 6

                            Text {
                                text: "New desktop"
                                font.family: Theme.fontFamily; font.pixelSize: 12
                                color: Theme.textSecondary
                            }

                            Rectangle {
                                width: 196
                                height: 112
                                radius: Theme.radiusCard
                                color: newDeskMa.containsMouse ? Theme.cardHover : Theme.cardBg
                                border.width: 1
                                border.color: Theme.strokeOuter

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰐕"
                                    font.family: Theme.iconFont; font.pixelSize: 28
                                    color: Theme.textPrimary
                                }

                                MouseArea {
                                    id: newDeskMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: taskViewWin.createNewDesktop()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

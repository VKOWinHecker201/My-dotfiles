import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: desktopScope

    property var desktopItems: []
    property string selectedPath: ""

    function iconForExt(name, isDir) {
        if (isDir) return "folder"
        const lower = name.toLowerCase()
        if (/\.(png|jpe?g|webp|gif|svg|bmp)$/.test(lower)) return "image-x-generic"
        if (/\.(mp4|mkv|webm|mov|avi)$/.test(lower)) return "video-x-generic"
        if (/\.(mp3|flac|wav|ogg|m4a)$/.test(lower)) return "audio-x-generic"
        if (/\.pdf$/.test(lower)) return "application-pdf"
        if (/\.(zip|tar|gz|xz|7z|rar|zst)$/.test(lower)) return "package-x-generic"
        if (/\.(sh|py|js|qml|cpp|c|rs|go|ts|json|conf|ini)$/.test(lower)) return "text-x-script"
        return "text-x-generic"
    }

    function refreshDesktopIcons() {
        if (!scanProc.running) scanProc.running = true
    }

    function openDesktopItem(item) {
        if (!item) return
        if (item.isDesktopEntry && item.desktopId) {
            const entry = DesktopEntries.byId(item.desktopId) || DesktopEntries.heuristicLookup(item.desktopId)
            if (entry) { entry.execute(); return }
            Quickshell.execDetached(["gtk-launch", item.desktopId])
        } else {
            Quickshell.execDetached(["xdg-open", item.path])
        }
    }

    Process {
        id: scanProc
        command: [
            "sh", "-c",
            "DIR=\"$HOME/Desktop\"; [ -d \"$DIR\" ] || exit 0; " +
            "for f in \"$DIR\"/*; do [ -e \"$f\" ] || continue; " +
            "base=$(basename \"$f\"); " +
            "if [ -d \"$f\" ]; then printf 'D\\t%s\\t%s\\t\\t\\n' \"$f\" \"$base\"; " +
            "elif [ \"${base%.desktop}\" != \"$base\" ]; then " +
            "  nm=$(awk -F= '/^Name=/{print $2; exit}' \"$f\"); " +
            "  ic=$(awk -F= '/^Icon=/{print $2; exit}' \"$f\"); " +
            "  printf 'A\\t%s\\t%s\\t%s\\t%s\\n' \"$f\" \"${nm:-$base}\" \"$ic\" \"${base%.desktop}\"; " +
            "else printf 'F\\t%s\\t%s\\t\\t\\n' \"$f\" \"$base\"; fi; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const dirs = []
                const rest = []
                for (let line of text.split("\n")) {
                    if (!line.trim()) continue
                    const cols = line.split("\t")
                    if (cols.length < 3) continue
                    const kind = cols[0]
                    const path = cols[1]
                    const label = cols[2]
                    const icon = cols[3] || ""
                    const desktopId = cols[4] || ""
                    const obj = {
                        path: path,
                        label: label,
                        isDir: kind === "D",
                        isDesktopEntry: kind === "A",
                        desktopId: desktopId,
                        icon: icon.length > 0 ? icon : desktopScope.iconForExt(label, kind === "D")
                    }
                    if (kind === "D") dirs.push(obj)
                    else rest.push(obj)
                }
                dirs.sort((a, b) => a.label.localeCompare(b.label))
                rest.sort((a, b) => a.label.localeCompare(b.label))
                desktopScope.desktopItems = dirs.concat(rest)
            }
        }
    }

    Component.onCompleted: refreshDesktopIcons()

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bgSurface
            required property var modelData
            readonly property int index: (Quickshell.screens.length > 0 && Quickshell.screens[0] === modelData) ? 0 : 1
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "win11-desktop-bg"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (mouse) => {
                    desktopScope.selectedPath = ""
                    if (mouse.button === Qt.RightButton) {
                        ShellState.closeAll()
                        ctxMenu.openAt(mouse.x, mouse.y)
                    } else {
                        ctxMenu.closeMenu()
                        ShellState.closeAll()
                    }
                }
            }

            // --- WINDOWS 11 DESKTOP ICONS GRID (Primary Monitor, ~/Desktop) ---
            GridView {
                id: iconGrid
                visible: bgSurface.index === 0 && ShellState.showDesktopIcons && desktopScope.desktopItems.length > 0
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                    topMargin: 16
                    bottomMargin: 64
                    leftMargin: 14
                    rightMargin: 14
                }
                flow: GridView.FlowTopToBottom
                cellWidth: 92
                cellHeight: 96
                interactive: false
                clip: true
                model: desktopScope.desktopItems

                delegate: Item {
                    required property var modelData
                    readonly property bool isSel: desktopScope.selectedPath === modelData.path

                    width: iconGrid.cellWidth
                    height: iconGrid.cellHeight

                    Rectangle {
                        anchors { fill: parent; margins: 4 }
                        radius: Theme.radiusControl + 2
                        color: isSel ? Theme.accentSoft
                             : (dIconMa.containsMouse ? "#28FFFFFF" : "transparent")
                        border.width: isSel ? 1 : 0
                        border.color: Theme.accent

                        Column {
                            anchors { centerIn: parent }
                            width: parent.width - 8
                            spacing: 5

                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                implicitSize: 40
                                source: Quickshell.iconPath(modelData.icon, "text-x-generic")
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: "#FFFFFF"
                                style: Text.Outline
                                styleColor: "#99000000"
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: dIconMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                desktopScope.selectedPath = modelData.path
                                if (mouse.button === Qt.RightButton) {
                                    const pos = mapToItem(bgSurface.contentItem, mouse.x, mouse.y)
                                    ShellState.closeAll()
                                    ctxMenu.openAt(pos.x, pos.y)
                                } else {
                                    ctxMenu.closeMenu()
                                    ShellState.closeAll()
                                }
                            }
                            onDoubleClicked: desktopScope.openDesktopItem(modelData)
                        }
                    }
                }
            }

            PopupWindow {
                id: ctxMenu
                visible: false
                color: "transparent"
                implicitWidth: 274
                implicitHeight: ctxCol.implicitHeight + 48

                property int clickX: 0
                property int clickY: 0

                anchor.window: bgSurface
                anchor.edges: Edges.Top | Edges.Left
                anchor.gravity: Edges.Bottom | Edges.Right
                anchor.adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
                anchor.rect: Qt.rect(clickX, clickY, 1, 1)

                HyprlandFocusGrab {
                    active: ctxMenu.visible
                    windows: [ ctxMenu ]
                    onCleared: ctxMenu.closeMenu()
                }

                function openAt(px, py) {
                    clickX = Math.round(px)
                    clickY = Math.round(py)
                    if (visible) anchor.updateAnchor()
                    else visible = true
                }

                function closeMenu() {
                    visible = false
                }

                component DesktopRow: Rectangle {
                    id: dRow
                    property string icon
                    property string label
                    property string shortcut: ""
                    signal triggered()

                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Theme.radiusControl
                    color: rowMa.containsMouse ? Theme.cardHover : "transparent"

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 10

                        Text {
                            Layout.preferredWidth: 16
                            horizontalAlignment: Text.AlignHCenter
                            text: dRow.icon
                            font.family: Theme.iconFont; font.pixelSize: 14
                            color: Theme.textPrimary
                        }
                        Text {
                            Layout.fillWidth: true
                            text: dRow.label
                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: dRow.shortcut.length > 0
                            text: dRow.shortcut
                            font.family: Theme.fontFamily; font.pixelSize: 10
                            color: Theme.textTertiary
                        }
                    }

                    MouseArea {
                        id: rowMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: {
                            ctxMenu.closeMenu()
                            dRow.triggered()
                        }
                    }
                }

                component Divider: Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 3; Layout.bottomMargin: 3
                    Layout.leftMargin: 8; Layout.rightMargin: 8
                    implicitHeight: 1
                    color: Theme.divider
                }

                AcrylicSurface {
                    anchors { fill: parent; margins: 18 }
                    cornerRadius: Theme.radiusCard
                    elevated: true

                    ColumnLayout {
                        id: ctxCol
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
                        spacing: 2

                        DesktopRow {
                            icon: "󰆍"
                            label: "Open in Terminal"
                            shortcut: "Win+Enter"
                            onTriggered: Quickshell.execDetached(["kitty"])
                        }
                        DesktopRow {
                            icon: "󰉋"
                            label: "Open File Explorer"
                            shortcut: "Win+E"
                            onTriggered: Quickshell.execDetached(["dolphin"])
                        }
                        DesktopRow {
                            icon: "󰄪"
                            label: "Task Manager"
                            shortcut: "Ctrl+Shift+Esc"
                            onTriggered: ShellState.toggleTaskManager()
                        }

                        Divider {}

                        DesktopRow {
                            icon: ShellState.showDesktopIcons ? "󰄬" : "󰍹"
                            label: ShellState.showDesktopIcons ? "Hide desktop icons" : "Show desktop icons"
                            onTriggered: ShellState.setShowDesktopIcons(!ShellState.showDesktopIcons)
                        }
                        DesktopRow {
                            icon: "󰹑"
                            label: "Snipping Tool"
                            shortcut: "Win+Shift+S"
                            onTriggered: ShellState.toggleSnip()
                        }
                        DesktopRow {
                            icon: "󰍉"
                            label: "Command Palette"
                            shortcut: "Alt+Space"
                            onTriggered: ShellState.togglePalette()
                        }
                        DesktopRow {
                            icon: ShellState.lightMode ? "󰖔" : "󰖨"
                            label: ShellState.lightMode ? "Switch to Dark Acrylic" : "Switch to Light Mica"
                            onTriggered: ShellState.toggleTheme()
                        }

                        Divider {}

                        DesktopRow {
                            icon: "󰍹"
                            label: "Display settings"
                            onTriggered: ShellState.openSettings("display")
                        }
                        DesktopRow {
                            icon: "󰏘"
                            label: "Personalize"
                            shortcut: "Win+I"
                            onTriggered: ShellState.openSettings("personalization")
                        }

                        Divider {}

                        DesktopRow {
                            icon: "󰑐"
                            label: "Refresh desktop"
                            onTriggered: {
                                desktopScope.refreshDesktopIcons()
                                ShellState.hyprEval("hl.dispatch(hl.dsp.reload_config())")
                                Hyprland.refreshMonitors()
                                Hyprland.refreshWorkspaces()
                            }
                        }
                    }
                }
            }
        }
    }
}

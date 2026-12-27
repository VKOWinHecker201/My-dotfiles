import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

PopupWindow {
    id: menuPopup

    required property var hostWindow

    property var appItem: null
    property int anchorX: 0
    property int anchorW: 40

    readonly property var windows: (appItem && appItem.windows) ? appItem.windows : []
    readonly property bool isRunning: windows.length > 0
    readonly property bool isPinned: appItem ? ShellState.isPinned(appItem.key) : false
    readonly property int pinIdx: appItem ? ShellState.pinnedApps.indexOf(appItem.key) : -1
    readonly property bool canMoveLeft: isPinned && pinIdx > 0
    readonly property bool canMoveRight: isPinned && pinIdx >= 0 && pinIdx < ShellState.pinnedApps.length - 1

    visible: false
    color: "transparent"
    implicitWidth: 260
    implicitHeight: menuCol.implicitHeight + 48

    anchor.window: hostWindow
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.adjustment: PopupAdjustment.SlideX
    anchor.margins.bottom: -10
    anchor.rect: Qt.rect(anchorX, 0, Math.max(1, anchorW), 1)

    HyprlandFocusGrab {
        active: menuPopup.visible
        windows: [ menuPopup, hostWindow ]
        onCleared: menuPopup.closeMenu()
    }

    function openFor(item, xPos, widthVal) {
        if (!item) return
        appItem = item
        anchorX = Math.round(xPos)
        anchorW = Math.max(1, Math.round(widthVal))
        if (visible) {
            anchor.updateAnchor()
        } else {
            visible = true
        }
    }

    function closeMenu() {
        visible = false
    }

    component MenuRow: Rectangle {
        id: rowRoot
        property string iconGlyph: ""
        property string iconSource: ""
        property string label: ""
        property bool destructive: false
        signal triggered()

        Layout.fillWidth: true
        implicitHeight: 34
        radius: Theme.radiusControl
        color: rowMa.containsMouse
            ? (destructive ? "#CCDC2626" : Theme.cardHover)
            : "transparent"

        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 10

            IconImage {
                visible: rowRoot.iconSource.length > 0
                implicitSize: 16
                source: rowRoot.iconSource
            }

            Text {
                visible: rowRoot.iconSource.length === 0
                Layout.preferredWidth: 16
                horizontalAlignment: Text.AlignHCenter
                text: rowRoot.iconGlyph
                font.family: Theme.iconFont
                font.pixelSize: 14
                color: (rowRoot.destructive && rowMa.containsMouse) ? "#FFFFFF" : Theme.textPrimary
            }

            Text {
                Layout.fillWidth: true
                text: rowRoot.label
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                color: (rowRoot.destructive && rowMa.containsMouse) ? "#FFFFFF" : Theme.textPrimary
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: rowMa
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                rowRoot.triggered()
                menuPopup.closeMenu()
            }
        }
    }

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        cornerRadius: Theme.radiusCard
        elevated: true

        ColumnLayout {
            id: menuCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
            spacing: 2

            MenuRow {
                visible: !!(menuPopup.appItem && menuPopup.appItem.entry)
                iconSource: menuPopup.appItem
                    ? Quickshell.iconPath(menuPopup.appItem.icon, "application-x-executable")
                    : ""
                label: menuPopup.isRunning
                    ? ("New window (" + menuPopup.appItem.name + ")")
                    : (menuPopup.appItem ? menuPopup.appItem.name : "Open")
                onTriggered: {
                    if (menuPopup.appItem && menuPopup.appItem.entry) {
                        menuPopup.appItem.entry.execute()
                    }
                }
            }

            MenuRow {
                visible: !!(menuPopup.appItem && menuPopup.appItem.key.length > 0)
                iconGlyph: menuPopup.isPinned ? "󰐄" : "󰐃"
                label: menuPopup.isPinned ? "Unpin from taskbar" : "Pin to taskbar"
                onTriggered: {
                    if (menuPopup.appItem) {
                        ShellState.togglePin(menuPopup.appItem.key)
                    }
                }
            }

            MenuRow {
                visible: menuPopup.canMoveLeft
                iconGlyph: "󰁍"
                label: "Move left"
                onTriggered: ShellState.movePinnedApp(menuPopup.appItem.key, -1)
            }

            MenuRow {
                visible: menuPopup.canMoveRight
                iconGlyph: "󰁔"
                label: "Move right"
                onTriggered: ShellState.movePinnedApp(menuPopup.appItem.key, 1)
            }

            Rectangle {
                visible: menuPopup.isRunning
                Layout.fillWidth: true
                Layout.topMargin: 3
                Layout.bottomMargin: 3
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                implicitHeight: 1
                color: Theme.divider
            }

            MenuRow {
                visible: menuPopup.isRunning
                iconGlyph: "󰅖"
                destructive: true
                label: menuPopup.windows.length > 1
                    ? ("Close all windows (" + menuPopup.windows.length + ")")
                    : "Close window"
                onTriggered: {
                    const toClose = [...menuPopup.windows]
                    for (let w of toClose) {
                        w.close()
                    }
                }
            }
        }
    }
}

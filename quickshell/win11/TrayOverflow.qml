import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.SystemTray

PopupWindow {
    id: trayPopup

    required property var hostWindow

    property int anchorX: 0
    property int anchorW: 28
    property string hoveredTitle: ""

    readonly property var items: [...SystemTray.items.values]
    readonly property int cols: Math.max(1, Math.min(4, items.length))
    readonly property int rows: Math.max(1, Math.ceil(items.length / 4))

    visible: false
    color: "transparent"
    implicitWidth: Math.max(156, cols * 44 + 24) + 36
    implicitHeight: rows * 44 + 54 + 36

    anchor.window: hostWindow
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.adjustment: PopupAdjustment.SlideX
    anchor.margins.bottom: -10
    anchor.rect: Qt.rect(anchorX, 0, Math.max(1, anchorW), 1)

    HyprlandFocusGrab {
        active: trayPopup.visible
        windows: [ trayPopup, hostWindow ]
        onCleared: trayPopup.closePopup()
    }

    function toggleAt(xPos, widthVal) {
        if (visible) {
            closePopup()
            return
        }
        hoveredTitle = ""
        anchorX = Math.round(xPos)
        anchorW = Math.max(1, Math.round(widthVal))
        visible = true
    }

    function closePopup() {
        visible = false
        hoveredTitle = ""
    }

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        cornerRadius: Theme.radiusCard
        elevated: true

        ColumnLayout {
            anchors { fill: parent; margins: 10 }
            spacing: 8

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: trayPopup.hoveredTitle.length > 0 ? trayPopup.hoveredTitle : "System tray"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: trayPopup.hoveredTitle.length > 0 ? Theme.textPrimary : Theme.textSecondary
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.divider
            }

            GridLayout {
                Layout.alignment: Qt.AlignHCenter
                columns: trayPopup.cols
                columnSpacing: 4
                rowSpacing: 4

                Repeater {
                    model: trayPopup.items
                    delegate: Rectangle {
                        id: trayTile
                        required property var modelData

                        implicitWidth: 40
                        implicitHeight: 40
                        radius: Theme.radiusControl + 2
                        color: tileMa.containsMouse ? Theme.cardHover : "transparent"

                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: 20
                            source: modelData.icon
                        }

                        MouseArea {
                            id: tileMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                            onEntered: {
                                trayPopup.hoveredTitle = modelData.tooltipTitle || modelData.title || modelData.id || ""
                            }
                            onExited: {
                                trayPopup.hoveredTitle = ""
                            }
                            onClicked: (mouse) => {
                                const pos = trayTile.mapToItem(trayPopup.contentItem, mouse.x, mouse.y)
                                if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && modelData.onlyMenu)) {
                                    if (modelData.hasMenu) {
                                        modelData.display(trayPopup, Math.round(pos.x), Math.round(pos.y))
                                    } else {
                                        modelData.secondaryActivate()
                                    }
                                } else if (mouse.button === Qt.MiddleButton) {
                                    modelData.secondaryActivate()
                                } else {
                                    modelData.activate()
                                    trayPopup.closePopup()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PopupWindow {
    id: previewPopup

    required property var hostWindow

    property var appItem: null
    property int anchorX: 0
    property int anchorW: 40
    property bool hovered: hoverArea.containsMouse

    readonly property var windows: (appItem && appItem.windows) ? appItem.windows : []
    readonly property int cardWidth: 220
    readonly property int cardHeight: 152
    readonly property int cardSpacing: 10
    readonly property int visibleSlots: Math.max(1, Math.min(4, windows.length))

    visible: false
    color: "transparent"
    implicitWidth: visibleSlots * cardWidth + Math.max(0, visibleSlots - 1) * cardSpacing + 56
    implicitHeight: cardHeight + 56

    anchor.window: hostWindow
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.adjustment: PopupAdjustment.SlideX
    anchor.margins.bottom: -10
    anchor.rect: Qt.rect(anchorX, 0, Math.max(1, anchorW), 1)

    function showFor(item, xPos, widthVal) {
        if (!item || !item.windows || item.windows.length === 0) {
            visible = false
            return
        }
        appItem = item
        anchorX = Math.round(xPos)
        anchorW = Math.max(1, Math.round(widthVal))
        if (visible) {
            anchor.updateAnchor()
        } else {
            visible = true
        }
    }

    function hidePreview() {
        visible = false
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        cornerRadius: Theme.radiusFlyout
        elevated: true

        Flickable {
            anchors { fill: parent; margins: 10 }
            contentWidth: cardsRow.implicitWidth
            contentHeight: height
            clip: true

            RowLayout {
                id: cardsRow
                height: parent.height
                spacing: previewPopup.cardSpacing

                Repeater {
                    model: previewPopup.windows
                    delegate: Rectangle {
                        required property var modelData
                        readonly property var hyprWin: [...Hyprland.toplevels.values].find(
                            t => t && t.wayland === modelData
                        )
                        readonly property bool isActive: modelData.activated

                        implicitWidth: previewPopup.cardWidth
                        implicitHeight: previewPopup.cardHeight
                        radius: Theme.radiusCard
                        color: cardMa.containsMouse ? Theme.cardHover
                             : (isActive ? Theme.cardSelected : Theme.cardBg)
                        border.width: (cardMa.containsMouse || isActive) ? 1.5 : 1
                        border.color: (cardMa.containsMouse || isActive) ? Theme.accent : Theme.divider

                        Behavior on border.color { ColorAnimation { duration: 100 } }

                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                ShellState.activateToplevel(modelData)
                                previewPopup.hidePreview()
                            }
                        }

                        ColumnLayout {
                            anchors { fill: parent; margins: 8 }
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                IconImage {
                                    implicitSize: 15
                                    source: Quickshell.iconPath(
                                        previewPopup.appItem ? previewPopup.appItem.icon : modelData.appId,
                                        "application-x-executable"
                                    )
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.title || (previewPopup.appItem ? previewPopup.appItem.name : "Window")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: isActive ? Font.DemiBold : Font.Normal
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    implicitWidth: 20; implicitHeight: 20; radius: 4
                                    visible: cardMa.containsMouse || closeMa.containsMouse
                                    color: closeMa.containsMouse ? "#E81123" : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰅖"
                                        font.family: Theme.iconFont; font.pixelSize: 11
                                        color: closeMa.containsMouse ? "#FFFFFF" : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: closeMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            modelData.close()
                                            if (previewPopup.windows.length <= 1) {
                                                previewPopup.hidePreview()
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                id: thumbFrame
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.radiusControl
                                color: Theme.thumbBg
                                clip: true

                                ScreencopyView {
                                    id: liveThumb
                                    anchors.centerIn: parent
                                    captureSource: previewPopup.visible ? modelData : null
                                    live: previewPopup.visible
                                    constraintSize: Qt.size(thumbFrame.width, thumbFrame.height)
                                }

                                IconImage {
                                    anchors.centerIn: parent
                                    visible: !liveThumb.hasContent
                                    implicitSize: 34
                                    source: Quickshell.iconPath(
                                        previewPopup.appItem ? previewPopup.appItem.icon : modelData.appId,
                                        "application-x-executable"
                                    )
                                }

                                Rectangle {
                                    anchors { right: parent.right; bottom: parent.bottom; margins: 5 }
                                    visible: !!(hyprWin && hyprWin.workspace && (!Hyprland.focusedWorkspace || hyprWin.workspace.id !== Hyprland.focusedWorkspace.id))
                                    implicitWidth: wsLbl.implicitWidth + 10
                                    implicitHeight: 17
                                    radius: 4
                                    color: Theme.badgeBg

                                    Text {
                                        id: wsLbl
                                        anchors.centerIn: parent
                                        text: (hyprWin && hyprWin.workspace) ? ("Desktop " + hyprWin.workspace.id) : ""
                                        font.family: Theme.fontFamily; font.pixelSize: 10
                                        color: Theme.textSecondary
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

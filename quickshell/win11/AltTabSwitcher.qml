import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: altTabWin
    visible: ShellState.altTabOpen && ShellState.altTabList.length > 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "win11-alttab"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.cancelAltTab()
    }

    readonly property int cardWidth: 232
    readonly property int cardHeight: 168
    readonly property int cardSpacing: 12
    readonly property int maxColumns: 5
    readonly property int itemCount: ShellState.altTabList.length
    readonly property int colCount: Math.max(1, Math.min(maxColumns, itemCount))
    readonly property int rowCount: Math.max(1, Math.ceil(itemCount / maxColumns))

    AcrylicSurface {
        id: panel
        anchors.centerIn: parent
        width: colCount * cardWidth + (colCount - 1) * cardSpacing + 32
        height: Math.min(altTabWin.height - 140, rowCount * cardHeight + (rowCount - 1) * cardSpacing + 32)
        cornerRadius: Theme.radiusFlyout
        elevated: true

        MouseArea { anchors.fill: parent }

        GridView {
            id: winGrid
            anchors { fill: parent; margins: 16 }
            clip: true
            cellWidth: altTabWin.cardWidth + altTabWin.cardSpacing
            cellHeight: altTabWin.cardHeight + altTabWin.cardSpacing
            model: ShellState.altTabList

            delegate: Item {
                required property var modelData
                required property int index

                readonly property bool isSelected: index === ShellState.altTabIndex
                readonly property var entry: modelData.wayland
                    ? DesktopEntries.heuristicLookup(modelData.wayland.appId)
                    : null

                width: altTabWin.cardWidth
                height: altTabWin.cardHeight

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusCard
                    color: isSelected ? Theme.cardSelected
                         : (cardMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                    border.width: isSelected ? 2 : 1
                    border.color: isSelected ? Theme.accent : Theme.divider

                    Behavior on border.color { ColorAnimation { duration: 100 } }

                    MouseArea {
                        id: cardMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: ShellState.altTabIndex = index
                        onClicked: ShellState.commitAltTab(index)
                    }

                    ColumnLayout {
                        anchors { fill: parent; margins: 8 }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            IconImage {
                                implicitSize: 16
                                source: Quickshell.iconPath(
                                    entry ? entry.icon : (modelData.wayland ? modelData.wayland.appId : ""),
                                    "application-x-executable"
                                )
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.title || (entry ? entry.name : "Window")
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: isSelected ? Font.DemiBold : Font.Normal
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitWidth: 20; implicitHeight: 20; radius: 4
                                visible: cardMa.containsMouse || closeMa.containsMouse || isSelected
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
                                        if (modelData.wayland) modelData.wayland.close()
                                        ShellState.altTabList = ShellState.altTabList.filter(w => w !== modelData)
                                        if (ShellState.altTabList.length === 0) {
                                            ShellState.cancelAltTab()
                                        } else if (ShellState.altTabIndex >= ShellState.altTabList.length) {
                                            ShellState.altTabIndex = ShellState.altTabList.length - 1
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: thumbBox
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.radiusControl
                            color: Theme.thumbBg
                            clip: true

                            ScreencopyView {
                                id: altThumbView
                                anchors.centerIn: parent
                                captureSource: (altTabWin.visible && modelData.wayland) ? modelData.wayland : null
                                live: altTabWin.visible
                                constraintSize: Qt.size(thumbBox.width, thumbBox.height)
                            }

                            IconImage {
                                anchors.centerIn: parent
                                visible: !altThumbView.hasContent
                                implicitSize: 40
                                source: Quickshell.iconPath(
                                    entry ? entry.icon : (modelData.wayland ? modelData.wayland.appId : ""),
                                    "application-x-executable"
                                )
                            }

                            Rectangle {
                                anchors { right: parent.right; bottom: parent.bottom; margins: 6 }
                                visible: modelData.workspace !== null
                                implicitWidth: wsBadgeTxt.implicitWidth + 10
                                implicitHeight: 18
                                radius: 4
                                color: Theme.badgeBg

                                Text {
                                    id: wsBadgeTxt
                                    anchors.centerIn: parent
                                    text: modelData.workspace ? ("Desktop " + modelData.workspace.id) : ""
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

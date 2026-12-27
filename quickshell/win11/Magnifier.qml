import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "components"

PanelWindow {
    id: magWin
    visible: ShellState.magnifierOpen || ShellState.zoomFactor > 1.01

    anchors { top: true }
    margins { top: 0 }
    implicitWidth: magRow.implicitWidth + 60
    implicitHeight: 88
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "win11-magnifier"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        cornerRadius: Theme.radiusFlyout
        elevated: true

        RowLayout {
            id: magRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: "󰍉"
                font.family: Theme.iconFont
                font.pixelSize: 16
                color: Theme.accent
            }

            FluentButton {
                variant: "subtle"
                icon: "󰍴"
                iconSize: 14
                implicitWidth: 30; implicitHeight: 30
                enabled: ShellState.zoomFactor > 1.01
                tooltip: "Zoom out (Win + -)"
                tooltipEdge: "bottom"
                onClicked: ShellState.zoomOut()
            }

            Rectangle {
                implicitWidth: 54
                implicitHeight: 28
                radius: Theme.radiusControl
                color: Theme.inputBg
                border.width: 1
                border.color: Theme.divider

                Text {
                    anchors.centerIn: parent
                    text: Math.round(ShellState.zoomFactor * 100) + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }
            }

            FluentButton {
                variant: "subtle"
                icon: "󰐕"
                iconSize: 14
                implicitWidth: 30; implicitHeight: 30
                enabled: ShellState.zoomFactor < 4.0
                tooltip: "Zoom in (Win + =)"
                tooltipEdge: "bottom"
                onClicked: ShellState.zoomIn()
            }

            Rectangle {
                implicitWidth: 1; implicitHeight: 22; color: Theme.divider
            }

            FluentButton {
                variant: ShellState.zoomRigid ? "accent" : "subtle"
                icon: "󰍹"
                text: "Rigid"
                implicitHeight: 30
                pixelSize: 11
                iconSize: 13
                tooltip: "Keep view steady unless cursor hits screen edge"
                tooltipEdge: "bottom"
                onClicked: ShellState.toggleZoomRigid()
            }

            FluentButton {
                variant: "subtle"
                text: "Reset"
                implicitHeight: 30
                pixelSize: 11
                enabled: ShellState.zoomFactor > 1.01
                tooltip: "Reset to 100% (Win + 0)"
                tooltipEdge: "bottom"
                onClicked: ShellState.resetZoom()
            }

            FluentButton {
                variant: "destructive"
                icon: "󰅖"
                iconSize: 13
                implicitWidth: 30; implicitHeight: 30
                tooltip: "Close Magnifier"
                tooltipEdge: "bottom"
                onClicked: ShellState.closeMagnifier()
            }
        }
    }
}

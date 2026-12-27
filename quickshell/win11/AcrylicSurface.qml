import QtQuick
import QtQuick.Effects

Item {
    id: surface
    default property alias content: body.data

    property int cornerRadius: Theme.radiusFlyout
    property color surfaceColor: Theme.acrylicBg
    property bool elevated: false
    property real shadowBlur: 18

    RectangularShadow {
        visible: surface.elevated
        anchors.fill: body
        radius: surface.cornerRadius
        blur: surface.shadowBlur
        spread: 0
        offset.x: 0
        offset.y: 6
        color: Theme.shadowColor
        cached: true
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: surface.cornerRadius
        color: surface.surfaceColor
        border.width: 1
        border.color: Theme.strokeOuter
        clip: true

        Behavior on color        { ColorAnimation { duration: 180 } }
        Behavior on border.color { ColorAnimation { duration: 180 } }

        // Subtle WinUI 3 top specular bevel highlight
        Rectangle {
            z: 99
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: surface.cornerRadius
                rightMargin: surface.cornerRadius
                topMargin: 1
            }
            height: 1
            color: Theme.strokeTopHighlight
            Behavior on color { ColorAnimation { duration: 180 } }
        }
    }
}

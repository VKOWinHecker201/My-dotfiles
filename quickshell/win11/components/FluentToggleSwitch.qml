import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
    id: swRoot

    property bool checked: false
    property bool showStatusText: true
    property string onText: "On"
    property string offText: "Off"

    signal toggled(bool nextChecked)

    spacing: 10
    opacity: enabled ? 1.0 : 0.45

    Text {
        visible: swRoot.showStatusText
        text: swRoot.checked ? swRoot.onText : swRoot.offText
        font.family: Theme.fontFamily
        font.pixelSize: 12
        color: Theme.textSecondary
    }

    // Authentic WinUI 3 40x20 pill with hover expansion & press elongation
    Rectangle {
        id: track
        implicitWidth: 40
        implicitHeight: 20
        radius: 10
        color: swRoot.checked
            ? (ma.pressed ? Qt.darker(Theme.accent, 1.08) : (ma.containsMouse ? Theme.accentHover : Theme.accent))
            : (ma.pressed ? Theme.cardPressed : (ma.containsMouse ? Theme.cardHover : Theme.inputBg))
        border.width: swRoot.checked ? 0 : 1
        border.color: ma.containsMouse ? Theme.textSecondary : Theme.strokeOuter

        Behavior on color        { ColorAnimation { duration: 130 } }
        Behavior on border.color { ColorAnimation { duration: 130 } }

        Rectangle {
            id: thumb
            readonly property real baseSize: ma.containsMouse || ma.pressed ? 14 : 12
            readonly property real targetW: ma.pressed ? 17 : baseSize
            readonly property real targetH: baseSize

            width: targetW
            height: targetH
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            x: swRoot.checked ? (track.width - width - 3) : 3
            color: swRoot.checked ? Theme.accentText : Theme.textSecondary

            Behavior on x      { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on width  { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Behavior on color  { ColorAnimation  { duration: 130 } }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: swRoot.toggled(!swRoot.checked)
        }
    }
}

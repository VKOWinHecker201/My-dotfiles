import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: btn

    property string text: ""
    property string icon: ""
    property string variant: "default"    // "default" | "accent" | "subtle" | "destructive"
    property bool loading: false
    property string tooltip: ""
    property string tooltipEdge: "top"
    property int iconSize: 14
    property int pixelSize: 12
    property int horizontalPadding: text.length > 0 ? 14 : 8

    signal clicked()

    readonly property bool isAccent: variant === "accent"
    readonly property bool isSubtle: variant === "subtle"
    readonly property bool isDestructive: variant === "destructive"

    implicitWidth: Math.max(32, innerRow.implicitWidth + horizontalPadding * 2)
    implicitHeight: 32
    radius: Theme.radiusControl
    opacity: enabled ? (loading ? 0.85 : 1.0) : 0.45

    color: {
        if (isAccent) {
            return ma.pressed ? Qt.darker(Theme.accent, 1.08)
                 : (ma.containsMouse ? Theme.accentHover : Theme.accent)
        }
        if (isDestructive) {
            return ma.pressed ? "#B91C1C"
                 : (ma.containsMouse ? "#E81123" : "transparent")
        }
        if (isSubtle) {
            return ma.pressed ? Theme.cardPressed
                 : (ma.containsMouse ? Theme.cardHover : "transparent")
        }
        return ma.pressed ? Theme.cardPressed
             : (ma.containsMouse ? Theme.cardHover : Theme.cardBg)
    }

    border.width: (isAccent || isSubtle || isDestructive) ? 0 : 1
    border.color: Theme.strokeOuter

    Behavior on color { ColorAnimation { duration: 100 } }

    // WinUI 3 subtle bottom elevation bevel stroke on standard/accent buttons
    Rectangle {
        visible: !btn.isSubtle && !btn.isDestructive
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
        height: 1
        color: btn.isAccent ? "#26000000" : Theme.divider
    }

    RowLayout {
        id: innerRow
        anchors.centerIn: parent
        spacing: 6
        scale: ma.pressed ? 0.97 : 1.0
        Behavior on scale { NumberAnimation { duration: 80 } }

        FluentProgressRing {
            visible: btn.loading
            running: btn.loading
            implicitWidth: btn.iconSize
            implicitHeight: btn.iconSize
            strokeWidth: 2.0
            ringColor: btn.isAccent ? Theme.accentText : Theme.accent
        }

        Text {
            visible: !btn.loading && btn.icon.length > 0
            text: btn.icon
            font.family: Theme.iconFont
            font.pixelSize: btn.iconSize
            color: btn.isAccent ? Theme.accentText
                 : ((btn.isDestructive && ma.containsMouse) ? "#FFFFFF" : Theme.textPrimary)
        }

        Text {
            visible: btn.text.length > 0
            text: btn.text
            font.family: Theme.fontFamily
            font.pixelSize: btn.pixelSize
            font.weight: btn.isAccent ? Font.DemiBold : Font.Medium
            color: btn.isAccent ? Theme.accentText
                 : ((btn.isDestructive && ma.containsMouse) ? "#FFFFFF" : Theme.textPrimary)
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabled && !btn.loading
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }

    FluentToolTip {
        text: btn.tooltip
        edge: btn.tooltipEdge
        active: ma.containsMouse
    }
}

import QtQuick
import QtQuick.Controls.Basic as T
import ".."

T.ToolTip {
    id: tip

    property bool active: false
    property string edge: "top"   // "top" | "bottom"

    delay: 420
    timeout: 4500
    visible: active && text.length > 0
    padding: 0
    margins: 6

    x: parent ? Math.round((parent.width - width) / 2) : 0
    y: {
        if (!parent) return 0
        return edge === "bottom" ? (parent.height + 6) : (-height - 6)
    }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 110; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 80 }
    }

    contentItem: Text {
        text: tip.text
        font.family: Theme.fontFamily
        font.pixelSize: 11
        color: Theme.textPrimary
        leftPadding: 10
        rightPadding: 10
        topPadding: 5
        bottomPadding: 5
    }

    background: Rectangle {
        radius: Theme.radiusControl + 2
        color: Theme.badgeBg
        border.width: 1
        border.color: Theme.strokeOuter
    }
}

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as T
import ".."

Rectangle {
    id: combo

    // Accepts an array of strings or { label: "...", value: ... } objects
    property var model: []
    property int currentIndex: 0
    property int dropdownMaxHeight: 220

    signal activated(int index, var value)

    function itemLabel(item) {
        if (item === null || item === undefined) return ""
        return (typeof item === "object" && item.label !== undefined) ? item.label : item.toString()
    }

    function itemValue(item) {
        if (item === null || item === undefined) return null
        return (typeof item === "object" && item.value !== undefined) ? item.value : item
    }

    readonly property string currentText: {
        if (!model || currentIndex < 0 || currentIndex >= model.length) return ""
        return itemLabel(model[currentIndex])
    }

    implicitWidth: 148
    implicitHeight: 32
    radius: Theme.radiusControl
    color: popup.visible ? Theme.cardHover
         : (comboMa.containsMouse ? Theme.cardHover : Theme.cardBg)
    border.width: 1
    border.color: popup.visible ? Theme.accent : Theme.strokeOuter

    Behavior on color        { ColorAnimation { duration: 100 } }
    Behavior on border.color { ColorAnimation { duration: 100 } }

    RowLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: combo.currentText
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            color: Theme.textPrimary
            elide: Text.ElideRight
        }

        Text {
            text: "󰅀"
            font.family: Theme.iconFont
            font.pixelSize: 14
            color: Theme.textSecondary
            rotation: popup.visible ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        id: comboMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (popup.visible) popup.close()
            else popup.open()
        }
    }

    // WinUI 3 Elevated Overlay Dropdown (renders above Flickable clipping)
    T.Popup {
        id: popup
        y: combo.height + 4
        width: combo.width
        padding: 4
        closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { property: "y"; from: combo.height - 2; to: combo.height + 4; duration: 130; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 80 }
        }

        background: AcrylicSurface {
            cornerRadius: Theme.radiusCard
            elevated: true
        }

        contentItem: ListView {
            id: dropList
            clip: true
            implicitHeight: Math.min(combo.dropdownMaxHeight, contentHeight)
            spacing: 2
            model: combo.model

            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool isSel: index === combo.currentIndex

                width: dropList.width
                implicitHeight: 32
                radius: Theme.radiusControl
                color: isSel ? Theme.cardSelected
                     : (optMa.containsMouse ? Theme.cardHover : "transparent")

                // Signature WinUI 3 left vertical accent pill on active item
                Rectangle {
                    visible: isSel
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 3 }
                    width: 3; height: 16; radius: 1.5
                    color: Theme.accent
                }

                Text {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                    verticalAlignment: Text.AlignVCenter
                    text: combo.itemLabel(modelData)
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: isSel ? Font.DemiBold : Font.Normal
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: optMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        combo.currentIndex = index
                        combo.activated(index, combo.itemValue(modelData))
                        popup.close()
                    }
                }
            }
        }
    }
}

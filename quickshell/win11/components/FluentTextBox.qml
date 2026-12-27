import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: box

    property alias text: input.text
    property string placeholderText: ""
    property string leadingIcon: ""
    property bool passwordMode: false
    property bool errorState: false
    property bool clearButtonEnabled: true
    property int pixelSize: 13

    readonly property bool inputActiveFocus: input.activeFocus
    property bool _revealPassword: false

    signal textEdited(string newText)
    signal accepted()
    signal escapePressed()

    function forceInputFocus() {
        input.forceActiveFocus()
    }

    function clear() {
        input.text = ""
    }

    implicitHeight: 36
    radius: Theme.radiusControl
    color: input.activeFocus ? Theme.inputBg : (boxHover.hovered ? Theme.cardHover : Theme.inputBg)
    border.width: 1
    border.color: errorState ? "#FF5C5C" : Theme.strokeOuter
    clip: true

    Behavior on color        { ColorAnimation { duration: 110 } }
    Behavior on border.color { ColorAnimation { duration: 110 } }

    HoverHandler { id: boxHover }

    // Resting bottom hairline
    Rectangle {
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 1
        color: box.errorState ? "#FF5C5C" : Theme.strokeTopHighlight
    }

    // WinUI 3 Animated 2px Focus Accent Underline expanding from center
    Rectangle {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        height: 2
        width: (input.activeFocus || box.errorState) ? parent.width : 0
        color: box.errorState ? "#FF5C5C" : Theme.accent
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 6 }
        spacing: 6

        Text {
            visible: box.leadingIcon.length > 0
            text: box.leadingIcon
            font.family: Theme.iconFont
            font.pixelSize: 14
            color: input.activeFocus ? Theme.accent : Theme.textSecondary
        }

        TextInput {
            id: input
            Layout.fillWidth: true
            enabled: box.enabled
            echoMode: (box.passwordMode && !box._revealPassword) ? TextInput.Password : TextInput.Normal
            passwordCharacter: "●"
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: box.pixelSize
            selectionColor: Theme.accent
            selectedTextColor: Theme.accentText
            clip: true

            onTextEdited: box.textEdited(text)
            Keys.onReturnPressed: box.accepted()
            Keys.onEnterPressed: box.accepted()
            Keys.onEscapePressed: box.escapePressed()

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                text: box.placeholderText
                font: parent.font
                color: Theme.textTertiary
                elide: Text.ElideRight
                visible: parent.text.length === 0
            }
        }

        // Clear button (non-password mode)
        Rectangle {
            visible: !box.passwordMode && box.clearButtonEnabled && input.text.length > 0 && input.activeFocus && box.enabled
            implicitWidth: 24; implicitHeight: 24; radius: Theme.radiusControl
            color: clrMa.containsMouse ? Theme.cardHover : "transparent"

            Text {
                anchors.centerIn: parent
                text: "󰅖"
                font.family: Theme.iconFont; font.pixelSize: 11
                color: Theme.textSecondary
            }
            MouseArea {
                id: clrMa
                anchors.fill: parent; hoverEnabled: true
                onClicked: {
                    input.text = ""
                    box.textEdited("")
                    input.forceActiveFocus()
                }
            }
        }

        // Press-and-hold Reveal Eye Button (password mode)
        Rectangle {
            visible: box.passwordMode && input.text.length > 0 && box.enabled
            implicitWidth: 26; implicitHeight: 26; radius: Theme.radiusControl
            color: eyeMa.containsMouse ? Theme.cardHover : "transparent"

            Text {
                anchors.centerIn: parent
                text: box._revealPassword ? "󰈉" : "󰈈"
                font.family: Theme.iconFont; font.pixelSize: 14
                color: Theme.textSecondary
            }
            MouseArea {
                id: eyeMa
                anchors.fill: parent; hoverEnabled: true
                onPressed: box._revealPassword = true
                onReleased: box._revealPassword = false
                onCanceled: box._revealPassword = false
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import "components"

Scope {
    id: polkitRoot

    property string errorText: ""
    property bool submitting: false
    property bool showPassword: false

    PolkitAgent {
        id: agent

        onAuthenticationRequestStarted: {
            polkitRoot.errorText = ""
            polkitRoot.submitting = false
            polkitRoot.showPassword = false
            pwdField.text = ""
            pwdField.forceInputFocus()
        }
    }

    Connections {
        target: agent.flow

        function onAuthenticationFailed() {
            polkitRoot.submitting = false
            polkitRoot.errorText = "Authentication failed. Check your password and try again."
            pwdField.text = ""
            shakeAnim.restart()
            pwdField.forceInputFocus()
        }

        function onAuthenticationSucceeded() {
            polkitRoot.submitting = false
            polkitRoot.errorText = ""
            pwdField.text = ""
        }

        function onAuthenticationRequestCancelled() {
            polkitRoot.submitting = false
            polkitRoot.errorText = ""
            pwdField.text = ""
        }
    }

    function submitResponse() {
        if (!agent.flow || polkitRoot.submitting) return
        if (agent.flow.isResponseRequired && pwdField.text.length === 0) return
        polkitRoot.submitting = true
        polkitRoot.errorText = ""
        agent.flow.submit(pwdField.text)
    }

    function cancelAuth() {
        if (agent.flow) agent.flow.cancelAuthenticationRequest()
        polkitRoot.submitting = false
        polkitRoot.errorText = ""
        pwdField.text = ""
    }

    PanelWindow {
        id: uacWin
        visible: agent.isActive && agent.flow !== null

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "win11-polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        onVisibleChanged: {
            if (visible) pwdField.forceInputFocus()
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.isLight ? "#70000000" : "#99000000"
        }

        Item {
            id: cardWrap
            anchors.centerIn: parent
            width: 452
            height: cardCol.implicitHeight

            property real shakeX: 0
            transform: Translate { x: cardWrap.shakeX }

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: cardWrap; property: "shakeX"; to: -10; duration: 45 }
                NumberAnimation { target: cardWrap; property: "shakeX"; to: 10;  duration: 45 }
                NumberAnimation { target: cardWrap; property: "shakeX"; to: -6;  duration: 45 }
                NumberAnimation { target: cardWrap; property: "shakeX"; to: 6;   duration: 45 }
                NumberAnimation { target: cardWrap; property: "shakeX"; to: 0;   duration: 45 }
            }

            AcrylicSurface {
                anchors.fill: parent
                cornerRadius: Theme.radiusFlyout
                elevated: true

                ColumnLayout {
                    id: cardCol
                    width: parent.width
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 54
                        color: Theme.accentSoft

                        RowLayout {
                            anchors { fill: parent; leftMargin: 20; rightMargin: 16 }
                            spacing: 12

                            Rectangle {
                                implicitWidth: 28; implicitHeight: 28; radius: 6
                                color: Theme.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰒃"
                                    font.family: Theme.iconFont; font.pixelSize: 16
                                    color: Theme.accentText
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "User Account Control"
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                            }

                            Rectangle {
                                implicitWidth: 28; implicitHeight: 28; radius: Theme.radiusControl
                                color: xMa.containsMouse ? "#CCDC2626" : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: Theme.iconFont; font.pixelSize: 13
                                    color: xMa.containsMouse ? "#FFFFFF" : Theme.textSecondary
                                }
                                MouseArea {
                                    id: xMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: polkitRoot.cancelAuth()
                                }
                            }
                        }

                        Rectangle {
                            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                            height: 1; color: Theme.divider
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.margins: 22
                        spacing: 14

                        Text {
                            Layout.fillWidth: true
                            text: (agent.flow && agent.flow.message)
                                ? agent.flow.message
                                : "Do you want to allow this app to make changes to your device?"
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.SemiBold
                            color: Theme.textPrimary
                            wrapMode: Text.Wrap
                        }

                        RowLayout {
                            spacing: 10
                            Rectangle {
                                implicitWidth: 28; implicitHeight: 28; radius: 14
                                color: Theme.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: (Quickshell.env("USER") || "A").charAt(0).toUpperCase()
                                    font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold
                                    color: Theme.accentText
                                }
                            }
                            Column {
                                Text {
                                    text: Quickshell.env("USER") || "Administrator"
                                    font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                                    color: Theme.textPrimary
                                }
                                Text {
                                    visible: !!(agent.flow && agent.flow.supplementaryMessage)
                                    text: agent.flow ? agent.flow.supplementaryMessage : ""
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                    color: (agent.flow && agent.flow.supplementaryIsError) ? "#FF6B6B" : Theme.textSecondary
                                }
                            }
                        }

                        FluentTextBox {
                            id: pwdField
                            Layout.fillWidth: true
                            implicitHeight: 40
                            pixelSize: 14
                            visible: !agent.flow || agent.flow.isResponseRequired
                            enabled: !polkitRoot.submitting
                            passwordMode: !(agent.flow && agent.flow.responseVisible)
                            errorState: polkitRoot.errorText.length > 0
                            placeholderText: (agent.flow && agent.flow.inputPrompt) ? agent.flow.inputPrompt : "Password"
                            onTextEdited: if (polkitRoot.errorText.length > 0) polkitRoot.errorText = ""
                            onAccepted: polkitRoot.submitResponse()
                            onEscapePressed: polkitRoot.cancelAuth()
                        }

                        Text {
                            visible: polkitRoot.errorText.length > 0
                            Layout.fillWidth: true
                            text: polkitRoot.errorText
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            color: "#FF7B7B"
                            wrapMode: Text.Wrap
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 62
                        color: Theme.footerBg

                        Rectangle {
                            anchors { top: parent.top; left: parent.left; right: parent.right }
                            height: 1; color: Theme.divider
                        }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
                            spacing: 10

                            FluentButton {
                                Layout.fillWidth: true
                                implicitHeight: 36
                                variant: "accent"
                                pixelSize: 13
                                text: polkitRoot.submitting ? "Verifying..." : "Yes"
                                loading: polkitRoot.submitting
                                onClicked: polkitRoot.submitResponse()
                            }

                            FluentButton {
                                Layout.fillWidth: true
                                implicitHeight: 36
                                pixelSize: 13
                                text: "No"
                                onClicked: polkitRoot.cancelAuth()
                            }
                        }
                    }
                }
            }
        }
    }
}

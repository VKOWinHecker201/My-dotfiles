import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import "components"

Scope {
    id: lockRoot

    LockContext {
        id: lockCtx
        onUnlocked: {
            ShellState.screenLocked = false
            reset()
        }
    }

    Connections {
        target: ShellState
        function onScreenLockedChanged() {
            if (ShellState.screenLocked) {
                lockCtx.reset()
            }
        }
    }

    SystemClock {
        id: lockClock
        precision: SystemClock.Minutes
    }

    WlSessionLock {
        id: sessionLock
        locked: ShellState.screenLocked

        WlSessionLockSurface {
            id: surface
            color: "#10141C"

            property bool showPassword: false
            property bool powerMenuOpen: false
            readonly property string userName: Quickshell.env("USER") || "User"
            readonly property string facePath: "file://" + Quickshell.env("HOME") + "/.face"

            // --- 1. WALLPAPER + BLOOM FALLBACK + ANIMATED SIGN-IN BLUR ---
            Item {
                id: bgSource
                anchors.fill: parent
                visible: false

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.isLight ? "#DCEEFF" : "#0B162C" }
                        GradientStop { position: 0.5; color: Theme.isLight ? "#A7D3FF" : "#15366B" }
                        GradientStop { position: 1.0; color: Theme.isLight ? "#D7E8FF" : "#0A1B3D" }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) * 0.72
                        height: width
                        radius: width / 2
                        color: Theme.isLight ? "#440067C0" : "#3360CDFF"
                    }
                }

                Image {
                    id: wallImg
                    anchors.fill: parent
                    source: ShellState.wallpaperPath.startsWith("file://")
                        ? ShellState.wallpaperPath
                        : ("file://" + ShellState.wallpaperPath)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    visible: status === Image.Ready
                }
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blurMax: 64
                blur: lockCtx.promptVisible ? 0.88 : 0.0
                autoPaddingEnabled: false

                Behavior on blur {
                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                }
            }

            Rectangle {
                anchors.fill: parent
                color: lockCtx.promptVisible
                    ? (Theme.isLight ? "#4AEAEAEA" : "#660E0E0E")
                    : (Theme.isLight ? "#18000000" : "#26000000")

                Behavior on color { ColorAnimation { duration: 260 } }
            }

            // --- 2. KEYBOARD & CLICK DISPATCHER ---
            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: !lockCtx.promptVisible

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (surface.powerMenuOpen) {
                            surface.powerMenuOpen = false
                            return
                        }
                        if (!lockCtx.promptVisible) {
                            lockCtx.openPrompt("")
                        }
                    }
                }

                Keys.onPressed: (event) => {
                    if (lockCtx.promptVisible) return
                    if (event.key === Qt.Key_Shift || event.key === Qt.Key_Control ||
                        event.key === Qt.Key_Alt || event.key === Qt.Key_Meta ||
                        event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R ||
                        event.key === Qt.Key_CapsLock) {
                        return
                    }
                    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        lockCtx.openPrompt("")
                    } else if (event.text && event.text.length > 0 && event.key !== Qt.Key_Escape) {
                        lockCtx.openPrompt(event.text)
                    }
                    event.accepted = true
                }
            }

            Connections {
                target: lockCtx
                function onPromptVisibleChanged() {
                    if (lockCtx.promptVisible) {
                        passInput.forceInputFocus()
                    } else {
                        keyCatcher.forceActiveFocus()
                    }
                }
                function onAuthFailed() {
                    shakeAnim.restart()
                    passInput.forceInputFocus()
                }
            }

            // --- 3. STAGE 1: WINDOWS 11 CENTERED CLOCK CURTAIN ---
            Column {
                id: curtainClock
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: Math.round(parent.height * 0.14)
                }
                spacing: 4
                opacity: lockCtx.promptVisible ? 0.0 : 1.0
                visible: opacity > 0.01
                transform: Translate {
                    y: lockCtx.promptVisible ? -72 : 0
                    Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                }
                Behavior on opacity { NumberAnimation { duration: 220 } }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(lockClock.date, "h:mm")
                    font.family: Theme.fontFamily
                    font.pixelSize: 108
                    font.weight: Font.DemiBold
                    color: "#FFFFFF"
                    style: Text.Raised
                    styleColor: "#40000000"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(lockClock.date, "dddd, MMMM d")
                    font.family: Theme.fontFamily
                    font.pixelSize: 22
                    font.weight: Font.Medium
                    color: "#F0FFFFFF"
                    style: Text.Raised
                    styleColor: "#38000000"
                }
            }

            Text {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 44
                }
                text: "Click or press any key to sign in"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: "#B3FFFFFF"
                opacity: lockCtx.promptVisible ? 0.0 : 1.0
                Behavior on opacity { NumberAnimation { duration: 180 } }
            }

            // --- LOCK CURTAIN MPRIS MEDIA PILL ---
            readonly property var lockMediaPlayer: {
                const list = [...Mpris.players.values].filter(
                    p => p && !(p.dbusName && p.dbusName.startsWith("org.mpris.MediaPlayer2.playerctld"))
                )
                return list.find(p => p.isPlaying) || (list.length > 0 ? list[0] : null)
            }

            AcrylicSurface {
                visible: !lockCtx.promptVisible && surface.lockMediaPlayer !== null
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 84
                }
                width: 348
                height: 68
                cornerRadius: Theme.radiusFlyout
                elevated: true

                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    spacing: 12

                    ClippingRectangle {
                        implicitWidth: 44; implicitHeight: 44; radius: Theme.radiusCard
                        color: Theme.cardBg
                        Image {
                            id: lockArt
                            anchors.fill: parent
                            source: (surface.lockMediaPlayer && surface.lockMediaPlayer.trackArtUrl)
                                ? surface.lockMediaPlayer.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: lockArt.status !== Image.Ready
                            text: "󰝚"; font.family: Theme.iconFont; font.pixelSize: 18
                            color: Theme.textTertiary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: surface.lockMediaPlayer ? (surface.lockMediaPlayer.trackTitle || "Playing") : ""
                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: Theme.textPrimary; elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: surface.lockMediaPlayer ? (surface.lockMediaPlayer.trackArtist || surface.lockMediaPlayer.identity || "") : ""
                            font.family: Theme.fontFamily; font.pixelSize: 11
                            color: Theme.textSecondary; elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        spacing: 4
                        Repeater {
                            model: [
                                { icon: "󰒮", act: "prev", accent: false },
                                { icon: (surface.lockMediaPlayer && surface.lockMediaPlayer.isPlaying) ? "󰏤" : "󰐊", act: "play", accent: true },
                                { icon: "󰒭", act: "next", accent: false }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                implicitWidth: modelData.accent ? 32 : 28
                                implicitHeight: modelData.accent ? 32 : 28
                                radius: modelData.accent ? Theme.radiusCard : Theme.radiusControl
                                color: modelData.accent
                                    ? (mCtrlMa.containsMouse ? Theme.accentHover : Theme.accent)
                                    : (mCtrlMa.containsMouse ? Theme.cardHover : "transparent")
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.family: Theme.iconFont; font.pixelSize: 14
                                    color: modelData.accent ? Theme.accentText : Theme.textPrimary
                                }
                                MouseArea {
                                    id: mCtrlMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: {
                                        const p = surface.lockMediaPlayer
                                        if (!p) return
                                        if (modelData.act === "prev" && p.canGoPrevious) p.previous()
                                        else if (modelData.act === "next" && p.canGoNext) p.next()
                                        else if (modelData.act === "play" && p.canTogglePlaying) p.togglePlaying()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // --- 4. STAGE 2: WINUI 3 SIGN-IN PROMPT ---
            Column {
                id: signInBox
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -24
                spacing: 16
                opacity: lockCtx.promptVisible ? 1.0 : 0.0
                visible: opacity > 0.01
                scale: lockCtx.promptVisible ? 1.0 : 0.94

                Behavior on opacity { NumberAnimation { duration: 220 } }
                Behavior on scale   { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                ClippingRectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 128
                    height: 128
                    radius: 64
                    color: Theme.acrylicBg
                    border.width: 2
                    border.color: Theme.strokeTopHighlight

                    Image {
                        id: avatarImg
                        anchors.fill: parent
                        source: surface.facePath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: avatarImg.status !== Image.Ready
                        text: surface.userName.charAt(0).toUpperCase()
                        font.family: Theme.fontFamily
                        font.pixelSize: 48
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: surface.userName
                    font.family: Theme.fontFamily
                    font.pixelSize: 26
                    font.weight: Font.SemiBold
                    color: Theme.isLight ? Theme.textPrimary : "#FFFFFF"
                }

                Item {
                    id: fieldWrap
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 296
                    height: 40

                    property real shakeX: 0
                    transform: Translate { x: fieldWrap.shakeX }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: fieldWrap; property: "shakeX"; to: -10; duration: 45 }
                        NumberAnimation { target: fieldWrap; property: "shakeX"; to: 10;  duration: 45 }
                        NumberAnimation { target: fieldWrap; property: "shakeX"; to: -7;  duration: 45 }
                        NumberAnimation { target: fieldWrap; property: "shakeX"; to: 7;   duration: 45 }
                        NumberAnimation { target: fieldWrap; property: "shakeX"; to: 0;   duration: 45 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 6

                        FluentTextBox {
                            id: passInput
                            Layout.fillWidth: true
                            implicitHeight: 40
                            pixelSize: 14
                            enabled: !lockCtx.unlockInProgress
                            passwordMode: true
                            errorState: lockCtx.showFailure
                            text: lockCtx.currentText
                            placeholderText: lockCtx.unlockInProgress ? "Signing in..." : "Password"

                            onTextEdited: (t) => {
                                lockCtx.currentText = t
                                if (lockCtx.showFailure) {
                                    lockCtx.showFailure = false
                                    lockCtx.statusMessage = ""
                                }
                            }
                            onAccepted: lockCtx.tryUnlock()
                            onEscapePressed: {
                                if (lockCtx.currentText.length > 0) lockCtx.currentText = ""
                                else lockCtx.promptVisible = false
                            }
                        }

                        FluentButton {
                            variant: "accent"
                            icon: "󰁔"
                            iconSize: 16
                            implicitWidth: 40
                            implicitHeight: 40
                            loading: lockCtx.unlockInProgress
                            enabled: !lockCtx.unlockInProgress
                            tooltip: "Sign in"
                            onClicked: lockCtx.tryUnlock()
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 18
                    text: lockCtx.statusMessage
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: lockCtx.showFailure ? "#FF8A8A" : Theme.textSecondary
                }
            }

            // --- 5. BOTTOM-RIGHT STATUS & POWER CONTROLS ---
            RowLayout {
                anchors { right: parent.right; bottom: parent.bottom; margins: 28 }
                spacing: 8

                Rectangle {
                    implicitWidth: 36; implicitHeight: 36; radius: Theme.radiusControl
                    color: Theme.acrylicBg
                    border.width: 1; border.color: Theme.strokeOuter

                    Text {
                        anchors.centerIn: parent
                        text: ShellState.wifiEnabled ? "󰤨" : "󰤭"
                        font.family: Theme.iconFont; font.pixelSize: 16
                        color: Theme.textPrimary
                    }
                }

                Rectangle {
                    visible: UPower.displayDevice && UPower.displayDevice.isLaptopBattery
                    implicitWidth: batRow.implicitWidth + 18
                    implicitHeight: 36
                    radius: Theme.radiusControl
                    color: Theme.acrylicBg
                    border.width: 1; border.color: Theme.strokeOuter

                    RowLayout {
                        id: batRow
                        anchors.centerIn: parent
                        spacing: 6
                        readonly property int pct: UPower.displayDevice
                            ? (UPower.displayDevice.percentage <= 1
                               ? Math.round(UPower.displayDevice.percentage * 100)
                               : Math.round(UPower.displayDevice.percentage))
                            : 100

                        Text {
                            text: "󰁹"
                            font.family: Theme.iconFont; font.pixelSize: 15
                            color: Theme.textPrimary
                        }
                        Text {
                            text: parent.pct + "%"
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            color: Theme.textPrimary
                        }
                    }
                }

                Rectangle {
                    visible: lockCtx.promptVisible
                    implicitWidth: 36; implicitHeight: 36; radius: Theme.radiusControl
                    color: pwrBtnMa.containsMouse || surface.powerMenuOpen ? Theme.cardHover : Theme.acrylicBg
                    border.width: 1; border.color: Theme.strokeOuter

                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        font.family: Theme.iconFont; font.pixelSize: 16
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        id: pwrBtnMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: surface.powerMenuOpen = !surface.powerMenuOpen
                    }
                }
            }

            AcrylicSurface {
                visible: surface.powerMenuOpen && lockCtx.promptVisible
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: 28; bottomMargin: 72 }
                width: 156
                height: pwrCol.implicitHeight + 12
                cornerRadius: Theme.radiusCard

                ColumnLayout {
                    id: pwrCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
                    spacing: 2

                    Repeater {
                        model: [
                            { icon: "󰤄", label: "Sleep",     cmd: ["systemctl", "suspend"] },
                            { icon: "󰜉", label: "Restart",   cmd: ["systemctl", "reboot"] },
                            { icon: "󰐥", label: "Shut down", cmd: ["systemctl", "poweroff"] }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Theme.radiusControl
                            color: itemMa.containsMouse ? Theme.cardHover : "transparent"

                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 10
                                Text {
                                    text: modelData.icon
                                    font.family: Theme.iconFont; font.pixelSize: 14
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: modelData.label
                                    font.family: Theme.fontFamily; font.pixelSize: 12
                                    color: Theme.textPrimary
                                }
                            }
                            MouseArea {
                                id: itemMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    surface.powerMenuOpen = false
                                    Quickshell.execDetached(modelData.cmd)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

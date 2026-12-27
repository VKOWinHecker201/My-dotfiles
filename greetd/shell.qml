import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Greetd

// Standalone Windows 11 Boot Login Screen for greetd
// Shares the exact two-stage Clock Curtain -> Blurred Wallpaper -> WinUI 3 Sign-In aesthetic
// of LockScreen.qml while remaining 100% self-contained for the unprivileged `greeter` user.
ShellRoot {
    id: greeterRoot

    property bool lightMode: false
    property bool promptVisible: false
    property bool showPassword: false
    property bool authInProgress: false
    property bool awaitingFollowup: false
    property bool responseEcho: false
    property bool powerMenuOpen: false
    property bool sessionMenuOpen: false

    property string pendingPassword: ""
    property string statusMessage: ""
    property bool statusIsError: false
    property string promptPlaceholder: "Password"
    property int shakeTick: 0

    property var users: []
    property int userIndex: 0
    property var sessions: [
        { name: "Hyprland", exec: "Hyprland" }
    ]
    property int sessionIndex: 0

    readonly property string selectedUser: users.length > 0 ? users[userIndex].username : ""
    readonly property string selectedDisplayName: users.length > 0 ? users[userIndex].displayName : "User"
    readonly property var selectedSession: sessions.length > 0 ? sessions[sessionIndex] : ({ name: "Hyprland", exec: "Hyprland" })

    readonly property color acrylicBg:      lightMode ? "#D9F3F3F3" : "#BF202020"
    readonly property color inputBg:        lightMode ? "#D9FFFFFF" : "#991A1A1A"
    readonly property color cardHover:      lightMode ? "#E6FFFFFF" : "#22FFFFFF"
    readonly property color strokeOuter:    lightMode ? "#24000000" : "#28FFFFFF"
    readonly property color divider:        lightMode ? "#16000000" : "#1CFFFFFF"
    readonly property color accent:         lightMode ? "#0067C0"   : "#60CDFF"
    readonly property color accentHover:    lightMode ? "#005A9E"   : "#76D4FF"
    readonly property color accentText:     lightMode ? "#FFFFFF"   : "#000000"
    readonly property color textPrimary:    lightMode ? "#E4000000" : "#FFFFFF"
    readonly property color textSecondary:  lightMode ? "#9E000000" : "#C8FFFFFF"
    readonly property color textTertiary:   lightMode ? "#72000000" : "#8AFFFFFF"
    readonly property string fontFamily:    "Segoe UI Variable, Inter, Noto Sans"
    readonly property string iconFont:      "Symbols Nerd Font"
    readonly property string wallUrl:       "file:///etc/greetd/win11/wallpaper.jpg"

    SystemClock {
        id: gClock
        precision: SystemClock.Minutes
    }

    // 1. Discover Regular System Users (UID 1000..59999 with login shells)
    Process {
        id: userScanProc
        running: true
        command: [
            "sh", "-c",
            "awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ { g=$5; sub(/,.*/, \"\", g); print $1 \"\\t\" (length(g)>0 ? g : $1) }' /etc/passwd"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (let line of text.split("\n")) {
                    if (!line.trim()) continue
                    const parts = line.split("\t")
                    if (parts.length >= 1 && parts[0]) {
                        found.push({
                            username: parts[0].trim(),
                            displayName: (parts[1] && parts[1].trim().length > 0) ? parts[1].trim() : parts[0].trim()
                        })
                    }
                }
                if (found.length > 0) {
                    greeterRoot.users = found
                    greeterRoot.userIndex = 0
                }
            }
        }
    }

    // 2. Discover Installed Wayland Sessions (/usr/share/wayland-sessions)
    Process {
        id: sessionScanProc
        running: true
        command: [
            "sh", "-c",
            "for f in /usr/share/wayland-sessions/*.desktop; do [ -f \"$f\" ] || continue; " +
            "nm=$(awk -F= '/^Name=/{print $2; exit}' \"$f\"); " +
            "ex=$(awk -F= '/^Exec=/{sub(/^Exec=/, \"\"); print; exit}' \"$f\"); " +
            "[ -n \"$nm\" ] && [ -n \"$ex\" ] && printf '%s\\t%s\\n' \"$nm\" \"$ex\"; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (let line of text.split("\n")) {
                    if (!line.trim()) continue
                    const idx = line.indexOf("\t")
                    if (idx <= 0) continue
                    const nm = line.slice(0, idx).trim()
                    const ex = line.slice(idx + 1).trim()
                    if (nm && ex) found.push({ name: nm, exec: ex })
                }
                if (found.length > 0) {
                    found.sort((a, b) => {
                        const ah = a.name.toLowerCase().includes("hyprland") ? 0 : 1
                        const bh = b.name.toLowerCase().includes("hyprland") ? 0 : 1
                        if (ah !== bh) return ah - bh
                        return a.name.localeCompare(b.name)
                    })
                    greeterRoot.sessions = found
                    greeterRoot.sessionIndex = 0
                }
            }
        }
    }

    // 3. Greetd Authentication State Machine
    function parseExecArgv(cmdStr) {
        const parts = (cmdStr || "Hyprland").trim().match(/(?:[^\s\x22]+|\x22[^\x22]*\x22)+/g) || ["Hyprland"]
        return parts.map(p => p.replace(/^\x22|\x22$/g, ""))
    }

    function submitCredentials(inputText) {
        if (authInProgress) return
        if (!selectedUser) {
            statusIsError = true
            statusMessage = "No user account selected."
            return
        }
        if (!Greetd.available) {
            statusIsError = true
            statusMessage = "greetd socket unavailable (preview mode)."
            shakeTick += 1
            return
        }

        statusIsError = false
        statusMessage = ""
        authInProgress = true

        if (awaitingFollowup) {
            awaitingFollowup = false
            Greetd.respond(inputText)
        } else {
            pendingPassword = inputText
            Greetd.createSession(selectedUser)
        }
    }

    function selectUser(idx) {
        if (idx === userIndex || idx < 0 || idx >= users.length) return
        if (Greetd.available && Greetd.state !== GreetdState.Inactive) {
            Greetd.cancelSession()
        }
        userIndex = idx
        authInProgress = false
        awaitingFollowup = false
        pendingPassword = ""
        statusMessage = ""
        statusIsError = false
        promptPlaceholder = "Password"
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) {
                greeterRoot.statusIsError = true
                greeterRoot.statusMessage = message || "Authentication message error."
                greeterRoot.authInProgress = false
                greeterRoot.shakeTick += 1
                return
            }

            if (responseRequired) {
                if (greeterRoot.pendingPassword.length > 0 && !echoResponse) {
                    const pw = greeterRoot.pendingPassword
                    greeterRoot.pendingPassword = ""
                    Greetd.respond(pw)
                } else {
                    greeterRoot.promptPlaceholder = message || "Password"
                    greeterRoot.responseEcho = echoResponse
                    greeterRoot.awaitingFollowup = true
                    greeterRoot.authInProgress = false
                }
            } else if (message) {
                greeterRoot.statusIsError = false
                greeterRoot.statusMessage = message
            }
        }

        function onAuthFailure(message) {
            greeterRoot.authInProgress = false
            greeterRoot.awaitingFollowup = false
            greeterRoot.pendingPassword = ""
            greeterRoot.statusIsError = true
            greeterRoot.statusMessage = message || "The password is incorrect. Try again."
            greeterRoot.shakeTick += 1
        }

        function onError(err) {
            greeterRoot.authInProgress = false
            greeterRoot.awaitingFollowup = false
            greeterRoot.pendingPassword = ""
            greeterRoot.statusIsError = true
            greeterRoot.statusMessage = err || "Authentication service error."
            greeterRoot.shakeTick += 1
        }

        function onReadyToLaunch() {
            const argv = greeterRoot.parseExecArgv(greeterRoot.selectedSession.exec)
            Greetd.launch(argv)
        }
    }

    // 4. Multi-Monitor Full-Screen Win11 Greeter Surfaces
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property int index: (Quickshell.screens.length > 0 && Quickshell.screens[0] === modelData) ? 0 : 1
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "#0B162C"

            WlrLayershell.namespace: "win11-greeter"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.index === 0 ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Connections {
                target: greeterRoot
                function onShakeTickChanged() {
                    if (win.index === 0) {
                        pwdInput.text = ""
                        shakeAnim.restart()
                        pwdInput.forceActiveFocus()
                    }
                }
                function onPromptVisibleChanged() {
                    if (win.index === 0 && greeterRoot.promptVisible) {
                        pwdInput.forceActiveFocus()
                    }
                }
                function onAwaitingFollowupChanged() {
                    if (win.index === 0 && greeterRoot.awaitingFollowup) {
                        pwdInput.text = ""
                        pwdInput.forceActiveFocus()
                    }
                }
            }

            Item {
                id: bgSource
                anchors.fill: parent
                visible: false

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: greeterRoot.lightMode ? "#DCEEFF" : "#0B162C" }
                        GradientStop { position: 0.55; color: greeterRoot.lightMode ? "#B6DCFE" : "#122B59" }
                        GradientStop { position: 1.0; color: greeterRoot.lightMode ? "#90C2F9" : "#0A101F" }
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) * 0.85
                    height: width
                    radius: width / 2
                    opacity: greeterRoot.lightMode ? 0.55 : 0.42
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#60CDFF" }
                        GradientStop { position: 0.5; color: "#0067C0" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Image {
                    anchors.fill: parent
                    source: greeterRoot.wallUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blurMax: 64
                blur: greeterRoot.promptVisible ? 0.72 : 0.0
                Behavior on blur { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            }

            Rectangle {
                anchors.fill: parent
                color: greeterRoot.promptVisible
                    ? (greeterRoot.lightMode ? "#38FFFFFF" : "#58000000")
                    : "#22000000"
                Behavior on color { ColorAnimation { duration: 280 } }
            }

            Item {
                anchors.fill: parent
                focus: win.index === 0 && !greeterRoot.promptVisible

                Keys.onPressed: (event) => {
                    if (!greeterRoot.promptVisible && event.key !== Qt.Key_Escape) {
                        greeterRoot.promptVisible = true
                        event.accepted = true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        greeterRoot.powerMenuOpen = false
                        greeterRoot.sessionMenuOpen = false
                        if (!greeterRoot.promptVisible) {
                            greeterRoot.promptVisible = true
                        }
                    }
                }
            }

            // Stage 1: Centered Clock Curtain
            Column {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: Math.round(parent.height * 0.14)
                }
                spacing: 6
                opacity: greeterRoot.promptVisible ? 0.0 : 1.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 220 } }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(gClock.date, "h:mm")
                    font.family: greeterRoot.fontFamily
                    font.pixelSize: 96
                    font.weight: Font.DemiBold
                    color: "#FFFFFF"
                    style: Text.Outline
                    styleColor: "#33000000"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(gClock.date, "dddd, MMMM d")
                    font.family: greeterRoot.fontFamily
                    font.pixelSize: 22
                    font.weight: Font.Medium
                    color: "#F0FFFFFF"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 28
                    text: "Click or press any key to sign in"
                    font.family: greeterRoot.fontFamily
                    font.pixelSize: 13
                    color: "#A8FFFFFF"
                }
            }

            // Stage 2: WinUI 3 Sign-In Prompt
            ColumnLayout {
                id: signInCol
                visible: win.index === 0 && opacity > 0.01
                opacity: greeterRoot.promptVisible ? 1.0 : 0.0
                anchors.centerIn: parent
                width: 312
                spacing: 14

                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 116
                    implicitHeight: 116
                    radius: 58
                    color: greeterRoot.acrylicBg
                    border.width: 2
                    border.color: "#44FFFFFF"

                    ClippingRectangle {
                        anchors { fill: parent; margins: 3 }
                        radius: 55
                        color: greeterRoot.accent

                        Image {
                            id: avatarImg
                            anchors.fill: parent
                            source: greeterRoot.selectedUser
                                ? ("file:///var/lib/AccountsService/icons/" + greeterRoot.selectedUser)
                                : "file:///etc/greetd/win11/avatar.png"
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }

                        Image {
                            id: fallbackAvatar
                            anchors.fill: parent
                            visible: avatarImg.status !== Image.Ready && status === Image.Ready
                            source: "file:///etc/greetd/win11/avatar.png"
                            fillMode: Image.PreserveAspectCrop
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: avatarImg.status !== Image.Ready && fallbackAvatar.status !== Image.Ready
                            text: greeterRoot.selectedDisplayName.charAt(0).toUpperCase()
                            font.family: greeterRoot.fontFamily
                            font.pixelSize: 44
                            font.weight: Font.DemiBold
                            color: greeterRoot.accentText
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: greeterRoot.selectedDisplayName
                    font.family: greeterRoot.fontFamily
                    font.pixelSize: 24
                    font.weight: Font.SemiBold
                    color: "#FFFFFF"
                }

                Item {
                    id: inputWrap
                    Layout.fillWidth: true
                    implicitHeight: 40

                    property real shakeX: 0
                    transform: Translate { x: inputWrap.shakeX }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: inputWrap; property: "shakeX"; to: -10; duration: 45 }
                        NumberAnimation { target: inputWrap; property: "shakeX"; to: 10;  duration: 45 }
                        NumberAnimation { target: inputWrap; property: "shakeX"; to: -6;  duration: 45 }
                        NumberAnimation { target: inputWrap; property: "shakeX"; to: 6;   duration: 45 }
                        NumberAnimation { target: inputWrap; property: "shakeX"; to: 0;   duration: 45 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 4
                            color: greeterRoot.inputBg
                            border.width: 1
                            border.color: greeterRoot.statusIsError ? "#FF5C5C" : greeterRoot.strokeOuter
                            clip: true

                            Rectangle {
                                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                                height: 2
                                width: (pwdInput.activeFocus || greeterRoot.statusIsError) ? parent.width : 0
                                color: greeterRoot.statusIsError ? "#FF5C5C" : greeterRoot.accent
                                Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 6 }
                                spacing: 6

                                TextInput {
                                    id: pwdInput
                                    Layout.fillWidth: true
                                    enabled: !greeterRoot.authInProgress
                                    echoMode: (greeterRoot.showPassword || greeterRoot.responseEcho)
                                        ? TextInput.Normal : TextInput.Password
                                    passwordCharacter: "●"
                                    color: greeterRoot.textPrimary
                                    font.family: greeterRoot.fontFamily
                                    font.pixelSize: 14
                                    selectionColor: greeterRoot.accent
                                    selectedTextColor: greeterRoot.accentText
                                    clip: true

                                    onTextEdited: {
                                        if (greeterRoot.statusIsError) {
                                            greeterRoot.statusIsError = false
                                            greeterRoot.statusMessage = ""
                                        }
                                    }
                                    Keys.onReturnPressed: greeterRoot.submitCredentials(text)
                                    Keys.onEnterPressed: greeterRoot.submitCredentials(text)
                                    Keys.onEscapePressed: {
                                        if (text.length > 0) text = ""
                                        else greeterRoot.promptVisible = false
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: parent.text.length === 0
                                        text: greeterRoot.authInProgress ? "Signing in..." : greeterRoot.promptPlaceholder
                                        font: parent.font
                                        color: greeterRoot.textTertiary
                                    }
                                }

                                Rectangle {
                                    visible: pwdInput.text.length > 0 && !greeterRoot.responseEcho && !greeterRoot.authInProgress
                                    implicitWidth: 26; implicitHeight: 26; radius: 4
                                    color: eyeMa.containsMouse ? greeterRoot.cardHover : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: greeterRoot.showPassword ? "󰈉" : "󰈈"
                                        font.family: greeterRoot.iconFont; font.pixelSize: 14
                                        color: greeterRoot.textSecondary
                                    }
                                    MouseArea {
                                        id: eyeMa
                                        anchors.fill: parent; hoverEnabled: true
                                        onPressed: greeterRoot.showPassword = true
                                        onReleased: greeterRoot.showPassword = false
                                        onCanceled: greeterRoot.showPassword = false
                                    }
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: 40; implicitHeight: 40; radius: 4
                            color: subMa.containsMouse ? greeterRoot.accentHover : greeterRoot.accent
                            opacity: greeterRoot.authInProgress ? 0.65 : 1.0

                            Text {
                                anchors.centerIn: parent
                                text: greeterRoot.authInProgress ? "󰔟" : "󰁔"
                                font.family: greeterRoot.iconFont; font.pixelSize: 16
                                color: greeterRoot.accentText
                            }
                            MouseArea {
                                id: subMa
                                anchors.fill: parent; hoverEnabled: true
                                enabled: !greeterRoot.authInProgress
                                cursorShape: Qt.PointingHandCursor
                                onClicked: greeterRoot.submitCredentials(pwdInput.text)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: greeterRoot.statusMessage.length > 0
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: greeterRoot.statusMessage
                    font.family: greeterRoot.fontFamily
                    font.pixelSize: 12
                    color: greeterRoot.statusIsError ? "#FF8A8A" : "#E6FFFFFF"
                }
            }

            // Bottom-Left: User Switcher
            Column {
                visible: win.index === 0 && greeterRoot.promptVisible && greeterRoot.users.length > 1
                anchors { left: parent.left; bottom: parent.bottom; margins: 28 }
                spacing: 6

                Repeater {
                    model: greeterRoot.users
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === greeterRoot.userIndex

                        width: Math.max(164, uRow.implicitWidth + 24)
                        height: 40
                        radius: 6
                        color: sel ? greeterRoot.acrylicBg
                             : (uMa.containsMouse ? "#44FFFFFF" : "transparent")
                        border.width: sel ? 1 : 0
                        border.color: greeterRoot.accent

                        RowLayout {
                            id: uRow
                            anchors { fill: parent; leftMargin: 10; rightMargin: 12 }
                            spacing: 10

                            Rectangle {
                                implicitWidth: 26; implicitHeight: 26; radius: 13
                                color: greeterRoot.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.displayName.charAt(0).toUpperCase()
                                    font.family: greeterRoot.fontFamily; font.pixelSize: 11; font.weight: Font.Bold
                                    color: greeterRoot.accentText
                                }
                            }
                            Text {
                                text: modelData.displayName
                                font.family: greeterRoot.fontFamily; font.pixelSize: 12
                                font.weight: sel ? Font.DemiBold : Font.Normal
                                color: "#FFFFFF"
                            }
                        }

                        MouseArea {
                            id: uMa
                            anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: greeterRoot.selectUser(index)
                        }
                    }
                }
            }

            // Bottom-Right: Session Picker, Theme Toggle & Power Controls
            RowLayout {
                visible: win.index === 0 && greeterRoot.promptVisible
                anchors { right: parent.right; bottom: parent.bottom; margins: 28 }
                spacing: 8

                Rectangle {
                    implicitWidth: sessRow.implicitWidth + 20
                    implicitHeight: 36
                    radius: 6
                    color: (greeterRoot.sessionMenuOpen || sessMa.containsMouse) ? greeterRoot.acrylicBg : "#40000000"
                    border.width: 1; border.color: "#28FFFFFF"

                    RowLayout {
                        id: sessRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            text: "󰍹"
                            font.family: greeterRoot.iconFont; font.pixelSize: 14; color: greeterRoot.accent
                        }
                        Text {
                            text: greeterRoot.selectedSession.name
                            font.family: greeterRoot.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                            color: "#FFFFFF"
                        }
                    }
                    MouseArea {
                        id: sessMa
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            greeterRoot.powerMenuOpen = false
                            greeterRoot.sessionMenuOpen = !greeterRoot.sessionMenuOpen
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 36; implicitHeight: 36; radius: 6
                    color: thMa.containsMouse ? greeterRoot.acrylicBg : "#40000000"
                    border.width: 1; border.color: "#28FFFFFF"
                    Text {
                        anchors.centerIn: parent
                        text: greeterRoot.lightMode ? "󰖔" : "󰖨"
                        font.family: greeterRoot.iconFont; font.pixelSize: 16; color: "#FFFFFF"
                    }
                    MouseArea {
                        id: thMa
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: greeterRoot.lightMode = !greeterRoot.lightMode
                    }
                }

                Rectangle {
                    implicitWidth: 36; implicitHeight: 36; radius: 6
                    color: (greeterRoot.powerMenuOpen || pwrMa.containsMouse) ? greeterRoot.acrylicBg : "#40000000"
                    border.width: 1; border.color: "#28FFFFFF"
                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        font.family: greeterRoot.iconFont; font.pixelSize: 16; color: "#FFFFFF"
                    }
                    MouseArea {
                        id: pwrMa
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            greeterRoot.sessionMenuOpen = false
                            greeterRoot.powerMenuOpen = !greeterRoot.powerMenuOpen
                        }
                    }
                }
            }

            // Session Flyout
            Rectangle {
                visible: win.index === 0 && greeterRoot.sessionMenuOpen
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: 112; bottomMargin: 72 }
                width: 210
                height: sessListCol.implicitHeight + 12
                radius: 8
                color: greeterRoot.acrylicBg
                border.width: 1; border.color: greeterRoot.strokeOuter

                ColumnLayout {
                    id: sessListCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
                    spacing: 2

                    Repeater {
                        model: greeterRoot.sessions
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool sel: index === greeterRoot.sessionIndex
                            Layout.fillWidth: true; implicitHeight: 34; radius: 4
                            color: sel ? greeterRoot.cardHover : (sOptMa.containsMouse ? greeterRoot.cardHover : "transparent")

                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: greeterRoot.fontFamily; font.pixelSize: 12
                                    font.weight: sel ? Font.DemiBold : Font.Normal
                                    color: greeterRoot.textPrimary; elide: Text.ElideRight
                                }
                                Text {
                                    visible: sel
                                    text: "󰄬"; font.family: greeterRoot.iconFont; font.pixelSize: 13
                                    color: greeterRoot.accent
                                }
                            }
                            MouseArea {
                                id: sOptMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    greeterRoot.sessionIndex = index
                                    greeterRoot.sessionMenuOpen = false
                                }
                            }
                        }
                    }
                }
            }

            // Power Flyout
            Rectangle {
                visible: win.index === 0 && greeterRoot.powerMenuOpen
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: 28; bottomMargin: 72 }
                width: 164
                height: pwrCol.implicitHeight + 12
                radius: 8
                color: greeterRoot.acrylicBg
                border.width: 1; border.color: greeterRoot.strokeOuter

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
                            Layout.fillWidth: true; implicitHeight: 34; radius: 4
                            color: paMa.containsMouse ? greeterRoot.cardHover : "transparent"

                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 10
                                Text { text: modelData.icon; font.family: greeterRoot.iconFont; font.pixelSize: 14; color: greeterRoot.textPrimary }
                                Text { text: modelData.label; font.family: greeterRoot.fontFamily; font.pixelSize: 12; color: greeterRoot.textPrimary }
                            }
                            MouseArea {
                                id: paMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    greeterRoot.powerMenuOpen = false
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

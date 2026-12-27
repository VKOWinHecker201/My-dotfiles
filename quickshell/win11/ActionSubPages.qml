import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import "components"

ColumnLayout {
    id: subRoot
    spacing: 0

    property var wifiNetworks: []
    property bool wifiScanning: false
    property string wifiStatus: ""
    property string wifiPromptSsid: ""
    property string wifiPasswordText: ""

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btPowered: !!(btAdapter && btAdapter.enabled)
    readonly property bool btScanning: !!(btAdapter && btAdapter.discovering)
    readonly property var btDevices: {
        const src = (btAdapter && btAdapter.devices) ? [...btAdapter.devices.values] : [...Bluetooth.devices.values]
        const list = src.filter(d => d && (d.name || d.deviceName || d.address))
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            const na = (a.name || a.deviceName || a.address).toLowerCase()
            const nb = (b.name || b.deviceName || b.address).toLowerCase()
            return na.localeCompare(nb)
        })
        return list
    }

    readonly property var outputSinks: {
        return [...Pipewire.nodes.values].filter(n => n && n.isSink && !n.isStream)
    }

    readonly property var appStreams: {
        return [...Pipewire.nodes.values].filter(n => n && n.isStream && !n.isSink)
    }

    PwObjectTracker {
        objects: subRoot.outputSinks.concat(subRoot.appStreams)
    }

    Connections {
        target: ShellState
        function onActionSubPageChanged() {
            subRoot.wifiPromptSsid = ""
            subRoot.wifiPasswordText = ""
            subRoot.wifiStatus = ""
            if (ShellState.actionSubPage === "wifi") subRoot.refreshWifi(false)
            else if (ShellState.actionSubPage !== "bluetooth" && subRoot.btAdapter && subRoot.btAdapter.discovering) {
                subRoot.btAdapter.discovering = false
            }
        }
        function onActionOpenChanged() {
            if (!ShellState.actionOpen) {
                subRoot.wifiPromptSsid = ""
                subRoot.wifiPasswordText = ""
                if (subRoot.btAdapter && subRoot.btAdapter.discovering) subRoot.btAdapter.discovering = false
            }
        }
    }

    // --- 1. WI-FI (nmcli) ---
    function splitNmcliLine(line) {
        const cols = []
        let cur = ""
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length && line[i + 1] === ":") {
                cur += ":"
                i++
            } else if (line[i] === ":") {
                cols.push(cur)
                cur = ""
            } else {
                cur += line[i]
            }
        }
        cols.push(cur)
        return cols
    }

    Process {
        id: wifiListProc
        stdout: StdioCollector {
            onStreamFinished: {
                subRoot.wifiScanning = false
                const bySsid = {}
                for (let line of text.split("\n")) {
                    if (!line.trim()) continue
                    const cols = subRoot.splitNmcliLine(line)
                    if (cols.length < 4) continue
                    const inUse = cols[0].trim() === "*"
                    const ssid = cols[1].trim()
                    const signal = parseInt(cols[2], 10) || 0
                    const sec = cols[3].trim()
                    if (!ssid) continue

                    const existing = bySsid[ssid]
                    if (!existing || inUse || (!existing.connected && signal > existing.signal)) {
                        bySsid[ssid] = {
                            ssid: ssid,
                            connected: inUse,
                            signal: signal,
                            secured: sec.length > 0 && sec !== "--"
                        }
                    }
                }
                const arr = Object.values(bySsid)
                arr.sort((a, b) => {
                    if (a.connected !== b.connected) return a.connected ? -1 : 1
                    return b.signal - a.signal
                })
                subRoot.wifiNetworks = arr
            }
        }
    }

    Process {
        id: wifiActionProc
        onExited: (exitCode) => {
            if (exitCode !== 0 && subRoot.wifiPromptSsid === "") {
                subRoot.wifiStatus = "Could not connect (check password or saved profile)"
            } else if (exitCode === 0) {
                subRoot.wifiStatus = ""
                subRoot.wifiPromptSsid = ""
                subRoot.wifiPasswordText = ""
                if (subRoot.btAdapter && subRoot.btAdapter.discovering) subRoot.btAdapter.discovering = false
            }
            subRoot.refreshWifi(false)
        }
    }

    function refreshWifi(forceRescan) {
        if (wifiListProc.running) wifiListProc.running = false
        wifiScanning = true
        wifiListProc.command = [
            "nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
            "dev", "wifi", "list", "--rescan", forceRescan ? "yes" : "auto"
        ]
        wifiListProc.running = true
    }

    function connectWifi(ssid, password) {
        if (!ssid) return
        wifiStatus = "Connecting to " + ssid + "..."
        if (password && password.length > 0) {
            wifiActionProc.command = ["nmcli", "dev", "wifi", "connect", ssid, "password", password]
        } else {
            wifiActionProc.command = ["nmcli", "dev", "wifi", "connect", ssid]
        }
        wifiActionProc.running = true
    }

    function disconnectWifi(ssid) {
        if (!ssid) return
        wifiStatus = "Disconnecting..."
        wifiActionProc.command = ["nmcli", "connection", "down", ssid]
        wifiActionProc.running = true
    }

    // --- 2. BLUETOOTH (Native BlueZ via Quickshell.Bluetooth) ---
    Timer {
        id: btScanTimeout
        interval: 15000
        repeat: false
        onTriggered: {
            if (subRoot.btAdapter && subRoot.btAdapter.discovering) {
                subRoot.btAdapter.discovering = false
            }
        }
    }

    function startBtScan() {
        if (!btAdapter) return
        if (!btAdapter.enabled) btAdapter.enabled = true
        if (btAdapter.discovering) {
            btAdapter.discovering = false
            btScanTimeout.stop()
        } else {
            btAdapter.discovering = true
            btScanTimeout.restart()
        }
    }

    function toggleBtDevice(dev) {
        if (!dev) return
        if (dev.pairing) {
            dev.cancelPair()
        } else if (dev.connected) {
            dev.disconnect()
        } else if (dev.paired) {
            dev.connect()
        } else {
            dev.pair()
        }
    }

    // --- 3. SHARED HEADER ---
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        Layout.rightMargin: 14
        Layout.topMargin: 12
        Layout.bottomMargin: 10
        spacing: 8

        FluentButton {
            variant: "subtle"
            icon: "󰁍"
            iconSize: 16
            tooltip: "Back to Quick Settings"
            tooltipEdge: "bottom"
            onClicked: ShellState.actionSubPage = ""
        }

        Text {
            Layout.fillWidth: true
            text: ShellState.actionSubPage === "wifi" ? "Wi-Fi"
                : (ShellState.actionSubPage === "bluetooth" ? "Bluetooth"
                : (ShellState.actionSubPage === "power" ? "Battery & power" : "Sound output & mixer"))
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: Theme.textPrimary
        }

        FluentButton {
            visible: ShellState.actionSubPage !== "power"
            icon: ShellState.actionSubPage === "audio" ? "󰒓" : "󰑐"
            loading: (ShellState.actionSubPage === "wifi" && subRoot.wifiScanning)
                  || (ShellState.actionSubPage === "bluetooth" && subRoot.btScanning)
            tooltip: ShellState.actionSubPage === "wifi" ? "Rescan networks"
                   : (ShellState.actionSubPage === "bluetooth" ? subRoot.btScanning ? "Stop scanning" : "Scan for Bluetooth devices" : "Open Pavucontrol")
            tooltipEdge: "bottom"
            onClicked: {
                if (ShellState.actionSubPage === "wifi") subRoot.refreshWifi(true)
                else if (ShellState.actionSubPage === "bluetooth") subRoot.startBtScan()
                else {
                    ShellState.closeAll()
                    Quickshell.execDetached(["pavucontrol"])
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Theme.divider
    }

    // --- SUB-PAGE A: WI-FI ---
    ColumnLayout {
        visible: ShellState.actionSubPage === "wifi"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.margins: 12
        spacing: 8

        Rectangle {
            visible: subRoot.wifiPromptSsid.length > 0
            Layout.fillWidth: true
            implicitHeight: pwdCol.implicitHeight + 16
            radius: Theme.radiusCard
            color: Theme.cardBg
            border.width: 1; border.color: Theme.accent

            ColumnLayout {
                id: pwdCol
                anchors { fill: parent; margins: 8 }
                spacing: 6

                Text {
                    text: "Password for " + subRoot.wifiPromptSsid
                    font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    FluentTextBox {
                        id: wifiPwdInput
                        Layout.fillWidth: true
                        implicitHeight: 32
                        pixelSize: 12
                        passwordMode: true
                        placeholderText: "Enter network security key"
                        onTextEdited: (t) => subRoot.wifiPasswordText = t
                        onAccepted: subRoot.connectWifi(subRoot.wifiPromptSsid, text)
                        onEscapePressed: {
                            subRoot.wifiPromptSsid = ""
                            clear()
                        }
                    }

                    FluentButton {
                        variant: "accent"
                        text: "Join"
                        onClicked: subRoot.connectWifi(subRoot.wifiPromptSsid, wifiPwdInput.text)
                    }
                }
            }
        }

        Text {
            visible: subRoot.wifiStatus.length > 0
            Layout.fillWidth: true
            text: subRoot.wifiStatus
            font.family: Theme.fontFamily; font.pixelSize: 11
            color: Theme.accent
            elide: Text.ElideRight
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: subRoot.wifiNetworks

            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                implicitHeight: 48
                radius: Theme.radiusCard
                color: modelData.connected ? Theme.cardSelected
                     : (netMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                border.width: 1
                border.color: modelData.connected ? Theme.accent : Theme.divider

                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                    spacing: 10

                    Text {
                        font.family: Theme.iconFont; font.pixelSize: 16
                        color: modelData.connected ? Theme.accent : Theme.textPrimary
                        text: modelData.signal >= 70 ? "󰤨"
                            : (modelData.signal >= 45 ? "󰤥"
                            : (modelData.signal >= 20 ? "󰤢" : "󰤟"))
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: modelData.ssid
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            font.weight: modelData.connected ? Font.DemiBold : Font.Normal
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        Text {
                            text: modelData.connected
                                ? "Connected, secured"
                                : ((modelData.secured ? "Secured" : "Open") + "  •  " + modelData.signal + "%")
                            font.family: Theme.fontFamily; font.pixelSize: 10
                            color: modelData.connected ? Theme.accent : Theme.textSecondary
                        }
                    }

                    Rectangle {
                        visible: !modelData.connected && modelData.secured
                        implicitWidth: 26; implicitHeight: 26; radius: Theme.radiusControl
                        color: keyMa.containsMouse ? Theme.cardHover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "󰌋"
                            font.family: Theme.iconFont; font.pixelSize: 13
                            color: Theme.textSecondary
                        }
                        MouseArea {
                            id: keyMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                subRoot.wifiPromptSsid = modelData.ssid
                                wifiPwdInput.text = ""
                                wifiPwdInput.forceInputFocus()
                            }
                        }
                    }
                }

                MouseArea {
                    id: netMa
                    anchors { fill: parent; rightMargin: (!modelData.connected && modelData.secured) ? 36 : 0 }
                    hoverEnabled: true
                    onClicked: {
                        if (modelData.connected) subRoot.disconnectWifi(modelData.ssid)
                        else subRoot.connectWifi(modelData.ssid, "")
                    }
                }
            }
        }
    }

    // --- SUB-PAGE B: BLUETOOTH (Native BlueZ) ---
    ColumnLayout {
        visible: ShellState.actionSubPage === "bluetooth"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.margins: 12
        spacing: 8

        // Adapter Power Row
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: Theme.radiusCard
            color: Theme.cardBg
            border.width: 1; border.color: Theme.divider

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: !subRoot.btAdapter ? "No Bluetooth adapter found"
                        : (subRoot.btScanning ? "Scanning for nearby devices..."
                           : (subRoot.btPowered ? (subRoot.btAdapter.name || "Bluetooth is on") : "Bluetooth is off"))
                    font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                    color: subRoot.btScanning ? Theme.accent : Theme.textPrimary
                    elide: Text.ElideRight
                }

                FluentToggleSwitch {
                    visible: subRoot.btAdapter !== null
                    showStatusText: false
                    checked: subRoot.btPowered
                    onToggled: (next) => {
                        if (subRoot.btAdapter) {
                            subRoot.btAdapter.enabled = next
                            ShellState.btEnabled = next
                        }
                    }
                }
            }
        }

        Item {
            visible: !subRoot.btPowered || subRoot.btDevices.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Text {
                anchors.centerIn: parent
                text: !subRoot.btAdapter ? "BlueZ adapter unavailable."
                    : (!subRoot.btPowered ? "Turn on Bluetooth to see devices."
                       : "No devices found yet.\nClick scan above to discover nearby devices.")
                horizontalAlignment: Text.AlignHCenter
                font.family: Theme.fontFamily; font.pixelSize: 12
                color: Theme.textSecondary
            }
        }

        ListView {
            visible: subRoot.btPowered && subRoot.btDevices.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: subRoot.btDevices

            delegate: Rectangle {
                id: btCard
                required property var modelData
                readonly property string devTitle: modelData.name || modelData.deviceName || modelData.address
                readonly property int batPct: modelData.batteryAvailable ? Math.round(modelData.battery * 100) : -1

                width: ListView.view.width
                implicitHeight: 54
                radius: Theme.radiusCard
                color: modelData.connected ? Theme.cardSelected
                     : (btMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                border.width: 1
                border.color: modelData.connected ? Theme.accent : Theme.divider

                MouseArea {
                    id: btMa
                    anchors { fill: parent; rightMargin: modelData.paired ? 66 : 0 }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: subRoot.toggleBtDevice(modelData)
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                    spacing: 10

                    IconImage {
                        implicitSize: 20
                        source: Quickshell.iconPath(modelData.icon || "bluetooth", "bluetooth")
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: btCard.devTitle
                                font.family: Theme.fontFamily; font.pixelSize: 12
                                font.weight: modelData.connected ? Font.DemiBold : Font.Normal
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            // Native BlueZ Battery Badge
                            Rectangle {
                                visible: btCard.batPct >= 0
                                implicitWidth: btBatTxt.implicitWidth + 10
                                implicitHeight: 18
                                radius: 9
                                color: Theme.accentSoft

                                Text {
                                    id: btBatTxt
                                    anchors.centerIn: parent
                                    text: "󰁹 " + btCard.batPct + "%"
                                    font.family: Theme.fontFamily; font.pixelSize: 10; font.weight: Font.DemiBold
                                    color: Theme.accent
                                }
                            }
                        }

                        Text {
                            text: modelData.pairing ? "Pairing... (click to cancel)"
                                : (modelData.connected ? "Connected  •  Click to disconnect"
                                   : (modelData.paired ? "Paired  •  Click to connect" : "Available  •  Click to pair"))
                            font.family: Theme.fontFamily; font.pixelSize: 10
                            color: (modelData.connected || modelData.pairing) ? Theme.accent : Theme.textSecondary
                            elide: Text.ElideRight
                        }
                    }

                    FluentProgressRing {
                        visible: modelData.pairing
                        running: modelData.pairing
                        implicitWidth: 16; implicitHeight: 16
                        strokeWidth: 2.0
                    }

                    // Trust & Forget Actions for Paired Devices
                    RowLayout {
                        visible: modelData.paired && !modelData.pairing
                        spacing: 2

                        FluentButton {
                            variant: modelData.trusted ? "accent" : "subtle"
                            icon: modelData.trusted ? "󰒃" : "󰒄"
                            iconSize: 13
                            implicitWidth: 28; implicitHeight: 28
                            tooltip: modelData.trusted ? "Trusted (auto-reconnect enabled)" : "Trust device"
                            onClicked: modelData.trusted = !modelData.trusted
                        }

                        FluentButton {
                            variant: "destructive"
                            icon: "󰆴"
                            iconSize: 13
                            implicitWidth: 28; implicitHeight: 28
                            tooltip: "Forget device"
                            onClicked: modelData.forget()
                        }
                    }
                }
            }
        }
    }

    // --- SUB-PAGE C: AUDIO OUTPUT & APP MIXER ---
    Flickable {
        visible: ShellState.actionSubPage === "audio"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.margins: 12
        contentWidth: width
        contentHeight: audioCol.implicitHeight
        clip: true

        ColumnLayout {
            id: audioCol
            width: parent.width
            spacing: 10

            Text {
                text: "Output device"
                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.textSecondary
            }

            Repeater {
                model: subRoot.outputSinks
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isDefault: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id

                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: Theme.radiusCard
                    color: isDefault ? Theme.cardSelected
                         : (sinkMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                    border.width: 1
                    border.color: isDefault ? Theme.accent : Theme.divider

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 10

                        Text {
                            text: isDefault ? "󰕾" : "󰓃"
                            font.family: Theme.iconFont; font.pixelSize: 15
                            color: isDefault ? Theme.accent : Theme.textPrimary
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.description || modelData.nickname || modelData.name
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            font.weight: isDefault ? Font.DemiBold : Font.Normal
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: isDefault
                            text: "󰄬"
                            font.family: Theme.iconFont; font.pixelSize: 14
                            color: Theme.accent
                        }
                    }

                    MouseArea {
                        id: sinkMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: {
                            Pipewire.preferredDefaultAudioSink = modelData
                            Quickshell.execDetached(["wpctl", "set-default", modelData.id.toString()])
                        }
                    }
                }
            }

            Text {
                Layout.topMargin: 6
                text: "Volume mixer"
                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.textSecondary
            }

            Text {
                visible: subRoot.appStreams.length === 0
                text: "No apps currently playing audio"
                font.family: Theme.fontFamily; font.pixelSize: 11
                color: Theme.textTertiary
            }

            Repeater {
                model: subRoot.appStreams
                delegate: Rectangle {
                    required property var modelData
                    readonly property string appLabel:
                        (modelData.properties && modelData.properties["application.name"])
                        || modelData.nickname || modelData.description || modelData.name || "App"
                    readonly property var appEntry: DesktopEntries.heuristicLookup(appLabel)
                    readonly property real vol: (modelData.audio) ? Math.max(0, Math.min(1, modelData.audio.volume)) : 0
                    readonly property bool muted: !!(modelData.audio && modelData.audio.muted)

                    Layout.fillWidth: true
                    implicitHeight: 62
                    radius: Theme.radiusCard
                    color: Theme.cardBg
                    border.width: 1; border.color: Theme.divider

                    ColumnLayout {
                        anchors { fill: parent; margins: 10 }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            IconImage {
                                implicitSize: 16
                                source: Quickshell.iconPath(appEntry ? appEntry.icon : appLabel.toLowerCase(), "audio-volume-high")
                            }
                            Text {
                                Layout.fillWidth: true
                                text: appLabel
                                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }
                            Text {
                                text: muted ? "Muted" : (Math.round(vol * 100) + "%")
                                font.family: Theme.fontFamily; font.pixelSize: 11
                                color: Theme.textSecondary
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                implicitWidth: 24; implicitHeight: 24; radius: 4
                                color: mMa.containsMouse ? Theme.cardHover : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: muted ? "󰝟" : "󰕾"
                                    font.family: Theme.iconFont; font.pixelSize: 13
                                    color: muted ? Theme.textTertiary : Theme.textPrimary
                                }
                                MouseArea {
                                    id: mMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: { if (modelData.audio) modelData.audio.muted = !modelData.audio.muted }
                                }
                            }

                            Item {
                                id: appTrack
                                Layout.fillWidth: true
                                implicitHeight: 18

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 4; radius: 2
                                    color: Theme.cardHover

                                    Rectangle {
                                        width: Math.max(0, Math.min(parent.width, parent.width * (muted ? 0 : vol)))
                                        height: parent.height; radius: 2
                                        color: Theme.accent
                                    }
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(appTrack.width - width, appTrack.width * (muted ? 0 : vol) - width / 2))
                                    width: 14; height: 14; radius: 7
                                    color: Theme.sliderThumbBg
                                    border.width: 1; border.color: Theme.strokeOuter
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 7; height: 7; radius: 3.5
                                        color: Theme.accent
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    function setVol(mx) {
                                        if (!modelData.audio) return
                                        modelData.audio.muted = false
                                        modelData.audio.volume = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                                    }
                                    onPressed: (m) => setVol(m.x)
                                    onPositionChanged: (m) => { if (pressed) setVol(m.x) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- SUB-PAGE D: BATTERY & POWER DETAILS (Native UPower + PowerProfiles) ---
    Flickable {
        id: powerPage
        visible: ShellState.actionSubPage === "power"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.margins: 12
        contentWidth: width
        contentHeight: powerCol.implicitHeight
        clip: true

        readonly property var bat: UPower.displayDevice
        readonly property bool hasBat: !!(bat && bat.isLaptopBattery)
        readonly property int batPct: hasBat
            ? (bat.percentage <= 1 ? Math.round(bat.percentage * 100) : Math.round(bat.percentage))
            : 100
        readonly property var peripheralDevices: {
            return [...UPower.devices.values].filter(d => d && !d.isLaptopBattery && d.isPresent && d.percentage > 0)
        }

        function formatDuration(sec) {
            if (!sec || sec <= 0) return ""
            const totalMin = Math.round(sec / 60)
            const h = Math.floor(totalMin / 60)
            const m = totalMin % 60
            return h > 0 ? (h + "h " + m + "m") : (m + "m")
        }

        function stateDescription() {
            if (!hasBat) return "Desktop / AC Power"
            if (bat.state === UPowerDeviceState.FullyCharged) return "Fully charged"
            if (bat.state === UPowerDeviceState.Charging) {
                const eta = formatDuration(bat.timeToFull)
                return eta ? ("Charging  •  " + eta + " until full") : "Charging"
            }
            if (bat.state === UPowerDeviceState.Discharging) {
                const eta = formatDuration(bat.timeToEmpty)
                return eta ? (eta + " remaining") : "On battery"
            }
            return "Plugged in"
        }

        ColumnLayout {
            id: powerCol
            width: parent.width
            spacing: 10

            // Battery Hero Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: heroCol.implicitHeight + 24
                radius: Theme.radiusCard
                color: Theme.cardBg
                border.width: 1; border.color: Theme.divider

                ColumnLayout {
                    id: heroCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: powerPage.hasBat
                                ? (powerPage.bat.state === UPowerDeviceState.Charging ? "󰂄" : "󰁹")
                                : "󰚥"
                            font.family: Theme.iconFont; font.pixelSize: 28
                            color: Theme.accent
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: powerPage.hasBat ? (powerPage.batPct + "%") : "AC Power"
                                font.family: Theme.fontFamily; font.pixelSize: 22; font.weight: Font.SemiBold
                                color: Theme.textPrimary
                            }
                            Text {
                                Layout.fillWidth: true
                                text: powerPage.stateDescription()
                                font.family: Theme.fontFamily; font.pixelSize: 11
                                color: Theme.textSecondary; elide: Text.ElideRight
                            }
                        }
                    }

                    // Visual Charge Bar
                    Rectangle {
                        visible: powerPage.hasBat
                        Layout.fillWidth: true
                        implicitHeight: 6; radius: 3
                        color: Theme.cardHover

                        Rectangle {
                            width: parent.width * (Math.max(0, Math.min(100, powerPage.batPct)) / 100.0)
                            height: parent.height; radius: 3
                            color: powerPage.batPct <= 15 ? "#EF4444" : Theme.accent
                            Behavior on width { NumberAnimation { duration: 200 } }
                        }
                    }

                    // Live Watts, Capacity & Health Row
                    RowLayout {
                        visible: powerPage.hasBat
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            readonly property real watts: powerPage.bat ? Math.abs(powerPage.bat.changeRate) : 0
                            text: watts > 0.05 ? (watts.toFixed(1) + " W") : "Idle"
                            font.family: Theme.fontFamily; font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: powerPage.bat && powerPage.bat.energyCapacity > 0
                                ? (powerPage.bat.energy.toFixed(1) + " / " + powerPage.bat.energyCapacity.toFixed(1) + " Wh")
                                : ""
                            font.family: Theme.fontFamily; font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                        Text {
                            visible: !!(powerPage.bat && powerPage.bat.healthSupported)
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: "Health " + Math.round(powerPage.bat.healthPercentage) + "%"
                            font.family: Theme.fontFamily; font.pixelSize: 11
                            color: Theme.accent
                        }
                    }
                }
            }

            // Native Power Mode Selector (PowerProfiles)
            Text {
                text: "Power mode"
                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.textSecondary
            }

            Repeater {
                model: [
                    { id: PowerProfile.PowerSaver,  icon: "󰌪", title: "Best power efficiency", desc: "Extends battery life and lowers thermals", avail: true },
                    { id: PowerProfile.Balanced,    icon: "󰾅", title: "Balanced",              desc: "Automatic performance and energy balance", avail: true },
                    { id: PowerProfile.Performance, icon: "󰓅", title: "Best performance",      desc: "Maximum CPU & GPU throughput",             avail: PowerProfiles.hasPerformanceProfile }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isSel: PowerProfiles.profile === modelData.id

                    visible: modelData.avail
                    Layout.fillWidth: true
                    implicitHeight: 50
                    radius: Theme.radiusCard
                    color: isSel ? Theme.cardSelected : (pmMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                    border.width: 1; border.color: isSel ? Theme.accent : Theme.divider

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 10

                        Text {
                            text: modelData.icon
                            font.family: Theme.iconFont; font.pixelSize: 16
                            color: isSel ? Theme.accent : Theme.textPrimary
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                text: modelData.title
                                font.family: Theme.fontFamily; font.pixelSize: 12
                                font.weight: isSel ? Font.DemiBold : Font.Normal
                                color: Theme.textPrimary
                            }
                            Text {
                                text: modelData.desc
                                font.family: Theme.fontFamily; font.pixelSize: 10
                                color: Theme.textSecondary; elide: Text.ElideRight
                            }
                        }
                        Text {
                            visible: isSel
                            text: "󰄬"
                            font.family: Theme.iconFont; font.pixelSize: 14
                            color: Theme.accent
                        }
                    }

                    MouseArea {
                        id: pmMa
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            PowerProfiles.profile = modelData.id
                            ShellState.powerSaver = (modelData.id === PowerProfile.PowerSaver)
                        }
                    }
                }
            }

            // Connected Peripheral Batteries (Mouse / Headphones / Gamepads)
            Text {
                visible: powerPage.peripheralDevices.length > 0
                Layout.topMargin: 4
                text: "Connected devices"
                font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.textSecondary
            }

            Repeater {
                model: powerPage.peripheralDevices
                delegate: Rectangle {
                    required property var modelData
                    readonly property int dpct: modelData.percentage <= 1
                        ? Math.round(modelData.percentage * 100) : Math.round(modelData.percentage)

                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: Theme.radiusCard
                    color: Theme.cardBg
                    border.width: 1; border.color: Theme.divider

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 8
                        Text {
                            text: "󰂯"
                            font.family: Theme.iconFont; font.pixelSize: 14; color: Theme.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.model || modelData.nativePath || "Device"
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            color: Theme.textPrimary; elide: Text.ElideRight
                        }
                        Text {
                            text: dpct + "%"
                            font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }
    }
}

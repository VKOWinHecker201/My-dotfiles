import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "components"

FloatingWindow {
    id: tmWin
    visible: ShellState.taskMgrOpen
    title: "Task Manager"
    implicitWidth: 920
    implicitHeight: 620
    minimumSize: Qt.size(740, 480)
    color: "transparent"

    property string currentPage: "processes"   // "processes" | "performance"
    property string searchQuery: ""
    property string sortKey: "cpu"             // "cpu" | "mem" | "name"
    property bool paused: false
    property int selectedPid: -1

    property var processList: []
    property int totalProcesses: 0
    property int cpuPct: 0
    property int ramPct: 0
    property string ramUsedText: "-- / -- GiB"
    property string cpuTemp: "--°C"
    property string uptimeText: "--"
    property string loadAvgText: "--"
    property int cpuCores: 1
    property real netRxKbps: 0
    property real netTxKbps: 0

    // Rolling 60-sample history buffers for live Canvas sparklines
    property var cpuHistory: []
    property var ramHistory: []
    property var netHistory: []

    property real _prevRxBytes: -1
    property real _prevTxBytes: -1

    readonly property var navItems: [
        { id: "processes",   icon: "󰒋", label: "Processes" },
        { id: "performance", icon: "󰄪", label: "Performance" }
    ]

    readonly property var sortOptions: [
        { label: "Sort: CPU %",    value: "cpu" },
        { label: "Sort: Memory %", value: "mem" },
        { label: "Sort: Name",     value: "name" }
    ]

    onVisibleChanged: {
        if (!visible) {
            ShellState.taskMgrOpen = false
        } else {
            refreshNow()
        }
    }

    readonly property var filteredProcesses: {
        const q = searchQuery.trim().toLowerCase()
        let arr = q
            ? processList.filter(p => p.name.toLowerCase().includes(q) || p.user.toLowerCase().includes(q) || p.pid.toString().includes(q))
            : [...processList]

        arr.sort((a, b) => {
            if (sortKey === "mem") return b.rssKb - a.rssKb
            if (sortKey === "name") return a.name.localeCompare(b.name)
            return b.cpu - a.cpu
        })
        return arr
    }

    function formatMemory(rssKb) {
        if (rssKb >= 1048576) return (rssKb / 1048576).toFixed(2) + " GB"
        return (rssKb / 1024).toFixed(1) + " MB"
    }

    function formatNetRate(kbps) {
        if (kbps >= 1024) return (kbps / 1024).toFixed(2) + " MB/s"
        return kbps.toFixed(0) + " KB/s"
    }

    function pushSample(arr, val) {
        const next = arr.concat([val])
        return next.length > 60 ? next.slice(next.length - 60) : next
    }

    function refreshNow() {
        if (!statsProc.running) statsProc.running = true
        if (!procListProc.running) procListProc.running = true
    }

    function terminateSelected(forceKill) {
        if (selectedPid <= 1) return
        Quickshell.execDetached(["kill", forceKill ? "-9" : "-15", selectedPid.toString()])
        selectedPid = -1
        killRefreshTimer.restart()
    }

    Timer {
        id: killRefreshTimer
        interval: 450
        repeat: false
        onTriggered: tmWin.refreshNow()
    }

    Timer {
        interval: 2000
        repeat: true
        running: tmWin.visible && !tmWin.paused
        triggeredOnStart: true
        onTriggered: tmWin.refreshNow()
    }

    // --- 1. Process Table Collector ---
    Process {
        id: procListProc
        command: ["ps", "-eo", "pid=,user=,pcpu=,pmem=,rss=,comm=", "--sort=-pcpu"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const parsed = []
                for (let line of lines) {
                    const m = line.trim().match(/^(\d+)\s+(\S+)\s+([\d.]+)\s+([\d.]+)\s+(\d+)\s+(.+)$/)
                    if (!m) continue
                    parsed.push({
                        pid: parseInt(m[1], 10),
                        user: m[2],
                        cpu: parseFloat(m[3]) || 0,
                        mem: parseFloat(m[4]) || 0,
                        rssKb: parseInt(m[5], 10) || 0,
                        name: m[6].trim()
                    })
                }
                tmWin.totalProcesses = parsed.length
                tmWin.processList = parsed.slice(0, 120)
            }
        }
    }

    // --- 2. Performance Telemetry Collector ---
    Process {
        id: statsProc
        command: [
            "sh", "-c",
            "S1=$(head -n1 /proc/stat); sleep 0.2; S2=$(head -n1 /proc/stat); " +
            "CPU=$(printf '%s\\n%s\\n' \"$S1\" \"$S2\" | awk 'NR==1{u1=$2+$4;t1=$2+$4+$5} NR==2{u2=$2+$4;t2=$2+$4+$5; d=t2-t1; printf \"%d\", (d>0?(u2-u1)*100/d:0)}'); " +
            "MEM=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{u=t-a; printf \"%d|%.1f / %.1f GiB\", (t>0?u*100/t:0), u/1048576, t/1048576}' /proc/meminfo); " +
            "TEMP=$(awk '{printf \"%d°C\", $1/1000}' /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo '--°C'); " +
            "NET=$(awk 'NR>2 && $1 !~ /^lo:/ {rx+=$2; tx+=$10} END{printf \"%.0f|%.0f\", rx, tx}' /proc/net/dev); " +
            "UP=$(awk '{s=int($1); h=int(s/3600); m=int((s%3600)/60); printf \"%dh %dm\", h, m}' /proc/uptime); " +
            "LOAD=$(awk '{print $1\", \"$2\", \"$3}' /proc/loadavg); " +
            "CORES=$(nproc 2>/dev/null || echo 1); " +
            "printf '%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n' \"$CPU\" \"$MEM\" \"$TEMP\" \"$NET\" \"$UP\" \"$LOAD\" \"$CORES\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length < 7) return

                const cpu = Math.max(0, Math.min(100, parseInt(lines[0], 10) || 0))
                tmWin.cpuPct = cpu
                tmWin.cpuHistory = tmWin.pushSample(tmWin.cpuHistory, cpu)

                const mem = lines[1].split("|")
                if (mem.length >= 2) {
                    const rp = Math.max(0, Math.min(100, parseInt(mem[0], 10) || 0))
                    tmWin.ramPct = rp
                    tmWin.ramUsedText = mem[1]
                    tmWin.ramHistory = tmWin.pushSample(tmWin.ramHistory, rp)
                }

                tmWin.cpuTemp = lines[2]

                const net = lines[3].split("|")
                if (net.length >= 2) {
                    const rx = parseFloat(net[0]) || 0
                    const tx = parseFloat(net[1]) || 0
                    if (tmWin._prevRxBytes >= 0) {
                        tmWin.netRxKbps = Math.max(0, (rx - tmWin._prevRxBytes) / 2048.0)
                        tmWin.netTxKbps = Math.max(0, (tx - tmWin._prevTxBytes) / 2048.0)
                    }
                    tmWin._prevRxBytes = rx
                    tmWin._prevTxBytes = tx
                    const totalRate = tmWin.netRxKbps + tmWin.netTxKbps
                    tmWin.netHistory = tmWin.pushSample(tmWin.netHistory, totalRate)
                }

                tmWin.uptimeText = lines[4]
                tmWin.loadAvgText = lines[5]
                tmWin.cpuCores = parseInt(lines[6], 10) || 1
            }
        }
    }

    // Reusable Real-Time WinUI 3 Sparkline Graph Card
    component GraphCard: Rectangle {
        id: gCard
        property string title: ""
        property string valueText: ""
        property string subtitle: ""
        property var samples: []
        property real maxVal: 100
        property bool autoScale: false
        property color lineColor: Theme.accent

        Layout.fillWidth: true
        implicitHeight: 162
        radius: Theme.radiusCard
        color: Theme.cardBg
        border.width: 1; border.color: Theme.divider

        onSamplesChanged: sparkCanvas.requestPaint()
        onLineColorChanged: sparkCanvas.requestPaint()

        ColumnLayout {
            anchors { fill: parent; margins: 14 }
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Column {
                    Text {
                        text: gCard.title
                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Text {
                        text: gCard.subtitle
                        font.family: Theme.fontFamily; font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: gCard.valueText
                    font.family: Theme.fontFamily; font.pixelSize: 20; font.weight: Font.SemiBold
                    color: gCard.lineColor
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.radiusControl
                color: Theme.inputBg
                border.width: 1; border.color: Theme.divider
                clip: true

                Canvas {
                    id: sparkCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = width
                        const h = height
                        if (w <= 2 || h <= 2) return

                        // Subtle horizontal gridlines
                        ctx.strokeStyle = Theme.divider.toString()
                        ctx.lineWidth = 1
                        for (let g = 1; g <= 3; g++) {
                            const gy = Math.round(h * g / 4) + 0.5
                            ctx.beginPath()
                            ctx.moveTo(0, gy)
                            ctx.lineTo(w, gy)
                            ctx.stroke()
                        }

                        const data = gCard.samples
                        if (!data || data.length < 2) return

                        let ceiling = gCard.maxVal
                        if (gCard.autoScale) {
                            ceiling = 64
                            for (let v of data) if (v > ceiling) ceiling = v * 1.15
                        }

                        const stepX = w / 59.0
                        const startX = w - (data.length - 1) * stepX

                        // Soft area fill
                        ctx.beginPath()
                        ctx.moveTo(startX, h)
                        for (let i = 0; i < data.length; i++) {
                            const x = startX + i * stepX
                            const norm = Math.max(0, Math.min(1, data[i] / ceiling))
                            const y = h - norm * (h - 6) - 3
                            ctx.lineTo(x, y)
                        }
                        ctx.lineTo(w, h)
                        ctx.closePath()
                        ctx.fillStyle = Qt.rgba(gCard.lineColor.r, gCard.lineColor.g, gCard.lineColor.b, 0.22).toString()
                        ctx.fill()

                        // Crisp line stroke
                        ctx.beginPath()
                        for (let i = 0; i < data.length; i++) {
                            const x = startX + i * stepX
                            const norm = Math.max(0, Math.min(1, data[i] / ceiling))
                            const y = h - norm * (h - 6) - 3
                            if (i === 0) ctx.moveTo(x, y)
                            else ctx.lineTo(x, y)
                        }
                        ctx.strokeStyle = gCard.lineColor.toString()
                        ctx.lineWidth = 2
                        ctx.stroke()
                    }
                }
            }
        }
    }

    AcrylicSurface {
        anchors.fill: parent
        cornerRadius: Theme.radiusCard

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // --- CUSTOM WINUI 3 DRAGGABLE TITLEBAR ---
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                color: "transparent"

                MouseArea {
                    anchors.fill: parent
                    onPressed: tmWin.startSystemMove()
                    onDoubleClicked: tmWin.maximized = !tmWin.maximized
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 6 }
                    spacing: 10

                    Text {
                        text: "󰄪"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: Theme.accent
                    }
                    Text {
                        text: "Task Manager"
                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    FluentButton {
                        variant: "subtle"
                        icon: tmWin.paused ? "󰐊" : "󰏤"
                        text: tmWin.paused ? "Resume" : "Pause"
                        implicitHeight: 28
                        tooltip: "Pause live polling"; tooltipEdge: "bottom"
                        onClicked: tmWin.paused = !tmWin.paused
                    }

                    FluentButton {
                        variant: "subtle"; icon: "󰖰"; iconSize: 13
                        implicitWidth: 38; implicitHeight: 30
                        tooltip: "Minimize"; tooltipEdge: "bottom"
                        onClicked: tmWin.minimized = true
                    }
                    FluentButton {
                        variant: "subtle"; icon: "󰖯"; iconSize: 13
                        implicitWidth: 38; implicitHeight: 30
                        tooltip: tmWin.maximized ? "Restore" : "Maximize"; tooltipEdge: "bottom"
                        onClicked: tmWin.maximized = !tmWin.maximized
                    }
                    FluentButton {
                        variant: "destructive"; icon: "󰅖"; iconSize: 13
                        implicitWidth: 38; implicitHeight: 30
                        tooltip: "Close"; tooltipEdge: "bottom"
                        onClicked: ShellState.taskMgrOpen = false
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Left Navigation Sidebar
                Rectangle {
                    Layout.preferredWidth: 190
                    Layout.fillHeight: true
                    color: Theme.footerBg

                    ColumnLayout {
                        anchors { fill: parent; margins: 10 }
                        spacing: 4

                        Repeater {
                            model: tmWin.navItems
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: tmWin.currentPage === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 38
                                radius: Theme.radiusControl + 2
                                color: active ? Theme.cardHover : (nMa.containsMouse ? Theme.cardBg : "transparent")

                                Rectangle {
                                    visible: active
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 3 }
                                    width: 3; height: 18; radius: 1.5; color: Theme.accent
                                }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
                                    spacing: 10
                                    Text {
                                        text: modelData.icon
                                        font.family: Theme.iconFont; font.pixelSize: 15
                                        color: active ? Theme.accent : Theme.textSecondary
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: Theme.fontFamily; font.pixelSize: 12
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: nMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: tmWin.currentPage = modelData.id
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Mini Live Summary Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 92
                            radius: Theme.radiusCard
                            color: Theme.cardBg
                            border.width: 1; border.color: Theme.divider

                            ColumnLayout {
                                anchors { fill: parent; margins: 10 }
                                spacing: 4
                                Text {
                                    text: "CPU  " + tmWin.cpuPct + "%  (" + tmWin.cpuTemp + ")"
                                    font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: "RAM  " + tmWin.ramPct + "%"
                                    font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary
                                }
                                Text {
                                    text: "Tasks  " + tmWin.totalProcesses
                                    font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary
                                }
                                Text {
                                    text: "Up  " + tmWin.uptimeText
                                    font.family: Theme.fontFamily; font.pixelSize: 10; color: Theme.textTertiary
                                }
                            }
                        }
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.divider }

                // === PAGE 1: PROCESSES ===
                ColumnLayout {
                    visible: tmWin.currentPage === "processes"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 16
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        FluentTextBox {
                            Layout.fillWidth: true
                            implicitHeight: 32
                            pixelSize: 12
                            leadingIcon: "󰍉"
                            placeholderText: "Filter processes by name, user, or PID..."
                            onTextEdited: (t) => tmWin.searchQuery = t
                        }

                        FluentComboBox {
                            implicitWidth: 146
                            model: tmWin.sortOptions
                            currentIndex: 0
                            onActivated: (idx, val) => tmWin.sortKey = val
                        }

                        FluentButton {
                            variant: "accent"
                            icon: "󰅖"
                            text: "End task"
                            enabled: tmWin.selectedPid > 1
                            tooltip: "Send SIGTERM to selected process"
                            onClicked: tmWin.terminateSelected(false)
                        }

                        FluentButton {
                            variant: "destructive"
                            icon: "󰯆"
                            enabled: tmWin.selectedPid > 1
                            tooltip: "Force kill (SIGKILL)"
                            onClicked: tmWin.terminateSelected(true)
                        }
                    }

                    // Table Header
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: Theme.radiusControl
                        color: Theme.footerBg
                        border.width: 1; border.color: Theme.divider

                        RowLayout {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            spacing: 8

                            Text { Layout.fillWidth: true; text: "Name"; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textSecondary }
                            Text { Layout.preferredWidth: 74; text: "PID"; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textSecondary }
                            Text { Layout.preferredWidth: 88; text: "User"; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textSecondary }
                            Text { Layout.preferredWidth: 82; horizontalAlignment: Text.AlignRight; text: "CPU (" + tmWin.cpuPct + "%)"; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.accent }
                            Text { Layout.preferredWidth: 96; horizontalAlignment: Text.AlignRight; text: "Memory (" + tmWin.ramPct + "%)"; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.accent }
                        }
                    }

                    ListView {
                        id: procListView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        model: tmWin.filteredProcesses

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isSel: modelData.pid === tmWin.selectedPid

                            width: procListView.width
                            implicitHeight: 36
                            radius: Theme.radiusControl
                            color: isSel ? Theme.cardSelected : (pMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                            border.width: isSel ? 1 : 0
                            border.color: Theme.accent

                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: Theme.fontFamily; font.pixelSize: 12
                                    font.weight: isSel ? Font.DemiBold : Font.Normal
                                    color: Theme.textPrimary; elide: Text.ElideRight
                                }
                                Text {
                                    Layout.preferredWidth: 74
                                    text: modelData.pid
                                    font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary
                                }
                                Text {
                                    Layout.preferredWidth: 88
                                    text: modelData.user
                                    font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary; elide: Text.ElideRight
                                }
                                Rectangle {
                                    Layout.preferredWidth: 82; implicitHeight: 24; radius: 4
                                    color: modelData.cpu >= 40 ? "#44EF4444" : (modelData.cpu >= 15 ? "#33F59E0B" : "transparent")
                                    Text {
                                        anchors { fill: parent; rightMargin: 6 }
                                        horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                                        text: modelData.cpu.toFixed(1) + "%"
                                        font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: modelData.cpu >= 15 ? Font.DemiBold : Font.Normal
                                        color: Theme.textPrimary
                                    }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 96; implicitHeight: 24; radius: 4
                                    color: modelData.mem >= 15 ? "#44EF4444" : (modelData.mem >= 5 ? "#33F59E0B" : "transparent")
                                    Text {
                                        anchors { fill: parent; rightMargin: 6 }
                                        horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                                        text: tmWin.formatMemory(modelData.rssKb)
                                        font.family: Theme.fontFamily; font.pixelSize: 11
                                        color: Theme.textPrimary
                                    }
                                }
                            }

                            MouseArea {
                                id: pMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: tmWin.selectedPid = modelData.pid
                            }
                        }
                    }
                }

                // === PAGE 2: PERFORMANCE GRAPHS ===
                Flickable {
                    visible: tmWin.currentPage === "performance"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: perfCol.implicitHeight + 32
                    clip: true

                    ColumnLayout {
                        id: perfCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 12

                        GraphCard {
                            title: "CPU"
                            subtitle: tmWin.cpuCores + " logical processors  •  Temp " + tmWin.cpuTemp + "  •  Load " + tmWin.loadAvgText
                            valueText: tmWin.cpuPct + "%"
                            samples: tmWin.cpuHistory
                            maxVal: 100
                            lineColor: Theme.accent
                        }

                        GraphCard {
                            title: "Memory"
                            subtitle: tmWin.ramUsedText + " in use"
                            valueText: tmWin.ramPct + "%"
                            samples: tmWin.ramHistory
                            maxVal: 100
                            lineColor: "#A78BFA"
                        }

                        GraphCard {
                            title: "Network"
                            subtitle: "Receive " + tmWin.formatNetRate(tmWin.netRxKbps) + "  •  Send " + tmWin.formatNetRate(tmWin.netTxKbps)
                            valueText: tmWin.formatNetRate(tmWin.netRxKbps + tmWin.netTxKbps)
                            samples: tmWin.netHistory
                            autoScale: true
                            lineColor: "#34D399"
                        }
                    }
                }
            }
        }
    }
}

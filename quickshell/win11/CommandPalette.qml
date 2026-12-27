import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: palWin
    visible: ShellState.paletteOpen

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "win11-run"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property string query: ""
    property int selectedIndex: 0

    onVisibleChanged: {
        if (visible) {
            query = ""
            queryInput.text = ""
            selectedIndex = 0
            queryInput.forceActiveFocus()
        }
    }

    function evalMath(expr) {
        const cleaned = expr.trim().replace(/\^/g, "**")
        if (!cleaned || !/^[0-9+\-*/().%\s]+$/.test(cleaned)) return null
        if (!/[0-9]/.test(cleaned)) return null
        try {
            const val = Function("\"use strict\"; return (" + cleaned + ");")()
            if (typeof val === "number" && isFinite(val)) {
                return Number.isInteger(val) ? val.toString() : parseFloat(val.toFixed(6)).toString()
            }
        } catch (e) {}
        return null
    }

    readonly property var quickActions: [
        { title: "Color Picker",        sub: "Pick any screen pixel HEX color (hyprpicker)", icon: "󰈊", kind: "action", act: "colorpicker" },
        { title: "Task Manager",        sub: "View processes, End Task & live performance",  icon: "󰄪", kind: "action", act: "taskmgr" },
        { title: "Focus Session",       sub: "Start or stop Calendar Pomodoro timer (+ DND)",icon: "󰔟", kind: "action", act: "focus" },
        { title: "Text Extractor (OCR)",sub: "Copy text from any screen region (tesseract)", icon: "󰗊", kind: "action", act: "ocr" },
        { title: "Screen Magnifier",    sub: "Zoom screen with Hyprland cursor zoom",        icon: "󰍉", kind: "action", act: "magnifier" },
        { title: "Keep Awake (Caffeine)",sub: "Prevent idle dimming and screen lock",        icon: "󰅶", kind: "action", act: "keepawake" },
        { title: "Settings",            sub: "Open Windows 11 Personalization & Display",    icon: "󰒓", kind: "action", act: "settings" },
        { title: "Snipping Tool",       sub: "Capture region, window, or screen video",      icon: "󰹑", kind: "action", act: "snip" },
        { title: "Toggle Dark / Light", sub: "Switch between Dark Acrylic and Light Mica",   icon: "󰖔", kind: "action", act: "theme" },
        { title: "Lock Screen",         sub: "Lock current Wayland session",                 icon: "󰌾", kind: "action", act: "lock" },
        { title: "Restart PC",          sub: "systemctl reboot",                             icon: "󰜉", kind: "action", act: "reboot" },
        { title: "Shut down PC",        sub: "systemctl poweroff",                           icon: "󰐥", kind: "action", act: "poweroff" }
    ]

    readonly property var results: {
        const raw = query.trim()
        const out = []

        if (raw.startsWith(">")) {
            const inTerm = raw.startsWith(">>")
            const cmd = raw.slice(inTerm ? 2 : 1).trim()
            out.push({
                title: cmd.length > 0 ? cmd : "Type a command to execute...",
                sub: inTerm ? "Run inside Kitty terminal" : "Run in background shell (use >> for terminal)",
                icon: "󰆍",
                kind: "shell",
                cmd: cmd,
                inTerm: inTerm
            })
            return out
        }

        const mathSrc = raw.startsWith("=") ? raw.slice(1) : raw
        if (raw.startsWith("=") || /[+\-*/^%]/.test(raw)) {
            const ans = evalMath(mathSrc)
            if (ans !== null) {
                out.push({
                    title: "= " + ans,
                    sub: "Press Enter to copy result to clipboard",
                    icon: "󰪚",
                    kind: "copy",
                    value: ans
                })
            }
        }

        if (/^(https?:\/\/|\/|~\/)/.test(raw)) {
            out.push({
                title: "Open " + raw,
                sub: "Launch with default handler (xdg-open)",
                icon: raw.startsWith("http") ? "󰖟" : "󰉋",
                kind: "open",
                target: raw
            })
        }

        const q = raw.toLowerCase()

        const winQuery = q.startsWith("@") ? q.slice(1).trim() : q
        if (q.startsWith("@") || q.length >= 2) {
            for (let win of [...ToplevelManager.toplevels.values]) {
                if (!win) continue
                const t = (win.title || "").toLowerCase()
                const a = (win.appId || "").toLowerCase()
                if (!winQuery || t.includes(winQuery) || a.includes(winQuery)) {
                    const entry = DesktopEntries.heuristicLookup(win.appId)
                    out.push({
                        title: win.title || win.appId,
                        sub: "Switch to open window",
                        iconSrc: Quickshell.iconPath(entry ? entry.icon : win.appId, "application-x-executable"),
                        kind: "window",
                        toplevel: win
                    })
                    if (out.length >= 8) break
                }
            }
        }

        if (q.startsWith("@")) return out

        for (let act of quickActions) {
            if (!q || act.title.toLowerCase().includes(q) || act.sub.toLowerCase().includes(q)) {
                out.push(act)
            }
        }

        const apps = [...DesktopEntries.applications.values]
        apps.sort((a, b) => a.name.localeCompare(b.name))
        let appAdded = 0
        for (let app of apps) {
            if (!q || app.name.toLowerCase().includes(q) || (app.comment && app.comment.toLowerCase().includes(q))) {
                out.push({
                    title: app.name,
                    sub: app.genericName || app.comment || "Application",
                    iconSrc: Quickshell.iconPath(app.icon, "application-x-executable"),
                    kind: "app",
                    entry: app
                })
                appAdded++
                if (appAdded >= 12) break
            }
        }

        return out.slice(0, 14)
    }

    onResultsChanged: {
        if (results.length === 0) selectedIndex = 0
        else if (selectedIndex >= results.length) selectedIndex = results.length - 1
    }

    function executeItem(item) {
        if (!item) return
        ShellState.closeAll()

        if (item.kind === "copy") {
            Quickshell.execDetached(["wl-copy", "--", item.value])
        } else if (item.kind === "shell" && item.cmd.length > 0) {
            if (item.inTerm) Quickshell.execDetached(["kitty", "sh", "-c", item.cmd + "; exec $SHELL"])
            else Quickshell.execDetached(["sh", "-c", item.cmd])
        } else if (item.kind === "open") {
            const expanded = item.target.startsWith("~/")
                ? (Quickshell.env("HOME") + item.target.slice(1))
                : item.target
            Quickshell.execDetached(["xdg-open", expanded])
        } else if (item.kind === "window") {
            ShellState.activateToplevel(item.toplevel)
        } else if (item.kind === "app" && item.entry) {
            item.entry.execute()
        } else if (item.kind === "action") {
            if (item.act === "colorpicker") {
                Quickshell.execDetached(["sh", "-c", "sleep 0.15 && COL=$(hyprpicker -a) && [ -n \"$COL\" ] && notify-send 'Color Picker' \"Copied $COL to clipboard\""])
            } else if (item.act === "taskmgr") ShellState.toggleTaskManager()
            else if (item.act === "focus") ShellState.toggleFocus()
            else if (item.act === "ocr") Quickshell.execDetached(["quickshell", "-c", "win11", "ipc", "call", "win11", "ocrExtract"])
            else if (item.act === "magnifier") ShellState.toggleMagnifier()
            else if (item.act === "keepawake") ShellState.toggleKeepAwake()
            else if (item.act === "settings") ShellState.openSettings("personalization")
            else if (item.act === "snip") ShellState.toggleSnip()
            else if (item.act === "theme") ShellState.toggleTheme()
            else if (item.act === "lock") ShellState.lockScreen()
            else if (item.act === "reboot") Quickshell.execDetached(["systemctl", "reboot"])
            else if (item.act === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"])
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeAll()
    }

    AcrylicSurface {
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Math.round(parent.height * 0.17)
        }
        width: 620
        height: Math.min(520, palCol.implicitHeight)
        cornerRadius: Theme.radiusFlyout
        elevated: true

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: palCol
            width: parent.width
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 18; Layout.rightMargin: 16
                Layout.topMargin: 14; Layout.bottomMargin: 14
                spacing: 12

                Text {
                    text: "󰍉"
                    font.family: Theme.iconFont; font.pixelSize: 20
                    color: Theme.accent
                }

                TextInput {
                    id: queryInput
                    Layout.fillWidth: true
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    clip: true

                    onTextChanged: {
                        palWin.query = text
                        palWin.selectedIndex = 0
                    }

                    Keys.onDownPressed: {
                        if (palWin.results.length > 0) {
                            palWin.selectedIndex = (palWin.selectedIndex + 1) % palWin.results.length
                            resList.positionViewAtIndex(palWin.selectedIndex, ListView.Contain)
                        }
                    }
                    Keys.onUpPressed: {
                        if (palWin.results.length > 0) {
                            palWin.selectedIndex = (palWin.selectedIndex - 1 + palWin.results.length) % palWin.results.length
                            resList.positionViewAtIndex(palWin.selectedIndex, ListView.Contain)
                        }
                    }
                    Keys.onReturnPressed: {
                        if (palWin.results.length > 0) palWin.executeItem(palWin.results[palWin.selectedIndex])
                    }
                    Keys.onEnterPressed: {
                        if (palWin.results.length > 0) palWin.executeItem(palWin.results[palWin.selectedIndex])
                    }
                    Keys.onEscapePressed: ShellState.closeAll()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Type an app, = math, > command, or @ window..."
                        font: parent.font
                        color: Theme.textTertiary
                        visible: parent.text.length === 0
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider
            }

            ListView {
                id: resList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(380, palWin.results.length * 54 + 12)
                Layout.margins: 8
                clip: true
                spacing: 4
                model: palWin.results

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === palWin.selectedIndex

                    width: resList.width
                    implicitHeight: 50
                    radius: Theme.radiusCard
                    color: sel ? Theme.cardSelected : (rMa.containsMouse ? Theme.cardHover : "transparent")
                    border.width: sel ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 12

                        IconImage {
                            visible: !!modelData.iconSrc
                            implicitSize: 24
                            source: modelData.iconSrc || ""
                        }

                        Rectangle {
                            visible: !modelData.iconSrc
                            implicitWidth: 28; implicitHeight: 28; radius: 6
                            color: sel ? Theme.accent : Theme.cardBg
                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon || "󰍉"
                                font.family: Theme.iconFont; font.pixelSize: 15
                                color: sel ? Theme.accentText : Theme.accent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: modelData.title
                                font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.sub
                                font.family: Theme.fontFamily; font.pixelSize: 11
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: rMa
                        anchors.fill: parent; hoverEnabled: true
                        onEntered: palWin.selectedIndex = index
                        onClicked: palWin.executeItem(modelData)
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true; implicitHeight: 34
                color: Theme.footerBg
                Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right } height: 1; color: Theme.divider }

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                    Text {
                        text: "= calc   •   > shell   •   >> terminal   •   @ windows"
                        font.family: Theme.fontFamily; font.pixelSize: 11
                        color: Theme.textTertiary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Enter to run"
                        font.family: Theme.fontFamily; font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                }
            }
        }
    }
}

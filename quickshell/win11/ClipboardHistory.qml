import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: clipWin
    visible: ShellState.clipboardOpen

    anchors { bottom: true; right: true }
    margins { bottom: 42; right: -6 }
    implicitWidth: 412
    implicitHeight: 552
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "win11-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property var allItems: []
    property string searchQuery: ""
    property int selectedIndex: 0
    property int thumbVersion: 0
    property string emojiCategory: "All"
    property string copiedNotice: ""

    readonly property var tabs: [
        { id: "clipboard", icon: "󰅌", label: "Clipboard" },
        { id: "emoji",     icon: "󰞅", label: "Emoji" },
        { id: "kaomoji",   icon: "󰇴", label: "Kaomoji" },
        { id: "symbols",   icon: "󰘧", label: "Symbols" }
    ]

    readonly property var emojiCategories: ["All", "Smileys", "Gestures", "Hearts", "Objects", "Nature"]

    readonly property var emojiData: [
        { c: "😀", k: "grinning smile happy", cat: "Smileys" },
        { c: "😃", k: "smiley happy joy", cat: "Smileys" },
        { c: "😄", k: "smile laugh happy", cat: "Smileys" },
        { c: "😁", k: "grin beaming teeth", cat: "Smileys" },
        { c: "😂", k: "joy laugh tears lol", cat: "Smileys" },
        { c: "🤣", k: "rofl laugh floor", cat: "Smileys" },
        { c: "😊", k: "blush warm smile", cat: "Smileys" },
        { c: "😇", k: "angel halo innocent", cat: "Smileys" },
        { c: "😉", k: "wink flirt", cat: "Smileys" },
        { c: "😍", k: "heart eyes love", cat: "Smileys" },
        { c: "🥰", k: "smiling hearts adore", cat: "Smileys" },
        { c: "😘", k: "kiss love", cat: "Smileys" },
        { c: "😎", k: "cool sunglasses", cat: "Smileys" },
        { c: "🤩", k: "star struck amazed", cat: "Smileys" },
        { c: "🤔", k: "thinking hmm wonder", cat: "Smileys" },
        { c: "🤨", k: "raised eyebrow suspect", cat: "Smileys" },
        { c: "😐", k: "neutral meh", cat: "Smileys" },
        { c: "🙄", k: "eye roll annoyed", cat: "Smileys" },
        { c: "😏", k: "smirk smug", cat: "Smileys" },
        { c: "😮", k: "surprised wow open", cat: "Smileys" },
        { c: "🤯", k: "mind blown exploding", cat: "Smileys" },
        { c: "😴", k: "sleeping tired zzz", cat: "Smileys" },
        { c: "😅", k: "sweat smile nervous", cat: "Smileys" },
        { c: "😢", k: "cry sad tear", cat: "Smileys" },
        { c: "😭", k: "sob crying loud", cat: "Smileys" },
        { c: "😤", k: "triumph steam angry", cat: "Smileys" },
        { c: "😠", k: "angry mad", cat: "Smileys" },
        { c: "🤬", k: "swearing furious", cat: "Smileys" },
        { c: "🥺", k: "pleading puppy eyes", cat: "Smileys" },
        { c: "🫡", k: "salute respect", cat: "Smileys" },
        { c: "🫠", k: "melting awkward", cat: "Smileys" },
        { c: "💀", k: "skull dead lol", cat: "Smileys" },
        { c: "👍", k: "thumbs up yes ok good", cat: "Gestures" },
        { c: "👎", k: "thumbs down no bad", cat: "Gestures" },
        { c: "👏", k: "clap applause bravo", cat: "Gestures" },
        { c: "🙌", k: "raised hands hooray", cat: "Gestures" },
        { c: "🤝", k: "handshake deal agree", cat: "Gestures" },
        { c: "🙏", k: "pray please thanks namaste", cat: "Gestures" },
        { c: "✌️", k: "peace victory two", cat: "Gestures" },
        { c: "🤞", k: "crossed fingers luck", cat: "Gestures" },
        { c: "👌", k: "ok hand perfect", cat: "Gestures" },
        { c: "👋", k: "wave hello bye", cat: "Gestures" },
        { c: "💪", k: "muscle strong flex", cat: "Gestures" },
        { c: "👀", k: "eyes looking watch", cat: "Gestures" },
        { c: "🎉", k: "party popper celebrate", cat: "Gestures" },
        { c: "💯", k: "hundred perfect score", cat: "Gestures" },
        { c: "❤️", k: "red heart love", cat: "Hearts" },
        { c: "🧡", k: "orange heart", cat: "Hearts" },
        { c: "💛", k: "yellow heart", cat: "Hearts" },
        { c: "💚", k: "green heart", cat: "Hearts" },
        { c: "💙", k: "blue heart", cat: "Hearts" },
        { c: "💜", k: "purple heart", cat: "Hearts" },
        { c: "🖤", k: "black heart", cat: "Hearts" },
        { c: "🤍", k: "white heart", cat: "Hearts" },
        { c: "💔", k: "broken heart sad", cat: "Hearts" },
        { c: "✨", k: "sparkles shine magic", cat: "Hearts" },
        { c: "🔥", k: "fire lit hot flame", cat: "Hearts" },
        { c: "⭐", k: "star favorite", cat: "Hearts" },
        { c: "💻", k: "laptop computer code", cat: "Objects" },
        { c: "🖥️", k: "desktop monitor pc", cat: "Objects" },
        { c: "⌨️", k: "keyboard type", cat: "Objects" },
        { c: "📱", k: "phone mobile", cat: "Objects" },
        { c: "🎧", k: "headphones music audio", cat: "Objects" },
        { c: "🎮", k: "gamepad controller gaming", cat: "Objects" },
        { c: "🚀", k: "rocket launch ship", cat: "Objects" },
        { c: "⚡", k: "lightning bolt fast zap", cat: "Objects" },
        { c: "🔧", k: "wrench tool fix", cat: "Objects" },
        { c: "📌", k: "pin pushpin", cat: "Objects" },
        { c: "📝", k: "memo note write", cat: "Objects" },
        { c: "🔒", k: "lock secure private", cat: "Objects" },
        { c: "✅", k: "check mark done green", cat: "Objects" },
        { c: "❌", k: "cross mark wrong cancel", cat: "Objects" },
        { c: "⚠️", k: "warning alert caution", cat: "Objects" },
        { c: "💡", k: "bulb idea light", cat: "Objects" },
        { c: "☀️", k: "sun sunny bright", cat: "Nature" },
        { c: "🌙", k: "moon crescent night", cat: "Nature" },
        { c: "🌈", k: "rainbow color", cat: "Nature" },
        { c: "🌧️", k: "rain cloud weather", cat: "Nature" },
        { c: "❄️", k: "snowflake cold winter", cat: "Nature" },
        { c: "🌸", k: "cherry blossom flower sakura", cat: "Nature" },
        { c: "🌿", k: "herb leaf plant", cat: "Nature" },
        { c: "☕", k: "coffee tea hot drink", cat: "Nature" },
        { c: "🍕", k: "pizza food", cat: "Nature" },
        { c: "🐱", k: "cat kitty pet", cat: "Nature" },
        { c: "🐶", k: "dog puppy pet", cat: "Nature" },
        { c: "🐧", k: "penguin linux tux", cat: "Nature" }
    ]

    readonly property var kaomojiData: [
        { c: "¯\\_(ツ)_/¯",       k: "shrug idk whatever" },
        { c: "( ͡° ͜ʖ ͡°)",       k: "lenny face smirk" },
        { c: "(╯°□°）╯︵ ┻━┻",    k: "table flip angry rage" },
        { c: "┬─┬ノ( º _ ºノ)",   k: "put table back calm" },
        { c: "(づ｡◕‿‿◕｡)づ",      k: "hug cute love" },
        { c: "ʕ•ᴥ•ʔ",             k: "bear cute" },
        { c: "(•_•)",             k: "blank stare neutral" },
        { c: "(⌐■_■)",            k: "sunglasses cool deal" },
        { c: "(ಥ﹏ಥ)",            k: "cry sad tears" },
        { c: "(ノಠ益ಠ)ノ",        k: "angry mad furious" },
        { c: "(☞ﾟヮﾟ)☞",          k: "point ayy finger guns" },
        { c: "☜(ﾟヮﾟ☜)",          k: "point left ayy" },
        { c: "ヾ(⌐■_■)ノ♪",       k: "music dance cool" },
        { c: "(｡•̀ᴗ-)✧",          k: "wink sparkle cute" },
        { c: "(ง •̀_•́)ง",         k: "fight determined" },
        { c: "(¬_¬)",             k: "annoyed side eye" },
        { c: "(o_O)",             k: "confused shock" },
        { c: "(✿◠‿◠)",            k: "happy flower smile" },
        { c: "(*^▽^*)",           k: "joy excited happy" },
        { c: "(>_<)",             k: "ouch cringe" },
        { c: "(T_T)",             k: "crying sad" },
        { c: "(-_-;)",            k: "sweat awkward" },
        { c: "＼(＾O＾)／",       k: "yay hooray celebrate" },
        { c: "(っ˘̩╭╮˘̩)っ",       k: "comfort hug sad" }
    ]

    readonly property var symbolData: [
        { c: "→", k: "right arrow" }, { c: "←", k: "left arrow" },
        { c: "↑", k: "up arrow" },    { c: "↓", k: "down arrow" },
        { c: "↔", k: "left right arrow" }, { c: "⇒", k: "implies double right arrow" },
        { c: "⇐", k: "double left arrow" }, { c: "⇔", k: "iff double arrow" },
        { c: "±", k: "plus minus" },  { c: "×", k: "multiply times" },
        { c: "÷", k: "divide" },      { c: "≠", k: "not equal" },
        { c: "≈", k: "approx roughly" }, { c: "≤", k: "less than equal" },
        { c: "≥", k: "greater than equal" }, { c: "∞", k: "infinity" },
        { c: "√", k: "square root" }, { c: "∑", k: "sum sigma" },
        { c: "∏", k: "product pi" },  { c: "∫", k: "integral" },
        { c: "∂", k: "partial derivative" }, { c: "∆", k: "delta change" },
        { c: "π", k: "pi" },          { c: "θ", k: "theta angle" },
        { c: "λ", k: "lambda" },      { c: "μ", k: "mu micro" },
        { c: "Ω", k: "ohm omega" },   { c: "°", k: "degree temperature" },
        { c: "₹", k: "rupee inr india" }, { c: "€", k: "euro eur" },
        { c: "£", k: "pound gbp" },   { c: "¥", k: "yen yuan" },
        { c: "₩", k: "won krw" },     { c: "₿", k: "bitcoin btc" },
        { c: "—", k: "em dash" },     { c: "–", k: "en dash" },
        { c: "…", k: "ellipsis dots" }, { c: "•", k: "bullet dot" },
        { c: "§", k: "section" },     { c: "©", k: "copyright" },
        { c: "®", k: "registered" },  { c: "™", k: "trademark" },
        { c: "✓", k: "check tick" },  { c: "✕", k: "cross x" },
        { c: "★", k: "star filled" }, { c: "☆", k: "star outline" },
        { c: "⌘", k: "command mac" }, { c: "⌥", k: "option alt" },
        { c: "⇧", k: "shift" },       { c: "⏎", k: "enter return" }
    ]

    HyprlandFocusGrab {
        active: clipWin.visible
        windows: [ clipWin ]
        onCleared: { ShellState.clipboardOpen = false }
    }

    Timer {
        id: noticeTimer
        interval: 1400
        onTriggered: clipWin.copiedNotice = ""
    }

    onVisibleChanged: {
        if (visible) {
            searchQuery = ""
            searchInput.text = ""
            selectedIndex = 0
            copiedNotice = ""
            if (ShellState.inputTab === "clipboard") refreshList()
            searchInput.forceActiveFocus()
        }
    }

    Connections {
        target: ShellState
        function onInputTabChanged() {
            clipWin.searchQuery = ""
            searchInput.text = ""
            clipWin.selectedIndex = 0
            if (clipWin.visible) {
                if (ShellState.inputTab === "clipboard") clipWin.refreshList()
                searchInput.forceActiveFocus()
            }
        }
    }

    readonly property var filteredClips: {
        const q = searchQuery.trim().toLowerCase()
        const pinned = []
        const unpinned = []
        for (let item of allItems) {
            if (q && !item.preview.toLowerCase().includes(q) && !item.meta.toLowerCase().includes(q)) continue
            if (ShellState.isClipPinned(item.id)) pinned.push(item)
            else unpinned.push(item)
        }
        return pinned.concat(unpinned)
    }

    readonly property var filteredEmojis: {
        const q = searchQuery.trim().toLowerCase()
        return emojiData.filter(e =>
            (emojiCategory === "All" || e.cat === emojiCategory) &&
            (!q || e.k.includes(q) || e.c.includes(q))
        )
    }

    readonly property var filteredKaomojis: {
        const q = searchQuery.trim().toLowerCase()
        return !q ? kaomojiData : kaomojiData.filter(k => k.k.includes(q) || k.c.includes(q))
    }

    readonly property var filteredSymbols: {
        const q = searchQuery.trim().toLowerCase()
        return !q ? symbolData : symbolData.filter(s => s.k.includes(q) || s.c.includes(q))
    }

    onFilteredClipsChanged: {
        if (filteredClips.length === 0) selectedIndex = 0
        else if (selectedIndex >= filteredClips.length) selectedIndex = filteredClips.length - 1
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const parsed = []
                const imgIds = []

                for (let line of lines) {
                    if (!line) continue
                    const tabIdx = line.indexOf("\t")
                    if (tabIdx <= 0) continue

                    const id = line.slice(0, tabIdx).trim()
                    if (!/^\d+$/.test(id)) continue

                    const raw = line.slice(tabIdx + 1)
                    const binMatch = raw.match(/^\[\[\s*binary data\s+([^\]]+)\]\]$/)
                    const isImage = !!(binMatch && /\b(png|jpe?g|webp|bmp|gif)\b/i.test(binMatch[1]))

                    if (isImage && imgIds.length < 15) imgIds.push(id)

                    parsed.push({
                        id: id,
                        preview: isImage ? "Image" : raw,
                        meta: binMatch ? binMatch[1].trim() : "",
                        isImage: isImage,
                        isBinary: !!binMatch
                    })
                }

                clipWin.allItems = parsed

                if (imgIds.length > 0 && !thumbProc.running) {
                    thumbProc.command = [
                        "sh", "-c",
                        "mkdir -p /tmp/win11-clip && for id in \"$@\"; do [ -s \"/tmp/win11-clip/$id\" ] || cliphist decode \"$id\" > \"/tmp/win11-clip/$id\" 2>/dev/null; done",
                        "_"
                    ].concat(imgIds)
                    thumbProc.running = true
                }
            }
        }
    }

    Process {
        id: thumbProc
        onExited: clipWin.thumbVersion += 1
    }

    Process {
        id: mutateProc
        onExited: clipWin.refreshList()
    }

    function refreshList() {
        if (listProc.running) listProc.running = false
        listProc.running = true
    }

    function copyClipItem(item) {
        if (!item || !/^\d+$/.test(item.id)) return
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "_", item.id])
        ShellState.closeAll()
    }

    function copyTextLiteral(txt, keepOpen) {
        if (!txt) return
        Quickshell.execDetached(["wl-copy", "--", txt])
        if (keepOpen) {
            copiedNotice = "Copied " + txt
            noticeTimer.restart()
        } else {
            ShellState.closeAll()
        }
    }

    function acceptCurrent() {
        if (ShellState.inputTab === "clipboard" && filteredClips.length > 0) {
            copyClipItem(filteredClips[selectedIndex])
        } else if (ShellState.inputTab === "emoji" && filteredEmojis.length > 0) {
            copyTextLiteral(filteredEmojis[0].c, false)
        } else if (ShellState.inputTab === "kaomoji" && filteredKaomojis.length > 0) {
            copyTextLiteral(filteredKaomojis[0].c, false)
        } else if (ShellState.inputTab === "symbols" && filteredSymbols.length > 0) {
            copyTextLiteral(filteredSymbols[0].c, false)
        }
    }

    function deleteClipItem(item) {
        if (!item || !/^\d+$/.test(item.id)) return
        ShellState.unpinClip(item.id)
        mutateProc.command = [
            "sh", "-c",
            "cliphist list | awk -F\'\t\' -v id=\"$1\" \'$1 == id {print; exit}\' | cliphist delete; rm -f \"/tmp/win11-clip/$1\"",
            "_", item.id
        ]
        mutateProc.running = true
    }

    function clearUnpinned() {
        const unpinnedIds = allItems.filter(i => !ShellState.isClipPinned(i.id)).map(i => i.id)
        if (unpinnedIds.length === 0) return

        if (ShellState.pinnedClipIds.length === 0) {
            mutateProc.command = ["sh", "-c", "cliphist wipe && rm -rf /tmp/win11-clip"]
        } else {
            mutateProc.command = [
                "sh", "-c",
                "for id in \"$@\"; do cliphist list | awk -F\'\t\' -v id=\"$id\" \'$1 == id {print; exit}\' | cliphist delete; rm -f \"/tmp/win11-clip/$id\"; done",
                "_"
            ].concat(unpinnedIds)
        }
        mutateProc.running = true
    }

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        cornerRadius: Theme.radiusFlyout
        elevated: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // --- TOP WINUI 3 NAVIGATION TABS ---
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.topMargin: 10
                Layout.bottomMargin: 8
                spacing: 4

                Repeater {
                    model: clipWin.tabs
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: ShellState.inputTab === modelData.id

                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: Theme.radiusCard
                        color: active ? Theme.cardHover
                             : (tabMa.containsMouse ? Theme.cardBg : "transparent")

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: modelData.icon
                                font.family: Theme.iconFont; font.pixelSize: 13
                                color: active ? Theme.accent : Theme.textSecondary
                            }
                            Text {
                                text: modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: active ? Font.DemiBold : Font.Normal
                                color: active ? Theme.textPrimary : Theme.textSecondary
                            }
                        }

                        Rectangle {
                            visible: active
                            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 2 }
                            width: 24; height: 2.5; radius: 1.5
                            color: Theme.accent
                        }

                        MouseArea {
                            id: tabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: ShellState.inputTab = modelData.id
                        }
                    }
                }
            }

            // --- SEARCH BAR + OPTIONAL CLEAR BUTTON ---
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                Layout.bottomMargin: 8
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Theme.radiusCard
                    color: Theme.inputBg
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.accent : Theme.strokeOuter

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                        spacing: 8

                        Text {
                            text: "󰍉"
                            font.family: Theme.iconFont; font.pixelSize: 14
                            color: Theme.textSecondary
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            clip: true

                            onTextChanged: {
                                clipWin.searchQuery = text
                                clipWin.selectedIndex = 0
                            }

                            Keys.onDownPressed: {
                                if (ShellState.inputTab === "clipboard" && clipWin.filteredClips.length > 0) {
                                    clipWin.selectedIndex = (clipWin.selectedIndex + 1) % clipWin.filteredClips.length
                                    clipList.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain)
                                }
                            }
                            Keys.onUpPressed: {
                                if (ShellState.inputTab === "clipboard" && clipWin.filteredClips.length > 0) {
                                    clipWin.selectedIndex = (clipWin.selectedIndex - 1 + clipWin.filteredClips.length) % clipWin.filteredClips.length
                                    clipList.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain)
                                }
                            }
                            Keys.onReturnPressed: clipWin.acceptCurrent()
                            Keys.onEnterPressed: clipWin.acceptCurrent()
                            Keys.onEscapePressed: {
                                if (text.length > 0) text = ""
                                else ShellState.closeAll()
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search " + ShellState.inputTab + "..."
                                font: parent.font
                                color: Theme.textTertiary
                                visible: parent.text.length === 0
                            }
                        }
                    }
                }

                Rectangle {
                    visible: ShellState.inputTab === "clipboard" && clipWin.allItems.length > 0
                    implicitWidth: clrLbl.implicitWidth + 14
                    implicitHeight: 34
                    radius: Theme.radiusCard
                    color: clrMa.containsMouse ? Theme.cardHover : Theme.cardBg
                    border.width: 1; border.color: Theme.strokeOuter

                    Text {
                        id: clrLbl
                        anchors.centerIn: parent
                        text: ShellState.pinnedClipIds.length > 0 ? "Clear" : "Clear all"
                        font.family: Theme.fontFamily; font.pixelSize: 11
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        id: clrMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: clipWin.clearUnpinned()
                    }
                }
            }

            // --- TAB 1: CLIPBOARD HISTORY ---
            Item {
                visible: ShellState.inputTab === "clipboard"
                Layout.fillWidth: true
                Layout.fillHeight: true

                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: clipWin.filteredClips.length === 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰅍"
                        font.family: Theme.iconFont; font.pixelSize: 28
                        color: Theme.textTertiary
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clipWin.searchQuery ? "No matching clips" : "Nothing here yet"
                        font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                        color: Theme.textSecondary
                    }
                }

                ListView {
                    id: clipList
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    visible: clipWin.filteredClips.length > 0
                    clip: true
                    spacing: 8
                    model: clipWin.filteredClips

                    delegate: Rectangle {
                        id: clipCard
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === clipWin.selectedIndex
                        readonly property bool isPinned: ShellState.isClipPinned(modelData.id)

                        width: clipList.width
                        implicitHeight: modelData.isImage ? 104 : Math.max(54, contentRow.implicitHeight + 20)
                        radius: Theme.radiusCard
                        color: isSelected ? Theme.cardSelected
                             : (cardMa.containsMouse ? Theme.cardHover : Theme.cardBg)
                        border.width: isSelected ? 1.5 : 1
                        border.color: isSelected ? Theme.accent
                                    : (isPinned ? Theme.strokeTopHighlight : Theme.divider)

                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: clipWin.selectedIndex = index
                            onClicked: clipWin.copyClipItem(modelData)
                        }

                        RowLayout {
                            id: contentRow
                            anchors { fill: parent; margins: 10 }
                            spacing: 10

                            ClippingRectangle {
                                visible: modelData.isImage
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.radiusControl
                                color: Theme.thumbBg

                                Image {
                                    anchors.fill: parent
                                    source: modelData.isImage
                                        ? ("file:///tmp/win11-clip/" + modelData.id + "?v=" + clipWin.thumbVersion)
                                        : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    cache: false
                                }

                                Rectangle {
                                    anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
                                    implicitWidth: metaTxt.implicitWidth + 10
                                    implicitHeight: 18; radius: 4
                                    color: Theme.badgeBg
                                    Text {
                                        id: metaTxt
                                        anchors.centerIn: parent
                                        text: modelData.meta
                                        font.family: Theme.fontFamily; font.pixelSize: 10
                                        color: Theme.textSecondary
                                    }
                                }
                            }

                            Text {
                                visible: !modelData.isImage
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                text: modelData.preview
                                font.family: Theme.fontFamily; font.pixelSize: 12
                                color: Theme.textPrimary
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }

                            ColumnLayout {
                                Layout.alignment: Qt.AlignTop
                                spacing: 4

                                Rectangle {
                                    implicitWidth: 24; implicitHeight: 24; radius: 4
                                    visible: clipCard.isPinned || cardMa.containsMouse || pinMa.containsMouse || delMa.containsMouse
                                    color: clipCard.isPinned ? Theme.accentSoft : (pinMa.containsMouse ? Theme.cardHover : "transparent")
                                    Text {
                                        anchors.centerIn: parent
                                        text: clipCard.isPinned ? "󰐃" : "󰐄"
                                        font.family: Theme.iconFont; font.pixelSize: 12
                                        color: clipCard.isPinned ? Theme.accent : Theme.textSecondary
                                    }
                                    MouseArea {
                                        id: pinMa
                                        anchors.fill: parent; hoverEnabled: true
                                        onClicked: ShellState.togglePinClip(modelData.id)
                                    }
                                }

                                Rectangle {
                                    implicitWidth: 24; implicitHeight: 24; radius: 4
                                    visible: cardMa.containsMouse || pinMa.containsMouse || delMa.containsMouse
                                    color: delMa.containsMouse ? "#CCDC2626" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.family: Theme.iconFont; font.pixelSize: 12
                                        color: delMa.containsMouse ? "#FFFFFF" : Theme.textSecondary
                                    }
                                    MouseArea {
                                        id: delMa
                                        anchors.fill: parent; hoverEnabled: true
                                        onClicked: clipWin.deleteClipItem(modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // --- TAB 2: EMOJI PICKER ---
            ColumnLayout {
                visible: ShellState.inputTab === "emoji"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    Layout.leftMargin: 14; Layout.rightMargin: 14
                    contentWidth: catRow.implicitWidth
                    contentHeight: height
                    clip: true

                    Row {
                        id: catRow
                        spacing: 6
                        Repeater {
                            model: clipWin.emojiCategories
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool active: clipWin.emojiCategory === modelData
                                width: catLbl.implicitWidth + 16
                                height: 26
                                radius: 13
                                color: active ? Theme.accent : (catMa.containsMouse ? Theme.cardHover : Theme.cardBg)

                                Text {
                                    id: catLbl
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? Theme.accentText : Theme.textPrimary
                                }
                                MouseArea {
                                    id: catMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: clipWin.emojiCategory = modelData
                                }
                            }
                        }
                    }
                }

                GridView {
                    id: emojiGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: 12; Layout.rightMargin: 12
                    clip: true
                    cellWidth: Math.floor(width / 8)
                    cellHeight: 42
                    model: clipWin.filteredEmojis

                    delegate: Item {
                        required property var modelData
                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        Rectangle {
                            anchors { fill: parent; margins: 2 }
                            radius: Theme.radiusControl
                            color: emMa.containsMouse ? Theme.cardHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.c
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: emMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: (mouse) => clipWin.copyTextLiteral(modelData.c, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                            }
                        }
                    }
                }
            }

            // --- TAB 3: KAOMOJI PICKER ---
            GridView {
                id: kaomojiGrid
                visible: ShellState.inputTab === "kaomoji"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 12; Layout.rightMargin: 12
                clip: true
                cellWidth: Math.floor(width / 2)
                cellHeight: 44
                model: clipWin.filteredKaomojis

                delegate: Item {
                    required property var modelData
                    width: kaomojiGrid.cellWidth
                    height: kaomojiGrid.cellHeight

                    Rectangle {
                        anchors { fill: parent; margins: 4 }
                        radius: Theme.radiusCard
                        color: kaoMa.containsMouse ? Theme.cardHover : Theme.cardBg
                        border.width: 1; border.color: Theme.divider

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.c
                            font.family: Theme.fontFamily; font.pixelSize: 13
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: kaoMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: (mouse) => clipWin.copyTextLiteral(modelData.c, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                        }
                    }
                }
            }

            // --- TAB 4: SYMBOLS PICKER ---
            GridView {
                id: symbolGrid
                visible: ShellState.inputTab === "symbols"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 12; Layout.rightMargin: 12
                clip: true
                cellWidth: Math.floor(width / 7)
                cellHeight: 44
                model: clipWin.filteredSymbols

                delegate: Item {
                    required property var modelData
                    width: symbolGrid.cellWidth
                    height: symbolGrid.cellHeight

                    Rectangle {
                        anchors { fill: parent; margins: 3 }
                        radius: Theme.radiusControl
                        color: symMa.containsMouse ? Theme.cardHover : Theme.cardBg
                        border.width: 1; border.color: Theme.divider

                        Text {
                            anchors.centerIn: parent
                            text: modelData.c
                            font.family: Theme.fontFamily; font.pixelSize: 16
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            id: symMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: (mouse) => clipWin.copyTextLiteral(modelData.c, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                        }
                    }
                }
            }

            // --- RECESSED FOOTER ---
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                Layout.topMargin: 8
                color: Theme.footerBg

                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 1; color: Theme.divider
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 16 }

                    Text {
                        text: clipWin.copiedNotice.length > 0
                            ? clipWin.copiedNotice
                            : (ShellState.inputTab === "clipboard"
                                ? (clipWin.filteredClips.length + " clips")
                                : "Click to copy  •  Shift+Click to keep open")
                        font.family: Theme.fontFamily; font.pixelSize: 11
                        color: clipWin.copiedNotice.length > 0 ? Theme.accent : Theme.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Esc"
                        font.family: Theme.fontFamily; font.pixelSize: 11
                        color: Theme.textTertiary
                    }
                }
            }
        }
    }
}

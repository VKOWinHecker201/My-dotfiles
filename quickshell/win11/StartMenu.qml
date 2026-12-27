import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "components"

PanelWindow {
    id: startWin
    HyprlandFocusGrab {
        active: startWin.visible
        windows: [ startWin ]
        onCleared: { ShellState.startOpen = false }
    }

    visible: ShellState.startOpen

    anchors { bottom: true }
    margins { bottom: 42 }
    implicitWidth: 666
    implicitHeight: 716
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "win11-start"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property string searchQuery: ""
    property bool showAllApps: false
    property var recentFiles: []
    property string openFolderId: ""
    property var appMenuTarget: null

    readonly property var activeFolder: {
        if (!openFolderId) return null
        return ShellState.startFolders.find(f => f.id === openFolderId) || null
    }

    onVisibleChanged: {
        if (visible) {
            searchQuery = ""
            showAllApps = false
            openFolderId = ""
            appMenuTarget = null
            searchInput.text = ""
            recentFileView.reload()
            searchInput.forceActiveFocus()
        }
    }

    function resolveAppEntry(appId) {
        return DesktopEntries.byId(appId) || DesktopEntries.heuristicLookup(appId)
    }

    function formatRelativeTime(isoStr) {
        if (!isoStr) return "Recently"
        const dt = new Date(isoStr)
        if (isNaN(dt.getTime())) return "Recently"
        const diffSec = Math.max(0, Math.floor((Date.now() - dt.getTime()) / 1000))
        if (diffSec < 90) return "Just now"
        if (diffSec < 3600) return Math.floor(diffSec / 60) + "m ago"
        if (diffSec < 86400) return Math.floor(diffSec / 3600) + "h ago"
        const days = Math.floor(diffSec / 86400)
        return days === 1 ? "Yesterday" : (days + "d ago")
    }

    function iconForMime(mime) {
        if (!mime) return "text-x-generic"
        if (mime.startsWith("image/")) return "image-x-generic"
        if (mime.startsWith("video/")) return "video-x-generic"
        if (mime.startsWith("audio/")) return "audio-x-generic"
        if (mime === "application/pdf") return "application-pdf"
        if (mime.includes("zip") || mime.includes("tar") || mime.includes("compressed")) return "package-x-generic"
        if (mime.includes("spreadsheet") || mime.includes("csv")) return "x-office-spreadsheet"
        if (mime.includes("presentation")) return "x-office-presentation"
        if (mime.includes("word") || mime.includes("document")) return "x-office-document"
        if (mime.includes("directory")) return "folder"
        return "text-x-generic"
    }

    function parseRecentlyUsed(xmlText) {
        if (!xmlText) { recentFiles = []; return }
        const items = []
        const seen = {}
        const re = /<bookmark\s+[^>]*href=\x22file:\/\/([^\x22]+)\x22[^>]*>[\s\S]*?<\/bookmark>/g
        let m
        while ((m = re.exec(xmlText)) !== null) {
            const block = m[0]
            let filePath = m[1]
            try { filePath = decodeURIComponent(filePath) } catch (e) {}
            if (!filePath || seen[filePath] || filePath.includes("/.cache/") || filePath.includes("/tmp/")) continue
            seen[filePath] = true

            const modMatch = block.match(/(?:visited|modified)=\x22([^\x22]+)\x22/)
            const mimeMatch = block.match(/mime-type\s+type=\x22([^\x22]+)\x22/)
            const iso = modMatch ? modMatch[1] : ""
            const ts = iso ? Date.parse(iso) : 0
            const parts = filePath.split("/")
            const fileName = parts[parts.length - 1] || filePath

            items.push({
                path: filePath,
                name: fileName,
                icon: iconForMime(mimeMatch ? mimeMatch[1] : ""),
                relTime: formatRelativeTime(iso),
                ts: isNaN(ts) ? 0 : ts
            })
        }
        items.sort((a, b) => b.ts - a.ts)
        recentFiles = items.slice(0, 6)
    }

    FileView {
        id: recentFileView
        path: Quickshell.env("HOME") + "/.local/share/recently-used.xbel"
        watchChanges: true
        onLoaded: startWin.parseRecentlyUsed(text())
        onFileChanged: reload()
    }

    readonly property var allSortedApps: {
        const list = [...DesktopEntries.applications.values]
        list.sort((a, b) => a.name.localeCompare(b.name))
        return list
    }

    // Merged Pinned Items: Start Folders first (with 2x2 icon mosaic), then pinned & top apps
    readonly property var pinnedGridItems: {
        const out = []
        const inFolder = {}

        for (let folder of ShellState.startFolders) {
            const resolvedApps = []
            for (let aid of folder.apps) {
                const entry = resolveAppEntry(aid)
                if (entry) {
                    inFolder[entry.id] = true
                    resolvedApps.push(entry)
                }
            }
            if (resolvedApps.length > 0) {
                out.push({
                    isFolder: true,
                    id: folder.id,
                    name: folder.name,
                    apps: resolvedApps
                })
            }
        }

        const seen = {}
        for (let pinId of ShellState.pinnedApps) {
            const entry = resolveAppEntry(pinId)
            if (entry && !seen[entry.id] && !inFolder[entry.id]) {
                seen[entry.id] = true
                out.push({ isFolder: false, entry: entry })
            }
        }
        for (let app of allSortedApps) {
            if (out.length >= 18) break
            if (!seen[app.id] && !inFolder[app.id]) {
                seen[app.id] = true
                out.push({ isFolder: false, entry: app })
            }
        }
        return out
    }

    readonly property var searchResults: {
        const q = searchQuery.trim().toLowerCase()
        if (!q) return allSortedApps
        return allSortedApps.filter(app =>
            app.name.toLowerCase().includes(q) ||
            (app.genericName && app.genericName.toLowerCase().includes(q)) ||
            (app.comment && app.comment.toLowerCase().includes(q))
        )
    }

    readonly property bool isSearching: searchQuery.trim().length > 0

    AcrylicSurface {
        anchors { fill: parent; margins: 18 }
        elevated: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // --- SEARCH BAR ---
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 70
                Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.topMargin: 14

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width; height: 40; radius: 20
                    color: Theme.inputBg
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.accent : Theme.strokeOuter

                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        spacing: 10

                        Text {
                            text: "󰍉"
                            font.family: Theme.iconFont; font.pixelSize: 16
                            color: Theme.textSecondary
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily; font.pixelSize: 14
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            onTextChanged: {
                                startWin.searchQuery = text
                                startWin.openFolderId = ""
                                startWin.appMenuTarget = null
                            }
                            Keys.onEscapePressed: {
                                if (startWin.appMenuTarget) startWin.appMenuTarget = null
                                else if (startWin.openFolderId) startWin.openFolderId = ""
                                else if (text.length > 0) text = ""
                                else if (startWin.showAllApps) startWin.showAllApps = false
                                else ShellState.closeAll()
                            }
                            Keys.onReturnPressed: {
                                if (startWin.searchResults.length > 0) {
                                    startWin.searchResults[0].execute()
                                    ShellState.closeAll()
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search for apps, settings, and documents"
                                font: parent.font
                                color: Theme.textTertiary
                                visible: !parent.text
                            }
                        }
                    }
                }
            }

            // --- VIEW A: PINNED + FOLDERS + RECOMMENDED ---
            ColumnLayout {
                visible: !startWin.isSearching && !startWin.showAllApps
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 32; Layout.rightMargin: 32; Layout.bottomMargin: 8

                    Text {
                        text: "Pinned"
                        font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }

                    FluentButton {
                        text: "All apps"
                        icon: "󰅂"
                        implicitHeight: 26
                        pixelSize: 11
                        iconSize: 12
                        onClicked: startWin.showAllApps = true
                    }
                }

                GridView {
                    id: pinnedGrid
                    Layout.fillWidth: true
                    Layout.preferredHeight: 276
                    Layout.leftMargin: 24; Layout.rightMargin: 24
                    clip: true
                    interactive: false
                    cellWidth: Math.floor(width / 6)
                    cellHeight: 90
                    model: startWin.pinnedGridItems

                    delegate: Item {
                        required property var modelData
                        width: pinnedGrid.cellWidth
                        height: pinnedGrid.cellHeight

                        Rectangle {
                            anchors { fill: parent; margins: 4 }
                            radius: Theme.radiusCard
                            color: pTileMa.containsMouse ? Theme.cardHover : "transparent"

                            // Pin indicator for individual apps
                            Text {
                                visible: !modelData.isFolder && ShellState.isPinned(modelData.entry.id)
                                anchors { top: parent.top; right: parent.right; margins: 6 }
                                text: "󰐃"
                                font.family: Theme.iconFont; font.pixelSize: 10
                                color: Theme.accent
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 6
                                width: parent.width - 8

                                // Folder 2x2 Mini-Icon Tile
                                Rectangle {
                                    visible: modelData.isFolder
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 40; height: 40; radius: Theme.radiusCard
                                    color: Theme.cardBg
                                    border.width: 1; border.color: Theme.strokeOuter

                                    Grid {
                                        anchors.centerIn: parent
                                        columns: 2; spacing: 3
                                        Repeater {
                                            model: modelData.isFolder ? modelData.apps.slice(0, 4) : []
                                            delegate: IconImage {
                                                required property var modelData
                                                implicitSize: 14
                                                source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                                            }
                                        }
                                    }
                                }

                                // Regular App Icon
                                IconImage {
                                    visible: !modelData.isFolder
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitSize: 32
                                    source: !modelData.isFolder
                                        ? Quickshell.iconPath(modelData.entry.icon, "application-x-executable")
                                        : ""
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.WordWrap
                                    text: modelData.isFolder ? modelData.name : modelData.entry.name
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                    color: Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: pTileMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: (mouse) => {
                                    if (modelData.isFolder) {
                                        startWin.openFolderId = modelData.id
                                        return
                                    }
                                    if (mouse.button === Qt.RightButton) {
                                        startWin.appMenuTarget = modelData.entry
                                    } else {
                                        modelData.entry.execute()
                                        ShellState.closeAll()
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 32; Layout.rightMargin: 32
                    Layout.topMargin: 12; Layout.bottomMargin: 8

                    Text {
                        text: "Recommended"
                        font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Right-click any app to pin or group into a folder"
                        font.family: Theme.fontFamily; font.pixelSize: 10
                        color: Theme.textTertiary
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.bottomMargin: 12

                    Text {
                        anchors.centerIn: parent
                        visible: startWin.recentFiles.length === 0
                        text: "Files you open or save will appear here"
                        font.family: Theme.fontFamily; font.pixelSize: 12
                        color: Theme.textTertiary
                    }

                    GridLayout {
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        visible: startWin.recentFiles.length > 0
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 6

                        Repeater {
                            model: startWin.recentFiles
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 48
                                radius: Theme.radiusCard
                                color: recMa.containsMouse ? Theme.cardHover : "transparent"

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    spacing: 10

                                    IconImage {
                                        implicitSize: 26
                                        source: Quickshell.iconPath(modelData.icon, "text-x-generic")
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.relTime
                                            font.family: Theme.fontFamily; font.pixelSize: 10
                                            color: Theme.textSecondary
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    id: recMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: {
                                        ShellState.closeAll()
                                        Quickshell.execDetached(["xdg-open", modelData.path])
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // --- VIEW B: ALL APPS LIST / SEARCH RESULTS ---
            ColumnLayout {
                visible: startWin.isSearching || startWin.showAllApps
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 32; Layout.rightMargin: 32; Layout.bottomMargin: 8

                    Text {
                        text: startWin.isSearching ? "Search results" : "All apps"
                        font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }

                    FluentButton {
                        visible: !startWin.isSearching
                        icon: "󰅁"
                        text: "Back"
                        implicitHeight: 26
                        pixelSize: 11
                        iconSize: 12
                        onClicked: startWin.showAllApps = false
                    }
                }

                ListView {
                    id: allAppsList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.bottomMargin: 8
                    clip: true
                    spacing: 2
                    model: startWin.searchResults

                    delegate: Rectangle {
                        required property var modelData
                        width: allAppsList.width
                        implicitHeight: 44
                        radius: Theme.radiusCard
                        color: listMa.containsMouse ? Theme.cardHover : "transparent"

                        RowLayout {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            spacing: 12

                            IconImage {
                                implicitSize: 24
                                source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: Theme.fontFamily; font.pixelSize: 13
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: ShellState.isPinned(modelData.id)
                                text: "󰐃"
                                font.family: Theme.iconFont; font.pixelSize: 12
                                color: Theme.accent
                            }
                        }

                        MouseArea {
                            id: listMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    startWin.appMenuTarget = modelData
                                } else {
                                    modelData.execute()
                                    ShellState.closeAll()
                                }
                            }
                        }
                    }
                }
            }

            // --- BOTTOM RECESSED USER & POWER FOOTER ---
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                color: Theme.footerBg

                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 1; color: Theme.divider
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 32; rightMargin: 28 }

                    RowLayout {
                        spacing: 10
                        Rectangle {
                            implicitWidth: 32; implicitHeight: 32; radius: 16
                            color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: (Quickshell.env("USER") || "U").charAt(0).toUpperCase()
                                font.family: Theme.fontFamily; font.weight: Font.Bold; font.pixelSize: 14
                                color: Theme.accentText
                            }
                        }
                        Text {
                            text: Quickshell.env("USER") || "User"
                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
                            color: Theme.textPrimary
                        }
                    }

                    Item { Layout.fillWidth: true }

                    RowLayout {
                        spacing: 6

                        Repeater {
                            model: [
                                { icon: "󰌾", tip: "Lock",     action: "lock" },
                                { icon: "󰜉", tip: "Restart",  cmd: ["systemctl", "reboot"] },
                                { icon: "󰐥", tip: "Shutdown", cmd: ["systemctl", "poweroff"] }
                            ]
                            delegate: FluentButton {
                                required property var modelData
                                variant: "subtle"
                                icon: modelData.icon
                                iconSize: 16
                                implicitWidth: 36; implicitHeight: 36
                                tooltip: modelData.tip
                                onClicked: {
                                    if (modelData.action === "lock") {
                                        ShellState.lockScreen()
                                    } else {
                                        ShellState.closeAll()
                                        Quickshell.execDetached(modelData.cmd)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- WIN11 EXPANDED START FOLDER MODAL ---
        Rectangle {
            visible: startWin.activeFolder !== null
            anchors.fill: parent
            color: Theme.isLight ? "#66000000" : "#88000000"
            z: 50

            MouseArea {
                anchors.fill: parent
                onClicked: startWin.openFolderId = ""
            }

            AcrylicSurface {
                anchors.centerIn: parent
                width: 390
                height: 360
                cornerRadius: Theme.radiusFlyout
                elevated: true

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors { fill: parent; margins: 18 }
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        FluentTextBox {
                            id: folderTitleInput
                            Layout.fillWidth: true
                            implicitHeight: 34
                            pixelSize: 14
                            text: startWin.activeFolder ? startWin.activeFolder.name : ""
                            placeholderText: "Folder name"
                            onAccepted: {
                                if (startWin.activeFolder) {
                                    ShellState.renameStartFolder(startWin.activeFolder.id, text)
                                }
                            }
                        }

                        FluentButton {
                            variant: "destructive"
                            icon: "󰆴"
                            tooltip: "Delete folder"
                            onClicked: {
                                if (startWin.activeFolder) {
                                    const fid = startWin.activeFolder.id
                                    startWin.openFolderId = ""
                                    ShellState.deleteStartFolder(fid)
                                }
                            }
                        }
                    }

                    GridView {
                        id: folderAppsGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        cellWidth: Math.floor(width / 3)
                        cellHeight: 92
                        model: startWin.activeFolder ? startWin.activeFolder.apps : []

                        delegate: Item {
                            required property string modelData
                            readonly property var entry: startWin.resolveAppEntry(modelData)
                            width: folderAppsGrid.cellWidth
                            height: folderAppsGrid.cellHeight

                            Rectangle {
                                anchors { fill: parent; margins: 4 }
                                radius: Theme.radiusCard
                                color: fAppMa.containsMouse ? Theme.cardHover : "transparent"

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 8
                                    spacing: 6

                                    IconImage {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        implicitSize: 34
                                        source: Quickshell.iconPath(entry ? entry.icon : modelData, "application-x-executable")
                                    }
                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: entry ? entry.name : modelData
                                        font.family: Theme.fontFamily; font.pixelSize: 11
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: fAppMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton && startWin.activeFolder) {
                                            ShellState.removeAppFromFolder(startWin.activeFolder.id, modelData)
                                        } else if (entry) {
                                            entry.execute()
                                            ShellState.closeAll()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Right-click an app to remove it from this folder"
                        font.family: Theme.fontFamily; font.pixelSize: 10
                        color: Theme.textTertiary
                    }
                }
            }
        }

        // --- RIGHT-CLICK APP ACTION MODAL (Pin / Add to Folder / New Folder) ---
        Rectangle {
            visible: startWin.appMenuTarget !== null
            anchors.fill: parent
            color: Theme.isLight ? "#55000000" : "#77000000"
            z: 60

            MouseArea {
                anchors.fill: parent
                onClicked: startWin.appMenuTarget = null
            }

            AcrylicSurface {
                anchors.centerIn: parent
                width: 290
                height: appMenuCol.implicitHeight + 28
                cornerRadius: Theme.radiusCard
                elevated: true

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    id: appMenuCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        IconImage {
                            implicitSize: 20
                            source: startWin.appMenuTarget
                                ? Quickshell.iconPath(startWin.appMenuTarget.icon, "application-x-executable") : ""
                        }
                        Text {
                            Layout.fillWidth: true
                            text: startWin.appMenuTarget ? startWin.appMenuTarget.name : ""
                            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.textPrimary; elide: Text.ElideRight
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.divider }

                    FluentButton {
                        Layout.fillWidth: true
                        icon: (startWin.appMenuTarget && ShellState.isPinned(startWin.appMenuTarget.id)) ? "󰐄" : "󰐃"
                        text: (startWin.appMenuTarget && ShellState.isPinned(startWin.appMenuTarget.id))
                            ? "Unpin from taskbar" : "Pin to taskbar"
                        onClicked: {
                            if (startWin.appMenuTarget) ShellState.togglePin(startWin.appMenuTarget.id)
                            startWin.appMenuTarget = null
                        }
                    }

                    FluentButton {
                        Layout.fillWidth: true
                        icon: "󰉗"
                        text: "Create new Start folder"
                        onClicked: {
                            if (startWin.appMenuTarget) {
                                const fid = ShellState.createStartFolder(startWin.appMenuTarget.name + " Group", startWin.appMenuTarget.id)
                                startWin.appMenuTarget = null
                                startWin.openFolderId = fid
                            }
                        }
                    }

                    Repeater {
                        model: ShellState.startFolders
                        delegate: FluentButton {
                            required property var modelData
                            Layout.fillWidth: true
                            variant: "subtle"
                            icon: "󰉋"
                            text: "Add to \"" + modelData.name + "\""
                            onClicked: {
                                if (startWin.appMenuTarget) {
                                    ShellState.addAppToFolder(modelData.id, startWin.appMenuTarget.id)
                                }
                                startWin.appMenuTarget = null
                            }
                        }
                    }
                }
            }
        }
    }
}

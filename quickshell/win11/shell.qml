import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

ShellRoot {
    // Built-in freedesktop notification daemon (actions, images, inline reply)
    NotificationServer {
        id: notifServer
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true
    }

    // Real hardware radio, SSID, Bluetooth, Power Saver & Night Light sync
    SystemSync {}

    // Native ColorQuantizer automatic wallpaper accent extractor
    WallpaperAccent {}

    // Background Calendar Focus Session (Pomodoro + DND) timer
    FocusManager {}

    // Subtle Windows 11 system sound scheme (PipeWire pw-play)
    SoundEngine {}

    // Restore saved theme on startup (defaults to Dark Acrylic if absent)
    FileView {
        path: Quickshell.env("HOME") + "/.cache/win11-theme"
        onLoaded: {
            const saved = text().trim()
            if (saved === "light" || saved === "dark") {
                ShellState.setLightMode(saved === "light", false)
            }
        }
    }

    // Load & persist Settings App preferences
    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/win11/settings.json"
        onLoaded: ShellState.loadSettings(text())
    }

    Connections {
        target: ShellState
        function onSettingsChangedByUser() {
            settingsFile.setText(ShellState.exportSettingsJson())
        }
    }

    // Load & persist Start Menu app folders
    FileView {
        id: startFoldersFile
        path: Quickshell.env("HOME") + "/.config/quickshell/win11/folders.json"
        onLoaded: ShellState.loadStartFolders(text())
    }

    Connections {
        target: ShellState
        function onStartFoldersChangedByUser() {
            startFoldersFile.setText(JSON.stringify(ShellState.startFolders, null, 2) + "\n")
        }
    }

    // Load & persist pinned taskbar favorites
    FileView {
        id: pinnedAppsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/win11/pinned.json"
        onLoaded: ShellState.loadPinnedApps(text())
    }

    Connections {
        target: ShellState
        function onPinnedAppsChangedByUser() {
            pinnedAppsFile.setText(JSON.stringify(ShellState.pinnedApps, null, 2) + "\n")
        }
    }

    // Load & persist pinned clipboard IDs
    FileView {
        id: pinnedClipsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/win11/pinned-clips.json"
        onLoaded: ShellState.loadPinnedClips(text())
    }

    Connections {
        target: ShellState
        function onPinnedClipsChangedByUser() {
            pinnedClipsFile.setText(JSON.stringify(ShellState.pinnedClipIds, null, 2) + "\n")
        }
    }

    // Load & persist Widgets Board sticky notes
    FileView {
        id: notesFile
        path: Quickshell.env("HOME") + "/.config/quickshell/win11/notes.txt"
        onLoaded: ShellState.stickyNote = text()
    }

    Connections {
        target: ShellState
        function onStickyNoteChangedByUser() {
            notesFile.setText(ShellState.stickyNote)
        }
    }

    // IPC endpoints triggered by Hyprland keybinds & media keys
    IpcHandler {
        target: "win11"
        function toggleStart()       { ShellState.toggleStart() }
        function toggleAction()      { ShellState.toggleAction() }
        function toggleNotif()       { ShellState.toggleNotif() }
        function toggleWidgets()     { ShellState.toggleWidgets() }
        function toggleClipboard()   { ShellState.toggleClipboard() }
        function toggleEmojiPicker() { ShellState.toggleEmojiPicker() }
        function toggleTaskView()    { ShellState.toggleTaskView() }
        function toggleSnapLayouts() { ShellState.toggleSnapLayouts() }
        function toggleSettings()    { ShellState.toggleSettings("personalization") }
        function toggleTaskManager() { ShellState.toggleTaskManager() }
        function toggleFocus()       { ShellState.toggleFocus() }
        function toggleKeepAwake()   { ShellState.toggleKeepAwake() }
        function zoomIn()            { ShellState.zoomIn() }
        function zoomOut()           { ShellState.zoomOut() }
        function resetZoom()         { ShellState.resetZoom() }
        function toggleMagnifier()   { ShellState.toggleMagnifier() }
        function ocrExtract()        { snippingTool.extractTextOcr() }
        function toggleSnip()        { ShellState.toggleSnip() }
        function togglePalette()     { ShellState.togglePalette() }
        function toggleTheme()       { ShellState.toggleTheme() }
        function altTabNext()        { ShellState.altTabNext() }
        function altTabPrev()        { ShellState.altTabPrev() }
        function commitAltTab()      { ShellState.commitAltTab() }
        function cancelAltTab()      { ShellState.cancelAltTab() }
        function showVolume()        { osdPopup.showVolume() }
        function showBrightness()    { osdPopup.refreshBrightness(true) }
        function showMic()           { osdPopup.showMic() }
        function lock()              { ShellState.lockScreen() }
        function closeAll()          { ShellState.closeAll() }
    }

    DesktopMenu {}

    Taskbar {
        notifServer: notifServer
    }

    StartMenu {}

    ActionCentre {}

    NotificationCentre {
        notifServer: notifServer
    }

    WidgetsBoard {}

    ClipboardHistory {}

    AltTabSwitcher {}

    TaskView {}

    SnapLayouts {}

    SnippingTool {
        id: snippingTool
    }

    Magnifier {}

    CommandPalette {}

    SettingsWindow {}

    TaskManager {}

    OsdPopup {
        id: osdPopup
    }

    PolkitDialog {}

    LockScreen {}
}

pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

QtObject {
    id: state

    // Flyout & Overlay Visibility
    property bool startOpen: false
    property bool actionOpen: false
    property bool notifOpen: false
    property bool widgetsOpen: false
    property bool altTabOpen: false
    property bool taskViewOpen: false
    property bool snapOpen: false
    property bool clipboardOpen: false
    property bool snipOpen: false
    property bool paletteOpen: false
    property bool recordingActive: false
    property bool magnifierOpen: false
    property real zoomFactor: 1.0
    property bool zoomRigid: false
    property bool keepAwake: false

    // Windows 11 Sound Scheme Settings (persisted in settings.json)
    property bool soundsEnabled: true
    property bool volumeSoundEnabled: true
    property real soundVolume: 0.70
    signal soundCueRequested(string cue, bool force)

    // Settings Window State
    property bool settingsOpen: false
    property bool taskMgrOpen: false
    property string settingsPage: "personalization"   // "personalization" | "display" | "effects" | "about"

    // Unified Input Flyout Tab ("clipboard" | "emoji" | "kaomoji" | "symbols")
    property string inputTab: "clipboard"

    // Action Centre Expandable Sub-Page ("" | "wifi" | "bluetooth" | "audio")
    property string actionSubPage: ""

    // Theme, Taskbar & Personalization State (persisted to settings.json / ~/.cache/win11-theme)
    property bool lightMode: false
    property string customAccent: ""
    property bool autoWallpaperAccent: false
    property string autoAccentColor: ""
    property var extractedPalette: []
    property bool gameMode: false
    property int blurSize: 10
    property int windowRounding: 8
    property int nightLightTemp: 4200
    property bool taskbarAutoHide: false
    property string taskbarAlign: "center"            // "center" | "left"
    property bool showDesktopIcons: true
    signal settingsChangedByUser()

    // Calendar Focus Sessions (Pomodoro synced with Do Not Disturb)
    property bool focusActive: false
    property bool focusPaused: false
    property bool focusOnBreak: false
    property int focusDurationMin: 30
    property int focusRemainingSec: 1800
    property int focusTotalSec: 1800
    property bool focusAutoDnd: true
    property bool _dndBeforeFocus: false

    // Quick Settings Hardware State (kept live by SystemSync.qml)
    property bool dndEnabled: false
    property bool wifiEnabled: true
    property string wifiSsid: ""
    property bool btEnabled: false
    property bool nightLight: false
    property bool powerSaver: false
    property real brightness: 0.75

    // Widgets Board, Weather & Sticky Notes State
    property string weatherCity: ""
    property string weatherTemp: ""
    property string weatherIcon: "󰖐"
    property string weatherDesc: "Loading..."
    property string stickyNote: ""
    signal stickyNoteChangedByUser()

    // Start Menu App Folders (persisted to folders.json)
    property var startFolders: []
    signal startFoldersChangedByUser()

    // Pinned Taskbar Apps (desktop entry IDs, persisted to pinned.json)
    property var pinnedApps: ["kitty", "dolphin", "firefox"]
    signal pinnedAppsChangedByUser()

    // Pinned Clipboard IDs (persisted to pinned-clips.json)
    property var pinnedClipIds: []
    signal pinnedClipsChangedByUser()

    // Alt + Tab MRU State
    property var mruToplevels: []
    property var altTabList: []
    property int altTabIndex: 0

    // Snap Layouts Target Window State
    property string snapTargetAddress: ""
    property string snapTargetTitle: ""
    property bool snapTargetFullscreen: false

    // OSD Popup State
    property bool osdVisible: false
    property string osdMode: "volume"   // "volume" | "brightness" | "mic"
    property real osdValue: 0.0
    property bool osdMuted: false
    property int osdRevision: 0

    // Lock Screen & Dual Dark/Light Wallpaper State
    property bool screenLocked: false
    property string darkWallpaperPath:  Quickshell.env("HOME") + "/.config/quickshell/win11/wallpaper-dark.jpg"
    property string lightWallpaperPath: Quickshell.env("HOME") + "/.config/quickshell/win11/wallpaper-light.jpg"
    property string wallpaperPath:      Quickshell.env("HOME") + "/.config/quickshell/win11/wallpaper.jpg"

    property Connections _mruTracker: Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            const active = ToplevelManager.activeToplevel
            if (!active) return
            state.mruToplevels = [active, ...state.mruToplevels.filter(t => t !== active)]
        }
    }

    // --- Start Menu Folders ---
    function loadStartFolders(jsonText) {
        try {
            const parsed = JSON.parse(jsonText)
            if (Array.isArray(parsed)) {
                startFolders = parsed.filter(f => f && typeof f.id === "string" && typeof f.name === "string" && Array.isArray(f.apps))
            }
        } catch (e) {}
    }

    function createStartFolder(name, firstAppId) {
        const key = normalizeAppId(firstAppId)
        const fid = "folder_" + Date.now()
        const folder = {
            id: fid,
            name: (name && name.trim().length > 0) ? name.trim() : "New Folder",
            apps: key ? [key] : []
        }
        startFolders = [...startFolders, folder]
        startFoldersChangedByUser()
        return fid
    }

    function renameStartFolder(folderId, newName) {
        const trimmed = (newName || "").trim()
        if (!trimmed) return
        startFolders = startFolders.map(f => f.id === folderId ? ({ id: f.id, name: trimmed, apps: f.apps }) : f)
        startFoldersChangedByUser()
    }

    function addAppToFolder(folderId, rawAppId) {
        const key = normalizeAppId(rawAppId)
        if (!key) return
        startFolders = startFolders.map(f => {
            if (f.id !== folderId) return f
            if (f.apps.indexOf(key) !== -1) return f
            return { id: f.id, name: f.name, apps: [...f.apps, key] }
        })
        startFoldersChangedByUser()
    }

    function removeAppFromFolder(folderId, rawAppId) {
        const key = normalizeAppId(rawAppId)
        startFolders = startFolders
            .map(f => f.id === folderId ? ({ id: f.id, name: f.name, apps: f.apps.filter(a => a !== key) }) : f)
            .filter(f => f.apps.length > 0)
        startFoldersChangedByUser()
    }

    function deleteStartFolder(folderId) {
        startFolders = startFolders.filter(f => f.id !== folderId)
        startFoldersChangedByUser()
    }

    function setShowDesktopIcons(enabled) {
        showDesktopIcons = !!enabled
        settingsChangedByUser()
    }

    function toggleTaskManager() {
        const next = !taskMgrOpen
        closeAll()
        taskMgrOpen = next
    }

    // --- Pinned Taskbar Apps ---
    function normalizeAppId(rawId) {
        if (!rawId) return ""
        const entry = DesktopEntries.byId(rawId) || DesktopEntries.heuristicLookup(rawId)
        if (entry && entry.id) return entry.id
        return rawId.toLowerCase().replace(/\.desktop$/, "")
    }

    function isPinned(rawId) {
        const key = normalizeAppId(rawId)
        return key.length > 0 && pinnedApps.indexOf(key) !== -1
    }

    function pinApp(rawId) {
        const key = normalizeAppId(rawId)
        if (!key || isPinned(key)) return
        pinnedApps = [...pinnedApps, key]
        pinnedAppsChangedByUser()
    }

    function unpinApp(rawId) {
        const key = normalizeAppId(rawId)
        if (!key || !isPinned(key)) return
        pinnedApps = pinnedApps.filter(id => id !== key)
        pinnedAppsChangedByUser()
    }

    function togglePin(rawId) {
        if (isPinned(rawId)) unpinApp(rawId)
        else pinApp(rawId)
    }

    function movePinnedApp(rawId, delta) {
        const key = normalizeAppId(rawId)
        const idx = pinnedApps.indexOf(key)
        const nextIdx = idx + delta
        if (idx < 0 || nextIdx < 0 || nextIdx >= pinnedApps.length) return
        const copy = [...pinnedApps]
        const tmp = copy[idx]
        copy[idx] = copy[nextIdx]
        copy[nextIdx] = tmp
        pinnedApps = copy
        pinnedAppsChangedByUser()
    }

    function loadPinnedApps(jsonText) {
        try {
            const parsed = JSON.parse(jsonText)
            if (Array.isArray(parsed)) {
                pinnedApps = parsed.filter(id => typeof id === "string" && id.length > 0)
            }
        } catch (e) {}
    }

    function activateToplevel(waylandToplevel) {
        if (!waylandToplevel) return
        const hyprWin = [...Hyprland.toplevels.values].find(t => t && t.wayland === waylandToplevel)
        if (hyprWin && hyprWin.workspace) {
            hyprWin.workspace.activate()
        }
        waylandToplevel.activate()
    }

    // --- Pinned Clipboard Snippets ---
    function isClipPinned(clipId) {
        return pinnedClipIds.indexOf(clipId) !== -1
    }

    function togglePinClip(clipId) {
        if (!clipId) return
        if (isClipPinned(clipId)) {
            pinnedClipIds = pinnedClipIds.filter(id => id !== clipId)
        } else {
            pinnedClipIds = [clipId, ...pinnedClipIds]
        }
        pinnedClipsChangedByUser()
    }

    function unpinClip(clipId) {
        if (!isClipPinned(clipId)) return
        pinnedClipIds = pinnedClipIds.filter(id => id !== clipId)
        pinnedClipsChangedByUser()
    }

    function loadPinnedClips(jsonText) {
        try {
            const parsed = JSON.parse(jsonText)
            if (Array.isArray(parsed)) {
                pinnedClipIds = parsed.filter(id => typeof id === "string" && /^\d+$/.test(id))
            }
        } catch (e) {}
    }

    // --- Sticky Notes ---
    function updateStickyNote(txt) {
        if (stickyNote === txt) return
        stickyNote = txt
        stickyNoteChangedByUser()
    }

    // --- Settings Persistence & Live Effects ---
    function setCustomAccent(hex) {
        autoWallpaperAccent = false
        customAccent = hex || ""
        settingsChangedByUser()
    }

    function setAutoWallpaperAccent(enabled) {
        autoWallpaperAccent = !!enabled
        settingsChangedByUser()
    }

    // --- System Sound Scheme ---
    function playSound(cue, force) {
        if (!cue) return
        soundCueRequested(cue, !!force)
    }

    function setSoundsEnabled(enabled) {
        soundsEnabled = !!enabled
        settingsChangedByUser()
    }

    function setVolumeSoundEnabled(enabled) {
        volumeSoundEnabled = !!enabled
        settingsChangedByUser()
    }

    function setSoundVolume(vol) {
        soundVolume = Math.max(0.1, Math.min(1.0, vol))
        settingsChangedByUser()
    }

    // --- Hyprland Lua Runtime IPC Helper (0.55+/0.57+) ---
    function luaQuote(str) {
        return "\"" + String(str || "").replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\""
    }

    function hyprEval(luaCode) {
        if (!luaCode) return
        Quickshell.execDetached(["hyprctl", "eval", luaCode])
    }

    // --- Keep Awake (Native Wayland IdleInhibitor) ---
    function toggleKeepAwake() {
        keepAwake = !keepAwake
    }

    // --- Screen Magnifier (Hyprland cursor:zoom_factor) ---
    function setZoomFactor(nextVal) {
        const clamped = Math.round(Math.max(1.0, Math.min(4.0, nextVal)) * 100) / 100
        zoomFactor = clamped
        if (clamped > 1.0) magnifierOpen = true
        hyprEval("hl.config({ cursor = { zoom_factor = " + clamped.toFixed(2) + " } })")
    }

    function zoomIn() {
        setZoomFactor(zoomFactor + 0.25)
    }

    function zoomOut() {
        setZoomFactor(zoomFactor - 0.25)
        if (zoomFactor <= 1.0) magnifierOpen = false
    }

    function resetZoom() {
        setZoomFactor(1.0)
    }

    function toggleZoomRigid() {
        zoomRigid = !zoomRigid
        hyprEval("hl.config({ cursor = { zoom_rigid = " + (zoomRigid ? "true" : "false") + " } })")
    }

    function toggleMagnifier() {
        if (magnifierOpen || zoomFactor > 1.01) {
            closeMagnifier()
        } else {
            magnifierOpen = true
            setZoomFactor(1.5)
        }
    }

    function closeMagnifier() {
        magnifierOpen = false
        if (zoomFactor > 1.0) {
            zoomFactor = 1.0
            hyprEval("hl.config({ cursor = { zoom_factor = 1.0 } })")
        }
    }

    // --- Focus Sessions (Pomodoro + DND Sync) ---
    function setFocusAutoDnd(enabled) {
        focusAutoDnd = !!enabled
        settingsChangedByUser()
    }

    function adjustFocusDuration(deltaMin) {
        const next = Math.max(5, Math.min(120, focusDurationMin + deltaMin))
        if (next === focusDurationMin) return
        focusDurationMin = next
        if (!focusActive) {
            focusRemainingSec = next * 60
            focusTotalSec = next * 60
        }
        settingsChangedByUser()
    }

    function startFocusSession() {
        focusOnBreak = false
        focusTotalSec = focusDurationMin * 60
        focusRemainingSec = focusTotalSec
        focusPaused = false
        if (!focusActive && focusAutoDnd) {
            _dndBeforeFocus = dndEnabled
            dndEnabled = true
        }
        focusActive = true
    }

    function startBreakSession(minutes) {
        const mins = minutes || 5
        if (focusActive && !focusOnBreak && focusAutoDnd) {
            dndEnabled = _dndBeforeFocus
        }
        focusOnBreak = true
        focusTotalSec = mins * 60
        focusRemainingSec = focusTotalSec
        focusPaused = false
        focusActive = true
    }

    function togglePauseFocus() {
        if (!focusActive) return
        focusPaused = !focusPaused
    }

    function stopFocusSession() {
        const wasFocusing = focusActive && !focusOnBreak
        focusActive = false
        focusPaused = false
        focusOnBreak = false
        focusTotalSec = focusDurationMin * 60
        focusRemainingSec = focusTotalSec
        if (wasFocusing && focusAutoDnd) {
            dndEnabled = _dndBeforeFocus
        }
    }

    function completeFocusSession() {
        const wasFocusing = focusActive && !focusOnBreak
        focusActive = false
        focusPaused = false
        focusOnBreak = false
        focusTotalSec = focusDurationMin * 60
        focusRemainingSec = focusTotalSec
        if (wasFocusing && focusAutoDnd) {
            dndEnabled = _dndBeforeFocus
        }
    }

    function toggleFocus() {
        if (focusActive) stopFocusSession()
        else startFocusSession()
    }

    function formatFocusRemaining() {
        const sec = Math.max(0, focusRemainingSec)
        const m = Math.floor(sec / 60)
        const s = sec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function setTaskbarAutoHide(enabled) {
        taskbarAutoHide = !!enabled
        settingsChangedByUser()
    }

    function setTaskbarAlign(align) {
        taskbarAlign = (align === "left") ? "left" : "center"
        settingsChangedByUser()
    }

    function setWeatherCity(city) {
        weatherCity = (city || "").trim()
        settingsChangedByUser()
    }

    function applyWallpaper(path, slot) {
        if (!path || !path.trim()) return
        const clean = path.trim().replace(/^file:\/\//, "")
        if (slot === "dark") {
            darkWallpaperPath = clean
            if (!lightMode) wallpaperPath = clean
        } else if (slot === "light") {
            lightWallpaperPath = clean
            if (lightMode) wallpaperPath = clean
        } else {
            wallpaperPath = clean
            if (lightMode) lightWallpaperPath = clean
            else darkWallpaperPath = clean
        }

        if (!slot || (slot === "dark" && !lightMode) || (slot === "light" && lightMode)) {
            Quickshell.execDetached([
                "sh", "-c",
                "if command -v swww >/dev/null; then (swww query >/dev/null 2>&1 || swww-daemon >/dev/null 2>&1 &) && swww img \"$1\" --transition-type grow --transition-fps 60 --transition-duration 0.6; fi",
                "_", clean
            ])
        }
        settingsChangedByUser()
    }

    function applyCompositorEffects() {
        if (gameMode) {
            hyprEval("hl.config({ decoration = { blur = { enabled = false }, shadow = { enabled = false } }, animations = { enabled = false } })")
        } else {
            hyprEval(
                "hl.config({ decoration = { rounding = " + windowRounding +
                ", blur = { enabled = true, size = " + blurSize +
                " }, shadow = { enabled = true } }, animations = { enabled = true } })"
            )
        }
        settingsChangedByUser()
    }

    function loadSettings(jsonText) {
        try {
            const d = JSON.parse(jsonText)
            if (typeof d.customAccent === "string") customAccent = d.customAccent
            if (typeof d.wallpaperPath === "string" && d.wallpaperPath.length > 0) wallpaperPath = d.wallpaperPath
            if (typeof d.darkWallpaperPath === "string" && d.darkWallpaperPath.length > 0) darkWallpaperPath = d.darkWallpaperPath
            if (typeof d.lightWallpaperPath === "string" && d.lightWallpaperPath.length > 0) lightWallpaperPath = d.lightWallpaperPath
            if (typeof d.weatherCity === "string") weatherCity = d.weatherCity
            if (typeof d.blurSize === "number") blurSize = d.blurSize
            if (typeof d.windowRounding === "number") windowRounding = d.windowRounding
            if (typeof d.nightLightTemp === "number") nightLightTemp = d.nightLightTemp
            if (typeof d.taskbarAutoHide === "boolean") taskbarAutoHide = d.taskbarAutoHide
            if (d.taskbarAlign === "left" || d.taskbarAlign === "center") taskbarAlign = d.taskbarAlign
            if (typeof d.showDesktopIcons === "boolean") showDesktopIcons = d.showDesktopIcons
            if (typeof d.autoWallpaperAccent === "boolean") autoWallpaperAccent = d.autoWallpaperAccent
            if (typeof d.focusDurationMin === "number" && d.focusDurationMin >= 5 && d.focusDurationMin <= 120) {
                focusDurationMin = d.focusDurationMin
                if (!focusActive) {
                    focusRemainingSec = focusDurationMin * 60
                    focusTotalSec = focusDurationMin * 60
                }
            }
            if (typeof d.focusAutoDnd === "boolean") focusAutoDnd = d.focusAutoDnd
            if (typeof d.soundsEnabled === "boolean") soundsEnabled = d.soundsEnabled
            if (typeof d.volumeSoundEnabled === "boolean") volumeSoundEnabled = d.volumeSoundEnabled
            if (typeof d.soundVolume === "number" && d.soundVolume >= 0.1 && d.soundVolume <= 1.0) soundVolume = d.soundVolume
        } catch (e) {}
    }

    function exportSettingsJson() {
        return JSON.stringify({
            customAccent: customAccent,
            wallpaperPath: wallpaperPath,
            darkWallpaperPath: darkWallpaperPath,
            lightWallpaperPath: lightWallpaperPath,
            weatherCity: weatherCity,
            blurSize: blurSize,
            windowRounding: windowRounding,
            nightLightTemp: nightLightTemp,
            taskbarAutoHide: taskbarAutoHide,
            taskbarAlign: taskbarAlign,
            showDesktopIcons: showDesktopIcons,
            autoWallpaperAccent: autoWallpaperAccent,
            focusDurationMin: focusDurationMin,
            focusAutoDnd: focusAutoDnd,
            soundsEnabled: soundsEnabled,
            volumeSoundEnabled: volumeSoundEnabled,
            soundVolume: soundVolume
        }, null, 2) + "\n"
    }

    // --- Alt + Tab ---
    function _snapshotWindows() {
        Hyprland.refreshToplevels()
        const wins = [...Hyprland.toplevels.values].filter(t => t && t.wayland)
        wins.sort((a, b) => {
            if (a.activated && !b.activated) return -1
            if (b.activated && !a.activated) return 1
            const ia = mruToplevels.indexOf(a.wayland)
            const ib = mruToplevels.indexOf(b.wayland)
            if (ia === -1 && ib === -1) return 0
            if (ia === -1) return 1
            if (ib === -1) return -1
            return ia - ib
        })
        return wins
    }

    function _resetSubmap() {
        hyprEval("hl.dispatch(hl.dsp.submap(\"reset\"))")
    }

    function altTabNext() {
        if (!altTabOpen) {
            const list = _snapshotWindows()
            if (list.length === 0) {
                _resetSubmap()
                return
            }
            closeAll(false)
            altTabList = list
            altTabIndex = list.length > 1 ? 1 : 0
            altTabOpen = true
        } else if (altTabList.length > 0) {
            altTabIndex = (altTabIndex + 1) % altTabList.length
        }
    }

    function altTabPrev() {
        if (!altTabOpen) {
            const list = _snapshotWindows()
            if (list.length === 0) {
                _resetSubmap()
                return
            }
            closeAll(false)
            altTabList = list
            altTabIndex = list.length - 1
            altTabOpen = true
        } else if (altTabList.length > 0) {
            altTabIndex = (altTabIndex - 1 + altTabList.length) % altTabList.length
        }
    }

    function commitAltTab(indexOverride) {
        if (!altTabOpen) {
            _resetSubmap()
            return
        }
        const idx = (indexOverride !== undefined && indexOverride >= 0) ? indexOverride : altTabIndex
        const target = altTabList[idx]
        altTabOpen = false
        altTabList = []
        _resetSubmap()

        if (target) {
            if (target.workspace) target.workspace.activate()
            if (target.wayland) target.wayland.activate()
        }
    }

    function cancelAltTab() {
        altTabOpen = false
        altTabList = []
        _resetSubmap()
    }

    // --- Full-OS Theme Switching (Dark Acrylic <-> Light Mica + GTK/Qt/Kitty/swww) ---
    function setLightMode(enabled, persist) {
        lightMode = enabled
        blurSize = enabled ? 18 : 10

        const luaCfg = enabled
            ? "hl.config({ decoration = { blur = { size = 18, passes = 4, noise = 0.0, brightness = 1.12, contrast = 0.88, vibrancy = 0.30 }, shadow = { color = \"rgba(00000028)\" } }, general = { col = { active_border = \"rgba(00000024)\", inactive_border = \"rgba(00000010)\" } } }); pcall(hl.config, { plugin = { hyprbars = { bar_color = \"rgba(f3f3f3dd)\", col = { text = \"rgb(1a1a1a)\" } } } })"
            : "hl.config({ decoration = { blur = { size = 10, passes = 3, noise = 0.022, brightness = 0.88, contrast = 0.92, vibrancy = 0.22 }, shadow = { color = \"rgba(00000055)\" } }, general = { col = { active_border = \"rgba(ffffff2e)\", inactive_border = \"rgba(ffffff12)\" } } }); pcall(hl.config, { plugin = { hyprbars = { bar_color = \"rgba(202020cc)\", col = { text = \"rgb(ffffff)\" } } } })"

        hyprEval(luaCfg)

        const targetWall = enabled ? lightWallpaperPath : darkWallpaperPath
        if (targetWall && targetWall.length > 0) {
            wallpaperPath = targetWall
        }

        const mode = enabled ? "light" : "dark"
        const syncScript = Quickshell.env("HOME") + "/.config/quickshell/win11/scripts/sync-theme.sh"
        Quickshell.execDetached([
            "sh", "-c",
            "if [ -x \"$1\" ]; then \"$1\" \"$2\" \"$3\"; elif command -v gsettings >/dev/null; then gsettings set org.gnome.desktop.interface color-scheme \"prefer-$2\"; fi",
            "_", syncScript, mode, targetWall
        ])

        if (persist !== false) {
            Quickshell.execDetached([
                "sh", "-c",
                "mkdir -p \"$HOME/.cache\" && printf '%s' \"$1\" > \"$HOME/.cache/win11-theme\"",
                "_", mode
            ])
        }
    }

    function toggleTheme() {
        setLightMode(!lightMode, true)
    }

    // --- OSD ---
    function showOsd(mode, value, muted) {
        osdMode = mode
        osdValue = Math.max(0, Math.min(1, value))
        osdMuted = !!muted
        osdRevision += 1
        osdVisible = true
    }

    // --- Flyouts, Overlays & Settings Window ---
    function openSettings(page) {
        closeAll()
        if (page) settingsPage = page
        settingsOpen = true
    }

    function toggleSettings(page) {
        if (settingsOpen && (!page || settingsPage === page)) {
            settingsOpen = false
            return
        }
        openSettings(page || settingsPage)
    }

    function toggleWidgets() {
        const next = !widgetsOpen
        closeAll()
        widgetsOpen = next
    }

    function toggleSnip() {
        const next = !snipOpen
        closeAll()
        snipOpen = next
    }

    function togglePalette() {
        const next = !paletteOpen
        closeAll()
        paletteOpen = next
    }

    function toggleStart() {
        const next = !startOpen
        closeAll()
        startOpen = next
    }

    function toggleAction() {
        const next = !actionOpen
        closeAll()
        actionSubPage = ""
        actionOpen = next
    }

    function toggleNotif() {
        const next = !notifOpen
        closeAll()
        notifOpen = next
    }

    function openInputPanel(tab) {
        const targetTab = tab || "clipboard"
        if (clipboardOpen && inputTab === targetTab) {
            closeAll()
            return
        }
        closeAll()
        inputTab = targetTab
        clipboardOpen = true
    }

    function toggleClipboard() {
        openInputPanel("clipboard")
    }

    function toggleEmojiPicker() {
        openInputPanel("emoji")
    }

    function toggleTaskView() {
        const next = !taskViewOpen
        closeAll()
        if (next) {
            Hyprland.refreshWorkspaces()
            Hyprland.refreshToplevels()
        }
        taskViewOpen = next
    }

    function toggleSnapLayouts() {
        if (snapOpen) {
            closeAll()
            return
        }
        Hyprland.refreshMonitors()
        Hyprland.refreshToplevels()

        let active = [...Hyprland.toplevels.values].find(t => t && t.activated)
        if (!active && mruToplevels.length > 0) {
            const way = mruToplevels[0]
            active = [...Hyprland.toplevels.values].find(t => t && t.wayland === way)
        }
        if (!active || !active.address) return

        closeAll()
        snapTargetAddress = active.address.startsWith("0x") ? active.address : ("0x" + active.address)
        snapTargetTitle = active.title || (active.wayland ? active.wayland.appId : "Active Window")
        snapTargetFullscreen = !!(active.lastIpcObject && active.lastIpcObject.fullscreen > 0)
        snapOpen = true
    }

    function lockScreen() {
        closeAll()
        screenLocked = true
    }

    function closeAll(resetSubmap) {
        startOpen = false
        actionOpen = false
        actionSubPage = ""
        notifOpen = false
        widgetsOpen = false
        taskViewOpen = false
        snapOpen = false
        clipboardOpen = false
        snipOpen = false
        paletteOpen = false
        if (altTabOpen) {
            altTabOpen = false
            altTabList = []
        }
        if (resetSubmap !== false) {
            _resetSubmap()
        }
    }
}

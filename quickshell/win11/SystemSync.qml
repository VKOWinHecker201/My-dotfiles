import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: syncRoot

    function refreshAll() {
        if (!probeProc.running) probeProc.running = true
    }

    // Bluetooth & Power Profiles are driven natively via Quickshell.Bluetooth & PowerProfiles.
    // This lightweight probe syncs NetworkManager Wi-Fi state, connected SSID, and hyprsunset.
    Process {
        id: probeProc
        command: [
            "sh", "-c",
            "WIFI=$(nmcli -t -f WIFI g 2>/dev/null || echo enabled); " +
            "SSID=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); " +
            "NL=$(pgrep -x hyprsunset >/dev/null 2>&1 && echo on || echo off); " +
            "printf 'WIFI=%s\\nSSID=%s\\nNL=%s\\n' \"$WIFI\" \"$SSID\" \"$NL\""
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                for (let line of text.split("\n")) {
                    const eq = line.indexOf("=")
                    if (eq <= 0) continue
                    const key = line.slice(0, eq)
                    const val = line.slice(eq + 1).trim()

                    if (key === "WIFI") ShellState.wifiEnabled = (val === "enabled")
                    else if (key === "SSID") ShellState.wifiSsid = val
                    else if (key === "NL") ShellState.nightLight = (val === "on")
                }
            }
        }
    }

    Timer {
        id: debounceTimer
        interval: 400
        repeat: false
        onTriggered: syncRoot.refreshAll()
    }

    Process {
        id: nmMonitor
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: debounceTimer.restart()
        }
    }

    Timer {
        interval: 20000
        repeat: true
        running: true
        onTriggered: syncRoot.refreshAll()
    }

    Connections {
        target: ShellState
        function onActionOpenChanged() {
            if (ShellState.actionOpen) syncRoot.refreshAll()
        }
    }

    Component.onCompleted: refreshAll()
}

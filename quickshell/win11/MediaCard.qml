import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris

AcrylicSurface {
    id: mediaCard

    property string selectedBus: ""

    readonly property var players: {
        const raw = [...Mpris.players.values]
        const filtered = raw.filter(p => p && !(p.dbusName && p.dbusName.startsWith("org.mpris.MediaPlayer2.playerctld")))
        return filtered.length > 0 ? filtered : raw
    }

    readonly property var player: {
        if (players.length === 0) return null
        if (selectedBus.length > 0) {
            const match = players.find(p => p.dbusName === selectedBus)
            if (match) return match
        }
        const playing = players.find(p => p.isPlaying)
        return playing || players[0]
    }

    readonly property int activeIndex: player ? Math.max(0, players.indexOf(player)) : 0
    readonly property var appEntry: (player && player.desktopEntry)
        ? DesktopEntries.heuristicLookup(player.desktopEntry)
        : null

    readonly property bool hasTimeline: !!(player && player.lengthSupported && player.length > 0)
    readonly property bool canSeekNow: !!(hasTimeline && player.canSeek && player.positionSupported)

    visible: player !== null
    implicitHeight: visible ? cardCol.implicitHeight : 0
    cornerRadius: Theme.radiusFlyout

    function cyclePlayer(delta) {
        if (players.length <= 1) return
        const nextIdx = (activeIndex + delta + players.length) % players.length
        selectedBus = players[nextIdx].dbusName
    }

    function formatTime(seconds) {
        if (!seconds || isNaN(seconds) || seconds < 0) return "0:00"
        const total = Math.floor(seconds)
        const h = Math.floor(total / 3600)
        const m = Math.floor((total % 3600) / 60)
        const s = total % 60
        const pad = (n) => n < 10 ? ("0" + n) : ("" + n)
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(s)) : (m + ":" + pad(s))
    }

    Timer {
        interval: 1000
        repeat: true
        running: mediaCard.visible && ShellState.actionOpen && mediaCard.player !== null
                 && mediaCard.player.playbackState === MprisPlaybackState.Playing
        onTriggered: {
            if (mediaCard.player) mediaCard.player.positionChanged()
        }
    }

    ColumnLayout {
        id: cardCol
        width: parent.width
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 14
            Layout.topMargin: 12
            Layout.bottomMargin: 8
            spacing: 8

            RowLayout {
                spacing: 6
                Layout.fillWidth: true

                IconImage {
                    implicitSize: 16
                    source: Quickshell.iconPath(
                        mediaCard.appEntry ? mediaCard.appEntry.icon
                            : (mediaCard.player ? mediaCard.player.desktopEntry : ""),
                        "multimedia-player"
                    )
                }

                Text {
                    Layout.fillWidth: true
                    text: mediaCard.player ? (mediaCard.player.identity || "Media") : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: raiseMa.containsMouse && mediaCard.player && mediaCard.player.canRaise
                           ? Theme.textPrimary : Theme.textSecondary
                    elide: Text.ElideRight

                    MouseArea {
                        id: raiseMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (mediaCard.player && mediaCard.player.canRaise)
                                     ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (mediaCard.player && mediaCard.player.canRaise) {
                                mediaCard.player.raise()
                                ShellState.closeAll()
                            }
                        }
                    }
                }
            }

            RowLayout {
                visible: mediaCard.players.length > 1
                spacing: 4

                Rectangle {
                    implicitWidth: 22; implicitHeight: 22; radius: Theme.radiusControl
                    color: prevSrcMa.containsMouse ? Theme.cardHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰅁"
                        font.family: Theme.iconFont; font.pixelSize: 13
                        color: Theme.textSecondary
                    }
                    MouseArea {
                        id: prevSrcMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: mediaCard.cyclePlayer(-1)
                    }
                }

                Row {
                    spacing: 4
                    Repeater {
                        model: mediaCard.players.length
                        delegate: Rectangle {
                            required property int index
                            readonly property bool active: index === mediaCard.activeIndex
                            width: active ? 10 : 5
                            height: 5
                            radius: 2.5
                            color: active ? Theme.accent : Theme.textTertiary
                            Behavior on width { NumberAnimation { duration: 120 } }
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 22; implicitHeight: 22; radius: Theme.radiusControl
                    color: nextSrcMa.containsMouse ? Theme.cardHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰅂"
                        font.family: Theme.iconFont; font.pixelSize: 13
                        color: Theme.textSecondary
                    }
                    MouseArea {
                        id: nextSrcMa
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: mediaCard.cyclePlayer(1)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.bottomMargin: mediaCard.hasTimeline ? 10 : 14
            spacing: 12

            ClippingRectangle {
                implicitWidth: 56
                implicitHeight: 56
                radius: Theme.radiusCard
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.strokeOuter

                Image {
                    id: artImage
                    anchors.fill: parent
                    source: (mediaCard.player && mediaCard.player.trackArtUrl) ? mediaCard.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: artImage.status !== Image.Ready
                    text: "󰝚"
                    font.family: Theme.iconFont
                    font.pixelSize: 22
                    color: Theme.textTertiary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: mediaCard.player ? (mediaCard.player.trackTitle || "No track title") : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    readonly property string artist: mediaCard.player ? (mediaCard.player.trackArtist || "") : ""
                    readonly property string album: mediaCard.player ? (mediaCard.player.trackAlbum || "") : ""
                    text: artist.length > 0 ? artist : (album.length > 0 ? album : "Unknown artist")
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textSecondary
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                spacing: 4

                Rectangle {
                    readonly property bool enabledBtn: !!(mediaCard.player && mediaCard.player.canGoPrevious)
                    implicitWidth: 32; implicitHeight: 32; radius: Theme.radiusControl
                    color: (enabledBtn && prevMa.containsMouse) ? Theme.cardHover : "transparent"
                    opacity: enabledBtn ? 1.0 : 0.35

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        id: prevMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.enabledBtn
                        onClicked: mediaCard.player.previous()
                    }
                }

                Rectangle {
                    readonly property bool enabledBtn: !!(mediaCard.player && mediaCard.player.canTogglePlaying)
                    readonly property bool playing: !!(mediaCard.player && mediaCard.player.isPlaying)
                    implicitWidth: 36; implicitHeight: 36; radius: Theme.radiusCard
                    color: enabledBtn
                        ? (playMa.containsMouse ? Theme.accentHover : Theme.accent)
                        : Theme.cardBg
                    opacity: enabledBtn ? 1.0 : 0.4

                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        anchors.centerIn: parent
                        text: parent.playing ? "󰏤" : "󰐊"
                        font.family: Theme.iconFont; font.pixelSize: 16
                        color: parent.enabledBtn ? Theme.accentText : Theme.textPrimary
                    }

                    MouseArea {
                        id: playMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.enabledBtn
                        onClicked: mediaCard.player.togglePlaying()
                    }
                }

                Rectangle {
                    readonly property bool enabledBtn: !!(mediaCard.player && mediaCard.player.canGoNext)
                    implicitWidth: 32; implicitHeight: 32; radius: Theme.radiusControl
                    color: (enabledBtn && nextMa.containsMouse) ? Theme.cardHover : "transparent"
                    opacity: enabledBtn ? 1.0 : 0.35

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: Theme.iconFont; font.pixelSize: 15
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        id: nextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.enabledBtn
                        onClicked: mediaCard.player.next()
                    }
                }
            }
        }

        RowLayout {
            id: timelineRow
            visible: mediaCard.hasTimeline
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.bottomMargin: 12
            spacing: 8

            property bool dragging: false
            property real dragRatio: 0

            readonly property real liveRatio: {
                if (!mediaCard.hasTimeline) return 0
                return Math.max(0, Math.min(1, mediaCard.player.position / mediaCard.player.length))
            }
            readonly property real displayRatio: dragging ? dragRatio : liveRatio
            readonly property real displaySec: dragging
                ? (dragRatio * (mediaCard.player ? mediaCard.player.length : 0))
                : (mediaCard.player ? mediaCard.player.position : 0)

            Text {
                text: mediaCard.formatTime(timelineRow.displaySec)
                font.family: Theme.fontFamily; font.pixelSize: 10
                color: Theme.textTertiary
            }

            Item {
                id: scrubTrack
                Layout.fillWidth: true
                implicitHeight: 18

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 3; radius: 1.5
                    color: Theme.cardHover

                    Rectangle {
                        width: Math.max(0, Math.min(parent.width, parent.width * timelineRow.displayRatio))
                        height: parent.height; radius: 1.5
                        color: Theme.accent
                    }
                }

                Rectangle {
                    visible: mediaCard.canSeekNow && (scrubMa.containsMouse || timelineRow.dragging)
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(scrubTrack.width - width, scrubTrack.width * timelineRow.displayRatio - width / 2))
                    width: 12; height: 12; radius: 6
                    color: Theme.sliderThumbBg
                    border.width: 1; border.color: Theme.strokeOuter

                    Rectangle {
                        anchors.centerIn: parent
                        width: 6; height: 6; radius: 3
                        color: Theme.accent
                    }
                }

                MouseArea {
                    id: scrubMa
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: mediaCard.canSeekNow
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                    function ratioFor(mx) {
                        return Math.max(0, Math.min(1, mx / Math.max(1, width)))
                    }
                    onPressed: (m) => {
                        timelineRow.dragging = true
                        timelineRow.dragRatio = ratioFor(m.x)
                    }
                    onPositionChanged: (m) => {
                        if (timelineRow.dragging) timelineRow.dragRatio = ratioFor(m.x)
                    }
                    onReleased: {
                        if (timelineRow.dragging && mediaCard.player && mediaCard.canSeekNow) {
                            mediaCard.player.position = timelineRow.dragRatio * mediaCard.player.length
                        }
                        timelineRow.dragging = false
                    }
                    onCanceled: timelineRow.dragging = false
                }
            }

            Text {
                text: mediaCard.formatTime(mediaCard.player ? mediaCard.player.length : 0)
                font.family: Theme.fontFamily; font.pixelSize: 10
                color: Theme.textTertiary
            }
        }
    }
}

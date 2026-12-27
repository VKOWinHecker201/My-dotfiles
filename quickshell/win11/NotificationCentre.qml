import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "components"

Scope {
    id: notifScope
    required property var notifServer

    property var activeToasts: []
    property bool toastHasReply: {
        return activeToasts.some(n => n && n.hasInlineReply)
    }

    function resolveImage(src) {
        if (!src) return ""
        if (src.startsWith("/")) return "file://" + src
        return src
    }

    function removeToast(notif) {
        activeToasts = activeToasts.filter(n => n !== notif)
    }

    Connections {
        target: notifServer
        function onNotification(notif) {
            if (!notif.transient) {
                notif.tracked = true
            }
            if (ShellState.dndEnabled && notif.urgency !== NotificationUrgency.Critical) return

            ShellState.playSound(
                notif.urgency === NotificationUrgency.Critical ? "critical" : "notification",
                false
            )
            activeToasts = [notif, ...activeToasts.filter(n => n !== notif)].slice(0, 3)

            if (notif.urgency !== NotificationUrgency.Critical) {
                const ms = (notif.expireTimeout > 0)
                    ? Math.max(2500, Math.min(15000, Math.round(notif.expireTimeout * 1000)))
                    : 5500
                toastTimer.interval = ms
                toastTimer.restart()
            } else {
                toastTimer.stop()
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 5500
        onTriggered: {
            activeToasts = activeToasts.filter(n => n && n.urgency === NotificationUrgency.Critical)
        }
    }

    component RichNotifCard: Item {
        id: cardRoot
        required property var notif
        property bool isToast: false
        signal closedByUser()

        readonly property bool isCritical: notif && notif.urgency === NotificationUrgency.Critical
        readonly property string imgUrl: notif ? notifScope.resolveImage(notif.image) : ""
        readonly property var actionList: (notif && notif.actions) ? notif.actions : []

        implicitHeight: innerCol.implicitHeight + 24

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusCard
            color: cardRoot.isToast ? "transparent" : Theme.cardBg
            border.width: cardRoot.isToast ? 0 : 1
            border.color: cardRoot.isCritical ? "#CCEF4444" : Theme.divider
            clip: true

            Rectangle {
                visible: cardRoot.isCritical
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 6 }
                width: 3
                radius: 1.5
                color: "#EF4444"
            }

            ColumnLayout {
                id: innerCol
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: cardRoot.isCritical ? 16 : 12
                    rightMargin: 12
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    IconImage {
                        implicitSize: 16
                        source: Quickshell.iconPath(
                            cardRoot.notif ? cardRoot.notif.appIcon : "",
                            "dialog-information"
                        )
                    }

                    Text {
                        Layout.fillWidth: true
                        text: cardRoot.notif ? (cardRoot.notif.appName || "Notification") : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: cardRoot.isCritical ? "#F87171" : Theme.textSecondary
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        implicitWidth: 22; implicitHeight: 22; radius: Theme.radiusControl
                        color: disMa.containsMouse ? Theme.cardHover : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.family: Theme.iconFont; font.pixelSize: 12
                            color: Theme.textTertiary
                        }
                        MouseArea {
                            id: disMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: cardRoot.closedByUser()
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: cardRoot.notif ? (cardRoot.notif.summary || "") : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: cardRoot.notif ? (cardRoot.notif.body || "") : ""
                            textFormat: Text.PlainText
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textSecondary
                            wrapMode: Text.Wrap
                            maximumLineCount: cardRoot.isToast ? 3 : 5
                            elide: Text.ElideRight
                        }
                    }

                    ClippingRectangle {
                        visible: cardRoot.imgUrl.length > 0 && previewImg.status === Image.Ready
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: 56
                        implicitHeight: 56
                        radius: Theme.radiusControl + 2
                        color: Theme.thumbBg
                        border.width: 1
                        border.color: Theme.divider

                        Image {
                            id: previewImg
                            anchors.fill: parent
                            source: cardRoot.imgUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                        }
                    }
                }

                RowLayout {
                    visible: !!(cardRoot.notif && cardRoot.notif.hasInlineReply)
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: Theme.radiusControl
                        color: Theme.inputBg
                        border.width: 1
                        border.color: replyInput.activeFocus ? Theme.accent : Theme.strokeOuter

                        TextInput {
                            id: replyInput
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily; font.pixelSize: 12
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            clip: true

                            Keys.onReturnPressed: {
                                if (text.trim().length > 0 && cardRoot.notif) {
                                    cardRoot.notif.sendInlineReply(text)
                                    text = ""
                                    if (!cardRoot.notif.resident) notifScope.removeToast(cardRoot.notif)
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: (cardRoot.notif && cardRoot.notif.inlineReplyPlaceholder)
                                    ? cardRoot.notif.inlineReplyPlaceholder : "Type a reply..."
                                font: parent.font
                                color: Theme.textTertiary
                                visible: parent.text.length === 0
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 30; implicitHeight: 30; radius: Theme.radiusControl
                        color: sendMa.containsMouse ? Theme.accentHover : Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: "󰒊"
                            font.family: Theme.iconFont; font.pixelSize: 14
                            color: Theme.accentText
                        }
                        MouseArea {
                            id: sendMa
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                if (replyInput.text.trim().length > 0 && cardRoot.notif) {
                                    cardRoot.notif.sendInlineReply(replyInput.text)
                                    replyInput.text = ""
                                    if (!cardRoot.notif.resident) notifScope.removeToast(cardRoot.notif)
                                }
                            }
                        }
                    }
                }

                Flow {
                    visible: cardRoot.actionList.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: cardRoot.actionList
                        delegate: Rectangle {
                            required property var modelData
                            implicitWidth: Math.max(76, actLbl.implicitWidth + 20)
                            implicitHeight: 28
                            radius: Theme.radiusControl
                            color: actMa.containsMouse ? Theme.cardHover : Theme.inputBg
                            border.width: 1
                            border.color: Theme.strokeOuter

                            Text {
                                id: actLbl
                                anchors.centerIn: parent
                                text: modelData.text || modelData.identifier
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }

                            MouseArea {
                                id: actMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    modelData.invoke()
                                    if (cardRoot.notif && !cardRoot.notif.resident) {
                                        notifScope.removeToast(cardRoot.notif)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    PanelWindow {
        visible: activeToasts.length > 0 && !ShellState.notifOpen
        anchors { bottom: true; right: true }
        margins { bottom: 42; right: -6 }
        implicitWidth: 396
        implicitHeight: toastCol.implicitHeight + 36
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "win11-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: (visible && notifScope.toastHasReply)
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        ColumnLayout {
            id: toastCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 10

            Repeater {
                model: notifScope.activeToasts
                delegate: AcrylicSurface {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: toastCard.implicitHeight
                    cornerRadius: Theme.radiusCard
                    elevated: true

                    RichNotifCard {
                        id: toastCard
                        anchors.fill: parent
                        notif: modelData
                        isToast: true
                        onClosedByUser: notifScope.removeToast(modelData)
                    }
                }
            }
        }
    }

    PanelWindow {
        id: notifWin
        HyprlandFocusGrab {
            active: notifWin.visible
            windows: [ notifWin ]
            onCleared: { ShellState.notifOpen = false }
        }

        visible: ShellState.notifOpen
        anchors { bottom: true; right: true }
        margins { bottom: 42; right: -6 }
        implicitWidth: 396
        implicitHeight: 740
        color: "transparent"

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "win11-notif"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        property date viewDate: new Date()

        function calendarDays(dateObj) {
            const y = dateObj.getFullYear(), m = dateObj.getMonth()
            const firstWeekday = new Date(y, m, 1).getDay()
            const daysInMonth = new Date(y, m + 1, 0).getDate()
            const prevDays = new Date(y, m, 0).getDate()
            const cells = []
            for (let i = firstWeekday - 1; i >= 0; i--)
                cells.push({ day: prevDays - i, current: false })
            for (let d = 1; d <= daysInMonth; d++)
                cells.push({ day: d, current: true })
            while (cells.length < 42)
                cells.push({ day: cells.length - firstWeekday - daysInMonth + 1, current: false })
            return cells
        }

        ColumnLayout {
            anchors { fill: parent; margins: 18 }
            spacing: 12

            AcrylicSurface {
                Layout.fillWidth: true
                Layout.fillHeight: true
                elevated: true

                ColumnLayout {
                    anchors { fill: parent; margins: 16 }
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Notifications"
                            font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        Item { Layout.fillWidth: true }

                        Rectangle {
                            implicitWidth: 28; implicitHeight: 26; radius: Theme.radiusControl
                            color: ShellState.dndEnabled ? Theme.accent : Theme.cardBg
                            Text {
                                anchors.centerIn: parent
                                text: "󰂛"
                                font.family: Theme.iconFont; font.pixelSize: 13
                                color: ShellState.dndEnabled ? Theme.accentText : Theme.textPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
                            }
                        }

                        Rectangle {
                            implicitWidth: clearTxt.implicitWidth + 16; implicitHeight: 26
                            radius: Theme.radiusControl
                            color: clrMa.containsMouse ? Theme.cardHover : Theme.cardBg
                            Text {
                                id: clearTxt
                                anchors.centerIn: parent
                                text: "Clear all"
                                font.family: Theme.fontFamily; font.pixelSize: 11
                                color: Theme.textPrimary
                            }
                            MouseArea {
                                id: clrMa
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    const all = [...notifServer.trackedNotifications.values]
                                    for (let n of all) n.dismiss()
                                    notifScope.activeToasts = []
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: notifServer.trackedNotifications.values.length === 0

                        Text {
                            anchors.centerIn: parent
                            text: "No new notifications"
                            font.family: Theme.fontFamily; font.pixelSize: 13
                            color: Theme.textTertiary
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: notifServer.trackedNotifications.values.length > 0
                        clip: true
                        spacing: 8
                        model: notifServer.trackedNotifications

                        delegate: RichNotifCard {
                            required property var modelData
                            width: ListView.view.width
                            notif: modelData
                            isToast: false
                            onClosedByUser: {
                                notifScope.removeToast(modelData)
                                modelData.dismiss()
                            }
                        }
                    }
                }
            }

            AcrylicSurface {
                Layout.fillWidth: true
                Layout.preferredHeight: 364
                elevated: true

                ColumnLayout {
                    anchors { fill: parent; margins: 16 }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: Qt.formatDate(notifWin.viewDate, "MMMM yyyy")
                            font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        Item { Layout.fillWidth: true }

                        Repeater {
                            model: [ { icon: "󰅃", delta: -1 }, { icon: "󰅀", delta: 1 } ]
                            delegate: Rectangle {
                                required property var modelData
                                implicitWidth: 28; implicitHeight: 28; radius: Theme.radiusControl
                                color: navMa.containsMouse ? Theme.cardHover : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.family: Theme.iconFont; font.pixelSize: 14
                                    color: Theme.textPrimary
                                }
                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: notifWin.viewDate = new Date(
                                        notifWin.viewDate.getFullYear(),
                                        notifWin.viewDate.getMonth() + modelData.delta, 1
                                    )
                                }
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 7
                        Repeater {
                            model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
                            Text {
                                required property string modelData
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: Theme.textSecondary
                            }
                        }
                    }

                    GridLayout {
                        id: calDaysGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 7
                        rowSpacing: 4
                        columnSpacing: 4

                        readonly property date today: new Date()
                        readonly property bool isCurrentMonth:
                            notifWin.viewDate.getFullYear() === today.getFullYear() &&
                            notifWin.viewDate.getMonth() === today.getMonth()

                        Repeater {
                            model: notifWin.calendarDays(notifWin.viewDate)
                            delegate: Item {
                                required property var modelData
                                readonly property bool isToday:
                                    calDaysGrid.isCurrentMonth && modelData.current && modelData.day === calDaysGrid.today.getDate()

                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 30; height: 30; radius: 15
                                    color: isToday ? Theme.accent : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.day
                                        font.family: Theme.fontFamily; font.pixelSize: 12
                                        font.weight: isToday ? Font.Bold : Font.Normal
                                        color: isToday ? Theme.accentText
                                             : (modelData.current ? Theme.textPrimary : Theme.textTertiary)
                                    }
                                }
                            }
                        }
                    }

                    // --- WINDOWS 11 CALENDAR FOCUS SESSIONS BAR ---
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        implicitHeight: 1
                        color: Theme.divider
                    }

                    // State A: Idle Focus Session Picker (- 30 mins + | Break | Focus)
                    RowLayout {
                        visible: !ShellState.focusActive
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        spacing: 6

                        FluentButton {
                            variant: "subtle"
                            icon: "󰍴"
                            iconSize: 13
                            implicitWidth: 28; implicitHeight: 28
                            tooltip: "Decrease 5 mins"
                            onClicked: ShellState.adjustFocusDuration(-5)
                        }

                        Text {
                            text: ShellState.focusDurationMin + " mins"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.textPrimary
                        }

                        FluentButton {
                            variant: "subtle"
                            icon: "󰐕"
                            iconSize: 13
                            implicitWidth: 28; implicitHeight: 28
                            tooltip: "Increase 5 mins"
                            onClicked: ShellState.adjustFocusDuration(5)
                        }

                        Item { Layout.fillWidth: true }

                        FluentButton {
                            variant: "subtle"
                            text: "5m break"
                            implicitHeight: 30
                            pixelSize: 11
                            tooltip: "Start a 5-minute break timer"
                            onClicked: ShellState.startBreakSession(5)
                        }

                        FluentButton {
                            variant: "accent"
                            icon: "󰐊"
                            text: "Focus"
                            implicitHeight: 30
                            pixelSize: 12
                            tooltip: ShellState.focusAutoDnd ? "Start Focus session (enables DND)" : "Start Focus session"
                            onClicked: ShellState.startFocusSession()
                        }
                    }

                    // State B: Active Focus / Break Countdown Strip
                    RowLayout {
                        visible: ShellState.focusActive
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        spacing: 10

                        FluentProgressRing {
                            indeterminate: false
                            running: false
                            implicitWidth: 24
                            implicitHeight: 24
                            strokeWidth: 3.0
                            value: ShellState.focusTotalSec > 0
                                ? (1.0 - (ShellState.focusRemainingSec / ShellState.focusTotalSec))
                                : 0
                            ringColor: ShellState.focusOnBreak ? "#34D399" : Theme.accent
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                text: ShellState.formatFocusRemaining()
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.SemiBold
                                color: Theme.textPrimary
                            }
                            Text {
                                text: ShellState.focusPaused
                                    ? "Paused"
                                    : (ShellState.focusOnBreak ? "Short break"
                                       : (ShellState.dndEnabled ? "Focusing  •  DND on" : "Focusing"))
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: ShellState.focusOnBreak ? "#34D399" : Theme.accent
                            }
                        }

                        FluentButton {
                            icon: ShellState.focusPaused ? "󰐊" : "󰏤"
                            implicitWidth: 30; implicitHeight: 30
                            tooltip: ShellState.focusPaused ? "Resume" : "Pause"
                            onClicked: ShellState.togglePauseFocus()
                        }

                        FluentButton {
                            variant: "destructive"
                            icon: "󰓛"
                            implicitWidth: 30; implicitHeight: 30
                            tooltip: "End session"
                            onClicked: ShellState.stopFocusSession()
                        }
                    }
                }
            }
        }
    }
}

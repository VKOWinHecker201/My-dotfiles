import QtQuick
import ".."

Item {
    id: ring

    property bool running: true
    property bool indeterminate: true
    property real value: 0.0              // 0.0 - 1.0 when indeterminate === false
    property real strokeWidth: 2.5
    property color ringColor: Theme.accent
    property color trackColor: Theme.cardHover

    implicitWidth: 18
    implicitHeight: 18

    property real _rotAngle: 0
    property real _sweepDeg: 110

    NumberAnimation on _rotAngle {
        running: ring.visible && ring.running && ring.indeterminate
        from: 0
        to: 360
        duration: 950
        loops: Animation.Infinite
    }

    SequentialAnimation on _sweepDeg {
        running: ring.visible && ring.running && ring.indeterminate
        loops: Animation.Infinite
        NumberAnimation { from: 55; to: 235; duration: 750; easing.type: Easing.InOutCubic }
        NumberAnimation { from: 235; to: 55; duration: 750; easing.type: Easing.InOutCubic }
    }

    on_RotAngleChanged: canvas.requestPaint()
    on_SweepDegChanged: canvas.requestPaint()
    onValueChanged: canvas.requestPaint()
    onRingColorChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onVisibleChanged: if (visible) canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const cx = width / 2
            const cy = height / 2
            const r = Math.max(1, Math.min(cx, cy) - ring.strokeWidth)

            ctx.lineWidth = ring.strokeWidth
            ctx.lineCap = "round"

            // Subtle background track (shown for determinate rings)
            if (!ring.indeterminate) {
                ctx.beginPath()
                ctx.strokeStyle = ring.trackColor.toString()
                ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                ctx.stroke()
            }

            // Active arc
            const startRad = ring.indeterminate
                ? ((ring._rotAngle - 90) * Math.PI / 180)
                : (-Math.PI / 2)
            const sweepRad = ring.indeterminate
                ? (ring._sweepDeg * Math.PI / 180)
                : (Math.max(0, Math.min(1, ring.value)) * Math.PI * 2)

            if (sweepRad > 0.01) {
                ctx.beginPath()
                ctx.strokeStyle = ring.ringColor.toString()
                ctx.arc(cx, cy, r, startRad, startRad + sweepRad, false)
                ctx.stroke()
            }
        }
    }
}

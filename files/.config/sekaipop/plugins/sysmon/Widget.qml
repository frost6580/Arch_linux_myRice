import QtQuick
import Quickshell.Io

// System monitor card: CPU, RAM, swap, CPU temperature and the root disk, in the
// shell's own colours (host.theme). Reads /proc and /sys only while host.working.
Item {
    id: root
    property var host
    readonly property var mt: host ? host.theme : null

    implicitWidth: 290
    implicitHeight: col.implicitHeight

    property real cpu: 0
    property var prevCpu: null
    property real memUsed: 0
    property real memTotal: 1
    property real swapUsed: 0
    property real swapTotal: 1
    property real temp: -1
    property real diskUsed: 0
    property real diskTotal: 1

    function gib(kb) { return (kb / 1048576).toFixed(1) }

    FileView { id: statFile; path: "/proc/stat"; blockLoading: true }
    FileView { id: memFile; path: "/proc/meminfo"; blockLoading: true }
    // The CPU package sensor (x86_pkg_temp), found once; zone0 until then.
    property string tempPath: "/sys/class/thermal/thermal_zone0/temp"
    FileView { id: tempFile; path: root.tempPath; blockLoading: true; printErrors: false }
    Process {
        running: true
        command: ["sh", "-c", "for z in /sys/class/thermal/thermal_zone*; do [ \"$(cat $z/type)\" = x86_pkg_temp ] && echo $z/temp && break; done"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) root.tempPath = p } }
    }

    function sample() {
        statFile.reload(); memFile.reload(); tempFile.reload()
        const line = String(statFile.text()).split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
        if (line.length >= 4) {
            const idle = line[3] + (line[4] || 0)
            const total = line.reduce((a, b) => a + b, 0)
            if (root.prevCpu) {
                const dt = total - root.prevCpu.total, di = idle - root.prevCpu.idle
                if (dt > 0) root.cpu = Math.max(0, Math.min(1, 1 - di / dt))
            }
            root.prevCpu = { total: total, idle: idle }
        }
        const m = {}
        for (const l of String(memFile.text()).split("\n")) {
            const p = l.split(/:\s+/)
            if (p.length === 2) m[p[0]] = parseInt(p[1])
        }
        if (m.MemTotal) {
            root.memTotal = m.MemTotal
            root.memUsed = m.MemTotal - (m.MemAvailable || 0)
            root.swapTotal = Math.max(1, m.SwapTotal || 0)
            root.swapUsed = (m.SwapTotal || 0) - (m.SwapFree || 0)
        }
        const t = parseInt(String(tempFile.text()).trim())
        root.temp = isNaN(t) ? -1 : t / 1000
    }

    Timer {
        interval: 1500
        running: !!root.host && root.host.working
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    Process {
        id: df
        command: ["df", "-k", "--output=used,size", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.trim().split("\n").pop().trim().split(/\s+/).map(Number)
                if (r.length === 2 && r[1] > 0) { root.diskUsed = r[0]; root.diskTotal = r[1] }
            }
        }
    }
    Timer {
        interval: 60000
        running: !!root.host && root.host.working
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }

    readonly property color ink: root.mt ? root.mt.colBorder : "#1b2a6b"
    readonly property real line: root.mt ? root.mt.borderWidth : 3
    readonly property real drop: root.mt ? root.mt.shadowOffset : 4
    readonly property string font: root.mt ? root.mt.fontFamily : ""

    // a candy plate: navy outline, hard drop shadow (like the shell's pills)
    component Plate: Item {
        id: plate
        property color fill: "white"
        property real r: 12
        default property alias content: inner.data
        Rectangle {
            x: root.drop; y: root.drop
            width: plate.width; height: plate.height
            radius: plate.r
            color: root.ink
        }
        Rectangle {
            id: face
            width: plate.width; height: plate.height
            radius: plate.r
            color: plate.fill
            border.width: root.line
            border.color: root.ink
            Item { id: inner; anchors.fill: parent; anchors.margins: root.line + 6 }
        }
    }

    // one stat tile: label, big value, a little bar
    component Tile: Plate {
        id: tile
        property string label: ""
        property string value: ""
        property string unit: ""
        property real frac: 0
        width: (col.width - 10 - root.drop) / 2
        height: 60
        // pale glass in every mode (chipFill is the navy itself in Dark, which hid the text)
        fill: root.mt ? Qt.tint("#ffffff", Qt.rgba(root.mt.accentMint.r, root.mt.accentMint.g, root.mt.accentMint.b, 0.22)) : "#eef"
        Text {
            text: tile.label
            color: root.ink
            font.family: root.font
            font.pixelSize: 10
            font.weight: Font.ExtraBold
            font.letterSpacing: 1.3
        }
        Row {
            y: 11
            spacing: 3
            Text {
                text: tile.value
                color: root.ink
                font.family: root.font
                font.pixelSize: 20
                font.weight: Font.Black
            }
            Text {
                anchors.baseline: parent.children[0].baseline
                text: tile.unit
                color: root.ink
                opacity: 0.7
                font.family: root.font
                font.pixelSize: 11
                font.weight: Font.Bold
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 8
            radius: 4
            color: "white"
            border.width: 2
            border.color: root.ink
            Rectangle {
                x: 2; y: 2
                height: parent.height - 4
                width: Math.max(height, (parent.width - 4) * Math.max(0, Math.min(1, tile.frac)))
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.mt ? root.mt.accentMint : "#7fe" }
                    GradientStop { position: 1; color: root.mt ? root.mt.accentCyan : "#0df" }
                }
                Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutBack } }
            }
        }
    }

    Column {
        id: col
        width: root.implicitWidth
        spacing: 10

        // ===== banner: the CPU, big, on the accent gradient =====
        Item {
            width: col.width
            height: 86
            Rectangle {
                x: root.drop; y: root.drop
                width: parent.width - root.drop; height: parent.height - root.drop
                radius: 14
                color: root.ink
            }
            Rectangle {
                id: banner
                width: parent.width - root.drop; height: parent.height - root.drop
                radius: 14
                border.width: root.line
                border.color: root.ink
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.mt ? root.mt.accentMint : "#9ff6ff" }
                    GradientStop { position: 1; color: root.mt ? root.mt.accentCyan : "#00d4ff" }
                }
                clip: true

                // scattered diamonds, the shell's motif
                Repeater {
                    model: [[0.52, 0.18, 9], [0.64, 0.62, 7], [0.46, 0.7, 6], [0.58, 0.38, 5], [0.70, 0.22, 6]]
                    Rectangle {
                        required property var modelData
                        x: banner.width * modelData[0]; y: banner.height * modelData[1]
                        width: modelData[2]; height: modelData[2]
                        rotation: 45
                        color: "white"
                        border.width: 1.5
                        border.color: root.ink
                    }
                }

                Text {
                    x: 14; y: 10
                    text: "SYSTEM"
                    color: root.ink
                    font.family: root.font
                    font.pixelSize: 11
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 1.6
                }
                Row {
                    x: 12; y: 24
                    spacing: 4
                    Text {
                        id: cpuBig
                        text: Math.round(root.cpu * 100)
                        color: "white"
                        style: Text.Outline
                        styleColor: root.ink
                        font.family: root.font
                        font.pixelSize: 46
                        font.weight: Font.Black
                    }
                    Text {
                        anchors.baseline: cpuBig.baseline
                        text: "% CPU"
                        color: root.ink
                        font.family: root.font
                        font.pixelSize: 14
                        font.weight: Font.ExtraBold
                    }
                }

                // round gauge on the right: the CPU temperature
                Item {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 62; height: 62
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: root.ink
                    }
                    Canvas {
                        id: ring
                        anchors.fill: parent
                        anchors.margins: 4
                        property real frac: root.temp < 0 ? 0 : Math.max(0, Math.min(1, (root.temp - 30) / 70))
                        onFracChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d")
                            c.reset()
                            const r = width / 2 - 4
                            c.lineWidth = 6
                            c.strokeStyle = Qt.rgba(1, 1, 1, 0.25)
                            c.beginPath(); c.arc(width / 2, height / 2, r, 0, Math.PI * 2); c.stroke()
                            c.strokeStyle = root.mt ? root.mt.accentMint : "#9ff6ff"
                            c.lineCap = "round"
                            c.beginPath(); c.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac); c.stroke()
                        }
                    }
                    Column {
                        anchors.centerIn: parent
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.temp < 0 ? "—" : Math.round(root.temp) + "°"
                            color: "white"
                            font.family: root.font
                            font.pixelSize: 15
                            font.weight: Font.Black
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "TEMP"
                            color: root.mt ? root.mt.accentMint : "#9ff6ff"
                            font.family: root.font
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }
                }
            }
        }

        // ===== the tiles =====
        Grid {
            columns: 2
            spacing: 10
            Tile { label: "MEMORY"; value: root.gib(root.memUsed); unit: "/ " + root.gib(root.memTotal) + " GiB"; frac: root.memUsed / root.memTotal }
            Tile { label: "SWAP"; value: root.gib(root.swapUsed); unit: "/ " + root.gib(root.swapTotal) + " GiB"; frac: root.swapUsed / root.swapTotal }
            Tile { label: "DISK /"; value: Math.round(root.diskUsed / root.diskTotal * 100); unit: "% used"; frac: root.diskUsed / root.diskTotal }
            Tile { label: "RAM FREE"; value: root.gib(root.memTotal - root.memUsed); unit: "GiB"; frac: 1 - root.memUsed / root.memTotal }
        }
    }
}

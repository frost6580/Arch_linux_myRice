import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// The status pill's quick popup (Wi-Fi / Bluetooth / speaker): the three switches you
// reach for most, right under the bar, in the same pop card language as the Battery and
// Weather popups. Two big toggle tiles and a volume slider; "More" opens the full Quick
// Panel (the phone) for network lists, devices and everything else.
//
// `source` is shell.qml's QuickSource (the same state the Quick Panel shows). It only
// polls while something holds it `active`, so this popup counts itself in `popupUsers`.
SekaiPopup {
    id: root

    required property var source
    signal moreRequested()

    contentWidth: 300
    contentHeight: stack.implicitHeight + 28

    readonly property var mt: Theme

    onOpenChanged: {
        if (!root.source)
            return
        root.source.popupUsers += root.open ? 1 : -1
        if (root.open)
            root.source.refresh()
    }

    // ===== a pop toggle tile =====
    component Tile: Item {
        id: tile
        property string icon: ""
        property string label: ""
        property string detail: ""
        property bool on: false
        signal toggled()

        width: (stack.width - 10) / 2
        height: 86

        Rectangle {
            x: Theme.shadowOffset; y: Theme.shadowOffset
            width: parent.width - Theme.shadowOffset; height: parent.height - Theme.shadowOffset
            radius: 16
            color: Theme.colBorder
        }
        Rectangle {
            id: face
            width: parent.width - Theme.shadowOffset; height: parent.height - Theme.shadowOffset
            y: area.pressed ? 2 : 0
            x: area.pressed ? 2 : 0
            radius: 16
            border.width: 2
            border.color: Theme.colBorder
            color: tile.on ? "transparent" : Theme.pSurface
            gradient: tile.on ? litFill : null
            Behavior on x { NumberAnimation { duration: 80 } }
            Behavior on y { NumberAnimation { duration: 80 } }

            Gradient {
                id: litFill
                GradientStop { position: 0; color: Theme.accentMint }
                GradientStop { position: 1; color: Theme.accentCyan }
            }

            // the round icon badge
            Rectangle {
                x: 10; y: 10
                width: 32; height: 32
                radius: 16
                color: tile.on ? "white" : Theme.pSurfaceHover
                border.width: 2
                border.color: Theme.colBorder
                MaterialIcon {
                    anchors.centerIn: parent
                    name: tile.icon
                    size: 18
                    color: Theme.colBorder
                }
            }
            // ON / OFF chip
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 14
                width: 38; height: 20
                radius: 10
                color: tile.on ? Theme.colBorder : "transparent"
                border.width: 2
                border.color: Theme.colBorder
                Text {
                    anchors.centerIn: parent
                    text: tile.on ? "ON" : "OFF"
                    color: tile.on ? "white" : Theme.colBorder
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Black
                }
            }
            Text {
                x: 12; y: 48
                width: parent.width - 24
                text: tile.label
                color: Theme.colBorder
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.ExtraBold
            }
            Text {
                x: 12; y: 64
                width: parent.width - 24
                elide: Text.ElideRight
                text: tile.detail
                color: Theme.colBorder
                opacity: 0.75
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.toggled()
        }
    }

    Column {
        id: stack
        x: 14; y: 14
        width: root.contentWidth - 28
        spacing: 12

        SectionTab { text: "quick" }

        Row {
            spacing: 10
            Tile {
                icon: root.source && root.source.networkKind === "ethernet" ? "lan" : "wifi"
                label: "Wi-Fi"
                on: !!root.source && root.source.networkOn
                detail: root.source ? (root.source.wifiName !== "" ? root.source.wifiName : (root.source.networkOn ? "not connected" : "off")) : ""
                onToggled: if (root.source) root.source.toggleNetwork()
            }
            Tile {
                visible: false   // Bluetooth is not used on this machine
                icon: "bluetooth"
                label: "Bluetooth"
                on: !!root.source && root.source.bluetoothOn
                detail: root.source ? (root.source.bluetoothDevice !== "" ? root.source.bluetoothDevice : (root.source.bluetoothOn ? "no device" : "off")) : ""
                onToggled: if (root.source) root.source.toggleBluetooth()
            }
        }

        // ===== volume =====
        Item {
            id: vol
            width: stack.width
            height: 54
            readonly property bool muted: !!root.source && !root.source.speakerOn
            property bool dragging: false
            property real dragValue: 0
            readonly property real shown: vol.dragging ? vol.dragValue : (root.source ? root.source.speakerVolume : 0)

            Rectangle {
                x: Theme.shadowOffset; y: Theme.shadowOffset
                width: parent.width - Theme.shadowOffset; height: parent.height - Theme.shadowOffset
                radius: 16
                color: Theme.colBorder
            }
            Rectangle {
                width: parent.width - Theme.shadowOffset; height: parent.height - Theme.shadowOffset
                radius: 16
                color: Theme.pSurface
                border.width: 2
                border.color: Theme.colBorder

                // mute button
                Rectangle {
                    id: muteBtn
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34; height: 34
                    radius: 17
                    color: vol.muted ? Theme.pSurfaceHover : Theme.accentMint
                    border.width: 2
                    border.color: Theme.colBorder
                    MaterialIcon {
                        anchors.centerIn: parent
                        name: vol.muted ? "volume_off" : (vol.shown < 35 ? "volume_down" : "volume_up")
                        size: 18
                        color: Theme.colBorder
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.source) root.source.toggleSpeaker()
                    }
                }

                // the track
                Item {
                    id: track
                    anchors.left: muteBtn.right
                    anchors.leftMargin: 12
                    anchors.right: pct.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 26

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 12
                        radius: 6
                        color: "white"
                        border.width: 2
                        border.color: Theme.colBorder
                        Rectangle {
                            x: 2; y: 2
                            height: parent.height - 4
                            width: Math.max(height, (parent.width - 4) * Math.min(1, vol.shown / 100))
                            radius: height / 2
                            opacity: vol.muted ? 0.4 : 1
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.accentMint }
                                GradientStop { position: 1; color: Theme.accentCyan }
                            }
                        }
                    }
                    // the knob: a diamond, the shell's motif
                    Rectangle {
                        x: track.width * Math.min(1, vol.shown / 100) - width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16
                        rotation: 45
                        color: "white"
                        border.width: 2
                        border.color: Theme.colBorder
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        function valueAt(mx) { return Math.round(Math.max(0, Math.min(1, (mx - 6) / track.width)) * 100) }
                        onPressed: (m) => { vol.dragging = true; vol.dragValue = valueAt(m.x) }
                        onPositionChanged: (m) => { if (pressed) vol.dragValue = valueAt(m.x) }
                        onReleased: (m) => {
                            vol.dragValue = valueAt(m.x)
                            if (root.source) root.source.setSpeakerVolume(vol.dragValue)
                            vol.dragging = false
                        }
                        onWheel: (w) => {
                            if (root.source)
                                root.source.setSpeakerVolume(Math.max(0, Math.min(100, root.source.speakerVolume + (w.angleDelta.y > 0 ? 5 : -5))))
                        }
                    }
                }
                Text {
                    id: pct
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(vol.shown) + "%"
                    color: Theme.colBorder
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Black
                }
            }
        }

        // ===== the full panel, for lists and the rest =====
        Text {
            anchors.right: parent.right
            text: "MORE SETTINGS  ›"
            color: Theme.colBorder
            opacity: moreArea.containsMouse ? 1 : 0.65
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.weight: Font.ExtraBold
            font.letterSpacing: 1
            MouseArea {
                id: moreArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.moreRequested()
            }
        }
    }
}

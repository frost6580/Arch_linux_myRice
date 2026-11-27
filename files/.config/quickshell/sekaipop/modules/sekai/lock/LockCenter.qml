import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// The "center" lockscreen (lock.style = center): laid out like a desktop OS sign-in
// screen. The wallpaper as it is, the time and date at the top, and in the middle the
// user's picture, name and the password pill, all in the shell's pop language (navy
// outlines, hard flat shadows, the theme's accent gradient) over a light glass wash.
//
// The picture is ~/.local/share/sekaipop/lock-avatar.png (falls back to an initial).
// Keys go to the shared LockContext exactly as in LockCalendar.qml.
Item {
    id: root

    required property var context
    property real uiScale: 1
    property string screenName: ""

    readonly property string wallpaperFile: WallpaperService.lockImagePathFor(root.screenName)
    readonly property bool wallpaperReady: wallpaper.status !== Image.Loading

    readonly property real u: Math.max(0.55, root.height / 1080) * root.uiScale
    function px(n) { return Math.round(n * root.u) }

    // Pop aqua: this look's own light-blue palette (not the theme's).
    readonly property color ink: "#1d5f99"
    readonly property color paper: "#f3fcff"
    readonly property color aquaA: "#7fe3ff"
    readonly property color aquaB: "#2fb2f5"
    readonly property color aquaSoft: "#c9f3ff"
    readonly property color popPink: "#ff6fae"
    readonly property int line: Math.max(2, root.px(3))
    readonly property int drop: Math.max(3, root.px(6))
    readonly property bool failed: root.context.failureText !== ""
    readonly property string userName: Quickshell.env("USER") || "user"
    readonly property string avatarPath: Quickshell.env("HOME") + "/.local/share/sekaipop/lock-avatar.png"

    focus: true

    // ===== lock / unlock transition =====
    // The desktop and the lockscreen share the same wallpaper, so the hand-off is just:
    // locking   = the picture comes into focus and the UI floats in,
    // unlocking = the UI melts away while everything blurs, and LockRing's fade
    //             (same length) dissolves it into the real desktop underneath.
    // 1 = fully the lockscreen, 0 = gone.
    property real reveal: LockState.phase === "locking" ? 0 : 1
    readonly property int transMs: Math.max(500, LockState.ringMs)
    NumberAnimation {
        id: revealIn
        target: root; property: "reveal"; to: 1
        duration: root.transMs; easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: revealOut
        target: root; property: "reveal"; to: 0
        duration: Math.round(root.transMs * 0.8); easing.type: Easing.OutCubic
    }
    Connections {
        target: LockState
        function onPhaseChanged() {
            if (LockState.phase === "unlocking") { revealIn.stop(); revealOut.restart() }
            else if (LockState.phase === "locked") { revealOut.stop(); if (root.reveal < 1 && !revealIn.running) revealIn.restart() }
        }
    }
    Component.onCompleted: {
        root.forceActiveFocus()
        if (root.reveal < 1)
            revealIn.restart()
    }
    layer.enabled: root.reveal < 0.999
    layer.effect: MultiEffect {
        blurEnabled: true
        blurMax: 64
        blur: 1 - root.reveal
        autoPaddingEnabled: false
    }

    // The eye button next to the field: show what is typed instead of the dots. Starts
    // hidden on every lock (this look is built fresh each time the screen locks).
    property bool showPassword: false

    readonly property string greeting: {
        const h = clock.date.getHours()
        return h < 5 ? "GOOD NIGHT" : h < 11 ? "GOOD MORNING" : h < 17 ? "GOOD AFTERNOON" : h < 22 ? "GOOD EVENING" : "GOOD NIGHT"
    }

    // Caps Lock: read the keyboard LED (cheap, only while this look exists).
    property bool capsOn: false
    Process {
        id: capsProc
        command: ["sh", "-c", "cat /sys/class/leds/*::capslock/brightness 2>/dev/null | sort -r | head -1"]
        stdout: StdioCollector { id: capsOut; onStreamFinished: root.capsOn = capsOut.text.trim() !== "" && capsOut.text.trim() !== "0" }
    }
    Timer {
        interval: 400; repeat: true; running: true; triggeredOnStart: true
        onTriggered: if (!capsProc.running) capsProc.running = true
    }

    BatterySource { id: battery }
    MediaSource { id: media }

    // ===== keyboard (same rules as LockCalendar.qml) =====
    Keys.onPressed: event => {
        root.context.ctrlHeld = event.key === Qt.Key_Control || (event.modifiers & Qt.ControlModifier) !== 0
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (event.modifiers & Qt.ControlModifier)
                root.context.sleep()
            else
                root.context.tryUnlock()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
            root.context.selectAll()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Delete) {
            if (root.context.allSelected)
                root.context.backspace()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Backspace) {
            if (event.modifiers & Qt.ControlModifier)
                root.context.clearText()
            else
                root.context.backspace()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Escape
            || (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) {
            root.context.clearText()
            event.accepted = true
            return
        }
        const t = event.text
        if (t.length > 0 && t.charCodeAt(0) >= 32 && t.charCodeAt(0) !== 127) {
            root.context.typeText(t)
            event.accepted = true
        }
    }
    Keys.onReleased: event => {
        root.context.ctrlHeld = event.key !== Qt.Key_Control && (event.modifiers & Qt.ControlModifier) !== 0
    }
    onActiveFocusChanged: if (!root.activeFocus) root.context.ctrlHeld = false

    MouseArea {
        anchors.fill: parent
        onPressed: root.forceActiveFocus()
    }
    Connections {
        target: root.context
        function onFocusRequested() { root.forceActiveFocus() }
        function onResumed() { clock.enabled = false; clock.enabled = true }
    }

    // ===== the picture, as it is =====
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.aquaSoft }
            GradientStop { position: 1; color: root.aquaB }
        }
    }
    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.wallpaperFile !== "" ? "file://" + root.wallpaperFile : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(root.width, root.height)
    }
    // a light-blue wash, deeper at the bottom so the white type reads
    Rectangle {
        opacity: root.reveal
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.62, 0.92, 1.0, 0.22) }
            GradientStop { position: 0.5; color: Qt.rgba(0.45, 0.85, 1.0, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(0.10, 0.45, 0.78, 0.42) }
        }
    }

    // pop bubbles drifting up behind everything
    Repeater {
        model: SettingsService.get("lock.animations") === false ? 0 : 14
        Rectangle {
            id: bubble
            required property int index
            readonly property real seed: ((index * 7919) % 97) / 97
            width: root.px(18 + (index * 37) % 60); height: width
            radius: width / 2
            opacity: root.reveal
            x: root.width * ((index * 0.137 + 0.05) % 1)
            color: Qt.rgba(1, 1, 1, 0.10 + 0.12 * bubble.seed)
            border.width: Math.max(2, root.px(2.5))
            border.color: Qt.rgba(0.75, 0.95, 1, 0.75)
            Rectangle {   // the shine
                x: parent.width * 0.22; y: parent.height * 0.18
                width: parent.width * 0.26; height: width
                radius: width / 2
                color: Qt.rgba(1, 1, 1, 0.85)
            }
            NumberAnimation on y {
                from: root.height + bubble.height
                to: -bubble.height * 2
                duration: 14000 + bubble.seed * 12000
                loops: Animation.Infinite
                running: true
            }
            Component.onCompleted: y = root.height * bubble.seed
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // ===== time and date, top centre =====
    Column {
        opacity: root.reveal
        scale: 0.94 + 0.06 * root.reveal
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.px(90)
        spacing: root.px(2)
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(clock.date, "HH:mm")
            color: "white"
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: root.aquaB
                shadowBlur: 0
                shadowHorizontalOffset: root.px(6)
                shadowVerticalOffset: root.px(6)
            }
            style: Text.Outline
            styleColor: root.ink
            font.family: Theme.fontFamily
            font.pixelSize: root.px(120)
            font.weight: Font.Black
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale("en_US").toString(clock.date, "dddd, MMMM d").toUpperCase()
            color: "white"
            style: Text.Outline
            styleColor: root.ink
            font.family: Theme.fontFamily
            font.pixelSize: root.px(30)
            font.weight: Font.ExtraBold
        }
    }

    // ===== the user, centre =====
    Column {
        opacity: root.reveal
        scale: 0.94 + 0.06 * root.reveal
        id: who
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.px(110)
        spacing: root.px(18)

        // the round picture: white ring, navy outline, hard shadow
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.px(176); height: width
            Rectangle {
                x: root.drop; y: root.drop
                width: parent.width; height: width
                radius: width / 2
                color: root.ink
            }
            Rectangle {
                id: ringFace
                width: parent.width; height: width
                radius: width / 2
                color: "white"
                border.width: root.line
                border.color: root.ink
                // the theme's accent ring inside the white one
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: root.px(7)
                    radius: width / 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.aquaA }
                        GradientStop { position: 1; color: root.aquaB }
                    }
                }
                Item {
                    id: avatarClip
                    anchors.fill: parent
                    anchors.margins: root.px(13)
                    // round crop: the picture masked by a circle (MultiEffect, like the dock's keys)
                    Image {
                        id: avatar
                        anchors.fill: parent
                        source: "file://" + root.avatarPath
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        sourceSize: Qt.size(512, 512)
                        visible: status === Image.Ready
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: avatarMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }
                    }
                    Item {
                        id: avatarMask
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "black"
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: avatar.status !== Image.Ready
                        text: root.userName.charAt(0).toUpperCase()
                        color: root.ink
                        font.family: Theme.fontFamily
                        font.pixelSize: root.px(70)
                        font.weight: Font.Black
                    }
                }
            }
        }

        // the name, on a little navy plate
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: nameText.implicitWidth + root.px(36)
            height: root.px(42)
            radius: height / 2
            border.width: root.line
            border.color: root.ink
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: root.aquaB }
                GradientStop { position: 1; color: root.aquaA }
            }
            Text {
                id: nameText
                anchors.centerIn: parent
                text: root.greeting + ", " + root.userName.toUpperCase()
                color: "white"
                style: Text.Outline
                styleColor: root.ink
                font.family: Theme.fontFamily
                font.pixelSize: root.px(22)
                font.weight: Font.ExtraBold
                font.letterSpacing: 1
            }
        }

        // the password pill: white field with the dots + the accent arrow key
        Item {
            id: pwRow
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.px(420)
            height: root.px(64)
            transform: Translate { id: shake; x: 0 }

            Rectangle {
                x: root.drop; y: root.drop
                width: parent.width; height: parent.height
                radius: height / 2
                color: root.ink
            }
            Rectangle {
                id: field
                width: parent.width; height: parent.height
                radius: height / 2
                color: root.paper
                border.width: root.line
                border.color: root.failed ? root.popPink : root.ink

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: root.px(28)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.context.currentText.length === 0
                    text: root.context.unlockInProgress ? "CHECKING..." : (root.capsOn ? "PASSWORD  (CAPS LOCK)" : "PASSWORD")
                    color: root.ink
                    opacity: 0.45
                    font.family: Theme.fontFamily
                    font.pixelSize: root.px(20)
                    font.weight: Font.Bold
                }
                // the password itself, while the eye is open
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: root.px(28)
                    anchors.right: eyeBtn.left
                    anchors.rightMargin: root.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.showPassword && root.context.currentText.length > 0
                    text: root.context.currentText
                    elide: Text.ElideLeft
                    color: root.ink
                    opacity: root.context.unlockInProgress ? 0.45 : 1
                    font.family: Theme.fontFamily
                    font.pixelSize: root.px(22)
                    font.weight: Font.Bold
                }
                Row {
                    visible: !root.showPassword
                    anchors.left: parent.left
                    anchors.leftMargin: root.px(28)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.px(8)
                    opacity: root.context.unlockInProgress ? 0.45 : 1
                    Repeater {
                        model: Math.min(16, root.context.currentText.length)
                        Rectangle {
                            required property int index
                            width: root.px(14); height: width
                            rotation: 45
                            color: root.context.allSelected ? root.aquaB : root.aquaA
                            border.width: Math.max(1, root.px(2))
                            border.color: root.ink
                        }
                    }
                }

                // the eye: show / hide what is typed
                Rectangle {
                    id: eyeBtn
                    anchors.right: goBtn.left
                    anchors.rightMargin: root.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.px(40); height: width
                    radius: width / 2
                    color: root.showPassword ? root.aquaA : "white"
                    border.width: Math.max(2, root.px(2))
                    border.color: root.ink
                    MaterialIcon {
                        anchors.centerIn: parent
                        name: root.showPassword ? "visibility_off" : "visibility"
                        size: root.px(22)
                        color: root.ink
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.showPassword = !root.showPassword
                            root.forceActiveFocus()
                        }
                    }
                }

                // the arrow key
                Rectangle {
                    id: goBtn
                    anchors.right: parent.right
                    anchors.rightMargin: root.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.px(48); height: width
                    radius: width / 2
                    border.width: Math.max(2, root.px(2))
                    border.color: root.ink
                    scale: goArea.pressed ? 0.92 : 1
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.aquaA }
                        GradientStop { position: 1; color: root.aquaB }
                    }
                    Behavior on scale { NumberAnimation { duration: 80 } }
                    MaterialIcon {
                        anchors.centerIn: parent
                        name: root.context.unlockInProgress ? "hourglass_top" : "arrow_forward"
                        size: root.px(26)
                        color: root.ink
                    }
                    MouseArea {
                        id: goArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.forceActiveFocus()
                            root.context.tryUnlock()
                        }
                    }
                }
            }
        }

        // why the last try failed
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.failed || (root.context.fprintMessage !== "") || root.capsOn
            width: failText.implicitWidth + root.px(28)
            height: root.px(34)
            radius: height / 2
            color: root.failed ? root.popPink : (root.capsOn && root.context.fprintMessage === "" ? root.aquaB : root.ink)
            border.width: root.line
            border.color: root.ink
            Text {
                id: failText
                anchors.centerIn: parent
                text: root.failed ? root.context.failureText.toUpperCase()
                    : (root.context.fprintMessage !== "" ? root.context.fprintMessage.toUpperCase() : "CAPS LOCK IS ON")
                color: "white"
                font.family: Theme.fontFamily
                font.pixelSize: root.px(15)
                font.weight: Font.Bold
            }
        }
    }

    // shake the field on a wrong password
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shake; property: "x"; to: -root.px(14); duration: 50 }
        NumberAnimation { target: shake; property: "x"; to: root.px(12); duration: 60 }
        NumberAnimation { target: shake; property: "x"; to: -root.px(8); duration: 60 }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 60 }
    }
    property int lastFailures: 0
    Connections {
        target: root.context
        function onFailureCountChanged() {
            if (root.context.failureCount > root.lastFailures)
                shakeAnim.restart()
            root.lastFailures = root.context.failureCount
        }
    }

    // ===== hint, bottom =====
    Text {
        opacity: 0.85 * root.reveal
        scale: 0.94 + 0.06 * root.reveal
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.px(36)
        text: {
            const a = root.context.armed
            if (a !== "")
                return "PRESS AGAIN TO " + (a === "reboot" ? "RESTART" : "SHUT DOWN")
                    + (PowerBusyService.busy ? "  \u2014  " + PowerBusyService.note.toUpperCase() : "")
            return root.context.ctrlHeld ? "ENTER TO SLEEP" : "ENTER TO UNLOCK  \u00b7  ESC TO CLEAR  \u00b7  CTRL+ENTER TO SLEEP"
        }
        color: "white"
        style: Text.Outline
        styleColor: root.ink
        font.family: Theme.fontFamily
        font.pixelSize: root.px(15)
        font.weight: Font.Bold
    }

    // ===== battery, top right =====
    Rectangle {
        opacity: root.reveal
        scale: 0.94 + 0.06 * root.reveal
        visible: battery.available
        anchors.top: parent.top; anchors.right: parent.right
        anchors.margins: root.px(32)
        height: root.px(44); width: batRow.implicitWidth + root.px(32)
        radius: height / 2
        color: battery.isLow ? root.popPink : root.paper
        border.width: root.line; border.color: root.ink
        Row {
            id: batRow
            anchors.centerIn: parent
            spacing: root.px(6)
            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: battery.isCharging ? "battery_charging_full" : (battery.percentage > 60 ? "battery_full" : battery.percentage > 25 ? "battery_4_bar" : "battery_1_bar")
                size: root.px(24); color: root.ink
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: battery.percentage + "%" + (battery.timeRemaining !== "" ? "  \u00b7  " + battery.timeRemaining.toUpperCase() : "")
                color: root.ink
                font.family: Theme.fontFamily; font.pixelSize: root.px(17); font.weight: Font.ExtraBold
            }
        }
    }

    // ===== now playing, bottom left =====
    Item {
        opacity: root.reveal
        scale: 0.94 + 0.06 * root.reveal
        visible: media.present
        anchors.left: parent.left; anchors.bottom: parent.bottom
        anchors.margins: root.px(32)
        anchors.bottomMargin: root.px(80)
        width: root.px(400); height: root.px(96)
        Rectangle { x: root.drop; y: root.drop; width: parent.width; height: parent.height; radius: root.px(24); color: root.ink }
        Rectangle {
            anchors.fill: parent
            radius: root.px(24)
            color: root.paper
            border.width: root.line; border.color: root.ink
            Rectangle {
                id: artBox
                x: root.px(12); anchors.verticalCenter: parent.verticalCenter
                width: root.px(72); height: width; radius: root.px(14)
                border.width: Math.max(2, root.px(2)); border.color: root.ink
                gradient: Gradient {
                    GradientStop { position: 0; color: root.aquaA }
                    GradientStop { position: 1; color: root.aquaB }
                }
                MaterialIcon { anchors.centerIn: parent; visible: art.status !== Image.Ready; name: "music_note"; size: root.px(34); color: "white" }
                Image {
                    id: art
                    anchors.fill: parent; anchors.margins: Math.max(2, root.px(2))
                    source: media.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(160, 160)
                    visible: status === Image.Ready
                }
            }
            Column {
                anchors.left: artBox.right; anchors.leftMargin: root.px(14)
                anchors.right: ctrlRow.left; anchors.rightMargin: root.px(8)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.px(2)
                Text {
                    width: parent.width
                    text: media.playing ? "NOW PLAYING" : "PAUSED"
                    color: root.aquaB
                    font.family: Theme.fontFamily; font.pixelSize: root.px(12); font.weight: Font.Black; font.letterSpacing: root.px(1.5)
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: media.title
                    color: root.ink
                    font.family: Theme.fontFamily; font.pixelSize: root.px(18); font.weight: Font.ExtraBold
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: media.artist
                    color: root.ink; opacity: 0.7
                    font.family: Theme.fontFamily; font.pixelSize: root.px(14); font.weight: Font.Bold
                }
            }
            Row {
                id: ctrlRow
                anchors.right: parent.right; anchors.rightMargin: root.px(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.px(4)
                Repeater {
                    model: [ { icon: "skip_previous", act: "prev" }, { icon: media.playing ? "pause" : "play_arrow", act: "toggle" }, { icon: "skip_next", act: "next" } ]
                    Rectangle {
                        required property var modelData
                        width: root.px(modelData.act === "toggle" ? 42 : 34); height: width
                        anchors.verticalCenter: parent.verticalCenter
                        radius: width / 2
                        color: modelData.act === "toggle" ? root.aquaA : (mArea.containsMouse ? root.aquaSoft : "white")
                        border.width: Math.max(2, root.px(2)); border.color: root.ink
                        scale: mArea.pressed ? 0.9 : 1
                        MaterialIcon { anchors.centerIn: parent; name: modelData.icon; size: root.px(22); color: root.ink }
                        MouseArea {
                            id: mArea
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.act === "prev") media.previous()
                                else if (modelData.act === "next") media.next()
                                else media.togglePlaying()
                                root.forceActiveFocus()
                            }
                        }
                    }
                }
            }
        }
    }

    // ===== sleep / restart / shut down, bottom right (restart & shut down: press twice) =====
    Row {
        opacity: root.reveal
        scale: 0.94 + 0.06 * root.reveal
        anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.margins: root.px(32)
        anchors.bottomMargin: root.px(80)
        spacing: root.px(14)
        Repeater {
            model: [ { icon: "bedtime", kind: "sleep", label: "SLEEP" }, { icon: "restart_alt", kind: "reboot", label: "RESTART" }, { icon: "power_settings_new", kind: "poweroff", label: "SHUT DOWN" } ]
            Item {
                id: pk
                required property var modelData
                readonly property bool armed: root.context.armed === modelData.kind
                width: root.px(64); height: width
                Rectangle { x: root.drop; y: root.drop; width: parent.width; height: width; radius: width / 2; color: root.ink }
                Rectangle {
                    width: parent.width; height: width; radius: width / 2
                    x: pArea.pressed ? root.drop / 2 : 0; y: x
                    color: pk.armed ? root.popPink : (pArea.containsMouse ? root.aquaA : root.paper)
                    border.width: root.line; border.color: root.ink
                    Behavior on color { ColorAnimation { duration: 110 } }
                    MaterialIcon { anchors.centerIn: parent; name: pk.armed ? "priority_high" : pk.modelData.icon; size: root.px(30); color: root.ink }
                }
                Rectangle {
                    visible: pArea.containsMouse
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top; anchors.bottomMargin: root.px(10)
                    width: tip.implicitWidth + root.px(18); height: root.px(28); radius: height / 2
                    color: root.ink
                    Text { id: tip; anchors.centerIn: parent; text: pk.modelData.label; color: "white"; font.family: Theme.fontFamily; font.pixelSize: root.px(12); font.weight: Font.Black }
                }
                MouseArea {
                    id: pArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.forceActiveFocus()
                        if (pk.modelData.kind === "sleep") root.context.sleep()
                        else root.context.powerPress(pk.modelData.kind)
                    }
                }
            }
        }
    }
}

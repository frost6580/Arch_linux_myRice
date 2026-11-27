import QtQuick
import QtQuick.Effects

// SekaiPop Aqua: the SDDM sign-in screen, drawn like the shell's "center" lockscreen
// (~/.config/quickshell/sekaipop/modules/sekai/lock/LockCenter.qml).
Rectangle {
    id: root
    width: 1920; height: 1080
    color: aquaB

    readonly property real u: Math.max(0.55, height / 1080)
    function px(n) { return Math.round(n * u) }

    readonly property color ink: "#1d5f99"
    readonly property color paper: "#f3fcff"
    readonly property color aquaA: "#7fe3ff"
    readonly property color aquaB: "#2fb2f5"
    readonly property color aquaSoft: "#c9f3ff"
    readonly property color popPink: "#ff6fae"
    readonly property int line: Math.max(2, px(3))
    readonly property int drop: Math.max(3, px(6))
    readonly property string font: sansLoader.status === FontLoader.Ready ? sansLoader.name : "Noto Sans"
    readonly property string iconFont: "Material Symbols Rounded"

    readonly property string userName: userModel.lastUser !== "" ? userModel.lastUser
        : (config.defaultUser ? config.defaultUser : "user")
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool busy: false
    property string failText: ""
    property bool showPassword: false
    property string armed: ""

    FontLoader { id: sansLoader; source: "fonts/GoogleSansFlex.ttf" }

    readonly property string greeting: {
        const h = clock.now.getHours()
        return h < 5 ? "GOOD NIGHT" : h < 11 ? "GOOD MORNING" : h < 17 ? "GOOD AFTERNOON" : h < 22 ? "GOOD EVENING" : "GOOD NIGHT"
    }

    Item {
        id: clock
        property date now: new Date()
        Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.now = new Date() }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.failText = "WRONG PASSWORD"
            pw.text = ""
            shakeAnim.restart()
            pw.forceActiveFocus()
        }
        function onLoginSucceeded() { root.failText = "" }
    }

    function login() {
        if (root.busy) return
        root.busy = true
        root.failText = ""
        sddm.login(root.userName, pw.text, root.sessionIndex)
    }

    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }
    function power(kind) {
        if (kind === "sleep") { if (sddm.canSuspend) sddm.suspend(); return }
        if (root.armed !== kind) { root.armed = kind; disarm.restart(); return }
        if (kind === "reboot") sddm.reboot(); else sddm.powerOff()
    }

    // ===== background =====
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.aquaSoft }
            GradientStop { position: 1; color: root.aquaB }
        }
    }
    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.62, 0.92, 1.0, 0.22) }
            GradientStop { position: 0.5; color: Qt.rgba(0.45, 0.85, 1.0, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(0.10, 0.45, 0.78, 0.42) }
        }
    }

    // bubbles
    Repeater {
        model: 14
        Rectangle {
            id: bubble
            required property int index
            readonly property real seed: ((index * 7919) % 97) / 97
            width: root.px(18 + (index * 37) % 60); height: width
            radius: width / 2
            x: root.width * ((index * 0.137 + 0.05) % 1)
            color: Qt.rgba(1, 1, 1, 0.10 + 0.12 * seed)
            border.width: Math.max(2, root.px(2.5))
            border.color: Qt.rgba(0.75, 0.95, 1, 0.75)
            Rectangle {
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
        }
    }

    // ===== time and date =====
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.px(90)
        spacing: root.px(2)
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(clock.now, "HH:mm")
            color: "white"
            style: Text.Outline; styleColor: root.ink
            font.family: root.font; font.pixelSize: root.px(120); font.weight: Font.Black
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true; shadowColor: root.aquaB; shadowBlur: 0
                shadowHorizontalOffset: root.px(6); shadowVerticalOffset: root.px(6)
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale("en_US").toString(clock.now, "dddd, MMMM d").toUpperCase()
            color: "white"
            style: Text.Outline; styleColor: root.ink
            font.family: root.font; font.pixelSize: root.px(30); font.weight: Font.ExtraBold
        }
    }

    // ===== user, centre =====
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.px(110)
        spacing: root.px(18)

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.px(176); height: width
            Rectangle { x: root.drop; y: root.drop; width: parent.width; height: width; radius: width / 2; color: root.ink }
            Rectangle {
                width: parent.width; height: width; radius: width / 2
                color: "white"
                border.width: root.line; border.color: root.ink
                Rectangle {
                    anchors.fill: parent; anchors.margins: root.px(7)
                    radius: width / 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.aquaA }
                        GradientStop { position: 1; color: root.aquaB }
                    }
                }
                Item {
                    anchors.fill: parent; anchors.margins: root.px(13)
                    Image {
                        id: avatar
                        anchors.fill: parent
                        source: config.avatar
                        fillMode: Image.PreserveAspectCrop
                        smooth: true; mipmap: true
                        sourceSize: Qt.size(512, 512)
                        visible: status === Image.Ready
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true; maskSource: avatarMask
                            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
                        }
                    }
                    Item {
                        id: avatarMask
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false
                        Rectangle { anchors.fill: parent; radius: width / 2; color: "black" }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: avatar.status !== Image.Ready
                        text: root.userName.charAt(0).toUpperCase()
                        color: root.ink
                        font.family: root.font; font.pixelSize: root.px(70); font.weight: Font.Black
                    }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: nameText.implicitWidth + root.px(36)
            height: root.px(42); radius: height / 2
            border.width: root.line; border.color: root.ink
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
                style: Text.Outline; styleColor: root.ink
                font.family: root.font; font.pixelSize: root.px(22); font.weight: Font.ExtraBold
                font.letterSpacing: 1
            }
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.px(420); height: root.px(64)
            transform: Translate { id: shake; x: 0 }

            Rectangle { x: root.drop; y: root.drop; width: parent.width; height: parent.height; radius: height / 2; color: root.ink }
            Rectangle {
                width: parent.width; height: parent.height; radius: height / 2
                color: root.paper
                border.width: root.line
                border.color: root.failText !== "" ? root.popPink : root.ink

                Text {
                    anchors.left: parent.left; anchors.leftMargin: root.px(28)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pw.text.length === 0
                    text: root.busy ? "CHECKING..." : (keyboard.capsLock ? "PASSWORD  (CAPS LOCK)" : "PASSWORD")
                    color: root.ink; opacity: 0.45
                    font.family: root.font; font.pixelSize: root.px(20); font.weight: Font.Bold
                }
                // the real input, transparent text while hidden (the diamonds draw it)
                TextInput {
                    id: pw
                    anchors.left: parent.left; anchors.leftMargin: root.px(28)
                    anchors.right: eyeBtn.left; anchors.rightMargin: root.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    focus: true
                    echoMode: TextInput.Normal
                    color: root.showPassword ? root.ink : "transparent"
                    selectionColor: root.aquaA
                    cursorVisible: false
                    cursorDelegate: Item {}
                    clip: true
                    enabled: !root.busy
                    font.family: root.font; font.pixelSize: root.px(22); font.weight: Font.Bold
                    onTextChanged: if (text.length > 0) root.failText = ""
                    Keys.onReturnPressed: root.login()
                    Keys.onEnterPressed: root.login()
                    Keys.onEscapePressed: text = ""
                }
                Row {
                    visible: !root.showPassword
                    anchors.left: parent.left; anchors.leftMargin: root.px(28)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.px(8)
                    opacity: root.busy ? 0.45 : 1
                    Repeater {
                        model: Math.min(16, pw.text.length)
                        Rectangle {
                            width: root.px(14); height: width
                            rotation: 45
                            color: root.aquaA
                            border.width: Math.max(1, root.px(2)); border.color: root.ink
                        }
                    }
                }

                Rectangle {
                    id: eyeBtn
                    anchors.right: goBtn.left; anchors.rightMargin: root.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.px(40); height: width; radius: width / 2
                    color: root.showPassword ? root.aquaA : "white"
                    border.width: Math.max(2, root.px(2)); border.color: root.ink
                    Text {
                        anchors.centerIn: parent
                        text: root.showPassword ? "visibility_off" : "visibility"
                        font.family: root.iconFont; font.pixelSize: root.px(22); color: root.ink
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.showPassword = !root.showPassword; pw.forceActiveFocus() }
                    }
                }

                Rectangle {
                    id: goBtn
                    anchors.right: parent.right; anchors.rightMargin: root.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.px(48); height: width; radius: width / 2
                    border.width: Math.max(2, root.px(2)); border.color: root.ink
                    scale: goArea.pressed ? 0.92 : 1
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.aquaA }
                        GradientStop { position: 1; color: root.aquaB }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: root.busy ? "hourglass_top" : "arrow_forward"
                        font.family: root.iconFont; font.pixelSize: root.px(26); color: root.ink
                    }
                    MouseArea { id: goArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.failText !== "" || keyboard.capsLock
            width: msg.implicitWidth + root.px(28); height: root.px(34); radius: height / 2
            color: root.failText !== "" ? root.popPink : root.aquaB
            border.width: root.line; border.color: root.ink
            Text {
                id: msg
                anchors.centerIn: parent
                text: root.failText !== "" ? root.failText : "CAPS LOCK IS ON"
                color: "white"
                font.family: root.font; font.pixelSize: root.px(15); font.weight: Font.Bold
            }
        }
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shake; property: "x"; to: -root.px(14); duration: 50 }
        NumberAnimation { target: shake; property: "x"; to: root.px(12); duration: 60 }
        NumberAnimation { target: shake; property: "x"; to: -root.px(8); duration: 60 }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 60 }
    }

    // ===== hint =====
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: root.px(36)
        opacity: 0.85
        text: root.armed !== "" ? "PRESS AGAIN TO " + (root.armed === "reboot" ? "RESTART" : "SHUT DOWN")
                                : "ENTER TO SIGN IN  ·  ESC TO CLEAR"
        color: "white"
        style: Text.Outline; styleColor: root.ink
        font.family: root.font; font.pixelSize: root.px(15); font.weight: Font.Bold
    }

    // ===== session picker, bottom left (click to cycle) =====
    Item {
        anchors.left: parent.left; anchors.bottom: parent.bottom
        anchors.margins: root.px(32); anchors.bottomMargin: root.px(80)
        width: sessRow.implicitWidth + root.px(36); height: root.px(56)
        Rectangle { x: root.drop; y: root.drop; width: parent.width; height: parent.height; radius: height / 2; color: root.ink }
        Rectangle {
            width: parent.width; height: parent.height; radius: height / 2
            x: sArea.pressed ? root.drop / 2 : 0; y: x
            color: sArea.containsMouse ? root.aquaA : root.paper
            border.width: root.line; border.color: root.ink
            Row {
                id: sessRow
                anchors.centerIn: parent
                spacing: root.px(8)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "desktop_windows"
                    font.family: root.iconFont; font.pixelSize: root.px(24); color: root.ink
                }
                Repeater {
                    model: sessionModel
                    Text {
                        required property int index
                        required property string name
                        visible: index === root.sessionIndex
                        anchors.verticalCenter: parent.verticalCenter
                        text: name.toUpperCase()
                        color: root.ink
                        font.family: root.font; font.pixelSize: root.px(17); font.weight: Font.ExtraBold
                    }
                }
            }
        }
        MouseArea {
            id: sArea
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (sessionModel.rowCount() > 0)
                    root.sessionIndex = (root.sessionIndex + 1) % sessionModel.rowCount()
                pw.forceActiveFocus()
            }
        }
    }

    // ===== sleep / restart / shut down, bottom right =====
    Row {
        anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.margins: root.px(32); anchors.bottomMargin: root.px(80)
        spacing: root.px(14)
        Repeater {
            model: [ { icon: "bedtime", kind: "sleep", label: "SLEEP" },
                     { icon: "restart_alt", kind: "reboot", label: "RESTART" },
                     { icon: "power_settings_new", kind: "poweroff", label: "SHUT DOWN" } ]
            Item {
                id: pk
                required property var modelData
                readonly property bool armed: root.armed === modelData.kind
                width: root.px(64); height: width
                Rectangle { x: root.drop; y: root.drop; width: parent.width; height: width; radius: width / 2; color: root.ink }
                Rectangle {
                    width: parent.width; height: width; radius: width / 2
                    x: pArea.pressed ? root.drop / 2 : 0; y: x
                    color: pk.armed ? root.popPink : (pArea.containsMouse ? root.aquaA : root.paper)
                    border.width: root.line; border.color: root.ink
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Text {
                        anchors.centerIn: parent
                        text: pk.armed ? "priority_high" : pk.modelData.icon
                        font.family: root.iconFont; font.pixelSize: root.px(30); color: root.ink
                    }
                }
                Rectangle {
                    visible: pArea.containsMouse
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top; anchors.bottomMargin: root.px(10)
                    width: tip.implicitWidth + root.px(18); height: root.px(28); radius: height / 2
                    color: root.ink
                    Text { id: tip; anchors.centerIn: parent; text: pk.modelData.label; color: "white"; font.family: root.font; font.pixelSize: root.px(12); font.weight: Font.Black }
                }
                MouseArea {
                    id: pArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.power(pk.modelData.kind); pw.forceActiveFocus() }
                }
            }
        }
    }

    Component.onCompleted: pw.forceActiveFocus()
}

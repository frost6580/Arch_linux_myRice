import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common

// The utility keys themselves, one list for both places they show up: inside the
// bar's long pill (UtilButtons.qml, a row or a column) and inside the flyout card
// of a short standing bar (UtilPopup.qml, a small keypad). What each key DOES and
// what state it shows lives in UtilButtons (`src`); this file is only the list,
// so the two can't drift apart. Every key still follows its Settings -> Bar
// switch (`util.*`).
//
//   UtilKeys { src: utilButtons; columns: 100 }   // one row
//   UtilKeys { src: utilButtons; columns: 1 }     // one column
//   UtilKeys { src: utilButtons; columns: 4; keyWidth: 44; keyHeight: 36; iconSize: 24 }
GridLayout {
    id: grid

    // The UtilButtons that owns the actions and the state (mic, profile, recording...).
    property var src: null

    // Key size (design px) and glyph size; the bar's own pill uses the defaults.
    property real keyWidth: 30
    property real keyHeight: 24
    property int iconSize: 20

    // Hover tags with each key's name (the bar's pill; the flyout shows a caption instead) and
    // the edge the bar is on, so they open towards the screen.
    property bool tips: false
    property string barPosition: "top"

    // A key that starts something (a picker, the recorder, the wallpapers) asks the
    // flyout to go away; a key that only flips a state (mic, dark mode...) does not,
    // so you can see it change.
    signal closeRequested()

    // The name of the key under the pointer ("" when none), for the flyout's caption.
    readonly property string hint: {
        for (let i = 0; i < grid.children.length; i++) {
            const k = grid.children[i]
            if (k.visible && k.hovered)
                return k.label
        }
        return ""
    }

    columnSpacing: 0
    rowSpacing: 0

    // Log out / reboot / power off need a second click within 3 s: the first
    // one arms the key (it lights red and its name says "click again").
    property string armed: ""

    Timer {
        id: disarm
        interval: 3000
        onTriggered: grid.armed = ""
    }

    function confirmThen(action) {
        if (grid.armed === action) {
            grid.armed = ""
            disarm.stop()
            grid.src.powerAction(action)
            grid.closeRequested()
        } else {
            grid.armed = action
            disarm.restart()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.screenshot")
        label: "範囲スクショ"
        icon: "screenshot_region"
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: {
            grid.src.screenshotRegion()
            grid.closeRequested()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.colorPicker")
        label: "色を取得"
        icon: "colorize"
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: {
            grid.src.pickColor()
            grid.closeRequested()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.keyboard")
        label: "画面キーボード"
        icon: "keyboard"
        active: KeyboardService.running
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: KeyboardService.toggle()
    }

    UtilKey {
        visible: SettingsService.flag("util.mic")
        label: grid.src && grid.src.micMuted ? "マイクをオン" : "マイクをミュート"
        icon: grid.src && grid.src.micMuted ? "mic_off" : "mic"
        active: grid.src ? grid.src.micMuted : false
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: grid.src.toggleMic()
    }

    UtilKey {
        visible: SettingsService.flag("util.darkMode")
        label: "ダーク / ライト切替"
        icon: ThemeService.mode === "light" ? "light_mode" : (ThemeService.darker ? "bedtime" : "dark_mode")
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: grid.src.toggleDarkMode()
    }

    UtilKey {
        visible: SettingsService.flag("util.profile")
        label: "電源モード切替"
        icon: grid.src ? grid.src.profileIcon : "balance"
        active: grid.src ? grid.src.performanceOn : false
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: grid.src.cycleProfile()
    }

    UtilKey {
        visible: SettingsService.flag("util.record")
        label: grid.src && grid.src.recording ? "録画を停止" : "画面を録画"
        icon: grid.src && grid.src.recording ? "stop" : "screen_record"
        active: grid.src ? grid.src.recording : false
        activeFill: Theme.tone("#ff8fb3")
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: {
            grid.src.toggleRecording()
            grid.closeRequested()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.wallpapers")
        label: "壁紙を選ぶ"
        icon: "wallpaper"
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: {
            grid.src.wallpapersRequested()
            grid.closeRequested()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.lock")
        label: "画面ロック"
        icon: "lock"
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: {
            grid.src.powerAction("lock")
            grid.closeRequested()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.sleep")
        label: "スリープ"
        icon: "bedtime"
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: {
            grid.src.powerAction("sleep")
            grid.closeRequested()
        }
    }

    UtilKey {
        visible: SettingsService.flag("util.logout")
        label: grid.armed === "logout" ? "もう一度押すとログアウト" : "ログアウト"
        icon: "logout"
        active: grid.armed === "logout"
        activeFill: Theme.tone("#ff8fb3")
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: grid.confirmThen("logout")
    }

    UtilKey {
        visible: SettingsService.flag("util.reboot")
        label: grid.armed === "reboot" ? "もう一度押すと再起動" : "再起動"
        icon: "restart_alt"
        active: grid.armed === "reboot"
        activeFill: Theme.tone("#ff8fb3")
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: grid.confirmThen("reboot")
    }

    UtilKey {
        visible: SettingsService.flag("util.poweroff")
        label: grid.armed === "poweroff" ? "もう一度押すとシャットダウン" : "シャットダウン"
        icon: "power_settings_new"
        active: grid.armed === "poweroff"
        activeFill: Theme.tone("#ff8fb3")
        keyWidth: grid.keyWidth; keyHeight: grid.keyHeight; iconSize: grid.iconSize
        tip: grid.tips; barPosition: grid.barPosition
        onClicked: grid.confirmThen("poweroff")
    }
}

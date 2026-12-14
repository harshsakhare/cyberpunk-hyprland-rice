import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications

ShellRoot {
    id: root

    // Exact Cyberpunk palette sampled from reference video
    readonly property color colBg:       "#f50f081b"
    readonly property color colPanel:    "#fa10091c"
    readonly property color colSurface:  "#ff160d26"
    readonly property color colBorder:   "#ff9e38e8"
    readonly property color colDivider:  "#ff2c1d47"
    readonly property color colCyan:     "#ff00e5ff"
    readonly property color colPurple:   "#ffb44cff"
    readonly property color colPink:     "#ffe83a6f"
    readonly property color colText:     "#ffece6ff"
    readonly property color colMuted:    "#ff7f7299"
    readonly property color colDim:      "#ff463861"
    readonly property color colSelBg:    "#ff123947"

    readonly property string fontMono:   "Azeret Mono"
    readonly property string fontUi:     "B612"
    readonly property string fontCjk:    "Noto Sans CJK JP"
    readonly property string fontIcon:   "JetBrainsMono Nerd Font"
    readonly property int barH:          34
    readonly property var kanji:         ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
    readonly property real screenW:      Quickshell.screens.length > 0 ? Quickshell.screens[0].width : 1920

    // Popups: "", "calendar", "network", "media", "notifications", "settings", "launcher", "switcher", "replay", "power"
    property string popup: ""
    property real notchX: 0
    property real notchW: 0

    // Hyprland state
    property int activeWs: 1
    property var occupiedWs: ({})
    property string winTitle: "ws 1"
    property var clientList: []
    property int switchIdx: 0

    // Media & lyrics state
    property string mediaStatus: ""
    property string mediaTitle: "Spotify"
    property string mediaArtist: "Idle"
    property string mediaArt: ""
    property string mediaPlayer: "spotify"
    property string currentLyric: ""
    property var bars: [10, 22, 36, 56, 44, 68, 50, 36, 24, 16, 12]

    // System & Network state
    property string dateStr: ""
    property string timeStr: ""
    property string todayFooter: ""
    property string netLabel: "ETHERNET"
    property bool wifiEnabled: false
    property var wifiList: []
    property int volPct: 75
    property bool volMuted: false
    property int brightPct: 80
    property string batPct: "95%"

    // Calendar, Settings, Replay, Launcher, Toasts & Power state
    property int calYear: new Date().getFullYear()
    property int calMonth: new Date().getMonth()
    property string devTab: "MOUSE"
    property real mouseSens: 0.2
    property real scrollFac: 1.0
    property int dpiVal: 1600
    property int pollVal: 1000
    property bool optMotion: false
    property bool optRipple: false
    property bool optSnap: false
    property int pwrIdx: 0
    property int launchIdx: 0
    property bool isRecording: false
    property bool replaySettingsOpen: false
    property string recQuality: "High"
    property string recFps: "60"
    property bool recAudio: true
    property int toastSeq: 1
    property var toastList: []

    function isNotchPopup(p) {
        return p === "calendar" || p === "network" || p === "media" || p === "notifications" || p === "settings"
    }

    function openNotch(name, xPos, wVal, sW) {
        if (popup === name) {
            popup = ""
            return
        }
        if (name === "network") {
            wifiProc.running = true
        }
        notchW = Math.round(wVal)
        notchX = Math.max(0, Math.min(Math.round(sW - notchW), Math.round(xPos)))
        popup = name
    }

    function toggleModal(name) {
        if (popup === name) {
            popup = ""
            return
        }
        if (name === "switcher") {
            switchIdx = 0
            clientsProc.running = true
        }
        if (name === "launcher") {
            launchIdx = 0
        }
        popup = name
    }

    function switchWorkspace(wsId) {
        root.activeWs = wsId
        Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsId + '" })')
    }

    function dismissToast(uid) {
        root.toastList = root.toastList.filter(t => t.uid !== uid)
    }

    // IPC endpoints for Hyprland keybinds
    IpcHandler {
        target: "cyberpunk"
        function toggleLauncher(): void {
            root.toggleModal("launcher")
        }
        function toggleSwitcher(): void {
            root.toggleModal("switcher")
        }
        function toggleReplay(): void {
            root.toggleModal("replay")
        }
        function togglePower(): void {
            root.toggleModal("power")
        }
        function toggleNotifications(): void {
            root.openNotch("notifications", root.screenW - 350, 340, root.screenW)
        }
    }

    // Native Notification Server + Top-Right Toast Queue
    NotificationServer {
        id: notiServer
        bodySupported: true
        onNotification: n => {
            n.tracked = true
            var item = {
                uid: root.toastSeq++,
                appName: (n.appName && n.appName !== "") ? n.appName : "System",
                summary: (n.summary && n.summary !== "") ? n.summary : "Notification",
                body: n.body || "",
                expiresAt: Date.now() + 5200
            }
            var next = [item].concat(root.toastList)
            if (next.length > 4) {
                next = next.slice(0, 4)
            }
            root.toastList = next
        }
    }

    Timer {
        interval: 400
        running: root.toastList.length > 0
        repeat: true
        onTriggered: {
            var now = Date.now()
            var kept = root.toastList.filter(t => now < t.expiresAt)
            if (kept.length !== root.toastList.length) {
                root.toastList = kept
            }
        }
    }

    // Clock updater
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            var d = new Date()
            root.dateStr = Qt.formatDate(d, "ddd, dd/MM/yyyy")
            root.timeStr = Qt.formatTime(d, "HH:mm:ss")
            root.todayFooter = Qt.formatDate(d, "ddd, dd MMM yyyy").toUpperCase()
        }
    }

    // Hyprland workspaces & active window poller
    Process {
        id: hyprProc
        command: [
            "sh", "-c",
            "aw=$(hyprctl activeworkspace -j | jq -r '.id // 1'); " +
            "occ=$(hyprctl workspaces -j | jq -r '[.[] | select(.windows > 0) | .id] | join(\",\")'); " +
            "win=$(hyprctl activewindow -j | jq -r '.class // empty'); " +
            "printf '%s|%s|%s\n' \"$aw\" \"$occ\" \"$win\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = this.text.trim().split("|")
                if (p.length >= 3) {
                    var aw = parseInt(p[0])
                    if (!isNaN(aw) && aw > 0) {
                        root.activeWs = aw
                    }
                    var map = {}
                    var ids = p[1].split(",")
                    for (var i = 0; i < ids.length; i++) {
                        var id = parseInt(ids[i])
                        if (!isNaN(id)) {
                            map[id] = true
                        }
                    }
                    root.occupiedWs = map
                    root.winTitle = p[2].trim() !== "" ? p[2].trim().toLowerCase() : ("ws " + root.activeWs)
                }
            }
        }
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    root.clientList = parsed
                        .filter(c => c.mapped && c.workspace && c.workspace.id > 0)
                        .sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                    if (root.clientList.length > 1) {
                        root.switchIdx = 1
                    }
                } catch (e) {
                    root.clientList = []
                }
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent() {
            hyprProc.running = true
        }
    }

    // Spotify / playerctl poller
    Process {
        id: mediaProc
        command: [
            "sh", "-c",
            "playerctl --player=spotify,%any metadata --format '{{status}}|||{{title}}|||{{artist}}|||{{mpris:artUrl}}|||{{playerName}}' 2>/dev/null || true"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var line = this.text.trim()
                if (line === "") {
                    root.mediaStatus = ""
                    root.mediaTitle = "Spotify"
                    root.mediaArtist = "Idle"
                    root.mediaArt = ""
                    return
                }
                var p = line.split("|||")
                root.mediaStatus = p[0] || ""
                root.mediaTitle = (p[1] && p[1].trim() !== "") ? p[1].trim() : "Spotify"
                root.mediaArtist = (p[2] && p[2].trim() !== "") ? p[2].trim() : ""
                root.mediaArt = (p[3] && p[3].trim() !== "") ? p[3].trim() : ""
                root.mediaPlayer = (p[4] && p[4].trim() !== "") ? p[4].trim() : "spotify"
            }
        }
    }

    // System + Wi-Fi state poller
    Process {
        id: sysProc
        command: [
            "sh", "-c",
            "v=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); " +
            "n=$(nmcli -t -f TYPE,STATE dev 2>/dev/null | grep ':connected' | head -n1 | cut -d: -f1); " +
            "w=$(nmcli radio wifi 2>/dev/null); " +
            "b=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1); " +
            "br=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%'); " +
            "printf '%s|%s|%s|%s|%s\n' \"$v\" \"$n\" \"$w\" \"$b\" \"$br\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = this.text.trim().split("|")
                if (p.length >= 5) {
                    var vm = p[0].match(/([0-9.]+)/)
                    if (vm) {
                        root.volPct = Math.round(parseFloat(vm[1]) * 100)
                    }
                    root.volMuted = p[0].indexOf("MUTED") !== -1
                    root.netLabel = p[1] === "ethernet" ? "ETHERNET" : (p[1] === "wifi" ? "WI-FI" : "OFFLINE")
                    root.wifiEnabled = (p[2] === "enabled")
                    if (p[3] !== "") {
                        root.batPct = p[3] + "%"
                    }
                    if (p[4] !== "") {
                        root.brightPct = parseInt(p[4]) || 80
                    }
                }
            }
        }
    }

    Process {
        id: wifiProc
        command: [
            "sh", "-c",
            "nmcli -t -f ACTIVE,SSID,SIGNAL dev wifi list 2>/dev/null | awk -F: '$2!=\"\" && !seen[$2]++ {print $1\"|\"$2\"|\"$3}' | head -n 6"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n").filter(x => x !== "")
                root.wifiList = lines.map(l => {
                    var a = l.split("|")
                    return {
                        active: a[0] === "yes",
                        ssid: a[1] || "",
                        signal: a[2] || "0"
                    }
                })
            }
        }
    }

    Timer {
        interval: 900
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            hyprProc.running = true
            mediaProc.running = true
            sysProc.running = true
        }
    }

    // Live 11-bar Cava waveform
    Process {
        id: cavaProc
        running: true
        command: [
            "sh", "-c",
            "printf '[general]\\nframerate = 30\\nbars = 11\\n[output]\\nmethod = raw\\nchannels = mono\\nmono_option = average\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' > /tmp/qs-cyber-cava.conf && exec stdbuf -oL cava -p /tmp/qs-cyber-cava.conf"
        ]
        stdout: SplitParser {
            onRead: line => {
                var nums = line.trim().split(";").filter(x => x !== "").map(x => parseInt(x) || 0)
                if (nums.length > 0) {
                    var out = []
                    for (var i = 0; i < 11; i++) {
                        out.push(i < nums.length ? nums[i] : 0)
                    }
                    root.bars = out
                }
            }
        }
        onExited: cavaRestart.start()
    }
    Timer {
        id: cavaRestart
        interval: 1500
        onTriggered: cavaProc.running = true
    }

    // Live Synced Lyrics daemon
    Process {
        running: true
        command: [
            "sh", "-c",
            "exec python3 \"$HOME/.config/hypr-themes/cyberpunk/quickshell/lyrics.py\""
        ]
        stdout: SplitParser {
            onRead: line => {
                root.currentLyric = line.trim()
            }
        }
    }

    // =========================================================================
    // 1. FLUSH TOP BAR (Exact Reference Alignment & Media Layout)
    // =========================================================================
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWin
            required property var modelData
            screen: modelData
            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: root.barH
            color: "transparent"

            Rectangle {
                id: barRoot
                anchors.fill: parent
                color: root.colBg
                antialiasing: false

                // 1px purple bottom line with seamless notch cutout
                Rectangle {
                    anchors.bottom: parent.bottom
                    x: 0
                    height: 1
                    color: root.colBorder
                    antialiasing: false
                    width: root.isNotchPopup(root.popup) ? root.notchX : parent.width
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    height: 1
                    color: root.colBorder
                    antialiasing: false
                    visible: root.isNotchPopup(root.popup)
                    x: root.notchX + root.notchW
                    width: Math.max(0, parent.width - x)
                }

                // LEFT: Vertically centered Kanji Workspaces + Active Window Pill
                Item {
                    anchors {
                        left: parent.left
                        leftMargin: 10
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: leftRow.implicitWidth

                    // Scroll wheel on workspace strip (placed outside Row so it never breaks layout)
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: w => {
                            var next = w.angleDelta.y > 0 ? Math.max(1, root.activeWs - 1) : Math.min(10, root.activeWs + 1)
                            root.switchWorkspace(next)
                        }
                    }

                    Row {
                        id: leftRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Repeater {
                            model: 10
                            delegate: Item {
                                property int wsId: index + 1
                                property bool isAct: root.activeWs === wsId
                                property bool isOcc: root.occupiedWs[wsId] === true

                                width: 20
                                height: root.barH - 2
                                anchors.verticalCenter: parent.verticalCenter

                                // Subtle pill hover/active glow without bulky borders
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 19
                                    height: 20
                                    radius: 4
                                    color: isAct ? "#2400e5ff" : (wsMa.containsMouse ? "#249e38e8" : "transparent")
                                }

                                // Crisp bottom accent bar under active kanji
                                Rectangle {
                                    visible: isAct
                                    anchors {
                                        horizontalCenter: parent.horizontalCenter
                                        bottom: parent.bottom
                                        bottomMargin: 2
                                    }
                                    width: 12
                                    height: 2
                                    color: root.colCyan
                                    antialiasing: false
                                }

                                Text {
                                    renderType: Text.NativeRendering
                                    font.hintingPreference: Font.PreferFullHinting
                                    anchors.centerIn: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.kanji[index]
                                    font.family: root.fontCjk
                                    font.pixelSize: 12
                                    font.bold: isAct
                                    color: isAct ? root.colCyan : (isOcc ? "#ffb8add4" : root.colDim)
                                }

                                MouseArea {
                                    id: wsMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.switchWorkspace(wsId)
                                }
                            }
                        }

                        Item {
                            width: 6
                            height: 1
                        }

                        // Pill-style Active Window Switcher aligned on the exact same vertical center
                        Rectangle {
                            height: 22
                            width: Math.min(170, winTxt.implicitWidth + 18)
                            radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            color: winMa.containsMouse ? "#2600e5ff" : "#189e38e8"
                            border.color: winMa.containsMouse ? root.colCyan : "#449e38e8"
                            border.width: 1

                            Text {
                                id: winTxt
                                renderType: Text.NativeRendering
                                font.hintingPreference: Font.PreferFullHinting
                                anchors.centerIn: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "•  " + root.winTitle
                                font.family: root.fontMono
                                font.pixelSize: 11
                                color: "#ff5ca4c4"
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 150)
                            }

                            MouseArea {
                                id: winMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleModal("switcher")
                            }
                        }
                    }
                }

                // CENTER: Date | ETHERNET/WI-FI | Clock
                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        renderType: Text.NativeRendering
                        font.hintingPreference: Font.PreferFullHinting
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.dateStr
                        font.family: root.fontMono
                        font.pixelSize: 11
                        color: root.colCyan

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openNotch("calendar", (barWin.width - 310) / 2, 310, barWin.width)
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        anchors.verticalCenter: parent.verticalCenter
                        text: "|"
                        font.family: root.fontMono
                        font.pixelSize: 11
                        color: root.colCyan
                    }

                    Text {
                        renderType: Text.NativeRendering
                        font.hintingPreference: Font.PreferFullHinting
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.netLabel
                        font.family: root.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: root.colPurple

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openNotch("network", (barWin.width - 280) / 2, 280, barWin.width)
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        anchors.verticalCenter: parent.verticalCenter
                        text: "|"
                        font.family: root.fontMono
                        font.pixelSize: 11
                        color: root.colCyan
                    }

                    Text {
                        renderType: Text.NativeRendering
                        font.hintingPreference: Font.PreferFullHinting
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.timeStr
                        font.family: root.fontMono
                        font.pixelSize: 11
                        color: root.colCyan

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openNotch("calendar", (barWin.width - 310) / 2, 310, barWin.width)
                        }
                    }
                }

                // RIGHT: Video-Exact Media Widget (Album Art | Title+Artist + Waveform) + Volume + 4 Crisp Outline Icons
                Row {
                    anchors {
                        right: parent.right
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 12

                    // Media Widget container (MouseArea wraps Row cleanly from outside — NO collapse!)
                    Item {
                        id: mediaGroup
                        width: mediaRow.implicitWidth
                        height: root.barH - 2
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: mediaRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            // Album art thumbnail
                            Rectangle {
                                width: 22
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.colSurface
                                border.color: root.colDivider
                                border.width: 1
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    smooth: true
                                    source: root.mediaArt
                                    visible: status === Image.Ready
                                }

                                Text {
                                    renderType: Text.NativeRendering
                                    anchors.centerIn: parent
                                    text: ""
                                    font.family: root.fontIcon
                                    font.pixelSize: 13
                                    color: root.colCyan
                                    visible: root.mediaArt === ""
                                }
                            }

                            // 1px vertical purple divider matching video
                            Rectangle {
                                width: 1
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.colBorder
                                antialiasing: false
                            }

                            // Track Title + Artist (always visible, never collapsed)
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 122
                                spacing: 1

                                Text {
                                    renderType: Text.NativeRendering
                                    font.hintingPreference: Font.PreferFullHinting
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: root.mediaTitle
                                    font.family: root.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.colCyan
                                }

                                Text {
                                    renderType: Text.NativeRendering
                                    font.hintingPreference: Font.PreferFullHinting
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: root.mediaArtist
                                    font.family: root.fontMono
                                    font.pixelSize: 9
                                    color: root.colMuted
                                }
                            }

                            // Live 11-bar purple-to-cyan waveform matching video
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                height: 20

                                Repeater {
                                    model: 11
                                    delegate: Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 2
                                        antialiasing: false
                                        height: Math.max(3, Math.min(20, Math.round((root.bars[index] || 0) * 0.20) + 3))
                                        Behavior on height {
                                            NumberAnimation {
                                                duration: 45
                                            }
                                        }
                                        gradient: Gradient {
                                            GradientStop {
                                                position: 0.0
                                                color: root.colCyan
                                            }
                                            GradientStop {
                                                position: 0.5
                                                color: "#ff725cff"
                                            }
                                            GradientStop {
                                                position: 1.0
                                                color: root.colBorder
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Left-click opens the exact video notched media dropdown (|< || >| [ ] x)
                        // Right-click / Middle-click toggles Play/Pause immediately
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                                    if (root.mediaStatus === "") {
                                        Quickshell.execDetached(["spotify"])
                                    } else {
                                        Quickshell.execDetached(["playerctl", "--player=spotify,%any", "play-pause"])
                                        mediaProc.running = true
                                    }
                                } else {
                                    var gx = mediaGroup.mapToItem(barRoot, 0, 0).x
                                    root.openNotch("media", gx - 8, Math.max(228, mediaGroup.width + 16), barWin.width)
                                }
                            }
                        }
                    }

                    // Volume Icon + Cyan Slider + Percentage
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            renderType: Text.NativeRendering
                            text: root.volMuted ? "󰖁" : "󰕾"
                            font.family: root.fontIcon
                            font.pixelSize: 13
                            color: root.colCyan
                            anchors.verticalCenter: parent.verticalCenter

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                                    sysProc.running = true
                                }
                            }
                        }

                        Item {
                            width: 64
                            height: 14
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 3
                                color: root.colDim
                                antialiasing: false
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 3
                                color: root.colCyan
                                antialiasing: false
                                width: Math.round(parent.width * Math.min(1, root.volPct / 100))
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                function setV(mx) {
                                    var p = Math.max(0, Math.min(100, Math.round((mx / width) * 100)))
                                    root.volPct = p
                                    Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", p + "%"])
                                }

                                onPressed: e => setV(e.x)
                                onPositionChanged: e => {
                                    if (pressed) {
                                        setV(e.x)
                                    }
                                }
                                onWheel: w => {
                                    var p = Math.max(0, Math.min(100, root.volPct + (w.angleDelta.y > 0 ? 5 : -5)))
                                    root.volPct = p
                                    Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", p + "%"])
                                }
                            }
                        }

                        Text {
                            renderType: Text.NativeRendering
                            font.hintingPreference: Font.PreferFullHinting
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.volPct + "%"
                            font.family: root.fontMono
                            font.pixelSize: 10
                            color: root.colCyan
                            width: 28
                        }
                    }

                    // 4 Crisp Right Outline Icons: 2x2 Grid, Bell, Gear, Power
                    Item {
                        width: 14
                        height: 14
                        anchors.verticalCenter: parent.verticalCenter

                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            spacing: 2

                            Repeater {
                                model: 4
                                delegate: Rectangle {
                                    width: 5
                                    height: 5
                                    color: "transparent"
                                    border.color: root.colCyan
                                    border.width: 1
                                    antialiasing: false
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    root.popup = ""
                                    Quickshell.execDetached(["bash", "-c", "$HOME/.config/hypr/scripts/theme-shifter.sh"])
                                } else if (mouse.button === Qt.MiddleButton) {
                                    root.toggleModal("replay")
                                } else {
                                    root.toggleModal("launcher")
                                }
                            }
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰂜"
                        font.family: root.fontIcon
                        font.pixelSize: 14
                        color: root.colCyan

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openNotch("notifications", barWin.width - 350, 340, barWin.width)
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: root.fontIcon
                        font.pixelSize: 14
                        color: root.colCyan

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openNotch("settings", barWin.width - 320, 310, barWin.width)
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰐥"
                        font.family: root.fontIcon
                        font.pixelSize: 14
                        color: root.colPink

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleModal("power")
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. FLOATING BOTTOM SYNCED LYRICS PILL
    // =========================================================================
    PanelWindow {
        visible: root.currentLyric !== "" && root.popup === ""
        anchors {
            bottom: true
        }
        margins {
            bottom: 26
        }
        implicitWidth: Math.min(root.screenW - 80, Math.max(140, lyricTxt.implicitWidth + 36))
        implicitHeight: 34
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "#b8120a24"
            border.color: "#669e38e8"
            border.width: 1

            Text {
                id: lyricTxt
                renderType: Text.NativeRendering
                font.hintingPreference: Font.PreferFullHinting
                anchors.centerIn: parent
                text: root.currentLyric
                font.family: root.fontMono
                font.pixelSize: 13
                color: "#ffd8f4ff"
                elide: Text.ElideRight
                width: Math.min(implicitWidth, parent.width - 24)
            }
        }
    }

    // =========================================================================
    // 3. LIVE TOP-RIGHT TOAST NOTIFICATIONS
    // =========================================================================
    PanelWindow {
        visible: root.toastList.length > 0 && root.popup !== "notifications"
        anchors {
            top: true
            right: true
        }
        margins {
            top: root.barH + 10
            right: 12
        }
        implicitWidth: 330
        implicitHeight: Math.min(360, toastCol.implicitHeight + 4)
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        Column {
            id: toastCol
            width: parent.width
            spacing: 8

            Repeater {
                model: root.toastList
                delegate: Rectangle {
                    width: toastCol.width
                    height: modelData.body !== "" ? 68 : 48
                    color: root.colPanel
                    border.color: root.colBorder
                    border.width: 1
                    antialiasing: false

                    Rectangle {
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: 2
                        color: root.colCyan
                    }

                    Column {
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 28
                            topMargin: 8
                            bottomMargin: 8
                        }
                        spacing: 3

                        RowLayout {
                            width: parent.width

                            Text {
                                renderType: Text.NativeRendering
                                text: modelData.appName
                                font.family: root.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: root.colCyan
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Text {
                                renderType: Text.NativeRendering
                                text: "Just now"
                                font.family: root.fontMono
                                font.pixelSize: 9
                                color: root.colMuted
                            }
                        }

                        Text {
                            renderType: Text.NativeRendering
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.summary
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colText
                        }

                        Text {
                            visible: modelData.body !== ""
                            renderType: Text.NativeRendering
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.body
                            font.family: root.fontUi
                            font.pixelSize: 10
                            color: root.colMuted
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        anchors {
                            top: parent.top
                            right: parent.right
                            margins: 8
                        }
                        text: "×"
                        font.family: root.fontMono
                        font.pixelSize: 13
                        color: root.colMuted

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.dismissToast(modelData.uid)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. SEAMLESS NOTCHED DROPDOWNS
    // =========================================================================
    PanelWindow {
        visible: root.isNotchPopup(root.popup)
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: root.popup = ""
        }

        Item {
            x: root.notchX
            y: root.barH - 1
            width: root.notchW
            height: dropLoader.item ? dropLoader.item.implicitHeight : 100
            focus: parent.visible
            Keys.onEscapePressed: root.popup = ""

            Rectangle {
                anchors.fill: parent
                color: root.colPanel
                antialiasing: false
            }
            Rectangle {
                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }
                width: 1
                color: root.colBorder
                antialiasing: false
            }
            Rectangle {
                anchors {
                    right: parent.right
                    top: parent.top
                    bottom: parent.bottom
                }
                width: 1
                color: root.colBorder
                antialiasing: false
            }
            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: 1
                color: root.colBorder
                antialiasing: false
            }

            MouseArea {
                anchors.fill: parent
            }

            Loader {
                id: dropLoader
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
                sourceComponent: root.popup === "calendar" ? calComp
                               : root.popup === "network" ? netComp
                               : root.popup === "media" ? mediaComp
                               : root.popup === "notifications" ? notiComp
                               : root.popup === "settings" ? devComp : null
            }
        }
    }

    // --- CALENDAR ---
    Component {
        id: calComp
        ColumnLayout {
            implicitHeight: 286
            spacing: 10
            readonly property var months: ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]
            readonly property var cells: {
                var first = new Date(root.calYear, root.calMonth, 1)
                var offset = (first.getDay() + 6) % 7
                var start = new Date(root.calYear, root.calMonth, 1 - offset)
                var now = new Date()
                var out = []
                for (var i = 0; i < 42; i++) {
                    var d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
                    out.push({
                        day: d.getDate(),
                        inMonth: d.getMonth() === root.calMonth,
                        isToday: d.getDate() === now.getDate() && d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear()
                    })
                }
                return out
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 14
                Layout.bottomMargin: 4

                Text {
                    renderType: Text.NativeRendering
                    text: "<"
                    font.family: root.fontMono
                    font.pixelSize: 13
                    color: root.colCyan

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.calMonth === 0) {
                                root.calMonth = 11
                                root.calYear--
                            } else {
                                root.calMonth--
                            }
                        }
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
                Text {
                    renderType: Text.NativeRendering
                    text: months[root.calMonth] + " " + root.calYear
                    font.family: root.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: root.colText
                }
                Item {
                    Layout.fillWidth: true
                }
                Text {
                    renderType: Text.NativeRendering
                    text: ">"
                    font.family: root.fontMono
                    font.pixelSize: 13
                    color: root.colCyan

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.calMonth === 11) {
                                root.calMonth = 0
                                root.calYear++
                            } else {
                                root.calMonth++
                            }
                        }
                    }
                }
            }

            Grid {
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                columns: 7
                rowSpacing: 4

                Repeater {
                    model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                    delegate: Item {
                        width: 40
                        height: 22

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: modelData
                            font.family: root.fontMono
                            font.pixelSize: 10
                            color: root.colMuted
                        }
                    }
                }

                Repeater {
                    model: cells
                    delegate: Rectangle {
                        width: 40
                        height: 28
                        color: modelData.isToday ? root.colCyan : "transparent"

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: modelData.day
                            font.family: root.fontMono
                            font.pixelSize: 11
                            font.bold: modelData.isToday
                            color: modelData.isToday ? "#0b0714" : (modelData.inMonth ? root.colText : root.colDim)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                height: 1
                color: root.colDivider
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                Layout.bottomMargin: 12

                Item {
                    Layout.fillWidth: true
                }
                Text {
                    renderType: Text.NativeRendering
                    text: "TODAY   " + root.todayFooter
                    font.family: root.fontMono
                    font.pixelSize: 10
                    color: root.colMuted
                }
            }
        }
    }

    // --- NETWORK / WI-FI DROPDOWN ---
    Component {
        id: netComp
        ColumnLayout {
            implicitHeight: root.wifiEnabled ? Math.max(115, 62 + root.wifiList.length * 32) : 92
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 14
                Layout.bottomMargin: 2

                Text {
                    renderType: Text.NativeRendering
                    text: "WI-FI NETWORKS"
                    font.family: root.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: root.colCyan
                }
                Item {
                    Layout.fillWidth: true
                }
                Rectangle {
                    width: 34
                    height: 18
                    color: "transparent"
                    border.color: root.wifiEnabled ? root.colCyan : root.colMuted
                    border.width: 1

                    Rectangle {
                        width: 12
                        height: 12
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.wifiEnabled ? parent.width - 15 : 3
                        color: root.wifiEnabled ? root.colCyan : root.colText
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var next = !root.wifiEnabled
                            root.wifiEnabled = next
                            Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"])
                            if (next) {
                                wifiProc.running = true
                            }
                        }
                    }
                }
            }

            Text {
                visible: !root.wifiEnabled
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: 14
                renderType: Text.NativeRendering
                text: "Wi-Fi is off"
                font.family: root.fontMono
                font.pixelSize: 11
                color: root.colMuted
            }

            Column {
                visible: root.wifiEnabled
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.bottomMargin: 12
                spacing: 4

                Repeater {
                    model: root.wifiList
                    delegate: Rectangle {
                        width: parent.width
                        height: 28
                        color: modelData.active ? root.colSelBg : (wNetMa.containsMouse ? root.colSurface : "transparent")
                        border.color: modelData.active ? root.colCyan : root.colDivider
                        border.width: 1

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                            }

                            Text {
                                renderType: Text.NativeRendering
                                text: modelData.ssid
                                font.family: root.fontMono
                                font.pixelSize: 10
                                color: modelData.active ? root.colCyan : root.colText
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                renderType: Text.NativeRendering
                                text: modelData.signal + "%"
                                font.family: root.fontMono
                                font.pixelSize: 9
                                color: root.colMuted
                            }
                        }

                        MouseArea {
                            id: wNetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                                root.popup = ""
                            }
                        }
                    }
                }
            }
        }
    }

    // --- VIDEO-EXACT OUTLINE MEDIA CONTROLS DROPDOWN (|<   ▯▯   >|   [ ]   ×) ---
    Component {
        id: mediaComp
        Item {
            implicitHeight: 54

            Row {
                anchors.centerIn: parent
                spacing: 24

                // 1. Previous (|< thin outline)
                Canvas {
                    id: prevCanvas
                    width: 18
                    height: 18
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = prevMa.containsMouse ? "#ffffff" : "#00e5ff"
                        ctx.lineWidth = 1.3
                        ctx.beginPath()
                        ctx.moveTo(4, 3)
                        ctx.lineTo(4, 15)
                        ctx.moveTo(14, 3)
                        ctx.lineTo(6, 9)
                        ctx.lineTo(14, 15)
                        ctx.closePath()
                        ctx.stroke()
                    }
                    MouseArea {
                        id: prevMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: prevCanvas.requestPaint()
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "--player=spotify,%any", "previous"])
                            mediaProc.running = true
                        }
                    }
                }

                // 2. Play / Pause (hollow double bars when Playing, hollow triangle when Paused)
                Canvas {
                    id: ppCanvas
                    width: 18
                    height: 18
                    property bool playing: root.mediaStatus === "Playing"
                    onPlayingChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = dropPpMa.containsMouse ? "#ffffff" : "#00e5ff"
                        ctx.lineWidth = 1.3
                        if (playing) {
                            ctx.strokeRect(4, 3, 3.5, 12)
                            ctx.strokeRect(10.5, 3, 3.5, 12)
                        } else {
                            ctx.beginPath()
                            ctx.moveTo(5, 3)
                            ctx.lineTo(14, 9)
                            ctx.lineTo(5, 15)
                            ctx.closePath()
                            ctx.stroke()
                        }
                    }
                    MouseArea {
                        id: dropPpMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: ppCanvas.requestPaint()
                        onClicked: {
                            if (root.mediaStatus === "") {
                                Quickshell.execDetached(["spotify"])
                            } else {
                                Quickshell.execDetached(["playerctl", "--player=spotify,%any", "play-pause"])
                                mediaProc.running = true
                            }
                        }
                    }
                }

                // 3. Next (>| thin outline)
                Canvas {
                    id: nextCanvas
                    width: 18
                    height: 18
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = nextMa.containsMouse ? "#ffffff" : "#00e5ff"
                        ctx.lineWidth = 1.3
                        ctx.beginPath()
                        ctx.moveTo(4, 3)
                        ctx.lineTo(12, 9)
                        ctx.lineTo(4, 15)
                        ctx.closePath()
                        ctx.moveTo(14, 3)
                        ctx.lineTo(14, 15)
                        ctx.stroke()
                    }
                    MouseArea {
                        id: nextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: nextCanvas.requestPaint()
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "--player=spotify,%any", "next"])
                            mediaProc.running = true
                        }
                    }
                }

                // 4. Focus Player ([ ] corner brackets outline)
                Canvas {
                    id: focusCanvas
                    width: 18
                    height: 18
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = focusMa.containsMouse ? "#ffffff" : "#00e5ff"
                        ctx.lineWidth = 1.3
                        ctx.beginPath()
                        ctx.moveTo(3, 7); ctx.lineTo(3, 3); ctx.lineTo(7, 3)
                        ctx.moveTo(11, 3); ctx.lineTo(15, 3); ctx.lineTo(15, 7)
                        ctx.moveTo(15, 11); ctx.lineTo(15, 15); ctx.lineTo(11, 15)
                        ctx.moveTo(7, 15); ctx.lineTo(3, 15); ctx.lineTo(3, 11)
                        ctx.stroke()
                    }
                    MouseArea {
                        id: focusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: focusCanvas.requestPaint()
                        onClicked: {
                            root.popup = ""
                            Hyprland.dispatch('hl.dsp.focus({ window = "class:^(' + root.mediaPlayer + '|Spotify|spotify)$" })')
                        }
                    }
                }

                // 5. Stop / Close (× thin pink outline)
                Canvas {
                    id: stopCanvas
                    width: 18
                    height: 18
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = stopMa.containsMouse ? "#ffffff" : "#e83a6f"
                        ctx.lineWidth = 1.4
                        ctx.beginPath()
                        ctx.moveTo(4, 4); ctx.lineTo(14, 14)
                        ctx.moveTo(14, 4); ctx.lineTo(4, 14)
                        ctx.stroke()
                    }
                    MouseArea {
                        id: stopMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: stopCanvas.requestPaint()
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "--player=spotify,%any", "stop"])
                            root.popup = ""
                            mediaProc.running = true
                        }
                    }
                }
            }
        }
    }

    // --- NOTIFICATIONS HISTORY ---
    Component {
        id: notiComp
        ColumnLayout {
            readonly property var items: notiServer.trackedNotifications ? notiServer.trackedNotifications.values : []
            implicitHeight: Math.min(360, items.length === 0 ? 110 : 54 + items.length * 64)
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 14
                Layout.bottomMargin: 4

                Text {
                    renderType: Text.NativeRendering
                    text: "NOTIFICATIONS"
                    font.family: root.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: root.colCyan
                }
                Item {
                    Layout.fillWidth: true
                }
                Text {
                    renderType: Text.NativeRendering
                    text: "CLEAR"
                    font.family: root.fontMono
                    font.pixelSize: 11
                    color: root.colCyan

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            for (var i = items.length - 1; i >= 0; i--) {
                                items[i].dismiss()
                            }
                        }
                    }
                }
            }

            Text {
                visible: items.length === 0
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: 18
                renderType: Text.NativeRendering
                text: "No notifications"
                font.family: root.fontMono
                font.pixelSize: 11
                color: root.colMuted
            }

            ListView {
                visible: items.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.bottomMargin: 12
                clip: true
                spacing: 6
                model: items

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 58
                    color: root.colSurface
                    border.color: root.colDivider
                    border.width: 1

                    Column {
                        anchors {
                            fill: parent
                            margins: 8
                        }
                        spacing: 2

                        RowLayout {
                            width: parent.width

                            Text {
                                renderType: Text.NativeRendering
                                text: modelData.appName || "System"
                                font.family: root.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: root.colCyan
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Text {
                                renderType: Text.NativeRendering
                                text: "Just now"
                                font.family: root.fontMono
                                font.pixelSize: 9
                                color: root.colMuted
                            }
                        }

                        Text {
                            renderType: Text.NativeRendering
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.summary || "Alert"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colText
                        }

                        Text {
                            renderType: Text.NativeRendering
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.body || ""
                            font.family: root.fontUi
                            font.pixelSize: 10
                            color: root.colMuted
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: modelData.dismiss()
                    }
                }
            }
        }
    }

    // --- DEVICE SETTINGS ---
    Component {
        id: devComp
        ColumnLayout {
            implicitHeight: root.devTab === "MOUSE" ? 450 : 280
            spacing: 12

            Text {
                renderType: Text.NativeRendering
                Layout.topMargin: 14
                Layout.leftMargin: 14
                text: "DEVICE SETTINGS"
                font.family: root.fontMono
                font.pixelSize: 11
                font.bold: true
                color: root.colCyan
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                spacing: 0

                Repeater {
                    model: ["AUDIO", "MOUSE"]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        color: root.devTab === modelData ? root.colCyan : "transparent"

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: modelData
                            font.family: root.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: root.devTab === modelData ? "#0b0714" : root.colText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.devTab = modelData
                        }
                    }
                }
            }

            // MOUSE TAB
            ColumnLayout {
                visible: root.devTab === "MOUSE"
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        renderType: Text.NativeRendering
                        text: "SENSITIVITY"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: root.mouseSens.toFixed(1)
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colCyan
                    }
                }

                Item {
                    Layout.fillWidth: true
                    height: 14

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 3
                        color: root.colDim
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 3
                        color: root.colCyan
                        width: parent.width * ((root.mouseSens + 1.0) / 2.0)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8
                        height: 10
                        color: root.colCyan
                        x: parent.width * ((root.mouseSens + 1.0) / 2.0) - 4
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function upd(mx) {
                            var v = Math.round(((Math.max(0, Math.min(1, mx / width)) * 2.0) - 1.0) * 10) / 10
                            root.mouseSens = v
                            Quickshell.execDetached(["hyprctl", "keyword", "input:sensitivity", String(v)])
                        }

                        onPressed: e => upd(e.x)
                        onPositionChanged: e => {
                            if (pressed) {
                                upd(e.x)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        renderType: Text.NativeRendering
                        text: "SCROLL FACTOR"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: root.scrollFac.toFixed(1)
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colCyan
                    }
                }

                Item {
                    Layout.fillWidth: true
                    height: 14

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 3
                        color: root.colDim
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 3
                        color: root.colCyan
                        width: parent.width * (root.scrollFac / 2.0)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8
                        height: 10
                        color: root.colCyan
                        x: parent.width * (root.scrollFac / 2.0) - 4
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function upd(mx) {
                            var v = Math.round((Math.max(0.1, Math.min(2.0, (mx / width) * 2.0))) * 10) / 10
                            root.scrollFac = v
                            Quickshell.execDetached(["hyprctl", "keyword", "input:scroll_factor", String(v)])
                        }

                        onPressed: e => upd(e.x)
                        onPositionChanged: e => {
                            if (pressed) {
                                upd(e.x)
                            }
                        }
                    }
                }

                Text {
                    renderType: Text.NativeRendering
                    text: "DPI"
                    font.family: root.fontMono
                    font.pixelSize: 10
                    color: root.colMuted
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: [800, 1600, 2400, 3200, 5600, 7200, 8000]
                        delegate: Rectangle {
                            width: 44
                            height: 26
                            color: root.dpiVal === modelData ? root.colCyan : "transparent"

                            Text {
                                renderType: Text.NativeRendering
                                anchors.centerIn: parent
                                text: modelData
                                font.family: root.fontMono
                                font.pixelSize: 10
                                font.bold: root.dpiVal === modelData
                                color: root.dpiVal === modelData ? "#0b0714" : root.colText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.dpiVal = modelData
                            }
                        }
                    }
                }

                Text {
                    renderType: Text.NativeRendering
                    text: "POLLING RATE"
                    font.family: root.fontMono
                    font.pixelSize: 10
                    color: root.colMuted
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: [125, 250, 500, 1000]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 26
                            color: root.pollVal === modelData ? root.colCyan : "transparent"

                            Text {
                                renderType: Text.NativeRendering
                                anchors.centerIn: parent
                                text: modelData + " Hz"
                                font.family: root.fontMono
                                font.pixelSize: 10
                                font.bold: root.pollVal === modelData
                                color: root.pollVal === modelData ? "#0b0714" : root.colText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.pollVal = modelData
                            }
                        }
                    }
                }

                Repeater {
                    model: [
                        { label: "MOTION SYNC", key: "m" },
                        { label: "RIPPLE CONTROL", key: "r" },
                        { label: "ANGLE SNAP", key: "a" }
                    ]
                    delegate: RowLayout {
                        Layout.fillWidth: true
                        property bool isOn: modelData.key === "m" ? root.optMotion : (modelData.key === "r" ? root.optRipple : root.optSnap)

                        Text {
                            renderType: Text.NativeRendering
                            text: modelData.label
                            font.family: root.fontMono
                            font.pixelSize: 10
                            color: root.colText
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            width: 34
                            height: 18
                            color: "transparent"
                            border.color: root.colMuted
                            border.width: 1

                            Rectangle {
                                width: 12
                                height: 12
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.parent.isOn ? parent.width - 15 : 3
                                color: parent.parent.isOn ? root.colCyan : root.colText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.key === "m") {
                                        root.optMotion = !root.optMotion
                                        Quickshell.execDetached(["hyprctl", "keyword", "input:accel_profile", root.optMotion ? "flat" : "adaptive"])
                                    } else if (modelData.key === "r") {
                                        root.optRipple = !root.optRipple
                                    } else {
                                        root.optSnap = !root.optSnap
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    spacing: 8
                    Layout.bottomMargin: 12

                    Text {
                        renderType: Text.NativeRendering
                        text: root.batPct
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colCyan
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: "Local data"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                }
            }

            // AUDIO TAB
            ColumnLayout {
                visible: root.devTab === "AUDIO"
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                Layout.bottomMargin: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        renderType: Text.NativeRendering
                        text: "OUTPUT VOLUME"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: root.volPct + "%"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colCyan
                    }
                }

                Item {
                    Layout.fillWidth: true
                    height: 14

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 3
                        color: root.colDim
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 3
                        color: root.colCyan
                        width: parent.width * Math.min(1, root.volPct / 100)
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: e => {
                            root.volPct = Math.max(0, Math.min(100, Math.round((e.x / width) * 100)))
                            Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", root.volPct + "%"])
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        renderType: Text.NativeRendering
                        text: "BRIGHTNESS"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: root.brightPct + "%"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colCyan
                    }
                }

                Item {
                    Layout.fillWidth: true
                    height: 14

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 3
                        color: root.colDim
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 3
                        color: root.colPurple
                        width: parent.width * Math.min(1, root.brightPct / 100)
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: e => {
                            root.brightPct = Math.max(5, Math.min(100, Math.round((e.x / width) * 100)))
                            Quickshell.execDetached(["brightnessctl", "set", root.brightPct + "%"])
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        color: root.colSurface
                        border.color: root.colCyan
                        border.width: 1

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: "REPLAY HUD"
                            font.family: root.fontMono
                            font.pixelSize: 10
                            color: root.colCyan
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleModal("replay")
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        color: root.colSurface
                        border.color: root.colBorder
                        border.width: 1

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: "SWITCH THEME"
                            font.family: root.fontMono
                            font.pixelSize: 10
                            color: root.colPurple
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.popup = ""
                                Quickshell.execDetached(["bash", "-c", "$HOME/.config/hypr/scripts/theme-shifter.sh"])
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. ALT-TAB VISUAL WINDOW SWITCHER OVERLAY
    // =========================================================================
    PanelWindow {
        visible: root.popup === "switcher"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        color: "#8807040e"

        MouseArea {
            anchors.fill: parent
            onClicked: root.popup = ""
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, Math.max(240, root.clientList.length * 196 + 24))
            height: 158
            color: root.colPanel
            border.color: root.colBorder
            border.width: 1
            antialiasing: false
            focus: root.popup === "switcher"
            Keys.onEscapePressed: root.popup = ""
            Keys.onLeftPressed: {
                if (root.clientList.length > 0) {
                    root.switchIdx = (root.switchIdx + root.clientList.length - 1) % root.clientList.length
                }
            }
            Keys.onRightPressed: {
                if (root.clientList.length > 0) {
                    root.switchIdx = (root.switchIdx + 1) % root.clientList.length
                }
            }
            Keys.onTabPressed: {
                if (root.clientList.length > 0) {
                    root.switchIdx = (root.switchIdx + 1) % root.clientList.length
                }
            }
            Keys.onReturnPressed: {
                if (root.clientList.length > 0 && root.clientList[root.switchIdx]) {
                    var addr = root.clientList[root.switchIdx].address
                    root.popup = ""
                    Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })')
                }
            }

            MouseArea {
                anchors.fill: parent
            }

            Row {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: root.clientList
                    delegate: Rectangle {
                        width: 184
                        height: 136
                        property bool sel: root.switchIdx === index
                        color: sel ? "#ff0d1c29" : "#ff0a0c18"
                        border.color: sel ? root.colCyan : root.colBorder
                        border.width: sel ? 2 : 1

                        Column {
                            anchors {
                                fill: parent
                                margins: 8
                            }
                            spacing: 6

                            Rectangle {
                                width: parent.width
                                height: 92
                                color: "#ff090d1a"
                                border.color: sel ? "#6600e5ff" : "#449e38e8"
                                border.width: 1

                                Text {
                                    renderType: Text.NativeRendering
                                    anchors {
                                        top: parent.top
                                        left: parent.left
                                        margins: 6
                                    }
                                    text: "WS " + root.kanji[Math.max(0, Math.min(9, modelData.workspace.id - 1))]
                                    font.family: root.fontCjk
                                    font.pixelSize: 10
                                    color: root.colPurple
                                }

                                Text {
                                    renderType: Text.NativeRendering
                                    anchors.centerIn: parent
                                    text: (modelData.class || "app").toUpperCase()
                                    font.family: root.fontMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: sel ? root.colCyan : root.colMuted
                                    elide: Text.ElideRight
                                    width: parent.width - 16
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            Text {
                                renderType: Text.NativeRendering
                                width: parent.width
                                elide: Text.ElideRight
                                text: modelData.title || modelData.class
                                font.family: root.fontMono
                                font.pixelSize: 10
                                color: sel ? root.colText : root.colMuted
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.switchIdx = index
                            onClicked: {
                                root.popup = ""
                                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + modelData.address + '" })')
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 6. CENTERED BOTTOM-SEARCH APP LAUNCHER
    // =========================================================================
    PanelWindow {
        id: launchWin
        visible: root.popup === "launcher"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        color: "#6607040e"

        property string query: ""
        property var apps: {
            var q = query.trim().toLowerCase()
            var raw = (DesktopEntries.applications && DesktopEntries.applications.values) ? DesktopEntries.applications.values : []
            return raw
                .filter(a => a && !a.noDisplay && (q === "" || (a.name || "").toLowerCase().indexOf(q) !== -1))
                .sort((a, b) => (a.name || "").localeCompare(b.name || ""))
        }

        onVisibleChanged: {
            if (visible) {
                launchInput.text = ""
                query = ""
                root.launchIdx = 0
                launchInput.forceActiveFocus()
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.popup = ""
        }

        Rectangle {
            anchors.centerIn: parent
            width: 340
            height: launchWin.apps.length > 0 ? Math.min(250, 56 + launchWin.apps.length * 36) : 52
            color: root.colPanel
            border.color: root.colBorder
            border.width: 1
            antialiasing: false

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    margins: 8
                }
                spacing: 6

                ListView {
                    visible: launchWin.apps.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: launchWin.apps
                    currentIndex: root.launchIdx

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 32
                        property bool sel: index === root.launchIdx
                        color: sel ? root.colSelBg : "transparent"
                        border.color: sel ? root.colCyan : "transparent"
                        border.width: 1

                        Row {
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                            }
                            spacing: 8

                            Image {
                                width: 16
                                height: 16
                                anchors.verticalCenter: parent.verticalCenter
                                source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                visible: status === Image.Ready
                            }

                            Text {
                                renderType: Text.NativeRendering
                                font.hintingPreference: Font.PreferFullHinting
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.name || ""
                                font.family: root.fontUi
                                font.pixelSize: 12
                                color: sel ? root.colText : "#ffc7bddb"
                                elide: Text.ElideRight
                                width: parent.width - 28
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.launchIdx = index
                            onClicked: {
                                modelData.execute()
                                root.popup = ""
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    color: "#ff0b0614"
                    border.color: root.colCyan
                    border.width: 1

                    Text {
                        visible: launchInput.text === ""
                        renderType: Text.NativeRendering
                        anchors {
                            verticalCenter: parent.verticalCenter
                            left: parent.left
                            leftMargin: 10
                        }
                        text: "Search apps..."
                        font.family: root.fontMono
                        font.pixelSize: 12
                        color: root.colMuted
                    }

                    TextInput {
                        id: launchInput
                        anchors {
                            fill: parent
                            leftMargin: 10
                            rightMargin: 10
                        }
                        verticalAlignment: TextInput.AlignVCenter
                        color: root.colCyan
                        selectionColor: root.colSelBg
                        selectedTextColor: root.colText
                        font.family: root.fontMono
                        font.pixelSize: 12
                        clip: true
                        onTextChanged: {
                            launchWin.query = text
                            root.launchIdx = 0
                        }
                        Keys.onEscapePressed: root.popup = ""
                        Keys.onUpPressed: {
                            if (launchWin.apps.length > 0) {
                                root.launchIdx = Math.max(0, root.launchIdx - 1)
                            }
                        }
                        Keys.onDownPressed: {
                            if (launchWin.apps.length > 0) {
                                root.launchIdx = Math.min(launchWin.apps.length - 1, root.launchIdx + 1)
                            }
                        }
                        Keys.onReturnPressed: {
                            if (launchWin.apps.length > 0 && launchWin.apps[root.launchIdx]) {
                                launchWin.apps[root.launchIdx].execute()
                                root.popup = ""
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 7. TOP-CENTER REPLAY / RECORD HUD
    // =========================================================================
    PanelWindow {
        visible: root.popup === "replay"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.replaySettingsOpen = false
                root.popup = ""
            }
        }

        Column {
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: root.barH + 18
            }
            spacing: 8
            focus: root.popup === "replay"
            Keys.onEscapePressed: {
                root.replaySettingsOpen = false
                root.popup = ""
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 310
                height: 38
                color: root.colPanel
                border.color: root.colBorder
                border.width: 1

                MouseArea {
                    anchors.fill: parent
                }

                RowLayout {
                    anchors {
                        fill: parent
                        margins: 5
                    }
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.colSelBg
                        border.color: root.colCyan
                        border.width: 1

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: "󰑋  Replay"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colCyan
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var f = "replay_" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".mp4"
                                Quickshell.execDetached([
                                    "sh", "-c",
                                    "pkill -SIGUSR1 -f gpu-screen-recorder 2>/dev/null || (timeout 10 wf-recorder -f \"$HOME/Videos/Captures/" + f + "\" >/dev/null 2>&1); notify-send -a 'Replay' 'Replay saved' '" + f + "'"
                                ])
                                root.popup = ""
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.isRecording ? "#55e83a6f" : root.colSurface
                        border.color: root.isRecording ? root.colPink : root.colBorder
                        border.width: 1

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: root.isRecording ? "■  Stop" : "●  Record"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.isRecording ? root.colPink : root.colText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.isRecording) {
                                    root.isRecording = false
                                    Quickshell.execDetached(["sh", "-c", "pkill -SIGINT -x wf-recorder; notify-send -a 'Recorder' 'Recording saved' 'Saved in ~/Videos/Screen Recordings'"])
                                } else {
                                    root.isRecording = true
                                    var f = "rec_" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".mp4"
                                    var audioFlag = root.recAudio ? " -a" : ""
                                    Quickshell.execDetached(["sh", "-c", "wf-recorder -r " + root.recFps + audioFlag + " -f \"$HOME/Videos/Screen Recordings/" + f + "\""])
                                }
                                root.popup = ""
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.replaySettingsOpen ? root.colSelBg : root.colSurface
                        border.color: root.replaySettingsOpen ? root.colCyan : root.colBorder
                        border.width: 1

                        Text {
                            renderType: Text.NativeRendering
                            anchors.centerIn: parent
                            text: "  Settings"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colCyan
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.replaySettingsOpen = !root.replaySettingsOpen
                        }
                    }
                }
            }

            Rectangle {
                visible: root.replaySettingsOpen
                width: 410
                height: 210
                color: root.colPanel
                border.color: root.colBorder
                border.width: 1

                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    anchors {
                        fill: parent
                        margins: 14
                    }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            renderType: Text.NativeRendering
                            text: "Frame rate"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colCyan
                            Layout.preferredWidth: 110
                        }

                        Row {
                            spacing: 6

                            Repeater {
                                model: ["30", "60"]
                                delegate: Rectangle {
                                    width: 64
                                    height: 24
                                    color: root.recFps === modelData ? root.colSelBg : root.colSurface
                                    border.color: root.recFps === modelData ? root.colCyan : root.colBorder
                                    border.width: 1

                                    Text {
                                        renderType: Text.NativeRendering
                                        anchors.centerIn: parent
                                        text: modelData + " fps"
                                        font.family: root.fontMono
                                        font.pixelSize: 10
                                        color: root.colText
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.recFps = modelData
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            renderType: Text.NativeRendering
                            text: "Quality"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colCyan
                            Layout.preferredWidth: 110
                        }

                        Row {
                            spacing: 6

                            Repeater {
                                model: ["Medium", "High", "Ultra"]
                                delegate: Rectangle {
                                    width: 72
                                    height: 24
                                    color: root.recQuality === modelData ? root.colSelBg : root.colSurface
                                    border.color: root.recQuality === modelData ? root.colCyan : root.colBorder
                                    border.width: 1

                                    Text {
                                        renderType: Text.NativeRendering
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.family: root.fontMono
                                        font.pixelSize: 10
                                        color: root.colText
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.recQuality = modelData
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            renderType: Text.NativeRendering
                            text: "Audio"
                            font.family: root.fontMono
                            font.pixelSize: 11
                            color: root.colCyan
                            Layout.preferredWidth: 110
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            color: root.recAudio ? root.colPurple : "transparent"
                            border.color: root.colCyan
                            border.width: 1

                            Text {
                                visible: root.recAudio
                                renderType: Text.NativeRendering
                                anchors.centerIn: parent
                                text: "✓"
                                font.pixelSize: 10
                                color: "#0b0714"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.recAudio = !root.recAudio
                            }
                        }

                        Text {
                            renderType: Text.NativeRendering
                            text: "Record desktop audio"
                            font.family: root.fontMono
                            font.pixelSize: 10
                            color: root.colText
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        text: "Replay folder:     ~/Videos/Captures"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                    Text {
                        renderType: Text.NativeRendering
                        text: "Recording folder:  ~/Videos/Screen Recordings"
                        font.family: root.fontMono
                        font.pixelSize: 10
                        color: root.colMuted
                    }
                }
            }
        }
    }

    // =========================================================================
    // 8. CENTERED VERTICAL POWER MENU
    // =========================================================================
    PanelWindow {
        visible: root.popup === "power"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        color: "#b807040e"

        MouseArea {
            anchors.fill: parent
            onClicked: root.popup = ""
        }

        Rectangle {
            anchors.centerIn: parent
            width: 230
            height: 184
            color: root.colPanel
            border.color: root.colBorder
            border.width: 1
            antialiasing: false
            focus: root.popup === "power"
            Keys.onEscapePressed: root.popup = ""
            Keys.onUpPressed: root.pwrIdx = (root.pwrIdx + 3) % 4
            Keys.onDownPressed: root.pwrIdx = (root.pwrIdx + 1) % 4
            Keys.onReturnPressed: {
                var cmds = [
                    ["systemctl", "poweroff"],
                    ["systemctl", "reboot"],
                    ["hyprctl", "dispatch", "hl.dsp.exit()"],
                    ["sh", "-c", "hyprlock || loginctl lock-session"]
                ]
                root.popup = ""
                Quickshell.execDetached(cmds[root.pwrIdx])
            }

            MouseArea {
                anchors.fill: parent
            }

            Column {
                anchors {
                    fill: parent
                    margins: 10
                }
                spacing: 4

                Repeater {
                    model: [
                        { icon: "󰐥", label: "SHUT DOWN", cmd: ["systemctl", "poweroff"] },
                        { icon: "󰜉", label: "REBOOT",    cmd: ["systemctl", "reboot"] },
                        { icon: "󰍃", label: "LOG OUT",   cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
                        { icon: "󰌾", label: "LOCK",      cmd: ["sh", "-c", "hyprlock || loginctl lock-session"] }
                    ]
                    delegate: Rectangle {
                        width: parent.width
                        height: 38
                        property bool sel: root.pwrIdx === index
                        color: sel ? root.colSelBg : "transparent"
                        border.color: sel ? root.colCyan : "transparent"
                        border.width: 1

                        Row {
                            anchors {
                                left: parent.left
                                leftMargin: 12
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 12

                            Text {
                                renderType: Text.NativeRendering
                                text: modelData.icon
                                font.family: root.fontIcon
                                font.pixelSize: 13
                                color: sel ? root.colPink : root.colPurple
                            }
                            Text {
                                renderType: Text.NativeRendering
                                text: modelData.label
                                font.family: root.fontMono
                                font.pixelSize: 11
                                color: sel ? root.colText : root.colMuted
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.pwrIdx = index
                            onClicked: {
                                root.popup = ""
                                Quickshell.execDetached(modelData.cmd)
                            }
                        }
                    }
                }
            }
        }
    }
}

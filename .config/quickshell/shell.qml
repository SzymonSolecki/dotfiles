//@ pragma UseQApplication
// Pill-style top bar for Quickshell + Hyprland (Lua config) + SwayNC
//
// Bar background is fully transparent; every module is its own rounded pill with a
// translucent fill and a thin border. Blur comes from a Hyprland layer rule (see README
// in the chat / bottom of this file).
//
// Fonts: Fira Sans SemiBold + Font Awesome 6 Free (Solid)

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris

ShellRoot {
    id: root

    // ---------- Theme ----------
    // All colors come from Theme.qml (generated live by matugen)
    readonly property color fg: Theme.text
    readonly property color fgDim: Theme.textDim
    readonly property color pillActive: Theme.activeFill
    readonly property color pillHover: Theme.hover
    readonly property color alert: Theme.alert
    readonly property int barHeight: 38

    // ---------- Power menu settings ----------
    property bool useUwsm: false                 // true -> log out with `uwsm stop`
    property var lockCommand: ["hyprlock"]       // change to your locker

    function powerAction(action) {
        switch (action) {
        case "lock":
            Quickshell.execDetached(root.lockCommand);
            break;
        case "logout":
            if (root.useUwsm) Quickshell.execDetached(["uwsm", "stop"]);
            else Hyprland.dispatch("hl.dsp.exit()");
            break;
        case "reboot":
            Quickshell.execDetached(["systemctl", "reboot"]);
            break;
        case "poweroff":
            Quickshell.execDetached(["systemctl", "poweroff"]);
            break;
        }
    }

    // ---------- Special workspace icons ----------
    // special:<name> -> freedesktop icon name. Unlisted names try the name itself
    // (so `special:steam` automatically finds the "steam" icon).
    readonly property var specialIcons: ({
        "magic": "applications-system",
        "scratchpad": "utilities-terminal",
        "term": "utilities-terminal",
        "terminal": "utilities-terminal",
        "browser": "web-browser",
        "music": "multimedia-audio-player",
        "notes": "accessories-text-editor",
        "files": "system-file-manager"
    })

    // ---------- Special workspace GLYPHS (checked first) ----------
    // special:<name> -> Font Awesome 6 glyph. brand: true uses "Font Awesome 6 Brands",
    // otherwise "Font Awesome 6 Free" (Solid). Add your own entries here.
    readonly property var specialGlyphs: ({
        "spotify":    { g: "\uf1bc", brand: true },    // spotify
        "messanger":  { g: "\uf39f", brand: true },    // facebook-messenger (your spelling)
        "messenger":  { g: "\uf39f", brand: true },    // same, correct spelling
        "social":     { g: "\uf392", brand: true },    // discord
        "scratchpad": { g: "\uf120", brand: false },
        "Gaming": { g: "\uf11b", brand: true },
        "Alt": { g: "\uf007", brand: false },
    })

    // Fallback when a special workspace has no glyph above: theme icon by name
    function specialIcon(wsName) {
        const n = wsName.replace("special:", "");
        return Quickshell.iconPath(root.specialIcons[n] ?? n, "view-grid-symbolic");
    }

    // ---------- SwayNC state (count + do-not-disturb) ----------
    property int notifCount: 0
    property bool dnd: false

    Process {
        id: swayncWatcher
        command: ["swaync-client", "-swb"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const o = JSON.parse(line);
                    root.notifCount = parseInt(o.text) || 0;
                    root.dnd = (o.alt ?? "").indexOf("dnd") !== -1;
                } catch (e) {}
            }
        }
        onExited: restartTimer.start()
    }
    Timer {
        id: restartTimer
        interval: 2000
        onTriggered: swayncWatcher.running = true
    }

    // ---------- Now playing (MPRIS) ----------
    // First match wins: Spotify, then ncspot. Add more names (lowercase) if you like.
    property var musicPlayers: ["spotify", "ncspot"]

    readonly property var player: {
        const list = Mpris.players.values;
        for (const name of root.musicPlayers) {
            const p = list.find(x =>
                (x.identity ?? "").toLowerCase().includes(name)
                || (x.dbusName ?? "").toLowerCase().includes(name));
            if (p) return p;
        }
        return null;
    }

    // ---------- Audio ----------
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // =====================================================================
    // Reusable components
    // =====================================================================

    // Text in Fira Sans SemiBold
    component Txt: Text {
        Layout.alignment: Qt.AlignVCenter
        color: Theme.text
        font.family: "Fira Sans"
        font.weight: Font.DemiBold
        font.pixelSize: 15
    }

    // Font Awesome 6 Free (Solid) glyph
    component Icon: Text {
        Layout.alignment: Qt.AlignVCenter
        color: Theme.text
        font.family: "Font Awesome 6 Free"
        font.weight: Font.Black          // 900 = Solid style
        font.pixelSize: 15
    }

    // Thin vertical bar between modules
    component Sep: Rectangle {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredWidth: 1
        Layout.preferredHeight: 16
        color: Theme.separator
    }

    // Rounded translucent module with thin border. Children go inside a RowLayout.
    component Pill: Rectangle {
        id: pill
        default property alias content: inner.data
        property bool interactive: false
        property color borderTint: Theme.border
        signal clicked()
        signal middleClicked()
        signal rightClicked()
        signal scrolled(real dy)

        Layout.alignment: Qt.AlignVCenter
        implicitHeight: 28
        implicitWidth: inner.implicitWidth + 22
        radius: 10
        color: Theme.pillFill
        border.width: 1
        border.color: (interactive && ma.containsMouse) ? Theme.borderHover : borderTint

        MouseArea {
            id: ma
            anchors.fill: parent
            enabled: pill.interactive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton) pill.middleClicked();
                else if (mouse.button === Qt.RightButton) pill.rightClicked();
                else pill.clicked();
            }
            onWheel: w => pill.scrolled(w.angleDelta.y)
        }

        RowLayout {
            id: inner
            anchors.centerIn: parent
            spacing: 7
        }
    }

    // One row of the power menu
    component PowerItem: Rectangle {
        id: item
        property string icon
        property string label
        property bool danger: false
        signal triggered()

        Layout.fillWidth: true
        implicitHeight: 34
        radius: 8
        color: pm.containsMouse
            ? (danger ? Theme.withAlpha(Theme.alert, 0.18) : Theme.hover)
            : "transparent"

        MouseArea {
            id: pm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: item.triggered()
        }
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 12
            Icon {
                text: item.icon
                Layout.preferredWidth: 18
                horizontalAlignment: Text.AlignHCenter
                color: item.danger ? Theme.alert : Theme.text
            }
            Txt {
                Layout.fillWidth: true
                text: item.label
                color: item.danger ? Theme.alert : Theme.text
            }
        }
    }

    // Small square icon button (calendar arrows)
    component NavButton: Rectangle {
        id: nb
        property string icon
        signal clicked()
        implicitWidth: 30
        implicitHeight: 28
        radius: 8
        color: nbm.containsMouse ? Theme.hover : "transparent"
        Icon { anchors.centerIn: parent; text: nb.icon; font.pixelSize: 15 }
        MouseArea {
            id: nbm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nb.clicked()
        }
    }

    // Text button / segmented-control item; `active` fills it
    component TextButton: Rectangle {
        id: tb
        property string label
        property bool active: false
        property int fontSize: 15
        signal clicked()
        implicitWidth: tbt.implicitWidth + 20
        implicitHeight: 28
        radius: 8
        color: active ? Theme.activeFill : (tbm.containsMouse ? Theme.hover : "transparent")
        Txt {
            id: tbt
            anchors.centerIn: parent
            text: tb.label
            font.pixelSize: tb.fontSize
            color: tb.active ? Theme.activeText : Theme.text
        }
        MouseArea {
            id: tbm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tb.clicked()
        }
    }

    // One month: title, weekday header, 6x7 day grid (Monday first)
    component MonthGrid: ColumnLayout {
        id: mg
        property int year
        property int month                       // 0-11
        property int refYear: year               // year shown in header; title adds year if different
        property var today: new Date()
        property bool compact: false
        property bool emphasized: true
        property bool mondayFirst: true
        signal titleClicked()

        readonly property int cell: compact ? 20 : 28
        readonly property int offset: {
            const d = new Date(year, month, 1).getDay();
            return mondayFirst ? (d + 6) % 7 : d;
        }
        readonly property int daysIn: new Date(year, month + 1, 0).getDate()

        spacing: compact ? 3 : 6

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: {
                const n = Qt.locale().monthName(mg.month, Locale.LongFormat);
                return n.charAt(0).toUpperCase() + n.slice(1)
                    + (mg.year !== mg.refYear ? " " + mg.year : "");
            }
            font.pixelSize: mg.compact ? 14 : 16
            color: mg.emphasized ? Theme.text : Theme.textDim
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mg.titleClicked()
            }
        }

        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: 7
                delegate: Txt {
                    required property int index
                    Layout.preferredWidth: mg.cell
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName(mg.mondayFirst ? (index + 1) % 7 : index,
                                              Locale.ShortFormat).substring(0, 2)
                    color: Theme.textDim
                    font.pixelSize: mg.compact ? 12 : 14
                }
            }

            Repeater {
                model: 42
                delegate: Rectangle {
                    id: dayCell
                    required property int index
                    readonly property int day: index - mg.offset + 1
                    readonly property bool valid: day >= 1 && day <= mg.daysIn
                    readonly property bool isToday: valid
                        && mg.year === mg.today.getFullYear()
                        && mg.month === mg.today.getMonth()
                        && day === mg.today.getDate()

                    Layout.preferredWidth: mg.cell
                    Layout.preferredHeight: mg.cell
                    radius: 7
                    color: isToday ? Theme.activeFill : "transparent"

                    Txt {
                        anchors.centerIn: parent
                        visible: dayCell.valid
                        text: dayCell.day
                        color: dayCell.isToday ? Theme.activeText : Theme.text
                        font.pixelSize: mg.compact ? 13 : 15
                    }
                }
            }
        }
    }

    // Volume / mic pill: click -> pavucontrol, middle-click -> mute, scroll -> level
    component AudioPill: Pill {
        id: ap
        property var node
        property string icon: "\uf028"
        property string mutedIcon: "\uf6a9"
        property int tab: 3                      // pavucontrol tab (3 = Output, 4 = Input)
        readonly property real vol: node?.audio?.volume ?? 0
        readonly property bool muted: node?.audio?.muted ?? false

        interactive: true
        onClicked: Quickshell.execDetached(["pavucontrol", "-t", String(ap.tab)])
        onMiddleClicked: if (node?.audio) node.audio.muted = !node.audio.muted
        onScrolled: dy => {
            if (!node?.audio) return;
            node.audio.volume = Math.max(0, Math.min(1, node.audio.volume + (dy > 0 ? 0.03 : -0.03)));
        }

        Icon { text: ap.muted ? ap.mutedIcon : ap.icon }
        Txt { text: ap.muted ? "Muted" : Math.round(ap.vol * 100) + "%" }
    }

    // =====================================================================
    // One bar per screen
    // =====================================================================
    Variants {
        model: Quickshell.screens

        delegate: Scope {
            id: scope
            required property var modelData

            // Hyprland monitor belonging to this bar's screen
            readonly property var mon: Hyprland.monitorFor(scope.modelData)

            // Name of the special workspace currently shown on THIS monitor ("" = none).
            // Hyprland never marks special workspaces as active/focused, so we follow the
            // `activespecial>>NAME,MONITOR` event ourselves (empty NAME = it was closed).
            property string activeSpecial: ""

            // power menu popup open?
            property bool powerOpen: false

            // ---- calendar popup state ----
            property bool calendarOpen: false
            property real calCenterX: 0              // x of the date pill (to center the popup)
            property int viewYear: new Date().getFullYear()
            property int viewMonth: new Date().getMonth()
            property string calMode: "months3"       // "months3" | "year" | "pick"
            property string prevMode: "months3"      // mode to return to after picking a year
            property int pickBase: viewYear - 4      // first year in the year picker

            function effectiveMode() { return calMode === "pick" ? prevMode : calMode; }

            function calTitle() {
                if (calMode === "pick") return pickBase + " – " + (pickBase + 11);
                if (calMode === "year") return String(viewYear);
                const n = Qt.locale().monthName(viewMonth, Locale.LongFormat);
                return n.charAt(0).toUpperCase() + n.slice(1) + " " + viewYear;
            }

            function stepView(d) {
                if (calMode === "months3") {
                    const t = viewYear * 12 + viewMonth + d;
                    viewYear = Math.floor(t / 12);
                    viewMonth = t % 12;
                } else if (calMode === "year") {
                    viewYear += d;
                } else {
                    pickBase += d * 12;
                }
            }

            function goToday() {
                const n = clock.date;
                viewYear = n.getFullYear();
                viewMonth = n.getMonth();
                if (calMode === "pick") calMode = prevMode;
            }

            function norm(n) { return (n ?? "").replace("special:", ""); }

            Component.onCompleted: {
                // initial state (e.g. after a Quickshell reload)
                scope.activeSpecial = norm(scope.mon?.lastIpcObject?.specialWorkspace?.name);
            }

            Connections {
                target: Hyprland
                function onRawEvent(event) {
                    if (event.name !== "activespecial") return;
                    const parts = event.parse(2);              // [workspaceName, monitorName]
                    if (parts[1] === scope.mon?.name)
                        scope.activeSpecial = scope.norm(parts[0]);
                }
            }

            PanelWindow {
                id: bar
                screen: scope.modelData
                anchors { top: true; left: true; right: true }
                implicitHeight: root.barHeight
                color: "transparent"               // transparent bar background
                WlrLayershell.namespace: "quickshell-bar"

                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 8

                    // ===== Regular workspaces (this monitor only) =====
                    Pill {
                        id: wsGroup
                        visible: wsRepeater.count > 0

                        Repeater {
                            id: wsRepeater
                            model: Array.from(Hyprland.workspaces.values)
                                .filter(w => !w.name.startsWith("special:")
                                    && /^\d+$/.test(w.name)
                                    && w.monitor?.name === scope.mon?.name)
                                .sort((a, b) => parseInt(a.name) - parseInt(b.name))

                            delegate: Rectangle {
                                id: wsBtn
                                required property var modelData
                                readonly property bool isActive: modelData.focused || modelData.active

                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 22
                                implicitHeight: 20
                                radius: 7
                                color: isActive ? root.pillActive : (wsMouse.containsMouse ? root.pillHover : "transparent")

                                Txt {
                                    anchors.centerIn: parent
                                    text: wsBtn.modelData.id
                                    color: wsBtn.isActive ? Theme.activeText : Theme.textDim
                                    font.pixelSize: 15
                                }
                                MouseArea {
                                    id: wsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Hyprland.dispatch(
                                        'hl.dsp.focus({ workspace = "' + wsBtn.modelData.id + '" })')
                                }
                            }
                        }
                    }

                    Sep { visible: wsGroup.visible && spGroup.visible }

                    // ===== Special workspaces (icons, this monitor only) =====
                    Pill {
                        id: spGroup
                        visible: spRepeater.count > 0

                        Repeater {
                            id: spRepeater
                            model: Array.from(Hyprland.workspaces.values)
                                // special:* and named workspaces (name:social, ...)
                                .filter(w => (w.name.startsWith("special:") || !/^\d+$/.test(w.name))
                                    && (!w.monitor || w.monitor.name === scope.mon?.name))
                                .sort((a, b) => a.name.localeCompare(b.name))

                            delegate: Rectangle {
                                id: spBtn
                                required property var modelData
                                readonly property bool isSpecial: modelData.name.startsWith("special:")
                                // special:* -> follow the activespecial event;
                                // named workspaces (name:social) behave like normal ones
                                readonly property bool isActive: isSpecial
                                    ? (scope.activeSpecial !== ""
                                        && scope.norm(modelData.name) === scope.activeSpecial)
                                    : (modelData.focused || modelData.active)

                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 24
                                implicitHeight: 20
                                radius: 7
                                color: isActive ? root.pillActive : (spMouse.containsMouse ? root.pillHover : "transparent")

                                readonly property var glyphDef:
                                    root.specialGlyphs[modelData.name.replace("special:", "")] ?? null

                                // Mapped -> Font Awesome glyph
                                Text {
                                    visible: spBtn.glyphDef !== null
                                    anchors.centerIn: parent
                                    text: spBtn.glyphDef?.g ?? ""
                                    color: spBtn.isActive ? Theme.activeText : Theme.text
                                    font.family: spBtn.glyphDef?.brand ? "Font Awesome 6 Brands" : "Font Awesome 6 Free"
                                    font.weight: spBtn.glyphDef?.brand ? Font.Normal : Font.Black
                                    font.pixelSize: 14
                                }
                                // Not mapped -> theme icon by workspace name
                                Image {
                                    visible: spBtn.glyphDef === null
                                    anchors.centerIn: parent
                                    width: 15
                                    height: 15
                                    sourceSize: Qt.size(30, 30)
                                    source: root.specialIcon(spBtn.modelData.name)
                                    smooth: true
                                }
                                MouseArea {
                                    id: spMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    // special: toggle_special adds the "special:" prefix itself
                                    // named:   focus "name:<name>"
                                    onClicked: Hyprland.dispatch(spBtn.isSpecial
                                        ? 'hl.dsp.workspace.toggle_special("'
                                            + spBtn.modelData.name.replace("special:", "") + '")'
                                        : 'hl.dsp.focus({ workspace = "name:'
                                            + spBtn.modelData.name + '" })')
                                }
                            }
                        }
                    }

                    Sep { visible: (wsGroup.visible || spGroup.visible) && titlePill.visible }

                    // ===== Active window title =====
                    Pill {
                        id: titlePill
                        visible: title.text !== ""
                        Txt {
                            id: title
                            Layout.maximumWidth: 420
                            text: ToplevelManager.activeToplevel?.title ?? ""
                            elide: Text.ElideRight
                        }
                    }

                    // pushes everything below to the right edge
                    Item { Layout.fillWidth: true }

                    // ===== Volume =====
                    AudioPill {
                        node: Pipewire.defaultAudioSink
                        icon: "\uf028"          // volume-high
                        mutedIcon: "\uf6a9"     // volume-xmark
                        tab: 3
                    }

                    Sep {}

                    // ===== Microphone =====
                    AudioPill {
                        node: Pipewire.defaultAudioSource
                        icon: "\uf130"          // microphone
                        mutedIcon: "\uf131"     // microphone-slash
                        tab: 4
                    }

                    Sep {}

                    // ===== Clock =====
                    Pill {
                        Icon { text: "\uf017" }  // clock
                        Txt { text: Qt.formatDateTime(clock.date, "HH:mm") }
                    }

                    Sep {}

                    // ===== Date =====
                    Pill {
                        id: datePill
                        interactive: true
                        onClicked: {
                            const p = datePill.mapToItem(null, datePill.width / 2, 0);
                            scope.calCenterX = p.x;
                            scope.powerOpen = false;
                            if (!scope.calendarOpen) scope.goToday();   // always open on today
                            scope.calendarOpen = !scope.calendarOpen;
                        }

                        Icon { text: "\uf133" }  // calendar
                        Txt { text: Qt.formatDateTime(clock.date, "ddd dd MMM") }
                    }

                    Sep { visible: trayPill.visible }

                    // ===== Tray (Steam, Discord, ...) =====
                    Pill {
                        id: trayPill
                        visible: trayRepeater.count > 0

                        Repeater {
                            id: trayRepeater
                            model: SystemTray.items

                            delegate: MouseArea {
                                id: trayItem
                                required property var modelData
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 20
                                implicitHeight: 20
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                                onClicked: mouse => {
                                    const p = trayItem.mapToItem(null, 0, trayItem.height);
                                    if (mouse.button === Qt.LeftButton && !modelData.onlyMenu) {
                                        modelData.activate();
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        modelData.secondaryActivate();
                                    } else if (modelData.hasMenu) {
                                        modelData.display(bar, p.x, p.y + 6);
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 6
                                    color: trayItem.containsMouse ? root.pillHover : "transparent"
                                }
                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    sourceSize: Qt.size(32, 32)
                                    source: trayItem.modelData.icon
                                    smooth: true
                                }
                            }
                        }
                    }

                    Sep {}

                    // ===== Notifications (SwayNC) =====
                    Pill {
                        interactive: true
                        borderTint: root.notifCount > 0 ? Theme.alertBorder : Theme.border
                        onClicked: Quickshell.execDetached(["swaync-client", "-t", "-sw"])

                        Icon {
                            text: root.dnd ? "\uf1f6" : "\uf0f3"      // bell-slash / bell
                            color: root.notifCount > 0 ? root.alert : root.fg
                        }
                        Txt {
                            visible: root.notifCount > 0
                            text: root.notifCount
                            color: root.alert
                        }
                    }

                    Sep {}

                    // ===== Power menu button =====
                    Pill {
                        interactive: true
                        borderTint: Theme.alertBorder
                        onClicked: {
                            scope.calendarOpen = false;
                            scope.powerOpen = !scope.powerOpen;
                        }

                        Icon {
                            text: "\uf011"          // power-off
                            color: Theme.alert
                        }
                    }
                }

                // ===== Now playing: centered on the bar (Spotify / ncspot via MPRIS) =====
                Pill {
                    id: musicPill
                    readonly property var p: root.player

                    anchors.centerIn: parent
                    // hidden while nothing is playing or paused
                    visible: p !== null
                        && p.playbackState !== MprisPlaybackState.Stopped
                        && (p.trackTitle ?? "") !== ""

                    interactive: true
                    // left = previous, right = next, middle = play/pause, scroll = player volume
                    onClicked: p?.previous()
                    onRightClicked: p?.next()
                    onMiddleClicked: p?.togglePlaying()
                    onScrolled: dy => {
                        if (p && p.volumeSupported)
                            p.volume = Math.max(0, Math.min(1, p.volume + (dy > 0 ? 0.05 : -0.05)));
                    }

                    Icon {
                        text: "\uf1bc"                       // spotify
                        font.family: "Font Awesome 6 Brands"
                        font.weight: Font.Normal
                    }
                    Txt {
                        Layout.maximumWidth: 340
                        elide: Text.ElideRight
                        color: musicPill.p?.isPlaying ? Theme.text : Theme.textDim
                        text: {
                            const a = musicPill.p?.trackArtist ?? "";
                            const t = musicPill.p?.trackTitle ?? "";
                            return a !== "" ? a + " – " + t : t;
                        }
                    }
                    NavButton {
                        icon: "\uf048"                       // backward-step
                        implicitWidth: 24
                        implicitHeight: 24
                        onClicked: musicPill.p?.previous()
                    }
                    NavButton {
                        icon: musicPill.p?.isPlaying ? "\uf04c" : "\uf04b"   // pause / play
                        implicitWidth: 24
                        implicitHeight: 24
                        onClicked: musicPill.p?.togglePlaying()
                    }
                    NavButton {
                        icon: "\uf051"                       // forward-step
                        implicitWidth: 24
                        implicitHeight: 24
                        onClicked: musicPill.p?.next()
                    }
                }
            }

            // ===== Power menu popup =====
            PanelWindow {
                id: powerPanel
                screen: scope.modelData
                visible: scope.powerOpen
                anchors { top: true; right: true }
                margins { top: 4; right: 10 }
                implicitWidth: 180
                implicitHeight: powerCol.implicitHeight + 16
                color: "transparent"
                WlrLayershell.namespace: "quickshell-bar"

                // click anywhere else -> close
                HyprlandFocusGrab {
                    windows: [powerPanel, bar]
                    active: scope.powerOpen
                    onCleared: scope.powerOpen = false
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: Theme.pillFill
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: powerCol
                        anchors { fill: parent; margins: 8 }
                        spacing: 2

                        PowerItem {
                            icon: "\uf023"          // lock
                            label: "Lock"
                            onTriggered: { scope.powerOpen = false; root.powerAction("lock"); }
                        }
                        PowerItem {
                            icon: "\uf2f5"          // right-from-bracket
                            label: "Log out"
                            onTriggered: { scope.powerOpen = false; root.powerAction("logout"); }
                        }
                        PowerItem {
                            icon: "\uf2f9"          // rotate-right
                            label: "Restart"
                            danger: true
                            onTriggered: { scope.powerOpen = false; root.powerAction("reboot"); }
                        }
                        PowerItem {
                            icon: "\uf011"          // power-off
                            label: "Power off"
                            danger: true
                            onTriggered: { scope.powerOpen = false; root.powerAction("poweroff"); }
                        }
                    }
                }
            }

            // ===== Calendar popup =====
            PanelWindow {
                id: calPanel
                screen: scope.modelData
                visible: scope.calendarOpen
                anchors { top: true; left: true }
                margins {
                    top: 4
                    // centered under the date pill, kept on screen
                    left: Math.max(8, Math.min(scope.calCenterX - 360, bar.width - 720 - 8))
                }
                implicitWidth: 720
                implicitHeight: calCol.implicitHeight + 32
                color: "transparent"
                WlrLayershell.namespace: "quickshell-bar"

                HyprlandFocusGrab {
                    windows: [calPanel, bar]
                    active: scope.calendarOpen
                    onCleared: scope.calendarOpen = false
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: Theme.pillFill
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: calCol
                        anchors { fill: parent; margins: 16 }
                        spacing: 14

                        // ---- header: < title >   [Today] [3 months] [Year] ----
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            NavButton { icon: "\uf053"; onClicked: scope.stepView(-1) }   // chevron-left

                            // click the title to jump to a year picker
                            TextButton {
                                label: scope.calTitle()
                                fontSize: 15
                                onClicked: {
                                    if (scope.calMode === "pick") {
                                        scope.calMode = scope.prevMode;
                                    } else {
                                        scope.prevMode = scope.calMode;
                                        scope.pickBase = scope.viewYear - 4;
                                        scope.calMode = "pick";
                                    }
                                }
                            }

                            NavButton { icon: "\uf054"; onClicked: scope.stepView(1) }    // chevron-right

                            Item { Layout.fillWidth: true }

                            TextButton { label: "Today"; onClicked: scope.goToday() }
                            TextButton {
                                label: "3 months"
                                active: scope.effectiveMode() === "months3"
                                onClicked: scope.calMode = "months3"
                            }
                            TextButton {
                                label: "Year"
                                active: scope.effectiveMode() === "year"
                                onClicked: scope.calMode = "year"
                            }
                        }

                        // ---- 3 months: previous | current | next ----
                        RowLayout {
                            visible: scope.calMode === "months3"
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 24

                            Repeater {
                                model: [-1, 0, 1]
                                delegate: MonthGrid {
                                    id: g3
                                    required property int modelData
                                    readonly property int t: scope.viewYear * 12 + scope.viewMonth + modelData
                                    year: Math.floor(t / 12)
                                    month: t % 12
                                    refYear: scope.viewYear
                                    today: clock.date
                                    emphasized: modelData === 0
                                    Layout.alignment: Qt.AlignTop
                                    // click a side month to recenter on it
                                    onTitleClicked: {
                                        scope.viewYear = g3.year;
                                        scope.viewMonth = g3.month;
                                    }
                                }
                            }
                        }

                        // ---- whole year: 12 small months ----
                        GridLayout {
                            visible: scope.calMode === "year"
                            Layout.alignment: Qt.AlignHCenter
                            columns: 4
                            columnSpacing: 18
                            rowSpacing: 14

                            Repeater {
                                model: 12
                                delegate: MonthGrid {
                                    id: gy
                                    required property int index
                                    year: scope.viewYear
                                    month: index
                                    refYear: scope.viewYear
                                    compact: true
                                    today: clock.date
                                    Layout.alignment: Qt.AlignTop
                                    // click a month name to open it in 3-month view
                                    onTitleClicked: {
                                        scope.viewMonth = gy.month;
                                        scope.prevMode = "months3";
                                        scope.calMode = "months3";
                                    }
                                }
                            }
                        }

                        // ---- year picker: 12 years, arrows shift by 12 ----
                        GridLayout {
                            visible: scope.calMode === "pick"
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 8
                            rowSpacing: 8
                            uniformCellWidths: true

                            Repeater {
                                model: 12
                                delegate: TextButton {
                                    required property int index
                                    readonly property int yr: scope.pickBase + index
                                    Layout.fillWidth: true
                                    implicitHeight: 40
                                    label: String(yr)
                                    fontSize: 15
                                    active: yr === scope.viewYear
                                    onClicked: {
                                        scope.viewYear = yr;
                                        scope.calMode = scope.prevMode;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Blur: add this to your hyprland.lua (Quickshell can't blur by itself).
// ignore_alpha keeps the transparent gaps between pills un-blurred.
//
//   hl.layer_rule({
//       match = { namespace = "quickshell-bar" },   -- bar + popups
//       blur = true,
//       ignore_alpha = 0.2,
//   })
// ---------------------------------------------------------------------------

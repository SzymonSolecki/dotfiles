//@ pragma UseQApplication
// Pill-style top bar for Quickshell + Hyprland (Lua config), with built-in notifications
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
import Quickshell.Services.Notifications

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

    // ---------- Notifications (this bar IS the notification daemon) ----------
    property bool dnd: false                    // do not disturb: no pop-ups (critical ones still show)
    readonly property int notifCount: notifs.trackedNotifications.values.length

    // notifications currently shown as pop-up toasts (newest first)
    property var toasts: []

    function hideToast(n) { root.toasts = root.toasts.filter(x => x !== n); }
    function clearAll() { Array.from(notifs.trackedNotifications.values).forEach(n => n.dismiss()); }

    NotificationServer {
        id: notifs
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;                           // keep it in the notification center
            n.closed.connect(() => root.hideToast(n));  // app closed it -> drop the toast
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.toasts = [n, ...root.toasts].slice(0, 4);
        }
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
        property alias underlay: underlayItem.data     // drawn BEHIND the content (highlights, ripples)
        property alias overlay: overlayItem.data       // drawn ON TOP of the content (HUDs)
        property alias row: inner                      // the content row, for positioning highlights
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

        // smooth hover color and smooth resizing when content changes
        Behavior on border.color { ColorAnimation { duration: 150 } }
        Behavior on implicitWidth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Item { id: underlayItem; anchors.fill: parent }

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

        Item { id: overlayItem; anchors.fill: parent }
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

    // Highlight that SLIDES to whichever button is active (workspaces)
    component SlideHighlight: Rectangle {
        id: sh
        property var target: null           // the active button
        property var row: null              // Pill.row (the layout holding the buttons)
        property bool armed: false          // no animation while the bar is first being built

        x: (row?.x ?? 0) + (target?.x ?? 0)
        y: (row?.y ?? 0) + (target?.y ?? 0)
        width: target?.width ?? 0
        height: target?.height ?? 20
        radius: 7
        color: Theme.activeFill
        opacity: target ? 1 : 0

        Timer { running: true; interval: 200; onTriggered: sh.armed = true }

        Behavior on x {
            enabled: sh.armed
            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        }
        Behavior on width {
            enabled: sh.armed
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }
        Behavior on opacity { NumberAnimation { duration: 180 } }
    }

    // A ring that grows from the middle of the pill to its edges, fading out
    component RipplePulse: Rectangle {
        id: rp
        property int delay: 0

        anchors.centerIn: parent
        height: parent.height
        width: 0
        radius: 10
        opacity: 0
        color: Theme.withAlpha(Theme.primary, 0.16)
        border.width: 2
        border.color: Theme.primary

        function fire() { wave.restart(); }

        SequentialAnimation {
            id: wave
            PauseAnimation { duration: rp.delay }
            ParallelAnimation {
                NumberAnimation {
                    target: rp; property: "width"
                    from: 0; to: rp.parent.width
                    duration: 700; easing.type: Easing.OutCubic
                }
                SequentialAnimation {
                    NumberAnimation { target: rp; property: "opacity"; from: 0; to: 0.9; duration: 90 }
                    NumberAnimation { target: rp; property: "opacity"; to: 0; duration: 610; easing.type: Easing.OutQuad }
                }
            }
        }
    }

    // Surface of a popup: slides down from under the bar + fades/scales in, reverses on close
    component PopupSurface: Rectangle {
        id: ps
        property bool open: false
        property real p: open ? 1 : 0       // 0 = closed, 1 = open (animated)

        Behavior on p {
            NumberAnimation {
                duration: ps.open ? 280 : 160
                easing.type: ps.open ? Easing.OutCubic : Easing.InCubic
            }
        }

        anchors.fill: parent
        radius: 14
        color: Theme.pillFill
        border.width: 1
        border.color: Theme.border
        opacity: p
        scale: 0.97 + 0.03 * p
        transformOrigin: Item.Top
        transform: Translate { y: -18 * (1 - ps.p) }   // window edge clips it = "slides out from the bar"
    }

    // Little equalizer: bars dance while `active`, settle to flat dots when not
    component WaveBars: Item {
        id: wb
        property bool active: false
        property color barColor: Theme.text
        readonly property var peaks: [11, 15, 9, 14, 10]          // max height per bar
        readonly property var speeds: [430, 350, 490, 390, 460]   // ms per half-cycle

        Layout.alignment: Qt.AlignVCenter
        implicitWidth: 5 * 3 + 4 * 2
        implicitHeight: 16

        Row {
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: 5
                delegate: Rectangle {
                    id: bar
                    required property int index
                    width: 3
                    height: 3
                    radius: 1.5
                    color: wb.barColor
                    Behavior on color { ColorAnimation { duration: 200 } }
                    anchors.verticalCenter: parent.verticalCenter

                    SequentialAnimation {
                        id: dance
                        loops: Animation.Infinite
                        NumberAnimation {
                            target: bar; property: "height"
                            to: wb.peaks[bar.index]; duration: wb.speeds[bar.index]
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            target: bar; property: "height"
                            to: 4; duration: wb.speeds[bar.index]
                            easing.type: Easing.InOutSine
                        }
                    }
                    NumberAnimation {
                        id: settle
                        target: bar; property: "height"
                        to: 3; duration: 300; easing.type: Easing.OutCubic
                    }

                    // stagger the start so the bars don't move in lockstep
                    Timer { id: stagger; interval: bar.index * 70; onTriggered: dance.start() }

                    function update() {
                        if (wb.active) { settle.stop(); stagger.restart(); }
                        else { stagger.stop(); dance.stop(); settle.start(); }
                    }
                    Connections { target: wb; function onActiveChanged() { bar.update(); } }
                    Component.onCompleted: { if (wb.active) stagger.start(); }
                }
            }
        }
    }

    // A soft band of light that glides across the pill (play = left to right, pause = right to left)
    component WaveSweep: Rectangle {
        id: sw
        property int delay: 0
        property bool forward: true

        height: parent.height
        width: parent.width * 0.45
        radius: 10
        x: 0
        opacity: 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.withAlpha(Theme.primary, 0) }
            GradientStop { position: 0.5; color: Theme.withAlpha(Theme.primary, 0.34) }
            GradientStop { position: 1.0; color: Theme.withAlpha(Theme.primary, 0) }
        }

        function fire(fwd) { forward = fwd; run.restart(); }

        SequentialAnimation {
            id: run
            PauseAnimation { duration: sw.delay }
            ScriptAction { script: sw.x = sw.forward ? 0 : sw.parent.width - sw.width }
            ParallelAnimation {
                NumberAnimation {
                    target: sw; property: "x"
                    to: sw.forward ? sw.parent.width - sw.width : 0
                    duration: 760; easing.type: Easing.InOutSine
                }
                SequentialAnimation {
                    NumberAnimation { target: sw; property: "opacity"; to: 1; duration: 260 }
                    NumberAnimation { target: sw; property: "opacity"; to: 0; duration: 500 }
                }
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

    // A single notification (used by the pop-up toasts and the notification center)
    component NotifCard: Rectangle {
        id: card
        required property var n
        property bool toast: false
        signal expired()

        readonly property bool critical: n.urgency === NotificationUrgency.Critical
        readonly property string iconSrc: {
            if (n.image) return n.image;
            const ic = n.appIcon || n.desktopEntry || "";
            if (ic.startsWith("/")) return "file://" + ic;
            return Quickshell.iconPath(ic || "dialog-information", "dialog-information");
        }

        // toast entrance / exit: slide from the right + fade
        property real appear: toast ? 0 : 1
        Component.onCompleted: appear = 1
        Behavior on appear { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        opacity: appear
        transform: Translate { x: card.toast ? (1 - card.appear) * 70 : 0 }

        function leave() {                       // play the exit animation, then `expired` fires
            if (!toast) return;
            appear = 0;
            leaveTimer.restart();
        }
        Timer { id: leaveTimer; interval: 240; onTriggered: card.expired() }

        implicitHeight: body.implicitHeight + 24
        radius: 12
        color: toast ? Theme.pillFill : Theme.withAlpha(Theme.primary, 0.08)
        border.width: 1
        border.color: critical ? Theme.alertBorder
            : (toast ? Theme.border : Theme.withAlpha(Theme.outline, 0.35))

        // toasts disappear on their own (not while hovered, never when critical)
        HoverHandler { id: hover }
        Timer {
            interval: card.n.expireTimeout > 0 ? card.n.expireTimeout * 1000 : 7000
            running: card.toast && !card.critical && !hover.hovered
            onTriggered: card.leave()
        }

        // left click: run the default action (opens the app) / hide toast; right or middle: dismiss
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton) {
                    const d = Array.from(card.n.actions).find(a => a.identifier === "default");
                    if (d) { d.invoke(); card.n.dismiss(); }
                    else if (card.toast) card.leave();
                } else {
                    card.n.dismiss();
                }
            }
        }

        RowLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 10

            Image {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                visible: source !== ""
                source: card.iconSrc
                sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Txt {
                        Layout.fillWidth: true
                        text: card.n.appName
                        color: Theme.textDim
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    Icon {
                        text: "\uf00d"                         // xmark
                        font.pixelSize: 12
                        color: Theme.textDim
                        MouseArea {
                            anchors { fill: parent; margins: -6 }
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.n.dismiss()
                        }
                    }
                }
                Txt {
                    Layout.fillWidth: true
                    text: card.n.summary
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                Txt {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: card.n.body
                    textFormat: Text.StyledText
                    font.pixelSize: 12
                    color: Theme.textDim
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
                RowLayout {
                    visible: actionsRep.count > 0
                    Layout.topMargin: 4
                    spacing: 6
                    Repeater {
                        id: actionsRep
                        model: Array.from(card.n.actions).filter(a => a.identifier !== "default")
                        delegate: TextButton {
                            required property var modelData
                            label: modelData.text
                            fontSize: 12
                            implicitHeight: 24
                            onClicked: modelData.invoke()
                        }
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

            // notification center open?
            property bool notifOpen: false
            property real notifCenterX: 0            // x of the bell (to center the panel under it)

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
                    id: barRow
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 8

                    // ===== Regular workspaces (this monitor only) =====
                    Pill {
                        id: wsGroup
                        visible: wsRepeater.count > 0

                        property var activeItem: null           // currently active button
                        underlay: SlideHighlight { target: wsGroup.activeItem; row: wsGroup.row }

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
                                // the active background is the sliding highlight; this is hover only
                                color: (wsMouse.containsMouse && !isActive) ? root.pillHover : "transparent"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                function sync() {
                                    if (isActive) wsGroup.activeItem = wsBtn;
                                    else if (wsGroup.activeItem === wsBtn)
                                        Qt.callLater(() => { if (wsGroup.activeItem === wsBtn) wsGroup.activeItem = null; });
                                }
                                onIsActiveChanged: sync()
                                Component.onCompleted: sync()

                                Txt {
                                    anchors.centerIn: parent
                                    text: wsBtn.modelData.id
                                    color: wsBtn.isActive ? Theme.activeText : Theme.textDim
                                    Behavior on color { ColorAnimation { duration: 200 } }
                                    scale: wsBtn.isActive ? 1.12 : 1
                                    Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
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

                        property var activeItem: null
                        underlay: SlideHighlight { target: spGroup.activeItem; row: spGroup.row }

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
                                color: (spMouse.containsMouse && !isActive) ? root.pillHover : "transparent"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                function sync() {
                                    if (isActive) spGroup.activeItem = spBtn;
                                    else if (spGroup.activeItem === spBtn)
                                        Qt.callLater(() => { if (spGroup.activeItem === spBtn) spGroup.activeItem = null; });
                                }
                                onIsActiveChanged: sync()
                                Component.onCompleted: sync()

                                readonly property var glyphDef:
                                    root.specialGlyphs[modelData.name.replace("special:", "")] ?? null

                                // Mapped -> Font Awesome glyph
                                Text {
                                    visible: spBtn.glyphDef !== null
                                    anchors.centerIn: parent
                                    text: spBtn.glyphDef?.g ?? ""
                                    color: spBtn.isActive ? Theme.activeText : Theme.text
                                    Behavior on color { ColorAnimation { duration: 200 } }
                                    scale: spBtn.isActive ? 1.15 : 1
                                    Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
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

                    // pushes everything below to the right edge; also the free space
                    // the music pill is allowed to use
                    Item { id: barGap; Layout.fillWidth: true }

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
                            scope.notifOpen = false;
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

                    // ===== Notifications: click = open center, right click = do not disturb =====
                    Pill {
                        id: bellPill
                        interactive: true
                        borderTint: root.notifCount > 0 && !root.dnd ? Theme.alertBorder : Theme.border
                        onClicked: {
                            const p = bellPill.mapToItem(null, bellPill.width / 2, 0);
                            scope.notifCenterX = p.x;
                            scope.powerOpen = false;
                            scope.calendarOpen = false;
                            scope.notifOpen = !scope.notifOpen;
                        }
                        onRightClicked: root.dnd = !root.dnd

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
                            scope.notifOpen = false;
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

                    // text that is actually shown; swapped mid-fade when the track changes
                    readonly property string trackText: {
                        const a = p?.trackArtist ?? "";
                        const t = p?.trackTitle ?? "";
                        return a !== "" ? a + " – " + t : t;
                    }
                    property string shownText: ""
                    onTrackTextChanged: {
                        if (shownText === "") shownText = trackText;
                        else swapAnim.restart();
                    }
                    Component.onCompleted: shownText = trackText

                    function pulse() { rippleA.fire(); rippleB.fire(); }
                    function sweep(playing) { sweepA.fire(playing); sweepB.fire(playing); }

                    // ---- volume HUD (shown while scrolling) ----
                    property bool hudActive: false
                    property real hud: hudActive ? 1 : 0          // 0..1, animated
                    Behavior on hud { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    property real volLocal: -1                    // optimistic value while scrolling
                    readonly property real volNow: volLocal >= 0 ? volLocal : (p?.volume ?? 0)
                    property real shownVol: volNow                // what the fill/number display (smoothed)
                    Behavior on shownVol { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    property real bumpK: 1                        // little "pop" on every step

                    function showHud() {
                        hudActive = true;
                        hudTimer.restart();
                        bump.restart();
                    }
                    Timer {
                        id: hudTimer
                        interval: 1400
                        onTriggered: { musicPill.hudActive = false; musicPill.volLocal = -1; }
                    }
                    SequentialAnimation {
                        id: bump
                        NumberAnimation { target: musicPill; property: "bumpK"; to: 1.18; duration: 70; easing.type: Easing.OutQuad }
                        NumberAnimation { target: musicPill; property: "bumpK"; to: 1.0; duration: 220; easing.type: Easing.OutBack }
                    }
                    // dim the normal content while the HUD is up
                    Binding { target: musicPill.row; property: "opacity"; value: 1 - 0.8 * musicPill.hud }

                    // two staggered rings behind the content = ripple through the pill
                    underlay: [
                        // volume fill: a soft bar that follows the level
                        Rectangle {
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                            width: parent.width * musicPill.shownVol
                            radius: 10
                            color: Theme.withAlpha(Theme.primary, 0.24)
                            opacity: musicPill.hud
                        },
                        RipplePulse { id: rippleA },
                        RipplePulse { id: rippleB; delay: 140 },
                        // play/pause wave
                        WaveSweep { id: sweepA },
                        WaveSweep { id: sweepB; delay: 140 }
                    ]

                    // volume readout, centered over the pill
                    overlay: Row {
                        anchors.centerIn: parent
                        spacing: 8
                        opacity: musicPill.hud
                        visible: opacity > 0.01
                        scale: (0.92 + 0.08 * musicPill.hud) * musicPill.bumpK

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: musicPill.shownVol <= 0.001 ? "\uf026"          // volume-off
                                : (musicPill.shownVol < 0.5 ? "\uf027" : "\uf028") // low / high
                        }
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            font.weight: Font.Bold
                            text: Math.round(musicPill.shownVol * 100) + "%"
                        }
                    }

                    Connections {
                        target: musicPill.p
                        ignoreUnknownSignals: true
                        function onTrackTitleChanged() { musicPill.pulse(); }
                        function onPlaybackStateChanged() {
                            // wave runs forward on play, backward on pause
                            musicPill.sweep(musicPill.p?.playbackState === MprisPlaybackState.Playing);
                        }
                    }

                    SequentialAnimation {
                        id: swapAnim
                        NumberAnimation { target: trackTxt; property: "opacity"; to: 0; duration: 130 }
                        ScriptAction { script: musicPill.shownText = musicPill.trackText }
                        NumberAnimation { target: trackTxt; property: "opacity"; to: 1; duration: 260 }
                    }

                    // Free space between the left modules and the right modules.
                    // Ideally the pill sits in the exact center; if that would overlap
                    // something it slides over, and if it is still too wide the title is shortened.
                    readonly property real freeLeft: barRow.x + barGap.x + 8
                    readonly property real freeRight: barRow.x + barGap.x + barGap.width - 8
                    readonly property real freeW: Math.max(0, freeRight - freeLeft)

                    width: Math.min(implicitWidth, freeW)
                    x: Math.max(freeLeft, Math.min(parent.width / 2 - width / 2, freeRight - width))
                    y: (parent.height - height) / 2
                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    // let the content row shrink with the pill (the track text elides)
                    Binding { target: musicPill.row; property: "width"; value: musicPill.width - 22 }

                    // hidden while nothing is playing or paused, or when there is no room at all
                    visible: p !== null
                        && p.playbackState !== MprisPlaybackState.Stopped
                        && (p.trackTitle ?? "") !== ""
                        && freeW > 170

                    interactive: true
                    // left = previous, right = next, middle = play/pause, scroll = player volume
                    onClicked: p?.previous()
                    onRightClicked: p?.next()
                    onMiddleClicked: p?.togglePlaying()
                    onScrolled: dy => {
                        if (!p || !p.volumeSupported) return;
                        // start from our own last value so fast scrolling accumulates correctly
                        const v = Math.max(0, Math.min(1, musicPill.volNow + (dy > 0 ? 0.05 : -0.05)));
                        musicPill.volLocal = v;
                        p.volume = v;
                        musicPill.showHud();
                    }

                    Icon {
                        text: "\uf1bc"                       // spotify
                        font.family: "Font Awesome 6 Brands"
                        font.weight: Font.Normal
                    }
                    WaveBars {
                        active: musicPill.p?.isPlaying ?? false
                        barColor: active ? Theme.text : Theme.textDim
                    }
                    Txt {
                        id: trackTxt
                        Layout.fillWidth: true            // shrinks (and elides) when space is tight
                        Layout.maximumWidth: 340
                        elide: Text.ElideRight
                        color: musicPill.p?.isPlaying ? Theme.text : Theme.textDim
                        Behavior on color { ColorAnimation { duration: 200 } }
                        text: musicPill.shownText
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
                visible: scope.powerOpen || powerSurface.p > 0.001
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

                PopupSurface {
                    id: powerSurface
                    open: scope.powerOpen
                    radius: 12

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
                visible: scope.calendarOpen || calSurface.p > 0.001
                anchors { top: true; left: true }
                margins {
                    top: 4
                    // centered under the date pill, kept on screen
                    left: Math.max(8, Math.min(scope.calCenterX - 360, bar.width - 720 - 8))
                }
                implicitWidth: 720
                implicitHeight: calCol.implicitHeight + 32
                Behavior on implicitHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                color: "transparent"
                WlrLayershell.namespace: "quickshell-bar"

                HyprlandFocusGrab {
                    windows: [calPanel, bar]
                    active: scope.calendarOpen
                    onCleared: scope.calendarOpen = false
                }

                PopupSurface {
                    id: calSurface
                    open: scope.calendarOpen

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

            // ===== Notification center =====
            PanelWindow {
                id: notifPanel
                screen: scope.modelData
                visible: scope.notifOpen || notifSurface.p > 0.001
                anchors { top: true; left: true }
                margins {
                    top: 4
                    left: Math.max(8, Math.min(scope.notifCenterX - 210, bar.width - 420 - 8))
                }
                implicitWidth: 420
                implicitHeight: notifCol.implicitHeight + 32
                Behavior on implicitHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                color: "transparent"
                WlrLayershell.namespace: "quickshell-bar"

                HyprlandFocusGrab {
                    windows: [notifPanel, bar]
                    active: scope.notifOpen
                    onCleared: scope.notifOpen = false
                }

                PopupSurface {
                    id: notifSurface
                    open: scope.notifOpen

                    ColumnLayout {
                        id: notifCol
                        anchors { fill: parent; margins: 16 }
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Txt {
                                Layout.fillWidth: true
                                text: "Notifications"
                                font.pixelSize: 15
                            }
                            TextButton {
                                label: "Do not disturb"
                                fontSize: 12
                                active: root.dnd
                                onClicked: root.dnd = !root.dnd
                            }
                            TextButton {
                                label: "Clear all"
                                fontSize: 12
                                visible: root.notifCount > 0
                                onClicked: root.clearAll()
                            }
                        }

                        Txt {
                            visible: root.notifCount === 0
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 24
                            Layout.bottomMargin: 24
                            text: "No notifications"
                            color: Theme.textDim
                        }

                        ListView {
                            id: notifList
                            visible: root.notifCount > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(contentHeight, 520)
                            clip: true
                            spacing: 8
                            boundsBehavior: Flickable.StopAtBounds
                            // newest first
                            model: Array.from(notifs.trackedNotifications.values).reverse()

                            delegate: NotifCard {
                                required property var modelData
                                n: modelData
                                width: notifList.width
                            }
                        }
                    }
                }
            }

            // ===== Pop-up toasts for new notifications (on the focused monitor) =====
            PanelWindow {
                id: toastPanel
                screen: scope.modelData
                visible: root.toasts.length > 0 && !scope.notifOpen
                    && (Hyprland.focusedMonitor?.name ?? scope.mon?.name) === scope.mon?.name
                anchors { top: true; right: true }
                margins { top: 4; right: 10 }
                implicitWidth: 380
                implicitHeight: toastCol.implicitHeight
                color: "transparent"
                WlrLayershell.namespace: "quickshell-bar"

                ColumnLayout {
                    id: toastCol
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: root.toasts
                        delegate: NotifCard {
                            required property var modelData
                            n: modelData
                            toast: true
                            Layout.fillWidth: true
                            onExpired: root.hideToast(modelData)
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

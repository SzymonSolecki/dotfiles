pragma Singleton
// Live theme for the bar, fed by matugen.
//
// matugen renders  ~/.config/matugen/templates/quickshell-colors.json
//              ->  ~/.config/quickshell/colors.json   (same folder as shell.qml)
// and this singleton watches that file, so the bar recolors instantly whenever
// matugen runs. Until the file exists, the defaults below are used.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme

    // ---- raw Material You roles (from matugen) ----
    readonly property color primary: pal.primary
    readonly property color background: pal.background
    readonly property color primaryContainer: pal.primaryContainer
    readonly property color primaryContainerText: pal.primaryContainerText
    readonly property color outline: pal.outline
    readonly property color outlineVariant: pal.outlineVariant
    readonly property color error: pal.error

    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    // ---- what the bar actually uses ----
    readonly property color text: primary                       // font = primary
    readonly property color textDim: withAlpha(primary, 0.6)
    readonly property color pillFill: withAlpha(background, 0.21) // background = background
    readonly property color border: withAlpha(outline, 0.55)
    readonly property color borderHover: withAlpha(primary, 0.8)
    readonly property color separator: withAlpha(primary, 0.7)
    readonly property color hover: withAlpha(primary, 0.14)
    readonly property color activeFill: primaryContainer
    readonly property color activeText: primaryContainerText
    readonly property color alert: error
    readonly property color alertBorder: withAlpha(error, 0.7)

    FileView {
        path: Quickshell.shellPath("colors.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        adapter: JsonAdapter {
            id: pal
            // fallbacks until matugen has generated colors.json
            property string primary: "#8ecbff"
            property string background: "#121218"
            property string primaryContainer: "#00497d"
            property string primaryContainerText: "#d1e4ff"
            property string outline: "#8b9198"
            property string outlineVariant: "#41484d"
            property string error: "#ffb4ab"
        }
    }
}

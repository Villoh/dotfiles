// Mod: ZapFast - new colours without restarting it. ZapFast does not watch its theme file on Windows: when Aether's
// template rewrites it, this asks the running copy to reload.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: mod

    property var aether

    FileView {
        path: `${Quickshell.env("APPDATA")}/paolino/zapfast/config/themes/Aether.json`
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload(); // as Aether's own watchers do
            settle.restart();
        }
    }

    Timer {
        id: settle
        interval: 1000 // let Aether finish writing the theme
        // mise's "latest" junction survives upgrades; its shim could flash a console window
        onTriggered: mod.aether?.exec([`${Quickshell.env("LOCALAPPDATA")}/mise/installs/github-crmne-zapfast/latest/zapfast.exe`,
            "reload-themes"])
    }
}

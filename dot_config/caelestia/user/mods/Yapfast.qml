// Mod: Yapfast - applies the theme Aether renders to Yapfast (templates have no post hook, mods can run programs).
// The script waits for Yapfast to exit before writing, so new colours show the next time it starts.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

Scope {
    id: mod

    property var aether

    function apply(): void {
        // conhost --headless: no console window flashes
        aether?.exec(["conhost.exe", "--headless", "pwsh.exe", "-NoProfile", "-File", `${Paths.home}/.config/aether-theme/yapfast.ps1`]);
    }

    FileView {
        path: `${Quickshell.env("LOCALAPPDATA")}/aether-theme/yapfast.json`
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload(); // as Aether's own watchers do
            mod.apply();
        }
    }

    // at load: covers Aether starting and the first render, when there is no file to watch yet
    Timer {
        interval: 5000
        running: true
        onTriggered: mod.apply()
    }
}

// Mod: Windows Terminal - new colours in open terminals. Aether's template writes the "Aether" scheme as a fragment,
// which the terminal reads only when it reloads its settings: the script makes it do that.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

Scope {
    id: mod

    property var aether

    FileView {
        path: `${Quickshell.env("LOCALAPPDATA")}/Microsoft/Windows Terminal/Fragments/Aether/aether.json`
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload(); // as Aether's own watchers do
            // conhost --headless: no console window flashes
            mod.aether?.exec(["conhost.exe", "--headless", "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                "-File", `${Paths.home}/.config/aether-theme/Reload-Terminal.ps1`]);
        }
    }
}

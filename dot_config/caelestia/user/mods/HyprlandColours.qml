// Mod: Hyprland colours - AetherWM's window borders in your colours. Not a template: those only give "#rrggbb",
// and "#" starts a comment in hyprland.conf. The file written here is sourced by hyprland.conf (for AetherWM's next
// start); `hyprctl keyword` applies it now, because `hyprctl reload` would also reset every workspace's layout.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Scope {
    id: mod

    property var aether

    readonly property string active: mod.rgb(Colours.palette.m3primary)
    readonly property string inactive: mod.rgb(Colours.palette.m3outlineVariant)

    onActiveChanged: debounce.restart()
    onInactiveChanged: debounce.restart()

    function rgb(c: color): string {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return `rgb(${h(c.r)}${h(c.g)}${h(c.b)})`;
    }

    function apply(): void {
        file.setText(["# Written by Aether (user/mods/HyprlandColours.qml) from your colours. Do not edit.",
            "general {", `    col.active_border = ${mod.active}`, `    col.inactive_border = ${mod.inactive}`, "}", ""].join("\n"));
        const hyprctl = `${Quickshell.env("CAELESTIA_PACKAGE_DIR") || Quickshell.shellPath("..")}/qs/hyprctl.exe`;
        // conhost --headless: no console window flashes
        for (const [key, value] of [["general:col.active_border", mod.active], ["general:col.inactive_border", mod.inactive]])
            mod.aether?.exec(["conhost.exe", "--headless", hyprctl, "keyword", key, value]);
    }

    // also once at start; the delay lets a colour transition settle
    Timer {
        id: debounce

        interval: 600
        running: true
        onTriggered: mod.apply()
    }

    FileView {
        id: file

        path: `${Quickshell.env("LOCALAPPDATA")}/aether-theme/hyprland.conf`
        printErrors: false
    }
}

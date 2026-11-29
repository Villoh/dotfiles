// Mod: ShellSettings - one key for the settings of the shells you are mixing.
//   qs ipc call shellsettings open bar    the settings of the shell that draws the bar
//   qs ipc call shellsettings open pick   choose among the shells in use (only one: opens it)
// Pick between the two with the argument of your key in keybinds.json.
// Chooser keys: Up / Down or Tab to pick, Enter to open, Esc (or the same key, or a click outside) to close.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.components.containers
import qs.services

Scope {
    id: mod

    property var choices: [] // [{ id, parts }] while the chooser is open
    property int current: 0

    readonly property var names: ({ aether: "Aether shell", caelestia: "Caelestia", dms: "DankMaterialShell",
        noctalia: "Noctalia", zenith: "Zenith", end4: "end-4", ryoku: "Ryoku", debian: "Debian (GNOME)",
        serp: "serpantinum", dss: "DarkShadowShell" })
    readonly property var partNames: ({ mixBar: "Bar", mixNotifs: "Notifications", mixOsd: "OSD", mixLock: "Lock screen",
        mixWallpaper: "Wallpaper", mixLauncher: "Launcher", mixDock: "Dock", mixDesktopWidgets: "Widgets" })

    // the shells drawing something, the bar's first
    function inUse(): var {
        if (WinSettings.distroMode)
            return [{ id: WinSettings.distro, parts: [] }];
        const found = [];
        for (const key in mod.partNames) {
            const id = WinSettings[key];
            if (!(id in mod.names))
                continue; // "off" and your own pieces have no settings
            let shell = found.find(s => s.id === id);
            if (!shell)
                found.push(shell = { id: id, parts: [] });
            shell.parts.push(mod.partNames[key]);
        }
        return found;
    }

    function openShell(id: string): void {
        // [IPC target, function, arguments] of each shell's own settings window
        const own = {
            caelestia: ["nexus", "openCaelestia"],
            dms: ["dms:settings", "focusOrToggle"],
            zenith: ["zenith:menu", "settings"],
            serp: ["serp:main", "embeddedSettings", ["open", ""]]
        };
        // Noctalia's window exists only while it draws its panels or is the chosen settings window
        if (WinSettings.noctaliaPanels || WinSettings.settingsStyle === "noctalia")
            own.noctalia = ["settings", "open"];

        if (id === "ryoku") {
            Quickshell.execDetached({ command: [`${RyokuHost.ryokuDir}/bin/ryoku-shell.exe`, "hub", "open"], environment: RyokuHost.env });
        } else {
            // no window of its own: its page in Aether Settings
            const call = own[id] ?? ["aether", "open", [({ aether: "aetherbar", dss: "dss" })[id] ?? "bar"]];
            WinSettings.ipc(call[0], call[1], call[2] ?? [], "");
        }
        mod.choices = []; // last: this destroys the chooser, whose click may be what called us
    }

    IpcHandler {
        target: "shellsettings"

        function open(mode: string): void {
            if (mod.choices.length) {
                mod.choices = [];
                return;
            }
            const used = mode === "pick" ? mod.inUse() : [];
            if (used.length > 1) {
                mod.current = 0;
                mod.choices = used;
            } else {
                mod.openShell(used[0]?.id ?? (WinSettings.distroMode ? WinSettings.distro : WinSettings.mixBar));
            }
        }
    }

    LazyLoader {
        active: mod.choices.length > 0

        StyledWindow {
            screen: Screens.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Screens.screens[0]
            name: "aether-shell-settings"
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(AetherStyle.palette.m3scrim, 0.35)

                MouseArea {
                    anchors.fill: parent
                    onClicked: mod.choices = []
                }
            }

            StyledRect {
                anchors.centerIn: parent
                implicitWidth: 460
                implicitHeight: list.implicitHeight + 32
                radius: 28
                color: AetherStyle.palette.m3surfaceContainer

                MouseArea {
                    anchors.fill: parent // clicks on the card don't close it
                }

                ColumnLayout {
                    id: list

                    function move(step: int): void {
                        mod.current = (mod.current + step + mod.choices.length) % mod.choices.length;
                    }

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 6
                    focus: true
                    Component.onCompleted: forceActiveFocus()
                    Keys.onUpPressed: move(-1)
                    Keys.onDownPressed: move(1)
                    Keys.onTabPressed: move(1)
                    Keys.onBacktabPressed: move(-1)
                    Keys.onReturnPressed: mod.openShell(mod.choices[mod.current].id)
                    Keys.onEnterPressed: mod.openShell(mod.choices[mod.current].id)
                    Keys.onEscapePressed: mod.choices = []

                    StyledText {
                        Layout.leftMargin: 14
                        Layout.bottomMargin: 6
                        text: "Settings of which shell?"
                        color: AetherStyle.palette.m3onSurfaceVariant
                    }

                    Repeater {
                        model: mod.choices

                        StyledRect {
                            id: row

                            required property var modelData
                            required property int index
                            readonly property bool picked: index === mod.current

                            Layout.fillWidth: true
                            implicitHeight: labels.implicitHeight + 20
                            radius: 18
                            color: picked ? AetherStyle.palette.m3secondaryContainer : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: `${mod.names[modelData.id]}: ${modelData.parts.join(", ")}`

                            Column {
                                id: labels

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 14

                                StyledText {
                                    text: mod.names[row.modelData.id]
                                    color: row.picked ? AetherStyle.palette.m3onSecondaryContainer : AetherStyle.palette.m3onSurface
                                }
                                StyledText {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: row.modelData.parts.join(", ")
                                    color: row.picked ? AetherStyle.palette.m3onSecondaryContainer : AetherStyle.palette.m3onSurfaceVariant
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: mod.current = row.index
                                onClicked: mod.openShell(row.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}

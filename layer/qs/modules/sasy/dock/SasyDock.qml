pragma Singleton

import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Sasy dock click, like macOS:
//  - click the app you are using        -> it is minimised (hidden in special:min)
//  - click an app that has hidden windows -> they come back to this workspace
//  - anything else                       -> end-4's normal click (open / switch)
// click() returns true when it handled the click.
Singleton {
    id: root
    readonly property string minWs: "special:min"

    function addr(t) {
        return `0x${t?.HyprlandToplevel?.address}`;
    }

    function click(appToplevel) {
        const tls = appToplevel?.toplevels ?? [];
        if (tls.length === 0)
            return false;

        const focused = tls.find(t => t.activated === true);
        if (focused) {
            const win = HyprlandData.clientForToplevel(focused);
            if (win && win.workspace?.name !== root.minWs) {
                Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${root.minWs}", follow = false, window = "address:${addr(focused)}" })`);
                return true;
            }
        }

        const hidden = tls.filter(t => HyprlandData.clientForToplevel(t)?.workspace?.name === root.minWs);
        if (hidden.length > 0) {
            const ws = Hyprland.focusedWorkspace?.id ?? 1;
            for (const t of hidden)
                Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${ws}, follow = false, window = "address:${addr(t)}" })`);
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${addr(hidden[hidden.length - 1])}" })`);
            return true;
        }
        return false;
    }
}

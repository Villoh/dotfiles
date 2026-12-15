// Sends every Herdr notification to the system (notify-send) instead of an in-app toast.
// shortcut: no click action (notify-send can't call back without --wait); upgrade with -A + --wait.

import { View, div } from "gpui-kit";
import { props, closeOverlay, exec } from "herdr";

export default class SystemToast extends View {
  render() {
    if (!this.sent) {
      this.sent = true;
      const p = props() ?? {};
      const urgency = p.level === "error" ? "critical" : "normal";
      exec("notify-send", ["-a", "Herdr", "-u", urgency, "-h", "boolean:suppress-sound:true", p.title ?? "Herdr", p.body ?? ""]).catch(() => {});
      if (p.overlay) closeOverlay(p.overlay);
    }
    return div();
  }
}

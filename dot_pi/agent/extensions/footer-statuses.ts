/**
 * Footer reduced to the extension status line.
 *
 * Pi's built-in footer also prints cwd, git branch and token stats; the Slate
 * sidebar and composer border already show those, so only setStatus() texts stay.
 * Same ordering and sanitising as the built-in footer.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { truncateToWidth } from "@earendil-works/pi-tui";

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		if (!ctx.hasUI) return;
		ctx.ui.setFooter((_tui, theme, footerData) => ({
			invalidate() {},
			render(width: number): string[] {
				const line = [...footerData.getExtensionStatuses()]
					.sort(([a], [b]) => a.localeCompare(b))
					.map(([, text]) => text.replace(/[\r\n\t]/g, " ").replace(/ +/g, " ").trim())
					.join(" ");
				return line ? [truncateToWidth(line, width, theme.fg("dim", "..."))] : [];
			},
		}));
	});
}

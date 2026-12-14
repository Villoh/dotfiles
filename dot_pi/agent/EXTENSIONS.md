# Pi extensions

This is an inventory of the packages declared in `settings.json`. Local paths refer to the personal `pi-extensions` checkout.

## Enabled

| Package | Purpose |
| --- | --- |
| `pi-rtk-optimizer` | RTK context optimization. |
| `pi-caveman` | Concise-response mode. |
| `@upstash/context7-pi` | Current library documentation lookup. |
| `ponytail` | Minimal-code workflow and reviews. |
| `pi-fff` | Fast file and symbol discovery. |
| `pi-cliproxyapi-provider` | CliproxyAPI model provider. |
| `pi-web-access` | Web search and content extraction. |
| `@injaneity/pi-computer-use` | Desktop and browser UI automation (Windows and macOS; Linux uses `@avifen/computer-use-linux`). |
| `@avifen/computer-use-linux` | Desktop UI automation on Linux (Linux only). |
| `pi-mermaid` | Mermaid diagrams. |
| `pi-slate` | TUI: composer, sidebar and tool cards. Replaces `read`, `edit` and `write`. |
| `@quintinshaw/pi-dynamic-workflows` | Scripted multi-agent workflows. |
| `rpiv-todo` | Task-list tool. |
| `pi-rewind-hook` | Rewind/checkpoint workflow. |
| `rpiv-ask-user-question` | Structured user questions. |
| `pi-intercom` | Local Pi session coordination. |
| `pi-permission-system` | Tool permission controls. |
| `@villoh/pi-skills-manager` | Skill management. |
| `@gotgenes/pi-subagents` | In-process sub-agents with a typed API. |
| `@narumitw/pi-plan-mode` | Read-only `/plan` collaboration mode. |
| `@narumitw/pi-goal` | Autonomous `/goal` completion. |
| `pi-claude-marketplace` | Claude plugin marketplaces (commands, skills, agents, hooks). |
| `pi-context-view` | Context usage and hidden prompt/tool inspection. |
| `pi-btw` | Parallel side conversations with `/btw` (`/btw:ask` is read-only). |

## Reserve

Tried and liked, not installed. Only one UI package at a time: they patch the same components.

| Package | Notes |
| --- | --- |
| `pi-cc-extensions` | Claude Code-style TUI (tool summaries, rich diffs, `/context`, one-line footer). Favourite alternative to `pi-slate`. Swap with `pi remove npm:pi-slate` then `pi install npm:pi-cc-extensions`, then `/reload`. It re-registers only `write`, adds no tools, and does not touch the theme. Config lives in `~/.pi/agent/pi-cc-extensions.json` (not tracked yet). The `pi-claude-code` fork adds `/undo`, `/statusline`, a startup mascot and double-Esc clear, but trails upstream fixes. |

## Disabled

| Package | Reason |
| --- | --- |
| `obra/superpowers` | Enable only when needed. |
| `@tintinweb/pi-tasks` | Untested and more than the simple todo workflow needs. |
| `pi-interactive-shell` | Its overlay interferes with terminal UX. |
| `pi-sandbox` | No Windows support; also requires `rg`. |
| `@howaboua/pi-codex-conversion` | Codex-style tools, prompt, background shells and voice for GPT models. Only useful with GPT as the main model; voice needs Codex Live (404 on the Go plan) and `alsa-lib` in nix-ld. Dictation moved to Handy. Reinstall with `pi install npm:@howaboua/pi-codex-conversion`. |

---
name: Claude Desktop
source: ptla
id: claude-desktop
edition: mini
hardware: [all]
---
**Not in the image** (decision 2026-12-09): it is Anthropic's proprietary app, and a public
image must not redistribute it. PTLA-portal offers it (Markus 2026-12-20 – there are no
"… – click to install" menu entries any more); it runs `avola-app install claude-desktop`, which
downloads the newest AppImage of the community repackaging claude-desktop-debian (aaddrick) from
GitHub into the user's home (`~/.local/share/avola/apps/claude-desktop`), adds the menu entry and
the `claude://` sign-in handler. Updated daily by `avola-app-update.timer`. Same rule as in
Starhaven.

---
name: Visual Studio Code
source: ptla
id: vscode
edition: mini
hardware: [all]
---
**Not in the image** (decision 2026-12-09): Microsoft's licence for VS Code does not allow
redistributing it. PTLA-portal offers it (Markus 2026-12-20 – no "click to install" menu entry any
more); `avola-app install vscode` downloads Microsoft's own Linux build (tar.gz) into the user's
home and adds `code` to `~/.local/bin`. Runs on the host (not the Flatpak, whose terminal and
extensions can't see host tools). Updated daily by `avola-app-update.timer`. Same rule as in
Starhaven (VSCodium could be added the same way).

# Gladsheim

Image-based (bootc) **Fedora Atomic with KDE Plasma**, one repo for all spins.

| Spin | Image | Status |
|---|---|---|
| TUXEDO dx | `ghcr.io/markus-peter/gladsheim-tuxedo-dx` | new 2026-12-12; will replace mini once mature |
| TUXEDO mini | `ghcr.io/markus-peter/gladsheim-tuxedo-mini` | first build |

Channels per image: `dev` (every build) → `testing` → `stable` (promote.yml).
Planned: hardware spins `amd`, `nvidia`, `rog`; `standard` edition skipped for now.

## What's in an image

Decided per app in `apps/` (one Markdown note per app) and per spin in
`spins/`. Open the repo folder as an **Obsidian** vault: `Software.base` shows
all apps as a table, with a view per spin. Every build also writes a
"Software per spin" table to its Actions job summary.

- **mini** = Fedora Kinoite 45 + TUXEDO drivers (built into the image) +
  TUXEDO Control Center, Nautilus, Firefox, full codecs, Git, GitHub CLI,
  Kröhnkite tiling; Obsidian from Flathub after the first boot; Claude Code in
  your home at first login; Claude Desktop and VS Code as "click to install"
  menu entries; Homebrew on first use (`brew`).
- **dx** = mini + Steam (GameMode, MangoHud, Gamescope), virtual machines
  (virt-manager, libvirt, QEMU), developer tools (Distrobox, podman-compose,
  `docker` = Podman, …), Tailscale, VPN tools, HP printing; GPU memory for AI
  set automatically on first boot.

## Switch an existing atomic system to Gladsheim

```bash
sudo bootc switch ghcr.io/markus-peter/gladsheim-tuxedo-dx:dev
systemctl reboot
```

Back to the previous system: choose it in the boot menu, or
`sudo bootc rollback && systemctl reboot`. Once on Gladsheim, change channel
with `gladsheim-channel testing|stable|dev`. Every Gladsheim image only accepts
Gladsheim images signed with its key (rule per spin in
`/etc/containers/policy.json`), on every switch and update. Coming from
another image (which doesn't know the key yet), run once after the first boot:
`sudo bootc switch --enforce-container-sigpolicy ghcr.io/markus-peter/gladsheim-tuxedo-dx:dev`
(or `gladsheim-channel dev`) – then bootc records the image as signed.

## Repo

See `CLAUDE.md` for the layout and the working rules, and
`docs/lessons-learned.md` for what the earlier Valhalla builds taught.

Gladsheim is based on Fedora Linux and is not produced or endorsed by the
Fedora Project.

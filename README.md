# Avola OS KDE

**Avola OS** – *A Vault Of Lovely Apps* – is a family of image-based Linux systems.
This repo builds **Avola OS KDE** (called Gladsheim until 2026-12-19): **Fedora Atomic
(Kinoite) with KDE Plasma**, as signed bootc images on ghcr.io, one repo for all spins. (Until
2026-12-18 the repo was `Markus-Peter/Gladsheim`; GitHub forwards the old address.)

| Spin | Image | Status |
|---|---|---|
| TUXEDO dx | `ghcr.io/markus-peter/avola-os-kde-tuxedo-dx` | main spin |
| AMD (the small edition) | `ghcr.io/markus-peter/avola-os-kde-amd` | mini apps, no TUXEDO parts |

Until 2026-12-18 the images were `gladsheim-tuxedo-dx` / `-mini` (no new builds there).
Channels per image: `dev` (every build) → `testing` → `stable` (promote.yml).
Version tags stay `45.YYYYMMDD` (Fedora major + build date); people read
"Avola OS KDE 26.12.19 alpha" in the boot menu and About.
Planned: hardware spins `amd`, `nvidia`, `rog`; `standard` edition skipped for now.

Related repos: [`Avola-OS-KDE-Shell`](https://github.com/Markus-Peter/Avola-OS-KDE-Shell)
(the Plasma applets and commands), [`Avola-OS-Themes`](https://github.com/Markus-Peter/Avola-OS-Themes)
(themes, colour-maker), [`Linux-Apps`](https://github.com/Markus-Peter/Linux-Apps)
(Bootc Image Switcher). The Omarchy/Hyprland edition (Starhaven) has its own repo.

## What's in an image

Decided per app in `apps/` (one Markdown note per app) and per spin in
`spins/`. Open the repo folder as an **Obsidian** vault: `Software.base` shows
all apps as a table, with a view per spin. Every build also writes a
"Software per spin" table to its Actions job summary.

- **mini** = Fedora Kinoite 45 + TUXEDO drivers (built into the image) +
  TUXEDO Control Center, Nautilus, Firefox, full codecs, Git, GitHub CLI,
  Kröhnkite tiling, Gear Lever (Flathub, after the first boot) and **PTLA-portal**
  ("Portal to Lovely Apps"), the one place to add apps: Flatpaks, Claude Code, Claude
  Desktop, VS Code, Sublime Text, ChatGPT, the Proton apps, Homebrew … – it
  opens by itself once, at the first login. Dropbox is ready to sign in (its own program is
  downloaded once per user); nothing else installs by itself.
- **dx** = mini + Steam (GameMode, MangoHud, Gamescope), virtual machines
  (virt-manager, libvirt, QEMU), developer tools (Distrobox, podman-compose,
  `docker` = Podman, …), Tailscale, VPN tools, HP printing; GPU memory for AI
  set automatically on first boot.

## Switch an existing atomic system to Avola OS KDE

```bash
sudo bootc switch ghcr.io/markus-peter/avola-os-kde-tuxedo-dx:dev
systemctl reboot
```

Back to the previous system: choose it in the boot menu, or
`sudo bootc rollback && systemctl reboot`. Once on Avola OS, change channel
with `avola-channel testing|stable|dev` or the Bootc Image Switcher. Every
image only accepts our images signed with its key (a rule per spin in
`/etc/containers/policy.json`), on every switch and update. Coming from another
image (which doesn't know the key yet), run once after the first boot:
`sudo bootc switch --enforce-container-sigpolicy ghcr.io/markus-peter/avola-os-kde-tuxedo-dx:dev`
(or `avola-channel dev`) – then bootc records the image as signed.

**From a `gladsheim-tuxedo-*` image** (before the rename): images from
45.20261218.1 on already trust the new names, so the switch above is
signature-checked – run it with `--enforce-container-sigpolicy`.

## Credits

Avola OS KDE is built on the work of many people. It is **based on Fedora
Atomic KDE (Fedora Kinoite)** and adds a selection of apps, a few own tools and a
look – everything else is theirs. Thank you:

- **[The Fedora Project](https://fedoraproject.org/)** – Fedora Linux and Fedora
  Kinoite, the base image (`quay.io/fedora-ostree-desktops/kinoite`). Avola OS is
  not affiliated with or endorsed by the Fedora Project; Fedora's logos are
  replaced by `generic-logos`, as their trademark guidelines ask.
- **[KDE](https://kde.org/)** – Plasma, KWin, Dolphin, Konsole, Yakuake, Discover,
  Breeze and the rest of the desktop; our applets only build on top of them.
- **[bootc](https://github.com/bootc-dev/bootc), [OSTree](https://ostreedev.github.io/ostree/)
  and [rpm-ostree](https://github.com/coreos/rpm-ostree)** – image-based updates,
  rollbacks and the rechunking that keeps downloads small; the bootc project's
  GitHub actions and `bcvk` run our VM boot test.
- **[Universal Blue](https://universal-blue.org/)** (Bluefin, Aurora, Bazzite) –
  the example for building, signing and shipping Fedora Atomic images this way.
- **[Sigstore / cosign](https://www.sigstore.dev/)** and
  **[Podman](https://podman.io/) / [skopeo](https://github.com/containers/skopeo)** –
  signing, signature checks and the container tooling.
- **[TUXEDO Computers](https://www.tuxedocomputers.com/)** – `tuxedo-drivers` and
  the TUXEDO Control Center for the InfinityBook.
- **[RPM Fusion](https://rpmfusion.org/)** – multimedia codecs and Steam.
- **[GNOME](https://www.gnome.org/)** – Nautilus, Sushi and LocalSearch.
- **[Mozilla](https://www.mozilla.org/)** – Firefox.
- **[Flathub](https://flathub.org/)**, **[Homebrew](https://brew.sh/)**,
  **[Distrobox](https://distrobox.it/)** and **[Toolbx](https://containertoolbx.org/)** –
  where the apps outside the image come from.
- **[Valve](https://store.steampowered.com/)** (Steam, Gamescope),
  **[Feral Interactive](https://github.com/FeralInteractive/gamemode)** (GameMode),
  **[MangoHud](https://github.com/flightlessmango/MangoHud)**,
  **[libvirt](https://libvirt.org/) / [QEMU](https://www.qemu.org/) /
  [virt-manager](https://virt-manager.org/)**, **[Tailscale](https://tailscale.com/)**,
  **[WireGuard](https://www.wireguard.com/)**, **[HPLIP](https://developers.hp.com/hp-linux-imaging-and-printing)**.
- **[Kröhnkite](https://github.com/anametologin/krohnkite)** – tiling for KWin.
- **[JetBrains Mono](https://www.jetbrains.com/lp/mono/)** – the boot menu font.
- **[claude-desktop-debian](https://github.com/aaddrick/claude-desktop-debian)** –
  the Linux build of Claude Desktop that the app menu installs on request;
  **[Anthropic](https://www.anthropic.com/)** – Claude Code and Claude Desktop
  (installed into your home on request, not part of the image).
- **[Microsoft Visual Studio Code](https://code.visualstudio.com/)** – installed
  on request from Microsoft, not part of the image.
- The **Valhalla** builds this repo grew out of, and everyone whose packages,
  bug reports and documentation made the lessons in `docs/lessons-learned.md`
  possible.

All trademarks belong to their owners. If we missed someone, please open an issue.

## Repo

See `CLAUDE.md` for the layout and the working rules, and
`docs/lessons-learned.md` for what the earlier Valhalla builds taught.

Avola OS is based on Fedora Linux and is not produced or endorsed by the
Fedora Project.

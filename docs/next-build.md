# Queued for the next build

Small changes Markus wants, but not worth a build of their own. Do them
together with the next build that is started for a better reason, then
delete the item here (and this file when it is empty).

Found in Markus' VM on 2026-12-16 (`gladsheim-tuxedo-dx:dev`, 45.20261216.1,
installed with Anaconda in the Valhalla days, btrfs):

1. **[prepared, local commit – rides with the next build]** **`gladsheim-channel status` crashes without root.** It runs
   `bootc status --format json`, which answers only as root; as a normal user
   the Python line gets empty input and prints a JSONDecodeError traceback.
   Switching works (it re-runs itself with sudo). Fix: read the state in a
   way that works unprivileged (e.g. `rpm-ostree status --json` over D-Bus),
   or run bootc via sudo, and print a clean message if it still fails.
2. **[prepared, local commit – rides with the next build]** **tmpfiles noise:** `"/home" / "/srv" / "/root" already exists and is not a
   directory` on every boot (they are symlinks into /var on image systems).
   Remove the offending rules at build time, as Starhaven does in
   `bootc-rootfs.sh` (fail the build if upstream changes them).
3. **`systemd-remount-fs.service` fails on Anaconda installs.** fstab has
   `UUID=… / btrfs subvol=root,compress=zstd:1,ro`; `/` is now a composefs
   overlay, and remounting it with those options fails ("overlay: No changes
   allowed in reconfigure", mount exit 32). Harmless (/etc, /var writable),
   fixed by hand in the VM by commenting out the `/` line (root comes from
   `root=UUID=… rootflags=subvol=root`). To do: install from the Gladsheim ISO
   in a VM and check whether it writes the same line. If yes, ship a small
   oneshot that comments out exactly that `/` line once, only when `/` is a
   composefs overlay, and keeps a backup of fstab.
4. **[prepared, local commit – rides with the next build: user unit masked]** **Optional: `grub-boot-success.service` (user unit) fails** – it can't
   write the GRUB env flag because `/boot` is read-only. Only effect: GRUB's
   menu auto-hide doesn't learn about successful boots. Silence it (mask the
   user unit in the image) or make the flag writable the way
   `gladsheim-grub-sync` remounts `/boot`.

Prepared 2026-12-16 21:50 (shell chat), not pushed: 1 → `gladsheim-channel` reads the state with
`rpm-ostree status --json` (works for normal users), `bootc` as root fallback, a clean message if
both fail; 2 → 60-system.sh comments out the /home, /srv, /root rules in /usr/lib/tmpfiles.d and
fails the build if `systemd-tmpfiles --cat-config` still has any; 4 → 60-system.sh masks the user
units grub-boot-success.service/.timer (`systemctl --global mask`). Item 3 stays open (needs an
ISO install in a VM first).

5. **[prepared, local commit]** `qtpaths` / `qdbus` not on PATH (only in /usr/lib64/qt6/bin) →
   `xdg-mime` failed when `gladsheim-app` registered Claude Desktop. 60-system.sh links them into
   /usr/bin (from Claude CLI's `docs/vm-findings.md` in the shell repo, 2026-12-16).

Seen and harmless, nothing to do: `mcelog` fails in VMs (known); early udev
"Unknown group render/video/kvm…" lines (the groups exist, /dev/dri and
/dev/kvm have the right owners); a leftover `~/.XCompose` from the Omarchy
days in Markus' home.

- **[proposed, waiting for Markus's OK]** `newuidmap`/`newgidmap` also setuid
  (as Starhaven does): in the CI test VM their file capabilities are gone
  (xattrs don't survive bcvk's ephemeral boot), so rootless podman fails there
  with "newuidmap: write to uid_map failed". Root podman, distrobox and the new
  policy were fine in the same VM (boot test 49928687402, 2026-12-17).

- Dolphin back as a second file manager (Nautilus stays the default) –
  15-files.sh, apps/Dolphin.md (Markus, 2026-12-17).

- Nautilus/GTK apps get the theme's folder icons (GSettings + gtk
  settings.ini) and, for downloaded themes, its colours (gtk.css block from the
  KDE scheme) – KDE shell `1d9ad77` + `a70f0c1`, pinned 2026-12-18.

- `DEFAULT_HOSTNAME="avola"` in os-release (new installs suggest "avola"
  instead of "fedora"; existing machines keep their name) – Markus 2026-12-19.

Later, not for the next build:
- A clean-up rule for old builds in the registry that only ever were `dev`.
- Optional: channel line in the Avola Center card, and a "GPU memory for
  AI" entry (card or System Settings).
- Drop the `avola-os-kde-tuxedo-mini` spin (until 2026-12-18 `gladsheim-tuxedo-mini`) once dx is mature and tested
  (Markus, 2026-12-12).
- After every machine runs `avola-os-kde-*`: delete the old `gladsheim-tuxedo-*`
  packages on ghcr.io and the old-name signature rules in 60-system.sh.

Avola rename transition (2026-12-19) – remove once every machine has booted an image with it
and `journalctl -t avola-old-name` stays empty (Markus checks Sun 20 Dec and later):
- the `gladsheim-*` stand-ins (60-system.sh, image commands; the shell has its own),
- `avola-migrate` + its unit and the links /var/lib/gladsheim, /etc/gladsheim it leaves,
- `/etc/pki/containers/gladsheim.pub`, the hidden `gladsheim-<app>.desktop` entries
  (avola-app write-menu + migrate_entries), the old-folder fallbacks in avola-grub-sync,
  avola-app and avola-user-setup, the old marks/folders in avola-grub-sync,
- `gladsheim-theme` in allowed_signers – only after the themes chat has re-signed every theme.

Queued for the next build (Markus 2026-12-19, local commits, push with the next build):
- Themes pin `dcd49b6` (Avola rename on the themes side; dist/avola unchanged).
- **Dropbox** in mini and dx (`apps/Dropbox.md`): RPM Fusion `nautilus-dropbox` + `dropbox`, Fedora
  `dolphin-plugins` with the Dropbox plugin on by default (`/etc/xdg/dolphinrc`), sidebar entry in
  Dolphin and Nautilus once `~/Dropbox` exists (avola-user-setup). Not yet seen: RPM Fusion's
  Fedora 45 build of nautilus-dropbox – the build stops with a clear error if it's missing.
- (pushed [skip ci], 2026-12-19 21:40) shell `9de21f4` (tiling off fix, image dot ≤ 1 h old),
  Linux-Apps `35bbf08` (switcher checks itself on open + every 30 min, banner names the version),
  `avola-fstab-reload.service` (all spins). VM checks 6d–6f in `claude/avola-settings-v1-build-handover.md`.
- **Avola default look** (Markus 2026-12-19, project doc `claude/avola-default-look-handover.md`) –
  local commit, NOT pushed: it must go together with the shell's part, and no build before Markus
  says so.
  - Themes pin `8291280` (palette avola = wallpaper colours + Avola gold; dist/avola unchanged).
  - 40-look.sh installs **only the avola palette**: `/usr/share/avola/themes/env/avola-{dark,light}.env`,
    `…/gtk/avola-{dark,light}/`, `/usr/share/color-schemes/Avola{Dark,Light}.colors`,
    `/usr/share/konsole/Avola{Dark,Light}.colorscheme` (the old "no palettes" check now allows exactly these).
  - The image sets no colour scheme / accent for new users itself (no /etc/xdg/kdeglobals) – the shell
    sets AvolaDark + #E6C15A and glow 35/35/20.
  - Shell pinned: `dab5daf` (was `868c228`: Avola palette by its env files, Avola gold accent, glow
    35/35/20, "Use" resets; plus `34cd4f1` lock screen = desktop background, splash after login
    avola-afterlogin, install.sh no longer touches /etc/xdg/ksplashrc; `dab5daf` colour-maker 3 radius).
  - VM check: "Use" on Avola → dark surfaces + gold, soft gold glow around bar and dock; light →
    light surfaces, accent #B08A1E.
- **Splash after login + lock-screen wallpaper** (Markus 2026-12-19, project doc
  `claude/avola-lock-and-afterlogin-handover.md`) – local commit, NOT pushed, with the default look:
  - Themes pin `4a19b7f` (includes `8291280`): `dist/avola/lookandfeel/avola-afterlogin` →
    `/usr/share/plasma/look-and-feel/avola-afterlogin`, default in `/etc/xdg/ksplashrc`
    (`[KSplash] Theme=avola-afterlogin`; the shell's install only removes an old ksplashrc – it has
    no splash of its own any more, so nothing to agree on).
  - `/etc/xdg/kscreenlockerrc`: lock-screen wallpaper for new users = Avola Arches (55-login.sh –
    it used to delete this file). The shell keeps it in step with the desktop wallpaper later.
  - VM check: after login the Avola splash (logo, tagline, gold line); Meta+L → Arches + gold accent;
    once the shell part is in, ◀ ▶ changes the lock screen too.
- **Colour-maker 3 + Secure Boot boot menu** (themes chat, `claude/avola-colourmaker3-handover.md`) –
  local commit, NOT pushed: themes pin `cc03841` (includes `4a19b7f`, `8291280`): colour-maker 3 (glow as
  light bleeding for downloaded themes, job key `radius`); `avola-grub-sync` now uses the shipped
  `theme-sb.txt` + `logo-sb.jpg` + `hint-sb.jpg` for Secure Boot (derived one only if a theme has none).
  VM check with Secure Boot: logo + tagline small and sharp, entries under the Doorway's left edge, chosen
  one gold, "Starts in N s" + keys hint at the bottom, nothing cut off at 1024x768. Shell VM checks
  1–6i: `claude/avola-settings-v1-build-handover.md`.
- **Proton VPN** (Markus 2026-12-19, mini + dx) – local commit, NOT pushed: Proton's own Fedora
  repository in `00-repos.sh` (key fingerprint pinned for Fedora 45, release package checked against
  it), app note `apps/Proton VPN.md` (`proton-vpn-gnome-desktop` + `libappindicator-gtk3`).
  VM check: the app starts from the menu, sign-in works (password kept in KDE Wallet), connect /
  disconnect, the tray icon in Plasma's tray, kill switch on → off leaves no `pvpn-*` connection,
  colours dark + gold like the other GTK apps.

## After 45.20261219.6 (built 19 Dec 23:50) – queued 20 Dec
- **Supernova 2026.12.4 support** (project doc `claude/supernova-2026-12-4-build-handover.md`) – local
  commit, NOT pushed, no build without Markus's go:
  - Themes `2086198` (colour-maker 4: colour lists, pointer template; `b9fcf58` splashes with the small
    Avola logo; `1e4d41d` accent wallpapers). The image's colour-maker test passes with it; the Avola
    files the image installs are unchanged.
  - Shell `f64b0b6` (colour lists, painted pointers, accent wallpapers + watch, theme's splash or
    avola-afterlogin). All 48 checked files present; check list + WatchBox, AccentScene, accent shader.
  - Linux-Apps `68a916c` (image switcher grows with the window, follows the Avola menu's Roundness);
    47-image-switcher.sh writes `[look]` into its config.toml (checked with tomllib).
  - Supernova 2026.12.4 is released by the themes chat only after this image is out.
  - VM checks: section 5 of the doc.
- **Login with the user's look** (section 6 of `claude/supernova-2026-12-4-build-handover.md`, Markus
  20 Dec 02:20: password every time) – local commit, NOT pushed:
  - Themes `030d764` (Avola login reads `theme.conf.user`: `wallpaper=`, `wallpaperVeil=`, colours;
    also `da45e62` Midgard "Dawn" splash).
  - `/usr/share/sddm/themes/avola/theme.conf.user` → `/var/lib/avola/login/theme.conf.user` (link, 40-look);
    `d /var/lib/avola/login 0755` (tmpfiles, 60-system); SELinux label like SDDM's themes (55-login).
  - Root helper `/usr/libexec/avola-login-sync` (`apply [--picture <file>] key=#RRGGBB … [font=…]` |
    `reset`), polkit action `org.avola.login-sync` – `auth_admin` for allow_any / inactive / active, no
    `.rules` file. Accepts only the nine colour keys + font; the picture must be the caller's own regular
    file (no link), JPEG/PNG by its first bytes, ≤ 25 MB; writes only into /var/lib/avola/login.
    Tested in the build (60-system.sh) against a scratch root, incl. every kind of bad input.
  - Shell pinned `4d3331a` (Supernova 2026.12.4 `f64b0b6`, focus blur `698bbc7`, login button `e39ed0f`; its
    `avola-login` sends exactly the helper's arguments – checked against the helper).
  - VM check 8: Avola settings → Login screen → "Use this look" asks for the password; after logging out
    the login shows the wallpaper and colours; "Avola's own" → the plain login.
- **Window effects – Burn My Windows** (`claude/avola-effects-build-handover.md`, Markus 20 Dec 02:41,
  option B) – pushed [skip ci] for the daily build: `Schneegans/Burn-My-Windows` v49 (`abccd27`) built in
  the Containerfile's `burnmywindows` stage (`build_files/burn-my-windows.sh`: upstream's kwin/build.sh,
  every effect checked – metadata KWin/Effect, Id = folder, main.js, every shader it names), 18 effects
  in `/usr/share/kwin/effects/kwin6_effect_*` (folder/Id with underscores: energize-a →
  `kwin6_effect_energize_a`; upstream's Glide left out), licences in `/usr/share/licenses/burn-my-windows/`,
  none on by default. App note `apps/Burn My Windows.md`.
  - Shell pinned `1e1744a` (Effects box + `avola-effects`; ids `kwin6_effect_<nick with _>` checked against
    all 18 built effects). Includes Supernova 2026.12.4, focus blur and the login button (`4d3331a`).

## Proton apps (Markus 20 Dec, `claude/proton-apps-rpm-handover.md`) – built in 45.20261220.0 (daily build 20 Dec)
- **Proton VPN only in TUXEDO dx / ROG dx:** `apps/Proton VPN.md` → `edition: dx`, `hardware: [tuxedo, rog]`
  (mini loses it); `00-repos.sh` adds Proton's repository only for spins whose list has it; 60-system.sh
  fails the build if a spin without it still has the rpm or a Proton repo file.
- **Proton Pass / Mail / Authenticator as home installs** in `avola-app` (`install proton-pass|proton-mail|
  proton-authenticator`, daily updates with the same checks): Proton's `version.json` → first Stable release →
  its one `.rpm` on `proton.me/download/…` → SHA-512 must match → every requirement of the rpm must already be
  in the image (`rpm -q --whatprovides`) → unpacked without root (`rpm2cpio | cpio`) → the rpm's own menu
  entry pointed at the home folder. Any step fails: nothing installed, message in the notification. A refused
  update keeps the installed version and doesn't stop the other apps. Tested locally with stand-ins
  (`tests/proton-app-test.sh` in the build chat's workspace: 29 checks); the real downloads only in the VM.
  The first-boot helper (not built yet) calls these.
- Fixed on the way: `avola-app install <app>` without `--launch` ended with exit status 1; the help text
  was cut off.
- **Proton VPN as a home install: not built** – see the report in the project doc (root daemon, Python
  libraries from Fedora, NetworkManager rights). Waiting for Markus's decision / a VM test on mini.
- VM checks (after the build): on dx Proton VPN as before; on mini no Proton VPN, no Proton repo.
  `avola-app install proton-pass` (and mail, authenticator): installs, starts from the menu, sign-in works;
  `avola-app list` shows the version; `avola-app remove proton-pass` leaves nothing.

## PTLA prerequisites (shell chat, `claude/welcome-helper-windows-apps-handover.md` §9, 20 Dec 13:15) – built 20 Dec (45.20261220.1/.2)
- **Windows apps on dx (all hardware):** `apps/Windows Apps Support.md` – Fedora's `freerdp` (FreeRDP 3) for
  WinBoat; Podman, podman-compose, KVM were already in dx. 60-system.sh checks that dx has `xfreerdp3` or
  `xfreerdp` and prints which one + its version.
- **Gear Lever on every image:** `apps/Gear Lever.md` – Flathub `it.mijorus.gearlever`, first-boot Flatpak
  (avola-flathub), like Obsidian. Manages the AppImages PTLA offers.
- **Open – mini check:** can AppImages start on mini? Old AppImages need FUSE 2 (`libfuse.so.2` from
  `fuse-libs`, and libfuse 2 mounts with the `fusermount` program from `fuse`); new ones (static runtime)
  need only `fusermount3`, which Kinoite has. In the VM: `rpm -q fuse fuse-libs fuse3`. If FUSE 2 is missing:
  add it to mini (a note "AppImage Support", edition mini) – or tell the shell chat, and PTLA unpacks
  AppImages like `avola-app` does.
- **Logo rule** (CLAUDE.md, lessons-learned "Licences"): "Avola never ships or shows recoloured logos; users
  may tint their own icons locally (PTLA)" replaces "never recolour brand logos".
- **Later, once PTLA is built** (`Markus-Peter/Linux-Apps` `ptla/`, designed in `317c7f7`, not built yet –
  nothing to pin or install now): pin Linux-Apps, install `ptla/`; Claude Code's automatic first-login install
  becomes an opt-in tick in PTLA.
- Proton: unchanged (`claude/proton-apps-rpm-handover.md`).
- VM checks after the build: dx – `xfreerdp3 --version` (or `xfreerdp`); both – Gear Lever in the menu after
  the first login; WinBoat itself needs nested virtualisation or the TUXEDO.

## Built 20 Dec: dx 45.20261220.1, mini 45.20261220.2 (`claude/next-build-handover-2026-12-20-progress-splash-clamav.md`)
- **Pins:** shell `c831fd7` (one-time splash fix in `avola-first-look`: a user's old `Theme=org.kde.breeze.desktop`
  in `~/.config/ksplashrc` becomes `avola-afterlogin` once; logo rule in its CLAUDE.md); Linux-Apps `1fba11d`
  (Bootc Image Switcher progress bar via `bootc --progress-fd`), now `b20bf6e` (adds only PTLA-portal's catalogue and
  README – the image still takes only `bootc-image-switcher/`). 47-image-switcher.sh reports whether Fedora 45's bootc has `--progress-fd`.
- **ClamAV on dx:** `apps/ClamAV.md` – `clamav` + `clamav-freshclam` (Fedora's name since 2023, was `clamav-update`;
  it also stands in for `clamav-data`, so no definitions in the image). 68-services.sh: no `clamd` /
  `clamav-server` / `clamav-data`; every ClamAV unit disabled, build fails if one is enabled; tmpfiles.d keeps
  `/var/lib/clamav`; prints Fedora's `freshclam.conf` owner lines (report only – ClamUI's Fedora note).
- **FUSE report** in every spin's log (`rpm -q fuse fuse-libs fuse3 fuse3-libs`) – answers the mini check for
  Gear Lever without a VM.
- Together with the PTLA prerequisites above (FreeRDP on dx, Gear Lever, logo rule).
- VM checks: log in once → Avola's splash (not KDE's) from the second login on; image switcher Update shows
  "Downloading · … MB of … · about … left · …%"; on dx `clamscan --version`, `systemctl status clamav-freshclam`
  inactive + disabled, `free -h` without a clamd; Gear Lever in the menu.

## Rides with the PTLA-portal build (Markus 20 Dec, `claude/ptla-portal-handover.md`) – DONE in the PTLA-portal build below
PTLA-portal ("Portal to Lovely Apps", the former first-boot helper; technical id `ptla`, Linux-Apps `ptla/`) isn't
built yet. When it is: pin Linux-Apps, install `ptla/`, menu entry "PTLA-portal", opens by itself only at the first
login. **In the same build, and not earlier**, first boot becomes Flathub + Gear Lever only – remove:
- Obsidian as first-boot Flatpak (`apps/Obsidian.md`),
- Claude Code's automatic first-login install (`avola-user-setup`, its app note),
- the Claude Desktop / VS Code "click to install" menu entries (`source: menu`; `avola-app` itself stays – PTLA-portal
  uses it),
- Dropbox's menu entry (PTLA-portal installs Dropbox with the Nautilus extension and Dolphin's Dropbox plugin),
- the `brew` auto-setup (`avola-brew` itself stays – PTLA-portal uses it).
PTLA-portal then offers them as "★ Highly recommended", installed the same ways. It needs from the image: Flatpak +
Flathub, Gear Lever, `avola-app`, `avola-brew`, Podman (user Quadlets); dx-only apps are greyed out on mini.

## Found in the 20 Dec build logs – waiting for Markus
- **mini has no FUSE 2** (`fuse`, `fuse-libs` missing; dx has both). Old AppImages won't start on mini through
  Gear Lever. **Markus 20 Dec 22:52: yes** – note `apps/AppImage Support.md` (rpm `fuse` + `fuse-libs`, edition
  mini, pushed [skip ci] by the shell chat); rides with the next build. Check: the FUSE report shows both on mini.
- Image switcher progress check (Markus 20 Dec 15:42: build chat fixes it) – Linux-Apps `5a4d445` asks bootc with
  fd 3 instead of 1 (bootc refuses 0–2); pinned, pushed [skip ci] for the daily build. 47-image-switcher.sh's own
  report still asks with fd 1 – changed to 3 as well. VM check: Update shows "… MB of … · about … left".

## PTLA-portal build (Markus OK'd 20 Dec 17:27, `claude/bar-colours-ptla-v1-build-handover.md`) – local commit, ask before building
- **Pins:** shell `fc17b8b` (colours in the bar: icons Text/Accent/Partner, dock halo Accent/Partner – `avola-partner`;
  round dock halo; watch row always shown; focus blur without the Yggdrasil flash; focus blur v0.4), Linux-Apps
  `3283bdf` (PTLA-portal v1; Image Switcher unchanged since `5a4d445`). Check list: `BarColoursBox.qml`,
  `/usr/bin/avola-partner`.
- **PTLA-portal** built in the `linuxapps` stage (`build_files/linux-apps.sh`), installed by `70-ptla.sh` (after
  60-system, so `avola-app`/`avola-brew` are there): `/usr/bin/ptla`, `/usr/libexec/ptla/backend`, catalogue, logo
  template, menu entry "PTLA-portal", `/etc/xdg/autostart/ptla-first-login.desktop`; `/usr/share/ptla/config.json` =
  `{"edition": "dx"|"mini"}`. Checks: no missing libraries (ldd), backend status as a fresh user = 17 pages + the
  edition, every command it calls exists; the dx needs (clamscan, podman-compose, xfreerdp, distrobox, protonvpn-app) are
  printed per spin.
- **First boot = Flathub + Gear Lever only.** New note source `ptla` ("offered by PTLA-portal, never installed by
  itself") replaces `menu` (removed from apps.py) and is used by Obsidian, Claude Code, Claude Desktop, VS Code,
  Sublime Text, ChatGPT. `first-login.txt` is empty; `avola-user-setup` keeps the mechanism and the Dropbox part.
- **No "… – click to install" entries any more:** `avola-app write-menu` and the hidden `gladsheim-<app>` aliases are
  gone; 60-system.sh fails the build if any menu entry still runs `avola-app install`. Installed apps keep their entries;
  a dock pin to a never-installed placeholder disappears.
- **Dropbox:** the launcher stays; Fedora's Dropbox menu entry is hidden in the image (original kept in
  `/usr/share/avola/dropbox/`), `avola-user-setup` gives it back to a user once `~/.dropbox-dist` exists.
- **`brew`:** no automatic setup – before Homebrew is set up it only points to PTLA-portal / `avola-brew setup`.
- **New `avola-app` recipes** (tested locally with real gpg signatures – `tests/sublime-chatgpt-test.sh`, 22 checks; the
  Proton tests still pass):
  - `sublime-text`: version from Sublime HQ's update check, tarball + `.asc`, `gpgv` against Sublime HQ's key; the build
    fetches that key once (60-system.sh) and checks it has the pinned fingerprint `1EDDE2CDFC025D17F6DA9EC0ADAE6AD28A8F901A`
    (key id ADAE6AD28A8F901A as Sublime's forum shows it – **the full fingerprint is from memory; the build stops if
    the real key differs**). Not their rpm (SHA-1-signed, refused by current rpm).
  - `chatgpt`: OpenAI's signed repository – pinned key `3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4` (taken from the rpm's
    install script), signed `repomd.xml` → package list → rpm checksum, then Proton's rpm checks. **May be refused** if
    the rpm needs packages the image lacks – VM test.
  - Generic rpm change: a start script that calls the rpm's own `/usr`/`/opt` files is now pointed into the home folder
    (ChatGPT's `codex-launcher`) instead of refused.
- VM checks: first login → PTLA-portal opens once (not again at the next login); Add apps lists 17 pages; on mini dx
  apps greyed; no "click to install" entries in the menu; `brew` without Homebrew only prints the hint; install Sublime
  Text and ChatGPT from PTLA-portal (ChatGPT may say which parts are missing); Dropbox from PTLA-portal, then its menu
  entry at the next login.

## Bluefin DX comparison (Markus 20 Dec 19:44) – local commit, NOT pushed, no build without Markus's go
Every app Bluefin dx ships and Avola dx lacks (`ublue-os/bluefin` 86422ce), each the best way – in the image when it
needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal. Full table and what was
left out (and why): project doc `claude/app-policy-all-builds.md` §9.
- **New image notes (dx):** Docker CE (replaces podman-docker – Markus chose it over the Dec 9 policy; repo key pinned
  in 00-repos.sh; docker.socket on; the group comes from our sysusers.d entry, as the Valhalla lesson says; nobody in
  the docker group), Incus, Cockpit (socket off) (
  **ROCm left out – Markus 20 Dec 19:55, as decided before: 4.8 GiB, local AI uses Vulkan; the build fails if a ROCm
  package gets in**), Performance Tools, Input Tools (ydotool – Markus 20 Dec, daemon off),
  Mice and Monitors, Laptop Power Tools, Phone Tools, Office Network and Domain Login, Encrypted Folders (Plasma Vault
  + CryFS/gocryptfs), Programmer Fonts, Shells, Extra Printer Drivers, System Extras. Development Tools and Virtual
  Machines got Bluefin's extras.
- **New PTLA notes (source ptla):** restic, rclone, BorgBackup, tmux, gum, fastfetch, wl-clipboard, numactl,
  podman-tui (Homebrew); Flatpak Builder, Piper (Flatpak). PTLA-portal's catalogue doesn't have them yet → shell chat.
- 68-services.sh: Docker checks; Cockpit, Incus, Samba, autofs, ydotool must stay off; prints which of the new packages
  are in (`rpm -q`).
- **Expect:** the image grows (virt-v2v, Docker, Samba, Cockpit – roughly 1 GB, to measure); a package name
  that doesn't exist in Fedora 45 stops the build in 10-packages.sh (fix and rebuild, 5-attempt rule).
- VM checks: `docker run hello-world` with `sudo`, and rootless (`dockerd-rootless-setuptool.sh install`); Plasma Vault creates a CryFS vault; Dolphin → folder → Properties → Share (Samba); `ddcutil detect`;
  `sudo systemctl enable --now cockpit.socket` → https://localhost:9090.

## Next pins (shell chat 20 Dec 20:20, `claude/next-pins-2026-12-20-evening-handover.md`) – local commit, NO build until Markus says
Markus wants more PTLA-portal work first; the shell chat may send a newer Linux-Apps commit – take the latest.
- shell `7be8c2f` (only: the theme-extras heading reads "From Avola"); Linux-Apps `5a29e5f`:
  - Image Switcher: Update on Fedora Atomic uses `bootc upgrade --progress-fd` when the system has no rpm-ostree changes
    of its own, else `rpm-ostree upgrade` with its layer lines as the bar; new `qml/ProgressLine.qml` (in CMake – checked);
  - PTLA-portal: the Bluefin dx apps (Homebrew restic, rclone, BorgBackup, tmux, gum, numactl, podman-tui, fastfetch,
    wl-clipboard; Flatpak Builder; Piper dx-only), WinBoat with Podman or Docker, Proton VPN "Part of Avola", Dropbox
    entry copied at once. Backend status checked here: 17 pages, 164 apps.
- Rides together with the Bluefin DX comparison above (Docker CE, …) – all unpushed.
- VM checks: Update shows MB and time left; Proton VPN on dx reads "Part of Avola ✓"; Piper tickable on dx.

## Next pins (shell chat 21 Dec 01:30, `claude/next-pins-2026-12-21-night-handover.md`) – local commit, ask before building
- shell `3bf95c8` (was `7acffc6`; adds: accent wallpapers no longer blank after a login): animations button / calm mode (`avola-animations`), dock halo in a partner colour with downloaded
  themes, Terminal Table line icons, fastfetch's Doorway mark (`avola-fastfetch-logo`, `/etc/xdg/fastfetch/config.jsonc`).
- Linux-Apps `95da5e3`: PTLA-portal's real app icons in `/usr/share/ptla/icons` (20 png + 1 svg; Apache-2.0 / MIT / GPL-3.0
  per SOURCES.json, never recoloured), no blank icons after a theme change, tray icons in App icons.
- Themes stays `d398398`. New checks: animations status `on`, fastfetch config + 13-line mark, Glyph.qml, ≥ 20 icons.

## Next pins (shell chat 21 Dec 22:52, `claude/next-pins-2026-12-21-late-handover.md`) – Markus's OK given, building
- shell `3fe6cd6` (60984d3 + the halo nudge `avola-dock nudge`): Avola Center world clock (orbit / map with night shadow / watches; city search from Natural Earth,
  public domain), lock button, bars On the edge, settings rearranged in folds, side panels (`avola-sidepanels`, KDE's
  Quick launch), the menu's switches at login (`avola-menu-login`).
- Linux-Apps `dd7c2d7`: KDE's tray icons in the bar-icon colour (login check `ptla --retint --if-changed`, new autostart
  `ptla-retint.desktop` – installed by 70-ptla.sh now), Bootc Image Switcher's own disc icon.
- Themes stays `d398398`. New checks: the retint autostart, avola-lock / avola-sidepanels / avola-menu-login + its
  autostart, Quick launch widget, world clock shader, SidePanelsBox.qml, the switcher's icon and its Icon= line.

# Lessons learned – from the Valhalla builds

Everything the four earlier image repos found out the hard way, so Gladsheim
doesn't have to find it again. Collected 2026-12-08 from the commit history and
notes of:

| Repo | Desktop | Commits |
|---|---|---|
| Markus-Peter/Valhalla-COSMIC | COSMIC, TUXEDO | 28 |
| Markus-Peter/Valhalla-Minimal | COSMIC, guest/browsing | 13 |
| Markus-Peter/Valhalla-COSMIC-ASUS-ROG | COSMIC, ROG + NVIDIA | 6 |
| Markus-Peter/Valhalla-Hyprland-Tuxedo | Hyprland + Omarchy, TUXEDO | 47 |

Status markers: **[in Gladsheim]** already applied here · **[later]** applies
when that part is added · **[open]** found but never fixed.
Desktop-only lessons (COSMIC themes, Omarchy scripts) are at the end, shortened.

Not taken over on purpose: the icon sets, cursors and wallpapers – Gladsheim
starts its look from scratch. Only the colours of the palettes are kept (Claude
project doc `claude/palettes-from-valhalla.md`).

---

## 1. Build pipeline

- **Rechunk after building** (`rpm-ostree compose build-chunked-oci --bootc
  --format-version=2`, run from the built image itself, with root Podman). Updates
  then download only changed layers. Files no package owns (compiled kernel
  modules, `/usr/lib/opt/*`) get their own layer through a `user.component`
  xattr (`build_files/component.sh`). **[in Gladsheim]**
- **Never publish unsigned.** The image installs a policy that trusts only signed
  versions of itself; one unsigned push made installed Minimal systems reject
  every later update. The CI now refuses to build without the signing secret and
  checks it matches `cosign.pub`. **[in Gladsheim]**
- **`--enforce-container-sigpolicy` and the policy default.** bootc refuses
  the flag while policy.json's *overall* `default` is `insecureAcceptAnything`
  (ostree-ext checks only that one line). Fix (2026-12-16): overall default
  `reject`, plus an explicit `"": insecureAcceptAnything` per transport
  (docker, containers-storage, oci, …) so podman/toolbox/distrobox still pull
  anything; the per-spin `sigstoreSigned` rules are the more specific scope.
  The build checks all three and does a real `skopeo copy` of a public image.
  With it, bootc records the image as `ostree-image-signed:…`;
  `gladsheim-channel` uses the flag again. Note: an `ostree-unverified-registry`
  reference does **not** switch policy.json off (bootc source:
  `ContainerPolicyAllowInsecure` "defers to the containers-policy.json
  default") – the per-image rule was enforced all along; only bootc's own
  "strict default" demand was missing. **[in Gladsheim]**
- **Signing policy details:** registry paths are lowercase (`${IMAGE_VENDOR,,}`);
  create `/etc/containers/policy.json` from `/usr/share/containers/policy.json`
  before adding the rule. **[in Gladsheim]**
- **A push cancels a running build** (concurrency group). Batch related fixes
  into one push; staged-only commits use `[skip ci]`. Never push while a build is
  running (Markus's rule).
- Builds take ~16 min (Hyprland with stage 2 longer). Ask Markus before starting
  one; diagnose with quick checks first. Cancel only after more than 5 failed
  attempts, then decide together.
- **Fedora's container image (`registry.fedoraproject.org/fedora`) has no
  Python** – install `python3` in a build stage before using it (first Gladsheim
  build, 2026-12-08). **[in Gladsheim]**
- **Set the signing secret straight from the file**, not by copy-paste:
  `gh secret set SIGNING_SECRET -R <owner>/<repo> < cosign.key`. A pasted key
  failed with "invalid pem block" (2026-12-08). The CI says so clearly now.
  **[in Gladsheim]**
- **Resolve package sets in a Fedora container first** (`podman run
  fedora:45 dnf5 install --assumeno …`) – catches renamed packages in seconds
  instead of a failed 16-minute build.
- **Pin downloads with a checksum** (`versions.env`: version + sha256, bump
  both together). No `releases/latest`, no branch names. Exception: Claude
  Desktop (new release every few days) – latest, and a failure only warns.
  Markus wants few outside dependencies. **[in Gladsheim]** for Claude Desktop
- **Fail loudly, never ship silently broken.** Valhalla Minimal shipped without
  any of its themes because the theme step only warned. Anything the image is
  supposed to contain is checked at the end of its step and fails the build.

## 2. Packages and dnf

- **Never `--allowerasing` on swaps.** A mesa freeworld swap with it erased
  ~130 packages (the whole COSMIC desktop, the greeter, Firefox). Swap without
  it so a conflict fails the build. **[in Gladsheim]** (05-codecs.sh; the
  ffmpeg swap needs --allowerasing, so a guard fails the build if anything but
  `*-free` packages disappears)
- **Desktop guard:** `check-desktop.sh` after every risky step fails the build if
  a core desktop package disappeared. **[in Gladsheim]** (KDE list)
- Since Fedora 44 VA-API lives in `mesa-dri-drivers`; RPM Fusion's
  `mesa-va-drivers-freeworld` conflicts – make it best-effort. **[in Gladsheim]**
- `tuned-ppd` is in the base and serves the power-profiles D-Bus API;
  `power-profiles-daemon` conflicts with it. Keep `tuned-ppd`.
- **ROCm:** Fedora 45's `llama-cpp` pulls in 20 ROCm packages (4.8 GiB). Use
  upstream's Vulkan build (pinned + sha256) and fail the build if any ROCm
  package gets in. **[later]**
- `install_weak_deps=False` everywhere – but then explicitly install what a
  feature only *recommends* (see ISO: libblockdev plugins; neovim pulled Node.js
  via tree-sitter-cli with weak deps on). **[in Gladsheim]**
- **Third-party repos lag behind new Fedora releases** (TUXEDO, Docker): use the
  newest release ≤ ours that exists. **[in Gladsheim]** (TUXEDO)
- Docker CE creates its group in `%pre`, which never reaches `/etc/group` on an
  image system → `docker.socket` failed at boot. Ship a `sysusers.d` entry.
  **[later]**
- VS Code as RPM (Microsoft repo), not Flatpak: the Flatpak's terminal and
  extensions can't see host tools. Its desktop file is
  `com.microsoft.VSCode.desktop` now, not `code.desktop`. **[later]**
- Steam as native RPM (RPM Fusion nonfree) with 32-bit Mesa, GameMode,
  MangoHud – on all builds (decision 2026-12-07). **[later]**
- Dropped on purpose: ydotool (root service that can type into any window),
  Handy.

## 3. Kernel modules

- **TUXEDO drivers:** the RPM ships only DKMS source. Compile at image build
  time for the image's kernel (not `uname -r`), install `tuxedo-drivers` with
  `tsflags=noscripts`, check `tuxedo_keyboard` and `tuxedo_io` exist, remove the
  headers with `rpm -e --nodeps` (a plain `dnf remove` also removes the drivers),
  disable `dkms.service`, delete `/var/lib/dkms`. **[in Gladsheim]**
- **Never let the build pull a newer kernel.** dkms recommends
  `kernel-devel-matched`, which upgraded the image kernel and broke the build.
  Exclude `kernel*`, no weak deps, and install `kernel-devel(-matched)` for
  exactly the image kernel – from Koji once the repos have moved on.
  **[in Gladsheim]**
- **NVIDIA (ROG):** never install `akmod-nvidia` (its scriptlet builds as root,
  akmods refuses, dnf5 aborts). Extract the kmod source RPM and `rpmbuild` it for
  the image kernel; install it together with the driver so it satisfies
  `nvidia-kmod`. 32-bit NVIDIA libraries in the same transaction, fail if their
  version differs. Needs `rpm-build`. Secure Boot: MOK certificate for module
  signing. nouveau kept out of the initramfs. `prime-run` for the dGPU.
  **[later]** (ROG spin)

## 4. System integration

- **`/opt` is `/var/opt` on atomic systems** and `/var` isn't updated by image
  updates. Move RPM content to `/usr/lib/opt` and link it back with tmpfiles.
  **[in Gladsheim]**
- **SELinux:** files in `/usr/lib/opt` get `lib_t`, and systemd refuses to start
  services from them (`tccd`: `denied { entrypoint }`). `semanage fcontext -a -e
  /opt /usr/lib/opt`, and fail the build if `tccd` would still be `lib_t`.
  **[in Gladsheim]**
- TCC needs `xrandr`. **[in Gladsheim]** (app note, TUXEDO spins)
- **Display manager:** Fedora enables it at install time, not in the image.
  Systems arriving via `bootc switch` from another image booted to a text
  console. Enable it in the image and fail if `display-manager.service` isn't the
  right one. **[in Gladsheim]** – KDE on Fedora 44+ uses **Plasma Login
  Manager** (`plasma-login-manager`, `plasmalogin.service`), not SDDM; Kinoite 45
  has no SDDM at all (second Gladsheim build, 2026-12-08). Custom SDDM login
  themes no longer apply. **Gladsheim switched back to SDDM** with
  sddm-astronaut-theme (55-login.sh), on Wayland with KWin as the greeter's
  compositor, by Markus's choice for the look. **If login problems appear,
  suspect SDDM first** (rollback path: enable plasmalogin.service again).
- **Flatpaks:** Fedora's remote builds without H.264/H.265 (VLC: "Codec not
  supported"). Flathub unfiltered as system remote, reinstall Fedora-remote apps
  from Flathub, switch Fedora's remotes off, mask `flatpak-add-fedora-repos`.
  **[in Gladsheim]**
- **Automatic updates:** `AutomaticUpdatePolicy=stage` +
  `rpm-ostreed-automatic.timer` – download in the background, applied at the next
  reboot you choose. **[in Gladsheim]**
- **Users that arrive via `bootc switch` never get `/etc/skel`.** Seed user
  config at login, never overwriting. **[later]** (KDE shell defaults)
- **German keyboard:** `/etc/vconsole.conf` (`KEYMAP=de`, `XKBLAYOUT=de`) for
  console and disk prompt, X11 `00-keyboard.conf` for the login screen,
  `LANG=en_US.UTF-8`. Machines with their own setting keep it. **[in Gladsheim]**
- Nautilus previews need thumbnailers: `glycin-thumbnailer` (images), `papers`
  (PDF), video; the build checked one exists for PNG, PDF, MP4. **[in Gladsheim]**
  (15-files.sh: glycin-thumbnailer, papers-thumbnailer, ffmpegthumbnailer;
  Dolphin's KIO thumbnailers don't work for Nautilus)
- **Nautilus on Plasma** (Gladsheim, 2026-12-10): Dolphin removed (guarded –
  only `dolphin*` may disappear), Nautilus default for `inode/directory` in
  `/etc/xdg/kde-mimeapps.list` + `mimeapps.list`; it provides
  `org.freedesktop.FileManager1`, so "show in folder" from other apps lands
  there. KDE's file dialogs are KIO's own, not Dolphin – unaffected. Mounts made
  in Nautilus (gvfs) aren't visible in KDE dialogs (KIO) and vice versa; the
  trash is shared. One indexer only: LocalSearch on (started with
  `plasma-workspace.target`), Baloo off via `/etc/xdg/baloofilerc` – Baloo
  can't be removed, Plasma links against it. **[to verify in the VM]**
- Firewall: firewalld (not ufw); port 22 closed by default. **[later]**

## 5. Branding and trademarks

- Fedora's trademark guidelines: a derived system uses `generic-logos` instead
  of `fedora-logos` and may say "based on Fedora", not present itself as Fedora.
  `dnf swap fedora-logos generic-logos`, then run the desktop guard.
  **[in Gladsheim]**
- `os-release`: change `PRETTY_NAME`, `VERSION`, `VARIANT`, URLs; **keep
  `NAME` and `ID=fedora`** (dnf, bootc and repos rely on them). The build fails if
  the base's name is still there. **[in Gladsheim]** (`LOGO=gladsheim-logo`,
  the Yggdrasil logo from the themes repo, `branding/`)
- Credit upstream projects and ship their licences (`/usr/share/licenses`,
  a CREDITS file), say the project isn't endorsed by them. **[later]**

## 5b. The Gladsheim look (new, 2026-12-08)

- Three repos: `themes` (colours as data + generated files per desktop),
  `Gladsheim-KDE-shell` (how KDE applies them, layouts, switches), `Gladsheim`
  (pins both by commit in `versions.env`, installs them in `40-look.sh`).
- New users get the default colours before any script runs: the default
  scheme's colours are written into `/etc/xdg/kdeglobals`; window buttons and
  4 workspaces via `/etc/xdg/kwinrc`; Konsole profile via `/etc/xdg/konsolerc`.
- Panels can only be laid out inside a running Plasma session
  (`PlasmaShell.evaluateScript`), so `gladsheim-first-look` (autostart, once
  per user) applies the layout – also for users arriving via `bootc switch`.
- GTK colours go into a marked block at the end of `~/.config/gtk-*/gtk.css`
  (CSS `@import` lines must stay on top; later definitions win over KDE's own
  imported `colors.css`). **[to verify in the VM]**

## 6. Boot look (GRUB and splash)

- `/boot` isn't part of the image: a boot-time service (`valhalla-grub-sync`)
  writes the GRUB theme + `custom.cfg`, remounting `/boot` rw only when
  something changed, leaving a foreign `custom.cfg` alone. **[in Gladsheim]**
  (`gladsheim-grub-sync`; also takes over a Valhalla system's `custom.cfg` and
  removes `/boot/grub2/valhalla`)
- **Fedora's signed GRUB can't read PNG**, and one unreadable image makes GRUB
  drop the whole theme. Use baseline JPEGs; the build fails on PNG or
  progressive JPEG. **[in Gladsheim]**
- **With Secure Boot on, signed GRUB refuses unsigned font files.** Load fonts →
  normal theme; refused → a fallback theme laid out for GRUB's built-in 8×16 font
  at 800×600 (ASCII key hints). Tested with shim 16.1-7, grubx64.efi 2.12-83, OVMF
  Secure Boot on and off. **[in Gladsheim]**
- GRUB menu timeout: 7 s in Valhalla; **5 s in Gladsheim** (Markus,
  2026-12-08). Logo: the Yggdrasil ring – Markus keeps it as the boot logo
  (themes repo `branding/gladsheim-logo-yggdrasil.svg`). **[in Gladsheim]**
- **Black box after Enter:** while GRUB loads kernel + initramfs it shows its
  gfxterm terminal window; a theme without `terminal-*` settings draws it as a
  black box over the menu (5–10 s in a VM). Fix: terminal window full screen,
  border 0, `terminal-box` = a JPEG in the background colour, plus
  `background_color` in custom.cfg (2026-12-13). **[in Gladsheim]**
- Plymouth splash with own logo: rebuild the initramfs with the base image's own
  dracut arguments. **[in Gladsheim]**

## 7. Live ISO and installer

- **Titanoboa needs a live variant** ("container-native ISO contract"): live-boot
  packages, a live initramfs, `/usr/lib/bootc-image-builder/iso.yaml`, Anaconda.
  Built in `Containerfile.live` `FROM` the published image, only inside the ISO
  workflow, never pushed – the image the laptop runs stays untouched. **[later]**
- **UEFI files:** bootc images never write `/boot`, and Fedora keeps the EFI
  binaries under `/usr` (path varies per release). Unpack `shim-x64`,
  `grub2-efi-x64`, `grub2-efi-x64-cdboot` fully, find `shimx64/grubx64/mmx64/
  gcdx64.efi` by name, lay out `EFI/BOOT` + `EFI/fedora` in `/boot/efi/EFI`.
  **[later]**
- **Anaconda showed no disks:** blivet only recommends its libblockdev plugins;
  with weak deps off install them explicitly. **[later]**
- The installer installs the **container image from ghcr.io** (needs internet),
  not a copy of the live system – Gladsheim's ISO installs the **`:stable`**
  channel (release channels, 2026-12-11), never `:dev`/`:latest`. Afterwards
  turn on signature checks:
  `sudo bootc switch ghcr.io/markus-peter/<image>:stable` (from another image;
  once on Gladsheim: `gladsheim-channel stable`, which adds
  `--enforce-container-sigpolicy`).
- The live session must not update itself in the background.
- ISO testing in a VM needs **UEFI firmware** (OVMF).
- Pull the image into root's Podman storage before Titanoboa runs.
- ISO as a 35-day Actions artifact, built monthly + on demand. **[later]**
- **[open] Install aborted near the end (ROG ISO in a VM, 2026-12-07):** the live
  ISO's `/mnt` is a symlink, which breaks `systemd-tmpfiles` (exit code 73).
  Planned fix: a real `/mnt` directory in `iso_files/build-live.sh` – needed in
  every ISO (COSMIC, Minimal, ROG). Never applied in any repo. Full notes in the
  Claude project doc `iso-build-notes.md` (Hyprland project).
- **[open] Installer password:** minimum new-user password length 3 – this is an
  installer (Anaconda) setting, not an image setting.
- **[open] ISO branding:** no Fedora logo/wordmark in installer, boot menu and
  splash; Fedora attribution per the trademark guidelines.
- **First user on first boot (Markus, 2026-12-10 – keep for the ISO):** the
  installed system needs a way to create the first user at first boot.
  Fedora 45 KDE ships **plasma-setup**, KDE's own first-run assistant for a
  machine without a user (it runs through SDDM autologin as user
  `plasma-setup`). Look at it for the Gladsheim ISO, as an alternative to
  Anaconda's user page – Gladsheim currently switches its autologin off
  (docs/next-build.md), so the ISO build must turn it back on only for the
  first boot. **[later]** (ISO)
- For a live session that should open the installer: autologin into the live
  user + an "Install" menu entry that is gone after installing (Hyprland plan).
- ROG ISO: extra boot entries to test sleep variants.

### Avola's installer ISO (first green run 2026-12-24, `.github/workflows/iso.yml`, `iso/`)

- **How:** the channel's build (cosign-checked) is pulled into the live system's own container storage
  (`localhost/avola-install`); Anaconda installs it with `ostreecontainer --transport=containers-storage`
  (offline; the test has no internet). Unpacked there, its files are the same as the live system's and squashfs
  keeps them once. Until 2026-12-25 it was a packed OCI folder (`--transport=oci`, 5.3 GB on top; ISO 10.5 GB); a `%post --nochroot` sets the
  origin to `ostree-image-signed:docker://ghcr.io/markus-peter/<image>:<channel>`. Titanoboa
  (pinned commit) makes the ISO from `iso/Containerfile.live`. TUXEDO-DX: **9.8 GB** (16 GB stick;
  too big for a GitHub release).
- **Live login:** livesys-scripts left SDDM's greeter on its built-in default compositor (weston,
  not installed) → greeter crash loop, no autologin. Fix: `avola-live-login.service` writes
  `/etc/sddm.conf` after livesys (autologin + `kwin_wayland` greeter).
- **udev never settled** in the VM: udftools' `80-pktsetup.rules` ran `pktsetup` on the virtual CD
  drive again and again, and Anaconda waited 5 min at every `udevadm settle`. Off in the live
  system. **[open]** check whether it loops on installed machines with a real DVD drive.
- **Unattended Anaconda (VM test):** Fedora 45 reads `--kickstart` only *without* `--liveinst`, and
  `--liveinst` needs the user's session bus (screensaver inhibit). Only one Anaconda may run
  (`/run/user/0/anaconda.pid`), and in the live session it is `/sbin/anaconda` – close the
  auto-started one first.
- Fedora 45 KDE's live installer is Anaconda's **web UI** (in Firefox).
- The installed system's guest agent is SELinux-confined: `bootc status`/`systemctl` via
  guest-exec answer "Access denied" – check the origin offline on the disk (qemu-nbd) instead.
- The live system has no SELinux labels (processes as `kernel_t`); harmless with `enforcing=0`.

- **Markus's first hand install (VM, 2026-12-24, encrypted disk) worked.** What it showed:
  - *"The key request didn't work"* although it had: mokutil stores the request (`MokNew`) readable for
    root only, so `mokutil --list-new` as the live user always says "none". Check as root. The VM test
    ran it as root and so never saw it → it now runs as `liveuser`.
  - *"null src bitmap in grub_video_bitmap_create_scaled … Press any key"*: a GRUB theme without
    `desktop-image` makes GRUB scale a picture that isn't there. Reproduced with grub-mkrescue + QEMU;
    a flat 8×8 JPEG as `desktop-image` fixes it.
  - Login pictures never loaded: SDDM's `userModel` icon is a `file://` address already.
  - KDE's Welcome Center covered PTLA and said "Welcome to Fedora!" → its kded module is off
    (`/etc/xdg/kded5rc` – kded6 still reads that name; `kded6rc` does nothing, found by the ISO test 2026-12-25), Fedora's intro text replaced (`build_files/kde-welcome.sh`).
  - Instead, "Welcome to Avola" in the app menu: KDE's Welcome Center with only our pages (`plasma-welcome
    --pages …`, from the shell repo's `share/welcome/`). The build opens it offscreen and fails if a page doesn't load.

### PLUG in the image (2026-12-25)

- `linuxapps` stage → `build_files/plug.sh` (Rust engine; crates pinned with checksums in `Cargo.lock`) into its own
  folder; `48-plug.sh` checks it there, then copies. Any failed check = the image comes without PLUG and says so.
- **Off by default**, never enabled by the build. **Polkit exception for PLUG only** (Markus 2026-12-24, Linux-Apps
  CLAUDE.md): `cut`, `plug`, `status` = yes for the active session, `allow` = auth_admin. The build accepts exactly that.
- `40-look.sh` deletes the shell's files, so it keeps PLUG's tour page in `/tmp/plug-page` for `48-plug.sh`.

## 8. Shell-script gotchas

- `set -o pipefail` + `cmd | grep -q` / `| head` → SIGPIPE, exit 141. Write to a
  file, then grep.
- `test a && test b` doesn't stop `set -e` when `a` fails – one test per line.
- `find dir -name 'x-*'` also matches `dir` itself – use exact paths.
- `cp -n` fails on newer coreutils – use `cp --update=none`.
- `((n++))` returns failure when `n` was 0 – use `n=$((n + 1))`.
- SDDM's greeter logs to journald unless stderr is a terminal – run load tests
  in a pty.
- sddm-astronaut: the user icon inside the name field is tinted to one colour
  and tiny – a logo there is invisible. The theme's `PartialBlur` blurs the
  middle of the backdrop, so anything drawn there (a watermark) disappears.
  Gladsheim puts the logo as its own Image above the name field (patched
  LoginForm.qml, checked in 55-login.sh) and turns the blur off (VM test,
  2026-12-08).
- An SVG drawn with `currentColor` renders black in Qt's Image – write a
  copy with a real colour.
- Kröhnkite (KWin tiling script) ships as TypeScript; the global `tsc` of the
  day may not compile it (TypeScript 7 dropped `outFile`). Build it with the
  exact TypeScript from its package-lock.json (`npm ci`) in a separate
  Containerfile stage, so Node never lands in the image (2026-12-08).
- Plasma desktop widgets: a command started from a widget runs inside
  plasmashell's service, so a `systemctl --user restart plasma-plasmashell`
  in that command ends the command too – start such commands with
  `systemd-run --user` (Gladsheim Center layout switch, VM 2026-12-08).
- The lock screen is Plasma's (kscreenlocker), not SDDM: its backdrop is set
  in `/etc/xdg/kscreenlockerrc`, the user picture is `~/.face.icon` (or
  AccountsService).
- Hyprland refuses to start as root – run its checks as an unprivileged user.

## 9. Desktop-specific (for reference)

**COSMIC:** themes generated with COSMIC's own theme code (themegen) at the
libcosmic revision of the release; Constellations = theme bundles; GNOME apps
follow COSMIC colours by default; Qt apps via qt6ct; animated Bibata cursors are
symlinked folders – follow them or the busy frames are missing; keep
`tuned-ppd` (cosmic-settings needs it).

**Omarchy/Hyprland:** Arch vs Fedora names are *the* typical bug (desktop files,
commands, `uwsm-app` missing from the COPR uwsm); Quickshell and the titlebar
plugin must be built against the image's exact Qt/Hyprland; patches to upstream
files must match exactly once or the build fails; a live health check
(`valhalla-doctor`, also run as build audit) paid off; Omarchy's first-run
failed on Arch-only units (OWE) and repeated its welcome at every login; without
the screensaver binary the desktop froze at idle.

**Ideas worth carrying over to Gladsheim:** a `gladsheim-doctor` (live check +
build audit), a `CLAUDE.md` for Claude Code running inside the system, a
`docs/test.md` per release candidate.

## Licences – what a public image may contain (decisions 2026-12-09)

Shared with Starhaven (project "Linux immutable", doc
`claude/icon-licences-and-rules.md`). Not legal advice; check with a lawyer
before publishing.

- **Nothing whose licence forbids redistribution goes into the image.**
  Claude Desktop (Anthropic, proprietary – also as the community repackaging)
  and Microsoft's VS Code are **menu installs**: the image only ships a
  "click to install" entry, `gladsheim-app` downloads the app from its
  publisher into the user's home on request and updates it daily. App notes:
  `source: menu`. 60-system.sh fails the build if such a package is in the
  image. Same for Google Chrome and similar, should they ever come up.
- **Codecs:** full ffmpeg/GStreamer (H.264/H.265 are patent-encumbered) stay in
  the image – common practice in uBlue images, accepted. **libdvdcss stays
  out** (circumvents DVD copy protection, RPM Fusion's "tainted" repo).
- **Icons:** Avola never ships or shows recoloured logos; users may tint their own
  icons locally (PTLA's "App icons", Markus 2026-12-20 – replaces "never recolour
  brand logos"). So the image, the themes and every preview carry a brand's logo
  (Firefox, Steam, VS Code, Signal …) as it is – original icon or none – and never
  reshape it; the tinted copies exist only in the user's home folder, made on the
  user's own choice. Own drawings only for generic functions. Track source and
  licence per icon.
- The dock/menu entry name stays the same before and after a menu install
  (`gladsheim-<app>.desktop`; the user's copy overrides the image's), so a
  pinned dock icon installs first and launches afterwards.
- **Firefox ignores KDE's colours** (own theme, only dark/light). The palette
  goes into `chrome/userChrome.css` + `userContent.css` per profile (marked
  block, written by gladsheim-theme; a user path unit catches new profiles);
  Firefox reads them only with `toolkit.legacyUserProfileCustomizations.stylesheets`,
  set as a default in `/etc/firefox/policies/policies.json`. Colours via CSS
  variables only – no layout changes, logo untouched. Same file sets Firefox
  Home instead of Fedora's start page (2026-12-10). **[to verify in the VM]**
- **Clipboard and X11 apps on KDE:** KWin passes the clipboard to XWayland
  apps only while one of them has focus (intentional, KDE bug 470175 / 489103);
  GNOME passes it always. So background clipboard monitors in X11 apps
  (JDownloader) work on GNOME but not on KDE. Gladsheim's fix:
  `gladsheim-clip-to-jdownloader` (KDE shell) listens to Klipper over D-Bus and
  sends copied links to JDownloader's Click'n'Load port 9666 (2026-12-11).
  **[to verify in the VM]**
- **Boot test in CI** (`.github/workflows/boot-test.yml`, by hand): Gladsheim
  has no SSH server running, so bcvk's `run-ssh` times out although the VM
  boots. Instead a throw-away copy of the image gets a report service (timer,
  3 min after boot) that writes into the journal and powers off;
  `bcvk ephemeral run --log-dir=journal,…` brings the journal out. Use the
  ubuntu-26.04 runner (the bootc setup action installs 26.04 packages; on
  24.04 base-files failed). First result (2026-12-11): graphical.target after
  ~43 s in the slow CI VM; `bootloader-update.service` fails there only (no
  real disk); tuned + tuned-ppd ~22 s on the critical chain in VMs; ldconfig
  5 s on the first boot after an update.
- The F45 wallpaper has `images` and `images_dark`: Plasma shows the dark
  picture with a dark colour scheme and the light one with a light scheme – the
  desktop background changes with the theme's dark/light mode.

## Release channels and versions (2026-12-11, same as Starhaven)

- CI pushes each green build only to **`dev`**, plus permanent tags: the
  version `45.YYYYMMDD` (`.1`, `.2` … for more builds that day) and the commit
  SHA. `testing`, `stable` (and `latest`, which follows stable from the first
  promotion on) are set only by **`promote.yml`**: retagging by digest with
  `skopeo copy`, `cosign verify` afterwards – nothing is rebuilt or re-signed.
  `stable` only from a digest that was `testing` (permanent tag
  `tested-<12 hex>`).
- Machines follow the tag they booted from (bootc + staged automatic updates);
  `gladsheim-channel dev|testing|stable` switches (staged, next reboot).
- os-release: `VERSION="45.YYYYMMDD alpha"`, `IMAGE_VERSION`, PRETTY_NAME with
  the date version; **`ID=fedora` and `VERSION_ID=45` stay** (dnf, repos).
  Milestone word in VERSION until 1.0 (now alpha). OCI label
  `org.opencontainers.image.version`.
- Later: a clean-up rule for old builds that only ever were `dev`.

## GPU memory for local AI (2026-12-11)

- `ttm.pages_limit` (4 KiB pages) raises how much RAM an integrated AMD GPU may
  borrow; kernel default is half the RAM. Gladsheim's initramfs carries the GPU
  driver (Plymouth), so ttm reads its options before the real /etc exists – the
  value is a **local kernel argument** (rpm-ostree kargs), not /etc/modprobe.d
  as in Starhaven (which keeps ttm out of its initramfs). The build decides
  with `lsinitrd` and records it. Details: apps/GPU Memory for AI.md.


## dx spin, Homebrew, multi-spin signing (2026-12-12)

- **Second spin `gladsheim-tuxedo-dx`** (edition dx). `standard` skipped for
  now; mini will be dropped once dx is mature (Markus). dx content follows the
  app policy for all builds (same as Starhaven's dx). Package names checked
  against Fedora 45 first (mdapi.fedoraproject.org/f45/pkg/<name>) – Tailscale
  is in Fedora itself, no extra repo; Steam from RPM Fusion nonfree.
- App notes with `source: rpm` may list several packages in `id: [a, b, c]`
  (one note per group, e.g. "Virtual Machines").
- **Signing with several spins:** each image used to trust only signed versions
  of itself, so a switch to *another* spin fell to the default rule and was not
  checked. Now every image has a `sigstoreSigned` rule for every spin in
  `spins/` (one key file `/etc/pki/containers/gladsheim.pub`, one
  `registries.d/gladsheim.yaml`). Not one rule for all of
  `ghcr.io/markus-peter`: Starhaven is there with its own key.
- **Groups on image systems:** `/etc/group` is the machine's copy; a group a
  newer image brings (libvirt) may only be in `/usr/lib/group`, where usermod
  can't add members. `gladsheim-groups.service` copies the line (same GID) and
  adds wheel users at boot (as Bluefin's dx-group / Starhaven's groups service).
- **/var content of packages** (libvirt, swtpm) is only laid down at the first
  install, not on machines that switch to the image later. `68-services.sh`
  writes a tmpfiles.d file from the image's folders so they are recreated.
- **Homebrew** is not in the image: `gladsheim-brew setup` (or typing `brew`)
  clones a pinned release (tag + commit, checked in the build against GitHub)
  into `/home/linuxbrew/.linuxbrew`; `brew update` takes it on from there. Its
  bin goes *after* the system's on the PATH (profile.d), so brew's python/curl
  never shadow the image's. Homebrew refuses to run as root. Updated by
  gladsheim-app's daily timer.
- ghcr.io may make a brand-new image private on its first push; then
  `bootc switch` fails with an authorisation error until it is set to public
  (GitHub → Packages → the image → Package settings).
- First dx build (run 49017802131, 45.20261212) green on the first try, both
  spins in parallel. Boot test of dx: tailscaled active, virtqemud.socket
  active, gladsheim-groups ran, libvirt group present, no tmpfiles errors for
  the libvirt folders, GPU-memory default correctly did nothing in the VM. Only
  the known CI-VM failures (bootloader-update, Flathub disk space, mcelog).

## Plasma start-up splash and logout countdown (2026-12-13)

- The KDE logo after login is Plasma's splash (KSplash, Breeze look). Removing
  or replacing it is allowed (KDE's trademark rules only limit using their
  logo). Gladsheim's own splash is a splash-only Look-and-Feel package in the
  KDE-shell repo (`org.gladsheim.splash`), set for all users in
  `/etc/xdg/ksplashrc`; a user's own choice in `~/.config/ksplashrc` wins.
- The 30 s countdown of the log out / restart / shut down screen is hard-coded
  (`property real timeout: 30` in `Logout.qml` – in Plasma 5/early 6 under each
  Look-and-Feel package's `contents/logout/`, in current Plasma 6 under
  `/usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout/`; the first
  try only searched look-and-feel and failed the build); there is no setting, only "turn the
  confirmation off". 40-look.sh patches it to 5 s in every package and fails
  the build if a 30 is left – an image build re-applies it after Plasma
  updates (on normal distributions such edits are lost with each update).
- **Slow shutdown with an app open:** Plasma 6 asks every window to close and,
  if one doesn't (a browser, a terminal …), waits and then shows a "blocking
  logout" notification; after 2 minutes it goes on anyway. Intentional in KDE,
  not configurable. Gladsheim's answer (Markus, 2026-12-14): `gladsheim-power`
  (KDE shell) hands shut down / restart / log out straight to systemd – apps
  still get SIGTERM, only "save changes?" questions are skipped – and the
  Center card has power buttons for it (click to arm, click again).

## Runes theme in the image (build 45.20261215, 2026-12-15)

- **The Runes theme parts are built in their own Containerfile stage** (`runes`,
  `build_files/runes.sh`): the KDE-Themery generators of the themes repo run there
  with Fedora's `python3-pyside6`, `python3-numpy`, `python3-scipy`,
  `python3-opencv`, `python3-pillow`, `python3-cairocffi`, `ffmpeg-free`,
  `librsvg2-tools`, `rsms-inter-fonts` (all resolved on F45 first try) and
  `QT_QPA_PLATFORM=offscreen`. Only the output (~85 MB) and `pack.json` reach the
  image. The stage fails if any id in pack.json wasn't built. Icons are left out
  until their source (the original app icons) is somewhere a build can fetch it.
- **Kvantum:** Fedora's `kvantum` package carries the Qt 6 style plugin
  (`/usr/lib64/qt6/plugins/styles/libkvantum.so`).
- **Runes boot menus** need GRUB's Unifont: `/usr/share/grub/unicode.pf2`
  ("Unifont Regular 16"), copied next to the theme by gladsheim-grub-sync. They are
  laid out for 1920×1080 → custom.cfg sets `gfxmode=1920x1080,auto`. The
  background switch copies two files (picture + terminal box); background_color is
  the picture's mean colour (`magick … -scale 1x1! %[hex:…]`). With Secure Boot the
  unsigned font is refused and GRUB's own font is used. **[to verify in the VM]**
- **SDDM:** all three Runes login themes pass the greeter's test mode in the build;
  the old astronaut-based theme stays installed as a fallback.
- **Plymouth script themes** need `plymouth-plugin-script`; the initramfs check
  looks for the theme's `.script` and `script.so`.
- First build with Runes green on the first try (both spins; dx 32 min, mini
  16 min). Boot test: graphical.target after ~48 s in the CI VM, SDDM greeter up,
  only the known CI-VM failures (bootloader-update, Flathub disk space, mcelog).
- **Build 2 (45.20261215.1, 2026-12-15): Gladsheim Settings.** The panel's system
  looks run `pkexec /usr/libexec/gladsheim-system-look` (polkit's default for pkexec
  asks the admin password every time; the helper accepts only the three keys and
  their values). KDE's Picture of the Day wallpaper (`org.kde.potd`, Bing
  background) is already in the Kinoite base. Green on the first try; boot test:
  graphical.target ~51 s in the CI VM, SDDM up, only the known CI-VM failures.
- Testing Plasma QML without Plasma: load the files with PySide6 and stub modules
  (a qmldir `org.kde.plasma.components` that re-exports `QtQuick.Controls`, small
  Kirigami `Units`/`Theme` singletons) – catches binding and id errors before a build.

## Own apps from Linux-Apps (2026-12-15, build 45.20261215.3)

- A compiled app (Bootc Image Switcher, Qt 6 C++/QML) is built in its own Containerfile stage
  (`linuxapps`: fedora:45 + cmake, gcc-c++, qt6-qtbase-devel, qt6-qtdeclarative-devel), installed
  with `DESTDIR` into `/out/root` and copied by a step – compiler and headers never reach the image.
  Runtime needs only Qt 6 QML, which Kinoite already has. Stage adds ~3 min, runs alongside the others.
- Removing the Runes stage, Kvantum and the Plymouth script plugin: boot in the CI VM went from
  ~48–51 s to ~35 s (graphical.target 30 s in userspace).

## Downloaded themes: boot menu and login (2026-12-16)

- Signed theme files are checked with `ssh-keygen -Y verify` (namespace `gladsheim-theme`,
  identity `themes@gladsheim`); the public key is `/usr/share/gladsheim/keys/allowed_signers`.
  40-look.sh proves a signature from another key is refused.
- Boot menu and login of a downloaded theme go through `pkexec gladsheim-theme-system` (shell
  repo): it re-checks the signed FILE as root, never the unpacked copy in the home folder.
- GRUB Unifont left with Runes – the downloaded-theme path in gladsheim-grub-sync needs only the
  image's `menu.pf2`/`small.pf2`. 65-boot.sh renders a test theme from
  /var/lib/gladsheim/themes and checks a boot-theme outside it is ignored.
- SDDM reads `/etc/sddm.conf` last: its `Current=` wins over conf.d – the helper puts it aside.
  Login themes live in /var/lib/gladsheim/sddm-themes, labelled like /usr/share/sddm/themes
  (`semanage fcontext -e`, 55-login.sh) so the greeter may read them.

## Container policy test in the VM (2026-12-17)

- Boot test (`boot-test.yml`) now reports the policy and real pulls. On
  45.20261216.3: default `reject`, nine transports open, rules for both spins;
  root `podman pull` (quay.io, docker.io) and `podman run` OK, `distrobox
  create/enter` OK (Alpine toolbox), bootc's `--enforce` check passes.
- Rootless podman failed in that VM: `newuidmap: write to uid_map failed` and
  "Failed to check for setuid on /usr/bin/newuidmap" – the file capabilities
  are missing in bcvk's ephemeral VM (Starhaven saw the same). Not the policy:
  it fails before anything is pulled. Fix if wanted: make newuidmap/newgidmap
  setuid as well (Starhaven does); check on a real install first.
  Only that VM: on Markus's TUXEDO `podman unshare true` works (27 Dec 2026) – nothing to fix.

## Rename to Avola OS (2026-12-18)

- Repos renamed on GitHub (Settings → Repository name): `Gladsheim` →
  `Avola-OS-KDE`, `Gladsheim-KDE-shell` → `Avola-OS-KDE-Shell`, `themes` →
  `Avola-OS-Themes`. GitHub forwards the old addresses (git, API, web), keeps
  branches, secrets and Actions. Never create a repo under an old name – that
  breaks the forward. Starhaven still uses the old themes address until its own
  rename.
- **Image rename with a bridge build:** the last `gladsheim-tuxedo-*` build
  (45.20261218.1) already carried `sigstoreSigned` rules for the new names
  (same key), so the one-time `bootc switch --enforce-container-sigpolicy …
  avola-os-kde-tuxedo-dx:dev` is signature-checked. The new images keep rules for
  the old names too (switching back). New ghcr.io packages start private: set
  them to public after the first push.
- **os-release:** `NAME="Avola OS"`, `ID=avola`, `ID_LIKE=fedora`,
  `VARIANT="Gladsheim (KDE)"`, `VARIANT_ID=gladsheim`; **`VERSION_ID=45` stays**
  – dnf takes `$releasever` from `fedora-release`, the repos and toolbox need the
  Fedora version. toolbox picks its container from `ID`, so the image ships
  `/etc/containers/toolbox.conf` (`distro = "fedora"`, `release = "45"`, toolbox's
  own setting). The build checks all of it; the boot test creates a toolbox and
  runs dnf in it.
- **Versions:** tags stay `45.YYYYMMDD(.N)` (promote, the switcher and the build
  counter rely on them); boot menu / About show the same date as
  "26.12.18(.N) alpha" (`PRETTY_NAME`); `IMAGE_VERSION` and `IMAGE_NAME` in
  os-release keep the machine names.
- OCI labels for the ghcr.io page: title, description, source/url/documentation,
  vendor, plus `org.avola.base=fedora` and `org.avola.edition=gladsheim` (the
  switcher's "same base" filter; the `org.gladsheim.base` it once planned was
  never built).

## Avola OS start-up look in the image (2026-12-19)

From the themes repo's `dist/avola/` (pinned `b0c444c`), placed by 40-look.sh: logo set
(`/usr/share/avola/logo/`), app icon `avola-os` (hicolor PNGs – the shell's launcher uses it only if
they exist, os-release `LOGO=avola-os` for About/fastfetch), boot menu
(`/usr/share/grub/themes/avola/`), boot splash, login, four wallpapers and the shell's wallpaper
order file `/usr/share/gladsheim/image-wallpapers` (copied as is, every id checked).

- **Boot menu:** `gladsheim-grub-sync` order is: downloaded theme → Avola (image) → Runes →
  classic "X". Fonts "Adwaita Sans Regular 30 / Bold 30 / Regular 20" are made in 65-boot.sh with
  `grub2-mkfont -n <name>` (the name check reads the .pf2 header). Adwaita Sans ships as one
  variable font: grub2-mkfont only sees its default weight, so the Bold is a real wght=700 instance
  cut with fontTools (`fontTools.varLib.instancer`), fallback `grub2-mkfont -b`.
- **Secure Boot:** signed GRUB refuses unsigned .pf2 files, so the designed fonts never load there.
  grub-sync writes `theme-sb.txt`: the same layout without font names, 28 px rows, at 1024x768 –
  GRUB's built-in 8x16 font. Markus's VM uses Secure Boot, so it shows this one.
- **Boot splash:** `avola` is a Plymouth *script* theme – needs `plymouth-plugin-script`
  (`script.so` in the initramfs is checked).
- **Login:** `[Theme] Current=avola`; the greeter load test runs for avola and Breeze (Breeze
  stays as SDDM's fallback). It uses the font family "Adwaita Sans".
- **Default wallpaper:** Plasma takes a new user's wallpaper from the global theme's
  `contents/defaults` `[Wallpaper] Image=`; 40-look.sh sets `avola-arches` in every installed
  global theme's defaults (KDE's own setting). Existing users keep theirs. To confirm in the VM
  with a new user.
- `cmd | grep -q` under `set -o pipefail` can fail with exit 141: grep stops at the first match,
  the writer gets SIGPIPE. Happened with `fc-list | grep -q 'Adwaita Sans'` (fc-list writes a lot).
  Write to a file first, or use `grep >/dev/null` without -q.
- `grub2-mkfont -n` sets only the **family**: the .pf2 is named "<family> <style> <size>", the
  style taken from the font's Bold/Italic flags. `-n "Adwaita Sans Regular 30"` gave
  "Adwaita Sans Regular 30 Regular 30". Use `-n "Adwaita Sans"`; for the Bold, the fontTools
  instance sets OS/2 fsSelection bit 5 + head.macStyle bit 0 so GRUB calls it "Bold".

## "Change everything to Avola" (2026-12-19)

Gladsheim is no longer a name anywhere: commands/units `avola-*`, `/usr/share/avola`,
`/var/lib/avola`, `/etc/avola`, `/boot/grub2/avola`, os-release `VARIANT_ID=kde`
("Avola OS KDE 26.12.19 alpha"), key `avola.pub`, allowed_signers `themes@avola` with the
namespaces `avola-theme,gladsheim-theme`. How the rename stays safe on machines that exist:
- **Units:** renamed outright. The image's old enable links in /etc vanish with the /etc merge
  (unchanged files follow the new image); user units enabled in a home are renamed by the shell's
  one-time migration.
- **Commands:** `gladsheim-*` stand-ins log (`logger -t avola-old-name`) and exec the new one.
- **Machine folders:** `avola-migrate.service` (DefaultDependencies=no, before sysinit, grub-sync,
  flathub, gpu-memory and the login screen) moves /var/lib/gladsheim and /etc/gladsheim, renames
  the gpu-memory modprobe file and the downloaded-login SDDM conf, rewrites ThemeDir/boot-theme
  paths, runs restorecon (the SELinux rule for the login themes is now on /var/lib/avola) and
  leaves the old folders as links. Existing files under the new name win (`cp --update=none` –
  not `-n`, whose exit status changed between coreutils versions). 60-system.sh tests it against
  a scratch root (`AVOLA_MIGRATE_ROOT`).
- **Boot menu:** grub-sync writes /boot/grub2/avola, takes over a custom.cfg with the Gladsheim or
  Valhalla mark and removes their folders; it reads the old settings folders if the new ones
  aren't there yet.
- **Menu entries:** `avola-<app>.desktop` (the shell's dock already looks for
  avola-claude-desktop.desktop); hidden `gladsheim-<app>.desktop` copies keep old dock pins working.

## Proton VPN in the image (2026-12-19)
- Proton's own Fedora repository: key fetched from `repo.protonvpn.com/fedora-45-stable/public_key.asc`,
  fingerprint pinned (`D3AA11B3…EB3EE0B0`, Fedora 45 only – a new Fedora release needs its own), then
  `rpm -K` of the repository's release package against it.
- `gpg` needs a home: `/root` doesn't exist during the build → `GNUPGHOME=$(mktemp -d)`.
- `proton-vpn-daemon`'s `%posttrans` starts its service (`me.proton.vpn.split_tunneling.service`) –
  impossible in a container build; dnf5 then fails the whole transaction. Install Proton's packages
  in their own transaction with `tsflags=noscripts` (file triggers still run), print the scripts to
  the log, and `systemctl enable` the service ourselves (10-packages.sh).

## Home installs: checking publishers' downloads without root (Avola, Dec 2026)
- **Sublime Text's rpm** is signed with an old SHA-1 key that current rpm refuses to import ("Hash algorithm SHA1 not
  available"), and installing the rpm fails with "does not verify: no digest". Use the tarball + its `.asc` instead,
  checked with `gpgv` against Sublime HQ's key – fetched once by the build, fingerprint pinned.
- **OpenAI's ChatGPT rpm** carries its repository key in its own install script (base64 → /etc/pki/rpm-gpg); rpm-ostree
  can't even parse that file (unarmored). Without root: pin the fingerprint, take the key out of the script text,
  `gpgv` the repository's `repomd.xml.asc`, then follow the checksums repomd → primary → rpm. When searching an install
  script for a base64 block, a heredoc marker like `KEY` is base64-shaped too – drop end lines until it decodes.
- `gpg ... | awk '{…; exit}'` under `set -o pipefail` kills the script silently (SIGPIPE, like `grep -q`): let awk read
  everything, and add `|| var=""`.
- **Fedora 45 package names differ from Bluefin's list** (Avola build 20 Dec): `iotop` is `iotop-c`; `p7zip` and
  `p7zip-plugins` are provided by `7zip-standalone`. dnf installs the provider, but `rpm -q <old name>` fails – so app
  notes must use the real package names (10-packages.sh checks them with `rpm -q`).
- **Plasma 6 widgets with C++ code** (Quick launch, and others from kdeplasma-addons) are plugin files
  `/usr/lib64/qt6/plugins/plasma/applets/<id>.so`, not folders under `/usr/share/plasma/plasmoids/` – check both
  (build 21 Dec stopped on a check that looked only in the folder).
- `ls a b | grep .` under `set -o pipefail` fails when one of the paths is missing (ls exits 2) even though grep found
  the other – the Quick launch check failed that way on 21 Dec. Test files with `[[ -f ]]` / `[[ -d ]]`.

## Offline dictation – Voxtype (2026-12-22)

- **Voxtype's rpm is 473 MB** (every CPU/GPU variant, CUDA included). The image takes the official release
  binaries instead, pinned by SHA-256 (`versions.env`): the AVX2 program (30 MB) plus the two Parakeet GGUF
  workers (CPU 4 MB, Vulkan 32 MB). The program picks its worker from `VOXTYPE_GGUF_WORKER`, so one program
  serves both; `/usr/bin/voxtype` sets it from the render node's driver (amdgpu/i915/xe/nvidia/nouveau →
  Vulkan). The Vulkan worker refuses llvmpipe, so a VM without 3D gets the CPU one.
- **dotool is in Fedora 45** (1.6) – the handover and web searches said "COPR only". A probe workflow
  (`.github/workflows/probe-dictation.yml`) asked `dnf info` first; check the repos before planning a build stage.
- **Keyboard layout:** without `dotool_xkb_layout`, Voxtype picks the layout from the detected language
  (en → us), so English typed on a German keyboard swaps y/z. `avola-voxtype-daemon` reads KDE's first layout
  (`kxkbrc`) and passes it as `VOXTYPE_DOTOOL_XKB_LAYOUT`.
- **No portal for typing on KDE:** wtype fails (no virtual-keyboard protocol in KWin), eitype goes through the
  remote-desktop permission (the dialog that made Handy lose recordings). dotool writes to `/dev/uinput`;
  access by `TAG+="uaccess"` (like Steam), dotool's own `input` group rule removed.
- **No model, no crash loop:** the daemon errors without its model, so `voxtype.service` has
  `ExecCondition=voxtype config validate-selection` (exit 1 = unit skipped, not failed). `avola-dictate`
  (Meta+A) downloads the model on first use (Voxtype checks the publisher's SHA-256; host models.voxtype.io).
- **Key: Meta+A** (Markus 2026-12-22). Meta+H was the first idea, but Kröhnkite (in the image) uses Meta+H/J/K/L,
  D, F, I, M, R, T, Return, comma and dot; KDE has Meta+V (clipboard), E, W, G, L. 72-dictation.sh fails if
  another menu entry or KWin script claims Meta+A. Check new shortcuts against `res/shortcuts.qml` of Kröhnkite.
- **Plasma's compiled-in defaults are invisible to the build:** Meta+A is plasmashell's "Walk through
  activities" (action `next activity`, plasma-desktop `switcherbackend.cpp`), so KDE never gave it to dictation
  (VM 2026-12-22). `/etc/xdg/kglobalshortcutsrc` doesn't help – kglobalacceld opens the file as SimpleConfig.
  `avola-dictation-shortcut.service` (user, before KWin) writes the user's own file: that action → `none`
  (unless the user chose a key), dictation → Meta+A. The build tries it on a scratch home. A new Meta
  shortcut needs a VM check: `busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel
  action i <Qt key code>` names the owner (Meta+A = 268435521).
- Probe (fedora:45 container, 4 cores, no GPU): Parakeet v3 Q8 transcribed 6.5 s of speech in about 1 s.
- **`cmd | grep -q` fails under pipefail** when the output is longer than grep needs: grep exits at the first
  match, the writer gets SIGPIPE (exit 141) and the step dies although the check passed (daily build
  2026-12-22, `voxtype config | grep -q`). Put the output in a variable first and grep that.

## Hidden menu entries still claim windows (2026-12-22)

- A `NoDisplay=true` entry is hidden from the menu but still takes part in KDE's window → app matching through
  `StartupWMClass`. The Avola rename left `~/.local/share/applications/gladsheim-claude-desktop.desktop`
  (hidden stand-in for old dock pins) with `StartupWMClass=com.anthropic.Claude`, so KDE gave the running
  window to it instead of the pinned `avola-claude-desktop.desktop`: a second dock icon with the old icon.
- A stand-in must carry neither `StartupWMClass` nor `MimeType` (else it also competes for links).
  `avola-app`'s `migrate_entries()` strips both, also from stand-ins made earlier – it runs on every call,
  the daily update included.

## Logout and the TUXEDO Control Center tray (2026-12-23)

- **Log out through KDE** (`org.kde.Shutdown /Shutdown logout`), never `loginctl terminate-session`: the latter
  left Plasma's systemd user services (kwin_wayland, plasmashell, kded6) running, and the next login started a
  second desktop into the first – the whole VM crashed (shell `275233b`).
- **TCC's tray stops badly:** `app-tuxedo-control-center-tray@autostart.service` (from
  `/etc/xdg/autostart/tuxedo-control-center-tray.desktop`, via systemd-xdg-autostart-generator) crashes on
  stop (Electron, "GPU process isn't usable") and hangs until systemd's 10 s SIGKILL; a login inside those
  10 s fails (ksplashqml "Failed to create wl_display"). 20-hw-tuxedo.sh writes the template drop-in
  `/usr/lib/systemd/user/app-tuxedo-control-center-tray@.service.d/avola-stop.conf` with `TimeoutStopSec=3`.
  Drop-ins in /usr/lib apply to generator-made units too.

## Omarchy leftovers in a copied home folder (2026-12-23)

- A home folder copied from an Omarchy machine brings `~/.local/share/applications/*.desktop` entries (web apps,
  Omarchy's terminal/browser/editor launchers, btop, Herdr …) that call `omarchy-*` helpers. On KDE they fail with
  "Could not find the program" – they aren't Avola's, and the image can't (and mustn't) fix entries in a home
  folder. Delete them; what's worth keeping goes into PTLA (Spotify and Herdr, Linux-Apps `aeef231`).

## Translations (2026-12-23)

- The shell's `.po` files are compiled in the Containerfile stage `shelli18n` (`build_files/shell-i18n.sh`,
  fedora + gettext); only the `.mo` files go into the image (40-look.sh copies `/shelli18n/usr/share/locale`).
  The shell's `install.sh` alone would print "translations not installed" – the image has no msgfmt.
- At run time two things are needed: the `gettext` command (gettext-runtime, for the bash commands) and the
  language's **glibc locale** – glibc ignores `LANGUAGE` under the C locale and without the langpack.
  40-look.sh installs `glibc-langpack-*` for the 9 languages unless `glibc-all-langpacks` is there, and fails
  if a locale is missing. Build check: `LANG=de_DE.UTF-8 LANGUAGE=de avola-sizes pointer 99` must be German.

## Secure Boot: Avola's own driver key (2026-12-23)

- Until now DKMS signed the TUXEDO drivers with a throwaway key it generated in every build
  (`/var/lib/dkms/mok.key`, "Certificate or key are missing, generating self signed certificate") – nobody could
  enroll that, so with Secure Boot on the drivers were refused.
- Now: private key = repo secret `MOK_PRIVATE_KEY` (Markus made it 2026-12-23, Fedora's kmod key settings:
  codeSigning + OID 1.3.6.1.4.1.2312.16.1.2), passed as build secret `MOK_KEY` (`/run/secrets/MOK_KEY`, never in a
  layer); public key = `system_files/usr/share/avola/keys/avola-mok.der` (SHA-256 02b31844…). build.yml checks the
  pair before building; 20-hw-tuxedo.sh points DKMS's `mok_signing_key`/`mok_certificate` at them only for the
  build and fails if any module isn't signed by "Avola OS kernel module signing key".
- Users enroll with `avola-secureboot enroll` (pkexec mokutil --import, their own one-time password, then the
  blue MOK screen at the next boot – US keyboard layout). The ISO's install dialog will do the same.

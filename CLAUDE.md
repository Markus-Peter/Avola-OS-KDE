# Avola OS KDE – notes for Claude

**Avola OS** ("A Vault Of Lovely Apps") is the name of Markus's distro family
(2026-12-18). This repo, `Markus-Peter/Avola-OS-KDE` (until then `Gladsheim`),
builds **Avola OS KDE**, the KDE edition (called Gladsheim until 2026-12-19): image-based (bootc) Fedora Atomic with
KDE Plasma (Kinoite base), built in GitHub Actions and published on ghcr.io as
`avola-os-kde-tuxedo-*`. Successor of the Valhalla builds. Owner: Markus
(Austria, German keyboard; English system language).

**Names:** "Avola OS" where people read it, `avola` for technical ids,
`Avola-OS-…` for repos. **Gladsheim is no longer used as a name** (Markus 2026-12-19:
"change everything to Avola"): commands and units `avola-*`, folders `/usr/share/avola`,
`/var/lib/avola`, `/etc/avola`, `/boot/grub2/avola`, key `avola.pub`, os-release
`VARIANT_ID=kde`. Transition, remove once unused: `gladsheim-*` commands are logging stand-ins
(`journalctl -t avola-old-name`), `avola-migrate.service` moves the old machine folders once at
boot and leaves links, `gladsheim.pub` + the old theme-signing namespace stay accepted, hidden
`gladsheim-<app>.desktop` entries keep old dock pins working. History docs keep the old name.
Maps: project docs `claude/name-change-avola-os.md`, `claude/avola-rename-everything-handover.md`.

**Claude CLI in the VM: read `docs/claude-cli-handover.md`** (message from the shell chat).

**Read `docs/lessons-learned.md` before changing the build.** It holds what the
four Valhalla repos found out (TUXEDO drivers, SELinux, signing, ISO, GRUB, …).
When you solve something new, add it there. **Check `docs/next-build.md`** (if it exists):
small changes queued to ride along with the next build.

## Working rules (Markus)

- Explain a change before pushing; push only after his OK.
- Never push while a build is running (a push cancels it).
- Ask before starting a long-running action (a build is ~15 min); diagnose with
  quick checks first.
- A failing build: fix and push without asking again, up to 5 failed
  attempts; tell Markus about every failed build right away; failures that are not ours
  (network, a server down) don't count (2026-12-25); after the 5th, stop and
  decide together (2026-12-08).
- Few outside dependencies, pinned with checksums (exception: Claude Desktop).
- The look starts from scratch: don't bring back the Valhalla icon sets.
- Release channels: CI only ever pushes `dev`; `testing`/`stable`/`latest`
  only through promote.yml. The ISO installs `:stable`. os-release:
  `ID=avola`, `ID_LIKE=fedora`, **keep `VERSION_ID=45`** (dnf, repos, toolbox);
  version tags stay `45.YYYYMMDD`, people read "Avola OS KDE 26.12.19 alpha".
- Licences: nothing that may not be redistributed goes into the image
  (Claude Desktop, VS Code, Sublime Text, ChatGPT → `source: ptla`: PTLA-portal offers them,
  `avola-app` installs them into the home folder);
  no libdvdcss; Avola never ships or shows recoloured logos; users may tint their own icons
  locally (PTLA). See lessons-learned "Licences".

## How the repo works

| Path | What |
|---|---|
| `spins/*.md` | one note per image: base, Fedora release, edition, hardware |
| `apps/*.md` | one note per app: source (rpm, github-rpm, flatpak, first-login, ptla, build-step), edition, hardware |
| `Software.base` | Obsidian table view over `apps/` |
| `build_files/apps.py` | the only reader of the notes: `check`, `matrix`, `table`, `lists` |
| `Containerfile` | stage `lists` runs apps.py for the spin; the image stage runs `build_files/build.sh` |
| `build_files/steps/*.sh` | in order; each step reads `/lists/spin.env` and skips what isn't for its spin |
| `build_files/versions.env` | pinned commits of the themes and KDE-shell repos – bump to take over their changes |
| `system_files/` | copied 1:1 into the image |
| `.github/workflows/build.yml` | plan (checks notes, builds the matrix) → one build job per spin → rechunk → push `dev` + version + SHA tags → sign |
| `.github/workflows/promote.yml` | by hand: retag a build's digest to `testing` / `stable` (+ `latest`) |
| `.github/workflows/boot-test.yml` | by hand: boot a published tag in a VM, report boot time, failed units, errors |

Editions: `mini` ⊂ `standard` ⊂ `dx` – an app note's `edition` is the lowest
edition that includes it. Hardware: `amd`, `nvidia`, `rog`, `tuxedo`, or `all`.
Spins now: `avola-os-kde-tuxedo-dx` (main one) and `avola-os-kde-amd` – the small one (mini apps, no TUXEDO
parts; keeps its name). `avola-os-kde-tuxedo-mini` was dropped 2026-12-25 (Markus); `standard` skipped. Until 2026-12-18 they were
`gladsheim-tuxedo-*`; 60-system.sh gives every image signature rules for both
names (remove once all machines have switched and the old packages are gone).
An rpm note may list several packages: `id: [a, b, c]`.

Add an app: new note in `apps/`, run `python3 build_files/apps.py check`.
Add a spin: new note in `spins/` (file name = image name).

Related repos: `Markus-Peter/Avola-OS-KDE-Shell` (widgets, layout switches;
was `Gladsheim-KDE-shell`), `Markus-Peter/Avola-OS-Themes` (themes, colour-maker;
was `themes`), `Markus-Peter/Linux-Apps` (Bootc Image Switcher) – all pinned by
commit in `build_files/versions.env`.

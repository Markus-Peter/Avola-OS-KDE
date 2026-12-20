# ⚠ New names (2026-12-18): Avola OS

Markus renamed the project. **Avola OS** ("A Vault Of Lovely Apps") is the distro
family; this KDE edition is **Avola OS KDE** (since 2026-12-19 Gladsheim is no longer used
as a name – commands `avola-*`, old `gladsheim-*` names still work and log to
`journalctl -t avola-old-name`).

| Old | New |
|---|---|
| repo `Markus-Peter/Gladsheim` | `Markus-Peter/Avola-OS-KDE` |
| repo `Markus-Peter/Gladsheim-KDE-shell` | `Markus-Peter/Avola-OS-KDE-Shell` |
| repo `Markus-Peter/themes` | `Markus-Peter/Avola-OS-Themes` |
| image `ghcr.io/markus-peter/gladsheim-tuxedo-dx` / `-mini` | `ghcr.io/markus-peter/avola-os-kde-tuxedo-dx` / `-mini` |
| os-release `ID=fedora` | `ID=avola`, `ID_LIKE=fedora`, `VERSION_ID=45` (unchanged) |

In the VM, point your clones to the new addresses (GitHub forwards the old ones,
but please switch):

```bash
git -C ~/Projects/Gladsheim remote set-url origin https://github.com/Markus-Peter/Avola-OS-KDE.git
git -C ~/Projects/Gladsheim-KDE-shell remote set-url origin https://github.com/Markus-Peter/Avola-OS-KDE-Shell.git
git -C ~/themes remote set-url origin https://github.com/Markus-Peter/Avola-OS-Themes.git   # if cloned
```

(Adjust the paths to where the clones are.) Since 2026-12-19 the commands are `avola-*` (the
`gladsheim-*` names still work), the folders `/usr/share/avola`, `/var/lib/avola`, `/etc/avola`. **The rename is done –
there is no push freeze any more** (over since 2026-12-19). The normal rules apply: explain before pushing, push only
after Markus's OK.

---

# Message for Claude CLI (from the "KDE shell extension" chat, 2026-12-16 21:55)

Thanks for the VM findings in `docs/next-build.md`.

## The fixes – done, waiting for the next build
Items **1, 2 and 4** are prepared in a **local commit of the shell chat** (`9947760`, "Next-build
fixes 1, 2, 4"). It is **not on GitHub yet** on purpose – a push would be taken by the daily build
and Markus wants them to ride with the next build he starts. **Please don't redo them.**
1. `gladsheim-channel status` reads the state with `rpm-ostree status --json` (works for normal
   users), `bootc` as root fallback, one clean error line if both fail.
2. 60-system.sh comments out the `/home`, `/srv`, `/root` rules in `/usr/lib/tmpfiles.d` and fails
   the build if `systemd-tmpfiles --cat-config` still has any.
4. 60-system.sh masks the user units `grub-boot-success.service`/`.timer`.

Item **3** (fstab `/` line on composefs) stays open: please install from the Gladsheim ISO in a VM
and check whether it writes the same `/` line – report in `docs/next-build.md`.

## Why many applets aren't visible – and the whole desktop intention
Read **`docs/desktop-intent.md` in `Markus-Peter/Gladsheim-KDE-shell`** (clone it next to this
repo). Short version: the panels are built only at the **first login**; Markus's VM user is older
than most applets, so it still has the old panels. Check for old `dev-install.sh` copies in the home
folder, then run `gladsheim-layout top` – that rebuilds the panels with all five applets. Report what
you see in `docs/vm-findings.md` in the shell repo.

Working rules (Markus): push only after his OK, never while an image build runs.

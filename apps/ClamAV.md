---
name: ClamAV
source: rpm
id: [clamav, clamav-freshclam]
edition: dx
hardware: [all]
---
Virus scanner for **ClamUI** (Flathub, offered by PTLA on dx): ClamUI brings no scanner of its own and
calls the host's `clamscan` and `freshclam` (Markus, 2026-12-20, project doc
`claude/next-build-handover-2026-12-20-progress-splash-clamav.md`). On mini PTLA greys ClamUI out.

- `clamav` = `clamscan`; `clamav-freshclam` = `freshclam` (Fedora's name since 2023, was
  `clamav-update`). It also stands in for the definitions package, so `clamav-data` (the big .cvd files)
  stays out: definitions are downloaded only when the user starts an update in ClamUI, into
  `/var/lib/clamav` – never into the image.
- **Nothing runs by itself:** no `clamd` / `clamav-server` (the daemon holds ~1.2 GB RAM), and the
  freshclam service/timer stay disabled (68-services.sh fails the build if one is enabled).
- `/var/lib/clamav` comes back at boot through tmpfiles.d on machines installed before this image
  (/var of an image is used only at the first install).

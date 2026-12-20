---
name: Encrypted Folders
source: rpm
id: [plasma-vault, cryfs, gocryptfs]
edition: dx
hardware: [all]
---
Encrypted folders, e.g. inside Dropbox – KDE first: KDE's **Plasma Vault** (tray + Dolphin)
creates and opens them with CryFS or gocryptfs. FUSE file systems, so in the image (Homebrew's
builds don't reach the session). From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). Bluefin's `fuse-encfs` is left out: EncFS has known
weaknesses and Plasma Vault marks it as not recommended.

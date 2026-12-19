---
name: Proton VPN
source: rpm
id: [proton-vpn-gnome-desktop, libappindicator-gtk3]
edition: mini
hardware: [all]
---
Proton VPN's own app (GUI + command line), native from Proton's own Fedora repository (Markus,
2026-12-19), in mini and dx. Open source, so the image may carry it. `00-repos.sh` adds the
repository: its key is checked against the fingerprint Proton publishes for Fedora 45, then the
repository's release package against that key. Not the Flathub wrapper (not made by Proton).
Native because a VPN needs the system: it creates its connections in NetworkManager and runs the
kill switch. "gnome" is only the package's name – it is a GTK app and runs on Plasma; the tray icon
comes through `libappindicator-gtk3` (Plasma shows such icons by itself – no GNOME extension).
Its colours follow the Avola theme like every GTK app (KDE's GTK colours + the shell's GTK file).
Leftover kill-switch connections after removing the app: `nmcli connection show --active`, delete
`pvpn-*`.

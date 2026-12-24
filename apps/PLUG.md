---
name: PLUG
source: rpm
id: [nftables, sqlite-libs, dbus-libs, python3-gobject-base, bluez, pipewire-utils, wireplumber]
edition: mini
hardware: [all]
---
"Pause Lovely Uplinks Globally" – plug or unplug each app's internet access, pause everything at once, see what
each app sends (Markus 2026-12-25: in every image, **off by default**). Our own app: `Linux-Apps/app-plug`, built in
the `linuxapps` stage (`build_files/plug.sh`), checked and installed by `48-plug.sh`. Not a blocker: if it doesn't
build, the image comes without it.

The packages above are what it needs to run; most are in Kinoite anyway.

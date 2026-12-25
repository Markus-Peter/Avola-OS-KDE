---
name: Dropbox
source: rpm
id: [nautilus-dropbox, dropbox, dolphin-plugins]
edition: mini
hardware: [all]
---
Dropbox, ready to sign in (Markus, 2026-12-25) and native in both file managers. From RPM Fusion nonfree (enabled in
`05-codecs.sh`): `nautilus-dropbox` (the open-source Nautilus extension: sync badges and the right-click menu) and
`dropbox` (the small starter). Dropbox's own program is closed and NOT in the image: `avola-dropbox-download` fetches it
once per user, silently, straight from Dropbox (signature checked), and does not start it. The user clicks Dropbox and
signs in; after that it starts at every login on its own. PTLA-portal no longer offers it.
`/usr/bin/dropbox` is ours: it gives Dropbox the real home folder (`/home` is a link to `/var/home`, which Dropbox calls
an unsupported file system) and the programs it opens the normal one; the package's launcher is
`/usr/libexec/avola-dropbox/dropbox-launcher`.
Dolphin: `dolphin-plugins` (Fedora) has KDE's Dropbox
plugin; it is switched on by default through Dolphin's own setting (`/etc/xdg/dolphinrc`,
`[VersionControl] enabledPlugins=Dropbox,Git` – 15-files.sh). After the sign-in `avola-dropbox-places` adds
the folder to the sidebars of Files and Dolphin, once, with Dropbox's own path (`/var/home/…`) – only through that path does
Files show the badges and the menu.
Known KDE issue (bug 483080): with the Dropbox and Git plugins both on, Git badges can be
missing in folders under the home folder that also hold `~/Dropbox`; switch one off in
Dolphin → Configure → Context Menu/Plugins if that matters.

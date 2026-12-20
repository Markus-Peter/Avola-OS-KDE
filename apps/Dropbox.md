---
name: Dropbox
source: rpm
id: [nautilus-dropbox, dropbox, dolphin-plugins]
edition: mini
hardware: [all]
---
Dropbox in the home folder, native in both file managers (Markus, 2026-12-19). From RPM
Fusion nonfree (enabled in `05-codecs.sh`): `nautilus-dropbox` (the open-source Nautilus
extension: sync badges and the Dropbox right-click menu) and `dropbox` (the small starter).
The Dropbox program itself is NOT in the image: PTLA-portal installs it (Markus 2026-12-20 –
`dropbox start -i` downloads it into the user's home, `~/.dropbox-dist`); the user signs in,
`~/Dropbox` appears and Dropbox then starts at every login on its own. The image hides Dropbox's
own menu entry (it would start that download); `avola-user-setup` gives a user the original entry
back once `~/.dropbox-dist` exists (from the next login). Dolphin: `dolphin-plugins` (Fedora) has KDE's Dropbox
plugin; it is switched on by default through Dolphin's own setting (`/etc/xdg/dolphinrc`,
`[VersionControl] enabledPlugins=Dropbox,Git` – 15-files.sh). Once `~/Dropbox` exists,
`avola-user-setup` adds it to the sidebars of Dolphin and Nautilus, once.
Known KDE issue (bug 483080): with the Dropbox and Git plugins both on, Git badges can be
missing in folders under the home folder that also hold `~/Dropbox`; switch one off in
Dolphin → Configure → Context Menu/Plugins if that matters.

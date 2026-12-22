---
name: dotool
source: rpm
id: dotool
edition: mini
hardware: [all]
---
Types text through /dev/uinput, with the keyboard layout (XKB) – Voxtype's typing backend on KDE
(KWin has no virtual-keyboard protocol for wtype). Fedora's package (1.6, GPL-3.0). Its own udev rule
(group `input`) is removed in 72-dictation.sh; Avola's `60-avola-uinput.rules` gives the logged-in user
access instead (uaccess), so nobody joins `input`.

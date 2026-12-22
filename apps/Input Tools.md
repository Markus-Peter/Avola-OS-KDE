---
name: Input Tools
source: rpm
id: [ydotool, wtype, evtest, input-remapper]
edition: dx
hardware: [all]
---
Typing and input from scripts (ydotool – /dev/uinput daemon; wtype – Wayland's virtual keyboard,
only in compositors that allow it), reading input devices (evtest) and remapping keys/buttons
(input-remapper, a root daemon + GUI). Device access, so in the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). Avola's dictation
(Voxtype, apps/Dictation.md) types through dotool instead, in both editions. The ydotool daemon stays off until enabled.

---
name: Dictation
source: build-step
step: 72-dictation.sh
edition: mini
hardware: [all]
---
Offline dictation with **Voxtype** (MIT, the same app as Omarchy/Starhaven): **Meta+A** starts, Meta+A
again stops, the text is typed where the cursor is. Markus 2026-12-22: Parakeet TDT 0.6B v3 as the
speech model (English first, also German), downloaded at the first Meta+A (Q8, 740 MB), never in the image.
Types through **dotool** (/dev/uinput, udev `uaccess` – no group, no portal), so no "allow remote control"
dialog like Handy's. The keyboard layout comes from KDE's setting (else English is typed with a US
layout: y/z swapped on a German keyboard). Probe run 2026-12-22: 6.5 s of speech in about 1 s on 4 CPU
cores. Handover: project doc `claude/avola-voxtype-dictation-handover.md`.

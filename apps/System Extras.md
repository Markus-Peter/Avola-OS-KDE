---
name: System Extras
source: rpm
id: [p7zip, p7zip-plugins, pulseaudio-utils, waypipe, gnupg2-scdaemon, libxcrypt-compat, mesa-libGLU, xdg-terminal-exec, setools-console]
edition: dx
hardware: [all]
---
Small system pieces: 7-Zip for Ark, `pactl`, Wayland apps over SSH (waypipe), smart cards and
YubiKeys in GnuPG (scdaemon), old libraries some downloaded programs need (libxcrypt-compat,
mesa-libGLU), the "open in terminal" standard (xdg-terminal-exec), SELinux tools. System-wide or
no home-folder source, so in the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal).

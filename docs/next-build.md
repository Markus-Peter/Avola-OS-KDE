# Queued for the next build

Small changes Markus wants, but not worth a build of their own. Do them
together with the next build that is started for a better reason, then
delete the item here (and this file when it is empty).

- GRUB: no black box after Enter (pushed 2026-12-13 with [skip ci]; comes with
  the next build, daily or earlier). Markus checks it in the VM: the boot
  after the first boot of that image shows it.
- Own start-up splash after login (Yggdrasil logo, theme colours) instead of
  KDE's – KDE shell aa0646c (2026-12-13).
- Log out / restart / shut down countdown 5 s instead of 30 (2026-12-13).

Later, not for the next build:
- A clean-up rule for old builds in the registry that only ever were `dev`.
- Optional: channel line in the Gladsheim Center card, and a "GPU memory for
  AI" entry (card or System Settings).
- Drop the `gladsheim-tuxedo-mini` spin once dx is mature and tested
  (Markus, 2026-12-12).
- Power buttons in the Gladsheim Center (log out / restart / shut down at
  once, `gladsheim-power`) – KDE shell 3ce0d5d (2026-12-14).

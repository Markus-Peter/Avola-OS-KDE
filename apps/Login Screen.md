---
name: Login Screen (SDDM)
source: build-step
step: 55-login.sh
edition: mini
hardware: [all]
---
SDDM with the Runes login screen (std1 by default; std2 and runes installed too,
all load-tested in SDDM's test mode). The older sddm-astronaut-based theme (pinned
commit) stays installed as a fallback:
the Yggdrasil logo large and gold above the name field and as a big faint
watermark on the backdrop. The same backdrop is the lock screen's background,
and the logo on a dark disc is every new user's default picture. Replaces Fedora's
Plasma Login Manager – Markus's choice. If login problems appear, suspect SDDM
first.

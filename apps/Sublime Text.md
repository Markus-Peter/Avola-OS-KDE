---
name: Sublime Text
source: ptla
id: sublime-text
edition: mini
hardware: [all]
---
**Not in the image** – paid, closed software (free evaluation). PTLA-portal offers it (Markus
2026-12-20); `avola-app install sublime-text` downloads Sublime HQ's own Linux tarball into the
user's home and checks its gpg signature against Sublime HQ's key – the image build fetched that
key once and checked its fingerprint (60-system.sh, `/usr/share/avola/keys/sublimehq-pub.gpg`).
Not their rpm: it is signed with an old SHA-1 key that current rpm refuses. `subl` goes to
`~/.local/bin`. Updated daily by `avola-app-update.timer`. Flathub's Sublime Text is end-of-life.

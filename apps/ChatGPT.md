---
name: ChatGPT
source: ptla
id: chatgpt
edition: mini
hardware: [all]
---
OpenAI's ChatGPT desktop app for Linux (preview, since Aug 2026: ChatGPT, ChatGPT Work, Codex).
**Not in the image** – closed software. PTLA-portal offers it (Markus 2026-12-20);
`avola-app install chatgpt` takes OpenAI's rpm from OpenAI's signed repository
(`persistent.oaistatic.com/codex-app-prod/linux/rpm/x86_64`): OpenAI's repository key (fingerprint
`3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4`, "Codex Linux Repository"; the rpm carries it in its
install script) → good signature on `repomd.xml` → the package list's checksum → the rpm's
checksum. Then the same checks as Proton's rpms: everything it needs must already be in the image
(otherwise "needs parts this image doesn't have"), unpacked without root, its launcher pointed into
the home folder. OpenAI's own install script (repo file, key into /etc) is never run. Updated daily.

---
name: Claude Code (CLI)
source: ptla
id: claude-code
edition: mini
hardware: [all]
---
Since the PTLA-portal build (Markus 2026-12-20) no longer installed by itself at the first
login – it is an opt-in tick in PTLA-portal (★ Highly recommended), which runs Anthropic's
official installer (`curl -fsSL https://claude.ai/install.sh | bash`) into the user's home, so it
updates itself. (This also answers the old note "before images go public: make this opt-in".)
`avola-user-setup` keeps its first-login mechanism (now with an empty list) and its Dropbox
sidebar part. Users who already have Claude Code keep it.

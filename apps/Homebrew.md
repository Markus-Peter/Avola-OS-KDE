---
name: Homebrew
source: build-step
step: 69-homebrew.sh
edition: mini
hardware: [all]
---
For command-line tools (app policy: Helix, Vim, Codex CLI, Ollama …).
Not in the image: PTLA-portal offers it (Markus 2026-12-20) – it runs `avola-brew setup`, which
installs a pinned Homebrew release into `/home/linuxbrew/.linuxbrew`. Typing `brew` before that
only says so (no automatic setup any more). Its
tools come after the system's on the PATH. Updated daily with the
avola-app timer. (Markus, 2026-12-12)

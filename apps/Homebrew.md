---
name: Homebrew
source: build-step
step: 69-homebrew.sh
edition: mini
hardware: [all]
---
For command-line tools (app policy: Helix, Vim, Codex CLI, Ollama …).
Not in the image: `gladsheim-brew setup` – or simply typing `brew` – installs
a pinned Homebrew release into `/home/linuxbrew/.linuxbrew` on first use. Its
tools come after the system's on the PATH. Updated daily with the
gladsheim-app timer. (Markus, 2026-12-12)

---
name: Gladsheim Look
source: build-step
step: 40-look.sh
edition: mini
hardware: [all]
---
The nine colour themes and the Runes theme parts in three levels (repo `themes`,
branch `runes`, built by the Containerfile's `runes` stage: Plasma styles, window
borders, Kvantum app controls, pointers, sounds, lock screens, splashes, boot menus,
login screens, boot splashes; icons follow once their source is in a build) and the KDE shell (repo
`Gladsheim-KDE-shell`: the Gladsheim Center clock widget with its drop-down
card, `gladsheim-theme`, `gladsheim-layout`, `gladsheim-buttons`,
`gladsheim-caffeine`, `gladsheim-remind`, `gladsheim-tiling`, `gladsheim-look` for the
theme levels, the Gladsheim Settings widget and panel, `gladsheim-wallpaper`,
`gladsheim-system-look` (boot/login looks, admin password), the terminal table,
first-login look). KDE's Picture of the Day wallpaper (kdeplasma-addons) for the
Bing background, at the commits pinned in
`build_files/versions.env`. Default: Gladsheim blue, dark, top bar + dock.

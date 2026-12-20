---
name: AppImage Support
source: rpm
id: [fuse, fuse-libs]
edition: mini
hardware: [all]
---
FUSE 2 (`libfuse.so.2` from `fuse-libs`, the `fusermount` program from `fuse`): older AppImages – the
Electron-style ones PTLA-portal offers (WinBoat, LM Studio, ComfyUI, AnythingLLM) – mount themselves with
it. New AppImages (static runtime) only need `fusermount3`, which Kinoite has. dx already had both through
its other packages; mini didn't (20 Dec build logs). Without it PTLA-portal starts old AppImages with
`APPIMAGE_EXTRACT_AND_RUN=1` (slower). Markus 2026-12-20 22:52: yes, for every edition.

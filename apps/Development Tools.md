---
name: Development Tools
source: rpm
id: [distrobox, podman-compose, git-lfs, ShellCheck, direnv, strace, gdb, just, glow, python3-pip, gcc, gcc-c++, make, git-subtree, git-svn, git-credential-libsecret, genisoimage, util-linux-script, qemu-user-static, qemu-user-binfmt, udica, osbuild-selinux]
edition: dx
hardware: [all]
---
Containers: Distrobox, podman-compose (Podman itself is in the base image; Docker CE has its own
note since 2026-12-20). Tools: git-lfs, ShellCheck, direnv, strace, gdb, just, glow, pip. Editors
come through PTLA-portal (VS Code, Sublime Text) or Homebrew.
**2026-12-20 (Bluefin DX comparison, Markus):** `podman-docker` is gone – Docker CE (own note) owns
`docker` now. Added: compilers (gcc, gcc-c++, make), git extras (subtree, svn, KWallet credential
helper), ISO tools (genisoimage, `script`), ARM containers on x86 (qemu-user-static + binfmt), SELinux
policies for containers (udica) and for bootc image builds (osbuild-selinux).

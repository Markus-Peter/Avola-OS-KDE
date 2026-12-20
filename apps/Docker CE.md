---
name: Docker CE
source: rpm
id: [docker-ce, docker-ce-cli, containerd.io, docker-buildx-plugin, docker-compose-plugin, docker-ce-rootless-extras]
edition: dx
hardware: [all]
---
Docker's own engine from Docker's Fedora repository (Apache-2.0) – a daemon with kernel access, so
in the image. From Bluefin DX's list (Markus 2026-12-20: every app Bluefin dx has and Avola dx lacks – in the image when it needs the kernel, a system service, a device or a login shell; otherwise through PTLA-portal). Replaces `podman-docker` (Podman's stand-in `docker`; both own /usr/bin/docker);
Podman stays. `00-repos.sh` adds Docker's repository only for spins that list this note, after
checking its key against the fingerprint Docker publishes (`060A 61C5 1B55 8A7F 742B 77AA C52F EB6B
621E 9F35`). `docker.socket` is enabled (the daemon starts on first use, costs nothing until then).
**Nobody is put into the `docker` group** – that group is root without a password, against Avola's
rule "admin password every time": `sudo docker …`, or per user rootless Docker
(`dockerd-rootless-setuptool.sh install`, from `docker-ce-rootless-extras`). WinBoat can use it.

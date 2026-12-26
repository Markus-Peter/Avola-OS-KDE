# Avola OS KDE – Fedora Atomic KDE (Kinoite) images, one per spin (spins/*.md).
# The CI passes SPIN, BASE and FEDORA_VERSION from the spin note; the build
# reads what to install from apps/*.md via build_files/apps.py.
ARG FEDORA_VERSION=45
ARG BASE=kinoite

# Build context: the repo, mounted into the build step (not copied into the image)
FROM scratch AS ctx
COPY . /

# The software lists for this spin, worked out from the notes
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS lists
ARG SPIN
COPY apps /src/apps
COPY spins /src/spins
COPY build_files/apps.py /src/apps.py
# Fedora's container image has no Python
RUN dnf5 -y install --setopt=install_weak_deps=False python3 \
    && python3 -I /src/apps.py lists --root /src --spin "${SPIN}" --out /out

# Kröhnkite (automatic tiling for KWin), built from the commit pinned in
# versions.env. Node and TypeScript stay in this stage, not in the image.
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS krohnkite
COPY build_files/versions.env build_files/krohnkite.sh /src/
RUN dnf5 -y install --setopt=install_weak_deps=False git nodejs npm \
    && bash /src/krohnkite.sh /out

# Burn My Windows KWin effects, built from the commit pinned in versions.env. Its build only
# fills templates (gettext's msgfmt for translations, perl); the tools stay in this stage.
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS burnmywindows
COPY build_files/versions.env build_files/burn-my-windows.sh /src/
RUN dnf5 -y install --setopt=install_weak_deps=False git gettext perl python3 \
    && bash /src/burn-my-windows.sh /out

# The KDE shell's translations (Markus 2026-12-23: 9 languages), compiled from the pinned commit;
# msgfmt (gettext) stays in this stage, only the .mo files go into the image (40-look.sh).
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS shelli18n
COPY build_files/versions.env build_files/shell-i18n.sh /src/
RUN dnf5 -y install --setopt=install_weak_deps=False git gettext python3 \
    && bash /src/shell-i18n.sh /out

# Bootc Image Switcher (Markus-Peter/Linux-Apps), built from the commit pinned in
# versions.env. Compiler and Qt headers stay in this stage, not in the image.
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS linuxapps
COPY build_files/versions.env build_files/linux-apps.sh build_files/plug.sh /src/
# cargo, sqlite-devel, dbus-devel, pkgconf: PLUG's engine
RUN dnf5 -y install --setopt=install_weak_deps=False git cmake gcc-c++ \
        qt6-qtbase-devel qt6-qtdeclarative-devel cargo sqlite-devel dbus-devel pkgconf-pkg-config \
    && bash /src/linux-apps.sh /out

# Avola's window frame (KDE's Breeze with other buttons), compiled for this Fedora's Plasma from the shell repo's
# pinned commit. Never stops the image: a failure leaves /out empty and the image keeps KDE's Breeze.
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS windowframe
COPY build_files/versions.env build_files/window-frame.sh /src/
RUN bash /src/window-frame.sh /out

FROM quay.io/fedora-ostree-desktops/${BASE}:${FEDORA_VERSION}

ARG SPIN
ARG IMAGE_VENDOR=markus-peter
# Fedora major + build date (set by CI; "dev" for local builds)
ARG IMAGE_VERSION=dev
# Shown on the image's page on ghcr.io. org.avola.base: the Bootc Image Switcher
# only offers images with the same base (Fedora here, Arch for Starhaven later).
LABEL org.opencontainers.image.title="Avola OS KDE (${SPIN})" \
      org.opencontainers.image.description="Avola OS – A Vault Of Lovely Apps. The KDE edition: Fedora Atomic (Kinoite) with KDE Plasma, image-based and signed, built for the TUXEDO InfinityBook (${SPIN})." \
      org.opencontainers.image.version="${IMAGE_VERSION}" \
      org.opencontainers.image.source="https://github.com/Markus-Peter/Avola-OS-KDE" \
      org.opencontainers.image.url="https://github.com/Markus-Peter/Avola-OS-KDE" \
      org.opencontainers.image.documentation="https://github.com/Markus-Peter/Avola-OS-KDE#readme" \
      org.opencontainers.image.vendor="Markus Peter" \
      org.avola.base="fedora" \
      org.avola.edition="kde" \
      containers.bootc="1"

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=bind,from=lists,source=/out,target=/lists \
    --mount=type=bind,from=krohnkite,source=/out,target=/krohnkite \
    --mount=type=bind,from=burnmywindows,source=/out,target=/burnmywindows \
    --mount=type=bind,from=shelli18n,source=/out,target=/shelli18n \
    --mount=type=bind,from=linuxapps,source=/out,target=/linuxapps \
    --mount=type=bind,from=windowframe,source=/out,target=/windowframe \
    --mount=type=cache,dst=/var/cache/libdnf5 \
    --mount=type=tmpfs,dst=/tmp \
    --mount=type=secret,id=GITHUB_TOKEN \
    --mount=type=secret,id=MOK_KEY \
    IMAGE_VENDOR="${IMAGE_VENDOR}" IMAGE_VERSION="${IMAGE_VERSION}" /ctx/build_files/build.sh

RUN bootc container lint

#!/usr/bin/bash
# Offline dictation (Markus 2026-12-22, project doc claude/avola-voxtype-dictation-handover.md):
# Voxtype's official binaries (pinned by SHA-256 in versions.env) – the AVX2 program and both Parakeet
# workers (Vulkan + CPU) –, dotool from Fedora (rpm via apps/dotool.md) with Avola's uaccess rule
# instead of dotool's `input` group rule, the user service and the Meta+A entry. No speech model in
# the image: the first Meta+A downloads it. Both editions (apps/Dictation.md: mini).
set -xeuo pipefail

# shellcheck source=../versions.env
source "${CTX}/build_files/versions.env"

base="https://github.com/peteonrails/voxtype/releases/download/v${VOXTYPE_VERSION}"
dir=/usr/lib/voxtype
install -d -m 755 "${dir}"
fetch() {   # release file, target name, sha256
    curl -fsSL --retry 3 -o "${dir}/$2" "${base}/voxtype-${VOXTYPE_VERSION}-linux-x86_64-$1"
    echo "$3  ${dir}/$2" | sha256sum -c -
    chmod 755 "${dir}/$2"
}
fetch avx2 voxtype-avx2 "${VOXTYPE_SHA256_AVX2}"
fetch avx2.gguf-worker voxtype-gguf-worker "${VOXTYPE_SHA256_WORKER_CPU}"
fetch vulkan.gguf-worker voxtype-gguf-worker-vulkan "${VOXTYPE_SHA256_WORKER_VULKAN}"
curl -fsSL --retry 3 -o /tmp/voxtype-LICENSE "https://raw.githubusercontent.com/peteonrails/voxtype/v${VOXTYPE_VERSION}/LICENSE"
grep -q 'MIT License' /tmp/voxtype-LICENSE
install -Dm644 /tmp/voxtype-LICENSE /usr/share/licenses/voxtype/LICENSE

# Every library there (Vulkan loader, ALSA – PipeWire's ALSA plugin carries the sound)
for f in "${dir}"/*; do
    if ldd "${f}" | grep 'not found'; then echo "::error::${f} misses a library"; exit 1; fi
done
libs=$(ldd "${dir}/voxtype-gguf-worker-vulkan")
grep -q libvulkan <<<"${libs}"
rpm -q vulkan-loader alsa-lib pipewire-alsa

# Our /usr/bin/voxtype (system_files) picks the worker; it must be the version pinned
[[ $(/usr/bin/voxtype --version) == "voxtype ${VOXTYPE_VERSION}" ]]
grep -q 'voxtype-gguf-worker-vulkan' /usr/bin/voxtype

# Avola's settings are read for a user without their own (/etc/voxtype/config.toml)
cfg_home=$(mktemp -d)
[[ $(HOME=${cfg_home} voxtype config get engine) == parakeet ]]
[[ $(HOME=${cfg_home} voxtype config get parakeet.model) == parakeet-tdt-0.6b-v3-Q8_0.gguf ]]
# (output into a variable first: `grep -q` stops reading early, the writer gets SIGPIPE = exit 141 under pipefail)
resolved=$(HOME=${cfg_home} voxtype config)
grep -q 'driver_order = \[Dotool, Clipboard\]' <<<"${resolved}"
# no model in the image: the service's condition says "not ready" (the unit is skipped, not failed)
if HOME=${cfg_home} voxtype config validate-selection; then echo "::error::a speech model is in the image"; exit 1; fi
rm -rf "${cfg_home}"
test ! -e /usr/share/voxtype/models

# dotool (rpm) – its own rule would hand /dev/uinput to the `input` group, which can also read every
# keystroke; Avola's 60-avola-uinput.rules gives the logged-in user write access instead.
rpm -q dotool
command -v dotool
rpm -ql dotool | grep -E 'udev/rules\.d/.*\.rules$' || true
for r in $(rpm -ql dotool | grep -E 'udev/rules\.d/.*\.rules$' || true); do rm -f "${r}"; echo "removed ${r}"; done
grep -q 'TAG+="uaccess"' /usr/lib/udev/rules.d/60-avola-uinput.rules
if udevadm verify --help >/dev/null 2>&1; then udevadm verify /usr/lib/udev/rules.d/60-avola-uinput.rules; fi
if grep -rls 'uinput' /usr/lib/udev/rules.d /etc/udev/rules.d 2>/dev/null | xargs -r grep -l 'GROUP="input"'; then
    echo "::warning::another rule still gives /dev/uinput to the input group (listed above)"
fi
command -v wl-copy
command -v notify-send || echo "notify-send missing – avola-dictate falls back to kdialog"
command -v kdialog || true

# Scripts, the user service (skipped while no model is there) and the Meta+A entry
bash -n /usr/bin/avola-dictate
bash -n /usr/libexec/avola-voxtype-daemon
chmod 755 /usr/bin/voxtype /usr/bin/avola-dictate /usr/libexec/avola-voxtype-daemon
grep -qx 'ExecCondition=/usr/bin/voxtype config validate-selection' /usr/lib/systemd/user/voxtype.service
systemctl --global enable voxtype.service
[[ $(systemctl --global is-enabled voxtype.service) == enabled ]]
grep -qx 'X-KDE-Shortcuts=Meta+A' /usr/share/applications/avola-dictation.desktop
desktop-file-validate /usr/share/applications/avola-dictation.desktop || echo "::warning::desktop-file-validate complains about avola-dictation.desktop"
echo "Dictation: Voxtype ${VOXTYPE_VERSION}, dotool $(rpm -q --qf '%{VERSION}' dotool), Meta+A, model downloaded on first use"
# Meta+A must not be claimed elsewhere (Meta+H was Kröhnkite's): other menu entries, KDE's
# shortcut component files, KWin scripts. Plasma's own defaults are compiled in and can't be read
# here – the one we know (plasmashell "Walk through activities" = Meta+A, found in the VM
# 2026-12-22) is freed at login by avola-dictation-shortcut, tested below.
if grep -rlx 'X-KDE-Shortcuts=.*Meta+A\b.*' /usr/share/applications /usr/share/kglobalaccel 2>/dev/null | grep -v avola-dictation.desktop; then
    echo "::error::another menu entry claims Meta+A"; exit 1
fi
if grep -rl 'sequence: "Meta+A"' /usr/share/kwin/scripts /usr/share/kwin-wayland/scripts 2>/dev/null; then
    echo "::error::a KWin script claims Meta+A"; exit 1
fi

# Login step that frees Meta+A from Plasma's "Walk through activities" and gives it to dictation –
# tried on a scratch home with KDE's own kreadconfig6/kwriteconfig6
bash -n /usr/libexec/avola-dictation-shortcut
grep -qx 'ExecStart=/usr/libexec/avola-dictation-shortcut' /usr/lib/systemd/user/avola-dictation-shortcut.service
systemctl --global enable avola-dictation-shortcut.service
[[ $(systemctl --global is-enabled avola-dictation-shortcut.service) == enabled ]]
sc_home=$(mktemp -d)
read_sc() { HOME=${sc_home} XDG_CONFIG_HOME=${sc_home}/.config kreadconfig6 --file kglobalshortcutsrc "$@"; }
mkdir -p "${sc_home}/.config"
printf '[plasmashell]\nnext activity=Meta+A,Meta+A,Walk through activities\nprevious activity=Meta+Shift+A,Meta+Shift+A,Walk through activities (Reverse)\n' \
    > "${sc_home}/.config/kglobalshortcutsrc"
HOME=${sc_home} XDG_CONFIG_HOME=${sc_home}/.config /usr/libexec/avola-dictation-shortcut
[[ $(read_sc --group plasmashell --key "next activity") == none,Meta+A,* ]]
[[ $(read_sc --group plasmashell --key "previous activity") == Meta+Shift+A,* ]]
[[ $(read_sc --group services --group avola-dictation.desktop --key _launch) == Meta+A ]]
HOME=${sc_home} XDG_CONFIG_HOME=${sc_home}/.config /usr/libexec/avola-dictation-shortcut                       # second login: no change
[[ $(read_sc --group plasmashell --key "next activity") == none,Meta+A,* ]]
# a key the user chose stays theirs
printf '[plasmashell]\nnext activity=Meta+Ctrl+A,Meta+A,Walk through activities\n[services][avola-dictation.desktop]\n_launch=F9\n' \
    > "${sc_home}/.config/kglobalshortcutsrc"
HOME=${sc_home} XDG_CONFIG_HOME=${sc_home}/.config /usr/libexec/avola-dictation-shortcut
[[ $(read_sc --group plasmashell --key "next activity") == Meta+Ctrl+A,* ]]
[[ $(read_sc --group services --group avola-dictation.desktop --key _launch) == F9 ]]
# a brand-new home (no file yet)
rm -f "${sc_home}/.config/kglobalshortcutsrc"
HOME=${sc_home} XDG_CONFIG_HOME=${sc_home}/.config /usr/libexec/avola-dictation-shortcut
[[ $(read_sc --group plasmashell --key "next activity") == none,Meta+A,* ]]
[[ $(read_sc --group services --group avola-dictation.desktop --key _launch) == Meta+A ]]
rm -rf "${sc_home}"
echo "Meta+A: freed from Plasma's activity switcher at login, given to dictation"

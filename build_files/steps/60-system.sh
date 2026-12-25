#!/usr/bin/bash
# System files, /opt relocation, login screen, services, signing policy,
# os-release, cleanup. Parts taken over from Valhalla-COSMIC's 60-system.sh.
set -euxo pipefail

# --- Copy system_files into the image ---------------------------------------
cp -a "${CTX}/system_files/." /
chmod +x /usr/libexec/avola-*

# --- Avola rename (Markus 2026-12-19: "change everything to Avola") ------------------------
# The machine's folders are /var/lib/avola and /etc/avola now. /var/lib/avola existing is also the
# shell helpers' switch to the new folders. avola-migrate.service moves what a machine kept under
# the old names, once, at boot, before anything reads it.
# /var/lib/avola/login: the login screen's look, written only by avola-login-sync (root, admin
# password every time) – files 0644 so the login screen (user sddm) can read them
printf 'd /var/lib/avola 0755 root root -\nd /etc/avola 0755 root root -\nd /var/lib/avola/login 0755 root root -\n' \
    > /usr/lib/tmpfiles.d/avola.conf
systemctl enable avola-migrate.service
# Old command names: small stand-ins that note the call in the journal (tag avola-old-name, the
# same as the shell's) and run the new command. Remove once `journalctl -t avola-old-name` stays
# empty on every machine.
for new in /usr/bin/avola-app /usr/bin/avola-brew /usr/bin/avola-channel /usr/bin/avola-gpu-memory \
           /usr/libexec/avola-flathub /usr/libexec/avola-groups /usr/libexec/avola-grub-sync \
           /usr/libexec/avola-user-setup; do
    test -x "${new}"
    n=$(basename "${new}"); old=$(dirname "${new}")/gladsheim-${n#avola-}
    printf '%s\n' '#!/usr/bin/bash' \
        "# old name of ${new} (Avola rename 2026-12-19) – remove once unused" \
        "logger -t avola-old-name -- \"${old##*/} called by \$(ps -o comm= -p \$PPID 2>/dev/null)\" 2>/dev/null || true" \
        "exec ${new} \"\$@\"" > "${old}"
    chmod 0755 "${old}"
    bash -n "${old}"
done
grep -q 'exec /usr/bin/avola-app "\$@"' /usr/bin/gladsheim-app
# avola-migrate against a scratch root shaped like a machine from before the rename
T=$(mktemp -d)
mkdir -p "${T}"/var/lib/gladsheim/{themes/x/grub/x-grub,sddm-themes/y,grub} "${T}"/etc/{gladsheim,modprobe.d,sddm.conf.d}
echo done > "${T}/var/lib/gladsheim/flathub.done"
mkdir -p "${T}/var/lib/avola"; echo new > "${T}/var/lib/avola/gpu-memory-auto.done"   # tmpfiles made it
echo old > "${T}/var/lib/gladsheim/gpu-memory-auto.done"
printf 'boot-theme=/var/lib/gladsheim/themes/x/grub/x-grub\n' > "${T}/etc/gladsheim/system-look.conf"
printf '[Theme]\nThemeDir=/var/lib/gladsheim/sddm-themes\nCurrent=y\n' > "${T}/etc/sddm.conf.d/90-gladsheim-theme-login.conf"
printf '# Written by gladsheim-gpu-memory\noptions ttm pages_limit=1\n' > "${T}/etc/modprobe.d/gladsheim-gpu-memory.conf"
AVOLA_MIGRATE_ROOT=${T} /usr/libexec/avola-migrate
test -f "${T}/var/lib/avola/flathub.done"
test -d "${T}/var/lib/avola/themes/x/grub/x-grub" && test -d "${T}/var/lib/avola/sddm-themes/y"
grep -qx new "${T}/var/lib/avola/gpu-memory-auto.done"        # what is already there wins
[[ $(readlink "${T}/var/lib/gladsheim") == "${T}/var/lib/avola" ]]
[[ $(readlink "${T}/etc/gladsheim") == "${T}/etc/avola" ]]
grep -qx 'boot-theme=/var/lib/avola/themes/x/grub/x-grub' "${T}/etc/avola/system-look.conf"
test ! -e "${T}/etc/sddm.conf.d/90-gladsheim-theme-login.conf"
grep -qx 'ThemeDir=/var/lib/avola/sddm-themes' "${T}/etc/sddm.conf.d/90-avola-theme-login.conf"
grep -q '^# Written by avola-gpu-memory' "${T}/etc/modprobe.d/avola-gpu-memory.conf"
AVOLA_MIGRATE_ROOT=${T} /usr/libexec/avola-migrate | grep -q 'nothing to move'   # second boot
rm -rf "${T}"

# avola-login-sync (root, through pkexec): its polkit action asks for the admin password every
# time, and the helper accepts only what the shell sends – tested against a scratch root
python3 -I - <<'PY'
import xml.etree.ElementTree as ET
a = ET.parse("/usr/share/polkit-1/actions/org.avola.login-sync.policy").getroot().find("action")
assert a.get("id") == "org.avola.login-sync"
for k in ("allow_any", "allow_inactive", "allow_active"):
    assert a.find("defaults/" + k).text == "auth_admin", k
assert a.find("annotate").text == "/usr/libexec/avola-login-sync"
print("polkit org.avola.login-sync: admin password every time")
PY
test ! -e /etc/polkit-1/rules.d/*avola* && test ! -e /usr/share/polkit-1/rules.d/*avola*
T=$(mktemp -d)
C="background=#0E0F13 accent=#E6C15A text=#E9E9EC entry=#C9CBD1 field=#16181D dim=#8B8E96 faint=#6B6E76 border=#2E3038 error=#E5484D"
printf '\x89PNG\r\n\x1a\nxxxx' > "${T}/pic.png"; ln -s "${T}/pic.png" "${T}/link.png"; echo hi > "${T}/text.png"
export AVOLA_LOGIN_SYNC_ROOT=${T} PKEXEC_UID=0
/usr/libexec/avola-login-sync apply --picture "${T}/pic.png" ${C} font="Adwaita Sans"
grep -qx 'wallpaper=/var/lib/avola/login/wallpaper.png' "${T}/var/lib/avola/login/theme.conf.user"
grep -qx 'accent=#E6C15A' "${T}/var/lib/avola/login/theme.conf.user"
for bad in "apply --picture ${T}/link.png ${C}" "apply --picture ${T}/text.png ${C}" "apply ${C} wallpaper=/etc/shadow" \
           "apply ${C/accent=#E6C15A/accent=red}" "apply ${C} font=a;b"; do
    if /usr/libexec/avola-login-sync ${bad} 2>/dev/null; then echo "::error::avola-login-sync accepted: ${bad}"; exit 1; fi
done
if PKEXEC_UID=4242 /usr/libexec/avola-login-sync apply --picture "${T}/pic.png" ${C} 2>/dev/null; then
    echo "::error::avola-login-sync took a picture that isn't the caller's"; exit 1
fi
/usr/libexec/avola-login-sync reset
test ! -e "${T}/var/lib/avola/login/theme.conf.user" && test ! -e "${T}/var/lib/avola/login/wallpaper.png"
unset AVOLA_LOGIN_SYNC_ROOT PKEXEC_UID
rm -rf "${T}"

# The spin's lists for the first-boot / first-login helpers (since the PTLA-portal build: first
# boot = Flathub + Gear Lever only; the first-login list is empty – PTLA-portal offers the rest)
install -Dm644 "${LISTS}/flatpak.txt"     /usr/share/avola/flatpaks.txt
install -Dm644 "${LISTS}/first-login.txt" /usr/share/avola/first-login.txt
install -Dm644 "${LISTS}/spin.env"        /usr/share/avola/spin.env
rm -f /usr/share/avola/menu.txt

# Home installs (avola-app): PTLA-portal is the one place that offers them (Markus 2026-12-20) –
# no "… – click to install" entries in the menu any more, from the image or anyone else
chmod +x /usr/bin/avola-app
grep -l -E '^Exec=(/usr/bin/)?(avola|gladsheim)-app install' /usr/share/applications/*.desktop > /tmp/installers.txt || true
if [[ -s /tmp/installers.txt ]]; then cat /tmp/installers.txt; echo "::error::'click to install' menu entries left"; exit 1; fi
rm -f /tmp/installers.txt
/usr/bin/avola-app list > /tmp/avola-app-list
for app in claude-desktop vscode proton-pass proton-mail proton-authenticator sublime-text chatgpt; do
    grep -qx "${app}"$'\t-' /tmp/avola-app-list || { echo "::error::avola-app doesn't know ${app}"; exit 1; }
done
rm -f /tmp/avola-app-list
# Sublime Text: Sublime HQ's public key, fetched once here and checked against the fingerprint
# avola-app pins – avola-app then checks every download's signature against this copy (gpgv)
SUBLIME_FPR=$(sed -n 's/^SUBLIME_FPR=//p' /usr/bin/avola-app)
[[ ${SUBLIME_FPR} == *ADAE6AD28A8F901A ]]                       # Sublime HQ's key id, as gpg shows it
export GNUPGHOME=$(mktemp -d)
curl -fsSL --retry 3 -o /tmp/sublimehq-pub.gpg https://download.sublimetext.com/sublimehq-pub.gpg
gpg --batch --show-keys --with-colons /tmp/sublimehq-pub.gpg > /tmp/sublime-key.txt
awk -F: '$1 == "fpr"' /tmp/sublime-key.txt; grep '^uid' /tmp/sublime-key.txt | cut -d: -f10
grep -q "^fpr:::::::::${SUBLIME_FPR}:" /tmp/sublime-key.txt \
    || { echo "::error::Sublime HQ's key does not have the pinned fingerprint ${SUBLIME_FPR}"; exit 1; }
install -d /usr/share/avola/keys
gpg --batch --dearmor < /tmp/sublimehq-pub.gpg > /usr/share/avola/keys/sublimehq-pub.gpg
chmod 0644 /usr/share/avola/keys/sublimehq-pub.gpg
gpg --batch --show-keys --with-colons /usr/share/avola/keys/sublimehq-pub.gpg > /tmp/sublime-key.txt
grep -q "^fpr:::::::::${SUBLIME_FPR}:" /tmp/sublime-key.txt      # the copy avola-app uses
rm -rf "${GNUPGHOME}" /tmp/sublimehq-pub.gpg /tmp/sublime-key.txt; unset GNUPGHOME
command -v gpgv xz >/dev/null
# …and nothing of them in the image itself
for p in claude-desktop claude-desktop-unofficial code sublime-text chatgpt; do
    if rpm -q "${p}" >/dev/null 2>&1; then echo "::error::${p} must not be in the image"; exit 1; fi
done
# Proton's apps as home installs (claude/proton-apps-rpm-handover.md): avola-app unpacks Proton's
# rpm without root and checks it first – the tools it uses must be in every image.
for t in rpm rpm2cpio cpio sha512sum python3 curl; do
    command -v "${t}" >/dev/null || { echo "::error::avola-app needs ${t} for Proton's apps"; exit 1; }
done
/usr/bin/avola-app list > /tmp/avola-app-list      # not piped into grep -q (SIGPIPE, lessons-learned)
grep -qx $'proton-pass\t-' /tmp/avola-app-list && rm /tmp/avola-app-list
rpm -q --whatprovides 'libgtk-3.so.0()(64bit)' >/dev/null     # the requirement check works here
# Windows apps (apps/Windows Apps Support.md, dx): WinBoat calls the host's xfreerdp3 or xfreerdp
if grep -qx 'freerdp' "${LISTS}/rpm.txt"; then
    if command -v xfreerdp3 >/dev/null; then echo "FreeRDP: xfreerdp3"
    elif command -v xfreerdp >/dev/null; then echo "FreeRDP: xfreerdp"
    else echo "::error::freerdp is installed but has no xfreerdp3/xfreerdp for WinBoat"; exit 1; fi
    xfreerdp3 --version 2>/dev/null || xfreerdp --version 2>/dev/null || true
fi
# Proton VPN is in the image only where its note says so (TUXEDO/ROG dx); elsewhere no repo, no rpm
if ! grep -qx 'proton-vpn-gnome-desktop' "${LISTS}/rpm.txt"; then
    if rpm -q proton-vpn-gnome-desktop >/dev/null 2>&1 || compgen -G '/etc/yum.repos.d/*[Pp]roton*' >/dev/null; then
        echo "::error::Proton VPN must not be in this spin"; exit 1
    fi
fi

# --- /opt → /usr/lib/opt ----------------------------------------------------
# On atomic systems /opt -> /var/opt, and /var is NOT updated by image updates.
# Move everything RPMs put there into /usr and link it back at boot.
if [[ -d /var/opt ]] && [[ -n "$(ls -A /var/opt)" ]]; then
    mkdir -p /usr/lib/opt
    echo "d /var/opt 0755 root root -" > /usr/lib/tmpfiles.d/avola-opt.conf
    for dir in /var/opt/*; do
        name=$(basename "${dir}")
        mv "${dir}" "/usr/lib/opt/${name}"
        echo "L+ /var/opt/${name} - - - - /usr/lib/opt/${name}" >> /usr/lib/tmpfiles.d/avola-opt.conf
    done
    cat /usr/lib/tmpfiles.d/avola-opt.conf
    # SELinux: label /usr/lib/opt like /opt, or services there may not start
    # (Valhalla: TCC's tccd failed with "denied { entrypoint }" as lib_t)
    dnf5 -y install --setopt=install_weak_deps=False policycoreutils-python-utils
    semanage fcontext -a -e /opt /usr/lib/opt
fi

# --- TUXEDO services ----------------------------------------------------------
if [[ ${HARDWARE} == tuxedo ]]; then
    TCCD=/usr/lib/opt/tuxedo-control-center/resources/dist/tuxedo-control-center/data/service/tccd
    LABEL=$(matchpathcon -n "${TCCD}")
    echo "tccd will be labelled: ${LABEL}"
    if [[ "${LABEL}" == *":lib_t:"* ]]; then
        echo "::error::tccd would still be labelled lib_t – TCC service would not start"
        exit 1
    fi
    # TCC lives in /usr/lib/opt now, so rpm-ostree can't match it to its
    # package when rechunking; give it a layer of its own
    bash "${CTX}/build_files/component.sh" tuxedo-control-center /usr/lib/opt/tuxedo-control-center
    systemctl enable tccd.service tccd-sleep.service
fi

# --- Login screen -----------------------------------------------------------
# Fedora enables the display manager at install time, not in the image.
# Systems that arrive via `bootc switch` (e.g. from Valhalla COSMIC with its
# greeter) would otherwise boot to a text console. Fedora's KDE default since
# Fedora 44 is Plasma Login Manager; Avola OS KDE uses SDDM with its own theme
# instead (55-login.sh – Markus's choice 2026-12-08).
bash "${CTX}/build_files/check-desktop.sh"
systemctl enable --force sddm.service
systemctl set-default graphical.target
ls -l /etc/systemd/system/display-manager.service
DM=$(readlink /etc/systemd/system/display-manager.service)
[[ ${DM} == *sddm.service ]] || { echo "::error::display manager is ${DM}, not SDDM"; exit 1; }

# --- Language and keyboard ----------------------------------------------------
# English system language, German keyboard everywhere: console and disk
# password prompt (vconsole.conf), login screen (X11 config), new KDE users.
# Machines that already have their own (installer, localectl) keep it – /etc
# changes made on the machine win over the image's defaults.
echo 'LANG=en_US.UTF-8' > /etc/locale.conf
printf 'KEYMAP=de\nXKBLAYOUT=de\n' > /etc/vconsole.conf
mkdir -p /etc/X11/xorg.conf.d
cat > /etc/X11/xorg.conf.d/00-keyboard.conf <<'EOF'
# Avola OS default: German keyboard. Changed by Anaconda / localectl as usual.
Section "InputClass"
        Identifier "system-keyboard"
        MatchIsKeyboard "on"
        Option "XkbLayout" "de"
EndSection
EOF

# --- Services ---------------------------------------------------------------
# Flathub (unfiltered, full codecs) instead of Fedora's remote, plus the
# spin's Flatpaks – from a timer 2 minutes after boot, not as part of the boot
# (as a boot service it held the boot open while ~1 GB downloaded; boot test
# 2026-12-11). It repeats every 6 hours until it has succeeded for the list.
systemctl disable avola-flathub.service 2>/dev/null || true
systemctl enable avola-flathub.timer
[[ $(systemctl is-enabled avola-flathub.service 2>&1 || true) != enabled ]]
if [[ -f /usr/lib/systemd/system/flatpak-add-fedora-repos.service ]]; then
    systemctl mask flatpak-add-fedora-repos.service
fi
# Per-user setup at login (Claude Code CLI, …) for every user
systemctl --global enable avola-user-setup.service
systemctl --global enable avola-app-update.timer
# Dropbox ready to sign in (apps/Dropbox.md): its own program once per user, then the sidebars after the sign-in
if rpm -q nautilus-dropbox >/dev/null 2>&1; then
    systemctl --global enable avola-dropbox-download.service avola-dropbox-places.path
    [[ $(systemctl --global is-enabled avola-dropbox-download.service) == enabled ]]
    [[ $(systemctl --global is-enabled avola-dropbox-places.path) == enabled ]]
    grep -q 'avola-dropbox/dropbox-launcher' /usr/bin/dropbox
    test -x /usr/libexec/avola-dropbox/dropbox-launcher
    for n in xdg-open firefox thunderbird flatpak; do
        [[ $(realpath /usr/libexec/avola-dropbox/bin/${n}) == /usr/libexec/avola-dropbox/open-normal ]]
    done
fi
systemd-analyze verify /usr/lib/systemd/system/avola-flathub.service 2>&1 | grep -i 'avola-flathub' || true
# Automatic updates: download + stage in the background, applied on the next
# reboot you choose (never reboots on its own)
if [[ -f /etc/rpm-ostreed.conf ]] && grep -qE '^#?AutomaticUpdatePolicy=' /etc/rpm-ostreed.conf; then
    sed -i -E 's/^#?AutomaticUpdatePolicy=.*/AutomaticUpdatePolicy=stage/' /etc/rpm-ostreed.conf
else
    printf '[Daemon]\nAutomaticUpdatePolicy=stage\n' > /etc/rpm-ostreed.conf
fi
systemctl enable rpm-ostreed-automatic.timer

# --- Image signature policy -------------------------------------------------
# Every Avola OS KDE spin (spins/*.md) is signed with the same key, and every
# image trusts all of them – so switching spin (mini → dx) is checked too, not
# only updates of the same image. Per-image rules, not one for the whole
# ghcr.io/markus-peter namespace: Starhaven lives there with its own key.
# Overall default "reject", with an explicit "accept anything" per transport
# (scope "") so podman/toolbox/distrobox still pull any other image – the same
# behaviour as Fedora's default for them. Needed because bootc refuses
# --enforce-container-sigpolicy while the *overall* default is
# insecureAcceptAnything (it checks only that one line); with it, bootc records
# the image as ostree-image-signed. The per-spin sigstoreSigned rules are the
# more specific scope and win for our images either way (Markus, 2026-12-16).
IMAGE_VENDOR=${IMAGE_VENDOR,,}   # registry paths are lowercase
if [[ -f "${CTX}/cosign.pub" ]]; then
    KEY=/etc/pki/containers/avola.pub
    install -Dm644 "${CTX}/cosign.pub" "${KEY}"
    # The same key under its name before the Avola rename (2026-12-19), for a machine whose
    # policy.json was edited by hand and so keeps pointing at it. Remove with the transition.
    install -Dm644 "${CTX}/cosign.pub" /etc/pki/containers/gladsheim.pub
    rm -f /etc/containers/registries.d/gladsheim.yaml   # two files for the same images would clash
    mapfile -t SPINS < <(find "${CTX}/spins" -maxdepth 1 -name '*.md' -printf '%f\n' | sed 's/\.md$//' | sort)
    printf '%s\n' "${SPINS[@]}" | grep -qx "${IMAGE_NAME}"
    # Image rename Gladsheim → Avola OS (2026-12-18): images also trust the other
    # name of each spin, same key – so the one-time switch between old and new
    # name is signature-checked in both directions. Remove once every machine has
    # switched and the old packages are deleted.
    for s in "${SPINS[@]}"; do
        case ${s} in
            gladsheim-tuxedo-*)   SPINS+=("avola-os-kde-tuxedo-${s#gladsheim-tuxedo-}") ;;
            avola-os-kde-tuxedo-*) SPINS+=("gladsheim-tuxedo-${s#avola-os-kde-tuxedo-}") ;;
        esac
    done
    {
        echo "docker:"
        for s in "${SPINS[@]}"; do
            printf '  ghcr.io/%s/%s:\n    use-sigstore-attachments: true\n' "${IMAGE_VENDOR}" "${s,,}"
        done
    } > /etc/containers/registries.d/avola.yaml
    rm -f "/etc/containers/registries.d/${IMAGE_NAME}.yaml" "/etc/pki/containers/${IMAGE_NAME}.pub"
    POLICY=/etc/containers/policy.json
    command -v jq >/dev/null || dnf5 -y install --setopt=install_weak_deps=False jq
    if [[ ! -f "${POLICY}" ]]; then
        if [[ -f /usr/share/containers/policy.json ]]; then
            cp /usr/share/containers/policy.json "${POLICY}"
        else
            echo '{"default":[{"type":"insecureAcceptAnything"}],"transports":{"docker":{}}}' > "${POLICY}"
        fi
    fi
    for s in "${SPINS[@]}"; do
        jq --arg img "ghcr.io/${IMAGE_VENDOR}/${s,,}" --arg key "${KEY}" \
           '.transports.docker[$img] = [{"type":"sigstoreSigned","keyPath":$key,"signedIdentity":{"type":"matchRepository"}}]' \
           "${POLICY}" > /tmp/policy.json
        mv /tmp/policy.json "${POLICY}"
    done
    TRANSPORTS=(docker docker-daemon containers-storage oci oci-archive docker-archive dir sif tarball)
    jq --argjson t "$(printf '%s\n' "${TRANSPORTS[@]}" | jq -R . | jq -s .)" '
        .default = [{"type":"reject"}]
        | .transports = (.transports // {})
        | reduce $t[] as $tr (.; .transports[$tr] = ((.transports[$tr] // {}) | if has("") then . else . + {"": [{"type":"insecureAcceptAnything"}]} end))
        ' "${POLICY}" > /tmp/policy.json
    mv /tmp/policy.json "${POLICY}"
    chmod 644 "${POLICY}"
    echo "Signature rules for: ${SPINS[*]}"
    cat "${POLICY}"
    # Checks: strict overall default (bootc's --enforce check reads only this),
    # every spin signed, every transport podman/distrobox use still open
    jq -e '.default == [{"type":"reject"}]' "${POLICY}"
    for s in "${SPINS[@]}"; do
        jq -e --arg img "ghcr.io/${IMAGE_VENDOR}/${s,,}" '.transports.docker[$img][0].type == "sigstoreSigned"' "${POLICY}"
    done
    for tr in "${TRANSPORTS[@]}"; do
        jq -e --arg tr "${tr}" '.transports[$tr][""][0].type == "insecureAcceptAnything"' "${POLICY}" >/dev/null \
            || { echo "::error::policy.json: transport ${tr} has no open default"; exit 1; }
    done
    # A real pull of another public image must still work under this policy
    command -v skopeo >/dev/null || dnf5 -y install --setopt=install_weak_deps=False skopeo
    rm -rf /tmp/policy-test
    skopeo copy --retry-times 3 docker://quay.io/libpod/busybox:latest dir:/tmp/policy-test
    rm -rf /tmp/policy-test
fi

# --- No Fedora logos ---------------------------------------------------------
# Fedora's trademark guidelines: a derived system uses generic-logos (neutral
# artwork under the same file names) instead of fedora-logos. The desktop
# check proves the swap took nothing of KDE with it (no --allowerasing).
if rpm -q fedora-logos >/dev/null 2>&1; then
    dnf5 -y swap fedora-logos generic-logos
fi
rpm -q generic-logos
if rpm -q fedora-logos >/dev/null 2>&1; then
    echo "::error::fedora-logos is still installed"; exit 1
fi
bash "${CTX}/build_files/check-desktop.sh"

# --- os-release ---------------------------------------------------------------
# Avola OS (2026-12-18): NAME/ID are ours, ID_LIKE=fedora tells tools it is
# Fedora underneath; VERSION_ID stays Fedora's "45" (dnf takes $releasever from
# fedora-release, repos and toolbox use the Fedora version). VARIANT = the KDE
# edition. Fedora's trademark guidelines allow "based on Fedora" – it is in VERSION.
# What people read (boot menu, About): "Avola OS KDE 26.12.19 alpha" – made
# from the same date as the image tag 45.20261218, which stays the machine version
# (IMAGE_VERSION, promote, the switcher). A second build that day: 26.12.18.1.
echo "os-release from the base image:"; cat /usr/lib/os-release
MILESTONE=alpha
GVERSION=${IMAGE_VERSION:-dev}
if [[ ${GVERSION} =~ ^[0-9]+\.20([0-9]{2})([0-9]{2})([0-9]{2})(\.[0-9]+)?$ ]]; then
    SHOWN="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.${BASH_REMATCH[3]}${BASH_REMATCH[4]}"
else
    SHOWN=${GVERSION}
fi
sed -i -E \
    -e 's/^NAME=.*/NAME="Avola OS"/' \
    -e 's/^ID=.*/ID=avola/' \
    -e '/^ID_LIKE=/d' \
    -e '/^VARIANT=/d' -e '/^VARIANT_ID=/d' \
    -e "s/^PRETTY_NAME=.*/PRETTY_NAME=\"Avola OS KDE ${SHOWN} ${MILESTONE}\"/" \
    -e "s/^VERSION=.*/VERSION=\"${SHOWN} ${MILESTONE} (KDE, based on Fedora 45)\"/" \
    -e '/^IMAGE_VERSION=/d' \
    -e 's/^LOGO=.*/LOGO=avola-os/' \
    -e 's#^HOME_URL=.*#HOME_URL="https://github.com/Markus-Peter/Avola-OS-KDE"#' \
    -e 's#^DOCUMENTATION_URL=.*#DOCUMENTATION_URL="https://github.com/Markus-Peter/Avola-OS-KDE"#' \
    -e 's#^SUPPORT_URL=.*#SUPPORT_URL="https://github.com/Markus-Peter/Avola-OS-KDE/issues"#' \
    -e 's#^BUG_REPORT_URL=.*#BUG_REPORT_URL="https://github.com/Markus-Peter/Avola-OS-KDE/issues"#' \
    -e '/^REDHAT_/d' \
    -e 's/^DEFAULT_HOSTNAME=.*/DEFAULT_HOSTNAME="avola"/' \
    /usr/lib/os-release
sed -i '/^ID=avola$/a ID_LIKE=fedora' /usr/lib/os-release
{
    echo 'VARIANT="KDE"'
    echo 'VARIANT_ID=kde'
    echo "IMAGE_VERSION=\"${GVERSION}\""
    echo "IMAGE_NAME=\"${IMAGE_NAME}\""
} >> /usr/lib/os-release
cat /usr/lib/os-release
grep -qx 'NAME="Avola OS"' /usr/lib/os-release
grep -qx 'ID=avola' /usr/lib/os-release
grep -qx 'ID_LIKE=fedora' /usr/lib/os-release
grep -qx 'VERSION_ID=45' /usr/lib/os-release
grep -qx 'VARIANT_ID=kde' /usr/lib/os-release
grep -qx "PRETTY_NAME=\"Avola OS KDE ${SHOWN} ${MILESTONE}\"" /usr/lib/os-release
grep -qx "IMAGE_VERSION=\"${GVERSION}\"" /usr/lib/os-release
[[ $(grep -c '^ID=' /usr/lib/os-release) == 1 ]]
grep -qx 'LOGO=avola-os' /usr/lib/os-release
grep -qx 'DEFAULT_HOSTNAME="avola"' /usr/lib/os-release
# dnf must still see Fedora 45 (from fedora-release, not from ID)
rpm -q fedora-release-common
[[ $(rpm -E %fedora) == 45 ]]
# toolbox picks its container from os-release's ID – tell it to keep using
# Fedora 45 (toolbox's own setting, /etc/containers/toolbox.conf)
mkdir -p /etc/containers
printf '[general]\ndistro = "fedora"\nrelease = "45"\n' > /etc/containers/toolbox.conf
test -f /usr/share/icons/hicolor/256x256/apps/avola-os.png   # the About page's logo (placed by 40-look.sh)

# --- tmpfiles: no rules for /home, /srv, /root (next-build.md, VM 2026-12-16) --------------
# On image systems they are links into /var, so these rules only print "already exists and
# is not a directory" on every boot. Comment them out (as Starhaven's bootc-rootfs.sh does);
# the check below fails the build if upstream adds them again somewhere else.
for f in /usr/lib/tmpfiles.d/*.conf; do
    if grep -qE '^[A-Za-z]+[!+^=~-]*[[:space:]]+/(home|srv|root)/?[[:space:]]' "${f}"; then
        echo "tmpfiles: commenting out in ${f}:"
        grep -nE '^[A-Za-z]+[!+^=~-]*[[:space:]]+/(home|srv|root)/?[[:space:]]' "${f}"
        sed -i -E 's@^([A-Za-z]+[!+^=~-]*[[:space:]]+/(home|srv|root)/?[[:space:]].*)$@# Avola OS: link into /var on image systems – \1@' "${f}"
    fi
done
if systemd-tmpfiles --cat-config 2>/dev/null | grep -E '^[A-Za-z]+[!+^=~-]*[[:space:]]+/(home|srv|root)/?[[:space:]]'; then
    echo "::error::tmpfiles still has rules for /home, /srv or /root (above)"; exit 1
fi

# --- Qt tools on PATH (VM 2026-12-16): xdg-mime calls `qtpaths` (and some scripts `qdbus`),
# which Fedora ships only in /usr/lib64/qt6/bin – so registering an app for a file type failed
# ("qtpaths: command not found", seen when avola-app installed Claude Desktop)
for t in qtpaths qdbus; do
    if ! command -v "${t}" >/dev/null; then
        for src in /usr/lib64/qt6/bin/${t} /usr/bin/${t}6 /usr/lib64/qt6/bin/${t}6; do
            if [[ -x ${src} ]]; then ln -sf "${src}" "/usr/bin/${t}"; echo "linked /usr/bin/${t} -> ${src}"; break; fi
        done
    fi
done
command -v qtpaths

# --- grub-boot-success (user unit) can't write the GRUB env on a read-only /boot -------------
# Only effect: GRUB's menu auto-hide doesn't learn about successful boots. Masked so it doesn't
# fail at every login (next-build.md item 4).
for u in grub-boot-success.service grub-boot-success.timer; do
    if [[ -e /usr/lib/systemd/user/${u} ]]; then
        systemctl --global mask "${u}"
        echo "masked (user): ${u}"
    fi
done

# --- Cleanup ----------------------------------------------------------------
bash "${CTX}/build_files/check-desktop.sh"
dnf5 clean all
rm -rf /var/log/dnf5* /var/lib/dnf /tmp/* || true

# Secure Boot helper + Avola's public driver key (2026-12-23)
bash -n /usr/bin/avola-secureboot
test -x /usr/bin/avola-secureboot
openssl x509 -inform DER -in /usr/share/avola/keys/avola-mok.der -noout -subject | grep -q 'Avola OS kernel module signing key'

# virt-manager (dx): no automatic hand-over of newly plugged USB devices to a running VM
# (Markus 2026-12-24) – the stick vanished from host and VM. A default only: the user's own
# virt-manager setting wins; Virtual Machine → Redirect USB device still works.
if rpm -q virt-manager >/dev/null 2>&1; then
    printf '[org.virt-manager.virt-manager.console]\nauto-redirect=false\n' \
        > /usr/share/glib-2.0/schemas/90_avola-virt-manager.gschema.override
    glib-compile-schemas /usr/share/glib-2.0/schemas
    v=$(GSETTINGS_BACKEND=memory gsettings get org.virt-manager.virt-manager.console auto-redirect)
    echo "virt-manager auto-redirect default: ${v}"
    [[ ${v} == false ]] || { echo "::error::virt-manager still hands new USB devices to VMs (${v})"; exit 1; }
fi

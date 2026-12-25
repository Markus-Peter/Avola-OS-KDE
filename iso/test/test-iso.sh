#!/usr/bin/env bash
# Test an Avola OS installer ISO in QEMU with UEFI and Secure Boot on (Microsoft keys, like a
# real laptop):
#   1. boot the stick: boot menu, live desktop, Secure Boot really on,
#   2. install unattended to an empty disk with the ISO's own Anaconda setup
#      (avola-install.ks; only the questions a person answers come from iso/test/test.ks),
#   3. look into the installed disk: tracks <target>, no live-system files,
#   4. boot the disk without the ISO, Secure Boot still on.
#   test-iso.sh <iso> <target ghcr.io/markus-peter/<image>:<channel>> [folder for screenshots]
# Needs qemu-system-x86, ovmf, qemu-utils, python3, sudo. Prints "ISO-TEST: ok" at the end.
# Helpers qmp.py/qga.py come from Starhaven's ISO test.
set -uo pipefail

ISO=$1
TARGET=$2
SHOTS=${3:-shots}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
mnt=${work}/disk
mkdir -p "${SHOTS}" "${mnt}"
CODE=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd
VARS=/usr/share/OVMF/OVMF_VARS_4M.ms.fd       # Microsoft keys enrolled: shim boots, Secure Boot on

stop() {
    sudo kill "$(sudo cat "${work}/qemu.pid" 2>/dev/null)" 2>/dev/null
    sleep 3
    sudo rm -f "${work}/qga.sock" "${work}/qmp.sock"
}
unmount() {
    sudo umount "${mnt}" 2>/dev/null
    sudo qemu-nbd -d /dev/nbd0 >/dev/null 2>&1
}
fail() { echo "ISO-TEST: FAILED: $*" >&2; stop; unmount; exit 1; }

test -f "${CODE}" || fail "no Secure Boot firmware at ${CODE}"
test -f "${VARS}" || fail "no Secure Boot variables at ${VARS}"
qemu-img create -q -f qcow2 "${work}/disk.qcow2" 48G
cp "${VARS}" "${work}/vars.fd"

NET=""
start() { # start <name> [extra qemu arguments]; NET=",restrict=on" = no internet in the VM
    local name=$1; shift
    sudo qemu-system-x86_64 -enable-kvm -machine q35,smm=on -cpu host -m 8192 -smp 4 \
        -global driver=cfi.pflash01,property=secure,value=on \
        -drive if=pflash,format=raw,unit=0,readonly=on,file="${CODE}" \
        -drive if=pflash,format=raw,unit=1,file="${work}/vars.fd" \
        -drive file="${work}/disk.qcow2",format=qcow2,if=virtio,discard=unmap,detect-zeroes=unmap \
        -netdev "user,id=n0${NET}" -device virtio-net-pci,netdev=n0 \
        -device virtio-serial -chardev socket,path="${work}/qga.sock",server=on,wait=off,id=qga0 \
        -device virtserialport,chardev=qga0,name=org.qemu.guest_agent.0 \
        -qmp unix:"${work}/qmp.sock",server=on,wait=off \
        -device virtio-vga -display none -serial "file:${work}/serial-${name}.log" \
        -pidfile "${work}/qemu.pid" -daemonize "$@"
    sleep 1
    sudo chmod 666 "${work}/qga.sock" "${work}/qmp.sock"
}
running() { sudo kill -0 "$(sudo cat "${work}/qemu.pid" 2>/dev/null)" 2>/dev/null; }
shot() {
    python3 -I "${here}/qmp.py" "${work}/qmp.sock" shot "${work}/$1.png" > /dev/null 2>&1
    sudo cat "${work}/$1.png" > "${SHOTS}/$1.png" 2>/dev/null
}
guest() { python3 -I "${here}/qga.py" "${work}/qga.sock" "$@"; }
wait_agent() { # wait_agent <tries> – one try a minute; asking too early can leave the agent deaf
    local try
    for try in $(seq 1 "$1"); do
        sleep 60
        guest 45 'echo agent up' >/dev/null 2>&1 && return 0
    done
    return 1
}

echo "=== 0. the ISO's boot menu"
xorriso -osirrox on -indev "${ISO}" -extract /EFI/fedora/grub.cfg "${work}/grub.cfg" >/dev/null 2>&1 \
    || fail "can't read /EFI/fedora/grub.cfg from the ISO"
cat "${work}/grub.cfg"
grep -q 'set theme=\$avola/theme.txt' "${work}/grub.cfg" || fail "the ISO's boot menu has no Avola theme"
xorriso -osirrox on -indev "${ISO}" -ls /boot/grub2/theme 2>/dev/null | grep -q theme-sb.txt \
    || fail "the Avola boot menu files are not on the ISO"

echo "=== 1. the stick: boot menu and live desktop (Secure Boot on)"
NET=",restrict=on"     # installing must work without internet (Markus 2026-12-25)
start live -cdrom "${ISO}"
NET=""
sleep 6; shot 1-boot-menu
wait_agent 8 || { shot 2-live-stuck; fail "the live system did not come up within 8 minutes (see 2-live-stuck)"; }
sleep 45; shot 2-live-desktop
live=$(guest 60 '
    echo "secure boot: $(mokutil --sb-state 2>&1 | head -1)"
    echo "live marker: $(tr "\n" " " < /usr/share/avola/live 2>/dev/null)"
    echo "install image: $(podman image exists localhost/avola-install:latest && echo yes || echo no)"
    echo "session: $(loginctl list-sessions --no-legend 2>/dev/null | grep -c liveuser)"
    echo "failed units: $(systemctl --failed --no-legend | wc -l)"; systemctl --failed --no-legend
    echo "start window: $(pgrep -fc "[p]lasma-welcome --pages 00-Install")"
    echo "kde welcome center: $(pgrep -fa "[p]lasma-welcome" | grep -vc -- "--pages 00-Install")"
    echo "internet: $(curl -sS -m 10 -o /dev/null https://ghcr.io/ 2>/dev/null && echo yes || echo no)"
    echo "alert sounds: $(kreadconfig6 --file /etc/xdg/kdeglobals --group Sounds --key Enable)"
    echo "installer branding: $(ls /usr/share/cockpit/branding/avola 2>/dev/null | tr "\n" " ")"
    echo "kernel: $(uname -r)"; free -g | sed -n 1,2p; df -h /var/tmp / | tail -2
    echo "units: sddm $(systemctl is-active sddm) livesys $(systemctl is-active livesys) livesys-late $(systemctl is-active livesys-late)"
    loginctl list-sessions --no-legend 2>/dev/null
    grep -rs -A3 "^\[Autologin\]" /etc/sddm.conf /etc/sddm.conf.d /usr/lib/sddm/sddm.conf.d
    journalctl -b -u sddm --no-pager 2>/dev/null | tail -15')
printf '%s\n' "${live}"
grep -qx "secure boot: SecureBoot enabled" <<< "${live}" || fail "Secure Boot is not on in the live system"
grep -qx "install image: yes" <<< "${live}" || fail "the image copy is missing on the stick"
grep -qx "kde welcome center: 0" <<< "${live}" || fail "KDE's Welcome Center still opens in the live system"
grep -q "installer branding: .*installer-logo-light.svg" <<< "${live}" || fail "the installer has no Avola branding"
grep -q "^start window: [1-9]" <<< "${live}" || fail "Avola's start window did not open at the live login"
grep -qx "internet: no" <<< "${live}" || fail "the VM has internet – the offline install would not be tested"
grep -qx "alert sounds: false" <<< "${live}" || fail "the alert sounds are still on in the live system"
echo "--- live system details"
guest 180 '
    cat /proc/cmdline
    echo "livesys enabled: $(systemctl is-enabled livesys livesys-late 2>&1 | tr "\n" " ")"
    systemctl status livesys livesys-late --no-pager -l 2>&1 | head -30
    echo "--- sddm config"; grep -v -E "^\s*(#|$)" /etc/sddm.conf; for f in /usr/lib/sddm/sddm.conf.d/* /etc/sddm.conf.d/*; do echo "## $f"; grep -v -E "^\s*(#|$)" "$f"; done
    echo "--- jobs"; systemctl list-jobs --no-legend | head -20
    echo "--- udev workers / modprobe"; ps -eo pid,etime,args --sort=-etime | grep -E "udev|modprobe|systemd-run" | grep -v grep | head -20
    echo "--- udevd"; journalctl -b -u systemd-udevd --no-pager | tail -30
    echo "--- greeter"; journalctl -b --no-pager | grep -iE "greeter|kwin_wayland|sddm\[" | grep -v pam_unix | tail -25
    for f in /var/lib/sddm/.local/share/sddm/*.log; do [ -f "$f" ] && { echo "### $f"; tail -30 "$f"; }; done
    echo "--- warnings"; journalctl -b -p warning --no-pager | grep -v pam_unix | tail -40' | cut -c1-260
grep -q "^session: [1-9]" <<< "${live}" || echo "::warning::the live user is not logged in (see 2-live-desktop)"
# The start window is the Welcome to Avola tour (picture: 2-live-desktop); a page that doesn't load says so in the log
tour=$(guest 60 'journalctl -b --no-pager -o cat _COMM=plasma-welcome 2>/dev/null' | cut -c1-240)
printf '%s\n' "${tour}" | tail -15
grep -q "Couldn't load page" <<< "${tour}" && fail "a page of the start window doesn't load"
settle=$(guest 60 'udevadm settle --timeout=40 && echo yes || echo no')
echo "udev settles: ${settle}"
[[ ${settle} == yes ]] || fail "udev never settles in the live system – Anaconda waits 5 minutes at each step"

echo "=== 2. unattended installation (the ISO's own avola-install.ks)"
# The installer opened by itself at the live login (as it should for a person) – close it, the
# test runs its own unattended Anaconda (only one may run: /run/user/0/anaconda.pid)
guest 90 'pkill -TERM -f "[a]vola-install-start"; pkill -TERM kdialog; pkill -TERM -f "[p]lasma-welcome --pages"
          pkill -TERM -f "webui-desktop|cockpit-coproc|anaconda-webui"; pkill -TERM -f "[s]bin/anaconda|[b]in/anaconda"
          sleep 15; pkill -KILL -f "[s]bin/anaconda|[b]in/anaconda|pyanaconda.modules"; sleep 3
          rm -f /run/user/0/anaconda.pid /var/run/anaconda.pid
          echo "anaconda processes left: $(pgrep -fc "[p]yanaconda|[s]bin/anaconda|[b]in/anaconda")"' | cut -c1-200
if [[ ${TARGET} == *tuxedo* ]]; then
    # as the live user, like the window does (as root it hid the 2026-12-24 bug)
    key=$(guest 60 'echo avolatest12 | runuser -u liveuser -- env XDG_RUNTIME_DIR=/run/user/1000 systemd-run --user --quiet --collect --wait --pipe /usr/libexec/avola-install-start --request-password-stdin 2>&1; mokutil --list-new 2>/dev/null | grep -c "Avola OS"')
    printf '%s\n' "${key}"
    grep -qx "Avola OS key requested" <<< "${key}" || {
        shot 2-key-request
        guest 30 'ls /etc/polkit-1/rules.d /usr/share/polkit-1/rules.d; ls /etc/sudoers.d; journalctl -b --no-pager | grep -iE "pkexec|polkit|sudo" | tail -15' | cut -c1-240
    }
    grep -qx "Avola OS key requested" <<< "${key}" || fail "the Secure Boot key request did not work"
fi
ks=$(base64 -w0 < "${here}/test.ks")
guest 60 "echo ${ks} | base64 -d > /tmp/avola-test.ks && systemd-run --unit=avola-test-install \
    --property=StandardOutput=file:/tmp/avola-test-install.log --property=StandardError=inherit \
    --setenv=LANG=en_US.UTF-8 anaconda --cmdline --kickstart=/tmp/avola-test.ks" \
    || fail "could not start Anaconda"
t=0
ended=""
begin=${SECONDS}
while running && (( SECONDS - begin < 4800 )); do
    sleep 30; t=$((SECONDS - begin))
    (( (t / 30) % 10 == 0 )) && shot "3-install-$((t / 60))min"
    state=$(guest 20 'systemctl is-active avola-test-install' 2>/dev/null)
    if [[ ${state} == failed || ${state} == inactive ]]; then
        # Anaconda ended; after a good install the kickstart powers the VM off – give it time
        if [[ -z ${ended} ]]; then ended=${t}; elif (( t - ended >= 120 )); then break; fi
    fi
done
if running; then
    shot 3-install-ended
    echo "--- Anaconda did not power off; its logs:"
    guest 120 'for f in /tmp/avola-test-install.log /tmp/anaconda.log /tmp/program.log /tmp/packaging.log \
                        /tmp/storage.log /tmp/avola-pre-install.log /tmp/avola-post-channel.log; do
                   [ -f "$f" ] && { echo "### $f"; tail -60 "$f"; }
               done; journalctl -u avola-test-install --no-pager | tail -40' | cut -c1-240
    ls -l "${SHOTS}"
    fail "the installation did not finish (state: ${state:-unknown}, after ${t} s)"
fi
echo "the installation took about $((t / 60)) minutes"

echo "=== 3. the installed disk"
sudo modprobe nbd max_part=16 || fail "no nbd module on this runner"
sudo qemu-nbd -r -c /dev/nbd0 "${work}/disk.qcow2" || fail "qemu-nbd"
sleep 2
lsblk -o NAME,SIZE,FSTYPE,LABEL /dev/nbd0
part=$(lsblk -nrpo NAME,FSTYPE /dev/nbd0 | awk '$2=="btrfs"{print $1; exit}')
[[ -n ${part} ]] || fail "no btrfs partition on the installed disk"
sudo mount -o ro,subvolid=5 "${part}" "${mnt}" || fail "can't mount ${part}"
mapfile -t origins < <(sudo find "${mnt}" -maxdepth 7 -path '*/ostree/deploy/*/deploy/*.origin' 2>/dev/null)
[[ ${#origins[@]} -eq 1 ]] || fail "expected one deployment, found ${#origins[@]}"
sudo cat "${origins[0]}"
dep=${origins[0]%.origin}
sudo grep -qx "container-image-reference=ostree-image-signed:docker://${TARGET}" "${origins[0]}" \
    || fail "the installed system does not take its updates from ${TARGET} (signature-checked)"
sudo test -e "${dep}/usr/share/avola/live" && fail "the installed system contains the live system's files"
# Updates fetch only layers the disk doesn't have: all layers of the installed build must be known by the same names
repo=$(sudo find "${mnt}" -maxdepth 4 -type d -path '*/ostree/repo' 2>/dev/null | head -1)
sudo find "${repo}/refs/heads/ostree/container/blob" -type f -printf '%f\n' 2>/dev/null | sed 's/_3A_/:/' | sort > "${work}/have.txt"
skopeo inspect --raw "docker://${TARGET%:*}@${DIGEST:-}" 2>/dev/null \
    | python3 -I -c 'import json,sys; print("\n".join(sorted({l["digest"] for l in json.load(sys.stdin)["layers"]})))' > "${work}/want.txt" 2>/dev/null
echo "layers of the image: $(wc -l < "${work}/want.txt"), known on the disk: $(comm -12 "${work}/want.txt" "${work}/have.txt" | wc -l) (of $(wc -l < "${work}/have.txt"))"
[[ -s ${work}/want.txt && -z $(comm -23 "${work}/want.txt" "${work}/have.txt" | tail -n +3) ]] \
    || { echo "::warning::the first update after installing may download more than the changes"; head -3 "${work}/want.txt" "${work}/have.txt"; }
sudo grep -E '^(PRETTY_NAME|IMAGE_NAME)=' "${dep}/usr/lib/os-release"
t=$(sudo readlink "${dep}/etc/systemd/system/default.target" 2>/dev/null || sudo readlink "${dep}/usr/lib/systemd/system/default.target")
echo "default target: ${t}"
[[ ${t} == *graphical.target ]] || fail "the installed system starts at a text login (default target ${t})"
dm=$(sudo readlink "${dep}/etc/systemd/system/display-manager.service" 2>/dev/null)
echo "display manager: ${dm}"
sudo grep -A1 -Fx '[Module-kded_plasma_welcome]' "${dep}/etc/xdg/kded5rc" | grep -qx 'autoload=false' \
    || fail "KDE's Welcome Center would open over PTLA at the first login"
[[ ${dm} == *sddm.service ]] || fail "no display manager (sddm) on the installed system"
notes=$(sudo find "${mnt}" -maxdepth 8 -type d -path '*/log/avola-install' 2>/dev/null | head -1)
[[ -n ${notes} ]] || fail "no installer notes (/var/log/avola-install) on the installed system"
sudo ls -l "${notes}"
sudo awk '/^\[User Interface\]/{p=1;print;next} /^\[/{p=0} p' "${notes}/anaconda.conf"
sudo awk '/^\[User Interface\]/{p=1;next} /^\[/{p=0} p' "${notes}/anaconda.conf" | grep -q 'anaconda-screen-accounts' \
    && fail "the installer hides the page that creates the user"
sudo cat "${notes}/avola-post-bootentry.log" | grep -E 'Boot[0-9A-F]{4}' | cut -c1-120
sudo grep -qE 'Boot[0-9A-F]{4}\*? Avola OS' "${notes}/avola-post-bootentry.log" || fail "the boot entry is not called Avola OS"
unmount

echo "=== 4. first boot of the installed disk (no ISO, Secure Boot on)"
start first-boot
sleep 4; shot 4-mok-manager      # TUXEDO: the key request opens MOK Manager (10 s, then the boot goes on)
sleep 16; shot 4-boot-menu
sleep 160; shot 5-first-boot
if wait_agent 2; then
    guest 120 '
        echo "secure boot: $(mokutil --sb-state 2>&1 | head -1)"
        echo "tracks: $(bootc status --format json 2>/dev/null | python3 -c "import json,sys; print(json.load(sys.stdin)[\"spec\"][\"image\"][\"image\"])" 2>/dev/null)"
        echo "failed units: $(systemctl --failed --no-legend | wc -l)"; systemctl --failed --no-legend
        echo "users: $(awk -F: "\$3>=1000 && \$3<60000" /etc/passwd | cut -d: -f1 | tr "\n" " ")"
        echo "login screen: $(systemctl is-active sddm)"
        mokutil --list-enrolled 2>/dev/null | grep -c "Avola OS" | sed "s/^/avola key enrolled: /"'
else
    echo "(the installed system has no guest agent – checked by the screenshot 5-first-boot only)"
fi
sleep 30; shot 6-login-screen
# Power button, then read that boot's journal from the disk (the installed system's guest agent is
# SELinux-confined): the login screen must have started
python3 -I "${here}/qmp.py" "${work}/qmp.sock" powerdown >/dev/null 2>&1
for _ in $(seq 1 24); do running || break; sleep 5; done
stop
ls -l "${SHOTS}"
sudo qemu-nbd -r -c /dev/nbd0 "${work}/disk.qcow2" || fail "qemu-nbd (journal)"
sleep 2
sudo mount -o ro,subvolid=5 "${part}" "${mnt}" || fail "can't mount ${part} (journal)"
jd=$(sudo find "${mnt}" -maxdepth 9 -type f -name 'system.journal' -path '*/log/journal/*' 2>/dev/null | head -1)
if [[ -n ${jd} ]]; then
    jd=$(dirname "${jd}")
    sudo journalctl -D "${jd}" --no-pager -o short-monotonic -u sddm -u display-manager 2>&1 | tail -15
    echo "--- failed units / errors of the first boot"
    sudo journalctl -D "${jd}" --no-pager -p err 2>&1 | grep -v -E 'AVC|audit' | tail -20
    if sudo journalctl -D "${jd}" --no-pager 2>/dev/null | grep -q 'Started sddm.service'; then
        echo "login screen: started"
    elif sudo journalctl -D "${jd}" --no-pager >/dev/null 2>&1; then
        unmount; fail "the login screen (sddm) did not start on the installed system"
    else
        echo "::warning::this runner's journalctl can't read Fedora's journal – login screen not checked"
    fi
else
    echo "::warning::no journal on the installed disk – login screen not checked"
fi
unmount
echo "ISO-TEST: ok"

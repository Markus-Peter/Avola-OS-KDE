#!/usr/bin/bash
# KDE's Welcome Center (Markus 2026-12-24): it opened at the first login on top of PTLA-portal and said
# "Welcome to Fedora!". Used by 40-look.sh (image) and iso/build-live.sh (live system).
#   1. it no longer opens by itself, neither at the first login nor after Plasma updates – KDE's own
#      switch for background services (kded5rc – kded6 still uses that name; System Settings → Background Services turns it on again)
#   2. opened by hand from the menu, it shows Avola's icon and an Avola text instead of Fedora's
set -euo pipefail
so=$(find /usr/lib64/qt6/plugins/kf6/kded -maxdepth 1 -name '*plasma*welcome*.so' 2>/dev/null | sort | head -n1)
if [[ -z ${so} ]]; then
    if rpm -q plasma-welcome >/dev/null 2>&1; then
        echo "::error::plasma-welcome is installed, but its start-up module is not where it was"; exit 1
    fi
    echo "KDE's Welcome Center is not in this image"; exit 0
fi
module=$(basename "${so}" .so)
kwriteconfig6 --file /etc/xdg/kded5rc --group "Module-${module}" --key autoload false
grep -A1 -Fx "[Module-${module}]" /etc/xdg/kded5rc > /tmp/kded-welcome.txt
grep -qx 'autoload=false' /tmp/kded-welcome.txt
rm -f /tmp/kded-welcome.txt
chmod 644 /etc/xdg/kded5rc
echo "Welcome Center: ${module} no longer starts at the login"

W=/usr/share/applications/org.kde.plasma-welcome.desktop
grep -q '^Icon=' "${W}" || { echo "::error::${W} has no Icon= line any more"; exit 1; }
sed -i 's/^Icon=.*/Icon=avola-os/' "${W}"
grep -qx 'Icon=avola-os' "${W}"

install -d /usr/share/plasma/plasma-welcome
cat > /usr/share/plasma/plasma-welcome/intro-customization.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Welcome to Avola OS!
Name[de]=Willkommen bei Avola OS!
Icon=avola-os
Comment=A Vault Of Lovely Apps
EOF
chmod 644 /usr/share/plasma/plasma-welcome/intro-customization.desktop

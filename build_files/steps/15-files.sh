#!/usr/bin/bash
# File manager: Nautilus as the default (Markus, 2026-12-10), Dolphin also
# installed (2026-12-17). Nautilus comes with
# thumbnails for pictures, videos and PDFs, Space-bar previews (Sushi), phones
# (MTP) and Windows shares (SMB). File search: GNOME's LocalSearch for
# Nautilus; KDE's Baloo stays installed (Plasma needs its libraries) but is
# switched off – one indexer, not two.
# Runs after 05-codecs.sh: video thumbnails use the full ffmpeg.
set -euxo pipefail

# --- Dolphin stays as a second file manager -------------------------------------------
# Removed on 2026-12-10, back on 2026-12-17 (Markus: "small and useful").
# Nautilus remains the default for folders (kde-mimeapps.list below); Dolphin
# is in the menu. Its search works without Baloo (plain search, no index).
dnf5 -y install --setopt=install_weak_deps=False dolphin ffmpegthumbs kdegraphics-thumbnailers
rpm -q dolphin ffmpegthumbs kdegraphics-thumbnailers

# --- Dropbox in both file managers (apps/Dropbox.md, Markus 2026-12-19) ----------------------
# The packages come from the app list (10-packages.sh). Dolphin: its Dropbox plugin is switched
# on through Dolphin's own setting (KDE first): [VersionControl] enabledPlugins in dolphinrc,
# default for every user from /etc/xdg (a user's own choice in Dolphin wins). Git stays on too.
if rpm -q dolphin-plugins >/dev/null 2>&1; then
    find /usr/lib64/qt6/plugins -name 'fileviewdropboxplugin.so' > /tmp/dropbox-plugin.txt
    grep -q . /tmp/dropbox-plugin.txt || { echo "::error::dolphin-plugins has no Dropbox plugin"; exit 1; }
    cat /tmp/dropbox-plugin.txt; rm -f /tmp/dropbox-plugin.txt
    kwriteconfig6 --file /etc/xdg/dolphinrc --group VersionControl --key enabledPlugins "Dropbox,Git"
    [[ $(kreadconfig6 --file /etc/xdg/dolphinrc --group VersionControl --key enabledPlugins) == "Dropbox,Git" ]]
fi
if rpm -q nautilus-dropbox >/dev/null 2>&1; then
    rpm -q dropbox
    find /usr/lib64/nautilus/extensions-4 -name '*dropbox*.so' > /tmp/dropbox-ext.txt
    grep -q . /tmp/dropbox-ext.txt || { echo "::error::nautilus-dropbox has no Nautilus 4 extension"; exit 1; }
    cat /tmp/dropbox-ext.txt; rm -f /tmp/dropbox-ext.txt
    # the Dropbox program is downloaded per user on first start – never part of the image
    test ! -e /usr/lib64/dropbox-dist && test ! -e /opt/dropbox
    # Dropbox is ready to sign in (Markus 2026-12-25; until then PTLA-portal installed it): our /usr/bin/dropbox gives it
    # the real home folder and starts the package's launcher; avola-dropbox-download fetches Dropbox's own program once
    # per user (enabled in 60-system.sh). The menu entry stays visible.
    D=/usr/libexec/avola-dropbox
    install -d "${D}/bin"
    head -c 200 /usr/bin/dropbox | grep -aq python      # the package's launcher, not ours
    mv /usr/bin/dropbox "${D}/dropbox-launcher"
    install -m 0755 "${CTX}/system_files/usr/bin/dropbox" /usr/bin/dropbox
    install -m 0755 "${CTX}/system_files${D}/open-normal" "${D}/open-normal"
    for n in xdg-open firefox thunderbird flatpak; do ln -s ../open-normal "${D}/bin/${n}"; done
    rpm -q python3-gpg                                    # the launcher checks Dropbox's signature with it
    grep -q 'def update' "${D}/dropbox-launcher"         # what avola-dropbox-download calls
    test -f /usr/share/applications/dropbox.desktop
    if grep -qix 'NoDisplay=true' /usr/share/applications/dropbox.desktop; then echo "::error::Dropbox is hidden in the menu"; exit 1; fi
    # an autostart entry of the package would open the sign-in window for everyone
    rpm -ql dropbox nautilus-dropbox > /tmp/dropbox-desktop.txt
    if grep '^/etc/xdg/autostart/' /tmp/dropbox-desktop.txt; then echo "::error::Dropbox would start by itself for every user"; exit 1; fi
    rm -f /tmp/dropbox-desktop.txt
fi

# --- Nautilus and its helpers ---------------------------------------------------------
dnf5 -y install --setopt=install_weak_deps=False \
    nautilus \
    sushi \
    localsearch \
    gvfs gvfs-mtp gvfs-smb \
    glycin-thumbnailer \
    ffmpegthumbnailer \
    papers-thumbnailer
rpm -q nautilus sushi localsearch gvfs-mtp gvfs-smb glycin-thumbnailer ffmpegthumbnailer papers-thumbnailer

# Thumbnails must exist for the common types, or Nautilus shows plain icons
# (Valhalla check). Output to files first: `| grep -q` with pipefail can fail.
cat /usr/share/thumbnailers/*.thumbnailer > /tmp/thumbnailers
for mime in image/png image/jpeg video/mp4 video/x-matroska application/pdf; do
    grep -q "${mime}" /tmp/thumbnailers || { echo "::error::no thumbnailer for ${mime}"; exit 1; }
done
rm -f /tmp/thumbnailers

# --- Nautilus is the file manager ----------------------------------------------------
# Folders, "show in folder", USB sticks … open Nautilus. /etc/xdg comes before
# the defaults in /usr/share, kde-mimeapps.list is the one Plasma reads first.
for f in /etc/xdg/kde-mimeapps.list /etc/xdg/mimeapps.list; do
    kwriteconfig6 --file "${f}" --group "Default Applications" --key inode/directory org.gnome.Nautilus.desktop
    kwriteconfig6 --file "${f}" --group "Added Associations" --key inode/directory org.gnome.Nautilus.desktop
done
grep -n inode/directory /etc/xdg/kde-mimeapps.list /etc/xdg/mimeapps.list
test -f /usr/share/applications/org.gnome.Nautilus.desktop
# "Show in folder" from other apps goes through this D-Bus name
grep -rlq 'org.freedesktop.FileManager1' /usr/share/dbus-1/services/ \
    || { echo "::error::no org.freedesktop.FileManager1 service (Nautilus)"; exit 1; }

# --- Search: LocalSearch on, Baloo off ------------------------------------------------
# Baloo off for every user (they can switch it on again in System Settings →
# Search → File Search).
kwriteconfig6 --file /etc/xdg/baloofilerc --group "Basic Settings" --key "Indexing-Enabled" false
cat /etc/xdg/baloofilerc
# LocalSearch's indexer normally starts with a GNOME session only – start it
# with Plasma too, so Nautilus finds files right away (it also starts on demand).
unit=$(find /usr/lib/systemd/user -maxdepth 1 -name 'localsearch*.service' ! -name '*@*' | sort | head -n1)
if [[ -n ${unit} ]]; then
    install -d /usr/lib/systemd/user/plasma-workspace.target.wants
    ln -sf "../$(basename "${unit}")" "/usr/lib/systemd/user/plasma-workspace.target.wants/$(basename "${unit}")"
    echo "LocalSearch starts with Plasma: $(basename "${unit}")"
else
    echo "::warning::no LocalSearch user unit found – it will only start when Nautilus asks for it"
fi

# The desktop must still be complete (SDDM comes later, in 55-login.sh)
CHECK_DESKTOP_SKIP="sddm" bash "${CTX}/build_files/check-desktop.sh"

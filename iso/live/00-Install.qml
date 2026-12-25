// First page of the "Welcome to Avola" tour in the live system only (Markus 2026-12-25): the tour itself is the
// start window. iso/build-live.sh puts it next to the tour's own pages; avola-install-start --welcome opens it.
// Closing the window (or "Skip") = look around first.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.welcome as Welcome

Welcome.Page {
    id: page
    heading: "Welcome to Avola OS"
    readonly property string tagline: "A Vault Of Lovely Apps".split(" ").map(w => w[0] === w[0].toLowerCase() ? w
        : "<font color='" + Kirigami.Theme.highlightColor + "'><b>" + w[0] + "</b></font>" + w.slice(1)).join(" ")
    description: tagline + "<br><br>You are running Avola OS from the USB stick. Nothing on this computer has been changed."
        + "<br><br><b>Next</b> shows what Avola brings. To look around by yourself, just close this window: "
        + "<b>Install Avola OS</b> is in the app menu too."

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing * 2

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Image {
                anchors.centerIn: parent
                height: Math.round(Math.min(parent.height, parent.width, Kirigami.Units.gridUnit * 12))
                width: height
                sourceSize: Qt.size(width, height)
                fillMode: Image.PreserveAspectFit
                source: "file:///usr/share/avola/installer/start-"
                    + (Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark ? "dark" : "light") + ".svg"
            }
        }

        QQC2.Button {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            text: "Install Avola OS"
            icon.name: "avola-installer"
            highlighted: true
            onClicked: Welcome.Utils.launchApp("liveinst")
        }
    }
}

// Last page of the "Welcome to Avola" tour in the live system only (Markus 2026-12-25): whoever clicked through
// the tour can install from here, without going back to the first page (00-Install.qml).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.welcome as Welcome

Welcome.Page {
    id: page
    heading: "Ready to install?"
    description: "That was the tour. You choose the disk on the next pages; until then, nothing on this computer is changed."
        + "<br><br>Not yet? <b>Finish</b> closes this window and you can look around. <b>Install Avola OS</b> is in the app menu too."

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

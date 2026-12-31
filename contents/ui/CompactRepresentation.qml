import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    Layout.preferredWidth: layout.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.preferredHeight: layout.implicitHeight + Kirigami.Units.smallSpacing
    Layout.minimumWidth: Layout.preferredWidth
    Layout.minimumHeight: Layout.preferredHeight

    hoverEnabled: true
    onClicked: root.expanded = !root.expanded

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "utilities-energy-monitor"
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            active: compact.containsMouse
            opacity: tuyaData.online ? 1.0 : 0.4
        }

        PlasmaComponents.Label {
            text: tuyaData.hasData ? (tuyaData.fmt(tuyaData.powerW, 1) + " W") : "—"
            font.pixelSize: Kirigami.Units.gridUnit * 0.8
            font.bold: tuyaData.switchOn
        }

        Rectangle {
            visible: tuyaData.hasData
            width: Kirigami.Units.smallSpacing
            height: width
            radius: width / 2
            color: tuyaData.switchOn ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
        }
    }
}

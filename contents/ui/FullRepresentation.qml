import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    Layout.minimumWidth: Kirigami.Units.gridUnit * 19
    Layout.minimumHeight: Kirigami.Units.gridUnit * 17
    Layout.preferredWidth: Layout.minimumWidth
    Layout.preferredHeight: Layout.minimumHeight
    Layout.maximumWidth: Kirigami.Units.gridUnit * 36
    Layout.maximumHeight: Kirigami.Units.gridUnit * 28

    component StatCell: ColumnLayout {
        id: cell
        property string caption: ""
        property string value: ""
        property string detail: ""

        spacing: 0

        PlasmaComponents.Label {
            text: cell.caption
            font.pixelSize: Kirigami.Units.gridUnit * 0.75
            opacity: 0.65
            Layout.alignment: Qt.AlignHCenter
        }
        PlasmaComponents.Label {
            text: cell.value
            font.pixelSize: Kirigami.Units.gridUnit * 1.05
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }
        PlasmaComponents.Label {
            text: cell.detail
            font.pixelSize: Kirigami.Units.gridUnit * 0.7
            opacity: 0.6
            Layout.alignment: Qt.AlignHCenter
        }
    }

    header: PlasmaExtras.PlasmoidHeading {

        contentHeight: headerRow.implicitHeight
        position: PlasmaComponents.ToolBar.Header

        RowLayout {
            id: headerRow
            anchors.fill: parent

            Kirigami.Icon {
                source: "utilities-energy-monitor"
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaExtras.Heading {
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.fillWidth: true
                text: Plasmoid.title
                level: 2
                elide: Text.ElideRight
            }

            PlasmaComponents.ToolButton {
                icon.name: "view-refresh-symbolic"
                text: i18n("Odśwież")
                display: PlasmaComponents.ToolButton.IconOnly
                enabled: !tuyaData.loading

                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                PlasmaComponents.ToolTip.visible: hovered

                onClicked: tuyaData.refresh()
            }

            PlasmaComponents.ToolButton {
                icon.name: "configure-symbolic"
                text: Plasmoid.internalAction("configure").text
                display: PlasmaComponents.ToolButton.IconOnly

                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                PlasmaComponents.ToolTip.visible: hovered

                onClicked: Plasmoid.internalAction("configure").trigger()
            }
        }
    }

    footer: PlasmaExtras.PlasmoidHeading {

        contentHeight: footerRow.implicitHeight
        position: PlasmaComponents.ToolBar.Footer

        RowLayout {
            id: footerRow
            anchors.fill: parent

            PlasmaComponents.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Kirigami.Units.gridUnit * 0.75
                opacity: 0.6
                visible: tuyaData.hasData
                text: {
                    if (!tuyaData.online) {
                        return i18n("Offline — %1", tuyaData.error.length > 0 ? tuyaData.error : i18n("brak kontaktu z gniazdkiem"));
                    }
                    return i18n("Aktualizacja: %1", Qt.formatDateTime(tuyaData.lastUpdated, "HH:mm:ss"));
                }
            }

            PlasmaComponents.Label {
                visible: tuyaData.hasData && tuyaData.fault > 0
                color: Kirigami.Theme.negativeTextColor
                font.pixelSize: Kirigami.Units.gridUnit * 0.75
                text: i18n("Fault: %1", tuyaData.fault)
            }
        }
    }

    // Stan: brak danych / błąd backendu
    ColumnLayout {
        anchors.centerIn: parent
        visible: !tuyaData.hasData
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            visible: tuyaData.error.length === 0
            running: visible
        }

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            visible: tuyaData.error.length > 0
            source: "network-disconnect"
            implicitWidth: Kirigami.Units.iconSizes.large
            implicitHeight: Kirigami.Units.iconSizes.large
            opacity: 0.6
        }

        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: Kirigami.Units.gridUnit * 15
            visible: tuyaData.error.length > 0
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            color: Kirigami.Theme.negativeTextColor
            text: tuyaData.error
        }

        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: Kirigami.Units.gridUnit * 15
            visible: tuyaData.error.length > 0
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.65
            text: i18n("Uruchom backend: systemctl --user start tuyaplugd")
        }
    }

    // Stan: dane
    Flickable {
        id: flick
        anchors.fill: parent
        visible: tuyaData.hasData

        clip: true
        contentWidth: width
        contentHeight: contentCol.implicitHeight + Kirigami.Units.largeSpacing
        interactive: contentHeight > height

        ColumnLayout {
            id: contentCol
            x: Kirigami.Units.smallSpacing
            width: flick.width - Kirigami.Units.smallSpacing * 2
            spacing: Kirigami.Units.smallSpacing

            // Moc chwilowa + przełącznik
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing

                ColumnLayout {
                    spacing: 0

                    PlasmaComponents.Label {
                        text: i18n("MOC CHWILOWA")
                        font.pixelSize: Kirigami.Units.gridUnit * 0.7
                        opacity: 0.6
                    }

                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            text: tuyaData.fmt(tuyaData.powerW, 1)
                            font.pixelSize: Kirigami.Units.gridUnit * 1.9
                            font.bold: true
                        }

                        PlasmaComponents.Label {
                            text: "W"
                            font.pixelSize: Kirigami.Units.gridUnit * 0.95
                            opacity: 0.7
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: Kirigami.Units.gridUnit * 0.35
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                ColumnLayout {
                    spacing: 0

                    PlasmaComponents.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: tuyaData.switchOn ? i18n("Włączone") : i18n("Wyłączone")
                        font.pixelSize: Kirigami.Units.gridUnit * 0.75
                        opacity: 0.7
                    }

                    PlasmaComponents.Switch {
                        id: switchButton
                        checked: tuyaData.switchOn
                        enabled: tuyaData.online
                        onToggled: tuyaData.setSwitch(checked)
                    }
                }
            }

            // Statystyki
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                StatCell {
                    caption: i18n("Napięcie")
                    value: tuyaData.fmt(tuyaData.voltageV, 1) + " V"
                    detail: i18n("sieć 230 V")
                }
                StatCell {
                    caption: i18n("Prąd")
                    value: tuyaData.fmt(tuyaData.currentMa, 0) + " mA"
                    detail: tuyaData.fmt(tuyaData.currentMa / 1000, 2) + " A"
                }
                StatCell {
                    caption: i18n("Licznik energii")
                    value: tuyaData.fmt(tuyaData.energyKwh, 3) + " kWh"
                    detail: tuyaData.pricePerKwh > 0
                        ? (tuyaData.fmt(tuyaData.costTotal, 2) + " zł")
                        : i18n("skala 0–50000 kWh")
                }
            }

            // Wykres mocy
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing / 2

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        font.pixelSize: Kirigami.Units.gridUnit * 0.75
                        opacity: 0.65
                        text: i18n("Moc — ostatnie %1 min", tuyaData.chartMinutes)
                    }

                    PlasmaComponents.Label {
                        font.pixelSize: Kirigami.Units.gridUnit * 0.7
                        opacity: 0.55
                        text: tuyaData.history.length > 1
                            ? i18n("śr. %1 W · maks. %2 W",
                                   tuyaData.fmt(tuyaData.histAvg, 1),
                                   tuyaData.fmt(tuyaData.histMax, 1))
                            : i18n("zbieram dane…")
                    }
                }

                Item {
                    id: chartArea
                    // wykres + pasek na podpisy osi czasu pod nim
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 3.0

                    property int hoverIdx: -1
                    readonly property var hist: tuyaData.history

                    onHistChanged: powerChart.requestPaint()

                    readonly property real chartHeight: height - Kirigami.Units.gridUnit * 0.9

                    Canvas {
                        id: powerChart
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: chartArea.chartHeight

                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            var hist = chartArea.hist;
                            var n = hist ? hist.length : 0;
                            var padX = 2;
                            var padY = 5;
                            var w = width - padX * 2;
                            var h = height - padY * 2;

                            var c = Kirigami.Theme.textColor;

                            // linia bazowa
                            ctx.beginPath();
                            ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.18);
                            ctx.lineWidth = 1;
                            ctx.moveTo(padX, padY + h);
                            ctx.lineTo(padX + w, padY + h);
                            ctx.stroke();

                            if (n < 2) {
                                return;
                            }

                            var t0 = hist[0][0];
                            var t1 = hist[n - 1][0];
                            var span = Math.max(1, t1 - t0);
                            var maxV = 0;
                            for (var i = 0; i < n; ++i) {
                                if (hist[i][1] > maxV) maxV = hist[i][1];
                            }
                            var top = Math.max(1, maxV * 1.15);

                            function px(i) { return padX + ((hist[i][0] - t0) / span) * w; }
                            function py(v) { return padY + h - (v / top) * h; }

                            // wypełnienie pod linią
                            ctx.beginPath();
                            ctx.moveTo(px(0), padY + h);
                            for (i = 0; i < n; ++i) {
                                ctx.lineTo(px(i), py(hist[i][1]));
                            }
                            ctx.lineTo(px(n - 1), padY + h);
                            ctx.closePath();
                            ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.12);
                            ctx.fill();

                            // linia mocy
                            ctx.beginPath();
                            ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.85);
                            ctx.lineWidth = 1.5;
                            for (i = 0; i < n; ++i) {
                                if (i === 0) {
                                    ctx.moveTo(px(i), py(hist[i][1]));
                                } else {
                                    ctx.lineTo(px(i), py(hist[i][1]));
                                }
                            }
                            ctx.stroke();

                            // punkt końcowy
                            ctx.beginPath();
                            ctx.fillStyle = Kirigami.Theme.highlightColor;
                            ctx.arc(px(n - 1), py(hist[n - 1][1]), 2.5, 0, Math.PI * 2);
                            ctx.fill();

                            // podświetlenie pod kursorem
                            var hi = chartArea.hoverIdx;
                            if (hi >= 0 && hi < n) {
                                ctx.beginPath();
                                ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.35);
                                ctx.lineWidth = 1;
                                ctx.moveTo(px(hi), padY);
                                ctx.lineTo(px(hi), padY + h);
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.fillStyle = Kirigami.Theme.highlightColor;
                                ctx.arc(px(hi), py(hist[hi][1]), 3, 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }
                    }

                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.top: powerChart.bottom
                        anchors.leftMargin: 2
                        anchors.rightMargin: 2

                        PlasmaComponents.Label {
                            font.pixelSize: Kirigami.Units.gridUnit * 0.62
                            opacity: 0.5
                            text: chartArea.hist.length > 1
                                ? Qt.formatTime(new Date(chartArea.hist[0][0]), "HH:mm")
                                : ""
                        }
                        Item { Layout.fillWidth: true }
                        PlasmaComponents.Label {
                            font.pixelSize: Kirigami.Units.gridUnit * 0.62
                            opacity: 0.5
                            text: chartArea.hist.length > 1
                                ? Qt.formatTime(new Date(chartArea.hist[chartArea.hist.length - 1][0]), "HH:mm")
                                : ""
                        }
                    }

                    MouseArea {
                        anchors.fill: powerChart
                        hoverEnabled: true

                        function pick(mx) {
                            var hist = chartArea.hist;
                            var n = hist ? hist.length : 0;
                            if (n < 2) return -1;
                            var padX = 2;
                            var w = width - padX * 2;
                            var t0 = hist[0][0];
                            var t1 = hist[n - 1][0];
                            var t = t0 + ((mx - padX) / Math.max(1, w)) * (t1 - t0);
                            var best = 0;
                            var bestD = Math.abs(hist[0][0] - t);
                            for (var i = 1; i < n; ++i) {
                                var d = Math.abs(hist[i][0] - t);
                                if (d < bestD) { bestD = d; best = i; }
                            }
                            return best;
                        }

                        onPositionChanged: function(mouse) {
                            chartArea.hoverIdx = pick(mouse.x);
                            powerChart.requestPaint();
                        }

                        onExited: {
                            chartArea.hoverIdx = -1;
                            powerChart.requestPaint();
                        }

                        PlasmaComponents.ToolTip {
                            id: chartTip
                            visible: chartArea.hoverIdx >= 0
                            delay: 0
                            text: {
                                var hi = chartArea.hoverIdx;
                                var hist = chartArea.hist;
                                if (hi < 0 || !hist || hi >= hist.length) return "";
                                var d = new Date(hist[hi][0]);
                                return i18n("%1 — %2 W",
                                            Qt.formatTime(d, "HH:mm:ss"),
                                            tuyaData.fmt(hist[hi][1], 1));
                            }
                        }
                    }
                }
            }

            // Szczegóły urządzenia
            PlasmaComponents.Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: Kirigami.Units.gridUnit * 0.7
                opacity: 0.55
                text: i18n("relay: %1 · switch_inching: %2 · countdown: %3 s · fault: %4",
                           tuyaData.relayStatus,
                           tuyaData.switchInching,
                           tuyaData.countdownS,
                           tuyaData.fault)
            }
        }
    }
}

import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root

    TuyaData {
        id: tuyaData
        endpoint: Plasmoid.configuration.endpoint
        refreshSeconds: Plasmoid.configuration.refreshSeconds
        chartMinutes: Plasmoid.configuration.chartMinutes
    }

    Component.onCompleted: {
        console.warn("[TuyaPlug] widget załadowany; endpoint:", tuyaData.endpoint);
    }

    Plasmoid.title: i18n("Tuya Plug")
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground

    toolTipMainText: i18n("Tuya Plug")
    toolTipSubText: {
        if (!tuyaData.hasData) {
            return tuyaData.error.length > 0 ? tuyaData.error : i18n("Ładowanie…");
        }
        return i18n("%1 W · %2 V · %3 mA\n%4 kWh — %5",
                    tuyaData.fmt(tuyaData.powerW, 1),
                    tuyaData.fmt(tuyaData.voltageV, 1),
                    Math.round(tuyaData.currentMa),
                    tuyaData.fmt(tuyaData.energyKwh, 3),
                    tuyaData.switchOn ? i18n("włączone") : i18n("wyłączone"));
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Odśwież teraz")
            icon.name: "view-refresh-symbolic"
            onTriggered: tuyaData.refresh()
        },
        PlasmaCore.Action {
            text: tuyaData.switchOn ? i18n("Wyłącz gniazdko") : i18n("Włącz gniazdko")
            icon.name: tuyaData.switchOn ? "media-playback-stop-symbolic" : "media-playback-start-symbolic"
            onTriggered: tuyaData.setSwitch(!tuyaData.switchOn)
        }
    ]

    preferredRepresentation: fullRepresentation
    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
}

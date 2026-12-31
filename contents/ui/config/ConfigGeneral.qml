import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {

    property string cfg_endpoint
    property string cfg_endpointDefault
    property int cfg_refreshSeconds
    property int cfg_refreshSecondsDefault
    property int cfg_chartMinutes
    property int cfg_chartMinutesDefault

    Kirigami.FormLayout {

        QQC2.TextField {
            id: endpointField
            Kirigami.FormData.label: i18n("Adres backendu:")
            placeholderText: "http://127.0.0.1:8787"
            text: cfg_endpoint
            onTextChanged: cfg_endpoint = text.trim()
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Odświeżaj co:")

            QQC2.SpinBox {
                id: refreshSpin
                from: 1
                to: 120
                stepSize: 1
                value: cfg_refreshSeconds
                onValueChanged: cfg_refreshSeconds = value
            }

            QQC2.Label {
                text: i18n("s")
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Okno wykresu:")

            QQC2.SpinBox {
                id: chartSpin
                from: 5
                to: 1440
                stepSize: 5
                value: cfg_chartMinutes
                onValueChanged: cfg_chartMinutes = value
            }

            QQC2.Label {
                text: i18n("min")
            }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.Label {
            Kirigami.FormData.label: i18n("Info:")
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.disabledTextColor
            text: i18n("Widget rozmawia z lokalnym backendem tuyaplugd (helper/tuyaplugd.py), który trzyma połączenie z gniazdkiem Tuya (WiFi, port 6668) i udostępnia dane pod adresem z powyższego pola. Konfiguracja gniazdka (IP, device ID, local key) jest w ~/.config/tuyaplug-plasmoid/config.json.")
        }
    }
}

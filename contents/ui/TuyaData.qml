import QtQuick

/*
    Model danych widgetu Tuya Plug.

    Rozmawia z lokalnym backendem (helper/tuyaplugd.py), który trzyma
    połączenie z gniazdkiem Tuya (protokół lokalny, port 6668) i serwuje JSON:

        GET  /status?minutes=60   -> pomiary + historia mocy
        POST /switch {"on":true}  -> włącz/wyłącz
*/

Item {
    id: td

    // Konfiguracja (bindowana z main.qml)
    property string endpoint: "http://127.0.0.1:8787"
    property int refreshSeconds: 5
    property int chartMinutes: 60

    // ----- Stan publiczny -----
    property bool hasData: false
    property bool online: false
    property string error: ""
    property date lastUpdated: new Date(0)
    property var status: ({})
    property var history: []

    readonly property bool switchOn: status !== null && status["switch_on"] === true
    readonly property real powerW: num(status ? status.power_w : 0)
    readonly property real voltageV: num(status ? status.voltage_v : 0)
    readonly property real currentMa: num(status ? status.current_ma : 0)
    readonly property real energyKwh: num(status ? status.energy_kwh : 0)
    readonly property int countdownS: num(status ? status.countdown_s : 0)
    readonly property int fault: num(status ? status.fault : 0)
    readonly property string relayStatus: (status && status.relay_status !== undefined) ? String(status.relay_status) : "—"
    readonly property string switchInching: (status && status.switch_inching !== undefined) ? String(status.switch_inching) : "—"
    readonly property real pricePerKwh: num(status ? status.price_per_kwh : 0)
    readonly property real costTotal: energyKwh * pricePerKwh

    readonly property real histMax: {
        var m = 0;
        for (var i = 0; i < history.length; ++i) {
            if (history[i][1] > m) m = history[i][1];
        }
        return m;
    }
    readonly property real histAvg: {
        if (history.length === 0) return 0;
        var s = 0;
        for (var i = 0; i < history.length; ++i) s += history[i][1];
        return s / history.length;
    }

    Timer {
        id: pollTimer
        interval: Math.max(1, td.refreshSeconds) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: td.refresh()
    }

    // Po akcji (switch) odśwież szybciej niż zwykły poll.
    Timer {
        id: quickTimer
        interval: 700
        repeat: false
        onTriggered: td.refresh()
    }

    onEndpointChanged: refresh()

    // ----- Zapytania -----

    function refresh() {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            if (xhr.status === 200) {
                try {
                    var j = JSON.parse(xhr.responseText);
                    td.status = j;
                    td.history = j.history || [];
                    td.online = j.online === true;
                    td.error = j.error || "";
                    // „są dane” = jest choć jeden znany pomiar (także zapisany na dysku
                    // stan sprzed restartu backendu); same zera z pustego {} nie liczą się.
                    td.hasData = (j.online === true) || (j.power_w !== undefined);
                    td.lastUpdated = new Date();
                } catch (e) {
                    td.error = "Błąd odpowiedzi backendu: " + e;
                }
            } else {
                td.online = false;
                td.error = xhr.status === 0
                    ? i18n("Brak połączenia z backendem (%1)", td.endpoint)
                    : i18n("Backend odpowiedział HTTP %1", xhr.status);
            }
        };
        xhr.open("GET", td.endpoint + "/status?minutes=" + td.chartMinutes);
        xhr.send();
    }

    function setSwitch(on) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                quickTimer.restart();
            }
        };
        xhr.open("POST", td.endpoint + "/switch");
        xhr.setRequestHeader("Content-Type", "application/json");
        xhr.send(JSON.stringify({ "on": on }));
    }

    // ----- Pomocnicze -----

    function num(v) {
        if (v === null || v === undefined) {
            return 0;
        }
        var n = Number(v);
        return isNaN(n) ? 0 : n;
    }

    function fmt(v, digits) {
        var n = Number(v);
        if (isNaN(n)) {
            return "—";
        }
        return n.toFixed(digits === undefined ? 1 : digits).replace(".", ",");
    }
}

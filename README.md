# TuyaPlugPlasmoid

[github.com/snufkinfrommoominsvalley/TuyaPlugPlasmoid](https://github.com/snufkinfrommoominsvalley/TuyaPlugPlasmoid)

Widget **Plazmy 6** pokazujący na pulpicie stan gniazdka **Tuya T34-Smart Plug+**:
moc chwilową, napięcie, prąd, licznik energii i wykres zużycia.

Siostrzany projekt do [OpenRouterPlasmoid](../OpenRouterPlasmoid) — ta sama struktura i styl.

## Funkcje

- **Moc chwilowa** (duża liczba) + **przełącznik ON/OFF** (bezpośrednio z widgetu)
- **Statystyki**: napięcie, prąd, licznik energii (kWh), średnia i maksymalna moc w oknie, countdown
- **Wykres mocy** (Canvas): historia z ostatnich N minut, hover pokazuje godzinę i waty
- Kompaktowa reprezentacja do panelu: ikona + moc + kropka stanu
- Tooltip z najważniejszymi liczbami, menu kontekstowe („Odśwież teraz”, „Włącz/Wyłącz gniazdko”)
- Automatyczne odświeżanie (domyślnie co 2 s) i okno wykresu (domyślnie 60 min)
- Obsługa braku sieci / offline gniazdka (czerwony komunikat, ostatnie dane zostają)

## Jak to działa

```
plasmoid (QML)  ──HTTP──>  tuyaplugd (Python, 127.0.0.1:8787)  ──Tuya lokalnie (TCP 6668)──>  gniazdko
```

- `helper/tuyaplugd.py` — mały demon: trzyma połączenie z gniazdkiem (biblioteka
  [tinytuya](https://github.com/jasonacox/tinytuya), protokół lokalny Tuya v3.4,
  port 6668), co `poll_seconds` czyta DP i trzyma historię mocy (zapisywaną na dysk:
  `~/.local/share/tuyaplug-plasmoid/history.json`, przetrwa restart).
  Udostępnia JSON:
  - `GET /status?minutes=60` → `{switch_on, power_w, voltage_v, current_ma, energy_kwh, countdown_s, fault, relay_status, history, ...}`
  - `POST /switch {"on": true}` → włącza/wyłącza
  - `GET /health`
- `contents/ui/TuyaData.qml` — model danych widgetu: XHR do backendu co N sekund
- `contents/ui/FullRepresentation.qml` — karta z wykresem, `CompactRepresentation.qml` — panel

## Wymagania

- KDE Plasma 6.x
- Python 3 + `tinytuya` (`pip install --user tinytuya`)
- Gniazdko Tuya w tej samej sieci lokalnej + jego **device ID, local key, IP**
  (z chmury Tuya: iot.tuya.com → Devices → Device details; albo z `tinytuya wizard`)

## Instalacja

```bash
git clone https://github.com/snufkinfrommoominsvalley/TuyaPlugPlasmoid.git
cd TuyaPlugPlasmoid
./install.sh
```

Skrypt: kopiuje plasmoid do `~/.local/share/plasma/plasmoids/org.pjoter.tuyaplug`,
instaluje backend do `~/.local/bin/tuyaplugd.py`, tworzy plik konfiguracyjny
`~/.config/tuyaplug-plasmoid/config.json` (jeśli go nie ma) i włącza usługę
systemd użytkownika `tuyaplugd.service`.

Potem: prawy klik na pulpicie → **Dodaj widgety** → **Tuya Plug**.

Konfiguracja backendu (`~/.config/tuyaplug-plasmoid/config.json`):

```json
{
    "device_id": "bfc3a2fd6b4b14857feyse",
    "local_key": "…",
    "address": "192.168.8.45",
    "version": 3.4,
    "poll_seconds": 2,
    "http_port": 8787,
    "price_per_kwh": 0.0,
    "history_hours": 24
}
```

`price_per_kwh` (zł) — opcjonalne; jeśli > 0, widget pokaże też koszt zużytej energii.

## Dev

```bash
dev/reload.sh     # synchronizuje pliki, restartuje backend + plasmashell
systemctl --user status tuyaplugd
journalctl --user -u tuyaplugd -f
python3 helper/tuyaplugd.py --once     # jeden odczyt i wyjście (do debugowania)
```

## Mapa DP (T34-Smart Plug+, product_id m4jtkjc43ltrilru)

| DP | pole | skala |
|---|---|---|
| 1 | switch | bool |
| 9 | countdown | s |
| 20 | add_ele (licznik) | /1000 → kWh |
| 21 | cur_current | mA |
| 22 | cur_power | /10 → W |
| 23 | cur_voltage | /10 → V |
| 24 | test_bit | — |
| 29 | fault | — |
| 38 | relay_status | enum |
| 42/43 | random_time / cycle_time | string |
| 44 | switch_inching | string |

## Struktura

```
metadata.json                          — metadane pakietu (id: org.pjoter.tuyaplug)
contents/config/main.xml               — schemat konfiguracji widgetu (endpoint, odświeżanie, okno wykresu)
contents/config/config.qml             — kategorie stron konfiguracji
contents/ui/main.qml                   — korzeń widgetu (reprezentacje, tooltip, akcje)
contents/ui/TuyaData.qml               — model danych (XHR do backendu)
contents/ui/FullRepresentation.qml     — pełna karta: moc, statystyki, wykres
contents/ui/CompactRepresentation.qml   — reprezentacja pod panel
contents/ui/config/ConfigGeneral.qml   — strona ustawień
helper/tuyaplugd.py                    — backend (tinytuya + HTTP na 127.0.0.1)
install.sh                             — instalator
dev/reload.sh                          — dev-loop (restart plasmashell + backendu)
```

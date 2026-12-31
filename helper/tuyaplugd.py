#!/usr/bin/env python3
"""
tuyaplugd — mały backend HTTP dla plasmoida Tuya Plug.

Trzyma połączenie z gniazdkiem Tuya (protokół lokalny, port 6668) i serwuje
JSON na 127.0.0.1 — widget nie musi znać żadnych kluczy.

Konfiguracja: ~/.config/tuyaplug-plasmoid/config.json

{
  "device_id": "bfc3a2...",       # z chmury Tuya (Device ID)
  "local_key": "Jq@t...",          # z chmury Tuya (Local Key)
  "address": "192.168.8.45",       # IP gniazdka w sieci lokalnej
  "version": 3.4,                  # wersja protokołu Tuya (3.1 / 3.3 / 3.4 / 3.5)
  "poll_seconds": 5,               # co ile czytać stan
  "http_port": 8787,
  "price_per_kwh": 0.0             # opcjonalnie: cena kWh w zł (do pokazania kosztu)
}

Endpointy:
  GET  /status?minutes=60    -> najnowsze pomiary + historia mocy
  GET  /health               -> {"ok": true}
  POST /switch {"on": true}  -> włącz / wyłącz gniazdko

Uruchomienie:  python3 tuyaplugd.py  (albo systemd --user tuyaplugd.service)
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import threading
import time
from collections import deque

HISTORY_PATH = os.environ.get(
    "TUYAPLUG_HISTORY",
    os.path.expanduser("~/.local/share/tuyaplug-plasmoid/history.json"),
)
LAST_PATH = os.environ.get(
    "TUYAPLUG_LAST",
    os.path.expanduser("~/.local/share/tuyaplug-plasmoid/last.json"),
)
_last_saved = 0.0
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

try:
    import tinytuya
except ImportError:
    sys.exit("Brak modułu tinytuya. Zainstaluj:  pip install --user tinytuya")

CONFIG_PATH = os.environ.get(
    "TUYAPLUG_CONFIG",
    os.path.expanduser("~/.config/tuyaplug-plasmoid/config.json"),
)

DEFAULTS = {
    "device_id": "",
    "local_key": "",
    "address": "",
    "version": 3.4,
    "poll_seconds": 5,
    "http_port": 8787,
    "price_per_kwh": 0.0,
    "history_hours": 24,
}

LOCK = threading.Lock()          # chroni STATE / HISTORY
DEV_LOCK = threading.Lock()      # chroni wywołania do urządzenia

STATE = {
    "online": False,
    "error": None,
    "last_ok": None,
    "data": {},
}

HISTORY = deque()                 # (ts_ms, power_w)
CONFIG = dict(DEFAULTS)
DEVICE = None


# --------------------------------------------------------------------------
# Konfiguracja
# --------------------------------------------------------------------------

def load_config(path: str) -> dict:
    cfg = dict(DEFAULTS)
    if os.path.exists(path):
        with open(path, "r", encoding="utf-8") as f:
            cfg.update(json.load(f))
    else:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(cfg, f, indent=4)
        try:
            os.chmod(path, 0o600)
        except OSError:
            pass
        print(f"[tuyaplugd] zapisano domyślną konfigurację: {path} — uzupełnij device_id/local_key/address",
              file=sys.stderr)
    return cfg


def make_device(cfg: dict):
    d = tinytuya.OutletDevice(cfg["device_id"], cfg["address"], cfg["local_key"])
    d.set_version(float(cfg["version"]))
    d.set_socketTimeout(3)
    try:
        d.set_socketRetryLimit(1)
        d.set_socketRetryDelay(1)
    except Exception:
        pass
    return d


# --------------------------------------------------------------------------
# Odczyt / zapis stanu gniazdka
# --------------------------------------------------------------------------

def _num(v, default=0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def parse_dps(dps: dict) -> dict:
    """T34-Smart Plug+ (product_id m4jtkjc43ltrilru) — mapa DP."""
    dps = dps or {}
    return {
        "switch_on": bool(dps.get("1", False)),
        "countdown_s": int(_num(dps.get("9"), 0)),
        "energy_kwh": round(_num(dps.get("20"), 0) / 1000.0, 3),   # scale 3
        "current_ma": int(_num(dps.get("21"), 0)),
        "power_w": round(_num(dps.get("22"), 0) / 10.0, 1),        # scale 1
        "voltage_v": round(_num(dps.get("23"), 0) / 10.0, 1),      # scale 1
        "test_bit": dps.get("24"),
        "fault": int(_num(dps.get("29"), 0)),
        "relay_status": dps.get("38"),
        "random_time": dps.get("42"),
        "cycle_time": dps.get("43"),
        "switch_inching": dps.get("44"),
    }


def poll_once() -> bool:
    """Jeden odczyt stanu. Zwraca True, gdy się udało."""
    global DEVICE
    try:
        with DEV_LOCK:
            st = DEVICE.status()
        if not isinstance(st, dict):
            raise RuntimeError("brak odpowiedzi urządzenia")
        if st.get("Error"):
            raise RuntimeError("%s (err %s)" % (st.get("Error"), st.get("Err", "?")))
        meas = parse_dps(st.get("dps") or {})
        now = time.time()
        with LOCK:
            STATE["online"] = True
            STATE["error"] = None
            STATE["last_ok"] = now
            STATE["data"] = meas
            _save_last(meas, now)
            HISTORY.append((int(now * 1000), meas["power_w"]))
            cutoff = now - float(CONFIG["history_hours"]) * 3600
            while HISTORY and HISTORY[0][0] / 1000.0 < cutoff:
                HISTORY.popleft()
        _maybe_save_history()
        return True
    except Exception as e:  # noqa: BLE001
        with LOCK:
            STATE["online"] = False
            STATE["error"] = str(e)
        return False


def _save_last(meas: dict, ts: float):
    """Zapisuje ostatni znany stan — po restarcie od razu mamy co pokazać."""
    try:
        os.makedirs(os.path.dirname(LAST_PATH), exist_ok=True)
        with open(LAST_PATH + ".tmp", "w", encoding="utf-8") as f:
            json.dump({"ts": ts, "data": meas}, f)
        os.replace(LAST_PATH + ".tmp", LAST_PATH)
    except Exception:  # noqa: BLE001
        pass


def _load_last():
    """Wczytuje ostatni znany stan z dysku (żeby nie pokazać zer przed pierwszym udanym poll)."""
    try:
        if os.path.exists(LAST_PATH):
            with open(LAST_PATH, "r", encoding="utf-8") as f:
                obj = json.load(f)
            with LOCK:
                STATE["data"] = obj.get("data") or {}
                STATE["last_ok"] = obj.get("ts")
    except Exception as e:  # noqa: BLE001
        print("[tuyaplugd] nie udało się wczytać ostatniego stanu:", e, file=sys.stderr)


def _load_history():
    """Wczytuje historię mocy z dysku (jeśli jest)."""
    global HISTORY
    try:
        if os.path.exists(HISTORY_PATH):
            with open(HISTORY_PATH, "r", encoding="utf-8") as f:
                rows = json.load(f)
            cutoff = time.time() - float(CONFIG["history_hours"]) * 3600
            HISTORY = deque((int(r[0]), float(r[1])) for r in rows
                            if isinstance(r, (list, tuple)) and len(r) == 2
                            and int(r[0]) / 1000.0 >= cutoff)
    except Exception as e:  # noqa: BLE001
        print("[tuyaplugd] nie udało się wczytać historii:", e, file=sys.stderr)


def _maybe_save_history(force: bool = False):
    """Zapisuje historię na dysk najwyżej raz na 60 s."""
    global _last_saved
    now = time.time()
    if not force and now - _last_saved < 60:
        return
    _last_saved = now
    try:
        os.makedirs(os.path.dirname(HISTORY_PATH), exist_ok=True)
        with LOCK:
            rows = [[t, w] for (t, w) in HISTORY]
        with open(HISTORY_PATH + ".tmp", "w", encoding="utf-8") as f:
            json.dump(rows, f)
        os.replace(HISTORY_PATH + ".tmp", HISTORY_PATH)
    except Exception as e:  # noqa: BLE001
        print("[tuyaplugd] nie udało się zapisać historii:", e, file=sys.stderr)


def snapshot(minutes: int) -> dict:
    now = time.time()
    cut = now * 1000 - minutes * 60000
    with LOCK:
        hist = [[t, w] for (t, w) in HISTORY if t >= cut]
        out = {
            "online": STATE["online"],
            "error": STATE["error"],
            "last_ok": STATE["last_ok"],
            "ts": now,
            "history": hist,
            "price_per_kwh": _num(CONFIG.get("price_per_kwh"), 0.0),
            "poll_seconds": CONFIG.get("poll_seconds"),
        }
        out.update(STATE["data"])
    return out


def set_switch(on: bool) -> dict:
    with DEV_LOCK:
        res = DEVICE.turn_on() if on else DEVICE.turn_off()
    if isinstance(res, dict) and res.get("Error"):
        return {"ok": False, "error": str(res.get("Error"))}
    time.sleep(0.3)
    poll_once()
    return {"ok": True, "switch_on": bool(on)}


# --------------------------------------------------------------------------
# HTTP
# --------------------------------------------------------------------------

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):  # cisza w logach
        pass

    def _json(self, obj, code=200):
        data = json.dumps(obj, separators=(",", ":")).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        u = urlparse(self.path)
        if u.path in ("/status", "/"):
            q = parse_qs(u.query)
            try:
                minutes = int(q.get("minutes", ["60"])[0])
            except ValueError:
                minutes = 60
            minutes = max(1, min(minutes, 24 * 60))
            self._json(snapshot(minutes))
        elif u.path == "/health":
            self._json({"ok": True})
        else:
            self._json({"error": "not found"}, 404)

    def do_POST(self):
        u = urlparse(self.path)
        if u.path == "/switch":
            try:
                n = int(self.headers.get("Content-Length") or 0)
                body = self.rfile.read(n) if n else b"{}"
                req = json.loads(body or b"{}")
                on = bool(req.get("on"))
            except Exception:
                self._json({"ok": False, "error": "bad request"}, 400)
                return
            self._json(set_switch(on))
        else:
            self._json({"error": "not found"}, 404)


# --------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------

def poll_loop():
    poll_seconds = max(1, int(CONFIG.get("poll_seconds") or 5))
    while True:
        t0 = time.time()
        ok = poll_once()
        dt = time.time() - t0
        if not ok or dt > poll_seconds * 0.6:
            print("[tuyaplugd] poll %.1f s (ok=%s, %s)" % (dt, ok, STATE.get("error")),
                  file=sys.stderr, flush=True)
        time.sleep(max(0.0, poll_seconds - dt))


def main():
    global CONFIG, DEVICE

    ap = argparse.ArgumentParser(description="tuyaplugd — backend plasmoida Tuya Plug")
    ap.add_argument("--config", default=CONFIG_PATH)
    ap.add_argument("--once", action="store_true", help="jeden odczyt i wyjście")
    args = ap.parse_args()

    CONFIG = load_config(args.config)
    if not (CONFIG.get("device_id") and CONFIG.get("local_key") and CONFIG.get("address")):
        sys.exit("Uzupełnij device_id / local_key / address w " + args.config)
    DEVICE = make_device(CONFIG)
    _load_history()
    _load_last()

    if args.once:
        ok = poll_once()
        print(json.dumps(snapshot(60), indent=2))
        sys.exit(0 if ok else 1)

    threading.Thread(target=poll_loop, daemon=True).start()

    port = int(CONFIG.get("http_port") or 8787)
    srv = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"[tuyaplugd] http://127.0.0.1:{port}  (device {CONFIG['device_id']} @ {CONFIG['address']})")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        srv.server_close()


if __name__ == "__main__":
    main()

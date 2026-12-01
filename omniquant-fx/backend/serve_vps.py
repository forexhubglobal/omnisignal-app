"""
Unified Single-Process Production Server for OMNIQUANT FX on Windows VPS.
Binds ports 3005 & 8005 IMMEDIATELY (<0.3s) BEFORE any MT5 IPC or market scan
so Cloudflare Tunnel (quant.amaterasux.com) NEVER encounters 502 Bad Gateway.
"""
import asyncio
from pathlib import Path
import sys
import threading
import traceback
import uvicorn

LOG_FILE = Path(__file__).resolve().parent / "omniquant_server.log"


def _log(msg: str) -> None:
    print(msg, flush=True)
    try:
        with LOG_FILE.open("a", encoding="utf-8") as fh:
            fh.write(msg + "\n")
    except Exception:
        pass


def _background_boot(db_backend: str) -> None:
    try:
        from app.adapters.mt5_live import init_mt5_on_main_thread
        from app.scheduler import start_background_cron

        mt5_ok = False
        try:
            mt5_ok = init_mt5_on_main_thread()
        except Exception as exc:
            _log(f"[MT5-WARN] init_mt5 skipped: {exc}")
        _log(f"[BG-INIT] Database: {db_backend} | MT5 Live IPC: {mt5_ok}")
        start_background_cron(db_backend)
    except Exception:
        _log("[BG-ERROR]\n" + traceback.format_exc())


async def _serve_8005_safe(app_obj) -> None:
    try:
        cfg_8005 = uvicorn.Config(app_obj, host="0.0.0.0", port=8005, log_level="warning", lifespan="off")
        srv_8005 = uvicorn.Server(cfg_8005)
        await srv_8005.serve()
    except Exception as exc:
        _log(f"[WARN-8005] Gatekeeper port 8005 bind notice: {exc}")


async def serve_dual_ports(app_obj) -> None:
    cfg_3005 = uvicorn.Config(app_obj, host="0.0.0.0", port=3005, log_level="info", lifespan="off")
    srv_3005 = uvicorn.Server(cfg_3005)
    task_8005 = asyncio.create_task(_serve_8005_safe(app_obj))
    try:
        await srv_3005.serve()
    finally:
        task_8005.cancel()


def main() -> None:
    _log("=================================================================")
    _log("  OMNIQUANT FX x AMATERASU X - UNIFIED VPS PRODUCTION ENGINE     ")
    _log("  Web UI & Cloudflare Tunnel : http://127.0.0.1:3005             ")
    _log("  Amaterasu Bot Sync Port    : http://127.0.0.1:8005             ")
    _log("=================================================================")
    try:
        from app.database import init_db
        from app.main import app
        from app.scheduler import stop_background_cron

        db_backend = init_db()
        threading.Thread(target=_background_boot, args=(db_backend,), daemon=True).start()
        try:
            asyncio.run(serve_dual_ports(app))
        finally:
            stop_background_cron()
    except Exception:
        _log("[FATAL]\n" + traceback.format_exc())
        sys.exit(1)


if __name__ == "__main__":
    main()

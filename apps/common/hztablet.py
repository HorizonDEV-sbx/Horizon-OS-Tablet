"""Piccole funzioni del tablet per la QML (pyotherside): versione, stato dell'account, aprire un'app."""
import subprocess

import hzaccount

APPS = {"updates": "horizon-updates", "appstore": "horizon-appstore", "kinect": "horizon-kinect"}


def version():
    try:
        return open("/usr/share/horizon/version").read().strip()
    except OSError:
        return "?"


def account():
    """{"logged": bool, "email": ..., "server": ..., "name": nome del dispositivo}"""
    s = hzaccount.session() or {}
    return {"logged": bool(hzaccount.logged_in()), "email": s.get("email", ""),
            "server": s.get("server", "") or (hzaccount.default_server() or ""),
            "name": hzaccount.device_name()}


def open_app(name):
    if name in APPS:
        subprocess.Popen(["lomiri-app-launch", APPS[name]])

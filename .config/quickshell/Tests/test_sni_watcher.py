import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SNI_DIR = ROOT / "Scripts" / "system" / "sni_watcher"
if str(SNI_DIR) not in sys.path:
    sys.path.insert(0, str(SNI_DIR))

import build as sni_build


SESSION_HARNESS = r"""
import os
import subprocess
import sys
import time

import gi
from gi.repository import Gio, GLib

bin_path = sys.argv[1]
addr = os.environ["DBUS_SESSION_BUS_ADDRESS"]

BUS_NAME = "org.kde.StatusNotifierWatcher"
OBJ_PATH = "/StatusNotifierWatcher"
IFACE = "org.kde.StatusNotifierWatcher"


def open_conn():
    return Gio.DBusConnection.new_for_address_sync(
        addr,
        Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT
        | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
        None,
        None,
    )


def get_prop(conn, prop):
    res = conn.call_sync(
        BUS_NAME,
        OBJ_PATH,
        "org.freedesktop.DBus.Properties",
        "Get",
        GLib.Variant("(ss)", (IFACE, prop)),
        GLib.VariantType("(v)"),
        Gio.DBusCallFlags.NONE,
        2000,
        None,
    )
    return res.unpack()[0]


def call_watcher(conn, method, arg):
    conn.call_sync(
        BUS_NAME,
        OBJ_PATH,
        IFACE,
        method,
        GLib.Variant("(s)", (arg,)),
        None,
        Gio.DBusCallFlags.NONE,
        2000,
        None,
    )


def pump_for(seconds):
    ctx = GLib.MainContext.default()
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        while ctx.pending():
            ctx.iteration(False)
        time.sleep(0.01)
    while ctx.pending():
        ctx.iteration(False)


def wait_for_owner(conn, timeout=3.0):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        res = conn.call_sync(
            "org.freedesktop.DBus",
            "/org/freedesktop/DBus",
            "org.freedesktop.DBus",
            "NameHasOwner",
            GLib.Variant("(s)", (BUS_NAME,)),
            GLib.VariantType("(b)"),
            Gio.DBusCallFlags.NONE,
            1000,
            None,
        )
        if res.unpack()[0]:
            return True
        time.sleep(0.02)
    return False


proc = subprocess.Popen([bin_path, "--grace-ms", "500"])
conns = []
try:
    monitor = open_conn()
    conns.append(monitor)
    assert wait_for_owner(monitor), "Watcher did not acquire bus name"

    unregistered_events = []
    registered_events = []
    monitor.signal_subscribe(
        BUS_NAME,
        IFACE,
        "StatusNotifierHostUnregistered",
        OBJ_PATH,
        None,
        Gio.DBusSignalFlags.NONE,
        lambda *_args: unregistered_events.append(time.monotonic()),
    )
    monitor.signal_subscribe(
        BUS_NAME,
        IFACE,
        "StatusNotifierHostRegistered",
        OBJ_PATH,
        None,
        Gio.DBusSignalFlags.NONE,
        lambda *_args: registered_events.append(time.monotonic()),
    )

    # 1. Initial state
    assert get_prop(monitor, "ProtocolVersion") == 0
    assert get_prop(monitor, "IsStatusNotifierHostRegistered") is False
    assert get_prop(monitor, "RegisteredStatusNotifierItems") == []

    # 2. Register first host
    host1 = open_conn()
    conns.append(host1)
    call_watcher(host1, "RegisterStatusNotifierHost", "org.kde.StatusNotifierHost-1-1")
    pump_for(0.05)
    assert get_prop(monitor, "IsStatusNotifierHostRegistered") is True
    assert len(registered_events) == 1

    # 3. Register items via object path and well-known bus name, plus duplicates
    item_path_conn = open_conn()
    conns.append(item_path_conn)
    call_watcher(item_path_conn, "RegisterStatusNotifierItem", "/org/ayatana/NotificationItem/spotify")
    call_watcher(item_path_conn, "RegisterStatusNotifierItem", "/org/ayatana/NotificationItem/spotify")

    item_name_conn = open_conn()
    conns.append(item_name_conn)
    well_known = "org.freedesktop.StatusNotifierItem-999-1"
    item_name_conn.call_sync(
        "org.freedesktop.DBus",
        "/org/freedesktop/DBus",
        "org.freedesktop.DBus",
        "RequestName",
        GLib.Variant("(su)", (well_known, 0)),
        GLib.VariantType("(u)"),
        Gio.DBusCallFlags.NONE,
        2000,
        None,
    )
    call_watcher(item_name_conn, "RegisterStatusNotifierItem", well_known)
    call_watcher(item_name_conn, "RegisterStatusNotifierItem", well_known)

    expected_path_id = f"{item_path_conn.get_unique_name()}/org/ayatana/NotificationItem/spotify"
    expected_name_id = f"{well_known}/StatusNotifierItem"
    items = get_prop(monitor, "RegisteredStatusNotifierItems")
    assert items == [expected_path_id, expected_name_id], f"Unexpected items: {items}"

    # 4. Close host1 and reconnect host2 within 200ms (< 500ms grace)
    host1.close_sync(None)
    conns.remove(host1)
    pump_for(0.20)
    assert get_prop(monitor, "IsStatusNotifierHostRegistered") is True
    assert unregistered_events == [], f"Unexpected host unregister: {unregistered_events}"

    host2 = open_conn()
    conns.append(host2)
    call_watcher(host2, "RegisterStatusNotifierHost", "org.kde.StatusNotifierHost-2-1")
    pump_for(0.45)
    assert get_prop(monitor, "IsStatusNotifierHostRegistered") is True
    assert unregistered_events == [], f"Grace timer should have been cancelled: {unregistered_events}"
    assert get_prop(monitor, "RegisteredStatusNotifierItems") == [expected_path_id, expected_name_id]

    # 5. Close item_name_conn -> item is removed automatically
    item_name_conn.close_sync(None)
    conns.remove(item_name_conn)
    pump_for(0.10)
    items = get_prop(monitor, "RegisteredStatusNotifierItems")
    assert items == [expected_path_id], f"Item was not removed: {items}"

    # 6. Close final host and wait > 500ms -> flips to False
    host2.close_sync(None)
    conns.remove(host2)
    pump_for(0.75)
    assert get_prop(monitor, "IsStatusNotifierHostRegistered") is False
    assert len(unregistered_events) == 1, f"Expected 1 host unregister event, got {unregistered_events}"

    print("ALL_OK")
finally:
    for c in conns:
        try:
            c.close_sync(None)
        except Exception:
            pass
    proc.terminate()
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait(timeout=3)
"""


class SniWatcherTests(unittest.TestCase):
    def test_sni_watcher_protocol_and_host_grace_window(self):
        if shutil.which("dbus-run-session") is None:
            self.skipTest("dbus-run-session unavailable")
        with tempfile.TemporaryDirectory() as tmp:
            try:
                bin_path = sni_build.ensure_built(Path(tmp))
            except RuntimeError as exc:
                if "pkg-config" in str(exc):
                    self.skipTest(f"libsystemd build deps unavailable: {exc}")
                raise
            if bin_path is None:
                self.skipTest("SNI watcher build skipped (compiler or source unavailable)")
            self.assertTrue(bin_path.is_file())
            self.assertTrue(os.access(bin_path, os.X_OK))

            res = subprocess.run(
                ["dbus-run-session", "--", sys.executable, "-c", SESSION_HARNESS, str(bin_path)],
                capture_output=True,
                text=True,
                timeout=15,
                check=False,
            )
            self.assertEqual(res.returncode, 0, f"STDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}")
            self.assertIn("ALL_OK", res.stdout)


if __name__ == "__main__":
    unittest.main()

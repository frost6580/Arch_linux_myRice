#!/usr/bin/env python3
"""Freeze apps on workspaces you are not looking at.

Windows on a workspace that is not on screen (and not pinned) are paused with SIGSTOP once
they have been out of sight for GRACE seconds, together with their child processes: they
use no CPU at all while paused, and their memory goes cold, so with zram the kernel
compresses it away first when RAM runs low. Apps that run in a systemd scope of their own
are also asked to give back part of their memory at once (cgroup memory.reclaim).

The moment the workspace is shown again (or the window is moved onto a visible one) the
app is resumed with SIGCONT. Everything is resumed when this script exits.

Never paused: terminals (builds, Claude Code...), music / calls / streaming apps (KEEP),
any process playing sound, and an app that also has a window that is visible.

Started from ~/.config/hypr/custom/execs.lua. Log: $XDG_RUNTIME_DIR/ws-freeze.log
Turn it off: comment that line out (or `pkill -f ws-freeze.py`: apps are resumed).
"""
import json
import os
import re
import signal
import socket
import subprocess
import sys
import time

GRACE = 15          # seconds out of sight before an app is paused
RECLAIM = 0.5       # share of a scoped app's memory to push out when it is paused
KEEP = re.compile(
    r"(kitty|foot|alacritty|wezterm|ghostty|konsole|xterm|spotify|discord|vesktop|"
    r"obs|steam|mullvad|zoom|teams|slack|telegram|easyeffects|pavucontrol|qemu|virt-manager)",
    re.I)

RUN = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
SIG = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
LOG = open(os.path.join(RUN, "ws-freeze.log"), "a", buffering=1)


def log(msg):
    LOG.write(time.strftime("%H:%M:%S ") + msg + "\n")


def hypr(what):
    try:
        return json.loads(subprocess.run(["hyprctl", what, "-j"], capture_output=True,
                                         text=True, timeout=3).stdout)
    except Exception:
        return []


def children_map():
    kids = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open(f"/proc/{d}/stat") as f:
                ppid = int(f.read().rsplit(")", 1)[1].split()[1])
            kids.setdefault(ppid, []).append(int(d))
        except Exception:
            pass
    return kids


def tree(pid, kids):
    out, todo = [], [pid]
    while todo:
        p = todo.pop()
        out.append(p)
        todo.extend(kids.get(p, []))
    return out


def audio_pids():
    try:
        data = json.loads(subprocess.run(["pactl", "-f", "json", "list", "sink-inputs"],
                                         capture_output=True, text=True, timeout=3).stdout)
    except Exception:
        return set()
    pids = set()
    for s in data:
        p = s.get("properties", {}).get("application.process.id")
        if p and str(p).isdigit():
            pids.add(int(p))
    return pids


def own_scope(pid):
    """The app's cgroup dir if it is an app-*.scope of its own, else None."""
    try:
        with open(f"/proc/{pid}/cgroup") as f:
            path = f.read().strip().split("::", 1)[1]
    except Exception:
        return None
    if "/app.slice/app-" not in path or not path.endswith(".scope"):
        return None
    return "/sys/fs/cgroup" + path


def signal_tree(pids, sig):
    for p in pids:
        try:
            os.kill(p, sig)
        except Exception:
            pass


frozen = {}        # pid -> [pids of its tree]
hidden_since = {}  # pid -> time first seen out of sight


def thaw(pid, why):
    pids = frozen.pop(pid, None)
    if pids:
        signal_tree(pids, signal.SIGCONT)
        log(f"resume {pid} ({why})")


def thaw_all(*_):
    for pid in list(frozen):
        thaw(pid, "exit")
    sys.exit(0)


def evaluate():
    clients = hypr("clients")
    monitors = hypr("monitors")
    if not clients or not monitors:
        return
    visible = set()
    for m in monitors:
        visible.add(m.get("activeWorkspace", {}).get("id"))
        sp = m.get("specialWorkspace", {}).get("id", 0)
        if sp:
            visible.add(sp)

    seen_pids, shown_pids, keep_pids, classes = set(), set(), set(), {}
    for c in clients:
        pid = c.get("pid", 0)
        if pid <= 1:
            continue
        seen_pids.add(pid)
        classes[pid] = c.get("class", "")
        if c.get("workspace", {}).get("id") in visible or c.get("pinned"):
            shown_pids.add(pid)
        if KEEP.search(c.get("class", "") or ""):
            keep_pids.add(pid)

    kids = children_map()
    sound = audio_pids()
    now = time.time()

    # Gone, shown again, or became a keeper: resume.
    for pid in list(frozen):
        if pid not in seen_pids:
            thaw(pid, "window gone")
        elif pid in shown_pids or pid in keep_pids:
            thaw(pid, "visible")

    for pid in seen_pids:
        if pid in shown_pids or pid in keep_pids:
            hidden_since.pop(pid, None)
            continue
        if pid in frozen:
            continue
        t = tree(pid, kids)
        if sound & set(t):
            hidden_since.pop(pid, None)
            continue
        since = hidden_since.setdefault(pid, now)
        if now - since < GRACE:
            continue
        signal_tree(t, signal.SIGSTOP)
        frozen[pid] = t
        log(f"pause {pid} {classes.get(pid)} ({len(t)} processes)")
        scope = own_scope(pid)
        if scope and RECLAIM > 0:
            try:
                with open(scope + "/memory.current") as f:
                    cur = int(f.read())
                with open(scope + "/memory.reclaim", "w") as f:
                    f.write(str(int(cur * RECLAIM)))
                log(f"  reclaimed from {os.path.basename(scope)}")
            except Exception as e:
                log(f"  reclaim skipped: {e}")

    for pid in list(hidden_since):
        if pid not in seen_pids:
            hidden_since.pop(pid, None)


def main():
    signal.signal(signal.SIGTERM, thaw_all)
    signal.signal(signal.SIGINT, thaw_all)
    signal.signal(signal.SIGHUP, thaw_all)
    # A previous run that died without cleaning up: resume every window's process.
    kids = children_map()
    for c in hypr("clients"):
        if c.get("pid", 0) > 1:
            signal_tree(tree(c["pid"], kids), signal.SIGCONT)
    log("start")

    path = os.path.join(RUN, "hypr", SIG, ".socket2.sock")
    while True:
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(path)
            s.settimeout(2.0)
            buf = b""
            evaluate()
            last = time.time()
            while True:
                try:
                    data = s.recv(4096)
                    if not data:
                        break
                    buf += data
                    lines = buf.split(b"\n")
                    buf = lines.pop()
                    if any(l.split(b">>")[0] in (b"workspace", b"workspacev2", b"focusedmon",
                                                 b"movewindow", b"movewindowv2", b"openwindow",
                                                 b"closewindow", b"activespecial", b"pin")
                           for l in lines):
                        evaluate()
                        last = time.time()
                except socket.timeout:
                    pass
                if time.time() - last >= 2:
                    evaluate()
                    last = time.time()
        except Exception as e:
            log(f"socket: {e}; retrying")
            time.sleep(2)


if __name__ == "__main__":
    main()

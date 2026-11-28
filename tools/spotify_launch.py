#!/usr/bin/env python3

"""Starts the Spotify snap, then re-sends its window class so Alt+Tab shows its icon.

Spotify sets the class after its window opens, so GNOME misses it and shows a gear.
desktop.sh installs this as ~/.local/bin/spotify-launch and points the launcher at it.
"""

from __future__ import annotations

import ctypes
import ctypes.util
import subprocess
import sys
import time

SPOTIFY = "/var/lib/snapd/snap/bin/spotify"
TIMEOUT = 60  # Seconds to wait for the window.
XA_WINDOW = 33

ErrorHandler = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
IGNORE_ERRORS = ErrorHandler(lambda _display, _event: 0)


class ClassHint(ctypes.Structure):
    _fields_ = [("res_name", ctypes.c_void_p), ("res_class", ctypes.c_void_p)]


def load_xlib() -> ctypes.CDLL:
    x = ctypes.CDLL(ctypes.util.find_library("X11") or "libX11.so.6")
    x.XOpenDisplay.restype = ctypes.c_void_p
    x.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x.XCloseDisplay.argtypes = [ctypes.c_void_p]
    x.XSetErrorHandler.argtypes = [ErrorHandler]
    x.XSetErrorHandler.restype = ErrorHandler
    x.XDefaultRootWindow.restype = ctypes.c_ulong
    x.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
    x.XInternAtom.restype = ctypes.c_ulong
    x.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
    x.XGetWindowProperty.argtypes = [
        ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_long, ctypes.c_long,
        ctypes.c_int, ctypes.c_ulong, ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_void_p),
    ]
    x.XGetClassHint.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ClassHint)]
    x.XSetClassHint.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ClassHint)]
    x.XFree.argtypes = [ctypes.c_void_p]
    x.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
    return x


def client_windows(x: ctypes.CDLL, display: int) -> list[int]:
    """Windows GNOME manages, from the root window's _NET_CLIENT_LIST."""
    atom = x.XInternAtom(display, b"_NET_CLIENT_LIST", False)
    actual_type, fmt = ctypes.c_ulong(), ctypes.c_int()
    count, after, data = ctypes.c_ulong(), ctypes.c_ulong(), ctypes.c_void_p()
    status = x.XGetWindowProperty(
        display, x.XDefaultRootWindow(display), atom, 0, 4096, False, XA_WINDOW,
        ctypes.byref(actual_type), ctypes.byref(fmt), ctypes.byref(count),
        ctypes.byref(after), ctypes.byref(data),
    )
    if status != 0 or not data.value:
        return []
    try:
        ids = ctypes.cast(data, ctypes.POINTER(ctypes.c_ulong))
        return [ids[i] for i in range(count.value)]
    finally:
        x.XFree(data)


def is_spotify(hint: ClassHint) -> bool:
    return bool(hint.res_name) and ctypes.string_at(hint.res_name) == b"spotify"


def spotify_windows(x: ctypes.CDLL, display: int) -> list[int]:
    found = []
    for window in client_windows(x, display):
        hint = ClassHint()
        if x.XGetClassHint(display, window, ctypes.byref(hint)):
            if is_spotify(hint):
                found.append(window)
            x.XFree(hint.res_name)
            x.XFree(hint.res_class)
    return found


def resend_class(x: ctypes.CDLL, display: int, window: int) -> None:
    """Writes the window's class back unchanged, so GNOME matches it again."""
    hint = ClassHint()
    if x.XGetClassHint(display, window, ctypes.byref(hint)):
        if is_spotify(hint):
            x.XSetClassHint(display, window, ctypes.byref(hint))
        x.XFree(hint.res_name)
        x.XFree(hint.res_class)


def main() -> int:
    subprocess.Popen([SPOTIFY, *sys.argv[1:]])

    x = load_xlib()
    display = x.XOpenDisplay(None)
    if not display:
        return 0
    # A window closing mid-check would otherwise end the script.
    x.XSetErrorHandler(IGNORE_ERRORS)

    try:
        deadline = time.monotonic() + TIMEOUT
        while time.monotonic() < deadline:
            if spotify_windows(x, display):
                time.sleep(1)  # Let GNOME finish with the new window first.
                for window in spotify_windows(x, display):
                    resend_class(x, display, window)
                x.XSync(display, False)
                break
            time.sleep(0.5)
    finally:
        x.XCloseDisplay(display)
    return 0


if __name__ == "__main__":
    sys.exit(main())

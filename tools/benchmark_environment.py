"""Read-only host telemetry alongside a native performance run (no tuning)."""
import ctypes
from ctypes import wintypes
import os
import threading
import time


class ProcessorPower(ctypes.Structure):
    _fields_ = [(name, wintypes.ULONG) for name in
                ['number', 'max_mhz', 'current_mhz', 'limit_mhz', 'max_idle', 'current_idle']]


def system_times():
    values = [wintypes.FILETIME() for _ in range(3)]
    if not ctypes.windll.kernel32.GetSystemTimes(*(ctypes.byref(v) for v in values)):
        return None
    return [(v.dwHighDateTime << 32) | v.dwLowDateTime for v in values]


class EnvironmentMonitor:
    def __init__(self, pid):
        self.pid = pid
        self.rows = []
        self.stopped = threading.Event()
        self.thread = threading.Thread(target=self.run, daemon=True)

    def run(self):
        previous = system_times()
        began = time.monotonic()
        get_foreground = ctypes.windll.user32.GetForegroundWindow
        get_foreground.restype = wintypes.HWND
        while not self.stopped.wait(1):
            current = system_times()
            foreground = wintypes.DWORD()
            ctypes.windll.user32.GetWindowThreadProcessId(get_foreground(), ctypes.byref(foreground))
            processors = (ProcessorPower * (os.cpu_count() or 1))()
            status = ctypes.windll.powrprof.CallNtPowerInformation(11, None, 0, ctypes.byref(processors), ctypes.sizeof(processors))
            row = {'elapsed_seconds': round(time.monotonic() - began, 3), 'test_is_foreground': foreground.value == self.pid}
            if current and previous:
                idle, kernel, user = [a - b for a, b in zip(current, previous)]
                row['host_cpu_busy_percent'] = round(100 * (1 - idle / max(1, kernel + user)), 2)
            if status == 0:
                row['reported_cpu_mhz'] = [p.current_mhz for p in processors]
            self.rows.append(row)
            previous = current

    def __enter__(self):
        self.thread.start()
        return self

    def __exit__(self, *args):
        self.stopped.set()
        self.thread.join(timeout=2)

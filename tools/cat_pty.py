"""Expose a RadioSim's CAT port as a pseudo-terminal for real CAT clients.

A background thread paces the simulator against the wall clock, because
clients such as Hamlib's rigctl use wall-clock timeouts. It moves bytes
between the PTY and MAIN SCI4 in both directions, so the client sees what
it would see on the radio's USB CAT port (without baud-rate timing).

Access the simulator only through this bridge's locked helpers while the
bridge runs, or after ``close()`` returns.

    with CatPty(sim) as port:
        subprocess.run(["rigctl", "-m", "1036", "-r", port.path, "f"])
"""

from __future__ import annotations

import os
import select
import termios
import threading
import time
import tty
from typing import Any

POSIX_ONLY = os.name == "posix"


class CatPty:
    """Serve ``sim``'s CAT port on a PTY until closed."""

    def __init__(self, sim: Any, *, step_ms: int = 5, speed: float = 1.0) -> None:
        if step_ms <= 0:
            raise ValueError("step_ms must be > 0")
        if speed <= 0:
            raise ValueError("speed must be > 0")
        self.sim = sim
        self.step_ms = step_ms
        self.speed = speed
        self.sent = bytearray()  # client -> radio, as accepted by SCI4
        self.received = bytearray()  # radio -> client
        self._master, self._slave = os.openpty()
        tty.setraw(self._slave)
        attrs = termios.tcgetattr(self._slave)
        attrs[3] &= ~termios.ECHO
        termios.tcsetattr(self._slave, termios.TCSANOW, attrs)
        self.path = os.ttyname(self._slave)
        self._lock = threading.Lock()
        self._stop = threading.Event()
        self._error: BaseException | None = None
        self._thread = threading.Thread(target=self._run, name="cat-pty", daemon=True)

    def read_main_ram_bytes(self, addr: int, length: int) -> bytes:
        """Read MAIN RAM while synchronized with the bridge thread."""
        with self._lock:
            return self.sim.read_main_ram_bytes(addr, length)

    def __enter__(self) -> CatPty:
        self._thread.start()
        return self

    def __exit__(self, *exc: object) -> None:
        self.close()

    def close(self) -> None:
        self._stop.set()
        if self._thread.is_alive():
            self._thread.join(timeout=5)
        for fd in (self._master, self._slave):
            try:
                os.close(fd)
            except OSError:
                pass
        if self._error is not None:
            raise RuntimeError("CAT PTY bridge failed") from self._error

    def _run(self) -> None:
        pending = b""
        start = time.monotonic()
        sim_ms = 0
        try:
            while not self._stop.is_set():
                ready, _, _ = select.select([self._master], [], [], 0)
                if ready:
                    try:
                        chunk = os.read(self._master, 512)
                    except OSError:
                        chunk = b""
                    pending += chunk
                with self._lock:
                    if pending:
                        taken = self.sim.cat_write(pending)
                        self.sent += pending[:taken]
                        pending = pending[taken:]
                    self.sim.step_ms(self.step_ms)
                    sim_ms += self.step_ms
                    out = self.sim.cat_read(512)
                if out:
                    self.received += out
                    os.write(self._master, out)
                lag = sim_ms / 1000.0 / self.speed - (time.monotonic() - start)
                if lag > 0:
                    time.sleep(lag)
        except BaseException as exc:  # surfaced by close()
            self._error = exc

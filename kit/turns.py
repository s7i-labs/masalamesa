"""Whose turn it is. One queue for the whole Mac, because simulators and memory belong to the Mac and not to a repo.

    lock, waited = turns.take("turn to build", [turns.XCODE], about, deadline)     one xcodebuild at a time, in every repo
    lock, waited = turns.take("simulator", turns.simulators(app, deadline), about, deadline)      any one of these
    lock.free()

`about` is a dict for `kit/lane status`, with at least "worktree" and "mode". `deadline` is a time.monotonic().
Never wait for a simulator while holding the turn to build: someone may be tapping in that simulator for a while.

The locks are in ~/Library/Caches/app-kit-lane (or LANE_HOME, for tests). A lock is a flock on a file, so the system
frees it when its process ends, however it ends.
"""
import fcntl
import hashlib
import json
import os
import subprocess
import time
from pathlib import Path

from config import CANNOT, TIMEOUT, end_group

XCODE = "xcodebuild"
HELD = []  # the locks this process has


class Ended(Exception):
    """A run that's over, with its exit code and why."""
    def __init__(self, code, note):
        super().__init__(note); self.code, self.note = code, note


def home():
    folder = Path(os.environ.get("LANE_HOME") or Path.home() / "Library/Caches/app-kit-lane")
    folder.mkdir(parents=True, exist_ok=True)
    return folder


def worktree(root):
    """The lock for one worktree: two runs there would share build/."""
    return "tree-" + short_hash(str(root))


def short_hash(text):
    return hashlib.sha256(text.encode()).hexdigest()[:12]


def born(pid):
    """When a process started, so that a reused number isn't taken for the old one. Empty if it's gone."""
    return subprocess.run(["ps", "-o", "lstart=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()


def try_lock(path):
    file = open(path, "a+")
    try: fcntl.flock(file, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError: file.close(); return None
    return file


def read(file):
    file.seek(0)
    try: return json.loads(file.read() or "{}")
    except ValueError: return {}


class Lock:
    def __init__(self, name, file, about):
        old = read(file)
        # A killed run frees its locks at once, but the xcodebuild it started lives on and still uses them.
        if old.get("child") and born(old["child"]) == old.get("born"):
            print(f"  stopping what a killed run left behind in {name}", flush=True)
            end_group(old["child"])
        self.name, self.file, self.about = name, file, about
        self.write(); HELD.append(self)

    def write(self, **more):
        self.about.update(more)
        self.file.seek(0); self.file.truncate(); self.file.write(json.dumps(self.about)); self.file.flush()

    def free(self):
        if self in HELD:
            HELD.remove(self); self.file.seek(0); self.file.truncate(); self.file.close()


def started(pid):
    """Notes a command in every lock held, for whoever comes next if this process is killed."""
    for lock in HELD: lock.write(child=pid, born=born(pid))


def my_ticket(queue, priority):
    """A waiting run keeps its ticket locked, so an unlocked one belongs to nobody."""
    while True:
        path = queue / f"{0 if priority else 1}-{time.time_ns()}-{os.getpid()}"
        file = try_lock(path)
        # Another run may have cleared it away between making and locking it.
        if file and path.exists(): return path, file


def ahead(queue, mine=None):
    count = 0
    for other in sorted(queue.iterdir()):
        if other == mine: break
        file = try_lock(other)
        if file: other.unlink(missing_ok=True); file.close()
        else: count += 1
    return count


def take(kind, names, about, deadline, priority=False):
    """Waits for one of `names`, first come first served. Returns (Lock, seconds waited). Raises Ended(75) when out of time."""
    folder = home()
    # Those who wait for other simulators aren't in this line.
    queue = folder / f"queue-{kind}-{short_hash(' '.join(sorted(names)))}"; queue.mkdir(exist_ok=True)
    begin = said = time.monotonic()
    path, ticket = my_ticket(queue, priority)
    try:
        while True:
            before = ahead(queue, path)
            if not before:
                for name in names:
                    file = try_lock(folder / f"{name}.lock")
                    if file: return Lock(name, file, {**about, "pid": os.getpid(), "since": time.time()}), time.monotonic() - begin
            now = time.monotonic()
            if now > deadline: raise Ended(TIMEOUT, f"no {kind} came free in {now - begin:.0f} s. kit/lane status says who has it")
            if now - said >= 30:
                said = now; print(f"  waiting for a {kind}, {now - begin:.0f} s so far, {before} ahead", flush=True)
            time.sleep(0.3)
    finally:
        path.unlink(missing_ok=True); ticket.close()


def holders():
    """(name, what it says) for each lock in use."""
    found = []
    for path in sorted(home().glob("*.lock")):
        file = try_lock(path)
        if file: file.close(); continue
        with open(path) as busy: found.append((path.stem, read(busy)))
    return found


def simctl(*words, check=True, timeout=180):
    try: result = subprocess.run(["/usr/bin/xcrun", "simctl", *map(str, words)], capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired: raise Ended(CANNOT, f"`simctl {words[0]}` got no answer from the simulator")
    if check and result.returncode: raise Ended(CANNOT, f"`simctl {words[0]}` failed: {result.stderr.strip()[-300:]}")
    return result.stdout


def by_memory():
    gigabytes = os.sysconf("SC_PAGE_SIZE") * os.sysconf("SC_PHYS_PAGES") / 2**30
    return max(1, min(3, int((gigabytes - 6) // 6)))


def simulators(app, deadline, device=None):
    """The IDs of the simulators runs may use, the app's iPhone without a device. Every repo shares them, and any that is missing is made."""
    device = device or app["simulator"]
    wanted = [name.strip() for name in os.environ.get("LANE_SIMS", "").split(",") if name.strip()]
    ours = [] if wanted else [f"app-kit {device} {i}" for i in range(app["lanes"].get("simulators", by_memory()))]
    # One at a time, or two repos would each make the missing one.
    lock, _ = take("look at the simulators", ["simulators"], {"worktree": str(app["root"]), "mode": "looking"}, deadline)
    try:
        every = [d for devices in json.loads(simctl("list", "devices", "available", "-j"))["devices"].values() for d in devices]
        found = []
        for name in wanted or ours:
            sim = next((d["udid"] for d in every if name in (d["udid"], d["name"])), None)
            if not sim and wanted: raise Ended(CANNOT, f"there is no simulator {name}. Check LANE_SIMS against `xcrun simctl list devices`")
            if not sim:
                print(f'  making the simulator "{name}"', flush=True)
                sim = simctl("create", name, device).strip()
            found.append(sim)
        return found
    finally: lock.free()

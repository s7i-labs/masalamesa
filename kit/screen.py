"""Takes a picture of the app once it's in front, has drawn something and stands still. Used by kit/lane and kit/store.

A simulator gives a picture of whatever it shows. We have taken the empty launch screen for a finished one, because that
stands still too, and the Home Screen for the app.
"""
import time

import turns
from config import CANNOT, FAILED, run
from turns import Ended

PATIENCE = 25  # seconds to wait for the app to be in front, and then for it to stand still
PAUSE = 0.2


def in_front(sim, bundle):
    """simctl can't tell, so debug builds say it themselves: InFront in App/Shell/ShellPreview.swift. It's 0 again once the app ends."""
    return turns.simctl("spawn", sim, "notifyutil", "-g", f"{bundle}.in-front").split()[-1:] == ["1"]


def blank(png):
    """Whether there's nothing between the bars at the top and the bottom. The size of the file doesn't tell: an empty iPad's is
    larger than that of some finished screens on an iPhone."""
    small = png.with_suffix(".bmp")
    if run(["/usr/bin/sips", "-s", "format", "bmp", "--resampleWidth", 300, png, "--out", small], png.with_suffix(".log")): raise Ended(CANNOT, f"sips can't read {png}")
    data = small.read_bytes()
    small.unlink(); png.with_suffix(".log").unlink()
    start, width, height, depth = (int.from_bytes(data[at:at + size], "little", signed=True) for at, size in ((10, 4), (18, 4), (22, 4), (28, 2)))
    step, row = depth // 8, (width * depth // 8 + 3) // 4 * 4
    lines = [data[start + n * row:start + n * row + width * step] for n in range(abs(height))]
    if height > 0: lines.reverse()  # a BMP starts at the bottom unless its height is negative
    # The clock is at the top. At the bottom are the line to swipe up, and the corner to resize an iPad's window.
    body = b"".join(lines[len(lines) // 10:-(len(lines) // 20)])
    return all(max(body[part::step]) - min(body[part::step]) < 24 for part in range(3))


def take(sim, bundle, path, first=0.5, unlike=None, patience=PATIENCE):
    """Saves the picture, once two in a row are the same and differ from `unlike`. Returns its bytes, and whether that came true
    before `patience` ran out. Raises Ended if it wouldn't be a picture of the app."""
    end = time.monotonic() + PATIENCE
    while not in_front(sim, bundle):
        if time.monotonic() >= end: raise Ended(FAILED, f"{path.stem}: the app isn't in front. It closed, never opened, or something covers it: see kit/lane events")
        time.sleep(PAUSE)
    time.sleep(first)
    end, last = time.monotonic() + patience, None
    while True:
        turns.simctl("io", sim, "screenshot", "--type=png", path)
        now = path.read_bytes()
        still, late = now == last and now != unlike, time.monotonic() >= end
        if late or still and not blank(path): break
        last = now; time.sleep(PAUSE)
    # Asked again, because it may have closed meanwhile.
    if not in_front(sim, bundle): raise Ended(FAILED, f"{path.stem}: the app didn't stay in front. It closed, or something covers it: see kit/lane events")
    if late and blank(path): raise Ended(FAILED, f"{path.stem} is an empty screen, also after {patience:g} s. Does the app show anything with those arguments?")
    return now, still

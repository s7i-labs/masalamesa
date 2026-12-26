"""Takes the App Store pictures, and the website's, from the debug build. Used by kit/store.

It makes its own simulators and deletes them, so it never touches one that someone is using. It still waits for a turn in
the Mac's one queue (turns.py) while it has one on, because memory is what runs out.
"""
import json
import shutil
import time
import tomllib

import apple
import marked
import turns

# https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/
# Our folder, what asc calls it, what Apple calls it back, and the sizes in pixels Apple takes for it.
SIZES = {
    "large": ("IPHONE_67", "APP_IPHONE_67", {(1320, 2868), (1290, 2796), (1260, 2736)}),
    "medium": ("IPHONE_61", "APP_IPHONE_61", {(1206, 2622), (1179, 2556)}),
}
MOST = 10
WAIT = 1200  # seconds for a turn
STILL, PATIENCE = 0.7, 25  # seconds between two looks, and before giving up


def scenes(app):
    """What to take, in the order people see it, without what isn't ready."""
    path = app["root"] / "metadata/scenes.toml"
    settings = tomllib.loads(path.read_text())
    listed = [scene for scene in settings.get("scene", [])
              if "feature" not in scene or marked.ready(scene["feature"], app["features"], f"scenes.toml, {scene.get('name')}")]
    names = [scene["name"] for scene in listed]
    if len(set(names)) != len(names): raise apple.Stop("scenes.toml has the same name twice", 2)
    if not 1 <= len(listed) <= MOST: raise apple.Stop(f"scenes.toml has {len(listed)} pictures, and Apple takes 1 to {MOST}", 2)
    return settings, listed


def tool(*command, timeout=180):
    code, out, error = apple.run(*command, timeout=timeout)
    if code: raise apple.Stop(f"{' '.join(map(str, command[:3]))}: {apple.last(error or out)}", 2)
    return out


def simctl(*words, **options): return tool("/usr/bin/xcrun", "simctl", *words, **options)


def blank(png):
    """Whether there's nothing below the status bar: the launch screen, which is as still as a finished one."""
    small = png.with_suffix(".bmp")
    tool("/usr/bin/sips", "-s", "format", "bmp", "--resampleWidth", 100, png, "--out", small)
    data = small.read_bytes()
    start, width, height, depth = (int.from_bytes(data[at:at + size], "little", signed=True) for at, size in ((10, 4), (18, 4), (22, 4), (28, 2)))
    step, row = depth // 8, (width * depth // 8 + 3) // 4 * 4
    lines = [data[start + n * row:start + n * row + width * step] for n in range(abs(height))]
    if height > 0: lines.reverse()  # a BMP starts at the bottom unless its height is negative
    body = b"".join(lines[len(lines) // 10:])
    return all(max(body[part::step]) - min(body[part::step]) < 24 for part in range(3))


def still(device, path):
    """Waits until two pictures in a row are the same, so nothing is caught halfway through moving."""
    end, before = time.monotonic() + PATIENCE, None
    time.sleep(1.5)
    while time.monotonic() < end:
        simctl("io", device, "screenshot", "--type=png", path)
        now = path.read_bytes()
        if now == before and not blank(path): return
        before = now
        time.sleep(STILL)
    if blank(path): raise apple.Stop(f"{path.stem} is an empty screen after {PATIENCE} s. Does the app open with those arguments?")
    raise apple.Stop(f"{path.stem} never stopped moving in {PATIENCE} s. Is something on it animated, or a text cursor blinking?")


def convert(png, jpeg, width=None):
    """JPEG, because Apple refuses pictures with an alpha channel. Returns the size in pixels."""
    tool("/usr/bin/sips", "-s", "format", "jpeg", "-s", "formatOptions", "best", *(["--resampleWidth", width] if width else []), png, "--out", jpeg)
    facts = tool("/usr/bin/sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", jpeg)
    values = dict(line.strip().split(": ") for line in facts.splitlines() if ": " in line)
    if values["hasAlpha"] != "no": raise apple.Stop(f"{jpeg.name} still has an alpha channel")
    return int(values["pixelWidth"]), int(values["pixelHeight"])


def take(app, built, kind, listed, looks, save):
    """Every scene from a fresh install, in a simulator of our own, once it's our turn."""
    about, end, mine = {"worktree": str(app["root"]), "mode": "store shots"}, time.monotonic() + WAIT, []
    try:
        # So that no lane in this worktree builds the app again while it's being installed.
        mine.append(turns.take("turn in this worktree", [turns.worktree(app["root"])], about.copy(), end)[0])
        mine.append(turns.take("simulator", turns.simulators(app, end), about.copy(), end)[0])
        photograph(app, built, kind, listed, looks, save)
    except turns.Ended as ended: raise apple.Stop(ended.note, ended.code)
    finally:
        for lock in mine: lock.free()


def photograph(app, built, kind, listed, looks, save):
    # A debug build shows features that are still being built. These pictures mustn't.
    hidden = [word for name in marked.building(app["features"]) for word in (f"-flag.{name}", "NO")]
    work = app["root"] / "build/store/work"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    device = simctl("create", f"{app['slug']}-store", kind).strip()
    try:
        simctl("bootstatus", device, "-b", timeout=300)
        simctl("status_bar", device, "override", "--time", "9:41", "--dataNetwork", "wifi", "--wifiMode", "active", "--wifiBars", "3",
               "--cellularMode", "active", "--cellularBars", "4", "--operatorName", "", "--batteryState", "charged", "--batteryLevel", "100")
        for scene in listed:
            for look in looks:
                simctl("ui", device, "appearance", look)
                apple.run("/usr/bin/xcrun", "simctl", "uninstall", device, app["bundle_id"])
                simctl("install", device, built)
                simctl("launch", device, app["bundle_id"], *scene.get("arguments", "").split(), *hidden, "-AppleLanguages", "(en-US)", "-AppleLocale", "en_US")
                png = work / f"{scene['name']}.png"
                still(device, png)
                save(png, scene, look)
    finally:
        apple.run("/usr/bin/xcrun", "simctl", "shutdown", device)
        apple.run("/usr/bin/xcrun", "simctl", "delete", device)
        shutil.rmtree(work, ignore_errors=True)


def store(app, built):
    settings, listed = scenes(app)
    out = app["root"] / "build/store/pictures"
    shutil.rmtree(out, ignore_errors=True)
    for size, (_, _, pixels) in SIZES.items():
        (out / size).mkdir(parents=True)

        def save(png, scene, _):
            # Apple shows them in the order of their file names.
            jpeg = out / size / f"{listed.index(scene) + 1:02}-{scene['name']}.jpg"
            got = convert(png, jpeg)
            if got not in pixels: raise apple.Stop(f"{settings[size]} makes pictures of {got[0]} x {got[1]}, which isn't a {size} size. Change it in scenes.toml", 2)
            print(f"  {jpeg.relative_to(app['root'])}", flush=True)

        take(app, built, settings[size], listed, [settings.get("appearance", "light")], save)
    # What they show, so that old ones aren't sent by mistake.
    (out / "from.json").write_text(json.dumps({"commit": apple.git(app["root"], "rev-parse", "HEAD"), "names": [scene["name"] for scene in listed]}) + "\n")
    return f"{len(listed)} pictures in {len(SIZES)} sizes, in build/store/pictures. Look at every one"


def site(app, built):
    settings, listed = scenes(app)
    out = app["root"] / "site/public/screens"
    out.mkdir(parents=True, exist_ok=True)
    listed = [scene for scene in listed if scene.get("site")]

    def save(png, scene, look):
        convert(png, out / f"{scene['name']}-{look}.jpg", width=880)
        print(f"  site/public/screens/{scene['name']}-{look}.jpg", flush=True)

    take(app, built, settings["medium"], listed, ["light", "dark"], save)
    return f"{len(listed)} pictures in light and dark. Look at them with kit/site preview"


def problems(folder):
    """Checks a folder of pictures before it's sent."""
    found = []
    for size, (_, _, pixels) in SIZES.items():
        files = sorted((folder / size).glob("*.jpg"))
        if not 1 <= len(files) <= MOST: found.append(f"{size}: {len(files)} pictures, and Apple takes 1 to {MOST}")
        for path in files:
            facts = tool("/usr/bin/sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", path)
            values = dict(line.strip().split(": ") for line in facts.splitlines() if ": " in line)
            if (int(values["pixelWidth"]), int(values["pixelHeight"])) not in pixels: found.append(f"{size}/{path.name} is {values['pixelWidth']} x {values['pixelHeight']}")
            if values["hasAlpha"] != "no": found.append(f"{size}/{path.name} has an alpha channel")
    return found

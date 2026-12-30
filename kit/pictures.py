"""Takes the App Store pictures, and the website's, from the debug build. Used by kit/store.

It makes its own simulators and deletes them, so it never touches one that someone is using. It still waits for a turn in
the Mac's one queue (turns.py) while it has one on, because memory is what runs out.
"""
import json
import shutil
import time

import apple
import marked
import screen
import turns

# https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/
# Our folder, what asc calls it, what Apple calls it back, and the sizes in pixels Apple takes for it.
SIZES = {
    "large": ("IPHONE_67", "APP_IPHONE_67", {(1320, 2868), (1290, 2796), (1260, 2736)}),
    "medium": ("IPHONE_61", "APP_IPHONE_61", {(1206, 2622), (1179, 2556)}),
    "ipad": ("IPAD_PRO_3GEN_129", "APP_IPAD_PRO_3GEN_129", {(2064, 2752), (2048, 2732)}),
}
MOST = 10
WAIT = 1200  # seconds for a turn


def sizes(app):
    return {size: about for size, about in SIZES.items() if size != "ipad" or app.get("ipad")}


def scenes(app):
    """What to take, in the order people see it, without what isn't ready."""
    import tomllib  # here, so that an old Python gets as far as config.load, which finds a newer one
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
            simctl("ui", device, "appearance", looks[0])
            apple.run("/usr/bin/xcrun", "simctl", "uninstall", device, app["bundle_id"])
            simctl("install", device, built)
            simctl("launch", device, app["bundle_id"], *scene.get("arguments", "").split(), *hidden, "-AppleLanguages", "(en-US)", "-AppleLocale", "en_US")
            picture = None
            for look in looks:
                # Changed while the app is open: one that opens right after a change can start in the old look and keep it.
                if picture: simctl("ui", device, "appearance", look)
                png = work / f"{scene['name']}.png"
                picture, fine = screen.take(device, app["bundle_id"], png, unlike=picture)
                if not fine: raise apple.Stop(f"{png.stem} never stopped moving, or looks the same in {look}. Is something on it animated, or a text cursor blinking?")
                save(png, scene, look)
    finally:
        apple.run("/usr/bin/xcrun", "simctl", "shutdown", device)
        apple.run("/usr/bin/xcrun", "simctl", "delete", device)
        shutil.rmtree(work, ignore_errors=True)


def store(app, built):
    settings, listed = scenes(app)
    out = app["root"] / "build/store/pictures"
    shutil.rmtree(out, ignore_errors=True)
    for size, (_, _, pixels) in sizes(app).items():
        kind = app["ipad_simulator"] if size == "ipad" else settings[size]
        (out / size).mkdir(parents=True)

        def save(png, scene, _):
            # Apple shows them in the order of their file names.
            jpeg = out / size / f"{listed.index(scene) + 1:02}-{scene['name']}.jpg"
            got = convert(png, jpeg)
            if got not in pixels: raise apple.Stop(f"{kind} makes pictures of {got[0]} x {got[1]}, which isn't a size Apple takes for {size}. Change it in {'app.toml' if size == 'ipad' else 'scenes.toml'}", 2)
            print(f"  {jpeg.relative_to(app['root'])}", flush=True)

        take(app, built, kind, listed, [settings.get("appearance", "light")], save)
    # What they show, so that old ones aren't sent by mistake.
    (out / "from.json").write_text(json.dumps({"commit": apple.git(app["root"], "rev-parse", "HEAD"), "names": [scene["name"] for scene in listed]}) + "\n")
    return f"{len(listed)} pictures in {len(sizes(app))} sizes, in build/store/pictures. Look at every one"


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


def problems(app, folder):
    """Checks a folder of pictures before it's sent."""
    found = []
    for size, (_, _, pixels) in sizes(app).items():
        files = sorted((folder / size).glob("*.jpg"))
        if not 1 <= len(files) <= MOST: found.append(f"{size}: {len(files)} pictures, and Apple takes 1 to {MOST}")
        for path in files:
            facts = tool("/usr/bin/sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", path)
            values = dict(line.strip().split(": ") for line in facts.splitlines() if ": " in line)
            if (int(values["pixelWidth"]), int(values["pixelHeight"])) not in pixels: found.append(f"{size}/{path.name} is {values['pixelWidth']} x {values['pixelHeight']}")
            if values["hasAlpha"] != "no": found.append(f"{size}/{path.name} has an alpha channel")
    return found

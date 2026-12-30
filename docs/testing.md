# Testing

Three layers. Put a test in the cheapest one that would still catch the bug. `kit/rules` keeps the slow ones few.

| Layer | Folder | Run | Needs |
| --- | --- | --- | --- |
| Unit | `Tests/Unit` | `kit/lane quick` | this Mac only, seconds |
| Simulator | `Tests/Simulator` | `kit/lane check` | the app in a simulator |
| End to end | `Tests/EndToEnd` | `kit/lane e2e` | the app, driven by taps, minutes |

**Unit, nearly always.** The app's code is also built as a framework for the Mac, so these need no simulator. Start with
`AppModel.test()` or `World.isolated()`: a fixed clock, settings in a dictionary and a database in memory. `World.live()`
stops a unit test on purpose, because it would touch the Mac's own settings and files. A test that needs files makes a
`TestFolder`. To test a screen, test what it decides, as a plain value in `App/Core`.

**Simulator, when an iPhone has to do it.** The first line says why: `// Simulator: why`.

**End to end, almost never.** One journey shows that the screens are joined up. `ScenesTests` runs Apple's accessibility
check on every preview scene, in light, and again in dark at the largest text, so a new scene is checked with no new test.
Wait with `waitForExistence`. Don't sleep, and don't name today's date.

Apple's check gets some things wrong. `ScenesTests` leaves those out, each for one narrow reason, and `build/e2e.log` lists
them as "left out". Some it can only recognise by an `.accessibilityIdentifier`:

| Identifier | Give it to | What's left out |
| --- | --- | --- |
| `pinned-bar` | a bar of your own that text scrolls under, with `.accessibilityElement(children: .contain)` | that text's contrast and cut-off. The bar's own words are still checked |
| `scaled` | text drawn smaller with `scaleEffect` | cut-off text |
| `steps` | the list of steps while cooking | cut-off and faint text of the steps that aren't current, or at its fading edges |
| `ticked` | a row with a check mark beside a few words | contrast. Only use it for colours that `PaletteTests` checks |

**Fuzzing.** `FuzzTests` tries random steps and awkward values with fixed seeds. For a longer look:
`TEST_RUNNER_FUZZ_SEED=1000 TEST_RUNNER_FUZZ_ROUNDS=300 kit/lane quick`. When it finds something, add a small test for it.

**Files that can't load on a Mac**, such as Apple's contact picker, need a stand-in with the same names in `Tests/OnMac`,
and an `excludes` line for the real one under `OnMac` in project.yml.

## Preview scenes

`kit/lane run -screen recipes` opens a scene with invented data. Each feature lists its own in `<Name>Preview.swift`.
`-screen list` names them all. `App/Core/LaunchOptions.swift` has the other launch arguments.

## When saved data changes

Before the first release, change the models freely, and `Version1` in `Tests/Unit/UpgradeTests.swift` with them.

After it, what people have saved must still open, and `Version1` never changes. `UpgradeTests` opens what it saved with
today's app.

- **A new model, or a new property with a default:** SwiftData adds it by itself. Extend `UpgradeTests` to expect it.
- **Anything else:** first look for a way to add instead. Renaming or removing a property loses what's in it.
- **Values that have to be worked out from old ones** need a second version. In `App/Shell/Storage.swift`, put copies of
  the old models in `SchemaV1`, as `Version1` has them. Add `SchemaV2`, whose models are the features' own, and a stage
  between them in `UpgradePlan`. Then open `SchemaV2` in `Storage.open`.

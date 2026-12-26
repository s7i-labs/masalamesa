# State

## The owner decided
Newest first: the date, their words, and what it replaces. The day-one answers are in app.toml under [decisions].

- 26 December 2026: "Create and push": the private repo s7i-labs/masalamesa. The website stays unpublished.
- 26 December 2026: "Update to newer logo", with a molcajete on fire, on cream. It's the icon and on the website, and replaces
  the seal. Only the grain of the paper behind it was evened out.
- 26 December 2026: "just get private testflight running", with a second internal tester.
- 26 December 2026: "It's okay to have annotations like is my meat ready, and open a modal with temperature". A button on
  the card after the cooking. It replaces the temperatures inside the steps.
- 26 December 2026: "Remove these patronizing screens. We're a recipe app". No cards about washing hands or checking with a
  thermometer. Temperatures stay, inside the cooking step.
- 26 December 2026: "Show measurements on this screen. How much cheddar should I grate?" Each card lists the amounts its
  step uses.
- 26 December 2026: "Setup the App Store Connect. Create the app and add me as a private TestFlight tester".
- 26 December 2026: "This looks like a caricature. A design language doesn't you use every element in every screen". Bunting,
  patterns and outlines are gone, and there's one strong colour. docs/brand.jpg gives colours and type, not decoration.
- 25 December 2026: "I really like the molcajete too if you need another option". It's the app icon and a recipe drawing.
  It replaces the taco and marigold from the seal in docs/brand.jpg, which turned to clutter at Home Screen size. Then sent docs/icon-options.jpg, then
  the finished seal, which is the icon. "Maybe just drop all black dots from the icon": done. The website has a plainer
  drawing of it.
- 25 December 2026: sent docs/brand.jpg, docs/mood.jpg and Sherito the tiger. They decide the look. They replace the
  colours picked on day one.
- 25 December 2026: "Yes for timer permissions". Alarms are asked for at the first timer.
- 25 December 2026: "Create placeholders. I'll add recipes later". The six recipes are samples, and say so.
- 25 December 2026: "we should list allergens and dietary labels on recipes. No global bans on anything".
- 25 December 2026: "FDA is good", for food safety. Only fda.gov, not the other two sites that were suggested.
- 25 December 2026: "Lowest rating". `adults_only` is false.
- 25 December 2026: "Let's get started on Masala Mesa", with the ID dev.s7i.masalamesa.

## Now
- 26 December 2026: the app is in App Store Connect, with an internal group and two testers, who have build 1. The code is on
  GitHub, private. The website isn't published: `kit/doctor` lists what's next.

- The first round is built: recipes, swiping, timers, favorites, on iPhone and iPad.

## Waiting on
- The owner: real recipes. The description in metadata/source says FILL IN until then, so the page can't be sent to Apple.
- The owner: whether the pictures in docs/ and Sherito are ours to publish. `third_party_content = false` says they are.

## Log
- 26 December 2026: alarms never asked for permission, as Xcode ignored the reason as a build setting. It's in Info.plist
  now, with a test. The simulator (iOS 27.2) can't show Apple's question, so ringing is unproven until a real iPhone does.
- 26 December 2026: cards list their amounts. The accessibility check failed now and then on the recipe list: text showed
  between the timer bar and the tab bar (fixed), and the check couldn't name rows below the edge (contrast is now checked first).
- 26 December 2026: looked at on iPad, and the journeys work there too: they looked for the tabs where an iPhone has them.
- 2026-12-26 11:45: Uploaded build 1 of 1.0 (df21ae72e) to TestFlight.
- 2026-12-26 11:47: Build 1 is with testers (Internal), notes added.

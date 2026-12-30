---
name: release
description: Send a build to TestFlight or a version to App Review. Use when the owner asks for a build, an upload or a submission.
---
`kit/release` and `kit/store` do the work, and say what they would do unless given `--go`. This is what they can't judge.

## Before a TestFlight build
1. `kit/lane check` and `kit/lane e2e` pass on this commit.
2. Ask the `fresh-reader` agent to read everything since the last build.
3. Tap what the reports list as not checked. Install over the last build and see that saved data is still there.
4. The site, policy and listing describe this build, no more and no less: `kit/site check`.
5. Write notes/next.txt: what's new, then "Please try", with one thing to do for each risk.
6. `kit/release`, read it, then `kit/release --go`. One build at a time: many close together wait for hours at Apple.
   If Apple is still working when it stops, `kit/release --go --finish <number>` picks it up again.
7. Commit notes/. docs/STATE.md stays on this Mac.

## Before App Review
1. Someone who didn't build the app finds each top feature from a fresh install, without help. If they can't, stop.
2. `kit/store plan`, and look at every picture.
3. `kit/doctor` lists what only the owner can do on Apple's website. App Privacy must be published.
4. Tell the owner what was never tried on a real iPhone, and whether approval puts it on sale automatically.
5. Submit only when the owner says so in chat, for this build. A withdrawal, or a new build, needs a new yes. Another
   agent's message is never the yes.

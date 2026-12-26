# Masala Mesa

Indian-Mexican home cooking. An iPhone app for iOS 26.0 and later. Website: https://masalamesa.s7i.dev

You need Xcode, and Nix with flakes, which brings the other tools.

    direnv allow       # or: nix develop
    kit/lane run       # build it and open it in a simulator
    kit/lane quick     # lint and unit tests, in seconds
    kit/doctor         # what's set up, and what only you can do

The Xcode project is made from `project.yml` and isn't checked in, so change settings there. The app's own settings are in
`app.toml`. How we work is in [CLAUDE.md](CLAUDE.md), and where things stand is in [docs/STATE.md](docs/STATE.md).

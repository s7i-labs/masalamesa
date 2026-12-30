# Masala Mesa

Indian-Mexican home cooking. A recipe app for iPhone and iPad, iOS 26.0 and later. You go through a recipe one step at a
time, and its timers start by themselves. No account, ads or tracking. Website: https://masalamesa.s7i.dev

**Have a recipe?** [CONTRIBUTING.md](CONTRIBUTING.md) says how to send it. You don't need to write code.

## Build it

You need a Mac with Xcode, and Nix with flakes, which brings the other tools.

    direnv allow       # or: nix develop
    kit/lane run       # build it and open it in a simulator
    kit/lane quick     # lint and unit tests, in seconds
    kit/doctor         # what's set up, and what only you can do

The Xcode project is made from `project.yml` and isn't checked in, so change settings there. The app's own settings are in
`app.toml`. How we work is in [CLAUDE.md](CLAUDE.md).

## Find your way

| Folder | What it has |
|---|---|
| `App/Features/Recipes/Book` | the recipes, one file each. [docs/recipes.md](docs/recipes.md) explains them |
| `App/Core` | what the app decides, without screens, and tested on the Mac |
| `App/Features` | the screens: recipes, cooking, timers |
| `App/Shell` | what the features share, and `World.swift`, the only file that touches the system |
| `Widget` | the countdown on the Lock Screen and in the Dynamic Island |
| `site`, `policy`, `metadata` | the website, the privacy policy and the App Store page |
| `kit` | scripts for building, checking and releasing |

## License

The code is under the [Apache License 2.0](LICENSE), and the recipes are under
[Creative Commons Attribution 4.0](LICENSE-recipes). The name, the icon and Sherito the tiger are
neither: please give your own version another name and other pictures. [NOTICE](NOTICE) has the details.

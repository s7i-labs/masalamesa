# Adding a recipe

One file for each recipe, in `App/Features/Recipes/Book/`. Nothing else needs to change. Copy one that's there, then run
`kit/lane quick`: it reads every recipe and says what's wrong with it.

| Field | What it is |
|---|---|
| `id` | the file's name without `.json`. Favorites are saved by it, so never change it after a release |
| `sample` | `true` shows "Sample" and "nobody has tested it". Set `false` once someone has cooked it |
| `look` | the drawing: `marigold`, `chile`, `taco`, `samosa`, `coriander` (an agave) or `molcajete` |
| `minutes` | from start to finish, waiting included |
| `ingredients` | `amount`, `name` and `contains`, in the order they're used. An `amount` starts with a number, such as `1 1/2 cups`, `2-3` or `2 cans (15 oz)`, or is `to taste`, `as needed` or `a pinch`. The size of each piece goes in the name, as it stays the same: amount `2`, name `salmon fillets, 6 oz each`. The app works out half and double from it, and `kit/recipes` says when it can't. Write `1 onion` as amount `1` and name `onion`: the app makes it "2 onions" |
| `serves` | how many people it's for. ½× and 1½× are only offered for an even number |
| `prep` | what to get ready before cooking. The steps come in this order, so put what has to wait, such as a marinade, early |
| `cook` | the rest, in order. Put what can be done while a timer runs right after the step that starts it |
| `uses` | on every step, even as `[]`: the names of the ingredients it handles, written as in `ingredients`. The step shows how much of each. If two steps each use part of something, list it as two ingredients, such as "butter for the sauce" and "butter for the top" |
| `timer` | on a step, if it needs one. It starts by itself when they go on to the next step, so write the step as the thing that starts the wait: "Put it in the oven". Its `checks` are reminders partway, each with a `name` that says what to do, "Flip the quesadillas", and the `minutes` after the start. They ring too, so only where the dish needs it |
| `after` | on a step that has to wait: the names of the earlier timers that must be done first. The screen says "Wait for" it, and going on is only looking ahead: no later timer starts until this one is done or cancelled. On any other step it says "While the timer runs" |
| `reminder` | one line on a step, at the moment it matters: "Is the oven heating up?". Only about this dish |
| `ready` | `poultry`, `groundMeat`, `wholeCut` or `fish`, on the step after the one that cooks it. Adds "Is the meat ready?", which opens the temperature. Don't write temperatures for meat in the steps |

## How it gets to people

We publish the website by hand after merging to `main`, and with it every recipe in one file, `/recipes/v1.json`, with one hash of it
beside it. The app reads the hash at every launch, when someone comes back to it, and when they tap the refresh button. If it's a new one,
it downloads the file. If a dish someone is cooking changed, all of it waits until they're done. Builds up to 14 download
it once a day, and not while someone cooks. The recipes also come with each version of the app, for when there's no
connection. The app checks each one again, with `App/Core/RecipeCheck.swift`, and leaves out what isn't right.

People keep old versions of the app, and those read the same file. So:

- What a field means never changes, and none is removed.
- A new word for `look`, `contains` or `ready` is safe: older versions leave out the recipes that have one.
- A new field that people have to know about, such as a warning, isn't: older versions wouldn't show it. It needs a
  `v2.json`, beside the old file.
- A recipe that's taken out of Book is gone the next time someone opens the app, or within a day or so in builds up to 14. Use that if one turns out to be wrong.

## `contains` decides the labels

Every ingredient needs it, even as `[]`. The allergens and "Vegan", "Vegetarian" and "No gluten ingredients" are worked out
from it and can't be typed in, so a wrong `contains` gives a wrong label. Read the packet you cooked with.

| Word | For |
|---|---|
| `milk` `eggs` `fish` `shellfish` `treeNuts` `peanuts` `wheat` `soybeans` `sesame` | the FDA's nine [major food allergens](https://www.fda.gov/food/nutrition-food-labeling-and-critical-foods/food-allergies). `shellfish` is crab, shrimp and other crustaceans |
| `gluten` | rye, barley and what's made from them. `wheat` already counts |
| `beef` `pork` | those, and stock, lard or gelatin made from them |
| `meat` | any other, such as chicken or lamb. Also mollusks such as clams, so that they're never called vegetarian |
| `animal` | from an animal but not its meat, such as honey |

Easy to miss: wheat in hing (asafoetida) and soy sauce, milk and sesame in buns, fish in Worcestershire sauce, animal
rennet in cheese, lard in refried beans and flour tortillas, nuts in mole.

## Facts that could hurt someone

Only from fda.gov (`fact_sources` in app.toml). The temperatures, read on 25 December 2026 at
[Safe Food Handling](https://www.fda.gov/food/buy-store-serve-safe-food/safe-food-handling): poultry 165°F, ground meat
160°F, whole cuts of beef, pork and lamb 145°F and 3 minutes' rest, fish 145°F, egg dishes 160°F, leftovers 165°F. Food goes
in the refrigerator within 2 hours. A recipe with raw meat or fish has a step with
`ready`, and the temperatures are in `App/Core/Recipe.swift`. The app doesn't say where to put the thermometer, so neither
do we.

## Only steps that make the dish

No steps about washing hands, cleaning up or how to use a thermometer. The app is a recipe, not a lesson.

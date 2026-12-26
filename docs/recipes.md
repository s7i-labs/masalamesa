# Adding a recipe

One file for each recipe, in `App/Features/Recipes/Book/`. Nothing else needs to change. Copy one that's there, then run
`kit/lane quick`: it reads every recipe and says what's wrong with it.

| Field | What it is |
|---|---|
| `id` | the file's name without `.json`. Favorites are saved by it, so never change it after a release |
| `sample` | `true` shows "Sample" and "nobody has tested it". Set `false` once someone has cooked it |
| `look` | the drawing: `marigold`, `chile`, `taco`, `samosa`, `coriander` (an agave) or `molcajete` |
| `minutes` | from start to finish, waiting included |
| `ingredients` | `amount`, `name` and `contains`, in the order they're used |
| `prep` | steps that can be done in any order. These cards can be put off |
| `cook` | steps that must stay in order |
| `uses` | on every step, even as `[]`: the names of the ingredients it handles, written as in `ingredients`. Its card shows how much of each. If two steps each use part of something, list it as two ingredients, such as "butter for the sauce" and "butter for the top" |
| `timer` | on a step, if it needs one. It starts by itself when the step is swiped away as done, so write the step as the thing that starts the wait: "Put it in the oven" |
| `ready` | `poultry`, `groundMeat`, `wholeCut` or `fish`, on the step after the one that cooks it. Adds "Is the meat ready?", which opens the temperature. Don't write temperatures for meat in the steps |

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
`ready`, and the temperatures are in `App/Core/Recipe.swift`. The page doesn't say where to put the thermometer, so neither
do we.

## Only steps that make the dish

No cards about washing hands, cleaning up or how to use a thermometer. The app is a recipe, not a lesson.

# Helping with Masala Mesa

## Send a recipe

You don't need to write code, or a Mac. If you'd rather not write a file either, [send it in your own
words](https://github.com/s7i-labs/masalamesa/issues/new?template=1-recipe.yml), and we'll make the file. Otherwise:

1. Cook it, and write down what you did. We only take recipes that someone has made. The ones
   marked as samples came with the app's first builds, and nobody has cooked them yet.
2. Copy a file in [App/Features/Recipes/Book](App/Features/Recipes/Book) and change it. [docs/recipes.md](docs/recipes.md)
   explains each field. Set `sample` to `false`, as you've cooked it. One recipe in each pull request.
3. Read the packets for `contains`. The allergens people see come from it, so a mistake there can hurt someone.
4. Open a pull request. A check tells you what's missing. If you have Swift, `kit/recipes` runs the same one.

Then one of us reads it, with the allergens and the cooking of meat first. Merging it doesn't send it to
people yet: we publish the website by hand. After that the app gets it the next time someone opens it, without an update.

**In your own words.** A list of ingredients is anyone's to use, but the way someone wrote the steps is theirs. Don't copy
from a book, a website or an AI's copy of one. If a recipe follows someone else's, say whose in the pull request.

## Something wrong with a recipe

Open an issue. If it's an allergen or could make someone ill, say so in the title: we take the recipe out first, and look
into it after.

## Change the code

For more than a small fix, open an issue first, so nobody's work is wasted. The [README](README.md) says how to build it,
and [CLAUDE.md](CLAUDE.md) how the code is written. Run `kit/lane quick` before you send it.

- **No packages, accounts, ads or tracking.**
- **The app sends nothing about anyone.** It asks our website for recipes, and that's all.
- **It has to work with the largest text and with VoiceOver.**
- **The website and policy match the app.** A change to what the app saves or sends changes `policy/` too.

## The license of what you send

Code is under the [Apache License 2.0](LICENSE), as its section 5 says. Recipes are under
[Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/), so that anyone may cook, change and share
them if they say where they're from. What you send comes under the same license as what's here, and by sending it you say that
you have the right to share it that way. [GitHub's terms](https://docs.github.com/en/site-policy/github-terms/github-terms-of-service#6-contributions-under-repository-license)
say so too. It stays yours, and there's nothing else to sign. Your commit shows that it's from you. The app doesn't show names
yet. The name and artwork aren't
part of either: see [NOTICE](NOTICE).

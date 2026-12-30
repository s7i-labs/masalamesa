# App Store answers, and why

The owner gives these on Apple's website. Check them against the code when a build changes what is saved, sent or said.

## App Privacy: Data Not Collected

Apple counts data as [collected](https://developer.apple.com/app-store/app-privacy-details/) when it's sent off the
device so that we or a partner can read it for longer than it takes to answer a request. "Do you or your third-party
partners collect data from this app?" is **No**. Then press **Publish**: nothing can be submitted before that, and no
tool can see whether it was done.

| What the code does | Where | Collected? |
|---|---|---|
| Saves favorites, notes, finished recipes, cooking progress and timers on the device, with syncing off | `App/Features/`, `App/Shell/Storage.swift` | No, never sent |
| Gives iOS a timer's name and end, so that its alarm can ring | `App/Shell/World.swift` | No, it stays on the device |
| Saves the settings people change on the device | `App/Core/SavedSettings.swift` | No, never sent |
| Writes a copy to a file, where the person chooses | `App/Shell/SavedCopy.swift` | No. The person saves it, through Apple's screen |
| Shares the ingredients that aren't ticked off, or a recipe, as text | `App/Features/Recipes/RecipeDetailView.swift` | No. The person sends it, through Apple's screen |
| Opens the privacy policy in the browser | `App/Shell/SettingsView.swift` | No. Nothing is added to the address |

Add a row for each feature that saves, shows outside the app or sends anything. Crash reports people choose to share come
from Apple, which doesn't ask us to declare what it collects itself.

**Tracking:** No. **Privacy policy:** https://masalamesa.s7i.dev/privacy. **Privacy choices URL:** leave empty.

## Age rating

The answers are in `age-rating.json`, all No or None to start with. Answer them honestly from Apple's
[definitions](https://developer.apple.com/help/app-store-connect/reference/age-ratings-values-and-definitions/), and
write down here why any of them changed. If `adults_only` is true in app.toml, `kit/store` raises the result to 18+.

| Answer that isn't No or None | Why |
|---|---|

## Category

In app.toml, the closest single one. "Medical" and "Health & Fitness" bring the medical device question with them.

## The rest

- **Medical device:** No, unless `regulated` is true in app.toml. It's a legal statement, so the owner gives it, under App
  Compliance. Apple asks when the category is a health one, or medical information is "Frequent".
- **Content rights:** `third_party_content = false` under [decisions] in app.toml says that every word, picture and sound
  is ours. `kit/store apply` sends it only when that line is there.
- **Export compliance:** answered in the build. `ITSAppUsesNonExemptEncryption` is false in project.yml.
- **Accessibility labels:** leave them blank until each one has been tried on a real iPhone.
- **Mac and Vision Pro:** off, unless someone has tried the app there.

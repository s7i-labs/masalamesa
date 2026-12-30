# The website: masalamesa.s7i.dev

A home page (`/`, also the App Store support page) and the privacy policy (`/privacy`). No scripts, no trackers. The
security header in `public/_headers` blocks both.

| Where | What |
|---|---|
| `pages/` | the two pages, without the parts that belong to one feature |
| `features/*.html` | the home page's "What's inside", one file for each feature, in the order of their names |
| `../policy/*.html` | what the policy says about each thing the app does, one file for each |
| `drawings/*.svg` | stand-ins for pictures that haven't been taken yet |
| `public/` | the stylesheet, icon and headers, copied as they are |

A feature adds its own files, so two people's work doesn't meet in one page. When the app changes what it saves or
sends, change `policy/` in the same commit, and the date in `pages/privacy.html`.

    kit/site preview          # look at it on this Mac
    kit/site check            # links, contrast, tags, the policy's date
    kit/site images           # draw og.png and the touch icon again, after changing og.svg or icon.svg
    kit/store shots --site    # real pictures of the app, light and dark

## Putting it online (owner, once)

Cloudflare dashboard, Workers & Pages, Create, Import a repository, `s7i-labs/masalamesa`. Paste these, don't type them:

| Setting | Value |
|---|---|
| Project name | `masalamesa` |
| Production branch | `main` |
| Root directory | `site` |
| Build command | leave empty |
| Deploy command | `npx wrangler deploy` |
| Preview command | `npx wrangler deploy --dry-run` |
| Build watch paths | `site/*`, `policy/*`, `app.toml`, `kit/*`, `App/Features/Recipes/Book/*` |

The import screen may not show the last four. Then its first build fails: set them in Settings, Builds, and retry.
Until the first real deploy the address says "Hello world". It's done when `kit/doctor` says the site is live.

After that, each push to `main` publishes it. Or once from this Mac: `cd site && npm ci && npx wrangler deploy`.

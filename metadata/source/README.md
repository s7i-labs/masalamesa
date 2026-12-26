# The App Store page's words

`kit/store plan` checks these against Apple's limits. Write "FILL IN" where something is still missing: it stops the
page from being sent.

A line that starts with a feature's name in double square brackets is left out until app.toml says that feature is
"ready". With `!` before the name it's the opposite. Alone on a line, the mark covers everything down to `[[end]]`.

    [[timer]]• Time it with one tap
    [[!timer]]• Note the time yourself

| File | Limit | For |
|---|---|---|
| name, subtitle | 30 | what people see first. Don't repeat words from here in the keywords |
| keywords | 100 bytes | words people search for, with commas and no spaces |
| promotional-text | 170 | the line above the description. It can change without a review |
| description | 4000 | what it does, in the order people will meet it. Plain words, nothing Apple can't check |
| whats-new | 4000 | from the second version on |
| review-notes | 4000 | for App Review only: how to see everything in a few minutes |

The contact for App Review is never kept here. The owner types it into App Store Connect.

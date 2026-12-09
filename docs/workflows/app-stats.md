Update the private App Store stats dashboard with the latest App Store Connect numbers.

## Setup (already done)

- `Extras/local/app-stats/config.json` (git-ignored) holds the key ID, issuer ID, vendor number, app ID, the two Analytics request IDs and the dashboard's slug. The key's `.p8` is in `~/.appstoreconnect/private_keys/`.
- The key has the Admin role, because only Admin could sign the app up for Analytics. The script only ever reads with it. The sign-up was a one-time write: never send it again unless the owner asks.
- Raw reports stay in `Extras/local/app-stats/raw/` for good. Apple drops monthly sales reports after about a year, so these files are the only history past that. Never delete them.

## Steps

**1. Fetch**

```bash
ruby Extras/app-stats/fetch.rb
```

It downloads only what's new: yearly, monthly and the last 366 days of daily sales reports (8 at a time), exchange rates for days and months with tips, and every new Analytics file. Then it rewrites `totals.csv` and `breakdown.csv` in `Extras/local/app-stats/out/`. If it stops on an HTTP error, show the owner the error and stop.

**2. Analytics**

If the script reports Analytics files and the dashboard still shows "How people find the app" as waiting, the first reports have arrived. Read the files' real columns, then propose to the owner what to add to the script and the page (store page views to downloads, where downloads come from, deletions, crashes) before writing it. If a request shows `stoppedDueToInactivity`, tell the owner; don't re-request on your own.

**3. Swap the files into the dashboard**

The dashboard is a Data-type artifact, `dashboard_slug` in the config. For each of `totals` and `breakdown`:

1. `upload_asset` the CSV from `out/`.
2. `db_get` `datasets/<id>` for its version, then `db_write` an `update` with `ifVersion` that sets `source.url` to the new `/_blob/…` url and `updated` to `{at: <now in ISO UTC>, by: "/app-stats"}`.
3. `delete_asset` the file the old `source.url` named, once nothing names it.

The page is `Extras/app-stats/dashboard.html`. It's the source of truth: change the page there, then write it whole to `files/index.html`. Leave it alone on a routine update.

**4. Check**

`db_whoami` for the user id, then `db_get` `data/users/<id>/check` and `runs`. A `failed` check or any `runs` entry is a fault to fix or report.

**5. Report**

The dashboard link (https://claude.ai/artifact/UBK3zBfhMsBcSfX5NyFAuK) and, in a sentence or two, what moved since the last run: last full month's new downloads, and tips this year.

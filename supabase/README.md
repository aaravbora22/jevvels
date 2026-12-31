# Jevvels server setup

A copy of the live server, taken on 2026-12-29. Nothing here is connected to
the live server: editing these files changes nothing online.

| File | What it is |
|---|---|
| `migrations/20261229000000_live_setup.sql` | Tables, access rules, photo storage, functions and the nightly price job |
| `templates/recovery.html` | The password reset email |
| `config.toml` | Settings for the Supabase command line tool |
| `../powersync/sync-rules.yaml` | What PowerSync sends to each phone |

**Never run the SQL file on the live project.** It is for building a new, empty one.

| Supabase and PowerSync project | Used for |
|---|---|
| `jevvels_app` (PowerSync: `jevvels`) | Live, with the real users |
| `jevvels_prototype` | Testing. Built from the SQL file on 2026-12-29 and compared with live |

Each database change gets its own new file in `migrations/`. It is tested on the
prototype first, then the same file is run on live before a release.

## Metal prices

The server asks gold-api.com for prices every 30 seconds and puts them in
`live_metal_prices`, which keeps the last hour. Phones only read that table, so
more users never means more requests to gold-api.com. `metal_prices_usd` gets
one price a day, kept for good; the app does not use it yet.

## Two versions of the app

| App | App ID | Server | Run it with |
|---|---|---|---|
| Jevvels | `com.vasskep.jevvel` | `jevvels_app` | `flutter run` |
| Jevvels v2 | `com.vasskep.jevvel.v2` | `jevvels_prototype` | `flutter run --flavor v2` |

Both come from the same code. `lib/core/config/server.dart` holds the addresses. The
keys are in `.env` (live) and `.env.v2` (prototype), which are not in git; each
has one line, `SUPABASE_ANON_KEY=...`, with the publishable or anon key.

App Store builds never use `--flavor`. `ios/Flutter/check_version.sh` stops a
build that mixes the two up.

## Not in these files

- **The `delete-account` function.** The app calls it to delete an account, and
  its code is still only on the live server. It is set to "Verify JWT".
- **The metals.dev key.** The SQL file says `METALS_DEV_API_KEY` in its place.
  Until a real key is put in on the new server, no prices are fetched.
- **The PowerSync connection.** Set it up in the PowerSync dashboard: the
  database connection, Supabase login and the sync rules.
- **All user data**, and any other dashboard setting not listed here.

# WoW Forever 1.60.1.71619 update pack (for WoW Forever Bots 0.1.44)

Makes a **WoW Forever Bots 0.1.44** server accept and run the live WoW Forever client
build **1.60.1.71619** (22 December 2026).

Based on Karrz1/ForeverCore PR #664 ("Client build 71619: accept it and import live
hotfix pushes 115214-115258"). That PR is SQL-only: no core rebuild is needed.

## Download

- This repository: the apply script, the SQL files and this README.
- `data-71619.zip` (1.2 GB): the game data (dbc, maps, vmaps, mmaps) extracted from the
  official 1.60.1.71619 client, attached to the
  [v1.0.0 release](https://github.com/BrentRieck/wow-forever-71619-pack/releases/tag/v1.0.0).
  You can also skip it and let the script extract the data from your own client.

## Contents

| File | What it is |
|---|---|
| `apply-71619.ps1` | Does everything: SQL, configs, data, restart, checks |
| `files/2026_12_23_95_auth_classic_71619.sql` | `auth.build_info` row for 71619 (from PR #664) |
| `files/2026_12_23_60_hotfixes_forever_live_pushes_71619.sql` | Live hotfixes 115214-115258 (from PR #664; source: live DBCache mirror, 2026-12-23) |
| `data-71619.zip` | Game data (dbc, maps, vmaps, mmaps) extracted from the official 1.60.1.71619 client (optional) |

## Requirements

- WoW Forever Bots **0.1.44** or newer. If you are on 0.1.43, run `Update-WoWForever` first.
- WoW Forever client **1.60.1.71619** (the current Battle.net build).
- About 3 GB free for the bundled-data path, or about 45 GB free if you extract from your own client.
- Windows PowerShell 5.1 or PowerShell 7 (Linux/macOS).

## Quick start

Windows (from the folder you unzipped this pack into):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-71619.ps1 `
  -Root "C:\WoWForever" `
  -Client "C:\Program Files (x86)\World of Warcraft" `
  -DataZip .\data-71619.zip
```

Linux:

```bash
pwsh -NoProfile -File ./apply-71619.ps1 \
  -Root ~/forever-server/bots \
  -Client ~/forever-client-71619 \
  -DataZip ./data-71619.zip
```

Without the bundled data (the script runs the repack's `extract-data.ps1` against your
client instead; 10-20 minutes, 45 GB free):

```powershell
.\apply-71619.ps1 -Root "C:\WoWForever" -Client "C:\Program Files (x86)\World of Warcraft"
```

The script stops the server, applies the SQL, patches the configs, installs or extracts
the game data, points `config/client.txt` at the 71619 client, starts the server and
runs the checks. It is safe to run again.

## What the script changes

1. Adds `71619` to `repack/client-builds.txt`.
2. Stops the server with `repack/Stop-WoWForever.ps1` (characters are saved first).
3. Starts MySQL and applies the two SQL files to `auth` and `hotfixes`.
4. Adds `71619` to `Realm.AlsoAcceptBuilds` in `server/bnetserver.conf` and
   `server/worldserver.conf`; sets `Network.SkipBuildAuthKeyCheck = 1` in
   `worldserver.conf` (no auth key has been published for 71619).
5. Installs the 71619 game data into `server/data` (the old data is kept as
   `server/data-old-<build>`) or extracts it from your client. The stamp
   `server/data/dbc/.client-build` becomes `71619`.
6. Writes the 71619 client path to `config/client.txt`.
7. Starts the server and checks: data stamp, `auth.build_info` row, 260 hotfix rows,
   `worldserver` and `bnetserver` running.

## Manual steps (if you prefer)

1. Stop the server.
2. `mysql --defaults-file=config/my.ini -u root auth < files/2026_12_23_95_auth_classic_71619.sql`
3. `mysql --defaults-file=config/my.ini -u root hotfixes < files/2026_12_23_60_hotfixes_forever_live_pushes_71619.sql`
4. In `server/bnetserver.conf` and `server/worldserver.conf`, add `71619` to
   `Realm.AlsoAcceptBuilds`. In `server/worldserver.conf` set
   `Network.SkipBuildAuthKeyCheck = 1`.
5. Add `71619` as the first line of `repack/client-builds.txt`.
6. Put the 71619 client path (the folder with `.build.info` and `_forever_`) in
   `config/client.txt`.
7. Put the 71619 game data in `server/data` (unzip `data-71619.zip` into `server/`), or
   run `repack/extract-data.ps1 -Client "<your 71619 client>"`.
8. Start the server with `repack/Start-WoWForever.ps1`.

## Other server stacks (not WoW Forever Bots)

Only `apply-71619.ps1` is tied to the Bots repack layout. The SQL and the game data work on
any TrinityCore `forever` server:

1. Stop the server.
2. Apply `files/2026_12_23_95_auth_classic_71619.sql` to the `auth` database and
   `files/2026_12_23_60_hotfixes_forever_live_pushes_71619.sql` to the `hotfixes` database
   (change the schema names if yours differ).
3. Add `71619` to `Realm.AlsoAcceptBuilds` in the bnetserver and worldserver configs, and
   set `Network.SkipBuildAuthKeyCheck = 1` in the worldserver config (no auth key has been
   published for 71619).
4. Unzip `data-71619.zip` (from the v1.0.0 release). Its entries start at `data/`; move
   `dbc`, `maps`, `vmaps`, `mmaps`, `gt` and `Cameras` into your server's data directory
   (the folder that already holds `dbc/`, `maps/`, ...), replacing the old data. Keep a
   backup. `dbc/.client-build` must read `71619`.
5. Start the server. Check for `World initialized` in the log, a `build_info` row for
   71619, and a 1.60.1.71619 client login.

Core requirement: the `forever` branch from WoW Forever Bots 0.1.44 (21 Dec 2026) or the
equivalent upstream commit. 71619 needs no C++ change beyond that (PR #664 is SQL-only);
an older core may not read the 71619 DB2 tables.

## Verify

- `server/data/dbc/.client-build` first line is `71619`.
- `auth.build_info` has a row with `build = 71619`.
- `hotfixes.hotfix_data` has 260 rows with IDs 2141000-2141999.
- `server/logs/Server.log` contains `World initialized` and no new fatal lines.
- The start script prints `Using the game in ... (build 71619), which this server accepts`.
- Log in with the 1.60.1.71619 client; the realm list shows the realm and the character
  screen loads.

## Rollback

Stop the server, then restore `server/data` from `server/data-old-<build>` (or your own
backup), restore `server/bnetserver.conf`, `server/worldserver.conf`,
`repack/client-builds.txt` and `config/client.txt` from your backup, and optionally run:

```sql
DELETE FROM auth.build_info WHERE build = 71619;
```

The repack updater also keeps a full backup of the database and program files in
`backups/`.

## What "1:1" means here

- Client: the official Blizzard WoW Forever client, build 1.60.1.71619 (product `wowf`).
- Game data: `dbc`, `maps`, `vmaps`, `mmaps` extracted from that exact client with the
  0.1.44 extractor, so every client-side 71619 change is present on the server.
- Hotfixes: the live hotfix pushes 115214-115258, imported from live's DBCache mirror
  (2026-12-23) and marked `VerifiedBuild = 71619`.
- Core: Karrz ForeverCore 0.1.44 plus PR #664's SQL (no C++ changes).

This is a client-build and data/hotfix match with live. The server itself is TrinityCore
(Karrz's Forever fork), not Blizzard's server code, so behaviour is an emulation of live,
not a byte-for-byte copy of Blizzard's servers.

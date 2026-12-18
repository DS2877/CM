# City of Thieves – rules for every session

Roblox game built entirely from this repo (Rojo + Luau). The full design doc is `DESIGN.md` (Swedish, "Skurkimperiet"); it wins when files disagree. This file is the short version. Build milestone by milestone (DESIGN.md §8) and stop at each gate so Philip can playtest.

The repo used to be Carrot Market. The old game is archived in git history at commit `4dd9793` (the last Carrot Market `main`); see STATUS.md for the archive tag.

## Project facts
- Repo: `ds2877/cm` only. Never touch other repos.
- Universe `10769879996`, start place `87874194731556`.
- Push to `main` = publish (GitHub Actions, secret `CM_PUBLISHING_KEY`). Other branches run checks only. Never merge to `main` without Philip's explicit OK.
- Don't run `ops.yml` (it changes the game's name, description and products on Roblox) until Philip says so.
- In-game text is English (Roblox auto-translation on). STATUS.md is written in Swedish for Philip.
- Philip tests mostly on iPhone in landscape: mobile first, two thumbs, big buttons, nothing needs hover, keyboard or jumping. Everything must work with the sound off.

## Build rules
1. Never write the publishing key anywhere; read it only from the Actions secret.
2. Everything is code. City, bank, guards, loot and UI are built at runtime. Nothing manual in Studio. Only blocks (no custom meshes in the prototype).
3. Uploaded assets (sounds, icons) live in `src/shared/Config/Assets.luau`. Empty ID = the game still works (primitives / silence / a borrowed cue). List missing assets in STATUS.md.
4. The server decides everything that touches money: loot values, the stack, the van, the alarm, guards, payout. Clients send intents only ("grab item 14", throw, load, drive), never values. Validate distance, line of sight, weight and rate-limit every remote.
5. Every number (values, speeds, times, chances, prices) lives in `src/shared/Config/*`. Never hardcode balance in logic.
6. Monetization (later, not in the prototype): sell only visible things, never Rep, bosses or random boxes; always show exact contents and price.
7. `--!strict` in every file. StyLua + Selene + Lune tests must pass (CI runs them before publishing).
8. After every ticket: update STATUS.md (done / how to test / missing). After every milestone: ask Philip to test the gate before merging to `main`.
9. When unclear: pick the simplest thing that keeps the heist fun, do it, and note the decision in STATUS.md.

## Design pillars (short)
- The hook: everything you steal is a wobbly stack on your back. Higher stack = more money, but slower and easier to spot.
- The heist's one question, asked again and again: *should I take one more thing?*
- Two resources: Cash buys things, Rep unlocks things.
- Never break: what's in the van or bought can't be taken by guards (only the police take half the van if you stay too long); other players can never take or destroy your stuff; a heist starts within 10 s of pressing the button; active play ≈ 5× faster than idle.
- Guards are readable: vision cones on the floor, "?" fills before "!", walls block sight. Being caught must feel fair (server waits 0.2 s extra).
- THROW: guards always rescue the loot before chasing you.
- Heist value K = max($150, 20 × income per minute), locked at start. Loot is a share of K; cap 200 % per heist.
- Tone: cartoon slapstick, no weapons, no blood. Bright and child friendly.

## Layout
- `src/shared` → ReplicatedStorage.Shared
  - `Config/` Heist, Loot, Bank, Guards (incl. Frank), Nights (incl. the boss night), Gadgets, City, Crew (members, jobs, reports, wanted stars), Save, Admin, Assets, Audio
  - Pure logic (no Roblox APIs, tested with Lune): `HeistRules`, `GuardBrain`, `SecurityCam`, `BankGeo`, `Idle`, `Format`, `DistrictGeo` (plots around the square), `Economy` (next price, tiers), `CrewRules` (crew income, jobs, wanted stars), `Goals` (the next-goal line, % yours)
  - `Remotes`, `Types`, `VanModel`, `Decor`, `BusinessModel` and `CrewModel` (Roblox-only builders: the van; houses, lamps, trees, cars, road; a business by tier; a crew figure)
- `src/server` → ServerScriptService.Server (Services: Data, City (square + 8 plots, one per player, Frank's turf sign / your flag, the harbor teaser), Heist (incl. Frank's boss heist), Economy (buying, income, Rep, offline, welcome card, boss win), Crew (members, tasks, jobs), Admin; Util/RateLimit; Packages/ProfileStore)
- `src/client` → StarterPlayerScripts.Client (Controllers: CityHUD, DistrictUI (buy cards, flying bills), CrewUI (crew panel, welcome card), GoalUI (next goal, fly-over, trophy room), BossScene (Frank's end scene), HeistController, HeistUI (lock bar, pre-heist card), BankRender, GuardView, LootStack, AdminPanel; Util: UI, Panel, Sound, ItemModel, HeistFX (game feel), Haptics, Look (lighting presets))
- Pure modules take their config as an argument. If a pure module needs another one, use `if script then require(script.Parent.X) else (require :: any)("./X")` so it works in both Roblox and Lune.
- The bank is drawn on the client from `Config/Bank`; the server only has it as data (`BankGeo`). Locked doors are extra walls (`BankGeo.withClosedDoors`); the server also checks every tick that you only change rooms through open doors. The lock marker runs on server time (`workspace:GetServerTimeNow()`), same formula on both sides (`HeistRules.lockMarker`). Each heist runs in its own slot in the world (`Config/Heist.SlotBaseX + slot * SlotSpacing`). Guards run on the server at 10 Hz and are sent only to the heist's player.
- The stack on a player's back is replicated as the player attribute `Stack` (loot kinds, bottom first); `LootStack` draws it for everyone.
- Saves: ProfileStore `RobCity_v1` (`Config/Save`). Never reuse the Carrot Market store.
- `tools/simulate.luau` (core in `tools/simcore.luau`) → `tools/simulation-report.md`. The Lune test `Simulate` fails the build if the boss opens faster than 2 h (active) or slower than 48 h (idle). Re-run after any balance change.
- `tests/` Lune specs (`lune run tests`).

## Admin
- Admin dashboard (⚙️ top-right) for admins only: `Config/Admin.luau` + experience owner (+ everyone in Studio). Every action is re-validated in `Services/Admin.luau`.
- Add admin buttons in every milestone (DESIGN.md §8): give Cash/Rep, set alarm, pick the night, show guard thinking, skip ahead 1 h / 10 h, open Frank, reset.

## Local checks
```
./tools/install-tools.sh        # or: rokit install
stylua --check src && selene src && lune run tests && rojo build default.project.json -o cm.rbxl
```
(Selene downloads the Roblox API list the first time; CI does this on its own.)

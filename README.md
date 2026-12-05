# 🧟 Redline: Zombie Escape (`Redline ZE`)

[![Build & Package](https://github.com/SRonaldooo/redline-ze/actions/workflows/build.yml/badge.svg)](https://github.com/SRonaldooo/redline-ze/actions)
[![SourceMod 1.12+](https://img.shields.io/badge/SourceMod-1.12%2B%20(64--bit)-orange)](https://www.sourcemod.net/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Version](https://img.shields.io/badge/Release-v1.3.5-brightgreen)](https://github.com/SRonaldooo/redline-ze/releases)

**Redline: Zombie Escape (`Redline ZE`)** is a modular, modern 64-bit SourceMod plugin suite for **Team Fortress 2 Zombie Escape (`ze_*`)** dedicated servers, authored by **QuickStick**.

Built natively for **MetaMod:Source 1.12+** and **SourceMod 1.12+ (`spcomp64`)**, Redline ZE bridges classic Source ZE map logic into TF2 out of the box—with native **`E` (`MEDIC!` / `+use`) switch activation**, **3D glowing button orbs**, **live HUD stage countdowns**, **client-isolated personal flashlights**, **CS:S `func_ladder` climbing**, data-driven **per-map profiles**, a **solo/stuck-Zombie stage-win fallback**, **tuned horizontal knockback physics**, and **custom Survivor/Zombie class kits**.

---

## 📦 Modular Plugin Architecture

Redline ZE is split into six independent plugins communicating through a lightweight optional-native API (`addons/sourcemod/scripting/include/redline_ze.inc`), allowing load-order independence and clean hot-reloading:

| Plugin | File | Core Responsibilities |
|---|---|---|
| **Core Engine** | `rlze_core.smx` | Manages setup respawns and strict Outbreak team assignment, applies uniform player scale, prevents Human HP carryover, uses lethal-threshold melee infection, preserves Demoknight shields and Spy invis watches, and manages the round clock. |
| **Map Bridge** | `rlze_mapbridge.smx` | Loads per-map profiles, handles **E / +use switches**, glows and boss HUD, provides owner-only flashlights and stage auto-win, and suppresses **VoiceSubtitle** text and silent `/command` chat triggers (public `!commands` stay visible) without disabling the commands or voice audio. |
| **Map Items** | `rlze_items.smx` | Pickup / use / drop of ported CS:S map items (carrier prop + pickup relay, middle-click or `!item` to use, `!drop` to drop), glowing orbs and a left-side item HUD. |
| **Player Votes** | `rlze_votes.smx` | Player-started `!voteslay`, `!votemute` (voice), `!votegag` (chat) and `!votekick` with a pass ratio, a minimum Yes count, cooldowns, admin immunity and a temporary rejoin block after a kick. |
| **Combat & Physics** | `rlze_combat.smx` | Adds stronger knockback and oncoming-momentum arrest, syringe pin-stalls, faster ladder climbing/strafe, Sniper melee wall-climb, Human Pyro airblast cooldown, fall-damage reduction, Atomizer limits, and infinite ammo. |
| **Class Kits & Leader** | `rlze_classes.smx` | Adds Jumper/Jetpack bans, faster Spy cloak drain and Cloak-and-Dagger blocking, builder-only Human Engineer teleporters, existing Engineer/Spy kits, Zombie ESP, and an **8-second Tactical Leader beacon cooldown**. |

---

## ✨ What's New in `v1.3.5`

Reliability patch from the second external review:

* **Server-command permission (`rlze_mapbridge`):** Setting `sm_rlze_allow_point_servercmd 0` now restores the server's own `sv_allow_point_servercommand` value immediately, instead of leaving it on `always`. The default stays `1` because 21 of the 22 bundled maps drive their HUD timers and messages through `point_servercommand`; only host maps you trust.
* **Core unload / reload (`rlze_combat`, `rlze_mapbridge`):** When `rlze_core` unloads, both modules restore every server setting they changed, and the map bridge removes its button glows and flashlights. When core loads again they re-apply their settings and map setup.
* **Last Survivor at the outbreak (`rlze_core`):** If the outbreak itself leaves a single Survivor (e.g. a 2-player round), they get the Last Survivor buff right away.
* **Alpha replacement on any spectator move (`rlze_core`):** A `player_team` handler catches the last Zombie being moved to spectator by an admin or another plugin, not just by the `spectate` / `jointeam` commands.

## ✨ What's New in `v1.3.4`

* **Last Survivor buff (`rlze_core`):** The last Survivor standing gets `+585` HP, mini-crits and `2s` of uber, with the announcer's last-man line (`sm_rlze_lasthuman`, `_hp`, `_uber`).
* **Turn stuns (`rlze_core`):** A Survivor infected in place can't move or attack for `3s` (`sm_rlze_infect_stun`), so fresh Zombies can't chain-infect. Alpha Zombies are stunned and ubered for `3s` after spawning, giving Survivors a head start (`sm_rlze_alpha_spawn_stun`).
* **No spawn-room hiding (`rlze_core`):** At the outbreak, BLU respawn rooms and their walls are removed and resupply cabinets are disabled (`sm_rlze_strip_spawnrooms`).
* **Alpha leave protection (`rlze_core`):** Alpha Zombies can't `kill`, `explode` or go to spectator during the round (`sm_rlze_block_zombie_suicide`: `1` Alphas, `2` all Zombies). If the last Zombie disconnects or spectates, a random Survivor becomes the new Alpha instead of the Survivors winning (`sm_rlze_alpha_replace`). `jointeam` no longer strips Alpha status.
* **Fixes:**
  * Blast-jump damage caps now also hold for jumps that would have been lethal (`rlze_combat`).
  * Map buttons can no longer be pressed through walls (`rlze_mapbridge`).
  * Picked-up items are moved onto the holder before parenting, so they can't be flung to the map origin (`rlze_items`).
  * An admin `!unmute` / `!ungag` now also clears a vote mute/gag, so it doesn't return on reconnect (`rlze_votes`).
* **Server hygiene:** Server settings Redline changes (`tf_weapon_criticals`, `mp_flashlight`, `sv_allow_point_servercommand`, `tf_scout_air_dash_count`, ...) are restored to their previous values on non-ZE maps and when a plugin unloads. Every module now switches off if `rlze_core` is missing. Freeze mines and the Scout speed attribute are cleaned up on unload, and reloading `rlze_core` mid-round rebuilds who is a Zombie from the RED team.
* **Tooling:** The porter downloads maps over HTTPS only and prints each download's SHA-256. CI uses the pinned compiler with no fallback and gives write access only to the tag release job.

## ✨ What's New in `v1.3.3`

* **Class info box (`rlze_classes`):** The first time a player spawns as each class (Survivor or Zombie) on a map, a short menu explains what Redline changes about that class, with live values from the server's cvars. "Hide for the rest of the map" turns it off; `!ci` / `!classinfo` shows it again.
* **Player votes (`rlze_votes`, new):** `!voteslay`, `!votemute`, `!votegag` and `!votekick` (name or pick from a menu). A vote passes with 60% Yes of the votes cast and Yes from at least 35% of the players on the server. Mutes and gags go through basecomm and last for the map (also across a reconnect); a kick blocks rejoining for 10 minutes. Admins keep the stock admin `sm_votekick` / `sm_voteslay`.
* **Item controls & HUD (`rlze_items`):** Held items are used with **Mouse3** (`sm_rlze_item_use_key 2`) or `!item`, and dropped with TF2's **Drop Item** key (default `L`) or `!drop`. The left-side HUD shows `READY` or a red `COOLDOWN Ns` using per-item `cooldown` values from the map profile.
* **Safer item handling (`rlze_items`):** A map button in your crosshair takes priority over picking up a nearby item, and items can no longer be grabbed through walls or floors. Locked item buttons report "not ready yet" instead of being forced. The holder tag a map gives on pickup is removed on drop, death, infection, disconnect and round restart.
* **Parented map buttons (`rlze_mapbridge`):** Buttons attached to moving parents (e.g. the Winter Bash elevator lever) are detected at their real world position. New `ze_winter_bash_v3_b3_tf2` profile.
* **Playtest #2 balance (`rlze_core`, `rlze_combat`):** Stronger knockback (`sm_rlze_kb_scale 10`, `sm_rlze_kb_max_speed 950`, full approach brake), reduced Kamikaze knockback. Backstabs on Zombies deal `600` (`sm_rlze_backstab_damage`); the Spy-cicle keeps `350` + freeze. Zombie taunt kills infect Survivors instantly. Zombie Heavies keep their lunchbox, and max-health-drain melees are swapped for stock Fists.
* **Rounds & maps (`rlze_core`, `rlze_mapbridge`):** Survivors win when a map hazard wipes every Zombie at once (finale nukes). Zombies can press map buttons by default. CS:S debris physboxes (bosses) are now hittable by bullets, and "joined team" chat spam is hidden.
* **Ladders & jumps (`rlze_combat`, `rlze_classes`):** Brush-based ladders (`sm_rlze_ladder_brush_name`, e.g. metro) are climbable without making nearby walls climbable. The blast-jump nerf also applies during waiting-for-players, and banned jumper weapons are replaced with their stock weapon.
* **Server QoL:** `!rtv` / `!nominate` enabled; `!commands` show in chat while `/commands` stay silent. Alpha Zombie HP scales with the human count at infection time.

## ✨ What's New in `v1.3.2`

* **Map items (`rlze_items`, new):** CS:S ZE items (e.g. the Materia in `ze_ffvii_mako_reactor`) are now translated by the porter instead of deleted. Each item weapon becomes a glowing carrier prop plus a pickup relay, and is listed in the map profile's `items` block. Survivors pick items up with **E**, use them with **middle click** (`sm_rlze_item_use_key`: 0=E, 1=Reload, 2=Mouse3) or `!item`, and drop them with `!drop` / `!dropitem` (items also drop on death, infection and disconnect). The plugin fires the map's own pickup logic and presses the item's attached button, so existing map I/O keeps working. Not supported yet: items spawned from a `point_template`, and gun-only items (no ability button) just carry the pickup logic. Per-map setup time is auto-detected from the map's barrier-release logic (e.g. 30s for Mako Reactor) and written to `sm_rlze_setup_time` in the map profile.

* **Scout tuning (`rlze_combat`):** Only The Atomizer grants a mid-air jump (enforced by setting the replicated `tf_scout_air_dash_count` to `0`, so client prediction matches the server). Human Scouts run at `85%` of stock speed (`sm_rlze_scout_speed_scale`), and the upward self-push from **Force of Nature** shots fired while airborne is scaled to `55%` (`sm_rlze_fon_boost_scale`).
* **Explosive bows (`rlze_combat`):** Human **Huntsman** and **Fortified Compound** arrows explode on impact, damaging Zombies in a radius (`sm_rlze_bow_explosion`, `_damage`, `_radius`).
* **Sniper wall-climb is now Zombie-only (`rlze_combat`):** Zombie Snipers can melee-climb walls; Human Snipers can no longer.
* **`!stuck` (`rlze_combat`):** Frees players trapped in props or glitched into walls by moving them to the nearest free spot, falling back to their last safe position. 8-second cooldown.
* **Breakable highlights (`rlze_mapbridge`):** Breakable brushes and props get a yellow glow orb (boss HP dummies excluded). The personal flashlight is dimmer.
* **Map porter fixes (`tools/`):** The porter now writes `ignore_buttons` / `boss_counters` / `boss_breakables` as the flat comma-separated strings `rlze_mapbridge` actually reads (nested blocks were silently ignored), no longer injects a repeating player-scale timer (scale comes from `sm_rlze_player_scale` in the profile, applied once per spawn), packs `./`-prefixed models and entity materials, and a new `tools/audit_missing.py` lists assets a ported map still lacks.

## ✨ What's New in `v1.3.1`

* **v1.3.1 hotfix:** Corrects Spy watch detection by locating `tf_weapon_invis` in slots 0–7, lets Leader voice commands continue through to map-switch handlers during cooldown, keeps Spectators/Unassigned players out of outbreak conversion, and sends system-infected Zombies to RED spawn instead of leaving them inside BLU spawn.


The 15-player playtest overhaul focuses on more consistent infection, stronger Survivor counterplay, and reducing public/server-side spam.

* **Setup Respawns & Outbreak Enforcement (`rlze_core`):** Players who die during setup respawn after `0.15s` on BLU. When Outbreak triggers, only players alive on BLU at that instant remain eligible Survivors; players already dead, joining late, or otherwise not part of that Survivor snapshot are converted to RED and equipped as Zombies.
* **Human HP Reset & Uniform Scale (`rlze_core`):** Clears zombie max-HP tracking before regenerating Humans and restores class base health. `sm_rlze_player_scale` defaults to `0.78` and is applied after spawn/regeneration to all active players.
* **Solid Player Collision & Teammate Push Control (`rlze_core`):** Stops forcing the debris-trigger collision group. Players remain in the normal player collision group; `tf_avoidteammates 1` and `tf_avoidteammates_pushaway 0` prevent teammate shove behavior while preserving enemy collisions.
* **Lethal-Threshold Infection (`rlze_core`):** Zombie melee damage is capped by class (Scout `50`, other classes `65–85`), and only a hit that would be lethal converts a Survivor in place. Normal Zombie melee random crits are stripped; a Demoman actively charging keeps shield-charge crit behavior, capped at `95`. Uber and Bonk conditions block Zombie melee damage and infection.
* **Zombie Loadout Exceptions (`rlze_core`):** Demomen keep their shield wearable, and Zombie Spies keep Stock Invis Watch or Dead Ringer. Cloak and Dagger is not retained.
* **Knockback & Syringe Pin-Stall (`rlze_combat`):** Default knockback increases to `6.5`, horizontal speed cap to `780 HU/s`, and grounded lift to `165 HU/s`. Counter-momentum correction helps arrest Zombies rushing directly toward Survivors. Syringe hits damp horizontal movement to `15%` and refresh a `0.35s` `75%` slow every `0.25s`.
* **Movement & Class Counterplay (`rlze_combat`):** Ladder speed defaults to `310 HU/s`, with `190 HU/s` left/right ladder strafe. Snipers could wall-climb by melee-swinging toward a surface within `75 HU` (Zombie-only since v1.3.2). Human Pyro airblasts have a configurable `3.5s` cooldown, and Human fall damage is reduced to `25%` while Zombies take none.
* **Class Item & Teleporter Rules (`rlze_classes`):** Rocket Jumper, Sticky Jumper and Thermal Thruster are removed on spawn/inventory application. Cloak and Dagger is prevented from cloaking; Human and Zombie Spy cloak meter drains an additional `12%` per second. With `sm_rlze_personal_teleporters 1`, only the living Human Engineer who built a teleporter can use it.
* **Tactical Leader Cooldown (`rlze_classes`):** Beacon and voice-command callouts are limited by an `8s` per-Leader cooldown.
* **Chat/Voice Noise Reduction (`rlze_mapbridge`):** `sm_rlze_block_voice_subtitles 1` blocks TF2 voice subtitle messages while preserving voice audio. `sm_rlze_hide_chat_triggers 1` hides silent `/` command messages (`!commands` stay visible) while allowing the commands to execute.

## ✨ What's New in `v1.2.0`

Includes the v1.1.3 flashlight and stage-win features, plus the new data-driven map profiles and CS:S movement support:

* **Native TF2 `E` (`MEDIC!`) Button Activation (`rlze_mapbridge`):** Hooks `voicemenu 0 0` alongside `+use` (`IN_USE`) using a `108`-unit 3D bounding-box aim check so Survivors can press `func_button` / `func_rot_button` switches immediately with default TF2 keybinds.
* **Anti-Grief & Lock-Safe Switch Filtering (`rlze_mapbridge`):** Prevents RED Zombies from triggering Human stage buttons early, respects `m_bLocked` and one-shot (`wait="-1"`) switch states, and announces both named and unnamed map switches in chat.
* **3D Glowing Button Orbs & True Breakable Detection (`rlze_mapbridge`):** Attaches parented World Space Glow `env_sprite` orbs (`glow01.vmt`) to usable switches—making even invisible-hitbox buttons wrapped around static props glow bright **Green** (skipping admin-room stage buttons) and turn **Orange-Red** when pressed. Filters out `spawnflags & 1` (*Only Break on Trigger*) scripted gates so only genuinely shootable vents, barricades, and boss cores glow **Yellow**.
* **Expanded HUD Timer Parser & Anti-Spam (`rlze_mapbridge`):** Parses `"in X seconds"`, `"for another X seconds"`, and `"for X seconds"` map callouts cleanly while deduplicating identical console `say` lines fired on the same tick.
* **Bulletproof Scout Atomizer Jump Cap (`rlze_combat`):** Tracks actual mid-air jump edges and strips excess `IN_JUMP` inputs to guarantee **Single Jump** normally and an **exact Double Jump** (zero triple-jump bypass) when **The Atomizer** is equipped.
* **Data-Driven Map Profiles (`rlze_mapbridge`):** Loads `addons/sourcemod/configs/redline_ze/maps/<mapname>.cfg` as a `MapProfile`, allowing server owners to exclude map-specific buttons, identify boss `math_counter` and breakable entities, select human-only switch behavior, override stage auto-win, and set map-local ConVars. Baseline ConVar values are snapshotted and restored at map end/plugin unload so map settings do not leak between maps. Profiles can be reloaded live with `sm_rlze_reloadprofile` by an admin with `ADMFLAG_CONFIG`.
* **Universal CS:S `func_ladder` Movement (`rlze_combat`):** Enables ladder climbing with `sm_rlze_ladders` (default `1`), forward/back climbing at `220 HU/s`, controlled horizontal drift, and a `210 HU/s` horizontal + `240 HU/s` vertical jump-off with a `0.28s` reattach cooldown. Gravity is restored when leaving a ladder and on spawn, death, or disconnect. Individual map profiles can disable ladders where they are unsuitable.
* **Client-Isolated Personal Flashlight (`rlze_mapbridge`):** Toggle with the default **`F`** (`+inspect_server`), `!fl`, `!flashlight`, or `impulse 100`. The plugin creates a traced `light_dynamic`, updates it along the owner's view, and uses `SDKHook_SetTransmit` so only that client receives the light entity. `sm_rlze_flashlight` controls the feature and `sm_rlze_flashlight_range` sets its beam endpoint range. The on/off preference survives round transitions; the entity is recreated after spawn and cleaned up on death, disconnect, map/round end or plugin unload.
* **Solo & Stuck-Zombie Stage-Win Fallback (`rlze_mapbridge`):** Recognizes stage-clear map banners such as `STAGE 1 BEATEN`. If the round has not ended after **6.5 seconds**, it creates a temporary `game_round_win` configured for BLU (`TeamNum 3`, `force_map_reset 1`, `switch_teams 0`) to advance the stage. The timer is cancelled on round start/end, map end and plugin unload so normal map wins take precedence.

---

## 🎮 Player & Tactical Leader Controls

| Input / Command | Role | Action |
|---|---|---|
| **`E` (`MEDIC!`)** or **`+use`** | BLU Survivors | Activate **Green**-glowing map switches & elevator panels within `108` units |
| **`F` (`+inspect_server`)**, `!fl`, `!flashlight`, or `impulse 100` | All human players | Toggle a personal dynamic flashlight; its light entity is transmitted only to its owner |
| **`E` near a glowing item orb** | BLU Survivors | Pick up a ported CS:S map item (a map button in your crosshair takes priority; no pickups through walls) |
| **Mouse3 (middle click)** or **`!item`** | Item holder | Use the held item's ability; the left-side HUD shows `READY` or a red `COOLDOWN Ns` |
| **TF2 "Drop Item" key (default `L`)** or **`!drop`** | Item holder | Drop the held item at your feet |
| **`!rtv`**, **`!nominate`** | All players | Rock the vote / nominate the next map (`!commands` show in chat; `/commands` stay silent) |
| **Shoot Yellow Props** | BLU Survivors | Damage shootable vents, barricades & boss cores (displays live remaining HP) |
| **Equip The Atomizer** | BLU Scout | Unlocks **1 mid-air jump** (exact double-jump; stock Scout is single-jump only) |
| **Hold `W` / `S` near a ladder** | All players | Climb CS:S `func_ladder` volumes at up to `310 HU/s`, strafe with `A` / `D`, and press `Space` to jump off |
| **Zombie Sniper melee swing at a wall** | RED Zombie Sniper | Launch upward when a surface is detected within `75 HU` |
| **`!ci`** / `!classinfo` | All players | Show what Redline changes about your current class (also shown automatically the first time you play each class on a map) |
| **`!voteslay`**, **`!votemute`**, **`!votegag`**, **`!votekick`** `[name]` | All players | Start a player vote to slay, voice-mute, chat-gag or kick someone (no name opens a player list) |
| **`!stuck`** or `sm_stuck` | All players | Free yourself from props / walls (nearest free spot, else last safe position; `8s` cooldown) |
| **Huntsman / Fortified Compound** | BLU Sniper | Arrows explode on impact, damaging nearby Zombies |
| **Human Pyro airblast** | BLU Pyro | One airblast every `sm_rlze_airblast_cooldown` seconds |
| **Build Sentry (Stock Wrench)** | BLU Engineer | Deploys rapid **Mini-Sentry** + passive `+10` metal regeneration |
| **Hold Sapper + `R` / `M1`** | BLU Spy | Plant a **Cyan Freeze Tripmine** to slow/freeze chasing Zombies |
| **`!vl` / `/vl`** | All Players | Vote to elect a **Tactical Leader** for the current round |
| **`MEDIC!` / `Help!`** | Tactical Leader | Drop a glowing **Green "Defend Here"** 3D beacon ring |
| **`Go! Go! Go!`** | Tactical Leader | Drop a glowing **Blue "Advance / Fall Back"** 3D beacon ring |

---

## ⚙️ Installation

### Option A: Precompiled Release Zip (Recommended)
1. Ensure your 64-bit TF2 dedicated server (`srcds_win64` / `srcds_linux64`) has **[MetaMod:Source 1.12+](https://www.sourcemm.net/downloads.php?branch=master)** and **[SourceMod 1.12+](https://www.sourcemod.net/downloads.php?branch=master)** installed.
2. Download **`redline-ze-plugins.zip`** from the latest [**GitHub Release**](https://github.com/SRonaldooo/redline-ze/releases) (or the latest green **Actions** workflow artifact).
3. Extract the archive directly into your server's `tf/` directory so `.smx` files land in `tf/addons/sourcemod/plugins/` and map profiles land in `tf/addons/sourcemod/configs/redline_ze/maps/`.
4. Launch or restart your server on any `ze_*` map (e.g., `ze_metro_world_v1_2_tf2`), and verify all six modules are active:
   ```text
   sm plugins list
   ```

### Option B: Compile From Source (`spcomp64`)

**Linux / Git Bash:**
```bash
chmod +x build.sh
./build.sh
```

**Windows PowerShell:**
```powershell
cd C:\tf2server\tf\addons\sourcemod\scripting
.\spcomp64.exe rlze_core.sp      -o ..\plugins\rlze_core.smx      -E
.\spcomp64.exe rlze_mapbridge.sp -o ..\plugins\rlze_mapbridge.smx -E
.\spcomp64.exe rlze_combat.sp    -o ..\plugins\rlze_combat.smx    -E
.\spcomp64.exe rlze_classes.sp   -o ..\plugins\rlze_classes.smx   -E
.\spcomp64.exe rlze_items.sp     -o ..\plugins\rlze_items.smx     -E
.\spcomp64.exe rlze_votes.sp     -o ..\plugins\rlze_votes.smx     -E
```

---

## 🔧 Configuration (`tf/cfg/sourcemod/`)

Each module auto-generates its own `.cfg` file inside `tf/cfg/sourcemod/` on first boot:

### `redline_ze_core.cfg`
| ConVar | Default | Description |
|---|---:|---|
| `sm_rlze_player_scale` | `0.78` | Uniform player model/collision hull scale, applied on spawn. |
| `sm_rlze_backstab_damage` | `600` | Damage a Survivor backstab deals to a Zombie (`0` = stock instant kill). The Spy-cicle instead deals `350` and freezes. |
| `sm_rlze_taunt_instakill` | `1` | Zombie taunt kills infect Survivors instantly; Survivor taunts on Zombies keep normal damage (Kamikaze excluded). |
| `sm_rlze_world_wipe_win` | `1` | Survivors win if a map hazard (e.g. a finale nuke) wipes every Zombie at once. |
| `sm_rlze_zombie_heavy_food` | `1` | Zombie Heavies keep their lunchbox secondary (Sandvich, Dalokohs, Steak...). |
| `sm_rlze_block_zombie_suicide` | `1` | After the outbreak, block `kill` / `explode` / spectator for Zombies (`0` = off, `1` = Alpha Zombies only, `2` = all Zombies). |
| `sm_rlze_lasthuman` | `1` | Buff the last Survivor standing: bonus HP, mini-crits and a short uber (once per round). |
| `sm_rlze_lasthuman_hp` | `585` | Bonus (overheal) HP for the last Survivor. |
| `sm_rlze_lasthuman_uber` | `2.0` | Seconds of uber for the last Survivor (`0` = none). |
| `sm_rlze_infect_stun` | `3.0` | Seconds a Survivor infected in place can't move or attack after turning (`0` = off). |
| `sm_rlze_alpha_spawn_stun` | `3.0` | Seconds Alpha Zombies are stunned and ubered after spawning (`0` = off). |
| `sm_rlze_strip_spawnrooms` | `1` | At the outbreak, remove BLU respawn rooms / visualizers and disable all resupply cabinets. |
| `sm_rlze_alpha_replace` | `1` | If the last Zombie disconnects or goes to spectator, a random living Survivor becomes a new Alpha (needs 2+ Survivors) instead of the Survivors winning. |

### `redline_ze_mapbridge.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_entity_glows` | `1` | Spawn 3D **Green** glow orbs on usable buttons and highlight shootable breakables **Yellow**. |
| `sm_rlze_announce_buttons` | `1` | Announce in chat when a Survivor triggers a map switch (`5s` per-switch anti-spam cooldown). |
| `sm_rlze_hud_timers` | `1` | Parse map `say` countdowns into up to 3 simultaneous live `⏱` HUD timers. |
| `sm_rlze_allow_point_servercmd` | `1` | Set `sv_allow_point_servercommand` to `always` on active `ze_*` maps, restoring `official` otherwise. |
| `sm_rlze_flashlight` | `1` | Enable the personal `F` / `!fl` / `!flashlight` / `impulse 100` dynamic flashlight. |
| `sm_rlze_flashlight_range` | `950.0` | Maximum beam endpoint distance in Hammer units. |
| `sm_rlze_stage_autowin` | `1` | Enable the 6.5-second BLU stage-win fallback after a recognized stage-clear banner. |
| `sm_rlze_block_voice_subtitles` | `1` | Hide `(Voice) Player: MEDIC!` subtitles while keeping voice audio. |
| `sm_rlze_hide_chat_triggers` | `1` | Hide silent `/command` trigger text while commands still run. Public `!commands` (e.g. `!rtv`, `!nominate`) stay visible. |
| `sm_rlze_hide_team_joins` | `1` | Hide the "*player* joined team RED/BLU" chat spam (infections move players constantly). |
| `sm_rlze_shootable_debris` | `1` | Make CS:S debris-collision physboxes (e.g. bosses) hittable by TF2 bullets. |

### `redline_ze_combat.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_kb_scale` | `10.0` | Base Zombie horizontal knockback multiplier per damage point. |
| `sm_rlze_kb_heavy_mult` | `0.50` | Knockback multiplier on Zombie Heavy (`0.50` = `50%` resistance). |
| `sm_rlze_kb_sentry_mult` | `0.35` | Sentry Gun knockback multiplier to prevent pinning Zombies to ceilings. |
| `sm_rlze_kb_max_speed` | `950.0` | Maximum horizontal knockback speed (`HU/s`) applied to Zombies. |
| `sm_rlze_kb_upward_lift` | `165.0` | Slight upward lift applied when knocking back grounded Zombies. |
| `sm_rlze_kb_approach_brake` | `1.0` | Share of a Zombie's run toward the shooter cancelled on each hit (`1.0` = full stop, `0` = none). |
| `sm_rlze_kamikaze_kb_scale` | `0.25` | Knockback multiplier for the Kamikaze (grenade) taunt explosion. |
| `sm_rlze_blastjump_scale` | `0.40` | Multiplier on Survivor rocket/sticky jump impulse to prevent stage skips (also during waiting-for-players). |
| `sm_rlze_blastjump_selfdmg_floor` | `60` | Max HP a Survivor loses from a rocket/sticky jump off the floor (`0` = stock). |
| `sm_rlze_blastjump_selfdmg_wall` | `30` | Max HP a Survivor loses from a rocket/sticky jump off a wall or ceiling (`0` = stock). |
| `sm_rlze_infinite_ammo` | `1` | Automatically refill Survivor primary & secondary reserve ammo every second. |
| `sm_rlze_scout_atomizer_jump` | `1` | Restrict Scout mid-air jump to an exact double-jump only with **The Atomizer**. |
| `sm_rlze_ladders` | `1` | Enable CS:S `func_ladder` climbing and ladder jump-off movement. |
| `sm_rlze_ladder_speed` | `310.0` | Vertical climbing speed in Hammer units per second. |
| `sm_rlze_ladder_strafe` | `190.0` | Horizontal left/right speed while attached to ladders. |
| `sm_rlze_ladder_brush_name` | `ladder` | Targetname of `func_brush` ladder volumes on ported maps that have no real `func_ladder` (e.g. metro). |
| `sm_rlze_sniper_climb` | `1` | Enable **Zombie** Sniper melee wall-climb (Humans cannot climb). |
| `sm_rlze_scout_speed_scale` | `0.85` | Speed multiplier for Human Scouts (`1.0` = stock). |
| `sm_rlze_fon_boost_scale` | `0.55` | Scales the upward self-push from Force-of-Nature shots while airborne (`1.0` = stock). |
| `sm_rlze_bow_explosion` | `1` | Human Huntsman / Fortified Compound arrows explode on impact. |
| `sm_rlze_bow_explosion_damage` | `90.0` | Explosion damage dealt to Zombies in radius. |
| `sm_rlze_bow_explosion_radius` | `170.0` | Explosion radius in Hammer units. |
| `sm_rlze_airblast_cooldown` | `3.5` | Minimum seconds between Human Pyro airblasts. |
| `sm_rlze_falldamage_scale` | `0.25` | Human fall-damage multiplier; Zombies take no fall damage. |

### `redline_ze_items.cfg`
| ConVar | Default | Description |
|---|---:|---|
| `sm_rlze_items` | `1` | Enable pickup / hold / use of ported CS:S map items. |
| `sm_rlze_item_use_key` | `2` | Key that uses a held item: `0` = E (shared with map buttons), `1` = Reload (R, may waste items when reloading), `2` = Mouse3 (middle click). E always picks up. |
| `sm_rlze_item_range` | `110.0` | Maximum distance to pick up an item with `E`. |
| `sm_rlze_item_use_cooldown` | `0.8` | Minimum seconds between activations by one holder (maps add their own cooldowns). |

### `redline_ze_classes.cfg`
| ConVar | Default | Description |
|---|---:|---|
| `sm_rlze_cloak_drain_rate` | `12.0` | Extra Spy cloak meter drained per second for both teams. |
| `sm_rlze_personal_teleporters` | `1` | Restrict teleporter use to its living Human Engineer builder. |
| `sm_rlze_leader_cooldown` | `8.0` | Seconds between Tactical Leader voice/beacon callouts. |
| `sm_rlze_class_info` | `1` | Show the class info box the first time a player spawns as each class (per team, per map). |

### `redline_ze_votes.cfg`
| ConVar | Default | Description |
|---|---:|---|
| `sm_rlze_votes` | `1` | Allow player-started `!voteslay` / `!votemute` / `!votegag` / `!votekick`. |
| `sm_rlze_vote_ratio` | `0.60` | Share of the votes cast that must be Yes. |
| `sm_rlze_vote_min_yes` | `0.35` | Yes votes needed as a share of all human players on the server. |
| `sm_rlze_vote_min_players` | `4` | Minimum human players before player votes can start. |
| `sm_rlze_vote_cooldown` | `90` | Seconds between votes started by the same player. |
| `sm_rlze_vote_duration` | `20` | How long a vote stays open. |
| `sm_rlze_votekick_ban_minutes` | `10` | Minutes a vote-kicked player cannot rejoin (`0` = no block). |

### 🗺️ Data-Driven Map Profiles

Map-specific behavior is configured under:

`tf/addons/sourcemod/configs/redline_ze/maps/<mapname>.cfg`

The filename must match the map's canonical name (without `.bsp`). Each file uses a KeyValues `MapProfile` root:

```text
"MapProfile"
{
    "ignore_buttons"      "s1_button,s2_button"
    "boss_counters"       "st2_boss_hp"
    "boss_breakables"     "st2_boss"
    "human_only_buttons"  "1"
    "stage_autowin"       "1"

    "convars"
    {
        "sm_rlze_setup_time" "12.0"
        "sm_rlze_ladders"    "0"
    }
}
```

`ignore_buttons` is a comma-separated list of targetnames excluded from Redline's glow and manual switch activation. `boss_counters` identifies named `math_counter` entities whose `OutValue` output supplies boss HP; `boss_breakables` identifies shootable breakables that should display that boss counter. `human_only_buttons` defaults to `0` (Zombies can press map buttons, as in CS:S ZE); set it to `1` on maps where an early Zombie press would strand the Survivors, and `stage_autowin` can force the fallback on (`1`) or off (`0`); omit it to use the global `sm_rlze_stage_autowin` ConVar. Values inside `convars` are applied only for the current map and restored to their pre-profile values at map end. The infection setup ConVar is named `sm_rlze_setup_time` in the core plugin.

After editing the active map's profile, a config admin can run `sm_rlze_reloadprofile` to reload it without changing maps. The repository includes starter profiles for `ze_metro_world_v1_2_tf2` and `ze_no_title_tf2_v1`.

> 💡 **Map Timing Tip (`redline_ze_core.cfg`):** On maps with staged spawn-cage teleporters like `ze_metro_world_v1_2_tf2` (BLU teleports at `10s`, RED cage releases at `22s`), keep `sm_rlze_setup_time` between **`9.0` and `14.0`** so Alpha Zombies are selected and moved into the RED cage right before release.

---

## 📁 Repository Layout

```text
redline-ze/
├── .github/workflows/
│   └── build.yml                              # Warning-free SourceMod 1.12 build + plugin/profile ZIP packager
├── addons/sourcemod/configs/redline_ze/maps/       # Per-map KeyValues profiles, bundled with release ZIPs
│   ├── ze_metro_world_v1_2_tf2.cfg
│   └── ze_no_title_tf2_v1.cfg
├── addons/sourcemod/scripting/
│   ├── include/
│   │   └── redline_ze.inc                     # Shared constants, forwards & optional natives
│   ├── rlze_core.sp                           # Infection, Alpha selection, life caps & round clock
│   ├── rlze_mapbridge.sp                      # Map profiles, switches, boss HUD, flashlight & stage-win fallback
│   ├── rlze_combat.sp                         # Knockback, Atomizer cap, CS:S ladders & infinite ammo
│   ├── rlze_classes.sp                        # Engi/Spy ZE kits, Zombie ESP & !vl Tactical Leader
│   ├── rlze_items.sp                          # Ported CS:S map items: pickup (E), use (Mouse3 / !item), drop (L / !drop)
│   └── rlze_votes.sp                          # Player votes: !voteslay, !votemute, !votegag, !votekick
├── tools/
│   ├── css2tf2_porter.py                      # CS:S → TF2 BSP porter (entities, assets, map profile)
│   ├── port_map.sh                            # Download + port + deploy wrapper
│   └── audit_missing.py                       # Lists assets a ported map still lacks
├── build.sh                                   # Local Linux/WSL compilation helper
├── CLAUDE.md                                  # Contributor / agent guide (build, versioning, deploy)
├── LICENSE                                    # GNU General Public License v3.0
└── README.md
```

---

## 📜 License

Licensed under the **GNU General Public License v3.0 (`GPL-3.0`)** — see [`LICENSE`](LICENSE) for full details.

# 🧟 Redline: Zombie Escape (`Redline ZE`)

[![Build & Package](https://github.com/SRonaldooo/redline-ze/actions/workflows/build.yml/badge.svg)](https://github.com/SRonaldooo/redline-ze/actions)
[![SourceMod 1.12+](https://img.shields.io/badge/SourceMod-1.12%2B%20(64--bit)-orange)](https://www.sourcemod.net/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Version](https://img.shields.io/badge/Release-v1.2.0-brightgreen)](https://github.com/SRonaldooo/redline-ze/releases)

**Redline: Zombie Escape (`Redline ZE`)** is a modular, modern 64-bit SourceMod plugin suite for **Team Fortress 2 Zombie Escape (`ze_*`)** dedicated servers, authored by **QuickStick**.

Built natively for **MetaMod:Source 1.12+** and **SourceMod 1.12+ (`spcomp64`)**, Redline ZE bridges classic Source ZE map logic into TF2 out of the box—with native **`E` (`MEDIC!` / `+use`) switch activation**, **3D glowing button orbs**, **live HUD stage countdowns**, **client-isolated personal flashlights**, **CS:S `func_ladder` climbing**, data-driven **per-map profiles**, a **solo/stuck-Zombie stage-win fallback**, **tuned horizontal knockback physics**, and **custom Survivor/Zombie class kits**.

---

## 📦 Modular Plugin Architecture

Redline ZE is split into four independent plugins communicating through a lightweight optional-native API (`addons/sourcemod/scripting/include/redline_ze.inc`), allowing load-order independence and clean hot-reloading:

| Plugin | File | Core Responsibilities |
|---|---|---|
| **Core Engine** | `rlze_core.smx` | Auto-detects `ze_*` maps (stays dormant on standard TF2 maps), manages pre-round Outbreak countdowns, scales **RED Alpha Zombie** boss HP, teleports infected hosts to RED cages, enforces melee infection & life caps, and locks/reuses the `30:00` round clock. |
| **Map Bridge** | `rlze_mapbridge.smx` | Loads **per-map KeyValues profiles** (switch exclusions, boss counters/breakables and ConVar overrides), unlocks default TF2 **`E` (`MEDIC!`) & `+use`** on map switches, spawns **3D Green `env_sprite` glow orbs**, highlights shootable breakables **Yellow** with boss HP hints, renders up to **3 live `⏱` HUD countdowns**, provides an **owner-only dynamic flashlight**, and adds a **solo/stuck-Zombie stage-win fallback**. |
| **Combat & Physics** | `rlze_combat.smx` | Replaces erratic vanilla TF2 air-launches with custom horizontal knockback, enforces the **Scout Atomizer exact double-jump** rule, adds universal **CS:S `func_ladder` climbing**, Medic syringe slow-stuns, blast-jump scaling, and infinite reserve ammo. |
| **Class Kits & Leader** | `rlze_classes.smx` | Equips Engineers with fast Mini-Sentries + passive metal regen, gives Spies Sapper **Cyan Freeze Tripmines** + Spy-cicle backstab freezes, provides Zombie target ESP, and powers the democratic **`!vl` Tactical Leader** 3D beacon system. |

---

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
| **Shoot Yellow Props** | BLU Survivors | Damage shootable vents, barricades & boss cores (displays live remaining HP) |
| **Equip The Atomizer** | BLU Scout | Unlocks **1 mid-air jump** (exact double-jump; stock Scout is single-jump only) |
| **Hold `W` / `S` near a ladder** | All players | Climb CS:S `func_ladder` volumes at up to `220 HU/s`; press `Space` to jump off |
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
4. Launch or restart your server on any `ze_*` map (e.g., `ze_metro_world_v1_2_tf2`), and verify all four modules are active:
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
```

---

## 🔧 Configuration (`tf/cfg/sourcemod/`)

Each module auto-generates its own `.cfg` file inside `tf/cfg/sourcemod/` on first boot:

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

### `redline_ze_combat.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_kb_scale` | `3.6` | Base Zombie horizontal knockback multiplier per damage point. |
| `sm_rlze_kb_heavy_mult` | `0.50` | Knockback multiplier on Zombie Heavy (`0.50` = `50%` resistance). |
| `sm_rlze_kb_sentry_mult` | `0.35` | Sentry Gun knockback multiplier to prevent pinning Zombies to ceilings. |
| `sm_rlze_kb_max_speed` | `520.0` | Maximum horizontal knockback speed (`HU/s`) applied to Zombies. |
| `sm_rlze_kb_upward_lift` | `95.0` | Slight upward lift applied when knocking back grounded Zombies. |
| `sm_rlze_blastjump_scale` | `0.55` | Multiplier on Survivor rocket/sticky jump impulse to prevent stage skips. |
| `sm_rlze_stun_grace` | `3.5` | Seconds of stun immunity granted after a Zombie is syringe slow-stunned. |
| `sm_rlze_infinite_ammo` | `1` | Automatically refill Survivor primary & secondary reserve ammo every second. |
| `sm_rlze_scout_atomizer_jump` | `1` | Restrict Scout mid-air jump to an exact double-jump only with **The Atomizer**. |
| `sm_rlze_ladders` | `1` | Enable CS:S `func_ladder` climbing and ladder jump-off movement. |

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

`ignore_buttons` is a comma-separated list of targetnames excluded from Redline's glow and manual switch activation. `boss_counters` identifies named `math_counter` entities whose `OutValue` output supplies boss HP; `boss_breakables` identifies shootable breakables that should display that boss counter. `human_only_buttons` defaults to `1`, and `stage_autowin` can force the fallback on (`1`) or off (`0`); omit it to use the global `sm_rlze_stage_autowin` ConVar. Values inside `convars` are applied only for the current map and restored to their pre-profile values at map end. The infection setup ConVar is named `sm_rlze_setup_time` in the core plugin.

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
│   └── rlze_classes.sp                        # Engi/Spy ZE kits, Zombie ESP & !vl Tactical Leader
├── build.sh                                   # Local Linux/WSL compilation helper
├── LICENSE                                    # GNU General Public License v3.0
└── README.md
```

---

## 📜 License

Licensed under the **GNU General Public License v3.0 (`GPL-3.0`)** — see [`LICENSE`](LICENSE) for full details.

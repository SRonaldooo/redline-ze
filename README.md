# ☣️ Redline: Zombie Escape (`Redline ZE`)

[![Build Redline ZE](https://github.com/SRonaldooo/redline-ze/actions/workflows/build.yml/badge.svg)](https://github.com/SRonaldooo/redline-ze/actions)
![SourceMod](https://img.shields.io/badge/SourceMod-1.12%2B%20(x64)-orange.svg)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-red.svg)](LICENSE)

**Redline: Zombie Escape** is a modern, modular, open-source **Team Fortress 2 Zombie Escape** plugin suite written in strict SourcePawn 1.12 for 64-bit `srcds` servers.

Built with **zero external gamedata dependencies**, Redline ZE survives routine TF2 updates out of the box while delivering classic tactical hold-and-run ZE gameplay: killable high-HP Zombies with life caps, predictable horizontal knockback, automatic HUD stage countdowns, smart brush highlights, and specialized Survivor class kits.

---

## ✨ Architecture & Modules

Redline ZE is split into four focused plugins sharing a clean native/forward API (`include/redline_ze.inc`):

| Plugin | Role & Key Mechanics |
|---|---|
| **`rlze_core.smx`** | **Infection & Round Engine:** Forces Survivors onto BLU during setup, selects ~15% Alpha Zombies (with anti-back-to-back repeat protection), handles instant in-place melee infection, locks non-decaying Zombie Max HP (`15k–20k` Alpha / `9k` Regular), tracks Zombie life caps, and manages the HUD round clock. |
| **`rlze_mapbridge.smx`** | **Map Bridge, Stage Timers & Glows:** Unlocks `+use` (`E`) buttons, registers `roundtime_new` map commands, parses `point_servercommand` console `say` callouts into up to **3 simultaneous live HUD countdowns**, and highlights visible buttons (**Green** → **Orange-Red** once triggered) and shootable breakables (**Yellow** + live HP hints) while ignoring invisible script walls. |
| **`rlze_combat.smx`** | **Knockback, Physics & Ammo:** Replaces TF2's erratic skybox-launching damage physics with directional horizontal knockback, applies **50% KB resistance** to Zombie Heavy and damped pushback on Sentries, adds Medic Syringe slow-stun with a **3.5s stun immunity grace period**, enforces the **Atomizer-only** Scout double-jump rule, scales down rocket/sticky jump impulses, locks fixed weapon spread, and refills Survivor reserve ammo. |
| **`rlze_classes.smx`** | **Special Class Kits & Tactical Leader:** Forces pre-spawn Engineer **Mini-Sentries** with passive live-HUD metal regeneration, grants Spies **Sapper Freeze Tripmines** and **Spy-cicle** 3-second backstab freezes, gives Zombies an HP readout on undisguised Survivors, and powers the **`!vl` Tactical Leader** vote & 3D voice-command beacon rings. |

---

## 📦 Requirements & Installation

### Requirements
* **Team Fortress 2 Dedicated Server** (64-bit Linux or Windows `srcds`)
* **MetaMod:Source 1.12+** (loaded via `metamod_x64.vdf` only)
* **SourceMod 1.12+** (uses stock `sdktools`, `sdkhooks`, `tf2`, `tf2_stocks`, and `regex`—no third-party extensions required)

### Option A: Prebuilt Release Binaries (Fastest)
1. Download **`redline-ze-plugins.zip`** from the [**Latest Release**](https://github.com/SRonaldooo/redline-ze/releases/latest).
2. Extract the `addons/` folder directly into your server's `tf/` directory.
3. Restart the server or change maps (`map ze_...`)—config files will auto-generate inside `tf/cfg/sourcemod/`.

### Option B: Compile From Source
```bash
git clone https://github.com/SRonaldooo/redline-ze.git
cd redline-ze
chmod +x build.sh
SPCOMP_PATH=/path/to/sourcemod/scripting/spcomp64 SM_INCLUDE_PATH=/path/to/sourcemod/scripting/include ./build.sh
```

---

## 🎮 Player & Admin Controls

| Action / Command | Who | Description |
|---|---|---|
| **`E` (`+use`)** | Survivors | Press Green-highlighted map switches & buttons |
| **`R` or `M1` (holding Sapper)** | Survivor Spy | Plant an armed cyan **Freeze Tripmine** at your feet (`2` per round) |
| **`!vl` / `/vl`** | Survivors | Open menu to vote for the Round's **Tactical Leader** |
| **`MEDIC!` / `Help!`** | Tactical Leader | Drop a **Green** *"Defend Position"* 3D beacon ring |
| **`Go! Go! Go!`** | Tactical Leader | Drop a **Blue** *"Fall Back / Move Out"* 3D beacon ring |
| **`Incoming!`** | Tactical Leader | Drop a **Red** *"Zombies Incoming"* 3D beacon ring |
| **`sm_rlze_infect <#userid\|name> [0/1]`** | Admin (`slay`) | Force-infect a target player (`1` = Alpha Zombie, `0` = Regular) |
| **`sm_rlze_leader <#userid\|name>`** | Admin (`generic`) | Force-assign a Survivor as Tactical Leader |

---

## ⚙️ Configuration (`cfg/sourcemod/`)

Each module auto-generates its own config file on first load:

### `redline_ze_core.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_enabled` | `1` | Enable Redline: Zombie Escape core |
| `sm_rlze_ze_maps_only` | `1` | Only activate Redline ZE on maps whose name starts with `ze_` (also recognises Workshop map paths) |
| `sm_rlze_setup_time` | `9` | Seconds before Alpha Zombies are infected |
| `sm_rlze_infect_ratio` | `0.15` | Ratio of Survivors chosen as Alpha Zombies (~15%) |
| `sm_rlze_alpha_hp` | `15000` | Base HP for Alpha Zombies (scales up to `20000` with player count) |
| `sm_rlze_zombie_hp` | `9000` | Base HP for Regular Zombies |
| `sm_rlze_alpha_lives` | `4` | Max lives per round for Alpha Zombies (`0` = infinite) |
| `sm_rlze_zombie_lives` | `3` | Max lives per round for Regular Zombies (`0` = infinite) |
| `sm_rlze_default_roundtime` | `900` | Fallback round clock (seconds) when map omits `roundtime_new` |

### `redline_ze_mapbridge.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_allow_point_servercmd` | `1` | Allow `sv_allow_point_servercommand "always"` on active ZE maps; set to `0` to leave the server setting untouched. When enabled, Redline restores `"official"` on non-ZE maps. **Security note:** only enable map server commands when you trust the maps installed on your server. |
| `sm_rlze_entity_glows` | `1` | Highlight visible buttons Green and shootable breakables Yellow |
| `sm_rlze_announce_buttons` | `1` | Announce in chat when a Survivor triggers a named map switch |
| `sm_rlze_hud_timers` | `1` | Parse map `say` countdowns into live on-screen HUD timers |

### `redline_ze_combat.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_kb_scale` | `3.6` | Base Zombie knockback multiplier per damage point |
| `sm_rlze_kb_heavy_mult` | `0.50` | Knockback multiplier on Zombie Heavy (`0.50` = 50% resist) |
| `sm_rlze_kb_sentry_mult` | `0.35` | Knockback multiplier for Sentry Guns to prevent sky-launches |
| `sm_rlze_kb_max_speed` | `520.0` | Maximum horizontal knockback speed cap on Zombies |
| `sm_rlze_kb_upward_lift` | `95.0` | Upward ground lift applied on high-force hits |
| `sm_rlze_blastjump_scale` | `0.55` | Multiplier applied to Survivor rocket/sticky jump self-velocity |
| `sm_rlze_stun_grace` | `3.5` | Seconds of stun immunity after a Zombie is slow-stunned |
| `sm_rlze_infinite_ammo` | `1` | Refill Survivor primary and secondary reserve ammo |
| `sm_rlze_scout_atomizer_jump` | `1` | Restrict Scout air-jump unless The Atomizer (`#450`) is equipped |

### `redline_ze_classes.cfg`
| ConVar | Default | Description |
|---|---|---|
| `sm_rlze_mini_sentry_only` | `1` | Force Survivor Engineers to build Mini-Sentries |
| `sm_rlze_engi_metal_regen` | `10` | Passive metal regenerated every 2 seconds for Survivor Engineers |
| `sm_rlze_spy_mines` | `2` | Freeze Tripmines granted to Survivor Spies per round |
| `sm_rlze_mine_radius` | `160.0` | Trigger and freeze shockwave radius for Spy Tripmines |
| `sm_rlze_mine_freeze_dur` | `2.5` | Freeze-slow duration (seconds) for Spy Tripmines |
| `sm_rlze_zombie_esp` | `1` | Show Survivor HP readout when Zombies aim at undisguised Survivors |

---

## 🧩 Developer API (`redline_ze.inc`)

Third-party sub-plugins (shops, boss HP bars, perks) can `#include <redline_ze>` to integrate directly:

```sourcepawn
native bool RLZE_IsEnabled();
native bool RLZE_IsPlayerZombie(int client);
native bool RLZE_IsAlphaZombie(int client);
native bool RLZE_IsRoundActive();
native void RLZE_SetRoundTime(int seconds);
native void RLZE_InfectClient(int client, int attacker = 0, bool alpha = false);

forward void RLZE_OnFirstInfection();
forward void RLZE_OnPlayerInfected(int victim, int attacker, bool alpha);
```

---

## 👤 Author & License

* **Author:** **QuickStick** ([@SRonaldooo](https://github.com/SRonaldooo))
* **License:** Released under the [GNU General Public License v3.0 (`GPL-3.0`)](LICENSE).

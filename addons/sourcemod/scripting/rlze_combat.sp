#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2>
#include <tf2_stocks>
#include <redline_ze>

public Plugin myinfo =
{
    name        = "[Redline ZE] Combat, Knockback & Movement Physics",
    author      = RLZE_AUTHOR,
    description = "Redline ZE knockback scaling, stun immunity, Atomizer jump rule, blast nerf, and infinite ammo.",
    version     = "1.1.1",
    url         = "https://github.com/SRonaldooo/redline-ze"
};

ConVar g_cvKbScale;
ConVar g_cvKbHeavyMult;
ConVar g_cvKbSentryMult;
ConVar g_cvKbMaxHoriz;
ConVar g_cvKbUpwardLift;
ConVar g_cvBlastJumpScale;
ConVar g_cvStunCooldown;
ConVar g_cvInfiniteAmmo;
ConVar g_cvScoutAtomizerOnly;

float g_flStunImmuneUntil[MAXPLAYERS + 1];
float g_flPreDamageVel[MAXPLAYERS + 1][VEC3_LEN];
int   g_iSpawnPrimaryAmmo[MAXPLAYERS + 1];
int   g_iSpawnSecondaryAmmo[MAXPLAYERS + 1];
int   g_iAirJumpsUsed[MAXPLAYERS + 1];
int   g_iPrevButtons[MAXPLAYERS + 1];

public void OnPluginStart()
{
    g_cvKbScale           = CreateConVar("sm_rlze_kb_scale", "3.6", "Base Zombie knockback multiplier per damage point.", _, true, 0.1, true, 20.0);
    g_cvKbHeavyMult       = CreateConVar("sm_rlze_kb_heavy_mult", "0.50", "Knockback multiplier on Zombie Heavy (0.50 = 50% resist).", _, true, 0.1, true, 2.0);
    g_cvKbSentryMult      = CreateConVar("sm_rlze_kb_sentry_mult", "0.35", "Knockback multiplier for Sentry Guns to prevent sky-launches.", _, true, 0.05, true, 2.0);
    g_cvKbMaxHoriz        = CreateConVar("sm_rlze_kb_max_speed", "520.0", "Maximum horizontal knockback speed on Zombies.", _, true, 150.0, true, 1200.0);
    g_cvKbUpwardLift      = CreateConVar("sm_rlze_kb_upward_lift", "95.0", "Small upward lift when knocking back grounded Zombies.", _, true, 0.0, true, 350.0);
    g_cvBlastJumpScale    = CreateConVar("sm_rlze_blastjump_scale", "0.55", "Multiplier applied to Survivor rocket/sticky jump impulse.", _, true, 0.1, true, 1.0);
    g_cvStunCooldown      = CreateConVar("sm_rlze_stun_grace", "3.5", "Seconds of stun immunity after a Zombie is slow-stunned.", _, true, 0.5, true, 15.0);
    g_cvInfiniteAmmo      = CreateConVar("sm_rlze_infinite_ammo", "1", "Refill Survivor primary and secondary reserve ammo.", _, true, 0.0, true, 1.0);
    g_cvScoutAtomizerOnly = CreateConVar("sm_rlze_scout_atomizer_jump", "1", "Restrict Scout air-jump unless The Atomizer is equipped.", _, true, 0.0, true, 1.0);

    AutoExecConfig(true, "redline_ze_combat");

    HookEvent("player_spawn", Event_PlayerSpawn);

    CreateTimer(1.0, Timer_RefillHumanAmmo, _, TIMER_REPEAT);

    for (int i = 1; i <= MaxClients; i++)
    {
        if (IsClientInGame(i))
        {
            OnClientPutInServer(i);
        }
    }
}

bool IsRedlineEnabled()
{
    return (!LibraryExists("redline_ze") || RLZE_IsEnabled());
}

public void OnConfigsExecuted()
{
    if (!IsRedlineEnabled())
    {
        return;
    }

    ConVar cvFixedSpread = FindConVar("tf_use_fixed_weaponspreads");
    if (cvFixedSpread != null)
    {
        cvFixedSpread.SetInt(1);
    }
}

public void OnClientPutInServer(int client)
{
    g_flStunImmuneUntil[client]   = 0.0;
    g_iSpawnPrimaryAmmo[client]   = 0;
    g_iSpawnSecondaryAmmo[client] = 0;
    g_iAirJumpsUsed[client]       = 0;
    g_iPrevButtons[client]        = 0;

    SDKHook(client, SDKHook_OnTakeDamage, OnClientTakeDamage);
    SDKHook(client, SDKHook_OnTakeDamagePost, OnClientTakeDamagePost);
}

public void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
    if (!IsRedlineEnabled())
    {
        return;
    }

    int userid = event.GetInt("userid");
    RequestFrame(Frame_SnapshotSpawnAmmo, userid);
}

public void Frame_SnapshotSpawnAmmo(int userid)
{
    int client = GetClientOfUserId(userid);
    if (client <= 0 || !IsClientInGame(client) || !IsPlayerAlive(client))
    {
        return;
    }

    g_flStunImmuneUntil[client] = 0.0;
    g_iAirJumpsUsed[client]     = 0;

    if (LibraryExists("redline_ze") && !RLZE_IsPlayerZombie(client))
    {
        g_iSpawnPrimaryAmmo[client]   = GetEntProp(client, Prop_Data, "m_iAmmo", 4, AMMO_SLOT_PRIMARY);
        g_iSpawnSecondaryAmmo[client] = GetEntProp(client, Prop_Data, "m_iAmmo", 4, AMMO_SLOT_SECONDARY);
    }
}

public Action Timer_RefillHumanAmmo(Handle timer)
{
    if (!g_cvInfiniteAmmo.BoolValue || !IsRedlineEnabled() || !LibraryExists("redline_ze") || !RLZE_IsRoundActive())
    {
        return Plugin_Continue;
    }

    for (int i = 1; i <= MaxClients; i++)
    {
        if (!IsClientInGame(i) || !IsPlayerAlive(i) || RLZE_IsPlayerZombie(i))
        {
            continue;
        }

        if (g_iSpawnPrimaryAmmo[i] > 0)
        {
            int curPri = GetEntProp(i, Prop_Data, "m_iAmmo", 4, AMMO_SLOT_PRIMARY);
            if (curPri < g_iSpawnPrimaryAmmo[i])
            {
                SetEntProp(i, Prop_Send, "m_iAmmo", g_iSpawnPrimaryAmmo[i], 4, AMMO_SLOT_PRIMARY);
            }
        }

        if (g_iSpawnSecondaryAmmo[i] > 0)
        {
            int curSec = GetEntProp(i, Prop_Data, "m_iAmmo", 4, AMMO_SLOT_SECONDARY);
            if (curSec < g_iSpawnSecondaryAmmo[i])
            {
                SetEntProp(i, Prop_Send, "m_iAmmo", g_iSpawnSecondaryAmmo[i], 4, AMMO_SLOT_SECONDARY);
            }
        }
    }

    return Plugin_Continue;
}

public Action OnPlayerRunCmd(int client, int &buttons)
{
    if (!g_cvScoutAtomizerOnly.BoolValue || !IsRedlineEnabled() || !IsClientInGame(client) || !IsPlayerAlive(client))
    {
        g_iPrevButtons[client] = buttons;
        return Plugin_Continue;
    }

    if (TF2_GetPlayerClass(client) != TFClass_Scout)
    {
        g_iPrevButtons[client] = buttons;
        return Plugin_Continue;
    }

    bool onGround = (GetEntityFlags(client) & FL_ONGROUND) != 0;
    if (onGround)
    {
        g_iAirJumpsUsed[client] = 0;
        g_iPrevButtons[client]  = buttons;
        return Plugin_Continue;
    }

    int melee = GetPlayerWeaponSlot(client, TFWeaponSlot_Melee);
    bool hasAtomizer = (melee != -1 && IsValidEntity(melee) && GetEntProp(melee, Prop_Send, "m_iItemDefinitionIndex") == ITEM_ATOMIZER);
    int maxAirJumps  = hasAtomizer ? 1 : 0;

    Action result = Plugin_Continue;

    if (g_iAirJumpsUsed[client] >= maxAirJumps)
    {
        SetEntProp(client, Prop_Send, "m_iAirDash", 10);
        if ((buttons & IN_JUMP) != 0)
        {
            buttons &= ~IN_JUMP;
            result = Plugin_Changed;
        }
    }
    else if ((buttons & IN_JUMP) != 0 && (g_iPrevButtons[client] & IN_JUMP) == 0)
    {
        g_iAirJumpsUsed[client]++;
        SetEntProp(client, Prop_Send, "m_iAirDash", 0);
    }

    g_iPrevButtons[client] = buttons;
    return result;
}

public Action OnClientTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[VEC3_LEN], float damagePosition[VEC3_LEN], int damagecustom)
{
    if (!IsRedlineEnabled() || !LibraryExists("redline_ze") || !RLZE_IsRoundActive() || !IsPlayerAlive(victim))
    {
        return Plugin_Continue;
    }

    if (victim == attacker && !RLZE_IsPlayerZombie(victim) && (damagetype & DMG_BLAST) != 0)
    {
        GetEntPropVector(victim, Prop_Data, "m_vecVelocity", g_flPreDamageVel[victim]);
        return Plugin_Continue;
    }

    if (RLZE_IsPlayerZombie(victim) && attacker >= 1 && attacker <= MaxClients && attacker != victim && !RLZE_IsPlayerZombie(attacker))
    {
        damagetype |= DMG_PREVENT_PHYSICS_FORCE;
        return Plugin_Changed;
    }

    return Plugin_Continue;
}

public void OnClientTakeDamagePost(int victim, int attacker, int inflictor, float damage, int damagetype, int weapon, const float damageForce[VEC3_LEN], const float damagePosition[VEC3_LEN], int damagecustom)
{
    if (!IsRedlineEnabled() || !LibraryExists("redline_ze") || !RLZE_IsRoundActive() || damage <= 0.0 || !IsPlayerAlive(victim))
    {
        return;
    }

    if (victim == attacker && !RLZE_IsPlayerZombie(victim) && (damagetype & DMG_BLAST) != 0)
    {
        float postVel[VEC3_LEN];
        float scaledVel[VEC3_LEN];
        GetEntPropVector(victim, Prop_Data, "m_vecVelocity", postVel);

        float scale = g_cvBlastJumpScale.FloatValue;
        scaledVel[AXIS_X] = g_flPreDamageVel[victim][AXIS_X] + (postVel[AXIS_X] - g_flPreDamageVel[victim][AXIS_X]) * scale;
        scaledVel[AXIS_Y] = g_flPreDamageVel[victim][AXIS_Y] + (postVel[AXIS_Y] - g_flPreDamageVel[victim][AXIS_Y]) * scale;
        scaledVel[AXIS_Z] = g_flPreDamageVel[victim][AXIS_Z] + (postVel[AXIS_Z] - g_flPreDamageVel[victim][AXIS_Z]) * scale;

        TeleportEntity(victim, NULL_VECTOR, NULL_VECTOR, scaledVel);
        return;
    }

    if (!RLZE_IsPlayerZombie(victim) || attacker < 1 || attacker > MaxClients || !IsClientInGame(attacker) || RLZE_IsPlayerZombie(attacker))
    {
        return;
    }

    ApplyZombieKnockback(victim, attacker, inflictor, weapon, damage);
    TryApplyWeaponStun(victim, attacker, weapon);
}

void ApplyZombieKnockback(int victim, int attacker, int inflictor, int weapon, float damage)
{
    float srcPos[VEC3_LEN];
    float dstPos[VEC3_LEN];
    GetClientAbsOrigin(victim, dstPos);
    dstPos[AXIS_Z] += 40.0;

    bool isSentry = false;
    if (inflictor > MaxClients && IsValidEntity(inflictor))
    {
        char infClass[BUF_MED];
        GetEntityClassname(inflictor, infClass, sizeof(infClass));
        if (StrContains(infClass, "obj_sentrygun", false) == 0)
        {
            isSentry = true;
        }
        GetEntPropVector(inflictor, Prop_Send, "m_vecOrigin", srcPos);
    }
    else
    {
        GetClientEyePosition(attacker, srcPos);
    }

    float dir[VEC3_LEN];
    MakeVectorFromPoints(srcPos, dstPos, dir);
    dir[AXIS_Z] = 0.0;
    NormalizeVector(dir, dir);

    float classMult = GetZombieClassKbMultiplier(TF2_GetPlayerClass(victim));
    float wepMult   = GetWeaponKbMultiplier(weapon, isSentry);
    float pushForce = damage * g_cvKbScale.FloatValue * classMult * wepMult;

    float curVel[VEC3_LEN];
    GetEntPropVector(victim, Prop_Data, "m_vecVelocity", curVel);

    curVel[AXIS_X] += dir[AXIS_X] * pushForce;
    curVel[AXIS_Y] += dir[AXIS_Y] * pushForce;

    float horizSpeed = SquareRoot(curVel[AXIS_X] * curVel[AXIS_X] + curVel[AXIS_Y] * curVel[AXIS_Y]);
    float maxHoriz = g_cvKbMaxHoriz.FloatValue;
    if (horizSpeed > maxHoriz && horizSpeed > 0.0)
    {
        float ratio = maxHoriz / horizSpeed;
        curVel[AXIS_X] *= ratio;
        curVel[AXIS_Y] *= ratio;
    }

    if ((GetEntityFlags(victim) & FL_ONGROUND) != 0 && !isSentry && pushForce > 60.0)
    {
        curVel[AXIS_Z] = FloatMax(curVel[AXIS_Z], g_cvKbUpwardLift.FloatValue * classMult);
    }

    TeleportEntity(victim, NULL_VECTOR, NULL_VECTOR, curVel);
}

float GetZombieClassKbMultiplier(TFClassType cls)
{
    switch (cls)
    {
        case TFClass_Heavy:
        {
            return g_cvKbHeavyMult.FloatValue;
        }
        case TFClass_Soldier, TFClass_DemoMan, TFClass_Pyro:
        {
            return 0.85;
        }
        case TFClass_Scout, TFClass_Spy, TFClass_Medic, TFClass_Sniper:
        {
            return 1.10;
        }
    }
    return 1.0;
}

float GetWeaponKbMultiplier(int weapon, bool isSentry)
{
    if (isSentry)
    {
        return g_cvKbSentryMult.FloatValue;
    }

    if (weapon <= MaxClients || !IsValidEntity(weapon))
    {
        return 1.0;
    }

    if (HasEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex"))
    {
        int defIdx = GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex");
        if (defIdx == ITEM_FORCE_A_NATURE)
        {
            return 1.40;
        }
    }

    char wepClass[BUF_MED];
    GetEntityClassname(weapon, wepClass, sizeof(wepClass));
    if (StrContains(wepClass, "tf_weapon_knife", false) == 0 || StrContains(wepClass, "tf_weapon_shovel", false) == 0 || StrContains(wepClass, "tf_weapon_club", false) == 0 || StrContains(wepClass, "tf_weapon_bottle", false) == 0)
    {
        return 1.75;
    }

    return 1.0;
}

void TryApplyWeaponStun(int victim, int attacker, int weapon)
{
    if (weapon <= MaxClients || !IsValidEntity(weapon))
    {
        return;
    }

    float now = GetGameTime();
    if (now < g_flStunImmuneUntil[victim])
    {
        return;
    }

    char wepClass[BUF_MED];
    GetEntityClassname(weapon, wepClass, sizeof(wepClass));

    if (StrContains(wepClass, "tf_weapon_syringegun", false) == 0)
    {
        float stunDur = 0.55;
        TF2_StunPlayer(victim, stunDur, 0.35, TF_STUNFLAG_SLOWDOWN, attacker);
        g_flStunImmuneUntil[victim] = now + stunDur + g_cvStunCooldown.FloatValue;
    }
}

float FloatMax(float a, float b)
{
    return (a > b) ? a : b;
}

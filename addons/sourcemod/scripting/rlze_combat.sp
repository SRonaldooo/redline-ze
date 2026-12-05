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
    description = "Redline ZE knockback scaling, Scout Atomizer jump cap, CS:S ladder movement, stun immunity, blast nerf, and infinite ammo.",
    version     = "1.3.0",
    url         = "https://github.com/SRonaldooo/redline-ze"
};

ConVar g_cvKbScale;
ConVar g_cvKbHeavyMult;
ConVar g_cvKbSentryMult;
ConVar g_cvKbMaxHoriz;
ConVar g_cvKbUpwardLift;
ConVar g_cvBlastJumpScale;
ConVar g_cvInfiniteAmmo;
ConVar g_cvScoutAtomizerOnly;
ConVar g_cvLadders;
ConVar g_cvLadderSpeed;
ConVar g_cvLadderStrafe;
ConVar g_cvSniperClimb;
ConVar g_cvAirblastCooldown;
ConVar g_cvFallDamageScale;

float g_flPreDamageVel[MAXPLAYERS + 1][VEC3_LEN];
int   g_iSpawnPrimaryAmmo[MAXPLAYERS + 1];
int   g_iSpawnSecondaryAmmo[MAXPLAYERS + 1];
int   g_iAirJumpsUsed[MAXPLAYERS + 1];
int   g_iPrevButtons[MAXPLAYERS + 1];
bool  g_bOnLadder[MAXPLAYERS + 1];
float g_flLadderDetachUntil[MAXPLAYERS + 1];
float g_flNextSyringeStun[MAXPLAYERS + 1];
float g_flNextAirblast[MAXPLAYERS + 1];
float g_flNextAirblastHint[MAXPLAYERS + 1];

public void OnPluginStart()
{
    g_cvKbScale           = CreateConVar("sm_rlze_kb_scale", "6.5", "Base Zombie knockback multiplier per damage point.", _, true, 0.1, true, 20.0);
    g_cvKbHeavyMult       = CreateConVar("sm_rlze_kb_heavy_mult", "0.50", "Knockback multiplier on Zombie Heavy (0.50 = 50% resist).", _, true, 0.1, true, 2.0);
    g_cvKbSentryMult      = CreateConVar("sm_rlze_kb_sentry_mult", "0.35", "Knockback multiplier for Sentry Guns to prevent sky-launches.", _, true, 0.05, true, 2.0);
    g_cvKbMaxHoriz        = CreateConVar("sm_rlze_kb_max_speed", "780.0", "Maximum horizontal knockback speed on Zombies.", _, true, 150.0, true, 1200.0);
    g_cvKbUpwardLift      = CreateConVar("sm_rlze_kb_upward_lift", "165.0", "Small upward lift when knocking back grounded Zombies.", _, true, 0.0, true, 350.0);
    g_cvBlastJumpScale    = CreateConVar("sm_rlze_blastjump_scale", "0.55", "Multiplier applied to Survivor rocket/sticky jump impulse.", _, true, 0.1, true, 1.0);
    g_cvInfiniteAmmo      = CreateConVar("sm_rlze_infinite_ammo", "1", "Refill Survivor primary and secondary reserve ammo.", _, true, 0.0, true, 1.0);
    g_cvScoutAtomizerOnly = CreateConVar("sm_rlze_scout_atomizer_jump", "1", "Restrict Scout air-jump unless The Atomizer is equipped.", _, true, 0.0, true, 1.0);
    g_cvLadders           = CreateConVar("sm_rlze_ladders", "1", "Enable CS:S func_ladder climbing movement.", _, true, 0.0, true, 1.0);
    g_cvLadderSpeed       = CreateConVar("sm_rlze_ladder_speed", "310.0", "Vertical movement speed on CS:S func_ladders.", _, true, 100.0, true, 600.0);
    g_cvLadderStrafe      = CreateConVar("sm_rlze_ladder_strafe", "190.0", "Horizontal movement speed while strafing on ladders.", _, true, 0.0, true, 400.0);
    g_cvSniperClimb       = CreateConVar("sm_rlze_sniper_climb", "1", "Allow Human Snipers to wall-climb with melee swings.", _, true, 0.0, true, 1.0);
    g_cvAirblastCooldown  = CreateConVar("sm_rlze_airblast_cooldown", "3.5", "Minimum time between Human Pyro airblasts.", _, true, 0.5, true, 15.0);
    g_cvFallDamageScale   = CreateConVar("sm_rlze_falldamage_scale", "0.25", "Fall damage multiplier for Human Survivors (Zombies take none).", _, true, 0.0, true, 1.0);

    AutoExecConfig(true, "redline_ze_combat");

    HookEvent("player_spawn", Event_PlayerSpawn);
    HookEvent("player_death", Event_PlayerDeath);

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
    g_iSpawnPrimaryAmmo[client]   = 0;
    g_iSpawnSecondaryAmmo[client] = 0;
    g_iAirJumpsUsed[client]       = 0;
    g_iPrevButtons[client]        = 0;
    g_bOnLadder[client]          = false;
    g_flLadderDetachUntil[client] = 0.0;
    g_flNextSyringeStun[client] = 0.0;
    g_flNextAirblast[client] = 0.0;
    g_flNextAirblastHint[client] = 0.0;
    SetEntityGravity(client, 1.0);

    SDKHook(client, SDKHook_OnTakeDamage, OnClientTakeDamage);
    SDKHook(client, SDKHook_OnTakeDamagePost, OnClientTakeDamagePost);
}

public void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
    int userid = event.GetInt("userid");
    int client = GetClientOfUserId(userid);
    if (client > 0)
    {
        ResetPlayerLadderState(client);
        g_iAirJumpsUsed[client] = 0;
        g_iPrevButtons[client] = 0;
    }

    if (!IsRedlineEnabled())
    {
        return;
    }

    RequestFrame(Frame_SnapshotSpawnAmmo, userid);
}

public void Event_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
    int client = GetClientOfUserId(event.GetInt("userid"));
    if (client > 0)
    {
        ResetPlayerLadderState(client);
    }
}

public void OnClientDisconnect(int client)
{
    ResetPlayerLadderState(client);
}

void ResetPlayerLadderState(int client)
{
    if (client <= 0 || client > MaxClients)
    {
        return;
    }

    g_bOnLadder[client] = false;
    g_flLadderDetachUntil[client] = 0.0;
    if (IsClientInGame(client))
    {
        SetEntityGravity(client, 1.0);
    }
}

public void Frame_SnapshotSpawnAmmo(int userid)
{
    int client = GetClientOfUserId(userid);
    if (client <= 0 || !IsClientInGame(client) || !IsPlayerAlive(client))
    {
        return;
    }

    g_iAirJumpsUsed[client]     = 0;
    g_bOnLadder[client]         = false;
    g_flLadderDetachUntil[client] = 0.0;
    SetEntityGravity(client, 1.0);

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
    if (client <= 0 || client > MaxClients || !IsClientInGame(client))
    {
        return Plugin_Continue;
    }

    Action runResult = HandleAirblastCooldown(client, buttons);

    if (!IsPlayerAlive(client))
    {
        if (g_bOnLadder[client])
        {
            ResetPlayerLadderState(client);
        }
        g_iPrevButtons[client] = buttons;
        return runResult;
    }

    bool wasOnLadder = g_bOnLadder[client];
    if (HandleLadderMovement(client, buttons))
    {
        g_iAirJumpsUsed[client] = 0;
        g_iPrevButtons[client] = buttons;
        return runResult;
    }

    if (wasOnLadder)
    {
        g_iAirJumpsUsed[client] = 0;
    }

    if (!g_cvScoutAtomizerOnly.BoolValue || !IsRedlineEnabled()
        || TF2_GetPlayerClass(client) != TFClass_Scout)
    {
        g_iPrevButtons[client] = buttons;
        return runResult;
    }

    bool onGround = (GetEntityFlags(client) & FL_ONGROUND) != 0;
    if (onGround || g_bOnLadder[client])
    {
        g_iAirJumpsUsed[client] = 0;
        g_iPrevButtons[client] = buttons;
        return runResult;
    }

    int melee = GetPlayerWeaponSlot(client, TFWeaponSlot_Melee);
    bool hasAtomizer = (melee != -1 && IsValidEntity(melee)
        && GetEntProp(melee, Prop_Send, "m_iItemDefinitionIndex") == ITEM_ATOMIZER);
    int maxAirJumps = hasAtomizer ? 1 : 0;

    if (g_iAirJumpsUsed[client] >= maxAirJumps)
    {
        SetEntProp(client, Prop_Send, "m_iAirDash", 10);
        if ((buttons & IN_JUMP) != 0)
        {
            buttons &= ~IN_JUMP;
            runResult = Plugin_Changed;
        }
    }
    else if ((buttons & IN_JUMP) != 0 && (g_iPrevButtons[client] & IN_JUMP) == 0)
    {
        g_iAirJumpsUsed[client]++;
        SetEntProp(client, Prop_Send, "m_iAirDash", 0);
    }

    g_iPrevButtons[client] = buttons;
    return runResult;
}

Action HandleAirblastCooldown(int client, int &buttons)
{
    if (!IsRedlineEnabled() || !LibraryExists("redline_ze") || !RLZE_IsRoundActive()
        || !IsPlayerAlive(client) || RLZE_IsPlayerZombie(client)
        || TF2_GetPlayerClass(client) != TFClass_Pyro || (buttons & IN_ATTACK2) == 0)
    {
        return Plugin_Continue;
    }

    int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
    if (weapon <= MaxClients || !IsValidEntity(weapon))
    {
        return Plugin_Continue;
    }

    char classname[BUF_MED];
    GetEntityClassname(weapon, classname, sizeof(classname));
    if (StrContains(classname, "tf_weapon_flamethrower", false) != 0
        && StrContains(classname, "tf_weapon_rocketlauncher_fireball", false) != 0)
    {
        return Plugin_Continue;
    }

    float now = GetGameTime();
    float nextUse = g_flNextAirblast[client];
    if (now < nextUse)
    {
        buttons &= ~IN_ATTACK2;
        if (now >= g_flNextAirblastHint[client])
        {
            PrintHintText(client, "Airblast recharging: %.1f seconds", nextUse - now);
            g_flNextAirblastHint[client] = now + 0.5;
        }
        return Plugin_Changed;
    }

    float cooldown = g_cvAirblastCooldown.FloatValue;
    g_flNextAirblast[client] = now + cooldown;
    if (HasEntProp(weapon, Prop_Send, "m_flNextSecondaryAttack"))
    {
        SetEntPropFloat(weapon, Prop_Send, "m_flNextSecondaryAttack", now + cooldown);
    }
    else if (HasEntProp(weapon, Prop_Data, "m_flNextSecondaryAttack"))
    {
        SetEntPropFloat(weapon, Prop_Data, "m_flNextSecondaryAttack", now + cooldown);
    }

    return Plugin_Continue;
}

bool HandleLadderMovement(int client, int buttons)
{
    if (!g_cvLadders.BoolValue || !IsRedlineEnabled())
    {
        if (g_bOnLadder[client])
        {
            g_bOnLadder[client] = false;
            SetEntityGravity(client, 1.0);
        }
        return false;
    }

    float now = GetGameTime();
    if (now < g_flLadderDetachUntil[client])
    {
        return false;
    }

    float ladderNormal[VEC3_LEN];
    bool touchingLadder = IsPlayerTouchingLadder(client, ladderNormal);
    if (!touchingLadder)
    {
        if (g_bOnLadder[client])
        {
            g_bOnLadder[client] = false;
            SetEntityGravity(client, 1.0);
        }
        return false;
    }

    g_bOnLadder[client] = true;
    SetEntityGravity(client, 0.001);

    float eyeAngles[VEC3_LEN];
    float flatAngles[VEC3_LEN];
    float vecForward[VEC3_LEN];
    float vecRight[VEC3_LEN];
    GetClientEyeAngles(client, eyeAngles);
    flatAngles[AXIS_X] = 0.0;
    flatAngles[AXIS_Y] = eyeAngles[AXIS_Y];
    flatAngles[AXIS_Z] = 0.0;
    GetAngleVectors(flatAngles, vecForward, vecRight, NULL_VECTOR);

    float velocity[VEC3_LEN];
    GetEntPropVector(client, Prop_Data, "m_vecVelocity", velocity);

    if ((buttons & IN_JUMP) != 0)
    {
        ladderNormal[AXIS_Z] = 0.0;
        float normalLength = SquareRoot(
            ladderNormal[AXIS_X] * ladderNormal[AXIS_X]
            + ladderNormal[AXIS_Y] * ladderNormal[AXIS_Y]
        );

        if (normalLength < 0.01)
        {
            ladderNormal[AXIS_X] = -vecForward[AXIS_X];
            ladderNormal[AXIS_Y] = -vecForward[AXIS_Y];
            normalLength = SquareRoot(
                ladderNormal[AXIS_X] * ladderNormal[AXIS_X]
                + ladderNormal[AXIS_Y] * ladderNormal[AXIS_Y]
            );
        }

        if (normalLength < 0.01)
        {
            ladderNormal[AXIS_X] = 1.0;
            ladderNormal[AXIS_Y] = 0.0;
            normalLength = 1.0;
        }

        ladderNormal[AXIS_X] /= normalLength;
        ladderNormal[AXIS_Y] /= normalLength;

        velocity[AXIS_X] = ladderNormal[AXIS_X] * 210.0;
        velocity[AXIS_Y] = ladderNormal[AXIS_Y] * 210.0;
        velocity[AXIS_Z] = 240.0;

        TeleportEntity(client, NULL_VECTOR, NULL_VECTOR, velocity);
        g_bOnLadder[client] = false;
        SetEntityGravity(client, 1.0);
        g_flLadderDetachUntil[client] = now + 0.28;
        return true;
    }

    float climbSpeed = 0.0;
    bool moveForward = (buttons & IN_FORWARD) != 0;
    bool moveBack = (buttons & IN_BACK) != 0;
    if (moveForward && !moveBack)
    {
        climbSpeed = g_cvLadderSpeed.FloatValue;
    }
    else if (moveBack && !moveForward)
    {
        climbSpeed = -g_cvLadderSpeed.FloatValue;
    }

    if (eyeAngles[AXIS_X] > 35.0)
    {
        climbSpeed *= -1.0;
    }

    bool strafeLeft = (buttons & IN_MOVELEFT) != 0;
    bool strafeRight = (buttons & IN_MOVERIGHT) != 0;
    if (strafeLeft != strafeRight)
    {
        float strafeSpeed = g_cvLadderStrafe.FloatValue;
        float direction = strafeRight ? 1.0 : -1.0;
        velocity[AXIS_X] = vecRight[AXIS_X] * strafeSpeed * direction;
        velocity[AXIS_Y] = vecRight[AXIS_Y] * strafeSpeed * direction;
    }
    else
    {
        velocity[AXIS_X] *= 0.20;
        velocity[AXIS_Y] *= 0.20;
    }

    velocity[AXIS_Z] = climbSpeed;
    TeleportEntity(client, NULL_VECTOR, NULL_VECTOR, velocity);
    return true;
}

bool IsPlayerTouchingLadder(int client, float ladderNormal[VEC3_LEN])
{
    float origin[VEC3_LEN];
    float end[VEC3_LEN];
    float eyeAngles[VEC3_LEN];
    float flatAngles[VEC3_LEN];
    float vecForward[VEC3_LEN];
    float hullMins[VEC3_LEN];
    float hullMaxs[VEC3_LEN];

    GetClientAbsOrigin(client, origin);
    GetClientMins(client, hullMins);
    GetClientMaxs(client, hullMaxs);

    hullMins[AXIS_X] -= 4.0;
    hullMins[AXIS_Y] -= 4.0;
    hullMins[AXIS_Z] += 2.0;
    hullMaxs[AXIS_X] += 4.0;
    hullMaxs[AXIS_Y] += 4.0;

    GetClientEyeAngles(client, eyeAngles);
    flatAngles[AXIS_X] = 0.0;
    flatAngles[AXIS_Y] = eyeAngles[AXIS_Y];
    flatAngles[AXIS_Z] = 0.0;
    GetAngleVectors(flatAngles, vecForward, NULL_VECTOR, NULL_VECTOR);

    end[AXIS_X] = origin[AXIS_X] + (vecForward[AXIS_X] * 4.0);
    end[AXIS_Y] = origin[AXIS_Y] + (vecForward[AXIS_Y] * 4.0);
    end[AXIS_Z] = origin[AXIS_Z];

    Handle trace = TR_TraceHullFilterEx(
        origin,
        end,
        hullMins,
        hullMaxs,
        CONTENTS_LADDER,
        TraceFilter_WorldOnly,
        client
    );

    bool hit = (TR_DidHit(trace) || TR_StartSolid(trace));
    if (hit)
    {
        TR_GetPlaneNormal(trace, ladderNormal);
    }
    delete trace;
    return hit;
}

public bool TraceFilter_WorldOnly(int entity, int contentsMask, any data)
{
    if (entity == 0)
    {
        return true;
    }

    // CS:S func_ladder brush entities are not world entity 0; include only those
    // ladder volumes while excluding players and unrelated moving entities.
    if (entity > MaxClients && IsValidEntity(entity))
    {
        char classname[BUF_SMALL];
        GetEntityClassname(entity, classname, sizeof(classname));
        return StrEqual(classname, "func_ladder", false);
    }

    return false;
}

public Action OnClientTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[VEC3_LEN], float damagePosition[VEC3_LEN], int damagecustom)
{
    if (!IsRedlineEnabled() || !LibraryExists("redline_ze") || !RLZE_IsRoundActive() || !IsPlayerAlive(victim))
    {
        return Plugin_Continue;
    }

    if (attacker == 0 && (damagetype & DMG_FALL) != 0)
    {
        if (RLZE_IsPlayerZombie(victim))
        {
            damage = 0.0;
            return Plugin_Handled;
        }

        damage *= g_cvFallDamageScale.FloatValue;
        return Plugin_Changed;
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
    TryApplyWeaponStun(victim, attacker, weapon, inflictor);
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

    float approachDot = curVel[AXIS_X] * dir[AXIS_X] + curVel[AXIS_Y] * dir[AXIS_Y];
    if (approachDot < 0.0)
    {
        curVel[AXIS_X] -= approachDot * 0.75 * dir[AXIS_X];
        curVel[AXIS_Y] -= approachDot * 0.75 * dir[AXIS_Y];
    }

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

void TryApplyWeaponStun(int victim, int attacker, int weapon, int inflictor)
{
    bool syringeHit = false;
    char classname[BUF_MED];

    if (weapon > MaxClients && IsValidEntity(weapon))
    {
        GetEntityClassname(weapon, classname, sizeof(classname));
        syringeHit = StrContains(classname, "tf_weapon_syringegun", false) == 0;
    }

    if (!syringeHit && inflictor > MaxClients && IsValidEntity(inflictor))
    {
        GetEntityClassname(inflictor, classname, sizeof(classname));
        syringeHit = StrEqual(classname, "tf_projectile_syringe", false);
    }

    if (!syringeHit)
    {
        return;
    }

    float velocity[VEC3_LEN];
    GetEntPropVector(victim, Prop_Data, "m_vecVelocity", velocity);
    velocity[AXIS_X] *= 0.15;
    velocity[AXIS_Y] *= 0.15;
    TeleportEntity(victim, NULL_VECTOR, NULL_VECTOR, velocity);

    float now = GetGameTime();
    if (now >= g_flNextSyringeStun[victim])
    {
        TF2_StunPlayer(victim, 0.35, 0.75, TF_STUNFLAG_SLOWDOWN, attacker);
        g_flNextSyringeStun[victim] = now + 0.25;
    }
}


public Action TF2_CalcIsAttackCritical(int client, int weapon, char[] weaponname, bool &result)
{
    if (!g_cvSniperClimb.BoolValue || !IsRedlineEnabled() || !LibraryExists("redline_ze")
        || !IsClientInGame(client) || !IsPlayerAlive(client) || RLZE_IsPlayerZombie(client)
        || TF2_GetClientTeam(client) != TFTeam_Blue || TF2_GetPlayerClass(client) != TFClass_Sniper
        || weapon != GetPlayerWeaponSlot(client, TFWeaponSlot_Melee))
    {
        return Plugin_Continue;
    }

    float eyePos[VEC3_LEN];
    float eyeAngles[VEC3_LEN];
    float vecForward[VEC3_LEN];
    float end[VEC3_LEN];
    GetClientEyePosition(client, eyePos);
    GetClientEyeAngles(client, eyeAngles);
    GetAngleVectors(eyeAngles, vecForward, NULL_VECTOR, NULL_VECTOR);

    for (int axis = AXIS_X; axis <= AXIS_Z; axis++)
    {
        end[axis] = eyePos[axis] + (vecForward[axis] * 75.0);
    }

    Handle trace = TR_TraceRayFilterEx(
        eyePos,
        end,
        MASK_PLAYERSOLID_BRUSHONLY,
        RayType_EndPoint,
        TraceFilter_SniperClimb,
        client
    );

    bool hit = TR_DidHit(trace);
    delete trace;
    if (hit)
    {
        RequestFrame(Frame_ApplySniperClimb, GetClientUserId(client));
    }

    return Plugin_Continue;
}

public bool TraceFilter_SniperClimb(int entity, int contentsMask, any data)
{
    return !(entity >= 1 && entity <= MaxClients);
}

public void Frame_ApplySniperClimb(int userid)
{
    int client = GetClientOfUserId(userid);
    if (client <= 0 || !IsClientInGame(client) || !IsPlayerAlive(client)
        || TF2_GetPlayerClass(client) != TFClass_Sniper
        || (LibraryExists("redline_ze") && RLZE_IsPlayerZombie(client)))
    {
        return;
    }

    float velocity[VEC3_LEN];
    GetEntPropVector(client, Prop_Data, "m_vecVelocity", velocity);
    velocity[AXIS_Z] = 480.0;
    TeleportEntity(client, NULL_VECTOR, NULL_VECTOR, velocity);
}

float FloatMax(float a, float b)
{
    return (a > b) ? a : b;
}

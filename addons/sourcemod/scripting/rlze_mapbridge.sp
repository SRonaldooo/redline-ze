#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <regex>
#include <tf2>
#include <tf2_stocks>
#include <redline_ze>

#define SF_BREAK_TRIGGER_ONLY      1
#define SF_BUTTON_TOUCH_ACTIVATES  256
#define SF_BUTTON_DAMAGE_ACTIVATES 512
#define SF_BUTTON_USE_ACTIVATES    1024

#define FLASHLIGHT_CLICK_SND       "items/flashlight1.wav"

public Plugin myinfo =
{
    name        = "[Redline ZE] Map Bridge, Stage Timers & Entity Glows",
    author      = RLZE_AUTHOR,
    description = "Unlocks Survivor E/+use switches, F-key !fl flashlight, solo stage-win fallback, HUD timers, and 3D glows.",
    version     = "1.1.3",
    url         = "https://github.com/SRonaldooo/redline-ze"
};

enum struct HudCountdown
{
    bool active;
    int  remaining;
    char label[BUF_LARGE];
}

ConVar g_cvGlowEntities;
ConVar g_cvAnnounceButtons;
ConVar g_cvHudTimers;
ConVar g_cvAllowPointServerCmd;
ConVar g_cvFlashlight;
ConVar g_cvFlashlightRange;
ConVar g_cvStageAutoWin;

Regex  g_hTimeRegex;
Regex  g_hStageWinRegex;
Handle g_hHudTimerSync;
Handle g_hStageWinTimer;

HudCountdown g_Timers[MAX_HUD_TIMERS];
float        g_flLastButtonAnnounce[MAX_EDICT_LIMIT];
bool         g_bButtonPressedOnce[MAX_EDICT_LIMIT];
int          g_iButtonSpriteRef[MAX_EDICT_LIMIT];
int          g_iFlashlightOwner[MAX_EDICT_LIMIT];

float        g_flNextUseTime[MAXPLAYERS + 1];
bool         g_bFlashlightOn[MAXPLAYERS + 1];
int          g_iFlashlightRef[MAXPLAYERS + 1];
float        g_flNextFlToggle[MAXPLAYERS + 1];
bool         g_bShownFlTip[MAXPLAYERS + 1];

char         g_szLastMapSay[BUF_TEXT];
float        g_flLastMapSayTime;

public void OnPluginStart()
{
    g_cvGlowEntities        = CreateConVar("sm_rlze_entity_glows", "1", "Spawn glowing Green orbs on usable buttons and highlight shootable breakables Yellow.", _, true, 0.0, true, 1.0);
    g_cvAnnounceButtons     = CreateConVar("sm_rlze_announce_buttons", "1", "Announce in chat when a Survivor triggers a map switch.", _, true, 0.0, true, 1.0);
    g_cvHudTimers           = CreateConVar("sm_rlze_hud_timers", "1", "Parse map 'say' countdowns into live HUD timers.", _, true, 0.0, true, 1.0);
    g_cvAllowPointServerCmd = CreateConVar("sm_rlze_allow_point_servercmd", "1", "Set sv_allow_point_servercommand to 'always' on active ZE maps, restoring 'official' otherwise.", _, true, 0.0, true, 1.0);
    g_cvFlashlight          = CreateConVar("sm_rlze_flashlight", "1", "Enable F-key (+inspect) and !fl personal dynamic flashlight.", _, true, 0.0, true, 1.0);
    g_cvFlashlightRange     = CreateConVar("sm_rlze_flashlight_range", "950.0", "Maximum reach of the personal flashlight beam in Hammer units.", _, true, 250.0, true, 2000.0);
    g_cvStageAutoWin        = CreateConVar("sm_rlze_stage_autowin", "1", "Award fallback BLU win 5.5s after 'STAGE BEATEN' if the round has not ended yet.", _, true, 0.0, true, 1.0);

    AutoExecConfig(true, "redline_ze_mapbridge");

    g_hTimeRegex     = new Regex("\\b(\\d+)\\s*(?:seconds?|secs?|sec|s)\\b", PCRE_CASELESS);
    g_hStageWinRegex = new Regex("\\b(?:stage|level|act|map)\\s*\\d*\\s*(?:beaten|completed?|cleared|won)\\b", PCRE_CASELESS);
    g_hHudTimerSync  = CreateHudSynchronizer();

    for (int i = 0; i < MAX_EDICT_LIMIT; i++)
    {
        g_iButtonSpriteRef[i] = INVALID_ENT_REFERENCE;
        g_iFlashlightOwner[i] = 0;
    }

    for (int i = 1; i <= MaxClients; i++)
    {
        g_iFlashlightRef[i] = INVALID_ENT_REFERENCE;
    }

    RegServerCmd("roundtime_new", ServerCmd_RoundTimeNew);
    RegConsoleCmd("sm_fl", Command_ToggleFlashlight, "Toggle personal ZE flashlight.");
    RegConsoleCmd("sm_flashlight", Command_ToggleFlashlight, "Toggle personal ZE flashlight.");

    AddCommandListener(Command_InterceptSay, "say");
    AddCommandListener(Command_VoiceMenuUse, "voicemenu");
    AddCommandListener(Command_InspectListener, "+inspect_server");

    HookEvent("teamplay_round_start", Event_RoundStart, EventHookMode_PostNoCopy);
    HookEvent("teamplay_round_win", Event_RoundEnd, EventHookMode_PostNoCopy);
    HookEvent("teamplay_round_stalemate", Event_RoundEnd, EventHookMode_PostNoCopy);
    HookEvent("player_spawn", Event_PlayerSpawn);
    HookEvent("player_death", Event_PlayerDeath);

    CreateTimer(1.0, Timer_TickHudCountdowns, _, TIMER_REPEAT);
    CreateTimer(0.2, Timer_SetupMapEntities, _, TIMER_FLAG_NO_MAPCHANGE);
}

public void OnPluginEnd()
{
    CancelStageWinTimer();
    CleanupButtonSprites();
    CleanupAllFlashlights();
}

bool IsRedlineEnabled()
{
    return (!LibraryExists("redline_ze") || RLZE_IsEnabled());
}

bool IsClientZombieSafe(int client)
{
    if (LibraryExists("redline_ze"))
    {
        return RLZE_IsPlayerZombie(client);
    }
    return (TF2_GetClientTeam(client) == TFTeam_Red);
}

public void OnConfigsExecuted()
{
    ConVar cvUse        = FindConVar("tf_allow_player_use");
    ConVar cvServerCmd  = FindConVar("sv_allow_point_servercommand");
    ConVar cvFlashlight = FindConVar("mp_flashlight");

    if (IsRedlineEnabled())
    {
        if (cvUse != null)
        {
            cvUse.SetInt(1);
        }
        if (cvFlashlight != null)
        {
            cvFlashlight.SetInt(1);
        }
        if (cvServerCmd != null && g_cvAllowPointServerCmd.BoolValue)
        {
            cvServerCmd.SetString("always");
        }
    }
    else if (cvServerCmd != null && g_cvAllowPointServerCmd.BoolValue)
    {
        cvServerCmd.SetString("official");
    }
}

public void OnMapStart()
{
    PrecacheModel("materials/sprites/glow01.vmt", true);
    PrecacheSound(FLASHLIGHT_CLICK_SND, true);

    ClearAllHudTimers();
    g_szLastMapSay[AXIS_X] = '\0';
    g_flLastMapSayTime     = 0.0;

    for (int i = 1; i <= MaxClients; i++)
    {
        g_flNextUseTime[i]  = 0.0;
        g_flNextFlToggle[i] = 0.0;
        g_bShownFlTip[i]    = false;
        g_iFlashlightRef[i] = INVALID_ENT_REFERENCE;
    }
}

public void OnMapEnd()
{
    CancelStageWinTimer();
    CleanupAllFlashlights();
}

public void OnClientDisconnect(int client)
{
    DestroyFlashlightEntity(client);
    g_bFlashlightOn[client]  = false;
    g_bShownFlTip[client]    = false;
    g_flNextFlToggle[client] = 0.0;
    g_flNextUseTime[client]  = 0.0;
}

public void Event_RoundStart(Event event, const char[] name, bool dontBroadcast)
{
    CancelStageWinTimer();

    if (!IsRedlineEnabled())
    {
        return;
    }

    ClearAllHudTimers();
    CreateTimer(0.35, Timer_SetupMapEntities, _, TIMER_FLAG_NO_MAPCHANGE);
}

public void Event_RoundEnd(Event event, const char[] name, bool dontBroadcast)
{
    CancelStageWinTimer();
    ClearAllHudTimers();
    CleanupButtonSprites();
    CleanupAllFlashlights();
}

public void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
    if (!IsRedlineEnabled())
    {
        return;
    }

    RequestFrame(Frame_OnPlayerSpawnPost, event.GetInt("userid"));
}

public void Frame_OnPlayerSpawnPost(int userid)
{
    int client = GetClientOfUserId(userid);
    if (client <= 0 || !IsClientInGame(client) || IsFakeClient(client) || !IsPlayerAlive(client))
    {
        return;
    }

    if (g_cvFlashlight.BoolValue)
    {
        if (g_bFlashlightOn[client])
        {
            EnsureFlashlightEntity(client);
        }
        else if (!g_bShownFlTip[client])
        {
            g_bShownFlTip[client] = true;
            PrintToChat(client, "%s \x07EBEBEBDark tunnel ahead? Press \x07FFD700F \x07EBEBEB(or type \x07FFD700!fl\x07EBEBEB) to toggle your Flashlight!", RLZE_CHAT_TAG);
        }
    }
}

public void Event_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
    int client = GetClientOfUserId(event.GetInt("userid"));
    if (client > 0)
    {
        DestroyFlashlightEntity(client);
    }
}

// ========================================================================
// F-Key (+inspect_server), impulse 100 & !fl Personal Dynamic Flashlight
// ========================================================================

public Action Command_ToggleFlashlight(int client, int args)
{
    if (!IsRedlineEnabled() || !g_cvFlashlight.BoolValue || client <= 0 || !IsClientInGame(client))
    {
        return Plugin_Handled;
    }

    ToggleClientFlashlight(client, true);
    return Plugin_Handled;
}

public Action Command_InspectListener(int client, const char[] command, int argc)
{
    if (IsRedlineEnabled() && g_cvFlashlight.BoolValue && client > 0 && IsClientInGame(client) && IsPlayerAlive(client))
    {
        ToggleClientFlashlight(client, false);
    }
    return Plugin_Continue;
}

public Action OnClientCommandKeyValues(int client, KeyValues kv)
{
    if (!IsRedlineEnabled() || !g_cvFlashlight.BoolValue || client <= 0 || !IsClientInGame(client) || !IsPlayerAlive(client))
    {
        return Plugin_Continue;
    }

    char cmd[BUF_SMALL];
    if (kv.GetSectionName(cmd, sizeof(cmd)) && StrEqual(cmd, "+inspect_server", false))
    {
        ToggleClientFlashlight(client, false);
    }
    return Plugin_Continue;
}

void ToggleClientFlashlight(int client, bool notifyChat)
{
    if (IsFakeClient(client))
    {
        return;
    }

    float now = GetGameTime();
    if (now < g_flNextFlToggle[client])
    {
        return;
    }
    g_flNextFlToggle[client] = now + 0.30;

    g_bFlashlightOn[client] = !g_bFlashlightOn[client];

    if (g_bFlashlightOn[client] && IsPlayerAlive(client))
    {
        EnsureFlashlightEntity(client);
        UpdateClientFlashlightPos(client);
    }
    else
    {
        DestroyFlashlightEntity(client);
    }

    EmitSoundToClient(client, FLASHLIGHT_CLICK_SND, _, SNDCHAN_ITEM, SNDLEVEL_NORMAL, SND_NOFLAGS, 0.65);

    if (notifyChat)
    {
        PrintToChat(client, "%s \x07EBEBEBFlashlight: %s", RLZE_CHAT_TAG, g_bFlashlightOn[client] ? "\x073BFF6FON" : "\x07FF5050OFF");
    }
}

void EnsureFlashlightEntity(int client)
{
    int existing = EntRefToEntIndex(g_iFlashlightRef[client]);
    if (existing != INVALID_ENT_REFERENCE && IsValidEntity(existing))
    {
        return;
    }

    int light = CreateEntityByName("light_dynamic");
    if (light == -1)
    {
        return;
    }

    DispatchKeyValue(light, "_light", "250 250 235 255");
    DispatchKeyValue(light, "brightness", "5");
    DispatchKeyValueFloat(light, "spotlight_radius", 320.0);
    DispatchKeyValueFloat(light, "distance", 480.0);
    DispatchKeyValue(light, "inner_cone", "45");
    DispatchKeyValue(light, "cone", "75");
    DispatchKeyValue(light, "style", "0");
    DispatchSpawn(light);
    ActivateEntity(light);
    AcceptEntityInput(light, "TurnOn");

    if (light > 0 && light < MAX_EDICT_LIMIT)
    {
        g_iFlashlightOwner[light] = client;
    }

    SDKHook(light, SDKHook_SetTransmit, OnFlashlightTransmit);
    g_iFlashlightRef[client] = EntIndexToEntRef(light);
}

public Action OnFlashlightTransmit(int entity, int client)
{
    if (entity > 0 && entity < MAX_EDICT_LIMIT && g_iFlashlightOwner[entity] == client)
    {
        return Plugin_Continue;
    }
    return Plugin_Handled;
}

void UpdateClientFlashlightPos(int client)
{
    int light = EntRefToEntIndex(g_iFlashlightRef[client]);
    if (light == INVALID_ENT_REFERENCE || !IsValidEntity(light))
    {
        g_iFlashlightRef[client] = INVALID_ENT_REFERENCE;
        return;
    }

    float eyePos[VEC3_LEN];
    float eyeAng[VEC3_LEN];
    float fwd[VEC3_LEN];
    GetClientEyePosition(client, eyePos);
    GetClientEyeAngles(client, eyeAng);
    GetAngleVectors(eyeAng, fwd, NULL_VECTOR, NULL_VECTOR);

    Handle trace = TR_TraceRayFilterEx(eyePos, eyeAng, MASK_SHOT, RayType_Infinite, TraceFilter_IgnorePlayers, client);

    float endPos[VEC3_LEN];
    float maxDist = g_cvFlashlightRange.FloatValue;

    if (TR_DidHit(trace))
    {
        TR_GetEndPosition(endPos, trace);
        float dist = GetVectorDistance(eyePos, endPos);
        if (dist > maxDist)
        {
            for (int axis = AXIS_X; axis <= AXIS_Z; axis++)
            {
                endPos[axis] = eyePos[axis] + (fwd[axis] * maxDist);
            }
        }
        else
        {
            float pullBack = (dist > 28.0) ? 20.0 : (dist * 0.5);
            for (int axis = AXIS_X; axis <= AXIS_Z; axis++)
            {
                endPos[axis] -= fwd[axis] * pullBack;
            }
        }
    }
    else
    {
        for (int axis = AXIS_X; axis <= AXIS_Z; axis++)
        {
            endPos[axis] = eyePos[axis] + (fwd[axis] * maxDist);
        }
    }

    delete trace;
    TeleportEntity(light, endPos, eyeAng, NULL_VECTOR);
}

public bool TraceFilter_IgnorePlayers(int entity, int contentsMask, any data)
{
    if (entity >= 1 && entity <= MaxClients)
    {
        return false;
    }
    return true;
}

void DestroyFlashlightEntity(int client)
{
    int light = EntRefToEntIndex(g_iFlashlightRef[client]);
    if (light != INVALID_ENT_REFERENCE && IsValidEntity(light))
    {
        if (light > 0 && light < MAX_EDICT_LIMIT)
        {
            g_iFlashlightOwner[light] = 0;
        }
        AcceptEntityInput(light, "TurnOff");
        RemoveEntity(light);
    }
    g_iFlashlightRef[client] = INVALID_ENT_REFERENCE;
}

void CleanupAllFlashlights()
{
    for (int i = 1; i <= MaxClients; i++)
    {
        DestroyFlashlightEntity(i);
    }
}

// ========================================================================
// TF2 'E' Key ("MEDIC!" voicemenu 0 0) & +use Survivor Button Activator
// ========================================================================

public Action Command_VoiceMenuUse(int client, const char[] command, int argc)
{
    if (!IsRedlineEnabled() || client <= 0 || !IsClientInGame(client) || !IsPlayerAlive(client) || argc < 2)
    {
        return Plugin_Continue;
    }

    char catStr[BUF_TINY];
    char subStr[BUF_TINY];
    GetCmdArg(1, catStr, sizeof(catStr));
    GetCmdArg(2, subStr, sizeof(subStr));

    if (StringToInt(catStr) == 0 && StringToInt(subStr) == 0)
    {
        if (TryPressLookedAtButton(client))
        {
            return Plugin_Handled;
        }
    }

    return Plugin_Continue;
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse)
{
    if (!IsRedlineEnabled() || !IsClientInGame(client) || !IsPlayerAlive(client) || IsFakeClient(client))
    {
        return Plugin_Continue;
    }

    Action res = Plugin_Continue;

    if (impulse == 100 && g_cvFlashlight.BoolValue)
    {
        ToggleClientFlashlight(client, false);
        impulse = 0;
        res = Plugin_Changed;
    }

    if (g_bFlashlightOn[client] && g_cvFlashlight.BoolValue)
    {
        UpdateClientFlashlightPos(client);
    }

    if ((buttons & IN_USE) != 0)
    {
        TryPressLookedAtButton(client);
    }

    return res;
}

bool TryPressLookedAtButton(int client)
{
    if (IsClientZombieSafe(client))
    {
        return false;
    }

    float now = GetGameTime();
    if (now < g_flNextUseTime[client])
    {
        return false;
    }

    int bestBtn = FindAimedButton(client, "func_button");
    if (bestBtn == -1)
    {
        bestBtn = FindAimedButton(client, "func_rot_button");
    }

    if (bestBtn != -1)
    {
        g_flNextUseTime[client] = now + 0.35;
        AcceptEntityInput(bestBtn, "Use", client, client);
        return true;
    }

    return false;
}

int FindAimedButton(int client, const char[] classname)
{
    float eyePos[VEC3_LEN];
    float eyeAng[VEC3_LEN];
    float fwd[VEC3_LEN];
    GetClientEyePosition(client, eyePos);
    GetClientEyeAngles(client, eyeAng);
    GetAngleVectors(eyeAng, fwd, NULL_VECTOR, NULL_VECTOR);

    int   bestEnt = -1;
    float bestDot = 0.65;
    int   ent     = -1;

    while ((ent = FindEntityByClassname(ent, classname)) != -1)
    {
        if (HasEntProp(ent, Prop_Data, "m_bLocked") && GetEntProp(ent, Prop_Data, "m_bLocked") != 0)
        {
            continue;
        }
        if (ent < MAX_EDICT_LIMIT && g_bButtonPressedOnce[ent])
        {
            float waitVal = GetEntPropFloat(ent, Prop_Data, "m_flWait");
            if (waitVal < 0.0)
            {
                continue;
            }
        }

        int spawnFlags = GetEntProp(ent, Prop_Data, "m_spawnflags");
        if ((spawnFlags & (SF_BUTTON_USE_ACTIVATES | SF_BUTTON_TOUCH_ACTIVATES)) == 0 &&
            (spawnFlags & SF_BUTTON_DAMAGE_ACTIVATES) != 0)
        {
            continue;
        }

        float worldMin[VEC3_LEN];
        float worldMax[VEC3_LEN];
        float center[VEC3_LEN];
        GetEntityWorldBounds(ent, worldMin, worldMax, center);

        float closest[VEC3_LEN];
        closest[AXIS_X] = ClampFloat(eyePos[AXIS_X], worldMin[AXIS_X], worldMax[AXIS_X]);
        closest[AXIS_Y] = ClampFloat(eyePos[AXIS_Y], worldMin[AXIS_Y], worldMax[AXIS_Y]);
        closest[AXIS_Z] = ClampFloat(eyePos[AXIS_Z], worldMin[AXIS_Z], worldMax[AXIS_Z]);

        if (GetVectorDistance(eyePos, closest) > 108.0)
        {
            continue;
        }

        float toCenter[VEC3_LEN];
        MakeVectorFromPoints(eyePos, center, toCenter);
        NormalizeVector(toCenter, toCenter);

        float dot = GetVectorDotProduct(fwd, toCenter);
        if (dot > bestDot)
        {
            bestDot = dot;
            bestEnt = ent;
        }
    }

    return bestEnt;
}

void GetEntityWorldBounds(int ent, float worldMin[VEC3_LEN], float worldMax[VEC3_LEN], float center[VEC3_LEN])
{
    float origin[VEC3_LEN];
    float mins[VEC3_LEN];
    float maxs[VEC3_LEN];
    GetEntPropVector(ent, Prop_Send, "m_vecOrigin", origin);
    GetEntPropVector(ent, Prop_Send, "m_vecMins", mins);
    GetEntPropVector(ent, Prop_Send, "m_vecMaxs", maxs);

    for (int axis = AXIS_X; axis <= AXIS_Z; axis++)
    {
        worldMin[axis] = origin[axis] + mins[axis];
        worldMax[axis] = origin[axis] + maxs[axis];
        center[axis]   = (worldMin[axis] + worldMax[axis]) * 0.5;
    }
}

float ClampFloat(float val, float minVal, float maxVal)
{
    if (val < minVal)
    {
        return minVal;
    }
    if (val > maxVal)
    {
        return maxVal;
    }
    return val;
}

// ========================================================================
// Map Server Commands, Stage-Win Fallback & HUD Stage Countdown Parser
// ========================================================================

public Action ServerCmd_RoundTimeNew(int args)
{
    if (!IsRedlineEnabled() || args < 1)
    {
        return Plugin_Handled;
    }

    char timeArg[BUF_SMALL];
    GetCmdArg(1, timeArg, sizeof(timeArg));
    int secs = StringToInt(timeArg);

    if (secs > 0 && LibraryExists("redline_ze"))
    {
        RLZE_SetRoundTime(secs);
    }
    return Plugin_Handled;
}

public Action Command_InterceptSay(int client, const char[] command, int argc)
{
    if (!IsRedlineEnabled() || client != 0 || argc < 1)
    {
        return Plugin_Continue;
    }

    char rawText[BUF_TEXT];
    GetCmdArgString(rawText, sizeof(rawText));
    StripQuotes(rawText);
    CleanMapBannerText(rawText, sizeof(rawText));

    if (rawText[AXIS_X] == '\0')
    {
        return Plugin_Handled;
    }

    float now = GetGameTime();
    if ((now - g_flLastMapSayTime) < 0.15 && StrEqual(rawText, g_szLastMapSay, false))
    {
        return Plugin_Handled;
    }
    strcopy(g_szLastMapSay, sizeof(g_szLastMapSay), rawText);
    g_flLastMapSayTime = now;

    PrintToChatAll("\x07FF3B3B[Map] \x07FFD700%s", rawText);

    // Fallback stage-win check (advances stage cleanly in solo runs or if a zombie escapes the nuke)
    if (g_cvStageAutoWin.BoolValue && g_hStageWinRegex != null && g_hStageWinRegex.Match(rawText) > 0)
    {
        CancelStageWinTimer();
        g_hStageWinTimer = CreateTimer(5.5, Timer_ForceStageBlueWin);
    }

    if (g_cvHudTimers.BoolValue && g_hTimeRegex != null && g_hTimeRegex.Match(rawText) > 0)
    {
        char secStr[BUF_TINY];
        g_hTimeRegex.GetSubString(1, secStr, sizeof(secStr));
        int seconds = StringToInt(secStr);

        if (seconds >= 3 && seconds <= 300)
        {
            char label[BUF_LARGE];
            ExtractTimerLabel(rawText, secStr, label, sizeof(label));
            AddOrUpdateHudTimer(label, seconds);
        }
    }

    return Plugin_Handled;
}

void CancelStageWinTimer()
{
    if (g_hStageWinTimer != null)
    {
        delete g_hStageWinTimer;
        g_hStageWinTimer = null;
    }
}

public Action Timer_ForceStageBlueWin(Handle timer)
{
    g_hStageWinTimer = null;

    if (!IsRedlineEnabled())
    {
        return Plugin_Stop;
    }

    int winEnt = CreateEntityByName("game_round_win");
    if (winEnt != -1)
    {
        DispatchKeyValue(winEnt, "force_map_reset", "1");
        DispatchKeyValue(winEnt, "switch_teams", "0");
        DispatchKeyValue(winEnt, "TeamNum", "3");
        DispatchSpawn(winEnt);

        SetVariantString("OnRoundWin !self:Kill::0.2:1");
        AcceptEntityInput(winEnt, "AddOutput");

        SetVariantInt(view_as<int>(TFTeam_Blue));
        AcceptEntityInput(winEnt, "SetTeam");
        AcceptEntityInput(winEnt, "RoundWin");

        PrintToChatAll("%s \x0766CCFFStage cleared! \x07EBEBEBAdvancing to next stage...", RLZE_CHAT_TAG);
    }

    return Plugin_Stop;
}

void CleanMapBannerText(char[] buffer, int maxlen)
{
    TrimString(buffer);
    int len = strlen(buffer);

    int start = 0;
    while (start < len && (buffer[start] == '*' || buffer[start] == ' ' || buffer[start] == '>'))
    {
        start++;
    }

    int end = len - 1;
    while (end >= start && (buffer[end] == '*' || buffer[end] == ' ' || buffer[end] == '<'))
    {
        buffer[end] = '\0';
        end--;
    }

    if (start > 0)
    {
        strcopy(buffer, maxlen, buffer[start]);
    }
}

void ExtractTimerLabel(const char[] fullText, const char[] secStr, char[] outLabel, int maxLen)
{
    char needle[BUF_SMALL];

    Format(needle, sizeof(needle), " in %s", secStr);
    int pos = StrContains(fullText, needle, false);

    if (pos <= 2)
    {
        Format(needle, sizeof(needle), " for another %s", secStr);
        pos = StrContains(fullText, needle, false);
    }
    if (pos <= 2)
    {
        Format(needle, sizeof(needle), " for %s", secStr);
        pos = StrContains(fullText, needle, false);
    }

    if (pos > 2)
    {
        strcopy(outLabel, maxLen, fullText);
        if (pos < maxLen)
        {
            outLabel[pos] = '\0';
        }
        TrimString(outLabel);
        return;
    }

    strcopy(outLabel, maxLen, fullText);
}

void AddOrUpdateHudTimer(const char[] label, int seconds)
{
    for (int i = 0; i < MAX_HUD_TIMERS; i++)
    {
        if (g_Timers[i].active && StrEqual(g_Timers[i].label, label, false))
        {
            g_Timers[i].remaining = seconds;
            return;
        }
    }

    for (int i = 0; i < MAX_HUD_TIMERS; i++)
    {
        if (!g_Timers[i].active)
        {
            g_Timers[i].active    = true;
            g_Timers[i].remaining = seconds;
            strcopy(g_Timers[i].label, BUF_LARGE, label);
            return;
        }
    }

    int minIdx = 0;
    for (int i = 1; i < MAX_HUD_TIMERS; i++)
    {
        if (g_Timers[i].remaining < g_Timers[minIdx].remaining)
        {
            minIdx = i;
        }
    }
    g_Timers[minIdx].active    = true;
    g_Timers[minIdx].remaining = seconds;
    strcopy(g_Timers[minIdx].label, BUF_LARGE, label);
}

public Action Timer_TickHudCountdowns(Handle timer)
{
    if (!IsRedlineEnabled())
    {
        return Plugin_Continue;
    }

    char hudBuf[BUF_TEXT];
    bool anyActive = false;

    for (int i = 0; i < MAX_HUD_TIMERS; i++)
    {
        if (!g_Timers[i].active)
        {
            continue;
        }

        anyActive = true;
        char line[BUF_LARGE + BUF_SMALL];
        if (g_Timers[i].remaining > 0)
        {
            Format(line, sizeof(line), "⏱ %s: %ds\n", g_Timers[i].label, g_Timers[i].remaining);
            g_Timers[i].remaining--;
        }
        else
        {
            Format(line, sizeof(line), "✔ %s: CLEAR!\n", g_Timers[i].label);
            g_Timers[i].active = false;
        }
        StrCat(hudBuf, sizeof(hudBuf), line);
    }

    if (anyActive)
    {
        SetHudTextParams(-1.0, 0.12, 1.15, 255, 225, 75, 255, 0, 0.0, 0.0, 0.0);
        for (int client = 1; client <= MaxClients; client++)
        {
            if (IsClientInGame(client) && !IsFakeClient(client))
            {
                ShowSyncHudText(client, g_hHudTimerSync, "%s", hudBuf);
            }
        }
    }

    return Plugin_Continue;
}

void ClearAllHudTimers()
{
    for (int i = 0; i < MAX_HUD_TIMERS; i++)
    {
        g_Timers[i].active        = false;
        g_Timers[i].remaining     = 0;
        g_Timers[i].label[AXIS_X] = '\0';
    }
}

// ========================================================================
// Glowing Green Button Orbs (env_sprite) & True Shootable Breakables
// ========================================================================

public Action Timer_SetupMapEntities(Handle timer)
{
    if (!IsRedlineEnabled())
    {
        return Plugin_Stop;
    }

    CleanupButtonSprites();

    for (int i = 0; i < MAX_EDICT_LIMIT; i++)
    {
        g_flLastButtonAnnounce[i] = 0.0;
        g_bButtonPressedOnce[i]   = false;
    }

    SetupMapButtons("func_button");
    SetupMapButtons("func_rot_button");

    SetupMapBreakables("func_breakable");
    SetupMapBreakables("func_physbox");
    SetupMapBreakables("func_physbox_multiplayer");

    return Plugin_Stop;
}

void SetupMapButtons(const char[] classname)
{
    int ent = -1;
    while ((ent = FindEntityByClassname(ent, classname)) != -1)
    {
        HookSingleEntityOutput(ent, "OnPressed", OnMapButtonPressed);

        if (!g_cvGlowEntities.BoolValue)
        {
            continue;
        }

        char targetName[BUF_MED];
        GetEntPropString(ent, Prop_Data, "m_iName", targetName, sizeof(targetName));
        if (StrEqual(targetName, "s1_button", false) || StrEqual(targetName, "s2_button", false))
        {
            continue;
        }

        if (IsBrushVisiblyRendered(ent))
        {
            SetEntityRenderMode(ent, RENDER_TRANSCOLOR);
            SetEntityRenderColor(ent, 60, 255, 90, 255);
        }

        if (ent > 0 && ent < MAX_EDICT_LIMIT)
        {
            g_iButtonSpriteRef[ent] = SpawnButtonGlowSprite(ent, "60 255 90");
        }
    }
}

int SpawnButtonGlowSprite(int buttonEnt, const char[] rgbColor)
{
    int sprite = CreateEntityByName("env_sprite");
    if (sprite == -1)
    {
        return INVALID_ENT_REFERENCE;
    }

    float worldMin[VEC3_LEN];
    float worldMax[VEC3_LEN];
    float center[VEC3_LEN];
    GetEntityWorldBounds(buttonEnt, worldMin, worldMax, center);

    DispatchKeyValue(sprite, "model", "materials/sprites/glow01.vmt");
    DispatchKeyValue(sprite, "rendermode", "9");
    DispatchKeyValue(sprite, "renderamt", "215");
    DispatchKeyValue(sprite, "rendercolor", rgbColor);
    DispatchKeyValue(sprite, "scale", "0.45");
    DispatchKeyValue(sprite, "GlowProxySize", "16.0");
    DispatchSpawn(sprite);
    ActivateEntity(sprite);

    TeleportEntity(sprite, center, NULL_VECTOR, NULL_VECTOR);
    SetVariantString("!activator");
    AcceptEntityInput(sprite, "SetParent", buttonEnt);
    AcceptEntityInput(sprite, "ShowSprite");

    return EntIndexToEntRef(sprite);
}

void CleanupButtonSprites()
{
    for (int i = 0; i < MAX_EDICT_LIMIT; i++)
    {
        int sprite = EntRefToEntIndex(g_iButtonSpriteRef[i]);
        if (sprite != INVALID_ENT_REFERENCE && IsValidEntity(sprite))
        {
            RemoveEntity(sprite);
        }
        g_iButtonSpriteRef[i] = INVALID_ENT_REFERENCE;
    }
}

void SetupMapBreakables(const char[] classname)
{
    int ent = -1;
    while ((ent = FindEntityByClassname(ent, classname)) != -1)
    {
        int hp         = GetEntProp(ent, Prop_Data, "m_iHealth");
        int takeDmg    = GetEntProp(ent, Prop_Data, "m_takedamage");
        int spawnFlags = GetEntProp(ent, Prop_Data, "m_spawnflags");

        if (hp <= 0 || takeDmg <= 0 || (spawnFlags & SF_BREAK_TRIGGER_ONLY) != 0)
        {
            continue;
        }

        SDKHook(ent, SDKHook_OnTakeDamagePost, OnBreakableDamagedPost);

        if (g_cvGlowEntities.BoolValue && IsBrushVisiblyRendered(ent))
        {
            SetEntityRenderMode(ent, RENDER_TRANSCOLOR);
            SetEntityRenderColor(ent, 255, 235, 50, 255);
        }
    }
}

bool IsBrushVisiblyRendered(int ent)
{
    if (HasEntProp(ent, Prop_Send, "m_fEffects"))
    {
        if ((GetEntProp(ent, Prop_Send, "m_fEffects") & EF_NODRAW_FLAG) != 0)
        {
            return false;
        }
    }

    RenderMode mode = GetEntityRenderMode(ent);
    if (mode == RENDER_NONE)
    {
        return false;
    }

    int clrOffset = GetEntSendPropOffs(ent, "m_clrRender");
    if (clrOffset > 0 && mode != RENDER_NORMAL)
    {
        int alpha = GetEntData(ent, clrOffset + AXIS_Z + 1, 1);
        if (alpha < 50)
        {
            return false;
        }
    }

    return true;
}

public void OnMapButtonPressed(const char[] output, int caller, int activator, float delay)
{
    if (caller <= 0 || !IsValidEntity(caller))
    {
        return;
    }

    if (caller < MAX_EDICT_LIMIT)
    {
        g_bButtonPressedOnce[caller] = true;
    }

    if (g_cvGlowEntities.BoolValue)
    {
        if (IsBrushVisiblyRendered(caller))
        {
            SetEntityRenderMode(caller, RENDER_TRANSCOLOR);
            SetEntityRenderColor(caller, 255, 80, 50, 255);
        }

        if (caller < MAX_EDICT_LIMIT)
        {
            int sprite = EntRefToEntIndex(g_iButtonSpriteRef[caller]);
            if (sprite != INVALID_ENT_REFERENCE && IsValidEntity(sprite))
            {
                SetVariantString("255 80 50");
                AcceptEntityInput(sprite, "Color");
            }
        }
    }

    if (!g_cvAnnounceButtons.BoolValue || activator < 1 || activator > MaxClients || !IsClientInGame(activator))
    {
        return;
    }

    float now = GetGameTime();
    if (caller < MAX_EDICT_LIMIT && (now - g_flLastButtonAnnounce[caller]) < 5.0)
    {
        return;
    }
    if (caller < MAX_EDICT_LIMIT)
    {
        g_flLastButtonAnnounce[caller] = now;
    }

    char targetName[BUF_MED];
    GetEntPropString(caller, Prop_Data, "m_iName", targetName, sizeof(targetName));
    if (targetName[AXIS_X] != '\0')
    {
        PrintToChatAll("%s \x0766CCFF%N \x07EBEBEBtriggered switch \x07FFD700%s\x07EBEBEB!", RLZE_CHAT_TAG, activator, targetName);
    }
    else
    {
        PrintToChatAll("%s \x0766CCFF%N \x07EBEBEBtriggered a \x07FFD700map switch\x07EBEBEB!", RLZE_CHAT_TAG, activator);
    }
}

public void OnBreakableDamagedPost(int victim, int attacker, int inflictor, float damage, int damagetype)
{
    if (attacker < 1 || attacker > MaxClients || !IsClientInGame(attacker) || IsFakeClient(attacker))
    {
        return;
    }

    int hp = GetEntProp(victim, Prop_Data, "m_iHealth");
    if (hp > 0)
    {
        PrintHintText(attacker, "Objective / Barricade HP: %d", hp);
    }
}

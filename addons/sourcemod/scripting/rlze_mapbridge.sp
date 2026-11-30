#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <regex>
#include <tf2_stocks>
#include <redline_ze>

public Plugin myinfo =
{
    name        = "[Redline ZE] Map Bridge, Stage Timers & Entity Glows",
    author      = RLZE_AUTHOR,
    description = "Unlocks +use buttons, roundtime_new, point_servercommand HUD timers, and Green/Yellow highlights.",
    version     = RLZE_VERSION,
    url         = ""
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

Regex  g_hTimeRegex;
Handle g_hHudTimerSync;

HudCountdown g_Timers[MAX_HUD_TIMERS];
float        g_flLastButtonAnnounce[MAX_EDICT_LIMIT];

bool IsRedlineEnabled()
{
    return LibraryExists("redline_ze") && RLZE_IsEnabled();
}

bool IsRedlineActiveRound()
{
    return IsRedlineEnabled() && RLZE_IsRoundActive();
}

public void OnPluginStart()
{
    g_cvGlowEntities    = CreateConVar("sm_rlze_entity_glows", "1", "Highlight visible buttons Green and shootable breakables Yellow.", _, true, 0.0, true, 1.0);
    g_cvAnnounceButtons = CreateConVar("sm_rlze_announce_buttons", "1", "Announce in chat when a Survivor triggers a named map button.", _, true, 0.0, true, 1.0);
    g_cvHudTimers       = CreateConVar("sm_rlze_hud_timers", "1", "Parse map 'say' countdowns into live HUD timers.", _, true, 0.0, true, 1.0);
    g_cvAllowPointServerCmd = CreateConVar("sm_rlze_allow_point_servercmd", "1", "Set sv_allow_point_servercommand to 'always' on active ZE maps, restoring 'official' otherwise.", _, true, 0.0, true, 1.0);

    AutoExecConfig(true, "redline_ze_mapbridge");

    g_hTimeRegex = new Regex("\\b(\\d+)\\s*(?:seconds?|secs?|sec|s)\\b", PCRE_CASELESS);
    g_hHudTimerSync = CreateHudSynchronizer();

    RegServerCmd("roundtime_new", ServerCmd_RoundTimeNew);
    AddCommandListener(Command_InterceptSay, "say");

    HookEvent("teamplay_round_start", Event_RoundStart, EventHookMode_PostNoCopy);
    HookEvent("teamplay_round_win", Event_RoundEnd, EventHookMode_PostNoCopy);
    HookEvent("teamplay_round_stalemate", Event_RoundEnd, EventHookMode_PostNoCopy);

    CreateTimer(1.0, Timer_TickHudCountdowns, _, TIMER_REPEAT);
    CreateTimer(0.2, Timer_SetupMapEntities, _, TIMER_FLAG_NO_MAPCHANGE);
}

void ApplyMapConvarPolicy()
{
    ConVar cvUse = FindConVar("tf_allow_player_use");
    ConVar cvServerCmd = FindConVar("sv_allow_point_servercommand");

    if (IsRedlineEnabled())
    {
        if (cvUse != null)
        {
            cvUse.SetInt(1);
        }

        if (g_cvAllowPointServerCmd.BoolValue && cvServerCmd != null)
        {
            cvServerCmd.SetString("always");
        }
    }
    else if (g_cvAllowPointServerCmd.BoolValue && cvServerCmd != null)
    {
        cvServerCmd.SetString("official");
    }
}

public void OnConfigsExecuted()
{
    ApplyMapConvarPolicy();
}

public void OnMapStart()
{
    ClearAllHudTimers();
    CreateTimer(0.1, Timer_ApplyMapConvarPolicy, _, TIMER_FLAG_NO_MAPCHANGE);
}

public Action Timer_ApplyMapConvarPolicy(Handle timer)
{
    ApplyMapConvarPolicy();
    return Plugin_Stop;
}

public void Event_RoundStart(Event event, const char[] name, bool dontBroadcast)
{
    if (!IsRedlineEnabled())
    {
        return;
    }

    ClearAllHudTimers();
    CreateTimer(0.35, Timer_SetupMapEntities, _, TIMER_FLAG_NO_MAPCHANGE);
}

public void Event_RoundEnd(Event event, const char[] name, bool dontBroadcast)
{
    ClearAllHudTimers();
}

public Action ServerCmd_RoundTimeNew(int args)
{
    if (!IsRedlineEnabled())
    {
        return Plugin_Handled;
    }

    if (args < 1)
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
    if (!IsRedlineEnabled())
    {
        return Plugin_Continue;
    }

    if (client != 0 || argc < 1)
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

    PrintToChatAll("\x07FF3B3B[Map] \x07FFD700%s", rawText);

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
            g_Timers[i].active = true;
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
    g_Timers[minIdx].active = true;
    g_Timers[minIdx].remaining = seconds;
    strcopy(g_Timers[minIdx].label, BUF_LARGE, label);
}

public Action Timer_TickHudCountdowns(Handle timer)
{
    if (!IsRedlineActiveRound())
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
        g_Timers[i].active = false;
        g_Timers[i].remaining = 0;
        g_Timers[i].label[AXIS_X] = '\0';
    }
}

public Action Timer_SetupMapEntities(Handle timer)
{
    if (!IsRedlineEnabled())
    {
        return Plugin_Stop;
    }

    for (int i = 0; i < MAX_EDICT_LIMIT; i++)
    {
        g_flLastButtonAnnounce[i] = 0.0;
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

        if (g_cvGlowEntities.BoolValue && IsBrushVisiblyRendered(ent))
        {
            SetEntityRenderColor(ent, 60, 255, 90, 255);
        }
    }
}

void SetupMapBreakables(const char[] classname)
{
    int ent = -1;
    while ((ent = FindEntityByClassname(ent, classname)) != -1)
    {
        int hp = GetEntProp(ent, Prop_Data, "m_iHealth");
        int takeDmg = GetEntProp(ent, Prop_Data, "m_takedamage");

        if (hp <= 0 || takeDmg <= 0)
        {
            continue;
        }

        SDKHook(ent, SDKHook_OnTakeDamagePost, OnBreakableDamagedPost);

        if (g_cvGlowEntities.BoolValue && IsBrushVisiblyRendered(ent))
        {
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

    if (g_cvGlowEntities.BoolValue && IsBrushVisiblyRendered(caller))
    {
        SetEntityRenderColor(caller, 255, 90, 60, 255);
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
        PrintHintText(attacker, "Barricade / Core HP: %d", hp);
    }
}

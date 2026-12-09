-- Seeker LFG: the people side. Who you've asked to join and who you've invited (and how they
-- answered), your notes on players, "Fill my group" for leaders, and the first-run message.
local ADDON, ns = ...
local L = ns.L -- translations (Locale.lua)

---------------------------------------------------------------------------
-- Requests and invites
---------------------------------------------------------------------------
-- For this session: whom you've asked to join (Request to join) or invited, and what came of it.
-- Cards show it ("Requested 2m ago", "Declined"), so you don't ask twice and can see whom you're
-- waiting on. Kept for a while, then forgotten.
local CONTACT_TTL = 20 * 60
local contacts = {} -- first-name key -> { state, time, name }

local STATES = {
    requested = { color = "|cffffd100", text = L["Requested %s ago"] },
    invited = { color = "|cffffd100", text = L["Invited %s ago"] },
    replied = { color = "|cff55ff55", text = L["Replied %s ago"] },
    declined = { color = "|cffff5555", text = L["Declined %s ago"] },
    busy = { color = "|cffff9933", text = L["Already in a group (%s ago)"] },
    joined = { color = "|cff55ff55", text = L["Joined your group %s ago"] },
}

local function Key(name) return ns.LocationKey and ns.LocationKey(name) end

local function Age(sec)
    if sec < 60 then return math.floor(sec) .. "s" end
    if sec < 3600 then return math.floor(sec / 60) .. "m" end
    return math.floor(sec / 3600) .. "h"
end

function ns.MarkContact(name, state)
    local key = Key(name)
    if not key or not STATES[state] then return end
    contacts[key] = { state = state, time = GetTime(), name = name }
    if ns.QueueRender then ns.QueueRender() end
end

-- state, seconds since, or nil.
function ns.ContactState(name)
    local c = contacts[Key(name) or ""]
    if not c then return nil end
    local age = GetTime() - c.time
    if age > CONTACT_TTL then return nil end
    return c.state, age
end

-- "Requested 2m ago", coloured, or "".
function ns.ContactText(name)
    local state, age = ns.ContactState(name)
    if not state then return "" end
    local s = STATES[state]
    return s.color .. s.text:format(Age(age)) .. "|r"
end

-- A game message with a %s in it, as a pattern that captures the %s (a name).
local function FormatToPattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "%%d+")
    return "^" .. p .. "$"
end

-- A name out of a system message, without any player link around it.
local function CleanName(name)
    name = name:gsub("|H.-|h", ""):gsub("|h", ""):gsub("[%[%]]", "")
    return name
end

do
    local SYSTEM = {
        { ERR_DECLINE_GROUP_S, "declined" },
        { ERR_ALREADY_IN_GROUP_S, "busy" },
        { ERR_JOINED_GROUP_S, "joined" },
        { ERR_RAID_MEMBER_ADDED_S, "joined" },
    }
    local patterns = {}
    for _, s in ipairs(SYSTEM) do
        local p = FormatToPattern(s[1])
        if p then patterns[#patterns + 1] = { p, s[2] } end
    end

    local wasInGroup = false
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("CHAT_MSG_SYSTEM")
    ev:RegisterEvent("CHAT_MSG_WHISPER")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(_, event, text, sender)
        if event == "CHAT_MSG_SYSTEM" then
            if ns.IsSecret(text) or type(text) ~= "string" then return end
            for _, p in ipairs(patterns) do
                local name = text:match(p[1])
                if name then
                    name = CleanName(name)
                    -- Only people you asked or invited (declines and joins of anyone else are noise).
                    if ns.ContactState(name) or p[2] == "joined" then ns.MarkContact(name, p[2]) end
                    return
                end
            end
        elseif event == "CHAT_MSG_WHISPER" then
            if ns.IsSecret(sender) or not sender then return end
            local state = ns.ContactState(sender)
            if state == "requested" or state == "invited" then ns.MarkContact(sender, "replied") end
        else
            -- You've just joined a group: the requests you sent are done with.
            local inGroup = IsInGroup()
            if inGroup and not wasInGroup and event == "GROUP_ROSTER_UPDATE" then
                for key, c in pairs(contacts) do
                    if c.state == "requested" or c.state == "replied" then contacts[key] = nil end
                end
                if ns.QueueRender then ns.QueueRender() end
            end
            wasInGroup = inGroup
        end
    end)
end

---------------------------------------------------------------------------
-- Notes on players
---------------------------------------------------------------------------
-- A line you keep about a player ("great tank"), on their cards and tooltips. Account-wide.
local NOTE_MAX = 120

function ns.GetNote(name)
    local n = ns.db.notes[Key(name) or ""]
    return n and n.text
end

function ns.SetNote(name, text)
    local key = Key(name)
    if not key then return end
    text = text and strtrim(text) or ""
    if text == "" then
        ns.db.notes[key] = nil
    else
        ns.db.notes[key] = { text = text:sub(1, NOTE_MAX), name = name, time = time() }
    end
    if ns.QueueRender then ns.QueueRender() end
end

-- The note marker for a card: a small note icon.
function ns.NoteIcon(size)
    size = size or 12
    return ("|TInterface\\Buttons\\UI-GuildButton-PublicNote-Up:%d:%d|t"):format(size, size)
end

StaticPopupDialogs.SEEKERLFG_NOTE = {
    text = L["Your note on %s (empty removes it):"],
    button1 = ACCEPT or OKAY or "OK",
    button2 = CANCEL or "Cancel",
    hasEditBox = 1,
    maxLetters = NOTE_MAX,
    editBoxWidth = 260,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    OnShow = function(self, data)
        local eb = self.editBox or self.EditBox
        if eb then
            eb:SetText(ns.GetNote(data) or "")
            eb:HighlightText()
            eb:SetFocus()
        end
    end,
    OnAccept = function(self, data)
        local eb = self.editBox or self.EditBox
        if eb then ns.SetNote(data, eb:GetText()) end
    end,
    EditBoxOnEnterPressed = function(self)
        local popup = self:GetParent()
        ns.SetNote(popup.data, self:GetText())
        popup:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

function ns.EditNote(name)
    if not name or not StaticPopup_Show then return end
    local short = ns.ShortName and ns.ShortName(name) or name
    StaticPopup_Show("SEEKERLFG_NOTE", short, nil, name)
end

---------------------------------------------------------------------------
-- Fill my group
---------------------------------------------------------------------------
function ns.ListedForRaid()
    local listing = ns.HasListing() and ns.GetListing()
    for _, id in ipairs(listing and listing.activityIDs or {}) do
        if ns.IsRaidActivity(id) then return true end
    end
    return false
end

-- For leaders: show the players who play a role your group is missing, with full XP for it, in
-- your listing's activities when you're listed. A dungeon party wants one tank, one healer and
-- three DPS, a raid more of each; roles come from the group's assigned roles (a Role check sets them).
function ns.FillMyGroup()
    local blocker = ns.InviteBlocker and ns.InviteBlocker()
    if blocker then ns.Print(blocker) return end
    local inRaid = IsInRaid and IsInRaid()
    local _, open = ns.OpenSeats()
    if open <= 0 then
        ns.Print(inRaid and L["Your raid is full."] or L["Your party is full."])
        return
    end
    local forRaid = ns.ListedForRaid()
    local need, unassigned = ns.MyGroupNeeds()
    need = need or { tank = true, healer = true, dps = true } -- alone: anyone
    if not (need.tank or need.healer or need.dps) then need.dps = true end

    local F = ns.db.filters
    for k in pairs(F.playerRoles) do F.playerRoles[k] = need[k] and true or false end
    F.xpMode = forRaid and "off" or "strict"
    F.includeSelf = true
    wipe(F.classes)
    if ns.HasListing() then ns.db.searchSelf = true end
    if ns.RefreshFilterPanel then ns.RefreshFilterPanel() end
    if ns.Show then ns.Show("browse") end
    if ns.ShowTab then ns.ShowTab("browse") end
    if ns.RefreshDropdowns then ns.RefreshDropdowns() end
    if ns.RequestSearch then ns.RequestSearch() end

    local wanted = {}
    if need.tank then wanted[#wanted + 1] = TANK or L["Tank"] end
    if need.healer then wanted[#wanted + 1] = HEALER or L["Healer"] end
    if need.dps then wanted[#wanted + 1] = DAMAGER or L["DPS"] end
    ns.Print((forRaid and L["Showing players who can play %s. Click in the window to search."]
        or L["Showing players who can play %s, with full XP for your group. Click in the window to search."]):format(table.concat(wanted, " / ")))
    if not inRaid and #ns.MyGroupUnits() >= 5 then
        ns.Print(L["Convert your party to a raid to invite more than five."])
    end
    if unassigned and IsInGroup() then
        ns.Print(L["Not everyone has a role: a Role check (List yourself page) makes this more accurate."])
    end
end

-- Invite to fill: the players at the top of the Players list (as filtered and sorted) who'd fill
-- your party's open seats, scarce roles first, with full XP and not already asked. For a leader
-- (or assistant) of a group, or someone listed alone. Five at most at a time, and no more than a
-- party holds until it's a raid. A list of { e = entry, role = key }.
local DONE_STATES = { invited = true, declined = true, busy = true, joined = true }
function ns.FillPicks(players)
    if not players or ns.InviteBlocker() then return {} end
    if IsInGroup() then
        if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return {} end
    elseif not ns.HasListing() then
        return {}
    end
    local seats, open = ns.OpenSeats()
    open = math.min(open, 5)
    if not (IsInRaid and IsInRaid()) then open = math.min(open, 5 - #ns.MyGroupUnits()) end
    if open <= 0 then return {} end
    local forRaid = ns.ListedForRaid()
    local picks, used = {}, {}
    for _, role in ipairs({ "tank", "healer", "dps" }) do
        for _, e in ipairs(players) do
            if open <= 0 or seats[role] <= 0 then break end
            if not used[e] and ns.CanInvite(e) and (forRaid or e.xpStatus == "safe") and not e.isDelisted and not e.outsidePick
                and e.roles and e.roles[role] and not DONE_STATES[ns.ContactState(e.leaderName) or ""] then
                used[e] = true
                picks[#picks + 1] = { e = e, role = role }
                seats[role], open = seats[role] - 1, open - 1
            end
        end
    end
    return picks
end

local ROLE_WORD = { tank = TANK or L["Tank"], healer = HEALER or L["Healer"], dps = DAMAGER or L["DPS"] }

-- "Bob (Healer, 34)"
function ns.FillPickText(p)
    local e = p.e
    local name = ns.ShortName and ns.ShortName(e.leaderName) or e.leaderName or "?"
    local level = e.leader and e.leader.level or e.maxLevel
    return ("%s (%s, %s)"):format(name, ROLE_WORD[p.role], level and tostring(level) or "?")
end

StaticPopupDialogs.SEEKERLFG_FILL = {
    text = "%s",
    button1 = INVITE or "Invite",
    button2 = CANCEL or "Cancel",
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    OnAccept = function(self, data)
        data = data or self.data
        for _, p in ipairs(data or {}) do ns.InviteListed(p.e) end
    end,
}

-- Ask first (it's several invites at once), then invite them all, each with your invite message.
function ns.ConfirmFill(picks)
    if not picks or #picks == 0 then return end
    local lines = {}
    for _, p in ipairs(picks) do lines[#lines + 1] = ns.FillPickText(p) end
    local text = L["Invite these players to fill your group?"] .. "\n\n" .. table.concat(lines, "\n")
    if StaticPopup_Show then
        local dlg = StaticPopup_Show("SEEKERLFG_FILL", text, nil, picks)
        if dlg then dlg.data = picks end
    end
end

---------------------------------------------------------------------------
-- Party ready: who's where, once your party fills
---------------------------------------------------------------------------
-- When your party reaches five for a dungeon (your listing's, or the one you listed for in the last
-- 45 minutes), a small window lists everyone with where they are and how far from the entrance,
-- with a button to tell the party where to meet. Closes itself once you're inside.
local READY_RECENT = 45 * 60
local readyFrame, readyActs

local function PartyActivities()
    local entry = ns.HasListing() and ns.GetListing()
    if entry and entry.activityIDs and entry.activityIDs[1] then return entry.activityIDs end
    local last = SeekerLFGCharDB and SeekerLFGCharDB.lastListing
    if last and last.activityIDs and last.activityIDs[1] and time() - (last.time or 0) < READY_RECENT then
        return last.activityIDs
    end
end

local function WhereFor(zone, acts)
    if not zone or zone == "" then return "|cff808080" .. L["unknown"] .. "|r" end
    local status = ns.ZoneStatus(zone, acts)
    if status == "in" then return "|cff55ff55" .. L["inside"] .. "|r" end
    if status == "far" then return ("|cffff5555%s (%s)|r"):format(zone, ns.GetZoneContinent(zone) or "?") end
    local hops = ns.db.zoneHops ~= false and ns.ZoneHops(zone, acts)
    if hops and ns.UI.HopsText then return ns.UI.HopsText(zone, hops) end
    return "|cffd0d0d0" .. zone .. "|r"
end

local function MeetText()
    local acts = readyActs or {}
    local name = acts[1] and ns.GetActivityName(acts[1])
    if not name then return nil end
    local zone = #acts == 1 and ns.EntranceZoneName and ns.EntranceZoneName(acts[1])
    if zone then return (L["Party's full! Meet at the %s entrance in %s."]):format(name, zone) end
    return (L["Party's full! Meet at %s."]):format(name)
end

local function RefreshReady()
    if not (readyFrame and readyFrame:IsShown()) then return end
    if not IsInGroup() then readyFrame:Hide() return end
    local acts = readyActs or {}
    -- Inside the dungeon yourself: done.
    local myZone = GetRealZoneText and GetRealZoneText()
    if myZone and ns.ZoneStatus(myZone, acts) == "in" then readyFrame:Hide() return end
    local mine = ns.BuildMyGroupEntry()
    local members = mine and mine.members or {}
    local U = ns.UI
    for i, row in ipairs(readyFrame.rows) do
        local p = members[i]
        if p then
            local r, g, b = U.ClassColor(p.classFilename)
            row.name:SetText(U.ShortName(p.name) or p.name or "?")
            row.name:SetTextColor(r, g, b)
            row.level:SetText(p.level and p.level > 0 and tostring(p.level) or "?")
            row.where:SetText(WhereFor(p.areaName, acts))
            row.who = p.name
            row.whisper:SetShown(p.name ~= nil and p.name ~= ns.UnitFullName("player"))
            row:Show()
        else
            row:Hide()
        end
    end
    local first = acts[1] and ns.GetActivityName(acts[1]) or "?"
    readyFrame.heading:SetText((L["Party full: %s"]):format(first .. (#acts > 1 and (L[" +%d more"]):format(#acts - 1) or "")))
end

local function BuildReady()
    local U = ns.UI
    local W, H = 400, 236
    local f = U.TryCreate("Frame", "SeekerLFGReadyFrame", UIParent, "ButtonFrameTemplate")
    if f then
        if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
        if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
        f.onCloseCallback = function() f:Hide() return false end
        if f.SetTitle then f:SetTitle(L["Party ready"]) elseif f.TitleText then f.TitleText:SetText(L["Party ready"]) end
        if f.Inset then
            f.Inset:ClearAllPoints()
            f.Inset:SetPoint("TOPLEFT", 4, -48)
            f.Inset:SetPoint("BOTTOMRIGHT", -6, 36)
        end
    else
        f = CreateFrame("Frame", "SeekerLFGReadyFrame", UIParent, "BackdropTemplate")
        f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
            insets = { left = 6, right = 6, top = 6, bottom = 6 } })
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
    end
    f:SetSize(W, H)
    f:SetPoint("TOP", 0, -140)
    tinsert(UISpecialFrames, "SeekerLFGReadyFrame") -- Escape closes it
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    f.heading = U.Text(f, "GameFontNormal")
    f.heading:SetPoint("TOPLEFT", 16, -30)
    f.heading:SetPoint("RIGHT", -16, 0)
    f.heading:SetJustifyH("LEFT")
    f.heading:SetWordWrap(false)

    f.rows = {}
    for i = 1, 5 do
        local row = CreateFrame("Frame", nil, f)
        row:SetHeight(26)
        row:SetPoint("TOPLEFT", 14, -54 - (i - 1) * 27)
        row:SetPoint("RIGHT", -14, 0)
        row.name = U.Text(row, "GameFontHighlight")
        row.name:SetPoint("LEFT", 6, 0)
        row.name:SetWidth(110)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.level = U.Text(row, "GameFontHighlightSmall")
        row.level:SetPoint("LEFT", row.name, "RIGHT", 4, 0)
        row.level:SetWidth(24)
        row.whisper = U.IconButton(row, "Interface\\GossipFrame\\GossipGossipIcon", 16, L["Whisper"], function()
            if row.who then ns.Whisper(row.who) end
        end)
        row.whisper:SetPoint("RIGHT", -4, 0)
        row.where = U.Text(row, "GameFontHighlightSmall")
        row.where:SetPoint("LEFT", row.level, "RIGHT", 8, 0)
        row.where:SetPoint("RIGHT", row.whisper, "LEFT", -8, 0)
        row.where:SetJustifyH("LEFT")
        row.where:SetWordWrap(false)
        f.rows[i] = row
    end

    local meet = U.RedButton(f, L["Tell the party where to meet"], 210, 22)
    meet:SetPoint("BOTTOMLEFT", 12, 8)
    meet:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        local text = MeetText()
        if text and SendChatMessage then pcall(SendChatMessage, text, IsInRaid and IsInRaid() and "RAID" or "PARTY") end
    end)
    meet:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Tell the party where to meet"], 1, 1, 1)
        GameTooltip:AddLine(MeetText() or "", 0.67, 0.67, 1, true)
        GameTooltip:Show()
    end)
    meet:SetScript("OnLeave", GameTooltip_Hide)
    local close = U.RedButton(f, CLOSE or L["Close"], 90, 22)
    close:SetPoint("BOTTOMRIGHT", -12, 8)
    close:SetScript("OnClick", function() f:Hide() end)
    U.Tooltip(close, CLOSE or L["Close"], L["/seeker ready opens this window any time. To have it open by itself when your party fills: Options > AddOns > Seeker LFG > Show who's where when my party fills."])

    local elapsed = 0
    f:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 3 then elapsed = 0 RefreshReady() end
    end)
    readyFrame = f
end

function ns.ShowReady(acts)
    acts = acts or PartyActivities()
    if not acts then
        ns.Print(L["Your party isn't for a dungeon Seeker knows: list it first."])
        return
    end
    if not ns.UI then return end
    if not readyFrame then BuildReady() end
    readyActs = acts
    readyFrame:Show()
    readyFrame:Raise()
    RefreshReady()
end

do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    local lastSize, primed = 0, false
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_ENTERING_WORLD" then
            -- Not on logging in (or reloading) with a full party: only when it fills.
            lastSize = IsInGroup() and GetNumGroupMembers() or 0
            C_Timer.After(5, function() primed = true end)
            pcall(RefreshReady)
            return
        end
        pcall(RefreshReady)
        if event ~= "GROUP_ROSTER_UPDATE" then return end
        local inParty = IsInGroup() and not (IsInRaid and IsInRaid())
        local n = inParty and GetNumGroupMembers() or 0
        local was = lastSize
        lastSize = n
        if primed and n == 5 and was < 5 and ns.db and ns.db.readyCheck == true then
            local acts = PartyActivities()
            -- Five is full only for a five-player activity (not a raid still forming).
            for _, id in ipairs(acts or {}) do
                local a = ns.GetActivity(id)
                if a and (a.maxNumPlayers or 5) > 5 then acts = nil break end
            end
            local zone = GetRealZoneText and GetRealZoneText()
            if acts and ns.ZoneStatus(zone, acts) ~= "in" then
                -- A moment for the newest member's zone to come in.
                C_Timer.After(1.5, function() pcall(ns.ShowReady, acts) end)
            end
        end
    end)
end

---------------------------------------------------------------------------
-- First run
---------------------------------------------------------------------------
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function()
        C_Timer.After(6, function()
            if not ns.db or ns.db.welcomed then return end
            ns.db.welcomed = true
            ns.Print(L["Thanks for installing! Type |cffffd100/seeker|r or click the minimap eye to open it."])
            ns.Print(L["To use it instead of the game's Looking for Group window, turn on |cffffd100Replace the game's window|r in the cog menu. |cffffd100/seeker help|r lists every command."])
        end)
    end)
end

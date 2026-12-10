-- Seeker: two-pane LFG window. Built from the game's own templates and atlases so it
-- wears Forever's bronze skin (as OneCast does): a filter panel on top, then groups and
-- players side by side as two-line cards with party slots, level and actions.
local ADDON, ns = ...
local L = ns.L -- translations (Locale.lua)

local floor, max, min = math.floor, math.max, math.min
local WHITE = "Interface\\Buttons\\WHITE8X8"

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
-- The game's group finder is 458 x 535. Seeker keeps its height and is only as wide as
-- two panes side by side need.
local FRAME_W, FRAME_H = 920, 535
local TOPBAR_Y = -30
local FILTER_TOP, FILTER_H = 62, 106       -- the filter panel, when it's open
local LISTS_TOP_OPEN = FILTER_TOP + FILTER_H + 4
local LISTS_TOP_CLOSED = FILTER_TOP
local SUMMARY_H = 20                       -- the filters-on line, while the panel is folded away
local LISTS_BOTTOM = 26
local EDGE, GAP = 5, 8
local HEADER_H, ROW_H = 36, 56   -- the game's category bar, and three-line search entries
-- Compact cards: two lines (the extras join line 2), the buttons still clearing the party seats.
local ROW_H_COMPACT = 44
local function RowHeight() return ns.db and ns.db.compactCards and ROW_H_COMPACT or ROW_H end
local SCROLL_W = 6
local SLOT = 22
-- A card's buttons: short and low, beside line 3 (the card's 56px: name to 23, line 2 to 37).
local ACTION_H, ACTION_Y = 16, 3
local MIN_SCALE, MAX_SCALE, SCALE_STEP = 0.5, 2, 0.05


local XP_COLORS = {
    safe    = { 0.35, 1.00, 0.35 },
    partial = { 1.00, 0.82, 0.20 },
    none    = { 1.00, 0.30, 0.30 },
    unknown = { 0.60, 0.60, 0.60 },
}
local XP_LABELS = { safe = L["Full XP"], partial = L["Partial XP"], none = L["No XP"], unknown = L["Unknown"] }

-- XP as a symbol as well as a colour (an option, for players who can't tell green from red): the
-- game's ready-check marks, a tick, a question mark and a cross.
local XP_MARKS = {
    safe = "Interface\\RaidFrame\\ReadyCheck-Ready",
    partial = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    none = "Interface\\RaidFrame\\ReadyCheck-NotReady",
}
local function XPMark(status, size)
    local tex = ns.db and ns.db.xpMarks and XP_MARKS[status or "unknown"]
    if not tex then return "" end
    return ("|T%s:%d:%d|t"):format(tex, size or 14, size or 14)
end

-- Greyed-out cards (delisted, or outside your picked activities): grey text, grey icons, as the
-- game greys them, rather than fading the whole card (which made them hard to read). Their
-- "Delisted" corner stays red.
local function StripColors(text)
    return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function ResetFontColor(fs)
    local obj = fs and fs:GetFontObject()
    if obj and obj.GetTextColor then fs:SetTextColor(obj:GetTextColor()) end
end

local function ApplyDim(row, item)
    local dim = item.isDelisted or item.outsidePick or item.lockedOut
    if row.icon then row.icon:SetDesaturated(dim and true or false) end
    for _, fs in ipairs({ row.sub, row.line3, row.raid }) do
        if fs then
            if dim then
                fs:SetText(StripColors(fs:GetText()))
                fs:SetTextColor(0.45, 0.45, 0.45)
            else
                ResetFontColor(fs)
            end
        end
    end
    if not dim then return end
    row.name:SetTextColor(0.45, 0.45, 0.45)
    row.level:SetTextColor(0.45, 0.45, 0.45)
    for _, s in ipairs(row.slots or row.roleSlots or {}) do
        if s:IsShown() then s.icon:SetDesaturated(true) end
        if s.glow then s.glow:Hide() s.mine:Hide() end
    end
end

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local ROLE_KEYS = { "tank", "healer", "dps" }
local ROLE_NAMES = { tank = L["Tank"], healer = L["Healer"], dps = L["DPS"] }
-- The game's own role icons, in order of preference: the Group Finder's role icons, then the
-- classic LFG role sheet (UI-LFG-ICON-ROLES), then the tiny ones.
local ROLE_LARGE = {
    tank = "groupfinder-icon-role-large-tank",
    healer = "groupfinder-icon-role-large-heal",
    dps = "groupfinder-icon-role-large-dps",
}
local ROLE_TINY = { tank = "roleicon-tiny-tank", healer = "roleicon-tiny-healer", dps = "roleicon-tiny-dps" }
local ROLE_SHEET = "Interface\\LFGFrame\\UI-LFG-ICON-ROLES"
local ROLE_GAME = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }
local ROLE_FROM_ASSIGNED = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }

---------------------------------------------------------------------------
-- Basics
---------------------------------------------------------------------------
local function TryCreate(frameType, name, parent, template)
    local ok, f = pcall(CreateFrame, frameType, name, parent, template)
    if ok then return f end
end

-- Whether the game has this atlas. Asked for every card on every redraw, and the answer never
-- changes, so each is looked up once.
local atlasKnown = {}
local function HasAtlas(atlas)
    if not atlas then return false end
    local known = atlasKnown[atlas]
    if known == nil then
        known = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil or false
        atlasKnown[atlas] = known
    end
    return known
end

-- The game's own font objects at their own sizes, as its group finder uses them (so text also
-- follows the game's text size setting where the game's does). Ctrl + mouse wheel scales the
-- whole window to make everything bigger.
local function Font(fs, object)
    fs:SetFontObject(_G[object] or GameFontNormal)
end

local function Text(parent, object, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", object)
    Font(fs, object)
    return fs
end

local function ClassColor(classFile)
    local c
    if C_ClassColor and C_ClassColor.GetClassColor and classFile then c = C_ClassColor.GetClassColor(classFile) end
    c = c or (RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile])
    if c then return c.r, c.g, c.b end
    return 0.85, 0.85, 0.85
end

local function Hex(r, g, b)
    return ("|cff%02x%02x%02x"):format(floor(r * 255), floor(g * 255), floor(b * 255))
end

local function FormatAge(sec)
    sec = sec or 0
    if sec < 60 then return floor(sec) .. "s" end
    if sec < 3600 then return floor(sec / 60) .. "m" end
    return floor(sec / 3600) .. "h"
end

-- Character names without the realm when it's yours, as the game shows them.
local function ShortName(name)
    if not name then return nil end
    if Ambiguate then
        local ok, short = pcall(Ambiguate, name, "short")
        if ok and short then return short end
    end
    return name
end
ns.ShortName = ShortName

local function RoleAtlas(key)
    if HasAtlas(ROLE_LARGE[key]) then return ROLE_LARGE[key] end
end

local function RoleSheetCoords(key)
    if GetTexCoordsForRole then
        local ok, l, r, t, b = pcall(GetTexCoordsForRole, ROLE_GAME[key])
        if ok and l then return l, r, t, b end
    end
end

-- Puts a role's native icon on a texture. Returns false if the game has none.
local function ApplyRole(tex, key)
    tex:SetTexCoord(0, 1, 0, 1)
    local atlas = RoleAtlas(key)
    if atlas then tex:SetAtlas(atlas) return true end
    local l, r, t, b = RoleSheetCoords(key)
    if l then
        tex:SetTexture(ROLE_SHEET)
        tex:SetTexCoord(l, r, t, b)
        return true
    end
    if HasAtlas(ROLE_TINY[key]) then tex:SetAtlas(ROLE_TINY[key]) return true end
    return false
end

-- Inline role icon for tooltips.
local function RoleMarkup(key, size)
    size = size or 16
    local atlas = RoleAtlas(key)
    if atlas then return ("|A:%s:%d:%d|a"):format(atlas, size, size) end
    local l, r, t, b = RoleSheetCoords(key)
    if l then
        return ("|T%s:%d:%d:0:0:256:256:%d:%d:%d:%d|t"):format(ROLE_SHEET, size, size,
            floor(l * 256), floor(r * 256), floor(t * 256), floor(b * 256))
    end
    if HasAtlas(ROLE_TINY[key]) then return ("|A:%s:%d:%d|a"):format(ROLE_TINY[key], size, size) end
    return ({ tank = "|cff5599ffT|r", healer = "|cff55ff55H|r", dps = "|cffff5555D|r" })[key]
end

local function SetClassIcon(tex, classFile)
    local atlas = "classicon-" .. classFile:lower()
    if HasAtlas(atlas) then
        tex:SetAtlas(atlas)
    elseif CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile] then
        tex:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        tex:SetTexCoord(unpack(CLASS_ICON_TCOORDS[classFile]))
    else
        tex:SetColorTexture(ClassColor(classFile))
    end
end

local function ClassName(classFile)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile]) or classFile:sub(1, 1) .. classFile:sub(2):lower()
end

local function Tooltip(widget, title, body)
    widget:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, 1, 1, 1)
        if body then GameTooltip:AddLine(body, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", GameTooltip_Hide)
end

---------------------------------------------------------------------------
-- Native pieces
---------------------------------------------------------------------------
local function SetTitle(f, text)
    if f.SetTitle then
        f:SetTitle(text)
    elseif f.TitleContainer and f.TitleContainer.TitleText then
        f.TitleContainer.TitleText:SetText(text)
    elseif f.TitleText then
        f.TitleText:SetText(text)
    end
end

local function CreateShell(name, titleText, portraitPath)
    local f = TryCreate("Frame", name, UIParent, "ButtonFrameTemplate")
    if f then
        f.onCloseCallback = function() f:Hide() return false end -- no panel manager: works in combat
        SetTitle(f, titleText)
        local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
        if portrait then
            portrait:SetTexture(portraitPath)
            portrait:SetTexCoord(0, 1, 0, 1)
        end
        if f.Inset then f.Inset:Hide() end -- we place our own insets
        return f
    end
    f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
        insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    local title = Text(f, "GameFontNormal")
    title:SetPoint("TOP", 0, -12)
    title:SetText(titleText)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    return f
end

local function Inset(parent)
    local i = TryCreate("Frame", nil, parent, "InsetFrameTemplate")
    if not i then
        i = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        i:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        i:SetBackdropColor(0, 0, 0, 0.4)
        i:SetBackdropBorderColor(0.4, 0.35, 0.25, 1)
    end
    return i
end

-- The group finder's own category bar ("Groups", "Solo players"): common-button-list-collapseExpand,
-- inset as its LFGBrowseSearchEntryGroupingTemplate insets it. Text sits 4px low, as there.
local function HeaderBar(parent)
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(HEADER_H)
    local bg = h:CreateTexture(nil, "BACKGROUND")
    if HasAtlas("common-button-list-collapseExpand") then
        bg:SetAtlas("common-button-list-collapseExpand")
        bg:SetPoint("TOPLEFT", 3, -8)
        bg:SetPoint("BOTTOMRIGHT", -3, 0)
    else
        bg:SetAllPoints()
        bg:SetColorTexture(0.12, 0.1, 0.08, 0.9)
    end
    h.bg = bg
    return h
end

local function RedButton(parent, text, w, h, small)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h or 22)
    if small then
        -- The game's small button text, for buttons inside list rows.
        b:SetNormalFontObject(GameFontNormalSmall)
        b:SetHighlightFontObject(GameFontHighlightSmall)
        b:SetDisabledFontObject(GameFontDisableSmall)
    end
    b:SetText(text)
    return b
end

-- Every checkbox and number box, with what it shows, so ns.RefreshFilterPanel can redraw them all
-- when settings change from elsewhere (a filter setup, Fill my group).
local boundControls = {}

local function Check(parent, label, getter, setter, tipTitle, tipBody)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    boundControls[#boundControls + 1] = { kind = "check", widget = c, get = getter }
    c:SetSize(24, 24)
    local fs = c.Text or c.text
    if not fs then
        fs = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("LEFT", c, "RIGHT", 0, 1)
    end
    Font(fs, "GameFontHighlight")
    fs:SetText(label)
    c:SetHitRectInsets(0, -fs:GetStringWidth() - 4, 0, 0)
    c:SetChecked(getter())
    c:SetScript("OnClick", function(self)
        PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        setter(self:GetChecked() and true or false)
    end)
    if tipTitle then Tooltip(c, tipTitle, tipBody) end
    return c
end

local function NumberBox(parent, getter, setter)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(34, 24)
    Font(eb, "ChatFontNormal")
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(2)
    eb:SetJustifyH("CENTER")
    boundControls[#boundControls + 1] = { kind = "number", widget = eb, get = getter }
    local v = getter()
    eb:SetText(v and tostring(v) or "")
    eb:SetScript("OnTextChanged", function(self, user)
        if user then setter(tonumber(self:GetText())) end
    end)
    eb:SetScript("OnEnterPressed", eb.ClearFocus)
    eb:SetScript("OnEscapePressed", eb.ClearFocus)
    return eb
end

local function Dropdown(parent, width, build, getText)
    local dd = TryCreate("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if dd and dd.SetupMenu then
        dd:SetWidth(width)
        dd:SetupMenu(function(_, root) build(root) end)
        dd.Refresh = function(self) self:GenerateMenu() end
        return dd
    end
    local b = RedButton(parent, getText(), width)
    b:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root) build(root) end)
        end
    end)
    b.Refresh = function(self) self:SetText(getText()) end
    return b
end

-- A search box for a long dropdown menu: while the menu's open it takes the place of the dropdown's
-- text, and typing rebuilds the open menu (dd.search is what's typed, in lower case). canSearch says
-- whether there's anything to search.
local function MenuSearch(dd, name, canSearch)
    dd.search = ""
    if not (dd.RegisterCallback and dd.GenerateMenu and dd.IsMenuOpen) then return end
    local box = TryCreate("EditBox", name, dd, "SearchBoxTemplate")
    if not box then return end
    box:SetPoint("LEFT", 10, 0)
    box:SetPoint("RIGHT", -28, 0) -- the arrow stays clickable, to close the menu
    box:SetHeight(20)
    box:SetAutoFocus(false)
    -- Above the menu, on a solid background: a menu too tall for the room below (or above) the
    -- dropdown is moved over it by the game.
    box:SetFrameStrata("TOOLTIP")
    local bg = box:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetPoint("TOPLEFT", -7, 2)
    bg:SetPoint("BOTTOMRIGHT", 2, -2)
    bg:SetColorTexture(0.06, 0.05, 0.04, 1)
    box:Hide()
    -- Clicks here don't close the menu (the game closes it on a click anywhere it doesn't know).
    local function Keep(_, _, event) return event == "GLOBAL_MOUSE_DOWN" end
    box.HandlesGlobalMouseEvent = Keep
    if box.clearButton then box.clearButton.HandlesGlobalMouseEvent = Keep end
    box:HookScript("OnTextChanged", function(self)
        local t = strtrim(self:GetText() or ""):lower()
        if t == dd.search then return end
        dd.search = t
        if dd:IsMenuOpen() then dd:GenerateMenu() end
    end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    dd:RegisterCallback("OnMenuOpen", function()
        if not canSearch() then return end
        if dd.Text then dd.Text:SetAlpha(0) end
        box:Show()
    end, box)
    dd:RegisterCallback("OnMenuClose", function()
        dd.search = ""
        box:SetText("")
        box:ClearFocus()
        box:Hide()
        if dd.Text then dd.Text:SetAlpha(1) end
    end, box)
end

local function Radio(root, text, isSelected, onSelect)
    root:CreateRadio(text, isSelected, function()
        onSelect()
        return MenuResponse and MenuResponse.Close
    end)
end

---------------------------------------------------------------------------
-- Seeker's own pieces
---------------------------------------------------------------------------
local toggles = {}
local function UpdateToggles()
    for _, t in ipairs(toggles) do t:UpdateLook() end
end

-- A chip that's on or off: dark with a bronze edge when off, gold-lit when on.
local function Chip(parent, w, h, label, atlas, isOn, onClick, tipTitle, tipBody)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    -- Hover is a faint lift; only "on" is lit gold, so hovering never looks like switching on.
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", -3, 3)
    hl:SetColorTexture(1, 1, 1, 0.07)

    if atlas then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(h - 10, h - 10)
        if label then
            b.icon:SetPoint("LEFT", 8, 0)
        else
            b.icon:SetPoint("CENTER")
        end
        if type(atlas) == "function" then atlas(b.icon) elseif HasAtlas(atlas) then b.icon:SetAtlas(atlas) end
    end
    if label then
        b.text = Text(b, "GameFontHighlight")
        if b.icon then
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        else
            b.text:SetPoint("CENTER")
        end
        b.text:SetText(label)
    end

    function b:UpdateLook()
        local on = isOn()
        if on then
            self:SetBackdropColor(0.42, 0.28, 0.04, 0.9)
            self:SetBackdropBorderColor(1, 0.82, 0, 1)
            if self.text then self.text:SetTextColor(1, 1, 1) end
            if self.icon then self.icon:SetDesaturated(false); self.icon:SetAlpha(1) end
        else
            self:SetBackdropColor(0.03, 0.03, 0.03, 0.75)
            self:SetBackdropBorderColor(0.5, 0.42, 0.3, 1)
            if self.text then self.text:SetTextColor(0.72, 0.72, 0.72) end
            if self.icon then self.icon:SetDesaturated(not label); self.icon:SetAlpha(label and 1 or 0.55) end
        end
    end
    b:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        onClick()
        UpdateToggles()
        ns.Render()
    end)
    if tipTitle then Tooltip(b, tipTitle, tipBody) end
    toggles[#toggles + 1] = b
    b:UpdateLook()
    return b
end

-- A party slot: the game's own role icon, or its empty-seat icon.
local function Slot(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(SLOT, SLOT)
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetAllPoints()
    return s
end

local function SetSlot(s, role, empty)
    s:Show()
    if s.glow then s.glow:Hide() s.mine:Hide() end
    s.icon:SetVertexColor(1, 1, 1, 1)
    s.icon:SetDesaturated(false)
    s.icon:SetTexCoord(0, 1, 0, 1)
    if role and ApplyRole(s.icon, role) then return end
    -- An open seat, or a member whose role we weren't told (shown dimmed, not as open).
    if HasAtlas("groupfinder-icon-emptyslot") then
        s.icon:SetAtlas("groupfinder-icon-emptyslot")
    else
        s.icon:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        s.icon:SetVertexColor(0.2, 0.2, 0.2, 0.8)
    end
    if not empty then
        s.icon:SetVertexColor(0.8, 0.8, 0.8, 1)
    end
end

-- A party slot showing a member's class, for listings the game shows by class (ClassEnumerate).
local function SetClassSlot(s, classFile)
    s:Show()
    if s.glow then s.glow:Hide() s.mine:Hide() end
    s.icon:SetVertexColor(1, 1, 1, 1)
    s.icon:SetDesaturated(false)
    s.icon:SetTexCoord(0, 1, 0, 1)
    local atlas = "groupfinder-icon-class-" .. classFile:lower()
    if HasAtlas(atlas) then s.icon:SetAtlas(atlas) else SetClassIcon(s.icon, classFile) end
end

-- An open seat you could take: still the game's empty seat (so it never reads as someone
-- already in it), with a small icon of your role inside and a soft round green glow.
local function MarkSeat(s, role)
    SetSlot(s, nil, true)
    if not s.glow then
        s.glow = s:CreateTexture(nil, "BACKGROUND")
        s.glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        s.glow:SetBlendMode("ADD")
        s.glow:SetPoint("CENTER")
        s.glow:SetSize(SLOT * 1.6, SLOT * 1.6)
        s.glow:SetVertexColor(0.3, 1, 0.3, 1)
        s.mine = s:CreateTexture(nil, "OVERLAY")
        s.mine:SetPoint("CENTER")
        s.mine:SetSize(math.floor(SLOT * 0.78), math.floor(SLOT * 0.78))
    end
    -- The open seat's ring in green, your role clear inside it.
    s.icon:SetVertexColor(0.45, 1, 0.45, 1)
    s.mine:SetDesaturated(false)
    s.mine:SetAlpha(1)
    if ApplyRole(s.mine, role) then s.mine:Show() else s.mine:Hide() end
    s.glow:Show()
end

-- A small icon button (whisper bubble).
local function IconButton(parent, texture, size, tip, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b:SetNormalTexture(texture)
    b:SetHighlightTexture(texture, "ADD")
    b:GetHighlightTexture():SetAlpha(0.5)
    b:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        onClick(self)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tip, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

-- A search asked for from a menu. The game can block a search made from inside a menu, so a
-- pick only marks one as waiting (Search Again lights up), and the next click in the window, or
-- Search Again itself, runs it.
function ns.RequestSearch()
    ns.pendingSearch = true
    local win = _G.SeekerLFGFrame
    if win and win.searchBtn then win.searchBtn:LockHighlight() end
    if ns.Render then ns.Render() end
end

function ns.ClearPendingSearch()
    ns.pendingSearch = false
    local win = _G.SeekerLFGFrame
    if win and win.searchBtn then win.searchBtn:UnlockHighlight() end
end

-- From a click or key press: run the waiting search, if there is one. True if it ran.
function ns.RunPendingSearch()
    if not ns.pendingSearch then return false end
    local okM, menuOpen = pcall(function() return Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu() end)
    if okM and menuOpen then return false end
    ns.ClearPendingSearch()
    if ns.DoSearch() then ns.Render() end
    return true
end

-- Keep results fresh: once they're 30 seconds old (and the last search was 30 seconds ago, so a
-- throttled one isn't retried on every input), the next click, scroll or key press with the Browse
-- page open searches again. True if it did. An option (Cog > Keep results fresh), on by default.
local REFRESH_AFTER = 30
function ns.AutoRefresh()
    if not (ns.db and ns.db.autoRefresh) or ns.searching or ns.pendingSearch then return false end
    local win = _G.SeekerLFGFrame
    if not (win and win:IsShown() and win.pages and win.pages.browse:IsShown()) then return false end
    if not (ns.db.categoryID or ns.db.searchSelf) then return false end
    local now = GetTime()
    if ns.lastResults and now - ns.lastResults < REFRESH_AFTER then return false end
    if ns.searchStarted and now - ns.searchStarted < REFRESH_AFTER then return false end
    local okM, menuOpen = pcall(function() return Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu() end)
    if okM and menuOpen then return false end
    if ns.DoSearch() then ns.Render() return true end
    return false
end

-- One input (a click, scroll or key press while the window is open) does one of the things the
-- game only allows on input: the search you asked for, else a search to keep results fresh,
-- else the next member lookup.
function ns.OnInput(fromKey)
    if ns.RunPendingSearch and ns.RunPendingSearch() then return end
    if ns.AutoRefresh() then return end
    if ns.PumpLocate then ns.PumpLocate(fromKey) end
end

-- Any click in Seeker is input (see ns.OnInput).
local function HookPump(frame)
    if frame.IsMouseEnabled and frame:IsMouseEnabled() and not frame.seekerPump then
        frame.seekerPump = true
        frame:HookScript("OnMouseDown", function() ns.OnInput(false) end)
    end
    for _, child in ipairs({ frame:GetChildren() }) do HookPump(child) end
end

---------------------------------------------------------------------------
-- List pane
---------------------------------------------------------------------------
-- spec = { title, columns = { {label, x, width, justify} }, buildRow(row), populate(row, e) }
-- Is the leader (or the player) already inside the dungeon they listed for?
local function IsInside(e)
    if e.isDelisted or e.outsidePick or e.lockedOut then return false end
    if e.inDungeon then return true end
    local zone = not e.isSolo and e.leader and e.leader.areaName
    if not zone or zone == "" then return false end
    local ok, status = pcall(ns.ZoneStatus, zone, ns.RelevantActivities(e))
    return ok and status == "in"
end

local function CreatePane(parent, spec)
    local f = CreateFrame("Frame", nil, parent)
    f.offset = 0
    -- Nothing in a list ever draws outside it (the window's edge, the filter panel).
    if f.SetClipsChildren then f:SetClipsChildren(true) end

    f.header = HeaderBar(f)
    f.header:SetPoint("TOPLEFT")
    f.header:SetPoint("TOPRIGHT")
    f.title = Text(f.header, "GameFontNormal")
    f.title:SetPoint("LEFT", 12, -4)

    local top = HEADER_H + 2
    f.rows = {}

    local sb = CreateFrame("Slider", nil, f)
    sb:SetOrientation("VERTICAL")
    sb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -top)
    sb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 2)
    sb:SetWidth(SCROLL_W)
    local track = sb:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.35)
    local thumb = sb:CreateTexture(nil, "OVERLAY")
    if HasAtlas("minimal-scrollbar-small-thumb-middle") then
        thumb:SetAtlas("minimal-scrollbar-small-thumb-middle")
    else
        thumb:SetColorTexture(1, 0.82, 0, 0.6)
    end
    thumb:SetSize(SCROLL_W, 40)
    sb:SetThumbTexture(thumb)
    sb:SetMinMaxValues(0, 0)
    sb:SetValueStep(1)
    sb:SetObeyStepOnDrag(true)
    sb:SetScript("OnValueChanged", function(_, v)
        v = floor(v + 0.5)
        if v ~= f.offset then f.offset = v; f:Refresh() end
    end)

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        ns.OnInput(false) -- a scroll is input (see ns.OnInput)
        if IsControlKeyDown() then
            ns.StepScale(delta)
        else
            sb:SetValue(f.offset - delta * 2)
        end
    end)

    f.empty = Text(f, "GameFontDisable")
    f.empty:SetPoint("TOP", 0, -top - 40)
    f.empty:SetWidth(380)
    f.empty:SetText(spec.emptyText)
    -- Nothing shows, but your filters are hiding some: a button to clear them.
    f.showAll = RedButton(f, L["Clear filters"], 130, 22)
    f.showAll:SetPoint("TOP", f.empty, "BOTTOM", 0, -12)
    f.showAll:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.ClearFilters()
    end)
    Tooltip(f.showAll, L["Clear filters"], L["Turn off the XP, level, role, class and hide filters and clear the search text. Players and words you've hidden stay hidden."])
    f.showAll:Hide()

    local function MakeRow(i)
        local row = CreateFrame("Button", nil, f) -- sized and placed by f:Layout
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        -- The game's search entry card (common-button-list-mid2) and its hover, inset as there.
        local card = row:CreateTexture(nil, "BACKGROUND")
        card:SetPoint("TOPLEFT", 3, -2)
        card:SetPoint("BOTTOMRIGHT", -3, 0)
        if HasAtlas("common-button-list-mid2") then
            card:SetAtlas("common-button-list-mid2")
        else
            card:SetColorTexture(1, 1, 1, 0.05)
        end
        local hover = row:CreateTexture(nil, "HIGHLIGHT")
        hover:SetPoint("TOPLEFT", 3, -3)
        hover:SetPoint("BOTTOMRIGHT", -3, -1)
        if HasAtlas("common-button-list-mid2-hover") then
            hover:SetAtlas("common-button-list-mid2-hover")
        else
            hover:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        end
        hover:SetBlendMode("ADD")


        -- Leader crown (groups) or class icon (players) before the name, as the game's entries.
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("TOPLEFT", 10, -7)
        row.icon:SetSize(16, 16)

        -- The game's entry fonts: name (GameFontNormalLarge) over the activity (GameFontDisableLeft).
        row.name = Text(row, "GameFontNormalLarge")
        row.name:SetPoint("TOPLEFT", 28, -7)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.sub = Text(row, "GameFontDisableLeft")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)

        -- Bottom-right: group size and how long ago it was listed, while the buttons are hidden.
        row.corner = Text(row, "GameFontDisableSmall")
        row.corner:SetPoint("BOTTOMRIGHT", -10, 9)
        row.corner:SetJustifyH("RIGHT")

        row.level = Text(row, "GameFontNormalLarge")
        row.level:SetJustifyH("CENTER")

        -- Already inside their dungeon: a green edge down the card's left, easy to spot in a list.
        row.inside = row:CreateTexture(nil, "ARTWORK")
        row.inside:SetPoint("TOPLEFT", 4, -4)
        row.inside:SetPoint("BOTTOMLEFT", 4, 2)
        row.inside:SetWidth(2)
        row.inside:SetColorTexture(0.35, 1, 0.35, 0.85)
        row.inside:Hide()

        spec.buildRow(row)
        HookPump(row) -- the row and its buttons

        -- A card's buttons show while you point at it, so the list reads as names and levels.
        -- Lines 2 and 3 use the card's full width, stopping only for the corner note; while
        -- the buttons show (you're pointing at the card), they end where the buttons begin.
        function row:LayoutText(buttonsShown)
            if not (self.line3 and self.rightEdge) then return end
            if self.compact then
                -- Two lines: the buttons sit beside line 2, which holds the extras too.
                self.line3:Hide()
                if buttonsShown then
                    self.sub:SetPoint("RIGHT", self.rightEdge, "LEFT", -6, 0)
                else
                    self.sub:SetPoint("RIGHT", self.corner, "LEFT", -8, 0)
                end
                return
            end
            self.line3:Show()
            -- The buttons sit beside line 3 only (they're short and low), so line 2, the dungeon
            -- and where the leader is, always keeps the card's full width.
            self.sub:SetPoint("RIGHT", self, "RIGHT", -10, 0)
            if buttonsShown then
                self.line3:SetPoint("RIGHT", self.rightEdge, "LEFT", -6, 0)
            else
                self.line3:SetPoint("RIGHT", self.corner, "LEFT", -8, 0)
            end
        end
        function row:UpdateActions()
            local show = self.canAct and self:IsMouseOver()
            local own = self.item and self.item.isSelf
            for _, b in ipairs(self.actions or {}) do
                -- The map button only when there's someone to find.
                b:SetShown(show and not (own and b == self.whisper) and (b ~= self.locate or self.canLocate))
            end
            if self.corner then self.corner:SetShown(not show) end
            self:LayoutText(show)
        end
        row:LayoutText(false)
        for _, b in ipairs(row.actions or {}) do
            b:HookScript("OnLeave", function() row:UpdateActions() end)
        end
        row:SetScript("OnEnter", function(self)
            self:UpdateActions()
            if self.item then ns.ShowEntryTooltip(self, self.item) end
        end)
        row:SetScript("OnLeave", function(self)
            self:UpdateActions()
            GameTooltip_Hide()
        end)
        row:SetScript("OnClick", function(self, button)
            -- (The click's input was already used on mouse-down: see HookPump.)
            if self.item and button == "RightButton" then ns.EntryMenu(self, self.item) end
        end)
        return row
    end

    function f:Layout()
        local h = RowHeight()
        local compact = h ~= ROW_H
        local n = max(1, floor((self:GetHeight() - top - 2) / h))
        for i = #self.rows + 1, n do self.rows[i] = MakeRow(i) end
        for i = 1, n do
            local row = self.rows[i]
            if row.placedH ~= h then
                row.placedH = h
                row:SetHeight(h)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -top - (i - 1) * h)
                row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -(SCROLL_W + 4), -top - (i - 1) * h)
                row.compact = compact
                row.corner:SetPoint("BOTTOMRIGHT", -10, compact and 6 or 9)
                row:LayoutText(false)
            end
        end
        self.numRows = n
        for i = n + 1, #self.rows do self.rows[i]:Hide() end
    end
    f:SetScript("OnSizeChanged", function(self) self:Layout(); self:Refresh() end)

    function f:SetData(data, total)
        self.data = data
        self.title:SetText((L["%s  |cffb0b0b0(%d of %d)|r"]):format(spec.title, #data, total or #data))
        self:Refresh()
    end

    function f:Refresh()
        -- Count the cards that fit on every redraw: the lists change height when the filter
        -- panel opens or closes, and a stale count drew cards past the window's bottom.
        self:Layout()
        local data = self.data or {}
        local n = self.numRows
        local maxOff = max(0, #data - n)
        if self.offset > maxOff then self.offset = maxOff end
        sb:SetMinMaxValues(0, maxOff)
        sb:SetValue(self.offset)
        sb:SetShown(maxOff > 0)
        for i = 1, n do
            local row = self.rows[i]
            local item = data[self.offset + i]
            row.item = item
            if item then
                local xc = XP_COLORS[item.xpStatus or "unknown"]
                row.level:SetTextColor(xc[1], xc[2], xc[3])
                spec.populate(row, item)
                -- Delisted, or outside your picked activities: greyed out, as the game shows them.
                ApplyDim(row, item)
                row.inside:SetShown(IsInside(item))
                -- XP as a symbol too, when that's switched on.
                local mark = XPMark(item.xpStatus)
                if mark ~= "" then row.level:SetText((row.level:GetText() or "") .. " " .. mark) end
                row:Show()
            else
                row:Hide()
            end
        end
        self.empty:SetShown(#data == 0)
    end

    return f
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
-- The second line: what they're listed for, then the listing's extras the game shows
-- (playstyle, new player friendly, Discord). Your own listing and matches to it are coloured
-- as the game colours them (green, blue).
-- Rows follow the game's nested search entry: name, then the activity and where the leader is,
-- then the playstyle line; party (or roles) and actions on the right.

-- Line 2's activity, coloured as the game colours it (your listing green, matches blue).
local ActivityNameText
local LOCK_ICON = "|TInterface\\EncounterJournal\\UI-EJ-WarningTextIcon:14:14|t "
local function ActivityName(e)
    local text = ActivityNameText(e)
    -- A group for a raid or dungeon you're saved to: the game's lockout warning icon first.
    if not e.isSelf and e.savedLocks and #e.savedLocks > 0 then text = LOCK_ICON .. text end
    return text
end
ActivityNameText = function(e)
    if e.isSelf then
        local first = e.activityIDs and e.activityIDs[1]
        local who = e.isMyGroup and not e.isSolo and L["Your party"] or (LFG_SELF_LISTING or L["Your listing"])
        if not first then
            return "|cff80ff80" .. who .. L["|r  |cff999999(not listed)|r"]
        end
        local what = "|cffffffff" .. ns.GetActivityName(first) .. "|r"
            .. (#e.activityIDs > 1 and (L["|cff999999 +%d more|r"]):format(#e.activityIDs - 1) or "")
        return "|cff80ff80" .. who .. ":|r " .. what
    end
    -- Sharing activities with your listing: only those, in blue, as the game names them.
    if e.matchesMine and e.matching and #e.matching > 0 then
        if #e.matching == 1 then return "|cff66bbff" .. ns.GetActivityName(e.matching[1]) .. "|r" end
        return "|cff66bbff" .. (LFGBROWSE_ACTIVITY_MATCHING_COUNT or L["%d matching activities"]):format(#e.matching) .. "|r"
    end
    local first = e.xpActivity or ns.RelevantActivities(e)[1] or e.activityIDs[1]
    if not first then return "?" end
    local name = ns.GetActivityName(first)
    if #e.activityIDs > 1 then name = name .. (L["|cff999999 +%d more|r"]):format(#e.activityIDs - 1) end
    return name
end

-- Is this listing's party shown the game's given way (Enum.LFGListDisplayType key)?
local function IsDisplay(e, key)
    local T = Enum and Enum.LFGListDisplayType
    return T ~= nil and e.displayType ~= nil and e.displayType == T[key]
end

-- Friends and guildmates in a listing, as a short badge.
local function SocialText(e)
    local parts = {}
    if (e.friends or 0) > 0 then
        local icon = HasAtlas("groupfinder-icon-friend") and "|A:groupfinder-icon-friend:14:14|a" or ""
        parts[#parts + 1] = ("%s|cff66ccff%d %s|r"):format(icon, e.friends, e.friends == 1 and L["friend"] or L["friends"])
    end
    if (e.guildmates or 0) > 0 then
        parts[#parts + 1] = ("|cff40ff40%d %s|r"):format(e.guildmates, e.guildmates == 1 and L["guildmate"] or L["guildmates"])
    end
    return table.concat(parts, "  ")
end

-- Line 3: friends and guildmates, playstyle (green, as the game shows it), new player friendly, Discord.
local function ExtrasText(e)
    local extras = {}
    -- Activities shown by their note (the game's Comment display): the note leads the line.
    local note = e.info and type(e.info.comment) == "string" and strtrim((e.info.comment:gsub("%s+", " "))) or ""
    local noteText = note ~= "" and ("|cffd0d0d0\"" .. note .. "\"|r") or nil
    local noteLeads = noteText and IsDisplay(e, "Comment")
    if noteLeads then extras[#extras + 1] = noteText end
    local social = SocialText(e)
    if social ~= "" then extras[#extras + 1] = social end
    -- Whether you've asked them (or invited them) and what came of it, ahead of everything else.
    local contact = (not e.isSelf and ns.ContactText) and ns.ContactText(e.leaderName) or ""
    if contact ~= "" then table.insert(extras, 1, contact) end
    if not e.isSelf and ns.GetNote and ns.GetNote(e.leaderName) then extras[#extras + 1] = ns.NoteIcon(12) end
    -- You've grouped with the leader (or anyone in the group) before.
    if not e.isSelf and ns.GroupedWith then
        local grouped = ns.GroupedWith(e.leaderName) ~= nil
        for _, p in ipairs(e.members or {}) do
            if grouped then break end
            grouped = p.name and ns.GroupedWith(p.name) ~= nil
        end
        if grouped then extras[#extras + 1] = ns.GroupedIcon(12) end
    end
    local info = e.info
    if info.generalPlaystyle and info.generalPlaystyle ~= 0 and GetGeneralPlaystyleString then
        local ok, s = pcall(GetGeneralPlaystyleString, info.generalPlaystyle)
        if ok and s and s ~= "" then extras[#extras + 1] = "|cff19ff19" .. s .. "|r" end
    end
    if info.newPlayerFriendly then
        extras[#extras + 1] = HasAtlas("newplayerchat-chaticon-newcomer") and "|A:newplayerchat-chaticon-newcomer:14:14|a" or ("|cff80ff80" .. L["New"] .. "|r")
    end
    if Enum.LFGEntryVoiceMode and info.voiceMode == Enum.LFGEntryVoiceMode.Discord then
        extras[#extras + 1] = "|cff8c9eff" .. (VOICE_CHAT_MODE_DISCORD or L["Discord"]) .. "|r"
    end
    -- Any other listing with a note: it ends the line, so you can see which ones have one.
    if noteText and not noteLeads then extras[#extras + 1] = noteText end
    return table.concat(extras, "  ")
end

-- A dungeon (or raid) icon for players inside one. The world map's entrance pin ("Dungeon") is
-- a blur at text size, so the game's round dungeon badge (its world quest icon: a gateway on a
-- disc) comes first, a little larger than the text and nudged down to sit on its line.
local DUNGEON_ATLASES = {
    dungeon = { "worldquest-icon-dungeon", "Dungeon" },
    raid = { "worldquest-icon-raid", "Raid", "Dungeon" },
}
local function DungeonIcon(activityID, size, isRaid)
    size = (size or 14) + 4
    local a = activityID and ns.GetActivity(activityID)
    local kind = (isRaid or (a and a.maxNumPlayers and a.maxNumPlayers > 5)) and "raid" or "dungeon"
    for _, atlas in ipairs(DUNGEON_ATLASES[kind]) do
        if HasAtlas(atlas) then return ("|A:%s:%d:%d:0:-2|a"):format(atlas, size, size) end
    end
    return ("|TInterface\\Minimap\\Dungeon:%d:%d:0:-2|t"):format(size, size)
end

-- Zones away from the dungeon's entrance, coloured from green (its zone) through yellow to
-- orange (four or more), with how many: "Desolace" (in green), "Tanaris (2 zones away)".
local HOP_COLORS = { [0] = "|cff55ff55", "|cffb4ff55", "|cffffd100", "|cffff9933" }
local function HopColor(hops) return HOP_COLORS[min(hops, 3)] or HOP_COLORS[3] end
local function HopsText(zone, hops)
    -- In the dungeon's own zone, the green says it: no "(same zone)" on every card in a city.
    if hops == 0 then return HOP_COLORS[0] .. zone .. "|r" end
    local n = hops == 0 and L["same zone"] or hops == 1 and L["1 zone away"] or (L["%d zones away"]):format(hops)
    if hops >= 4 then return "|cffff6a33" .. zone .. " (" .. n .. ")|r" end
    return HopColor(hops) .. zone .. " (" .. n .. ")|r"
end

-- Where the leader is, after the activity: red on the wrong continent, green at the dungeon.
-- Groups and players alike: already inside the dungeon shows its icon and "inside" in green (not
-- the dungeon's name again, right after the activity), another continent shows red with the
-- continent, anywhere else the zone in grey.
local function WhereText(e)
    local p = e.leader
    local zone = p and p.areaName
    if not zone or zone == "" then return "" end
    local status, id
    if e.isSolo then
        if e.inDungeon then status = "in" elseif e.distance == "far" then status = "far" end
        if status == "in" then id = select(2, ns.ZoneStatus(zone, ns.RelevantActivities(e))) end
    else
        status, id = ns.ZoneStatus(zone, ns.RelevantActivities(e))
    end
    if status == "in" then
        return DungeonIcon(id, 12) .. " |cff55ff55" .. L["inside"] .. "|r"
    end
    if status == "far" then
        local continent = e.isSolo and e.continent or ns.GetZoneContinent(zone)
        return ("|cffff5555%s (%s)|r"):format(zone, continent or "?")
    end
    if e.hops and ns.db.zoneHops ~= false then return HopsText(zone, e.hops) end
    return "|cffd0d0d0" .. zone .. "|r"
end

-- How long ago it was listed, for the corner: "4m", or "45m old" (dimmed) once it's old.
local function AgeText(e)
    local age = e.age or 0
    if age >= (ns.OLD_AFTER or 1200) then return "|cffb07a50" .. (L["%s old"]):format(FormatAge(age)) .. "|r" end
    return FormatAge(age)
end

local function ListingTitle(e)
    local n = e.info.name
    if type(n) == "string" and n ~= "" then return n end
end

-- The text runs from the icon right up to the buttons on the right. The XP-coloured level sits just
-- after the name, as the game's entries put "Lvl 37" after the name.
local function BuildTextLines(row, rightEdge)
    row.line3 = Text(row, "GameFontDisableLeft")
    row.line3:SetPoint("TOPLEFT", row.sub, "BOTTOMLEFT", 0, -2)
    row.line3:SetJustifyH("LEFT")
    row.line3:SetWordWrap(false)
    -- Where lines 2 and 3 end depends on whether the buttons are showing (row:LayoutText).
    row.rightEdge = rightEdge
    if row.LayoutText then row:LayoutText(false) end
    row.level:ClearAllPoints()
    row.level:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
    row.level:SetJustifyH("LEFT")
end

-- Lines 2 and 3: the activity and where, then the extras (playstyle, description); compact
-- cards put the extras at the end of line 2.
local function SetCardLines(row, e)
    local where = WhereText(e)
    local sub = ActivityName(e) .. (where ~= "" and ("  " .. where) or "")
    local extras = ExtrasText(e) or ""
    if row.compact then
        row.sub:SetText(extras ~= "" and (sub .. "   " .. extras) or sub)
        row.line3:SetText("")
    else
        row.sub:SetText(sub)
        row.line3:SetText(extras)
    end
end

-- The name at its natural width, but never pushing the level into the party icons on the right.
local function SetRowName(row, text, roomRight)
    row.name:SetWidth(0)
    row.name:SetText(text)
    local w = row:GetWidth() or 0
    if w < 200 then w = 390 end -- before the first layout, a row's width isn't known yet (the narrower pane)
    local maxName = math.max(80, w - 28 - roomRight - 44)
    if row.name:GetStringWidth() > maxName then row.name:SetWidth(maxName) end
end

-- The map button (left of the whisper button): find where this listing's unknown members are.
-- Its click is the input the first lookup needs, so it's kept out of the window's click handler
-- (which would otherwise spend that input on something else first).
local function AddLocateButton(row)
    local b = IconButton(row, "Interface\\Icons\\INV_Misc_Map_01", ACTION_H, L["Find where they are"], function()
        if row.item then
            ns.LocateEntry(row.item)
            row.canLocate = #ns.UnknownMembers(row.item) > 0
            row:UpdateActions()
            if GameTooltip:IsShown() and GameTooltip:GetOwner() == row then ns.ShowEntryTooltip(row, row.item) end
        end
    end)
    b:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetPoint("RIGHT", row.whisper, "LEFT", -6, 0)
    b.seekerPump = true
    row.locate = b
end

-- Groups: party seats top-right, Request to join and whisper below them.
local function BuildGroupRow(row)
    if HasAtlas("groupfinder-icon-leader") then row.icon:SetAtlas("groupfinder-icon-leader") end
    row.slots = {}
    for i = 5, 1, -1 do
        local s = Slot(row)
        s:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8 - (5 - i) * (SLOT + 1), -4)
        row.slots[i] = s
    end
    row.raid = Text(row, "GameFontHighlight")
    row.raid:SetPoint("TOPRIGHT", -8, -9)

    row.join = RedButton(row, L["Request to join"], 104, ACTION_H, true)
    row.join:SetPoint("BOTTOMRIGHT", -8, ACTION_Y)
    row.join:SetScript("OnClick", function()
        if row.item then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            if row.item.isSelf then ns.ShowTab("listing") else ns.RequestToJoin(row.item) end
        end
    end)
    row.join:SetMotionScriptsWhileDisabled(true)
    Tooltip(row.join, L["Request to join"],
        L["Opens a whisper to the leader with your request ready to send. Press Enter to send it. Change the message in the cog menu > Messages.\n\nForever's group finder has no applications; leaders invite you from a whisper."])
    row.whisper = IconButton(row, "Interface\\GossipFrame\\GossipGossipIcon", ACTION_H, L["Whisper the leader"],
        function() if row.item then ns.Whisper(row.item.leaderName) end end)
    row.whisper:SetPoint("RIGHT", row.join, "LEFT", -6, 0)
    AddLocateButton(row)
    BuildTextLines(row, row.locate)
    row.actions = { row.join, row.whisper, row.locate }
end

local DrawParty -- below: the party display on a group's card

local function PopulateGroup(row, e)
    local leader = e.leader or {}
    SetRowName(row, ShortName(e.leaderName) or "?", 5 * (SLOT + 1) + 8)
    row.name:SetTextColor(ClassColor(leader.classFilename))
    SetCardLines(row, e)
    row.level:SetText(e.maxLevel and tostring(e.maxLevel) or "?")
    DrawParty(row, e)
    -- The corner: how long ago it was listed, with its size only when the card shows no seats or
    -- role counts for it (a class list, a note, or nothing).
    local sized = row.raid:IsShown() or row.slots[1]:IsShown()
    local when = e.isSelf and (e.listed and L["listed"] or L["not listed"]) or AgeText(e)
    if sized then
        row.corner:SetText(when)
    else
        row.corner:SetText(("%d/%d  ·  %s"):format(e.numMembers, e.maxPlayers, when))
    end
    if e.isSelf then
        -- Your party: the leader can list it or edit its listing from here.
        row.canAct = ns.CanEditListing()
        row.join:SetText(e.listed and (LFG_LIST_EDIT or L["Edit listing"]) or L["List group"])
    else
        row.canAct = true
        row.join:SetText(L["Request to join"])
    end
    if e.isDelisted or e.outsidePick then
        row.canAct = false -- greyed out: nothing to act on, as in the game
        if e.isDelisted then row.corner:SetText("|cffff5555" .. (LFG_LIST_ENTRY_DELISTED or L["Delisted"]) .. "|r") end
    end
    -- From chat: say so, and how long ago it was posted.
    if e.fromChat then row.corner:SetText("|cff8cc8ff" .. L["chat"] .. "|r  ·  " .. FormatAge(e.age)) end
    row.canLocate = #ns.UnknownMembers(e) > 0 -- the map button, when there's someone to find
    row:UpdateActions()

    -- The name at its natural width, never running into whatever the party display uses on the
    -- right: seats, a role count line (which can be wider), or nothing.
    local room = 8
    if row.raid:IsShown() then
        room = row.raid:GetStringWidth() + 16
    else
        for i = 1, 5 do if row.slots[i]:IsShown() then room = 5 * (SLOT + 1) + 8 break end end
    end
    SetRowName(row, ShortName(e.leaderName) or "?", room)
end

-- The party, shown the way the game shows this listing's activities (its display type): the note
-- instead (Comment, on line 3), nothing (HideAll), a player count, class icons, role counts or
-- role seats. Your own party always shows its seats.
DrawParty = function(row, e)
    for i = 1, 5 do row.slots[i]:Hide() end
    row.raid:Hide()
    local c = e.counts or {}
    if not e.isMyGroup then
        if IsDisplay(e, "Comment") or IsDisplay(e, "HideAll") then return end
        if IsDisplay(e, "PlayerCount") then
            row.raid:SetText(L["%d players"]:format(e.numMembers))
            row.raid:Show()
            return
        end
        if IsDisplay(e, "ClassEnumerate") and e.maxPlayers <= 5 then
            local i = 1
            for _, cls in ipairs(CLASS_SORT_ORDER or CLASSES) do
                for _ = 1, (c[cls] or 0) do
                    if i <= 5 then SetClassSlot(row.slots[i], cls) i = i + 1 end
                end
            end
            for j = i, math.min(5, e.maxPlayers) do SetSlot(row.slots[j], nil, true) end
            return
        end
    end

    -- One of your roles they still have room for (the option is on by default).
    local mine = not e.isMyGroup and ns.db.markMySeat ~= false and e.myFit and e.myFit[1]

    -- Role counts: the game's RoleCount display, and any group of more than five.
    if IsDisplay(e, "RoleCount") or e.maxPlayers > 5 or e.numMembers > 5 then
        local size = e.maxPlayers > 5 and ("%d/%d"):format(e.numMembers, e.maxPlayers) or tostring(e.numMembers)
        row.raid:SetText(("%s%d  %s%d  %s%d   |cffaaaaaa%s|r"):format(RoleMarkup("tank", 16), c.TANK or e.tanks,
            RoleMarkup("healer", 16), c.HEALER or e.healers, RoleMarkup("dps", 16), c.DAMAGER or e.dps, size)
            .. (mine and ("   |cff55ff55+|r" .. RoleMarkup(mine, 16)) or ""))
        row.raid:Show()
        return
    end
    -- Members by role (tanks, healers, then damage), then empty seats.
    local ordered = {}
    for _, key in ipairs({ "TANK", "HEALER", "DAMAGER", "NONE" }) do
        for _, p in ipairs(e.members) do
            local r = p.assignedRole
            if r == key or (key == "NONE" and not ROLE_FROM_ASSIGNED[r]) then ordered[#ordered + 1] = p end
        end
    end
    for i = 1, 5 do
        local p = ordered[i]
        if p then
            SetSlot(row.slots[i], ROLE_FROM_ASSIGNED[p.assignedRole])
        elseif i <= e.maxPlayers and i > e.numMembers then
            if mine then
                MarkSeat(row.slots[i], mine)
                mine = nil
            else
                SetSlot(row.slots[i], nil, true)
            end
        elseif i <= e.numMembers then
            SetSlot(row.slots[i], nil) -- a member we got no details for
        else
            row.slots[i]:Hide()
        end
    end
end

-- Players: the roles they'll play top-right, Invite and whisper below them.
local function BuildPlayerRow(row)
    row.roleSlots = {}
    for i = 1, 3 do
        local s = Slot(row)
        row.roleSlots[i] = s
    end

    row.invite = RedButton(row, INVITE or L["Invite"], 70, ACTION_H, true)
    row.invite:SetPoint("BOTTOMRIGHT", -8, ACTION_Y)
    row.invite:SetScript("OnClick", function()
        if row.item and row.item.isSelf then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ns.ShowTab("listing")
        elseif row.item and ns.CanInvite(row.item) then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ns.InviteListed(row.item)
        end
    end)
    row.invite:SetMotionScriptsWhileDisabled(true)
    -- The tooltip says why when you can't invite (not the leader, or the party's full).
    row.invite:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(INVITE or L["Invite"], 1, 1, 1)
        GameTooltip:AddLine(L["Invite them to your party, and whisper them your invite message if you've set one (cog menu > Messages)."], nil, nil, nil, true)
        local blocker = not (row.item and row.item.isSelf) and ns.InviteBlocker()
        if blocker then GameTooltip:AddLine(blocker, 1, 0.3, 0.3, true) end
        local warn = row.item and not row.item.isSelf and ns.InviteXPWarning(row.item)
        if warn then GameTooltip:AddLine(warn, 1, 0.6, 0.2, true) end
        GameTooltip:Show()
    end)
    row.invite:HookScript("OnLeave", GameTooltip_Hide)
    row.whisper = IconButton(row, "Interface\\GossipFrame\\GossipGossipIcon", ACTION_H, L["Whisper"],
        function() if row.item then ns.Whisper(row.item.leaderName) end end)
    row.whisper:SetPoint("RIGHT", row.invite, "LEFT", -6, 0)
    AddLocateButton(row)
    BuildTextLines(row, row.locate)
    row.actions = { row.invite, row.whisper, row.locate }
end

local function PopulatePlayer(row, e)
    local p = e.leader or {}
    SetRowName(row, ShortName(p.name or e.leaderName) or "?", 3 * (SLOT + 1) + 8)
    row.name:SetTextColor(ClassColor(p.classFilename))
    -- The game's class icon before a solo player's name.
    local classAtlas = p.classFilename and ("groupfinder-icon-class-" .. p.classFilename:lower())
    if classAtlas and HasAtlas(classAtlas) then
        row.icon:SetAtlas(classAtlas)
        row.icon:Show()
    elseif p.classFilename then
        SetClassIcon(row.icon, p.classFilename)
        row.icon:Show()
    else
        row.icon:Hide()
    end
    SetCardLines(row, e)
    row.level:SetText(p.level and tostring(p.level) or "?")
    row.corner:SetText(e.isSelf and L["listed"] or AgeText(e))
    if e.isSelf then
        -- You, listed alone: edit your listing from here.
        row.canAct = true
        row.invite:SetText(LFG_LIST_EDIT or L["Edit listing"])
        row.invite:SetEnabled(true)
    else
        row.canAct = true
        row.invite:SetText(INVITE or L["Invite"])
        row.invite:SetEnabled(ns.CanInvite(e))
    end
    if e.isDelisted or e.outsidePick then
        row.canAct = false -- greyed out: nothing to act on, as in the game
        if e.isDelisted then row.corner:SetText("|cffff5555" .. (LFG_LIST_ENTRY_DELISTED or L["Delisted"]) .. "|r") end
    end
    -- From chat: say so, and how long ago it was posted.
    if e.fromChat then row.corner:SetText("|cff8cc8ff" .. L["chat"] .. "|r  ·  " .. FormatAge(e.age)) end
    row.canLocate = #ns.UnknownMembers(e) > 0 -- the map button, when there's someone to find
    row:UpdateActions()

    -- Roles right-aligned, as the game lines them up.
    local shown = {}
    local r = e.roles or {}
    for _, key in ipairs(ROLE_KEYS) do
        if r[key] then shown[#shown + 1] = key end
    end
    for i = 1, 3 do
        local s = row.roleSlots[i]
        local key = shown[i]
        if key then
            s:ClearAllPoints()
            s:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8 - (#shown - i) * (SLOT + 1), -4)
            SetSlot(s, key)
        else
            s:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Tooltip and right-click menu
---------------------------------------------------------------------------
-- Beside the window, never over it: the game's tooltip is see-through, and the filters and
-- columns underneath showed through its text. Groups open to the left, players to the right,
-- swapping sides when the window is too close to the screen's edge.
local TIP_ROOM = 320
local function AnchorBesideWindow(owner, preferLeft)
    local win = _G.SeekerLFGFrame
    if not (win and win:GetLeft() and owner:GetLeft()) then
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        return
    end
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    local s = win:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local roomLeft = win:GetLeft() * s
    local roomRight = UIParent:GetWidth() - win:GetRight() * s
    local left = preferLeft
    if left and roomLeft < TIP_ROOM and roomRight >= TIP_ROOM then left = false end
    if not left and roomRight < TIP_ROOM and roomLeft >= TIP_ROOM then left = true end
    -- Offsets are in the tooltip's own scale; the row and window share the window's.
    local k = win:GetEffectiveScale() / GameTooltip:GetEffectiveScale()
    GameTooltip:ClearAllPoints()
    if left then
        GameTooltip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -(owner:GetLeft() - win:GetLeft()) * k - 6, 0)
    else
        GameTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", (win:GetRight() - owner:GetRight()) * k + 6, 0)
    end
end

-- Everyone in the listing, read fresh as the game's tooltip reads them: the leader
-- (GetSearchResultLeaderInfo), then each other member (GetSearchResultPlayerInfo).
local function ListingMembers(e)
    local list = {}
    local LFG = C_LFGList
    local okL, leader = pcall(LFG.GetSearchResultLeaderInfo, e.id)
    if okL and leader and leader.name then list[1] = leader end
    for i = 1, e.numMembers or 1 do
        local ok, p = pcall(LFG.GetSearchResultPlayerInfo, e.id, i)
        if ok and p and p.name and not (p.isLeader and list[1]) then list[#list + 1] = p end
    end
    if #list == 0 then return e.members end
    return list
end

-- A member's location, coloured by where they are for the listing's dungeon: green when they're
-- inside it, white on the same continent, red on another continent, grey when it can't be told.
-- Your own party, when it isn't listed for anything, is coloured by where you are instead: green
-- in your zone, white on your continent, red on another. Anyone inside a dungeon or raid gets its
-- icon. Unknown members say they're being looked up.
local WHERE_COLOR = { ["in"] = "|cff55ff55", near = "|cffffffff", far = "|cffff5555" }

local function StatusFromMe(zone)
    local mine = GetRealZoneText and GetRealZoneText()
    if not mine or mine == "" then return nil end
    if zone == mine then return "in" end
    local a, b = ns.GetZoneContinent(zone), ns.GetZoneContinent(mine)
    if not (a and b) then return nil end
    return a == b and "near" or "far"
end
local function MemberWhere(e, p)
    local zone, age = p.areaName, nil
    if not zone or zone == "" then
        zone, age = ns.GetKnownLocation(p.name)
        if not zone then
            -- Where the lookup for them stands.
            local state = ns.LocateState and ns.LocateState(p.name)
            if state == "looking" then return "|cffffd100" .. L["looking up..."] .. "|r", true end
            if state == "queued" then return "|cff808080" .. L["queued"] .. "|r", true end
            if state == "notfound" then return "|cff808080" .. L["not found (offline?)"] .. "|r", false end
            return "|cff808080?|r", true
        end
    end
    local acts = ns.RelevantActivities(e)
    local status, id
    if acts and #acts > 0 then
        status, id = ns.ZoneStatus(zone, acts)
    elseif e.isSelf then
        status = StatusFromMe(zone)
    end
    local inst = ns.InstanceAt and ns.InstanceAt(zone)
    local cont = ns.GetZoneContinent(zone)
    local text = zone .. (not inst and cont and cont ~= zone and (", " .. cont) or "")
    local hops = status == "near" and acts and #acts > 0 and ns.db.zoneHops ~= false and ns.ZoneHops(zone, acts)
    if hops then
        text = HopsText(zone, hops)
    else
        text = (WHERE_COLOR[status] or "|cffd0d0d0") .. text .. "|r"
    end
    if inst or id then text = DungeonIcon(id, 14, inst and inst.raid) .. " " .. text end
    if age then
        text = text .. (L[" |cff808080(%s ago)|r"]):format(FormatAge(age))
    end
    return text
end

local function MemberRoles(e, p)
    if e.isSolo then
        local s = ""
        for _, key in ipairs(ROLE_KEYS) do
            if p.lfgRoles and p.lfgRoles[key] then s = s .. RoleMarkup(key, 14) end
        end
        return s
    end
    local key = ROLE_FROM_ASSIGNED[p.assignedRole]
    return key and RoleMarkup(key, 14) or ""
end

local BIG_GROUP = 10 -- the game lists members one by one only up to 10

local function AddMembers(e)
    local members = ListingMembers(e)
    if #members > BIG_GROUP then
        -- A big group, condensed by role: each role's count, then its members by name.
        local byRole = { tank = {}, healer = {}, dps = {}, none = {} }
        for _, p in ipairs(members) do
            local key = ROLE_FROM_ASSIGNED[p.assignedRole] or "none"
            local r, g, b = ClassColor(p.classFilename)
            byRole[key][#byRole[key] + 1] = Hex(r, g, b) .. ShortName(p.name) .. "|r"
                .. (p.isLeader and "|A:groupfinder-icon-leader:12:12|a" or "")
        end
        for _, key in ipairs({ "tank", "healer", "dps", "none" }) do
            local names = byRole[key]
            if #names > 0 then
                local label = key == "none" and (NO_ROLE or L["No role"]) or ROLE_NAMES[key]
                GameTooltip:AddLine(("%s %s (%d)"):format(key ~= "none" and RoleMarkup(key, 14) or "", label, #names), 1, 0.82, 0)
                GameTooltip:AddLine(table.concat(names, ", "), 1, 1, 1, true)
            end
        end
        return
    end
    local unknown = 0
    for _, p in ipairs(members) do
        local r, g, b = ClassColor(p.classFilename)
        local left = ("%s%s%s|r |cff999999%s %s|r %s"):format(
            (not e.isSolo and p.isLeader) and "|A:groupfinder-icon-leader:12:12|a " or "",
            Hex(r, g, b), ShortName(p.name) or "?", LEVEL_ABBR or L["Lv"], p.level and tostring(p.level) or "?", MemberRoles(e, p))
        if ns.GetNote and ns.GetNote(p.name) then left = left .. " " .. ns.NoteIcon(12) end
        local where, isUnknown = MemberWhere(e, p)
        if isUnknown then unknown = unknown + 1 end
        GameTooltip:AddDoubleLine(left, where, 1, 1, 1, 1, 1, 1)
    end
    if unknown > 0 and not e.isSelf then
        GameTooltip:AddLine(L["Click the map button on the card to find where they are."], 0.5, 0.5, 0.5, true)
    end
end

-- A listing's activities on a tooltip, grouped as the game groups them (free-standing ones
-- first, then each activity group under its name, indented), in the game's colours: grey, or
-- blue for ones in mineIDs (your listing). withDetails adds level ranges and continents.
-- goldHeaders: group names in gold, as the minimap's tooltip shows them. Past maxVerbose
-- activities a group is one line with its count, as the game's minimap tooltip does.
function ns.AddActivityLines(tip, ids, mineIDs, withDetails, goldHeaders, maxVerbose)
    ids = ids or {}
    local function IsMine(id) return type(mineIDs) == "table" and tContains(mineIDs, id) end
    local function Line(id, indent)
        local text = ns.GetActivityName(id)
        if withDetails then
            local lo, hi = ns.GetActivityRange(id)
            local where = ns.GetActivityContinent(id)
            text = text .. (lo and (" (%d-%d)"):format(lo, hi) or "") .. (where and ("  |cff999999%s|r"):format(where) or "")
            local done, total = ns.InstanceLock(id)
            if done then text = text .. "  |cffff5555" .. (L["saved %d/%d"]):format(done, total) .. "|r" end
            local key = ns.MissingKey(id)
            if key then text = text .. "  |cffff5555" .. (L["you need the %s"]):format(key) .. "|r" end
        end
        if IsMine(id) then text = "|cff66bbff" .. text .. "|r" end
        tip:AddLine((indent and "    " or "") .. text, goldHeaders and 1 or 0.6, goldHeaders and 1 or 0.6, goldHeaders and 1 or 0.6)
    end
    local verbose = #ids <= (maxVerbose or 20)
    for _, g in ipairs(ns.GetGroupedActivities(nil, ids)) do
        if g.groupID == 0 or not g.name then
            for _, id in ipairs(g.activities) do Line(id) end
        else
            local any = false
            for _, id in ipairs(g.activities) do if IsMine(id) then any = true break end end
            local r, gg, b = 0.6, 0.6, 0.6
            if any then r, gg, b = 0.4, 0.73, 1 elseif goldHeaders then r, gg, b = 1, 0.82, 0 end
            if verbose then
                tip:AddLine(g.name, r, gg, b)
                for _, id in ipairs(g.activities) do Line(id, true) end
            else
                tip:AddLine(("%s (%s)"):format(g.name, (LFGBROWSE_ACTIVITY_COUNT or L["%d activities"]):format(#g.activities)), r, gg, b)
            end
        end
    end
end

-- The game's tooltip is see-through, so whatever's behind it (another addon's frames, the
-- world) shows through its text. Seeker's listing tooltip gets a solid background while it
-- shows; the game's own style comes back as soon as it hides or anything else takes the tooltip.
local solidHooked, solidShown -- (kept here, not on the game's tooltip: writing to its frame can taint it)
local function RestoreTooltipStyle(self)
    if not solidShown then return end
    solidShown = false
    if GameTooltip_SetBackdropStyle and GAME_TOOLTIP_BACKDROP_STYLE_DEFAULT then
        pcall(GameTooltip_SetBackdropStyle, self, GAME_TOOLTIP_BACKDROP_STYLE_DEFAULT)
    elseif self.NineSlice and TOOLTIP_DEFAULT_BACKGROUND_COLOR then
        self.NineSlice:SetCenterColor(TOOLTIP_DEFAULT_BACKGROUND_COLOR:GetRGBA())
    end
end

local function MakeTooltipSolid()
    local nine = GameTooltip.NineSlice
    if not (nine and nine.SetCenterColor) then return end
    if not solidHooked then
        solidHooked = true
        GameTooltip:HookScript("OnHide", RestoreTooltipStyle)
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", RestoreTooltipStyle)
    end
    nine:SetCenterColor(0.03, 0.03, 0.05, 0.97)
    solidShown = true
end

function ns.ShowEntryTooltip(owner, e)
    AnchorBesideWindow(owner, not e.isSolo)
    local info = e.info
    -- Each part on its own, so one that fails can't hide the rest.
    local function Part(fn) pcall(fn) end
    local function Gap() GameTooltip:AddLine(" ") end
    local function Heading(text) GameTooltip:AddLine(text, 1, 0.82, 0) end

    -- Who: the listing's name (else the leader's, in their class colour), and on the right the
    -- level in its XP colour, after a group's size.
    Part(function()
        if e.isDelisted then GameTooltip:AddLine(LFG_LIST_ENTRY_DELISTED or L["This listing has been removed."], 1, 0.13, 0.13) end
        local title = ListingTitle(e)
        local r, g, b = 1, 1, 1
        if not title then r, g, b = ClassColor((e.leader or {}).classFilename) end
        local xc = XP_COLORS[e.xpStatus or "unknown"]
        local level = Hex(xc[1], xc[2], xc[3]) .. (LEVEL_ABBR or L["Lv"]) .. " " .. (e.maxLevel and tostring(e.maxLevel) or "?") .. "|r"
        local size = (not e.isSolo and not e.fromChat) and ("|cffb0b0b0%d/%d|r   "):format(e.numMembers or 1, e.maxPlayers or 5) or ""
        GameTooltip:AddDoubleLine(title or ShortName(e.leaderName) or "?", size .. level, r, g, b, 1, 1, 1)
    end)

    -- The listing's details on one line: playstyle, new players welcome, voice chat, friends.
    Part(function()
        local bits = {}
        if info.generalPlaystyle and info.generalPlaystyle ~= 0 and GetGeneralPlaystyleString then
            local ok, style = pcall(GetGeneralPlaystyleString, info.generalPlaystyle)
            if ok and style and style ~= "" then bits[#bits + 1] = "|cff19ff19" .. style .. "|r" end
        end
        if info.newPlayerFriendly then
            bits[#bits + 1] = (HasAtlas("newplayerchat-chaticon-newcomer") and "|A:newplayerchat-chaticon-newcomer:14:14|a " or "")
                .. "|cff19ff19" .. (LFG_LIST_NEW_PLAYER_FRIENDLY_HEADER or LFG_LIST_NEW_PLAYER_FRIENDLY or L["New Player Friendly"]) .. "|r"
        end
        if Enum.LFGEntryVoiceMode and info.voiceMode and info.voiceMode ~= Enum.LFGEntryVoiceMode.None then
            local labels = {
                [Enum.LFGEntryVoiceMode.Legacy] = VOICE_CHAT_MODE_LEGACY,
                [Enum.LFGEntryVoiceMode.Discord] = VOICE_CHAT_MODE_DISCORD,
                [Enum.LFGEntryVoiceMode.Custom] = VOICE_CHAT_MODE_CUSTOM,
            }
            if labels[info.voiceMode] then bits[#bits + 1] = "|cffc0c0c0" .. labels[info.voiceMode] .. "|r" end
        end
        local social = SocialText(e)
        if social ~= "" then bits[#bits + 1] = social end
        if #bits > 0 then GameTooltip:AddLine(table.concat(bits, "  ·  "), 1, 1, 1, true) end
        -- From chat: where and when it was posted.
        if e.fromChat and e.chat then
            GameTooltip:AddLine((L["From chat (%s), %s ago"]):format(e.chat.channel or "?", FormatAge(e.age)), 0.55, 0.78, 1)
        end
        -- Your request or invite, and your own note on them.
        if not e.isSelf then
            local contact = ns.ContactText and ns.ContactText(e.leaderName) or ""
            if contact ~= "" then GameTooltip:AddLine(contact) end
            local note = ns.GetNote and ns.GetNote(e.leaderName)
            if note then GameTooltip:AddLine(ns.NoteIcon(14) .. " |cffffd100" .. L["Your note:"] .. "|r " .. note, 1, 1, 1, true) end
            -- Anyone in it you've grouped with before (the first few).
            local people = e.members or {}
            if #people == 0 then people = { { name = e.leaderName } } end
            local shown = 0
            for _, p in ipairs(people) do
                local text = shown < 3 and p.name and ns.GroupedText and ns.GroupedText(p.name)
                if text then
                    shown = shown + 1
                    local who = (e.isSolo or ns.LocationKey(p.name) == ns.LocationKey(e.leaderName)) and "" or (ShortName(p.name) .. ": ")
                    GameTooltip:AddLine(ns.GroupedIcon(14) .. " " .. who .. text, 0.7, 0.63, 1, true)
                end
            end
        end
    end)

    -- What the leader wrote (a chat post's message), in their words.
    Part(function()
        local comment = type(info.comment) == "string" and strtrim(info.comment) or ""
        if comment ~= "" then
            Gap()
            Heading(e.fromChat and L["Their message:"] or ((DESCRIPTION or L["Description"]) .. ":"))
            GameTooltip:AddLine(comment, 1, 1, 1, true)
        end
    end)

    -- What they're looking for: the dungeons (yours in blue), and a chat group's roles. Bosses
    -- already down, as the game shows them, when a group is listed for one activity.
    Part(function()
        Gap()
        Heading(L["Looking for:"])
        if e.fromChat and not e.isSolo then
            local wanted = {}
            for _, key in ipairs(ROLE_KEYS) do
                if e.chatNeeds and e.chatNeeds[key] then wanted[#wanted + 1] = RoleMarkup(key, 14) .. " " .. ROLE_NAMES[key] end
            end
            GameTooltip:AddLine(#wanted > 0 and table.concat(wanted, "   ") or L["anyone (no role named)"], 1, 1, 1)
        end
        local mine = (not e.isSelf and ns.HasListing()) and ns.GetListing() or nil
        ns.AddActivityLines(GameTooltip, e.activityIDs, mine and mine.activityIDs or nil, true)
        if not e.isSelf and not e.isSolo and e.savedAll then
            GameTooltip:AddLine(LOCK_ICON .. L["You're saved to this, so you couldn't go in with them."], 1, 0.3, 0.3, true)
        end
        if not e.isSolo and not e.fromChat and #e.activityIDs == 1 and C_LFGList.GetSearchResultEncounterInfo then
            local ok, done = pcall(C_LFGList.GetSearchResultEncounterInfo, e.id)
            if ok and done and #done > 0 then
                GameTooltip:AddLine(LFG_LIST_BOSSES_DEFEATED or BOSSES_KILLED or L["Bosses defeated:"], 1, 0.82, 0)
                for _, boss in ipairs(done) do GameTooltip:AddLine("    " .. boss, 0.9, 0.5, 0.5) end
            end
        end
    end)

    -- A player: where they are and what they'll play. A group: everyone in it, with roles and
    -- where they are, under its size and role counts.
    Part(function()
        Gap()
        if e.isSolo then
            -- Each value straight after its label (on a wide tooltip a right-hand column leaves
            -- them stranded at the far edge), and the roles named beside their icons.
            local p = e.leader or {}
            local where, unknown = MemberWhere(e, p)
            GameTooltip:AddLine("|cffffd100" .. L["Where:"] .. "|r " .. where, 1, 1, 1, true)
            local named = {}
            for _, key in ipairs(ROLE_KEYS) do
                if p.lfgRoles and p.lfgRoles[key] then named[#named + 1] = RoleMarkup(key, 14) .. " " .. ROLE_NAMES[key] end
            end
            if #named > 0 then GameTooltip:AddLine("|cffffd100" .. L["Roles:"] .. "|r " .. table.concat(named, "   "), 1, 1, 1) end
            if e.distance == "far" and e.continent then
                GameTooltip:AddLine((L["On %s, but the dungeon is in %s."]):format(e.continent, e.dungeonContinent or L["another continent"]),
                    1, 0.3, 0.3, true)
            end
            if unknown and not e.isSelf then
                GameTooltip:AddLine(L["Click the map button on the card to find where they are."], 0.5, 0.5, 0.5, true)
            end
        else
            if e.fromChat then
                Heading(L["Posted by:"])
            else
                local c = e.counts or {}
                Heading(("%s  %d/%d     %s %d   %s %d   %s %d"):format(L["Group"], e.numMembers or 1, e.maxPlayers or 5,
                    RoleMarkup("tank", 14), c.TANK or e.tanks or 0, RoleMarkup("healer", 14), c.HEALER or e.healers or 0,
                    RoleMarkup("dps", 14), c.DAMAGER or e.dps or 0))
            end
            if e.myFit and not e.isSelf then
                local named = {}
                for _, key in ipairs(e.myFit) do named[#named + 1] = RoleMarkup(key, 14) .. " " .. ROLE_NAMES[key] end
                GameTooltip:AddLine((L["Room for you as %s."]):format(table.concat(named, L[" or "])), 0.33, 1, 0.33, true)
            end
            AddMembers(e)
        end
    end)

    -- XP for you: the verdict in its colour, then why.
    Part(function()
        if ns.IsRaidActivity(e.xpActivity or (e.activityIDs or {})[1]) then return end -- no XP at the top level
        Gap()
        local c = XP_COLORS[e.xpStatus or "unknown"]
        GameTooltip:AddLine(XP_LABELS[e.xpStatus or "unknown"] .. " " .. XPMark(e.xpStatus), c[1], c[2], c[3])
        if e.xpLo then
            GameTooltip:AddLine((L["Highest level %d%s vs mobs ~%d-%d. Full XP up to %d, some XP up to %d."]):format(
                e.effectiveLevel, e.selfIsHighest and L[" (you)"] or "", e.xpLo, e.xpHi,
                e.xpLo + ns.XP_GAP, e.xpHi + ns.XP_GAP), 0.75, 0.75, 0.75, true)
        end
    end)

    -- Footer: how long it's been listed, and what right-click offers.
    Part(function()
        Gap()
        GameTooltip:AddLine((e.fromChat and L["Posted %s ago"] or L["Listed %s ago"]):format(FormatAge(e.age)), 0.5, 0.5, 0.5)
        if e.isDelisted then return end
        local hint
        if e.isSelf then
            hint = ns.CanEditListing() and L["Right-click to edit or delist."] or nil
        elseif e.isSolo then
            hint = L["Right-click for more: whisper, invite, hide their listings, report."]
        else
            hint = L["Right-click for more: whisper, request to join, hide their listings, report."]
        end
        if hint then GameTooltip:AddLine(hint, 0.5, 0.5, 0.5, true) end
    end)

    GameTooltip:Show()
    MakeTooltipSolid()
end

function ns.EntryMenu(owner, e)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        ns.Whisper(e.leaderName)
        return
    end
    -- The game's own menu: send message, invite (where allowed), report, report advertisement.
    -- Delisted: nothing to do, as the game offers no menu for one.
    if e.isDelisted then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(e.leaderName or "?")
        if e.isSelf then
            local canEdit = ns.CanEditListing()
            local edit = root:CreateButton(e.listed == false and L["List group"] or (LFG_LIST_EDIT or L["Edit your listing"]),
                function() ns.ShowTab("listing") end)
            edit:SetEnabled(canEdit)
            if e.listed ~= false then
                local unlist = root:CreateButton(LFG_LIST_UNLIST or L["Delist"], function() ns.RemoveListing() end)
                unlist:SetEnabled(canEdit)
            end
            -- Leaders: show the players who'd fill your group's missing roles.
            if IsInGroup() or e.listed then
                local fill = root:CreateButton(L["Fill my group"], function() ns.FillMyGroup() end)
                fill:SetEnabled(ns.InviteBlocker() == nil)
            end
            return
        end
        root:CreateButton(SEND_MESSAGE or L["Whisper"], function() ns.Whisper(e.leaderName) end)
        if e.isSolo then
            local invite = root:CreateButton(GROUP_INVITE or L["Invite"], function() ns.InviteListed(e) end)
            invite:SetEnabled(ns.CanInvite(e))
        else
            root:CreateButton(L["Request to join"], function() ns.RequestToJoin(e) end)
        end
        root:CreateDivider()
        if e.leaderName then
            root:CreateButton(ns.GetNote(e.leaderName) and L["Edit note..."] or L["Add a note..."], function() ns.EditNote(e.leaderName) end)
            root:CreateButton((L["Hide %s's listings"]):format(ShortName(e.leaderName)), function() ns.IgnoreLeader(e.leaderName) end)
        end
        -- Reporting is for the game's listings; a chat post is reported from chat.
        if not e.fromChat then
            root:CreateButton(LFG_LIST_REPORT_GROUP_FOR or L["Report listing"], function() ns.ReportListing(e, false) end)
            root:CreateButton(REPORT_GROUP_FINDER_ADVERTISEMENT or L["Report advertisement"], function() ns.ReportListing(e, true) end)
        end
    end)
end

-- Redraw every filter control from the settings (after a filter setup or Fill my group changed
-- them), then the lists.
function ns.RefreshFilterPanel()
    UpdateToggles()
    for _, b in ipairs(boundControls) do
        local ok, v = pcall(b.get)
        if ok then
            if b.kind == "check" then
                b.widget:SetChecked(v and true or false)
            elseif b.kind == "text" then
                -- The search box: cleared even while you're typing in it (Clear filters).
                local t = v and tostring(v) or ""
                if strtrim(b.widget:GetText() or "") ~= t then b.widget:SetText(t) end
            elseif not b.widget:HasFocus() then
                b.widget:SetText(v and tostring(v) or "")
            end
        end
    end
    local win = _G.SeekerLFGFrame
    if win and win.RefreshClassText then win.RefreshClassText() end
    if ns.UpdateFiltersButton then ns.UpdateFiltersButton() end
    if ns.Render then ns.Render() end
end

-- Shared with the Listing and Who pages, so every page is built from the same parts.
ns.UI = {
    TryCreate = TryCreate, HasAtlas = HasAtlas, Font = Font, Text = Text, Tooltip = Tooltip,
    ClassColor = ClassColor, Hex = Hex, ClassName = ClassName, SetClassIcon = SetClassIcon, ShortName = ShortName,
    Inset = Inset, HeaderBar = HeaderBar, RedButton = RedButton, Check = Check, NumberBox = NumberBox,
    Dropdown = Dropdown, Radio = Radio, Chip = Chip, UpdateToggles = UpdateToggles, IconButton = IconButton,
    ApplyRole = ApplyRole, RoleMarkup = RoleMarkup, AnchorBesideWindow = AnchorBesideWindow, MakeTooltipSolid = MakeTooltipSolid,
    HopsText = HopsText, DungeonIcon = DungeonIcon, FormatAge = FormatAge,
    ROLE_KEYS = ROLE_KEYS, ROLE_NAMES = ROLE_NAMES, TOPBAR_Y = TOPBAR_Y, FILTER_TOP = FILTER_TOP,
    HEADER_H = HEADER_H, SCROLL_W = SCROLL_W, FRAME_W = FRAME_W, FRAME_H = FRAME_H, WHITE = WHITE,
}

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local frame

function ns.Render()
    if not frame or not frame:IsShown() then return end
    ns.UpdateListedState()
    if not frame.pages.browse:IsShown() then return end
    ns.UpdateFiltersButton()
    local groups, players, totalG, totalP, hiddenG, hiddenP = ns.GetFiltered()
    frame.groups:SetData(groups, totalG)
    frame.players:SetData(players, totalP)
    if frame.LayoutPanes then frame.LayoutPanes(#groups, #players) end
    if frame.UpdateLegend then frame.UpdateLegend() end
    -- An empty list says why: searching, failed, or how many your filters hide (with Clear filters).
    local function Empty(pane, hidden, none, some)
        local busy = ns.searching and (SEARCHING or L["Searching..."])
            or ns.searchFailed and (LFG_LIST_SEARCH_FAILED or L["Search failed."])
        local canClear = not busy and (hidden or 0) > 0
        pane.empty:SetText(busy or canClear and some:format(hidden) or none)
        pane.showAll:SetShown(canClear and #(pane.data or {}) == 0)
    end
    -- Invite to fill, when there are players for your open seats.
    local picks = ns.FillPicks and ns.FillPicks(players) or {}
    frame.fillBtn.picks = picks
    if #picks > 0 then
        frame.fillBtn:SetText((L["Invite %d to fill"]):format(#picks))
        frame.fillBtn:SetWidth(frame.fillBtn:GetTextWidth() + 24)
    end
    frame.fillBtn:SetShown(#picks > 0)
    Empty(frame.groups, hiddenG, L["No groups match. Search, or loosen the filters."],
        L["No groups match your filters, which hide %d."])
    Empty(frame.players, hiddenP, L["No players match. Search, or loosen the filters."],
        L["No players match your filters, which hide %d."])
    frame.searchBtn:SetEnabled(not ns.searching)

    ns.SetStatusLine(frame.status, ns.StatusParts(#groups, #players))
end

-- The filters that are on, in a few words each: "Full XP", "Level 20-30", "Needs a Healer".
local function RoleList(set)
    local names = {}
    for _, key in ipairs(ROLE_KEYS) do if set[key] then names[#names + 1] = ROLE_NAMES[key] end end
    return table.concat(names, "/")
end
function ns.FilterSummary()
    local F = ns.db.filters
    local parts = {}
    local function Add(text) parts[#parts + 1] = text end
    if F.xpMode == "strict" then Add(L["Full XP"]) elseif F.xpMode == "lenient" then Add(L["Any XP"]) end
    if F.levelMin and F.levelMax then Add((L["Level %d-%d"]):format(F.levelMin, F.levelMax))
    elseif F.levelMin then Add((L["Level %d+"]):format(F.levelMin))
    elseif F.levelMax then Add((L["Level up to %d"]):format(F.levelMax)) end
    if ns.AnyOn(F.groupNeeds) then Add((L["Groups needing %s"]):format(RoleList(F.groupNeeds))) end
    if ns.AnyOn(F.playerRoles) then Add((L["Players who can %s"]):format(RoleList(F.playerRoles))) end
    local classes = {}
    for _, cls in ipairs(CLASSES) do if F.classes[cls] then classes[#classes + 1] = cls end end
    if #classes == 1 then Add(Hex(ClassColor(classes[1])) .. ClassName(classes[1]) .. "|r")
    elseif #classes > 1 then Add((L["%d classes"]):format(#classes)) end
    if F.hideFull then Add(L["Hide full"]) end
    if F.hideFar then Add(L["Hide far away"]) end
    if F.hideUnknown then Add(L["Hide unknown levels"]) end
    if F.hideOld then Add(L["Hide old listings"]) end
    if F.hideSaved then Add(L["Hide raids I'm saved to"]) end
    if F.text and F.text ~= "" then Add("\"" .. F.text .. "\"") end
    local words = #ns.HiddenWords()
    if words > 0 then Add((words == 1 and L["%d hidden word"] or L["%d hidden words"]):format(words)) end
    local hidden = 0
    for _ in pairs(F.ignoredLeaders) do hidden = hidden + 1 end
    if hidden > 0 then Add((hidden == 1 and L["%d hidden player"] or L["%d hidden players"]):format(hidden)) end
    return parts
end

-- "Filters (3)": how many filters are on; folded away, the line under the top bar names them.
function ns.UpdateFiltersButton()
    if not (frame and frame.filtersBtn) then return end
    local n = #ns.FilterSummary()
    frame.filtersBtn.text:SetText(n > 0 and (L["Filters (%d)"]):format(n) or L["Filters"])
    if frame.UpdateFilterSummary then frame.UpdateFilterSummary() end
end

-- The bottom line: when you last searched (each list's heading counts what's shown); for one dungeon, what it means for
-- your XP; and your Search again key, if you've bound one.
-- The bottom line's parts, in order, each with how much it matters (1 = always shown; higher
-- numbers are dropped first when the line doesn't fit, and the tooltip always has them all).
function ns.StatusParts(numGroups, numPlayers)
    local parts = {}
    local function Add(text, priority) parts[#parts + 1] = { text = text, priority = priority } end
    if ns.pendingSearch then
        Add(L["|cffffd100Click to search|r"], 1)
    elseif ns.searching then
        Add(SEARCHING or L["Searching..."], 1)
    elseif ns.lastResults then
        Add((L["Searched %s ago"]):format(FormatAge(GetTime() - ns.lastResults)), 1)
    elseif numGroups + numPlayers > 0 then
        Add(L["Earlier results"], 1) -- from a search made before Seeker was watching
    else
        Add(L["Not searched yet"], 1)
    end
    if IsInGroup() then
        local n = GetNumGroupMembers()
        Add((L["%s of %d%s"]):format((IsInRaid and IsInRaid()) and L["Raid"] or L["Party"], n,
            UnitIsGroupLeader("player") and L[" (you lead)"] or ""), 3)
    end
    local me = ns.MyXPLevel() -- your party's highest, as the lists judge XP
    local selList = ns.SelectedActivities()
    local sel = selList and #selList == 1 and selList[1]
    local lo, hi
    if sel and not ns.IsRaidActivity(sel) then lo, hi = ns.GetActivityRange(sel) end -- both values ("sel and f()" would keep only the first)
    if lo then
        local note
        local who = IsInGroup() and L["your party"] or L["you"]
        if me > hi + ns.XP_GAP then note = (L["|cffff4d4dno XP for %s here|r"]):format(who)
        elseif me > lo + ns.XP_GAP then note = L["|cffffd133XP from some mobs only|r"]
        else note = (L["|cff55ff55full XP while nobody's above %d|r"]):format(lo + ns.XP_GAP) end
        Add(("%s: %s"):format(ns.GetActivityName(sel), note), 2)
    end
    local key = GetBindingKey and GetBindingKey("SEEKERLFG_SEARCH")
    if key then Add((L["Search again: |cffffd100%s|r"]):format(GetBindingText and GetBindingText(key) or key), 4) end
    return parts
end

local STATUS_SEP = "  ·  "

-- Fit the parts on one line: drop the least important (highest priority number, last first)
-- until it fits, never the ones that always show. The full line is kept for the tooltip.
function ns.SetStatusLine(fs, parts)
    fs.parts = parts
    local shown = {}
    for i, part in ipairs(parts) do shown[i] = part end
    local function Apply()
        local texts = {}
        for _, part in ipairs(shown) do texts[#texts + 1] = part.text end
        fs:SetText(table.concat(texts, STATUS_SEP))
    end
    Apply()
    while fs.IsTruncated and fs:IsTruncated() do
        -- The least important part that may go (priority above 1); the last of equals.
        local worst, worstAt = 1, nil
        for i, part in ipairs(shown) do
            if part.priority > 1 and part.priority >= worst then worst, worstAt = part.priority, i end
        end
        if not worstAt then break end
        table.remove(shown, worstAt)
        Apply()
    end
    fs.trimmed = #shown < #parts
end

local renderPending = false
function ns.QueueRender()
    if renderPending then return end
    renderPending = true
    -- Result updates come in bursts (one event per listing): one redraw for the lot.
    C_Timer.After(0.25, function()
        renderPending = false
        ns.Render()
    end)
end

-- Position is the top-left corner in the window's own units, so it survives scaling.
function ns.SavePosition()
    if not frame then return end
    local left, top = frame:GetLeft(), frame:GetTop()
    if left and top then ns.db.pos = { left, top } end
    ns.db.scale = frame:GetScale()
    local h = frame:GetHeight()
    ns.db.height = (h and h > FRAME_H + 0.5) and h or nil
end

-- The window's height: the game's own (FRAME_H) up to nearly the screen's. It grows downward,
-- keeping its top-left corner where it is, and the lists add cards to fill it.
function ns.SetHeight(h)
    if not frame then return end
    local maxH = UIParent:GetHeight() * UIParent:GetEffectiveScale() / frame:GetEffectiveScale() * 0.95
    h = max(FRAME_H, min(max(FRAME_H, maxH), h or FRAME_H))
    local left, top = frame:GetLeft(), frame:GetTop()
    frame:SetHeight(h)
    if left and top then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
end

-- Scale around the top-left corner, so the window grows down and right instead of jumping.
function ns.SetScale(s)
    if not frame then return end
    s = max(MIN_SCALE, min(MAX_SCALE, s))
    local old = frame:GetScale()
    local left, top = frame:GetLeft(), frame:GetTop()
    frame:SetScale(s)
    if left and top then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / s, top * old / s)
    end
end

function ns.StepScale(delta)
    if not frame then return end
    ns.SetScale(frame:GetScale() + delta * SCALE_STEP)
    ns.SavePosition()
end

local function FitScale()
    return min(1, UIParent:GetWidth() * 0.95 / FRAME_W, UIParent:GetHeight() * 0.9 / FRAME_H)
end

local function PickDefaultCategory()
    local db = ns.db
    local cats = ns.GetCategories()
    for _, c in ipairs(cats) do if c.id == db.categoryID then return end end
    db.categoryID = nil
    ns.ClearActivitySelection()
    for _, c in ipairs(cats) do
        -- The game's Dungeons category is 2 in every language; the name is an English fallback.
        if c.id == 2 or (c.name or ""):lower():find("dungeon") then db.categoryID = c.id break end
    end
    db.categoryID = db.categoryID or (cats[1] and cats[1].id)
end

-- The activity dropdown's text, as the game words it: all, one name, or "N activities".
local function ActivityDropdownText()
    -- Searching your listing: what it's for, as the game's menu shows its activities then (the
    -- category menu already says "Your listing").
    if ns.db.searchSelf then
        local entry = ns.HasListing() and ns.GetListing()
        local ids = entry and entry.activityIDs or {}
        if #ids == 1 then return ns.GetActivityName(ids[1]) end
        if #ids > 1 then return (LFGBROWSE_ACTIVITY_HEADER or L["%d Activities"]):format(#ids) end
        return LFG_SELF_LISTING or L["Your listing"]
    end
    local sel = ns.SelectedActivities()
    if not sel then return LFGBROWSE_ACTIVITY_HEADER_DEFAULT or L["All activities"] end
    if #sel == 1 then return ns.GetActivityName(sel[1]) end
    return (LFGBROWSE_ACTIVITY_HEADER or L["%d Activities"]):format(#sel)
end

local function RefreshDropdowns()
    frame.catDD:Refresh()
    frame.actDD:Refresh()
    local t = ActivityDropdownText()
    if frame.actDD.OverrideText then frame.actDD:OverrideText(t)
    elseif frame.actDD.SetText then frame.actDD:SetText(t) end
end
ns.RefreshDropdowns = function() if frame then RefreshDropdowns() end end

-- Activity lists (Browse's menu and the List yourself page) grouped by XP or the game's groups.
function ns.SetActivityGrouping(mode)
    ns.db.activityGrouping = mode == "game" and "game" or "xp"
    if ns.Listing and ns.Listing.ResetCollapsed then ns.Listing.ResetCollapsed() end
    if ns.RefreshListingPage then ns.RefreshListingPage() end
end

local function AddGrip(f)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -4, 6)
    grip:SetFrameLevel(f:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    -- Dragging makes the window taller (or back down to the game's height), so the lists show more
    -- cards; the width stays, as both lists are laid out for it. Ctrl + mouse wheel scales it.
    local function StartDrag()
        local _, startY = GetCursorPosition()
        startY = startY / f:GetEffectiveScale()
        local startH = f:GetHeight()
        grip:SetScript("OnUpdate", function()
            local _, y = GetCursorPosition()
            ns.SetHeight(startH + (startY - y / f:GetEffectiveScale()))
        end)
    end
    local function EndDrag()
        if grip:GetScript("OnUpdate") then
            grip:SetScript("OnUpdate", nil)
            ns.SavePosition()
        end
    end
    grip:SetScript("OnMouseDown", StartDrag)
    grip:SetScript("OnMouseUp", EndDrag)
    f:HookScript("OnHide", EndDrag)
    Tooltip(grip, L["Drag to resize"], L["Drag down to make the window taller, so the lists show more. Ctrl + mouse wheel over the window scales everything, text included."])

    -- The window's whole bottom edge drags too (the corner grip is small), lit gold while you
    -- point at it.
    local edge = CreateFrame("Frame", nil, f)
    edge:SetPoint("BOTTOMLEFT", 24, 0)
    edge:SetPoint("BOTTOMRIGHT", grip, "BOTTOMLEFT", -4, -6)
    edge:SetHeight(7)
    edge:SetFrameLevel(f:GetFrameLevel() + 20)
    edge:EnableMouse(true)
    local lit = edge:CreateTexture(nil, "OVERLAY")
    lit:SetPoint("LEFT", 0, 1)
    lit:SetPoint("RIGHT", 0, 1)
    lit:SetHeight(2)
    lit:SetColorTexture(1, 0.82, 0, 0.7)
    lit:Hide()
    edge:SetScript("OnMouseDown", StartDrag)
    edge:SetScript("OnMouseUp", EndDrag)
    edge:SetScript("OnEnter", function(self)
        lit:Show()
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText(L["Drag to resize"], 1, 1, 1)
        GameTooltip:AddLine(L["Drag down to make the window taller, so the lists show more."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    edge:SetScript("OnLeave", function()
        lit:Hide()
        GameTooltip_Hide()
    end)
end

local function BuildFilters(f, panel)
    local db = ns.db
    local F = db.filters
    local LM = 12         -- left margin
    local CHIP_X = 96     -- where chips start, after the row labels
    local function Label(text, x, y)
        local fs = Text(panel, "GameFontNormal")
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetText(text)
        return fs
    end

    -- Row 1: level range and XP mode
    Label(L["Level"], LM, -15)
    local minBox = NumberBox(panel, function() return F.levelMin end, function(v) F.levelMin = v; ns.QueueRender() end)
    minBox:SetPoint("TOPLEFT", CHIP_X + 4, -9)
    local to = Text(panel, "GameFontHighlightSmall")
    to:SetPoint("LEFT", minBox, "RIGHT", 4, 0)
    to:SetText(L["to"])
    local maxBox = NumberBox(panel, function() return F.levelMax end, function(v) F.levelMax = v; ns.QueueRender() end)
    maxBox:SetPoint("LEFT", to, "RIGHT", 8, 0)

    local xpLabel = Label(L["XP"], CHIP_X + 112, -15)
    local xpModes = {
        { key = "strict", label = L["Full XP"], tip = L["Only show groups and players where every kill gives you XP: nobody more than 12 levels above the dungeon's lowest mobs."] },
        { key = "lenient", label = L["Any XP"], tip = L["Also show those where only the tougher mobs give XP: nobody more than 12 levels above the dungeon's highest mobs."] },
        { key = "off", label = L["Show all"], tip = L["Don't filter by level."] },
    }
    local prev
    for _, m in ipairs(xpModes) do
        local chip = Chip(panel, 78, 26, m.label, nil, function() return F.xpMode == m.key end,
            function() F.xpMode = m.key end, m.label, m.tip)
        if prev then
            chip:SetPoint("LEFT", prev, "RIGHT", 3, 0)
        else
            chip:SetPoint("LEFT", xpLabel, "RIGHT", 8, 0)
        end
        prev = chip
    end

    -- Rows 2 and 3: role chips
    local function RoleRow(label, y, set, verb, words, extra)
        Label(label, LM, y - 7)
        local p
        for _, key in ipairs(ROLE_KEYS) do
            local chip = Chip(panel, 84, 28, ROLE_NAMES[key], function(tex) ApplyRole(tex, key) end, function() return set[key] end,
                function() set[key] = not set[key] end, ROLE_NAMES[key], verb:format(words[key]))
            if p then chip:SetPoint("LEFT", p, "RIGHT", 3, 0) else chip:SetPoint("TOPLEFT", CHIP_X, y) end
            p = chip
        end
        local c = Check(panel, extra.label, function() return F[extra.key] end,
            function(v) F[extra.key] = v; ns.Render() end, extra.label, extra.tip)
        c:SetPoint("LEFT", p, "RIGHT", 8, 0)
    end
    RoleRow(L["Group needs"], -40, F.groupNeeds, L["Only show groups with room for %s. Pick none to show all."],
        { tank = L["a tank"], healer = L["a healer"], dps = L["DPS"] },
        { key = "hideFull", label = L["Hide full"], tip = L["Hide groups with no open seats."] })
    RoleRow(L["Player can"], -72, F.playerRoles, L["Only show players willing to %s. Pick none to show all."],
        { tank = L["tank"], healer = L["heal"], dps = L["DPS"] },
        { key = "hideFar", label = L["Hide far away"],
          tip = L["Hide players on a different continent from the dungeon they listed, like someone in Kalimdor queued for the Deadmines."] })

    -- Right side: classes, then the two level options
    local DIV_X = 566
    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(0.6, 0.5, 0.3, 0.35)
    divider:SetWidth(1)
    divider:SetPoint("TOPLEFT", DIV_X, -8)
    divider:SetPoint("BOTTOMLEFT", DIV_X, 8)

    local CX = DIV_X + 12
    Label(L["Player class"], CX, -15)
    local function ClassText()
        local picked = {}
        for _, cls in ipairs(CLASSES) do if F.classes[cls] then picked[#picked + 1] = cls end end
        if #picked == 0 then return L["Any class"] end
        if #picked == 1 then return Hex(ClassColor(picked[1])) .. ClassName(picked[1]) .. "|r" end
        return (L["%d classes"]):format(#picked)
    end
    local classDD
    local function RefreshClassText()
        if classDD.OverrideText then classDD:OverrideText(ClassText()) elseif classDD.Refresh then classDD:Refresh() end
    end
    classDD = Dropdown(panel, 190, function(root)
        root:CreateButton(L["Any class"], function()
            wipe(F.classes)
            RefreshClassText()
            ns.Render()
        end)
        for _, cls in ipairs(CLASSES) do
            local atlas = "groupfinder-icon-class-" .. cls:lower()
            local icon = HasAtlas(atlas) and ("|A:%s:16:16|a "):format(atlas) or ""
            root:CreateCheckbox(icon .. Hex(ClassColor(cls)) .. ClassName(cls) .. "|r",
                function() return F.classes[cls] end,
                function()
                    F.classes[cls] = not F.classes[cls] or nil
                    RefreshClassText()
                    ns.QueueRender()
                end)
        end
    end, ClassText)
    classDD:SetPoint("TOPLEFT", CX + 100, -9)
    Tooltip(classDD, L["Player class"], L["Only show players of the classes you tick. None ticked shows every class."])
    RefreshClassText()
    f.classDD, f.RefreshClassText = classDD, RefreshClassText

    local me = Check(panel, L["Count my level"], function() return F.includeSelf end,
        function(v) F.includeSelf = v; ns.Render() end, L["Count my level"],
        L["Include your own level in the XP check, so the colours show what happens if you join."])
    me:SetPoint("TOPLEFT", CX - 2, -40)
    local unk = Check(panel, L["Hide unknown levels"], function() return F.hideUnknown end,
        function(v) F.hideUnknown = v; ns.Render() end, L["Hide unknown levels"],
        L["Hide listings the game reported no level for."])
    unk:SetPoint("TOPLEFT", CX - 2, -72)
end

-- Side tabs, after the game's own (Listing, Browse, Who), in the spellbook's side-tab style.
local TABS = {
    { key = "listing", icon = "Interface\\Icons\\INV_SideTab_GroupFinder_c60", fallback = "Interface\\Icons\\INV_Misc_GroupNeedMore",
      label = function() return ns.HasListing() and (LFG_LIST_EDIT or L["Your listing"]) or (LFG_LIST_TAB_1 or L["List yourself"]) end },
    { key = "browse", icon = "Interface\\Icons\\INV_SideTab_GroupBrowsing_c60", fallback = "Interface\\Icons\\INV_Misc_Spyglass_03",
      label = function() return LFG_LIST_TAB_2 or L["Browse groups"] end },
    { key = "who", icon = "Interface\\Icons\\INV_SideTab_WhoList_c60", fallback = "Interface\\Icons\\INV_Misc_GroupLooking",
      label = function() return LFG_LIST_TAB_3 or WHO or L["Who"] end },
    { key = "people", icon = "Interface\\Icons\\INV_Letter_15", fallback = "Interface\\Icons\\INV_Misc_Note_01",
      label = function() return L["People: whispers while you're listed, and players you've grouped with"] end },
}

-- The game's own side tab (LargeSideTabButtonTemplate), set up as its group finder sets up its
-- tabs (LFGParentFrameRightTabMixin): sized from the "common-sidetab" art, a 30px icon, the
-- first tab 60px down the window's right edge and 2px between tabs.
local function CreateNativeSideTab(f, def, prev)
    local tab = TryCreate("Frame", nil, f, "LargeSideTabButtonTemplate")
    if not (tab and tab.Icon and tab.SetCustomOnMouseUpHandler) then return nil end
    tab.Icon:SetTexture(def.icon)
    if not tab.Icon:GetTexture() then tab.Icon:SetTexture(def.fallback) end
    -- As the game's group finder tabs: the icon fills the tab's interior (fillToInterior, 50px).
    tab.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
    if tab.SetFillToInterior then
        tab:SetFillToInterior(true)
    else
        tab.fillToInterior = true
        tab.Icon:SetSize(50, 50)
    end
    tab.tooltipText = def.label()
    tab:SetCustomOnMouseUpHandler(function(self, button, upInside)
        if button == "LeftButton" and upInside then ns.ShowTab(def.key) end
    end)
    if prev then
        tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2)
    else
        tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -60)
    end
    tab.key, tab.def = def.key, def
    return tab
end

local function CreateSideTabs(f)
    f.tabs = {}
    local prev
    for i, def in ipairs(TABS) do
        local native = CreateNativeSideTab(f, def, prev)
        if native then
            f.tabs[i] = native
            prev = native
        else
        local tab = CreateFrame("CheckButton", nil, f)
        tab:SetSize(36, 36)
        if prev then
            tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -16)
        else
            tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -46)
        end
        local bg = tab:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
        bg:SetSize(64, 64)
        bg:SetPoint("TOPLEFT", -3, 11)
        local icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexture(def.icon)
        if not icon:GetTexture() then icon:SetTexture(def.fallback) end
        icon:SetTexCoord(0.03, 0.97, 0.03, 0.97)
        tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        -- The selected glow must be additive: drawn normally, its black background covers the icon.
        local checked = tab:CreateTexture(nil, "OVERLAY")
        checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        checked:SetBlendMode("ADD")
        checked:SetAllPoints()
        tab:SetCheckedTexture(checked)
        tab:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
            ns.ShowTab(def.key)
        end)
        tab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(def.label(), 1, 1, 1)
            GameTooltip:Show()
        end)
        tab:SetScript("OnLeave", GameTooltip_Hide)
        tab.key = def.key
        f.tabs[i] = tab
        prev = tab
        end
    end
end

-- The People tab's count of whispers you haven't looked at yet, on its side tab.
function ns.UpdatePeopleBadge()
    if not (frame and frame.tabs) then return end
    for _, tab in ipairs(frame.tabs) do
        if tab.key == "people" then
            if not tab.badge then
                tab.badge = tab:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                tab.badge:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -6, 6)
                tab.badge:SetTextColor(1, 0.82, 0)
            end
            local n = ns.InboxUnread and ns.InboxUnread() or 0
            tab.badge:SetText(n > 0 and tostring(n) or "")
        end
    end
end

function ns.ShowTab(key)
    if not frame then ns.Toggle() end
    if not frame.pages[key] then key = "browse" end
    -- Can't use the group finder: only the Who and People tabs (see MayOpen).
    local canUse, reason = ns.CanUseGroupFinder()
    if key ~= "who" and key ~= "people" and not canUse then
        ns.Print(reason)
        key = "who"
    end
    ns.db.tab = key
    for k, page in pairs(frame.pages) do page:SetShown(k == key) end
    for _, tab in ipairs(frame.tabs) do
        tab:SetChecked(tab.key == key)
        if tab.def then tab.tooltipText = tab.def.label() end -- "List yourself" / "Your listing"
    end
    if not frame:IsShown() then frame:Show() end
    if key == "browse" then ns.Render() end
end

-- Listed or not: the eye portrait animates while you're listed (as the game's does), the
-- browse page offers Delist, and the listing page reloads.
function ns.UpdateListedState()
    -- Closed, there's nothing to update: opening the window runs this (raids send roster updates
    -- by the dozen).
    if not (frame and frame:IsShown()) then return end
    local listed = ns.HasListing()
    local eye = frame.eye
    if eye and eye.SetStaticMode and frame.eyeListed ~= listed then
        frame.eyeListed = listed
        pcall(eye.SetStaticMode, eye, not listed)
        if listed then
            pcall(eye.StartInitialAnimation, eye)
        else
            pcall(eye.StopAnimating, eye)
        end
    end
    if frame.delistBtn then frame.delistBtn:SetShown(listed and ns.CanEditListing()) end
    -- Not listed: a way to the List yourself page from Browse, in the Delist button's place.
    if frame.listBtn then frame.listBtn:SetShown(not listed) end
    -- List again beside it, when there's a last listing to repeat.
    if frame.relistBtn then
        frame.relistBtn:SetShown(not listed and ns.CanEditListing() and ns.LastListingText and ns.LastListingText()
            and not ns.RelistMissingKey() and true or false)
    end
    if ns.RefreshListingPage and frame.pages.listing and frame.pages.listing:IsShown() then ns.RefreshListingPage() end
end

local function BuildFrame()
    local db = ns.db
    -- The game's own window title (LFG_TITLE: "Looking For Group").
    local f = CreateShell("SeekerLFGFrame", LFG_TITLE or L["Looking For Group"], "Interface\\LFGFrame\\UI-LFG-PORTRAIT")
    frame = f
    f:SetSize(FRAME_W, max(FRAME_H, db.height or FRAME_H)) -- taller if you've dragged it so
    f:SetFrameStrata("MEDIUM") -- as the game's own windows (the eye's animation layers are MEDIUM)
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        ns.SavePosition()
    end)
    f:SetScale(max(MIN_SCALE, min(MAX_SCALE, db.scale or FitScale())))
    if db.pos then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.pos[1], db.pos[2])
    else
        f:SetPoint("CENTER")
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        if IsControlKeyDown() then ns.StepScale(delta) end
    end)
    AddGrip(f)

    -- The addon's name and version, quietly in the title bar's right-hand side (every tab). In the
    -- template's own title container, where the window title is (so it's drawn above the border).
    local brandParent = f.TitleContainer
    if not brandParent then
        brandParent = CreateFrame("Frame", nil, f)
        brandParent:SetAllPoints()
        brandParent:SetFrameLevel(f:GetFrameLevel() + 30)
    end
    local brand = brandParent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    brand:SetTextColor(0.62, 0.62, 0.62)
    if f.TitleContainer then
        brand:SetPoint("RIGHT", f.TitleContainer, "RIGHT", -26, 0)
    else
        brand:SetPoint("TOPRIGHT", f, "TOPRIGHT", -32, -6)
    end
    brand:SetJustifyH("RIGHT")
    brand:SetText("Seeker LFG" .. (ns.VERSION and ("  v" .. ns.VERSION) or ""))
    f:Hide()
    tinsert(UISpecialFrames, "SeekerLFGFrame")

    -- The game's own LFG eye in the portrait: still, then watching while you're listed.
    local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
    -- Exactly as the game's window makes its portrait (LFGParentFramePortrait): a 64x64
    -- LFGEyeBigTemplate button at HIGH strata, centred 25,-22 from the top-left corner, so it
    -- sits over the portrait ring rather than under it.
    local eye = TryCreate("Button", nil, f, "LFGEyeBigTemplate")
    if eye and eye.SetStaticMode then
        eye:SetFrameStrata("HIGH")
        eye:SetSize(64, 64)
        eye:ClearAllPoints()
        eye:SetPoint("CENTER", f, "TOPLEFT", 25, -22)
        eye:SetScript("OnClick", eye.OnClick)
        eye:SetStaticMode(true)
        eye:Show()
        f.eye = eye
        if portrait then portrait:SetAlpha(0) end -- the eye is the portrait now
    end

    f.pages = {}
    local browse = CreateFrame("Frame", nil, f)
    browse:SetAllPoints()
    f.pages.browse = browse

    -- Cog (all pages): options, like OneCast's, in the window's top-right corner on every tab.
    local cog = CreateFrame("Button", nil, f)
    cog:SetSize(24, 24)
    cog:SetPoint("TOPRIGHT", -16, TOPBAR_Y)
    cog:SetFrameLevel(f:GetFrameLevel() + 10)
    local cogIcon = cog:CreateTexture(nil, "ARTWORK")
    cogIcon:SetAllPoints()
    if HasAtlas("questlog-icon-setting") then
        cogIcon:SetAtlas("questlog-icon-setting")
    else
        cogIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    end
    cog:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    cog:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.ShowOptionsMenu(self)
    end)
    Tooltip(cog, L["Options"], L["Sort, alerts, your messages, hidden players, replacing the game's Looking for Group window, the minimap button and all settings."])

    -- Browse: top bar (category, activities, search)
    local LEFT = 70
    f.catDD = Dropdown(browse, 140, function(root)
        local cats = ns.GetCategories()
        if ns.HasListing() then
            Radio(root, LFG_SELF_LISTING or L["Your listing"], function() return db.searchSelf end, function()
                db.searchSelf = true
                RefreshDropdowns()
                ns.RequestSearch()
            end)
        end
        if #cats == 0 and not ns.HasListing() then
            root:CreateTitle(LFG_TYPE_NONE or L["None available"])
        end
        for _, c in ipairs(cats) do
            Radio(root, c.name, function() return not db.searchSelf and db.categoryID == c.id end, function()
                db.categoryID, db.searchSelf = c.id, false
                ns.ClearActivitySelection()
                RefreshDropdowns()
                ns.RequestSearch()
            end)
        end
    end, function()
        if db.searchSelf then return LFG_SELF_LISTING or L["Your listing"] end
        return ns.GetCategoryName(db.categoryID) or CATEGORY or L["Category"]
    end)
    f.catDD:SetPoint("TOPLEFT", LEFT, TOPBAR_Y)

    -- Activities: sorted into what they'd give you in XP, lowest level first in each, with the level
    -- range in its own right-hand column. Several can be ticked; none ticked means all of them.
    f.actDD = Dropdown(browse, 236, function(root)
        if db.searchSelf or not db.categoryID then
            root:CreateTitle(db.searchSelf and L["Searching your listing's activities"] or L["Pick a category first"])
            return
        end
        local function IsOn(id) return ns.IsActivitySelected(id) end
        local function ToggleActivity(id)
            ns.SetActivitySelected(id, not ns.IsActivitySelected(id))
            RefreshDropdowns()
            ns.QueueRender()
        end

        local sections = ns.ActivitySections(db.categoryID)

        -- What the numbers after a dungeon are, when any are known.
        local anyCounts = false
        for _, id in ipairs(ns.GetFilteredActivities(db.categoryID) or {}) do
            if ns.ActivityCount(id) then anyCounts = true break end
        end
        if anyCounts then root:CreateTitle(L["|cff66bbffgroups|r / players listed at your last search"]) end

        -- Quick picks (not while searching the menu)
        local needle = f.actDD and f.actDD.search or ""
        if needle == "" then
            root:CreateButton(L["All activities"], function()
                ns.ClearActivitySelection()
                RefreshDropdowns()
                ns.Render()
            end)
        end
        if needle == "" and #sections.full > 0 then
            root:CreateButton((L["Every one with full XP for me (%d)"]):format(#sections.full), function()
                ns.ClearActivitySelection()
                for _, id in ipairs(sections.full) do ns.SetActivitySelected(id, true) end
                RefreshDropdowns()
                ns.Render()
            end)
        end

        -- One activity: its name, and its level range right-aligned in its XP section's colour.
        local secByKey = {}
        for _, sec in ipairs(ns.ACTIVITY_SECTIONS) do secByKey[sec.key] = sec end
        local function AddBox(menu, id, indent)
            local sec = secByKey[ns.ActivityXPClass(id)] or secByKey.other
            local name = (indent or "") .. ns.GetActivityName(id)
            if sec.key == "none" then name = "|cff8a8a8a" .. name .. "|r" end
            -- Full XP for you since your last level.
            if ns.newlyFull and ns.newlyFull[id] then name = name .. " |cff55ff55" .. L["new"] .. "|r" end
            -- Listed for it at the last search that covered it: groups / players.
            local g, p = ns.ActivityCount(id)
            if g and g + p > 0 then name = name .. ("  |cff66bbff%d|r|cff808080/|r|cffd0d0d0%d|r"):format(g, p) end
            local lo, hi = ns.GetActivityRange(id)
            local range = lo and (lo == hi and tostring(lo) or ("%d-%d"):format(lo, hi)) or ""
            local box = menu:CreateCheckbox(name, IsOn, ToggleActivity, id)
            if box.AddInitializer and range ~= "" then
                -- The level range right-aligned, as the game's own menus line up a second column.
                box:AddInitializer(function(button)
                    if not button.AttachFontString then
                        if button.fontString then button.fontString:SetText(name .. "  " .. sec.color .. range .. "|r") end
                        return
                    end
                    local right = button:AttachFontString()
                    right:SetFontObject(GameFontHighlightSmall)
                    right:SetHeight(20)
                    right:SetPoint("RIGHT", -2, 0)
                    right:SetJustifyH("RIGHT")
                    right:SetText(sec.color .. range .. "|r")
                    local width = 52 + (button.fontString and button.fontString:GetUnboundedStringWidth() or 120)
                        + right:GetUnboundedStringWidth()
                    return width, 20
                end)
            elseif range ~= "" and box.SetText then
                box:SetText(name .. "  " .. sec.color .. range .. "|r")
            end
        end

        -- Searching: just the matches, under their XP headings.
        if needle ~= "" then
            local any = false
            for _, sec in ipairs(ns.ACTIVITY_SECTIONS) do
                local titled = false
                for _, id in ipairs(sections[sec.key]) do
                    if ns.ActivityMatches(id, needle) then
                        if not titled then root:CreateTitle(sec.title) end
                        titled, any = true, true
                        AddBox(root, id)
                    end
                end
            end
            if not any then root:CreateTitle(L["No activities match that."]) end
            return
        end

        if db.activityGrouping == "game" then
            -- The game's own activity groups, as its menu: free-standing activities, then a box per
            -- group that ticks (or clears) all of it. With several groups each has a submenu; with
            -- one, its activities are indented under it.
            local grouped = ns.GetGroupedActivities(db.categoryID)
            local named = 0
            for _, g in ipairs(grouped) do if g.groupID ~= 0 and g.name then named = named + 1 end end
            root:CreateDivider()
            for _, g in ipairs(grouped) do
                if g.groupID == 0 or not g.name then
                    for _, id in ipairs(g.activities) do AddBox(root, id) end
                else
                    local function AnyOn()
                        for _, id in ipairs(g.activities) do if ns.IsActivitySelected(id) then return true end end
                        return false
                    end
                    local groupBox = root:CreateCheckbox(g.name, AnyOn, function()
                        local on = not AnyOn()
                        for _, id in ipairs(g.activities) do ns.SetActivitySelected(id, on) end
                        RefreshDropdowns()
                        ns.QueueRender()
                    end)
                    local parent, indent = groupBox, nil
                    if named <= 1 then parent, indent = root, "    " end
                    for _, id in ipairs(g.activities) do AddBox(parent, id, indent) end
                end
            end
        else
            for _, sec in ipairs(ns.ACTIVITY_SECTIONS) do
                local list = sections[sec.key]
                if #list > 0 then
                    root:CreateDivider()
                    root:CreateTitle(sec.title)
                    for _, id in ipairs(list) do AddBox(root, id) end
                end
            end
        end

        -- How this list (and the List yourself page) is grouped.
        root:CreateDivider()
        local by = root:CreateButton(L["Group activities by"])
        for _, mode in ipairs({ { "xp", L["What they'd give you in XP"] }, { "game", L["The game's own groups"] } }) do
            by:CreateRadio(mode[2], function() return db.activityGrouping == mode[1] end, function()
                ns.SetActivityGrouping(mode[1])
                return MenuResponse and MenuResponse.Refresh
            end)
        end
    end, ActivityDropdownText)
    f.actDD:SetPoint("LEFT", f.catDD, "RIGHT", 6, 0)
    MenuSearch(f.actDD, "SeekerLFGMenuSearch", function() return not db.searchSelf and db.categoryID ~= nil end)

    -- Search Again, built exactly as the game's (its browse page's RefreshButton): a square button
    -- with the blue refresh arrow, which nudges down while pressed.
    local search = CreateFrame("Button", nil, browse)
    search:SetSize(32, 32)
    search:SetPoint("LEFT", f.actDD, "RIGHT", 9, 0)
    search:SetNormalTexture("Interface\\Buttons\\UI-SquareButton-Up")
    search:SetPushedTexture("Interface\\Buttons\\UI-SquareButton-Down")
    search:SetDisabledTexture("Interface\\Buttons\\UI-SquareButton-Disabled")
    search:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    search.Icon = search:CreateTexture(nil, "ARTWORK", nil, 5)
    search.Icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    search.Icon:SetSize(16, 16)
    search.Icon:SetPoint("CENTER", -1, 0)
    search:SetScript("OnMouseDown", function(self) self.Icon:SetPoint("CENTER", self, "CENTER", -2, -1) end)
    search:SetScript("OnMouseUp", function(self) self.Icon:SetPoint("CENTER", self, "CENTER", -1, 0) end)
    search:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(LFG_LIST_SEARCH_AGAIN or L["Search Again"], 1, 1, 1)
        GameTooltip:Show()
    end)
    search:SetScript("OnLeave", GameTooltip_Hide)
    search:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if ns.DoSearch() then ns.Render() end
    end)
    f.searchBtn = search

    -- Delist, as the game's browse page offers while you're listed.
    f.delistBtn = RedButton(browse, LFG_LIST_UNLIST or L["Delist"], 76, 24)
    f.delistBtn:SetPoint("LEFT", f.searchBtn, "RIGHT", 6, 0)
    f.delistBtn:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.RemoveListing()
    end)
    Tooltip(f.delistBtn, LFG_LIST_UNLIST or L["Delist"], L["Take your listing off the group finder."])
    f.delistBtn:Hide()

    -- List yourself, in the same place while you're not listed: the eye side tab is easy to miss.
    f.listBtn = RedButton(browse, LFG_LIST_TAB_1 or L["List yourself"], 100, 24)
    f.listBtn:SetPoint("LEFT", f.searchBtn, "RIGHT", 6, 0)
    f.listBtn:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if ns.Listing and ns.Listing.PrefillFromBrowse then ns.Listing.PrefillFromBrowse() end
        ns.ShowTab("listing")
    end)
    Tooltip(f.listBtn, LFG_LIST_TAB_1 or L["List yourself"], L["List yourself or your group, starting with the category and activities you're browsing. (The eye tab on the right opens it too, as you left it.)"])

    -- List again beside it: your last listing in one click (Listing.lua remembers it).
    local again = RedButton(browse, L["List again"], 76, 24)
    again:SetPoint("LEFT", f.listBtn, "RIGHT", 4, 0)
    again:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.Relist()
    end)
    again:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText((L["List again: %s"]):format(ns.LastListingText() or "?"), 1, 1, 1)
        local last = ns.LastListing()
        if last and last.generalPlaystyle and GetGeneralPlaystyleString then
            local ok, text = pcall(GetGeneralPlaystyleString, last.generalPlaystyle)
            if ok and text then GameTooltip:AddLine(text, 0.8, 0.8, 0.8) end
        end
        GameTooltip:AddLine(L["List yourself as you were last time, with the same playstyle and voice chat, in one click."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    again:SetScript("OnLeave", GameTooltip_Hide)
    again:Hide()
    f.relistBtn = again

    -- Filter panel: folds away to give the lists the window's height, as the game's finder has
    -- no filter panel at all. The Filters button shows how many filters are on.
    local panel = Inset(browse)
    panel:SetPoint("TOPLEFT", 4, -FILTER_TOP)
    panel:SetPoint("TOPRIGHT", -6, -FILTER_TOP)
    panel:SetHeight(FILTER_H)
    BuildFilters(f, panel)
    f.filterPanel = panel

    -- Search the results by text: in the filter panel (right of Count my level), so the top bar
    -- has room for the dropdowns and buttons.
    local find = TryCreate("EditBox", "SeekerLFGFindBox", panel, "SearchBoxTemplate")
        or CreateFrame("EditBox", "SeekerLFGFindBox", panel, "InputBoxTemplate")
    find:SetSize(150, 24)
    find:SetAutoFocus(false)
    find:SetPoint("TOPRIGHT", -14, -42)
    find:SetText(db.filters.text or "")
    -- Cleared with the other filters (Clear filters), as the panel's controls are.
    boundControls[#boundControls + 1] = { kind = "text", widget = find, get = function() return db.filters.text end }
    local old = Check(panel, L["Hide old listings"], function() return db.filters.hideOld end,
        function(v) db.filters.hideOld = v; ns.Render() end, L["Hide old listings"],
        (L["Hide listings up for %d minutes or more: their players have often moved on or logged off. Cards mark them \"old\"."]):format(math.floor((ns.OLD_AFTER or 1200) / 60)))
    old:SetPoint("TOPLEFT", find, "BOTTOMLEFT", -8, -4)
    find:HookScript("OnTextChanged", function(self)
        local t = strtrim(self:GetText() or "")
        if t ~= db.filters.text then
            db.filters.text = t
            ns.QueueRender()
        end
    end)
    find:SetScript("OnEnterPressed", find.ClearFocus)
    if find.Instructions then
        find.Instructions:SetText(L["Filter results"])
        find.Instructions:SetWordWrap(false)
        find.Instructions:SetMaxLines(1)
    end
    Tooltip(find, SEARCH or L["Search"], L["Filter the lists by name, class, zone or dungeon."])

    -- Folded away, the filters that are on still show, on a line under the top bar: click it for
    -- the panel, or Clear to turn them off.
    local summary = CreateFrame("Button", nil, browse)
    summary:SetPoint("TOPLEFT", 8, -FILTER_TOP)
    summary:SetPoint("TOPRIGHT", -10, -FILTER_TOP)
    summary:SetHeight(SUMMARY_H)
    summary.clear = RedButton(summary, L["Clear"], 60, 18, true)
    summary.clear:SetPoint("RIGHT", 0, 0)
    summary.clear:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.ClearFilters()
    end)
    Tooltip(summary.clear, L["Clear filters"], L["Turn off the XP, level, role, class and hide filters and clear the search text. Players and words you've hidden stay hidden."])
    summary.text = Text(summary, "GameFontHighlightSmall")
    summary.text:SetPoint("LEFT", 6, 0)
    summary.text:SetPoint("RIGHT", summary.clear, "LEFT", -10, 0)
    summary.text:SetJustifyH("LEFT")
    summary.text:SetWordWrap(false)
    summary:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        db.filtersOpen = true
        ns.LayoutBrowse()
    end)
    summary:SetScript("OnEnter", function(self)
        summary.text:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["Filters on"], 1, 1, 1)
        for _, part in ipairs(ns.FilterSummary()) do GameTooltip:AddLine(part, 0.9, 0.9, 0.9) end
        GameTooltip:AddLine(L["Click to show the filters."], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    summary:SetScript("OnLeave", function()
        summary.text:SetTextColor(0.8, 0.8, 0.8)
        GameTooltip_Hide()
    end)
    summary.text:SetTextColor(0.8, 0.8, 0.8)
    summary:Hide()

    local lists = Inset(browse)
    f.lists = lists
    f.filtersBtn = Chip(browse, 88, 26, L["Filters"], nil, function() return db.filtersOpen end, function()
        db.filtersOpen = not db.filtersOpen
        ns.LayoutBrowse()
    end, L["Filters"], L["Show or hide the filters: XP, level, roles, class and distance. They stay on while hidden."])
    f.filtersBtn:SetPoint("RIGHT", cog, "LEFT", -6, 0)
    -- The summary line (shown only while the panel is folded away and a filter is on), and the
    -- lists below whichever of the two shows.
    function f.UpdateFilterSummary()
        local parts = (not db.filtersOpen) and ns.FilterSummary() or {}
        local show = #parts > 0
        if show then
            summary.text:SetText("|cffffd100" .. L["Filters on:"] .. "|r  " .. table.concat(parts, "  ·  "))
        end
        summary:SetShown(show)
        local top = db.filtersOpen and LISTS_TOP_OPEN or show and (LISTS_TOP_CLOSED + SUMMARY_H + 2) or LISTS_TOP_CLOSED
        if lists.top ~= top then
            lists.top = top
            lists:ClearAllPoints()
            lists:SetPoint("TOPLEFT", 4, -top)
            lists:SetPoint("BOTTOMRIGHT", -6, LISTS_BOTTOM)
            -- The lists' new height is known on the next frame: redraw them then.
            C_Timer.After(0, function()
                if f.groups then f.groups:Refresh() end
                if f.players then f.players:Refresh() end
            end)
        end
    end
    ns.LayoutBrowse = function()
        panel:SetShown(db.filtersOpen and true or false)
        f.UpdateFilterSummary()
        ns.UpdateFiltersButton()
    end
    -- Players usually outnumber groups and carry more text (dungeon, zone, roles): 45/55.
    local panesW = FRAME_W - 10 - 2 * EDGE - GAP
    local groupsW = floor(panesW * 0.45)
    local playersW = panesW - groupsW

    f.groups = CreatePane(lists, {
        title = LFG_LIST_CATEGORY_GROUPS or L["Groups"],
        emptyText = L["No groups match. Search, or loosen the filters."],
        buildRow = BuildGroupRow,
        populate = PopulateGroup,
    })
    f.groups:SetPoint("TOPLEFT", EDGE, -EDGE)
    f.groups:SetPoint("BOTTOMLEFT", EDGE, EDGE)
    f.groups:SetWidth(groupsW)

    f.players = CreatePane(lists, {
        title = LFG_LIST_CATEGORY_SOLO_PLAYERS or L["Players"],
        emptyText = L["No players match. Search, or loosen the filters."],
        buildRow = BuildPlayerRow,
        populate = PopulatePlayer,
    })
    f.players:SetPoint("TOPRIGHT", -EDGE, -EDGE)
    f.players:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
    f.players:SetWidth(playersW)

    -- Invite to fill: the players at the top of the list who'd fill your open seats, in one go
    -- (after a confirmation listing them).
    f.fillBtn = RedButton(f.players.header, "", 130, 20, true)
    f.fillBtn:SetPoint("RIGHT", -10, -3)
    f.fillBtn:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.ConfirmFill(self.picks)
    end)
    f.fillBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Invite to fill"], 1, 1, 1)
        GameTooltip:AddLine(L["Invites the players at the top of this list who'd fill your open seats (scarce roles first, full XP, not already asked), each with your invite message. You're asked first."], nil, nil, nil, true)
        for _, p in ipairs(self.picks or {}) do GameTooltip:AddLine(ns.FillPickText(p), 0.6, 1, 0.6) end
        GameTooltip:Show()
    end)
    f.fillBtn:SetScript("OnLeave", GameTooltip_Hide)
    f.fillBtn:Hide()

    -- When one list is empty and the other isn't, the empty one shrinks to a narrow column (its
    -- "nothing here" message) and the other takes the room: no half-empty window.
    local NARROW = 200
    function f.LayoutPanes(numGroups, numPlayers)
        local gw, pw = groupsW, playersW
        if numGroups == 0 and numPlayers > 0 then
            gw, pw = NARROW, panesW - NARROW
        elseif numPlayers == 0 and numGroups > 0 then
            gw, pw = panesW - NARROW, NARROW
        end
        if f.groups:GetWidth() ~= gw then f.groups:SetWidth(gw) end
        if f.players:GetWidth() ~= pw then f.players:SetWidth(pw) end
        f.groups.empty:SetWidth(gw - 20)
        f.players.empty:SetWidth(pw - 20)
    end

    -- Bottom bar: status left, colour key right
    local legend = Text(browse, "GameFontHighlightSmall")
    legend:SetPoint("BOTTOMRIGHT", -24, 8)
    local function key(k)
        local c = XP_COLORS[k]
        local mark = XPMark(k, 12)
        return ("|T%s:9:9:0:0:8:8:0:8:0:8:%d:%d:%d|t %s%s"):format(WHITE,
            floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255), mark ~= "" and (mark .. " ") or "", XP_LABELS[k])
    end
    -- Redrawn on every render, as the XP symbols option changes it.
    function f.UpdateLegend()
        legend:SetText(("%s   %s   %s   %s"):format(key("safe"), key("partial"), key("none"), key("unknown")))
    end
    f.UpdateLegend()

    f.status = Text(browse, "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 14, 8)
    f.status:SetPoint("RIGHT", legend, "LEFT", -16, 0)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(false)
    -- Hover the bottom line for all of it, one part per line (parts it had no room for included).
    local statusHit = CreateFrame("Frame", nil, browse)
    statusHit:SetAllPoints(f.status)
    statusHit:EnableMouse(true)
    statusHit:SetScript("OnEnter", function(self)
        local parts = f.status.parts
        if not parts or #parts == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Status"], 1, 1, 1)
        for _, part in ipairs(parts) do GameTooltip:AddLine(part.text, 0.9, 0.9, 0.9, true) end
        GameTooltip:Show()
    end)
    statusHit:SetScript("OnLeave", GameTooltip_Hide)

    ns.LayoutBrowse()
    browse:SetScript("OnShow", function()
        PickDefaultCategory()
        RefreshDropdowns()
        UpdateToggles()
    end)

    -- The other pages
    for _, key in ipairs({ "listing", "who", "people" }) do
        local page = CreateFrame("Frame", nil, f)
        page:SetAllPoints()
        page:Hide()
        f.pages[key] = page
    end
    if ns.BuildListingPage then ns.BuildListingPage(f, f.pages.listing) end
    if ns.BuildWhoPage then ns.BuildWhoPage(f, f.pages.who) end
    if ns.BuildPeoplePage then ns.BuildPeoplePage(f, f.pages.people) end

    CreateSideTabs(f)
    ns.UpdatePeopleBadge()
    -- The side tabs hang off the window's right edge: keep them on screen too, not just the window.
    local tabW = (f.tabs[1] and f.tabs[1]:GetWidth()) or 0
    if tabW <= 0 then tabW = 50 end
    if f.SetClampRectInsets then f:SetClampRectInsets(0, tabW, 0, 0) end

    -- Every click in the window is input, so it can run the next member lookup as well, except on
    -- what searches: the game allows one search or /who per click, and the search comes first.
    for _, b in ipairs({ f.catDD, f.actDD, f.searchBtn }) do b.seekerPump = true end
    HookPump(f)

    -- Key presses while the window is open are input too, so walking, turning or any key binding
    -- keeps member lookups going without clicking. A frame that hears every key and passes it on
    -- (it only listens once passing on is confirmed, so it can never swallow a key; that setting
    -- can't be changed in combat, so it's armed out of combat).
    local keys = CreateFrame("Frame", nil, f)
    keys:SetScript("OnKeyDown", function() ns.OnInput(true) end)
    function f.ArmKeys()
        if keys.armed or (InCombatLockdown and InCombatLockdown()) then return end
        if not (keys.SetPropagateKeyboardInput and keys.EnableKeyboard) then return end
        local ok = pcall(keys.SetPropagateKeyboardInput, keys, true)
        if ok and (not keys.GetPropagateKeyboardInput or keys:GetPropagateKeyboardInput()) then
            keys:EnableKeyboard(true)
            keys.armed = true
        end
    end
    f.ArmKeys()

    f:HookScript("OnShow", function()
        if f.statusTicker then f.statusTicker:Cancel() end
        f.statusTicker = C_Timer.NewTicker(15, function() if f:IsShown() then ns.Render() end end)
    end)
    f:HookScript("OnHide", function()
        if f.statusTicker then f.statusTicker:Cancel() f.statusTicker = nil end
    end)
    -- Hooked, not set: SetScript would drop the hooks above (the status ticker, ending a drag).
    f:HookScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        if RequestRaidInfo then RequestRaidInfo() end -- lockouts, for the cards
        ns.ShowTab(db.tab or "browse")
        ns.UpdateListedState()
    end)
    f:HookScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
    end)
end

-- The game won't open its Looking for Group window when you can't use the group finder (below
-- the level it needs, for example); nor does Seeker, except for the Who tab, which /who results
-- open whatever your level. True if the window may open on this tab.
local function MayOpen(tab)
    if tab == "who" or tab == "people" then return true end
    local canUse, reason = ns.CanUseGroupFinder()
    if not canUse then ns.Print(reason) end
    return canUse
end

function ns.Toggle()
    if not frame then BuildFrame() end
    if not frame:IsShown() and not MayOpen(ns.db.tab) then return end
    frame:SetShown(not frame:IsShown())
end

function ns.Show(tab)
    if not frame then BuildFrame() end
    if not frame:IsShown() and not MayOpen(tab or ns.db.tab) then return end
    if tab then ns.db.tab = tab end
    if frame:IsShown() then
        if tab then ns.ShowTab(tab) end
    else
        frame:Show()
    end
end

function ns.IsShown()
    return frame and frame:IsShown()
end

---------------------------------------------------------------------------
-- Launcher button on the Blizzard LFG window (best effort; frame names vary by client)
---------------------------------------------------------------------------
-- The game's top-level Looking for Group windows (the Classic-style one, and the modern one).
-- Some load on demand, so this runs again on every ADDON_LOADED.
local NATIVE_FRAMES = { "LFGParentFrame", "PVEFrame" }
local hooked = {}
ns.nativeFound = {}

local function HideNative(host)
    -- Hide on the next frame: hiding inside the game's own show call can confuse its panel manager.
    host:SetAlpha(0)
    C_Timer.After(0, function()
        if InCombatLockdown() or not HideUIPanel then
            host:Hide()
        else
            HideUIPanel(host)
        end
        host:SetAlpha(1)
    end)
end

local function TryAttachLauncher()
    for _, name in ipairs(NATIVE_FRAMES) do
        local host = _G[name]
        if host and not hooked[name] and host.GetObjectType then
            hooked[name] = true
            ns.nativeFound[#ns.nativeFound + 1] = name
            -- A way back from the game's window to ours.
            local b = RedButton(host, L["Seeker"], 100, 22)
            b:SetPoint("TOPRIGHT", host, "TOPRIGHT", -30, -2)
            b:SetFrameLevel(host:GetFrameLevel() + 20)
            b:SetScript("OnClick", function()
                HideNative(host)
                if not frame or not frame:IsShown() then ns.Toggle() end
            end)
            host:HookScript("OnShow", function(self)
                if not ns.db or ns.allowNative then return end
                -- Who results for our Who tab: the game pops its own window open to show them
                -- (it does that for every /who that goes to the interface). Keep them in ours.
                if ns.silentWhoUntil and GetTime() < ns.silentWhoUntil then
                    HideNative(self) -- a quiet member lookup: no window
                    return
                end
                if ns.whoUntil and GetTime() < ns.whoUntil then
                    HideNative(self)
                    ns.Show("who")
                    if ns.KeepWhoInUI then C_Timer.After(0.05, ns.KeepWhoInUI) end
                    return
                end
                -- Replace mode: whatever opens the game's window opens (or closes) ours instead.
                if not ns.db.replaceNative or IsShiftKeyDown() then return end
                HideNative(self)
                local nativeTab = self.selectedTab
                if nativeTab == 3 then
                    ns.Show("who") -- /who results the game wanted to show
                elseif ns.IsShown() then
                    frame:Hide()
                else
                    ns.Show()
                end
            end)
        end
    end
end
ns.TryAttachLauncher = TryAttachLauncher

-- Open the game's own window, past replace mode.
function ns.OpenNative()
    ns.LoadNativeFinder()
    TryAttachLauncher()
    local name = ns.nativeFound[1]
    local host = name and _G[name]
    ns.allowNative = true
    if LFGVanilla_ToggleFrame and name == "LFGParentFrame" then
        LFGVanilla_ToggleFrame()
    elseif PVEFrame_ToggleFrame and name == "PVEFrame" then
        PVEFrame_ToggleFrame()
    elseif host then
        if ShowUIPanel then ShowUIPanel(host) else host:Show() end
    else
        ns.Print(L["Couldn't find the game's Looking for Group window."])
    end
    -- The panel manager may show it a moment later, so let it through briefly.
    C_Timer.After(0.5, function() ns.allowNative = false end)
end

function ns.SetReplaceNative(on)
    ns.db.replaceNative = on and true or false
    TryAttachLauncher()
    if on then
        ns.Print(L["Seeker now opens in place of the game's Looking for Group window. Hold Shift to get the game's one."])
    else
        ns.Print(L["The game's Looking for Group window is back to normal."])
    end
end

-- Options menu: the minimap button's right-click and the cog in the window.
function ns.ShowOptionsMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Seeker LFG")
        -- While you're listed: edit or delist, as the game's minimap eye offers.
        if ns.HasListing() then
            local canEdit = ns.CanEditListing()
            local edit = root:CreateButton(LFG_LIST_EDIT or L["Edit listing"], function() ns.Show("listing") end)
            edit:SetEnabled(canEdit)
            local unlist = root:CreateButton(LFG_LIST_UNLIST or L["Delist"], function() ns.RemoveListing() end)
            unlist:SetEnabled(canEdit)
            root:CreateDivider()
        end
        -- The game's own option (a CVar shared with its window).
        root:CreateCheckbox(LFG_LIST_IGNORE_SUGGESTED_LEVEL or L["Show all level ranges"],
            function() return ns.IgnoringLevelRanges() end,
            function() ns.SetIgnoreLevelRanges(not ns.IgnoringLevelRanges()) end)
        root:CreateCheckbox(L["Replace the game's Looking for Group window"],
            function() return ns.db.replaceNative end,
            function() ns.SetReplaceNative(not ns.db.replaceNative) end)
        if ns.HasWhisperMessenger() then
            root:CreateCheckbox(L["Whisper with Whisper Messenger"],
                function() return ns.db.useWhisperMessenger ~= false end,
                function() ns.db.useWhisperMessenger = ns.db.useWhisperMessenger == false end)
        end
        root:CreateCheckbox(L["Show minimap button"],
            function() return ns.db.minimapButton ~= false end,
            function() ns.SetMinimapButton(ns.db.minimapButton == false) end)
        root:CreateDivider()
        root:CreateButton(L["Open the game's Looking for Group window"], function() ns.OpenNative() end)
        local sort = root:CreateButton(L["Sort"])
        for _, m in ipairs(ns.SORT_MODES) do
            sort:CreateRadio(m.label, function() return ns.db.sortMode == m.key end, function()
                ns.db.sortMode = m.key
                ns.Render()
            end)
        end
        sort:CreateDivider()
        sort:CreateCheckbox(L["Grey out listings outside the picked activities"],
            function() return ns.db.filters.greyOutsidePick end, function()
                ns.db.filters.greyOutsidePick = not ns.db.filters.greyOutsidePick
                ns.Render()
            end)
        sort:CreateCheckbox(L["Grey out groups for raids I'm saved to"],
            function() return ns.db.filters.greySaved end, function()
                ns.db.filters.greySaved = not ns.db.filters.greySaved
                ns.Render()
            end)
        sort:CreateCheckbox(L["Hide groups for raids I'm saved to"],
            function() return ns.db.filters.hideSaved end, function()
                ns.db.filters.hideSaved = not ns.db.filters.hideSaved
                ns.Render()
            end)
        root:CreateCheckbox(L["Show XP as symbols too"], function() return ns.db.xpMarks end, function()
            ns.db.xpMarks = not ns.db.xpMarks
            ns.Render()
        end)
        root:CreateCheckbox(L["Light up the seat I'd fill"], function() return ns.db.markMySeat ~= false end, function()
            ns.db.markMySeat = ns.db.markMySeat == false
            ns.Render()
        end)
        root:CreateCheckbox(L["Show how many zones away"], function() return ns.db.zoneHops ~= false end, function()
            ns.db.zoneHops = ns.db.zoneHops == false
            ns.Render()
        end)
        root:CreateCheckbox(L["Compact cards"], function() return ns.db.compactCards end, function()
            ns.db.compactCards = not ns.db.compactCards
            ns.Render()
        end)
        local by = root:CreateButton(L["Group activities by"])
        for _, mode in ipairs({ { "xp", L["What they'd give you in XP"] }, { "game", L["The game's own groups"] } }) do
            by:CreateRadio(mode[2], function() return ns.db.activityGrouping == mode[1] end, function()
                ns.SetActivityGrouping(mode[1])
            end)
        end
        local alerts = root:CreateButton(L["Alerts"])
        local A = ns.db.alerts
        alerts:CreateCheckbox(L["Tell me about new matches"], function() return A.enabled end, function() A.enabled = not A.enabled end)
        alerts:CreateRadio(L["Only roles I need: players for my party, or groups with room for me"],
            function() return A.mode ~= "all" end, function() A.mode = "roles" end)
        alerts:CreateRadio(L["Anything new that passes my filters"], function() return A.mode == "all" end, function() A.mode = "all" end)
        alerts:CreateCheckbox(L["Only ones with full XP"], function() return A.fullXPOnly end, function() A.fullXPOnly = not A.fullXPOnly end)
        alerts:CreateCheckbox(L["Play a sound"], function() return A.sound end, function() A.sound = not A.sound end)
        alerts:CreateCheckbox(L["Flash the game's icon"], function() return A.flash end, function() A.flash = not A.flash end)
        -- Hidden: leaders you've hidden (click one to show them again), the game's ignore list,
        -- and words that hide a listing (set in the options page).
        local hidden = root:CreateButton(L["Hidden"])
        local F = ns.db.filters
        hidden:CreateCheckbox(L["Hide players on my ignore list"], function() return F.hideIgnored end, function()
            F.hideIgnored = not F.hideIgnored
            ns.Render()
        end)
        local words = ns.HiddenWords()
        hidden:CreateButton(#words > 0 and (L["Hidden words (%d)..."]):format(#words) or L["Hidden words..."], function() ns.OpenSettings() end)
        local ignored = ns.IgnoredLeaders()
        if #ignored > 0 then
            hidden:CreateDivider()
            hidden:CreateTitle(L["Click to show again"])
            for _, key in ipairs(ignored) do
                hidden:CreateButton(key, function() ns.UnignoreLeader(key) end)
            end
            hidden:CreateButton(L["Show everyone again"], function()
                wipe(F.ignoredLeaders)
                ns.Render()
            end)
        end
        -- Chat: groups and players looking in chat channels (Chat.lua).
        local C = ns.db.chat
        local chat = root:CreateButton(L["Chat posts"])
        chat:CreateCheckbox(L["Show groups and players looking in chat"], function() return C.enabled end, function()
            C.enabled = not C.enabled
            ns.Render()
        end)
        chat:CreateCheckbox(L["Only the LookingForGroup channel"], function() return C.lfgChannelOnly end, function()
            C.lfgChannelOnly = not C.lfgChannelOnly
        end)
        chat:CreateCheckbox(L["Tell me about new ones"], function() return C.alerts end, function() C.alerts = not C.alerts end)
        if ns.AddSetupsMenu then ns.AddSetupsMenu(root) end
        root:CreateCheckbox(L["Keep results fresh"], function() return ns.db.autoRefresh end, function()
            ns.db.autoRefresh = not ns.db.autoRefresh
        end)
        root:CreateCheckbox(L["Collect whispers while I'm listed"], function() return ns.db.whisperInbox ~= false end, function()
            ns.db.whisperInbox = ns.db.whisperInbox == false
        end)
        if IsInGroup() or ns.HasListing() then
            local fill = root:CreateButton(L["Fill my group"], function() ns.FillMyGroup() end)
            fill:SetEnabled(ns.InviteBlocker() == nil)
        end
        root:CreateButton(L["Messages..."], function() ns.ShowMessages() end)
        root:CreateButton(L["All settings..."], function() ns.OpenSettings() end)
        root:CreateButton(L["Reset window position and size"], function() SlashCmdList.SEEKERLFG("reset") end)
    end)
end

---------------------------------------------------------------------------
-- Events / slash
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED",
    "LFG_LIST_UPDATE_SEARCH_RESULTS", "LFG_LIST_SEARCH_FAILED", "PLAYER_LEVEL_UP",
    "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_SHOW_SEARCH", "LFG_LIST_AVAILABILITY_UPDATE",
    "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "CVAR_UPDATE", "REPORT_PLAYER_RESULT", "PLAYER_REGEN_ENABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            ns.InitDB()
            local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
            ns.VERSION = getMeta and getMeta(ADDON, "Version")
        end
        TryAttachLauncher()
    elseif event == "PLAYER_LOGIN" then
        TryAttachLauncher()
        ns.SetupMinimapButton()
        -- The game's group finder (its description box, its window), loaded once you're in.
        C_Timer.After(2, function()
            if ns.LoadNativeFinder() then TryAttachLauncher() end
        end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Logged in (or reloaded) in combat: load the game's group finder now that it's over.
        if not _G.LFGListingComment and ns.LoadNativeFinder() then TryAttachLauncher() end
        if frame and frame.ArmKeys then frame.ArmKeys() end -- built in combat: listen for keys now
    elseif event == "LFG_LIST_SEARCH_FAILED" then
        ns.searching, ns.searchFailed = false, true
        ns.Render()
    elseif event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then
        -- Seeker's own search if one is waiting for its answer, else one the game made.
        local key = ns.searching and ns.lastSearchKey or "other"
        if ns.searching then pcall(ns.RecordActivityCounts, ns.lastSearchActs) end
        ns.searching, ns.searchFailed = false, false
        ns.lastResults = GetTime()
        ns.CheckNewMatches(key)
        ns.Render()
    elseif event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
        -- As the game does: a new listing (or an update you made) plays the queue sound and
        -- switches to browsing your listing's activities. The game's own finder runs that search.
        local createdNew = arg1
        if ns.HasListing() then
            if createdNew or ns.pendingListingUpdate then
                PlaySound(SOUNDKIT.PVP_ENTER_QUEUE)
                ns.db.searchSelf = true
                if ns.IsShown() then ns.ShowTab("browse") ns.RefreshDropdowns() end
                -- Search your listing's activities. The game's own group finder does that itself
                -- when it's loaded (Seeker loads it), and its results show here. If it couldn't be
                -- loaded, Search Again lights up and the next click runs it (a search needs one).
                if createdNew and not _G.LFGBrowseFrame then ns.RequestSearch() end
            end
        else
            if ns.pendingListingUpdate then PlaySound(SOUNDKIT.LFG_DENIED) end
            ns.db.searchSelf = false
            ns.RefreshDropdowns()
        end
        ns.pendingListingUpdate = false
        ns.UpdateListedState()
        ns.QueueRender()
    elseif event == "LFG_LIST_SHOW_SEARCH" then
        -- The game asking to show a search (from a link, for example): show it in ours.
        local activityIDs, showAllLevels = arg1, arg2
        if showAllLevels then ns.SetIgnoreLevelRanges(true) end
        if type(activityIDs) == "table" and activityIDs[1] then
            local a = ns.GetActivity(activityIDs[1])
            if a then
                ns.db.categoryID, ns.db.searchSelf = a.categoryID, false
                ns.ClearActivitySelection()
                for _, id in ipairs(activityIDs) do
                    local ai = ns.GetActivity(id)
                    if ai and ai.categoryID == a.categoryID then ns.SetActivitySelected(id, true) end
                end
            end
        end
        if ns.db.replaceNative then ns.Show("browse") end
        ns.RefreshDropdowns()
        ns.QueueRender()
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_LEADER_CHANGED" or event == "LFG_LIST_AVAILABILITY_UPDATE" then
        ns.UpdateListedState()
        ns.QueueRender()
    elseif event == "CVAR_UPDATE" then
        if arg1 == "disableSuggestedLevelActivityFilter" then
            ns.RefreshDropdowns()
            if ns.RefreshListingPage then ns.RefreshListingPage(true) end
        end
    else
        ns.QueueRender()
    end
end)

SLASH_SEEKERLFG1 = "/seeker"
SLASH_SEEKERLFG2 = "/slfg"
SLASH_SEEKERLFG3 = "/gscope" -- the old name, still works
-- Every command, for /seeker help (and the README).
local COMMANDS = {
    { "", L["open or close the window"] },
    { "messages", L["your Request to join and invite messages"] },
    { "settings", L["the options page"] },
    { "replace", L["switch replacing the game's Looking for Group window on or off"] },
    { "blizzard", L["open the game's own Looking for Group window"] },
    { "minimap", L["show or hide the minimap button"] },
    { "reset", L["reset the window's position and size"] },
    { "ignore <name>", L["hide a player's listings"] },
    { "unignore <name>", L["show a hidden player's listings again"] },
    { "ignored", L["list the players you've hidden"] },
    { "hidewords <a, b>", L["hide listings whose title or note has any of these words (empty clears)"] },
    { "fill", L["leaders: show the players who'd fill your group's missing roles"] },
    { "relist", L["list yourself again as you were last time"] },
    { "post", L["post your listing in the LookingForGroup channel"] },
    { "ready", L["where your party is, for its dungeon"] },
    { "whispers", L["the whispers you've had while listed (People tab)"] },
    { "grouped", L["the players you've grouped with (People tab)"] },
    { "setup [name]", L["switch to a saved filter setup (no name lists them)"] },
    { "setup save <name>", L["save your current filters as a setup"] },
    { "note <name> [text]", L["your note on a player (no text removes it)"] },
    { "chattest <message>", L["show how Seeker reads a chat message (for bug reports)"] },
    { "selftest", L["check everything Seeker relies on in the game (\"selftest all\" lists every check)"] },
    { "debug", L["print what the game's group finder reports, for bug reports"] },
    { "help", L["this list"] },
}

local function PrintHelp()
    ns.Print(L["commands (/seeker or /slfg):"])
    for _, c in ipairs(COMMANDS) do
        print(("  |cffffd100/seeker%s|r  %s"):format(c[1] ~= "" and (" " .. c[1]) or "", c[2]))
    end
end

SlashCmdList.SEEKERLFG = function(raw)
    raw = (raw or ""):match("^%s*(.-)%s*$")
    local msg = raw:lower()
    -- Commands that take a name or words keep what you typed as you typed it.
    local cmd, rest = raw:match("^(%S+)%s*(.*)$")
    cmd = cmd and cmd:lower()
    if cmd == "ignore" or cmd == "unignore" then
        if rest == "" then
            ns.Print((L["Usage: /seeker %s <name>"]):format(cmd))
        elseif cmd == "ignore" then
            ns.IgnoreLeader(rest)
        elseif ns.UnignoreLeader(rest) then
            ns.Print((L["%s's listings are shown again."]):format(rest))
        else
            ns.Print((L["%s isn't hidden."]):format(rest))
        end
        return
    elseif cmd == "fill" then
        ns.FillMyGroup()
        return
    elseif cmd == "setup" or cmd == "setups" then
        local sub, name = rest:match("^(%S+)%s*(.*)$")
        if sub and sub:lower() == "save" and name ~= "" then
            ns.SaveSetup(name)
        elseif sub and sub:lower() == "delete" and name ~= "" then
            ns.DeleteSetup(name)
        elseif rest ~= "" then
            ns.ApplySetup(rest)
        else
            local names = ns.SetupNames()
            ns.Print(#names > 0 and (L["Filter setups: %s"]):format(table.concat(names, ", "))
                or L["No filter setups yet. /seeker setup save <name> saves your current filters."])
        end
        return
    elseif cmd == "note" then
        -- By first name: the character's own name (the surname, if typed, is part of the note's name).
        local name, text = rest:match("^(%S+)%s*(.*)$")
        if not name then
            ns.Print((L["Usage: /seeker %s <name>"]):format("note"))
        elseif text == "" then
            ns.SetNote(name, "")
            ns.Print((L["Removed your note on %s."]):format(name))
        else
            ns.SetNote(name, text)
            ns.Print((L["Noted on %s: %s"]):format(name, text))
        end
        return
    elseif cmd == "chattest" then
        if rest ~= "" and ns.TestChatMessage then ns.TestChatMessage(rest) end
        return
    elseif cmd == "hidewords" then
        ns.db.filters.hideWords = rest
        local words = ns.HiddenWords()
        ns.Print(#words > 0 and (L["Hiding listings that mention: %s"]):format(table.concat(words, ", "))
            or L["No longer hiding listings by word."])
        ns.Render()
        return
    end
    if msg == "" then
        ns.Toggle()
    elseif msg == "help" or msg == "?" then
        PrintHelp()
    elseif msg == "ignored" then
        local list = ns.IgnoredLeaders()
        ns.Print(#list > 0 and (L["Hidden players: %s"]):format(table.concat(list, ", "))
            or L["You haven't hidden anyone. Right-click a listing > Hide to hide a player."])
    elseif msg == "debug" then
        ns.DebugDump()
    elseif msg == "minimap" then
        ns.SetMinimapButton(ns.db.minimapButton == false)
    elseif msg == "messages" then
        ns.ShowMessages()
    elseif msg == "whispers" or msg == "people" then
        ns.ShowPeople("whispers")
    elseif msg == "grouped" then
        ns.ShowPeople("grouped")
    elseif msg == "relist" then
        ns.Relist()
    elseif msg == "post" then
        ns.PostToChat()
    elseif msg == "ready" then
        ns.ShowReady()
    elseif msg:match("^selftest") or msg:match("^test") then
        ns.SelfTest(msg:match("all") and "all" or nil)
    elseif msg == "settings" or msg == "options" then
        ns.OpenSettings()
    elseif msg == "replace" then
        ns.SetReplaceNative(not ns.db.replaceNative)
    elseif msg == "blizzard" then
        ns.OpenNative()
    elseif msg == "reset" then
        ns.db.pos, ns.db.scale, ns.db.height = nil, nil, nil
        if frame then
            frame:SetScale(FitScale())
            frame:SetHeight(FRAME_H)
            frame:ClearAllPoints()
            frame:SetPoint("CENTER")
        end
        ns.Print(L["Window position and size reset."])
    else
        ns.Print((L["Unknown command \"%s\". /seeker help lists them all."]):format(raw))
    end
end

function SeekerLFG_OnAddonCompartmentClick()
    ns.Toggle()
end

-- Keybindings (Bindings.xml). A key press counts as a click, so it can run a search even with the
-- window closed; new matches are announced in chat.
BINDING_NAME_SEEKERLFG_TOGGLE = L["Open or close Seeker LFG"]
BINDING_NAME_SEEKERLFG_SEARCH = L["Search again (announces new matches)"]

function SeekerLFG_BindingToggle()
    ns.Toggle()
    if ns.IsShown() then ns.OnInput(true) end -- the key press can refresh stale results
end

BINDING_NAME_SEEKERLFG_RELIST = L["List again (as last time)"]
function SeekerLFG_BindingRelist()
    ns.Relist()
end

function SeekerLFG_BindingSearch()
    -- The same default the window picks (Dungeons, if it's there).
    if ns.db and not ns.db.searchSelf then PickDefaultCategory() end
    if ns.DoSearch() then ns.Render() end
end

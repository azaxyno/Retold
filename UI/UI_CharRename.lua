local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- "Was this character renamed?" (1.2, B4). One small window: the older
-- names on this account that hold books or companions (click one), what
-- would come along, and two answers. "Yes, this was me" moves the old
-- name to this character (ns.MoveCharacter, Core/CharRename.lua); "No",
-- the X and Escape move nothing. Opened by the note at login (once per
-- character, its "No" is for good) or by hand from Options > General.
-- The self-check notes what the game really showed ("rename window").
-- =========================================================
local MAX_ROWS = 6
local ROW_H = 40

local R = { rows = {}, list = {}, picked = nil, asked = false, moved = false }
UI.charRename = R

local f = CreateFrame("Frame", "RetoldCharRenameFrame", UIParent, UI.BACKDROP)
ns.WatchFrame(f, "rename window")
f:SetSize(520, 440)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
f:SetFrameStrata("DIALOG")
UI.Movable(f)
f:Hide()
R.frame = f
local ribbon = UI.BindInLeather(f, "window")
local BIND = UI.BIND_LOOK or { border = 10, hang = 20 }
local B = BIND.border
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldCharRenameFrame") end

local closeX = UI.CloseButton(f)
closeX:SetPoint("TOPRIGHT", -(B + 6), -(B + 6))
closeX:SetScript("OnClick", function() f:Hide() end)

local pane = CreateFrame("Frame", nil, f)
pane:SetPoint("TOPLEFT", B, -(B + BIND.hang))
pane:SetPoint("BOTTOMRIGHT", -B, B)

local function Text(parent, font)
    local t = UI.Label(parent, "", font or "GameFontHighlightSmall")
    t:SetJustifyH("LEFT")
    return t
end

local intro = Text(pane)
intro:SetPoint("TOPLEFT", 14, -10)
intro:SetPoint("RIGHT", -40, 0)

local listBg = CreateFrame("Frame", nil, pane, UI.BACKDROP)
listBg:SetPoint("TOPLEFT", 10, -58)
listBg:SetPoint("RIGHT", -10, 0)
listBg:SetHeight(MAX_ROWS * ROW_H + 8)
UI.ApplyPanelLook(listBg)
local empty = UI.Label(listBg, "|cff9aa5b4No older name with books or companions is waiting on this account.|r", "GameFontHighlightSmall")
empty:SetPoint("CENTER")

local preview = Text(pane)
preview:SetPoint("TOPLEFT", listBg, "BOTTOMLEFT", 4, -10)
preview:SetPoint("RIGHT", -14, 0)

local result = Text(pane)
result:SetPoint("BOTTOMLEFT", 14, 56)
result:SetPoint("RIGHT", -200, 0)

local yes = UI.CreateSleekButton(pane, 170, 34, "Yes, this was me", "gold")
yes:SetPoint("BOTTOMRIGHT", -12, 12)
local no = UI.CreateSleekButton(pane, 90, 24, "No", "tool")
no:SetPoint("RIGHT", yes, "LEFT", -10, 0)
no:SetScript("OnClick", function() f:Hide() end)

local function ClassWord(file)
    if type(file) ~= "string" or file == "" then return nil end
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or nil
    local w = names and ns.SafeStr(names[file]) or nil
    return w or (file:sub(1, 1):upper() .. file:sub(2):lower())
end

local function Plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-- "12 books, 30 adventures in the Journal, 8 companions, ..."
function R.Words(p)
    local t = {}
    if p.books > 0 then t[#t + 1] = Plural(p.books, "book", "books") end
    if p.runs > 0 then t[#t + 1] = Plural(p.runs, "adventure in the Journal", "adventures in the Journal") end
    if p.companions > 0 then t[#t + 1] = Plural(p.companions, "companion", "companions") end
    if p.receipts > 0 then t[#t + 1] = Plural(p.receipts, "evening together", "evenings together") end
    if p.memories > 0 then t[#t + 1] = "memories of " .. Plural(p.memories, "book", "books") end
    if p.sets > 0 then t[#t + 1] = Plural(p.sets, "set in progress", "sets in progress") end
    if p.seasons > 0 then t[#t + 1] = Plural(p.seasons, "season of the same road", "seasons of the same road") end
    return table.concat(t, ", ")
end

local function Who(c)
    local bits = {}
    if c.level then bits[#bits + 1] = "level " .. c.level end
    local cw = ClassWord(c.class)
    if cw then bits[#bits + 1] = cw:lower() end
    local s = "|cffffd100" .. tostring(c.name) .. "|r"
    if #bits > 0 then s = s .. "  |cffd8dee9" .. table.concat(bits, " ") .. "|r" end
    if c.sure then s = s .. "  |cff9fd08a(the game knows it as this character)|r" end
    return s
end

local Refresh

local function Row(i)
    local r = R.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, listBg)
    r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", -4, 0)
    r:SetHeight(ROW_H - 2)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints(r)
    r.bg:SetTexture(UI.SOLID_TEX)
    r.top = Text(r, "GameFontHighlight")
    r.top:SetPoint("TOPLEFT", 8, -4)
    r.top:SetPoint("RIGHT", -8, 0)
    r.top:SetWordWrap(false)
    r.sub = Text(r)
    r.sub:SetPoint("TOPLEFT", r.top, "BOTTOMLEFT", 0, -2)
    r.sub:SetPoint("RIGHT", -8, 0)
    r.sub:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if self.cand then R.picked = self.cand Refresh() end
    end)
    R.rows[i] = r
    return r
end

Refresh = function()
    for i = 1, math.max(#R.rows, math.min(#R.list, MAX_ROWS)) do
        local c = R.list[i]
        if c and i <= MAX_ROWS then
            local r = Row(i)
            r.cand = c
            r.top:SetText(Who(c))
            local b = c.preview.books
            r.sub:SetText("|cff9aa5b4" .. Plural(b, "book", "books") .. ", " .. Plural(c.preview.companions, "companion", "companions") .. "|r")
            local on = R.picked == c
            r.bg:SetVertexColor(0.55, 0.38, 0.12, on and 0.35 or 0.08)
            r:Show()
        elseif R.rows[i] then
            R.rows[i].cand = nil
            R.rows[i]:Hide()
        end
    end
    empty:SetShown(#R.list == 0)
    local c = R.picked
    if c and not R.moved then
        preview:SetText("|cff3b2a14Comes along to this character: " .. R.Words(c.preview) .. ".|r\n\n" ..
            "|cff5a4630Nothing written in them changes: the old name stays in the old books as it was lived, and they count as this character's. " ..
            "If that name is ever played again, its own things go back to it.|r")
        yes:Enable()
    else
        preview:SetText(#R.list > 0 and not R.moved and "|cff5a4630Pick the name this character had before.|r" or "")
        yes:Disable()
    end
end

yes:SetScript("OnClick", function()
    local c = R.picked
    if not c then return end
    local ok, why = ns.MoveCharacter(c.key)
    if ok then
        R.moved = true
        R.list = {}
        R.picked = nil
        result:SetText("|cff3b6b2aDone. " .. tostring(c.name) .. "'s books and companions are this character's now.|r")
        if UI.SetStatus then UI.SetStatus("Moved to this character: " .. R.Words(why) .. ".", "good") end
        if ns.SelfCheckNote then ns.SelfCheckNote("rename window answer", c.sure and "yes (guid)" or "yes (chosen)") end
    else
        result:SetText("|cffb03a2e" .. tostring(why) .. "|r")
    end
    Refresh()
end)

-- (Escape, the X and No: nothing moves; the question at login is never
-- asked again)
f:SetScript("OnHide", function()
    if R.asked and not R.moved then
        local cs = ns.CharState and ns.CharState()
        if cs then cs.renameAsked = "no" end
        if ns.SelfCheckNote then ns.SelfCheckNote("rename window answer", "no") end
    end
    R.asked = false
end)

-- What the game really drew, for the self-check after a logout
local function LogLooks()
    if not ns.SelfCheckNote then return end
    local shown = 0
    for _, r in ipairs(R.rows) do if r:IsShown() then shown = shown + 1 end end
    ns.SelfCheckNote("rename window", string.format("shown %s, %dx%d, rows %d of %d, picked %s, yes %s",
        tostring(f:IsShown()), math.floor((f:GetWidth() or 0) + 0.5), math.floor((f:GetHeight() or 0) + 0.5), shown, #R.list,
        R.picked and (R.picked.sure and "guid" or (R.picked.fits and "fits" or "chosen")) or "none",
        yes:IsEnabled() and "on" or "off"))
end

-- opts.list: the names to offer (else every older name); opts.asked: the
-- question at login opened it
function UI.OpenRename(opts)
    opts = type(opts) == "table" and opts or {}
    R.list = type(opts.list) == "table" and opts.list or ns.RenameCandidates(true)
    R.picked = nil
    for _, c in ipairs(R.list) do if c.sure or (c.fits and #R.list == 1) then R.picked = c break end end
    R.asked = opts.asked and true or false
    R.moved = false
    result:SetText("")
    if ribbon then ribbon:SetTitle("A new name?") end
    intro:SetText("|cff3b2a14Was this character renamed? Pick the name it had before, and its books, companions, memories and set progress " ..
        "come along. Nothing changes until you say yes.|r")
    Refresh()
    f:Show()
    f:Raise()
    if C_Timer and C_Timer.After then C_Timer.After(0.5, LogLooks) else LogLooks() end
end

ns.Listen("openRename", function(opts) UI.OpenRename(opts) end)

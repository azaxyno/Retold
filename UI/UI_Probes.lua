local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- PROBES (0.8.1). A few seconds after login, Retold asks this
-- client, out of sight, what the rebuild of its look can lean on, and
-- writes the answers into the self-check (RetoldDB.selfCheck,
-- "found") and one line of the debug log. Nothing is shown or played.
--
--  * frames: the game's own frame templates (the gold dialog frame,
--    the panel buttons, the round close button, the scroll bar, the
--    dropdown, the tooltip border), made once on a hidden test frame;
--  * atlases and files: the game's own pictures of those frames and of
--    parchment, looked up by name;
--  * turn: whether text can run along a spine (FontString SetRotation,
--    or a Rotation animation held on it);
--  * bend: whether a texture's corners can be moved (SetVertexOffset),
--    for a page that bends in code;
--  * sounds: which of the game's sound names exist (none is played);
--  * fonts: whether the book's own type loaded.
-- The answers are read after a play session; later parts use what was
-- found and fall back to our own art for the rest.
-- =========================================================
local P = {}
UI.probes = P

-- each template with the kind of frame it is built on (a button
-- template made on a plain frame throws in its own OnLoad)
P.TEMPLATES = {
    goldDialog = { "DialogBorderTemplate", "Frame" },
    darkDialog = { "DialogBorderDarkTemplate", "Frame" },
    portraitFrame = { "ButtonFrameTemplate", "Frame" },
    panelButton = { "UIPanelButtonTemplate", "Button" },
    closeButton = { "UIPanelCloseButton", "Button" },
    scrollFrame = { "UIPanelScrollFrameTemplate", "ScrollFrame" },
    scrollBar = { "MinimalScrollBar", "EventFrame" },
    dropdownOld = { "UIDropDownMenuTemplate", "Frame" },
    dropdown = { "WowStyle1DropdownTemplate", "DropdownButton" },
    tooltipBorder = { "TooltipBackdropTemplate", "Frame" },
    insetFrame = { "InsetFrameTemplate", "Frame" },
}
P.ATLASES = {
    "RedButton-Exit", "RedButton-Exit-Pressed", "128-RedButton-UP", "128-RedButton-Pressed",
    "QuestBG-Parchment", "QuestDetailsBackgrounds", "questlog-parchment", "UI-Frame-DiamondMetal-Header",
    "Options_InnerFrame", "minimal-scrollbar-thumb-top", "common-dropdown-a-button",
    "UI-Achievement-Parchment", "Professions-Recipe-Parchment",
}
P.FILES = {
    goldBorder = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
    dialogBorder = "Interface\\DialogFrame\\UI-DialogBox-Border",
    panelButtonUp = "Interface\\Buttons\\UI-Panel-Button-Up",
    closeButtonUp = "Interface\\Buttons\\UI-Panel-MinimizeButton-Up",
    tooltipBorder = "Interface\\Tooltips\\UI-Tooltip-Border",
    stationery = "Interface\\Stationery\\StationeryTest1",
    questParchment = "Interface\\QuestFrame\\UI-QuestLog-BookIcon",
    itemTextParchment = "Interface\\ItemTextFrame\\ItemText-Stone-TopLeft",
}
P.SOUNDS = {
    "IG_ABILITY_PAGE_TURN", "IG_SPELLBOOK_OPEN", "IG_SPELLBOOK_CLOSE", "IG_QUEST_LOG_OPEN",
    "IG_QUEST_LIST_OPEN", "IG_QUEST_LIST_COMPLETE", "IG_BACKPACK_OPEN", "IG_CHARACTER_INFO_TAB",
    "U_CHAT_SCROLL_BUTTON", "LOOT_WINDOW_COIN_SOUND", "PUT_DOWN_SMALL_CHAIN", "UI_EPICLOOT_TOAST",
    "TELL_MESSAGE", "GS_TITLE_OPTION_OK", "IG_MAINMENU_OPEN",
}

-- Runs every probe; returns the answers ({ key = true / false / text })
function P.Run()
    local found = {}
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 100, -100)
    holder:Hide()
    -- frame templates
    -- (asked by name where the client can, so nothing is built; else
    -- built once on the kind of frame the template is for)
    local info = C_XMLUtil and C_XMLUtil.GetTemplateInfo
    for key, t in pairs(P.TEMPLATES) do
        local template, kind = t[1], t[2]
        if info then
            local ok, res = pcall(info, template)
            found["template " .. key] = (ok and res ~= nil) and true or false
        else
            local ok, f = pcall(CreateFrame, kind, nil, holder, template)
            found["template " .. key] = (ok and f) and true or false
            if ok and f and f.Hide then f:Hide() end
        end
    end
    -- atlases
    local getAtlas = C_Texture and C_Texture.GetAtlasInfo
    for _, name in ipairs(P.ATLASES) do
        local ok, info = false, nil
        if getAtlas then ok, info = pcall(getAtlas, name) end
        found["atlas " .. name] = (ok and info ~= nil) and true or false
    end
    -- files (the game's own pictures)
    local tex = holder:CreateTexture(nil, "ARTWORK")
    for key, file in pairs(P.FILES) do
        local ok, res = pcall(tex.SetTexture, tex, file)
        local id = tex.GetTextureFileID and select(2, pcall(tex.GetTextureFileID, tex)) or nil
        found["file " .. key] = (ok and res ~= false and (id == nil or (tonumber(id) or 0) > 0)) and true or false
    end
    -- a texture whose corners move (a page bending in code)
    local bend = false
    if tex.SetVertexOffset then
        local ok = pcall(tex.SetVertexOffset, tex, 1, 4, -4)
        if ok and tex.GetVertexOffset then
            local okG, x, y = pcall(tex.GetVertexOffset, tex, 1)
            bend = okG and x == 4 and y == -4 or (okG and "unread") or false
        else
            bend = ok and "set, unread" or false
        end
        pcall(tex.SetVertexOffset, tex, 1, 0, 0)
    end
    found["bend SetVertexOffset"] = bend
    found["clip SetClipsChildren"] = holder.SetClipsChildren and true or false
    -- text that runs along a spine: a FontString turned a quarter
    -- (SetRotation, read back when the client can), else a Rotation
    -- animation held on the text; without either the spine title falls
    -- back to two short lines
    local turn = false
    local fs = holder.CreateFontString and UI.BookText(holder, "OVERLAY", "body", 12)
    if fs and fs.SetRotation then
        pcall(fs.SetText, fs, "Spine")
        local ok = pcall(fs.SetRotation, fs, math.pi / 2)
        if ok and fs.GetRotation then
            local okG, r = pcall(fs.GetRotation, fs)
            r = okG and tonumber(ns.SafeNum(r)) or nil
            turn = (r and math.abs(r - math.pi / 2) < 0.01) or (okG and "set, reads " .. tostring(r)) or "set, unread"
        else
            turn = ok and "set, unread" or false
        end
    end
    found["turn text SetRotation"] = turn
    local anim = false
    if fs and fs.CreateAnimationGroup then
        local okA, ag = pcall(fs.CreateAnimationGroup, fs)
        if okA and ag then
            local okR, rot = pcall(ag.CreateAnimation, ag, "Rotation")
            anim = (okR and rot and rot.SetDegrees) and true or false
        end
    end
    found["turn text animation"] = anim
    -- sounds that exist by name (none is played)
    local have = {}
    for _, name in ipairs(P.SOUNDS) do
        if SOUNDKIT and SOUNDKIT[name] then have[#have + 1] = name end
    end
    found["sounds"] = #have > 0 and table.concat(have, ", ") or "none"
    found["sound PlaySoundFile"] = PlaySoundFile and true or false
    -- the book's own type
    for kind in pairs(UI.BOOK_THEME.fonts) do
        -- (each face on a text of its own)
        local fs = holder:CreateFontString(nil, "OVERLAY")
        UI.BookFont(fs, kind, 14)
        found["font " .. kind] = not UI.BookFontRefused(kind)
    end
    return found
end

-- (1.1.0a) probed after the world has been entered, not at login: the game
-- takes the book's faces a moment after that, and a probe at login read
-- "false" and logged "refused at first" for every face, every time
local probed = false
ns.On("PLAYER_ENTERING_WORLD", function()
    if probed then return end
    probed = true
    local function Go()
        local ok, found = pcall(P.Run)
        if not ok then
            ns.Debug("info", "UI probes failed: " .. tostring(found))
            return
        end
        if ns.SelfCheckNote then ns.SelfCheckNote("probes", found) end
        local yes, no = {}, {}
        for k, v in pairs(found) do
            if v == false then no[#no + 1] = k else yes[#yes + 1] = k end
        end
        table.sort(no)
        ns.Debug("info", string.format("UI probes: %d found, missing: %s", #yes, #no > 0 and table.concat(no, ", ") or "none"))
    end
    if C_Timer and C_Timer.After then C_Timer.After(3, Go) else Go() end
end)

-- =========================================================
-- PLAY PROBES (1.1.0a test builds only). While the author plays,
-- Retold writes down what this client does at a campfire, on a flight
-- and while typing, into the self-check ("found", key "play") so a
-- later feature can lean on facts instead of guesses. Debug log only:
-- nothing is shown, played or said in chat.
--
--  * V1 new buffs on the player seen out of combat (name and spell
--    id): a minute at a campfire names its buff; UNIT_AURA seen;
--  * V2 rest: PLAYER_UPDATE_RESTING and IsResting;
--  * V3 flight: UnitOnTaxi and PLAYER_CONTROL_LOST / GAINED brackets;
--  * V5 IsEquippedItem and the item count for a worn item;
--  * V6 the chat edit box readable while typing;
--  * V7 which of the game's windows exist, UnitExists("npc");
--  * V9 the mouse functions a hover area needs;
--  * V10 (1.4) the game's own named points of each zone walked
--    (C_AreaPoiInfo: name, x, y), so the static table of place names on
--    the zone maps (Features/Way/WayLabels.lua) can be seeded from the
--    game itself, never typed from memory.
-- (V4, a clickable chat link, would put a line in chat, so it is not
-- probed here; V8 is a look and is judged by eye.)
-- =========================================================
local PLAY_WINDOWS = {
    "MerchantFrame", "GossipFrame", "QuestFrame", "MailFrame", "BankFrame", "AuctionHouseFrame", "AuctionFrame",
    "ClassTrainerFrame", "TradeFrame", "LootFrame", "WorldMapFrame", "GameMenuFrame", "CinematicFrame", "MovieFrame",
    "TaxiFrame", "ItemTextFrame", "ChatFrame1EditBox",
}
local PLAY_CAP = 40
local POI_MAPS, POI_PER_MAP = 20, 40

-- V10: the named points the game gives for the map the player stands on,
-- kept as "name@x,y" (thousandths) under play.areaPois[mapId]
function P.AreaPois(play)
    play.areaPois = type(play.areaPois) == "table" and play.areaPois or {}
    local api = C_AreaPoiInfo
    if not (api and type(api.GetAreaPOIForMap) == "function" and type(api.GetAreaPOIInfo) == "function") then
        play.areaPoiApi = "missing"
        return
    end
    if not (C_Map and C_Map.GetBestMapForUnit) then play.areaPoiApi = "no map" return end
    local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = okM and ns.SafeNum(map) or nil
    if not map then play.areaPoiApi = "no map" return end
    local maps = 0
    for _ in pairs(play.areaPois) do maps = maps + 1 end
    if play.areaPois[map] or maps >= POI_MAPS then return end
    local okI, ids = pcall(api.GetAreaPOIForMap, map)
    local rows = {}
    for _, id in ipairs(okI and type(ids) == "table" and ids or {}) do
        if #rows >= POI_PER_MAP then break end
        local okP, info = pcall(api.GetAreaPOIInfo, map, id)
        if okP and type(info) == "table" then
            local name = ns.SafeStr(info.name) or "?"
            local pos, x, y = info.position, nil, nil
            if type(pos) == "table" then
                x, y = pos.x, pos.y
                if pos.GetXY then
                    local okXY, a, b = pcall(pos.GetXY, pos)
                    if okXY then x, y = a, b end
                end
            end
            x, y = ns.SafeNum(x), ns.SafeNum(y)
            rows[#rows + 1] = (name:gsub("[@;|]", "")) .. "@" .. (x and math.floor(x * 1000 + 0.5) or "?") .. "," .. (y and math.floor(y * 1000 + 0.5) or "?")
        end
    end
    play.areaPoiApi = "yes"
    play.areaPois[map] = #rows > 0 and table.concat(rows, ";") or "none"
end

function P.PlayRun(play)
    local started = GetTime and GetTime() or 0
    local function Note(text)
        local list = play.timeline
        if #list >= PLAY_CAP then return end
        list[#list + 1] = string.format("%.0fs %s", (GetTime and GetTime() or 0) - started, text)
    end
    local function Flag(fn, ...)
        if not fn then return "missing" end
        local ok, v = pcall(fn, ...)
        if not ok then return "error" end
        if ns.IsSecret and ns.IsSecret(v) then return "secret" end
        return tostring(v)
    end
    local function InCombat()
        return UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player")) or false
    end

    -- V1: every helpful aura, by spell id
    local function Scan()
        local seen, readable = {}, false
        local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
        if not get then play.auraApi = "missing"; return seen end
        for i = 1, 60 do
            local ok, data = pcall(get, "player", i, "HELPFUL")
            if not ok then play.auraApi = "error"; break end
            if not data then break end
            readable = true
            local id = ns.SafeNum(ns.SafeField(data, "spellId"))
            if id then seen[id] = ns.SafeStr(ns.SafeField(data, "name")) or "?" end
        end
        play.auraApi = readable and "readable" or (play.auraApi or "no auras")
        return seen
    end
    local known
    local function Baseline()
        known = Scan()
        Note("buff baseline taken")
    end
    ns.On("UNIT_AURA", function(_, unit)
        if unit ~= "player" or not known then return end
        play.unitAuraFires = (play.unitAuraFires or 0) + 1
        if InCombat() then return end
        local now = Scan()
        for id, name in pairs(now) do
            if not known[id] then
                known[id] = name
                local entry = name .. "#" .. id
                play.newBuffs[#play.newBuffs + 1] = entry
                Note("new buff " .. entry)
                if #play.newBuffs > PLAY_CAP then table.remove(play.newBuffs, 1) end
            end
        end
    end)

    -- V2
    ns.On("PLAYER_UPDATE_RESTING", function()
        play.restingEvents = (play.restingEvents or 0) + 1
        Note("PLAYER_UPDATE_RESTING IsResting=" .. Flag(IsResting))
    end)

    -- V3
    ns.On("PLAYER_CONTROL_LOST", function()
        Note("PLAYER_CONTROL_LOST taxi=" .. Flag(UnitOnTaxi, "player"))
        if C_Timer and C_Timer.After then
            C_Timer.After(1.5, function() Note("1.5s after control lost: taxi=" .. Flag(UnitOnTaxi, "player")) end)
        end
    end)
    ns.On("PLAYER_CONTROL_GAINED", function()
        Note("PLAYER_CONTROL_GAINED taxi=" .. Flag(UnitOnTaxi, "player"))
    end)

    -- V5: a worn item (the main hand, else the chest)
    local function Gear()
        local id
        for _, slot in ipairs({ 16, 5, 1 }) do
            local ok, v = pcall(GetInventoryItemID, "player", slot)
            v = ok and ns.SafeNum(v) or nil
            if v then id = v break end
        end
        play.itemId = id or "none worn"
        if not id then return end
        play.isEquippedItem = Flag(IsEquippedItem, id)
        play.itemCount = Flag(C_Item and C_Item.GetItemCount, id, true)
        play.itemCountOld = Flag(GetItemCount, id, true)
    end

    -- V6: the chat edit box while typing
    if hooksecurefunc and ChatEdit_ActivateChat then
        hooksecurefunc("ChatEdit_ActivateChat", function(box)
            if play.chatBox then return end
            local active = Flag(ChatEdit_GetActiveWindow)
            local text = box and box.GetText and Flag(box.GetText, box) or "no box"
            play.chatBox = "activated; ChatEdit_GetActiveWindow=" .. (active ~= "nil" and "a frame" or "nil") .. " text readable=" .. tostring(text ~= "error")
        end)
    else
        play.chatBox = "ChatEdit_ActivateChat missing"
    end

    -- V7 and V9, once
    local function Once()
        local have, none = {}, {}
        for _, name in ipairs(PLAY_WINDOWS) do
            if _G[name] then have[#have + 1] = name else none[#none + 1] = name end
        end
        play.windowsFound = table.concat(have, ", ")
        play.windowsMissing = table.concat(none, ", ")
        play.unitExistsNpc = Flag(UnitExists, "npc")
        local f = CreateFrame("Frame")
        play.mouseApis = string.format("SetMouseMotionEnabled=%s SetMouseClickEnabled=%s SetPropagateMouseClicks=%s SetPropagateMouseMotion=%s",
            tostring(f.SetMouseMotionEnabled ~= nil), tostring(f.SetMouseClickEnabled ~= nil),
            tostring(f.SetPropagateMouseClicks ~= nil), tostring(f.SetPropagateMouseMotion ~= nil))
        Gear()
        Baseline()
        pcall(P.AreaPois, play)
    end
    Once()
    ns.On("ZONE_CHANGED_NEW_AREA", function()
        local function Look() pcall(P.AreaPois, play) end
        if C_Timer and C_Timer.After then C_Timer.After(2, Look) else Look() end
    end)
end

if ns.IsTestBuild and ns.IsTestBuild() then
    ns.On("PLAYER_LOGIN", function()
        local play = { timeline = {}, newBuffs = {} }
        if ns.SelfCheckNote then ns.SelfCheckNote("play", play) end
        local function Go()
            local ok, err = pcall(P.PlayRun, play)
            if not ok then ns.Debug("info", "Play probes failed: " .. tostring(err)) end
        end
        -- a few seconds after login, so the login's own buffs are the baseline
        if C_Timer and C_Timer.After then C_Timer.After(8, Go) else Go() end
    end)
end

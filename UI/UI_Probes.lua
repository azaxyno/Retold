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
    local fs = holder.CreateFontString and holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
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
        local fs = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        UI.BookFont(fs, kind, 14)
        found["font " .. kind] = not UI.BookFontRefused(kind)
    end
    return found
end

ns.On("PLAYER_LOGIN", function()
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

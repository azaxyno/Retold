local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The skill template window (0.8.2: split out of UI_Options.lua): the RP
-- persona or story template, selected to copy into the player's own AI.
-- Options > AI & Copy and Copy open it.
-- =========================================================
local tpl = {}
do
    local f = CreateFrame("Frame", "RetoldSkillTemplateFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "template window")
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldSkillTemplateFrame") end
    f:SetSize(610, 460)
    f:SetPoint("CENTER", UIParent, "CENTER", 20, -20)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    UI.Skin(f, "window")
    tpl.frame = f

    tpl.title = UI.Label(f, "", "label")
    tpl.title:SetPoint("TOPLEFT", 14, -12)
    tpl.sub = UI.Label(f, "")
    tpl.sub:SetPoint("TOPLEFT", 14, -28)

    local closeX = UI.CloseButton(f)
    closeX:SetPoint("TOPRIGHT", -8, -8)
    closeX:SetScript("OnClick", function() f:Hide() end)

    local boxBg = CreateFrame("Frame", nil, f, UI.BACKDROP)
    boxBg:SetPoint("TOPLEFT", 14, -48)
    boxBg:SetPoint("BOTTOMRIGHT", -14, 42)
    UI.ApplyPanelLook(boxBg)

    local scroll = CreateFrame("ScrollFrame", "RetoldSkillTemplateScroll", boxBg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    UI.WarmScrollLater(scroll, { gap = 4, step = 40, name = "story template" })

    local eb = CreateFrame("EditBox", "RetoldSkillTemplateEditBox", scroll)
    eb:SetMultiLine(true)
    eb:SetMaxLetters(0)
    UI.BoxFont(eb)
    eb:SetWidth(540)
    eb:SetHeight(350)
    eb:SetAutoFocus(true)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    scroll:SetScrollChild(eb)
    tpl.editBox = eb

    local hl = UI.CreateSleekButton(f, 120, 22, "Highlight All", "gold")
    hl:SetPoint("BOTTOMLEFT", 14, 12)
    hl:SetScript("OnClick", function()
        eb:SetFocus()
        eb:HighlightText()
    end)

    local closeBtn = UI.CreateSleekButton(f, 90, 22, "Close")
    closeBtn:SetPoint("BOTTOMRIGHT", -14, 12)
    closeBtn:SetScript("OnClick", function() f:Hide() end)
end

-- Escape '|' as '||' so the EditBox shows literal |cffRRGGBB codes instead of
-- rendering them as colors (unclosed codes would otherwise bleed across lines).
local function EscapeForEditBox(text)
    local escaped = (text or ""):gsub("|", "||")
    return escaped
end

-- mode: "STORY" (Dungeon Story), "ADVENTURE" (Adventure Story), "RAID" (Raid Story) or "VOLUME" (Solo Story);
-- any other mode opens the dungeon's. (1.4: the RP template went with Copy for RP.)
function UI.OpenSkillTemplateModal(mode)
    ns.MarkTemplateCopied()
    if mode == "RAID" then
        tpl.title:SetText("|cffffd100Raid Story Template (press Ctrl+C to copy)|r")
        tpl.sub:SetText("|cffb0bac5Paste it into your own storyteller once: a raid night told in acts, naming only your friends. Those Full Logs start with 'use " .. ns.STORY_SKILLS.raid .. "'.|r")
        tpl.editBox:SetText(EscapeForEditBox(ns.StoryTemplate("raid")))
    elseif mode == "VOLUME" then
        tpl.title:SetText("|cffffd100Solo Story Template (press Ctrl+C to copy)|r")
        tpl.sub:SetText("|cffb0bac5Paste it into your own storyteller once: a solo book told one visit a chapter. Those Full Logs start with 'use " .. ns.STORY_SKILLS.volume .. "'.|r")
        tpl.editBox:SetText(EscapeForEditBox(ns.StoryTemplate("volume")))
    elseif mode == "ADVENTURE" then
        tpl.title:SetText("|cffffd100Adventure Story Template (press Ctrl+C to copy)|r")
        tpl.sub:SetText("|cffb0bac5Paste it into your own storyteller once: open world, solo, by place and event. Those Full Logs start with 'use " .. ns.STORY_SKILLS.world .. "'.|r")
        tpl.editBox:SetText(EscapeForEditBox(ns.StoryTemplate("world")))
    else
        tpl.title:SetText("|cffffd100Dungeon Story Template (press Ctrl+C to copy)|r")
        tpl.sub:SetText("|cffb0bac5Paste it into your own storyteller once: chapters shaped by the run's story. Full Logs of dungeons start with 'use " .. ns.STORY_SKILLS.dungeon .. "'.|r")
        tpl.editBox:SetText(EscapeForEditBox(ns.StoryTemplate("dungeon")))
    end
    tpl.frame:Show()
    tpl.editBox:SetFocus()
    tpl.editBox:HighlightText()
end

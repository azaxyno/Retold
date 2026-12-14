local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The short tale's two pages, tied together (1.1.0, the two-page
-- overhaul, Thread 5). The pieces only fire their hooks (UI_TaleDesk.lua
-- lists them); this file is the one place that says what one page does
-- when the other is touched:
--  * a stamp on the ribbon under the mouse: Page 1 marks and shows the
--    scene that tells it, and the drawer's map stands on its exact moment;
--  * a scene read on Page 1 (the mouse on it, or read along): its stamps
--    on the ribbon glow (UI_TaleLedger.lua), the map walks its span
--    (UI_TaleSideScroll.lua);
--  * a pin on the map under the mouse: the matching stamp glows;
--  * a step in growing (the ribbon's star, the star beside a name): a
--    small card with the words for it and the road walked together; a
--    click opens that one's card in the drawer.
-- =========================================================
local First = function(s) return (tostring(s or ""):match("^(%S+)") or tostring(s or "")) end

local function Folio() return TL.tale ~= nil and TL.layout == "folio" end

-- ---------------------------------------------------------
-- The level card: the words of the step (Page 1's interlude, or the
-- words the routine step keeps), then the road walked together
-- ---------------------------------------------------------
TL.LEVEL_ROAD_LINES = 3
-- The facts behind one step in growing (Tale.LevelFacts): Level N, when,
-- what the road held since the last step, what came with it. In character:
-- "Level N, an hour in, in the Shrine; since their last step the company
-- brought down two lords; with it came a find."
function TL.LevelFactLines(m, k)
    local lv = m and m.levels and m.levels[k]
    if not lv then return nil end
    local lines = {}
    lines[#lines + 1] = "|cff" .. TL.EMBER .. (lv.n and ("Level " .. lv.n) or "A step in growing") .. "|r"
    if lv.when then lines[#lines + 1] = "|cff" .. TL.MUTED .. lv.when .. "|r" end
    local sn = lv.since or {}
    local bits = {}
    if (sn.secs or 0) > 0 then bits[#bits + 1] = ns.tale.Span(sn.secs) end
    if (sn.lords or 0) > 0 then bits[#bits + 1] = sn.lords .. (sn.lords == 1 and " lord fell" or " lords fell") end
    if (sn.falls or 0) > 0 then bits[#bits + 1] = "fell " .. (sn.falls == 1 and "once" or (sn.falls .. " times")) end
    lines[#lines + 1] = "|cff" .. TL.RED .. (sn.first and "Since setting out" or "Since the last level") .. "|r"
    lines[#lines + 1] = #bits > 0 and table.concat(bits, "; ") or "Nothing worth telling"
    if lv.came and #lv.came > 0 then
        lines[#lines + 1] = "|cff" .. TL.RED .. "Came with it|r"
        for i = 1, math.min(3, #lv.came) do lines[#lines + 1] = lv.came[i] end
        if #lv.came > 3 then lines[#lines + 1] = "and " .. (#lv.came - 3) .. " more" end
    end
    return lines
end
function TL.LevelLines(first, scene)
    local tale = TL.tale
    if not (tale and first) then return nil end
    local lines = {}
    -- (which of their steps: this scene's own, counted from the first)
    local member
    for _, p in ipairs(tale.party or {}) do if p.first == first then member = p end end
    if member and member.levels and #member.levels > 0 then
        local k = 1
        if scene then
            k = 0
            for si, sc in ipairs(tale.scenes or {}) do
                for _, b in ipairs(sc.levels or {}) do
                    if First(b.who) == first and si <= scene then k = k + 1 end
                end
            end
            k = math.max(1, math.min(k, #member.levels))
        end
        for _, l in ipairs(TL.LevelFactLines(member, k) or {}) do lines[#lines + 1] = l end
    end
    for si, sc in ipairs(tale.scenes or {}) do
        if scene == nil or scene == si then
            for _, b in ipairs(sc.levels or {}) do
                if First(b.who) == first and (b.words or "") ~= "" then
                    lines[#lines + 1] = "|cff" .. TL.EMBER .. ns.StripColors(b.words) .. "|r"
                end
            end
        end
        if #lines >= 2 then break end
    end
    local key = "p_" .. first:lower():gsub("%W", "")
    local c = tale.cards and tale.cards[key]
    if c and type(c.road) == "table" and #c.road > 0 then
        lines[#lines + 1] = "|cff" .. TL.RED .. "On the road together|r"
        for k = 1, math.min(TL.LEVEL_ROAD_LINES, #c.road) do
            local r = c.road[k]
            lines[#lines + 1] = "|cff" .. TL.MUTED .. (r.when or "") .. ":|r " .. tostring(r.book or ""):gsub("%.$", "")
        end
    end
    if #lines == 0 then lines[1] = first .. " grew stronger on this road." end
    return lines
end
-- (kept on the page it was asked from, never over the map: C2, 9 Dec)
function TL.ShowLevelSlip(slipKey, first, scene, within)
    local lines = TL.LevelLines(first, scene)
    if not lines then return end
    TL.ShowPersonSlip(slipKey, first .. " grew stronger", lines, "Click to see " .. first .. "'s card.",
        within or TL.PageUnderMouse())
end

-- ---------------------------------------------------------
-- The ribbon -> Page 1 and the map
-- ---------------------------------------------------------
TL.On("ribbon:enter", function(beat, i)
    if not (Folio() and type(beat) == "table") then return end
    if beat.kind == "level" and beat.who then TL.ShowLevelSlip("ribbon:" .. tostring(i), beat.who, beat.scene) end
    if TL.playing then TL.Play(false) end
    -- (the exact moment of the beat, when the log keeps one; else the scene's own end)
    TL.pingT = tonumber(beat.t)
    TL.reveal = true
    local ok, err = pcall(function()
        if beat.scene and TL.scenes and TL.scenes[beat.scene] then
            if TL.at ~= beat.scene then TL.Show(beat.scene) else TL.MoveMap(beat.scene) end
        elseif TL.pingT and TL.MoveMap then
            TL.MoveMap(TL.at or 1)
        end
    end)
    TL.pingT, TL.reveal = nil, nil
    if not ok and ns.Debug then ns.Debug("ui", "tale ribbon: " .. tostring(err)) end
end)

-- ---------------------------------------------------------
-- A pin on the map -> its stamp on the ribbon
-- ---------------------------------------------------------
TL.PIN_KIND = { crown = "boss", up = "level", loot = "treasure", death = "fall" }
TL.On("pin:enter", function(pin)
    if not (Folio() and TL.LightRibbon and TL.at) then return end
    local mark = pin and pin.key and TL.tale.cards and TL.tale.cards[pin.key]
    local kind = (mark and mark.kind == "level" and "level") or (mark and mark.kind == "boss" and "boss")
        or (mark and mark.kind == "item" and "treasure") or nil
    if kind then TL.LightRibbon(TL.at, kind) end
end)
TL.On("pin:leave", function()
    if Folio() and TL.LightRibbon then TL.LightRibbon(TL.at) end
end)

-- ---------------------------------------------------------
-- A scene read (or a pin under the mouse) -> the run ledger's pace chart
-- (1.1.0, Ledger v2): whatever lights the ribbon's stamps lights the bars,
-- spikes and stars of the same scene. A bar under the mouse fires the
-- ribbon's own hooks (Page 1 shows its scene, the map stands on its moment).
-- ---------------------------------------------------------
do
    local LightStamps = TL.LightRibbon
    function TL.LightRibbon(i, kind)
        if LightStamps then LightStamps(i, kind) end
        if TL.LightPace then TL.LightPace(i, kind) end
    end
end

-- ---------------------------------------------------------
-- The desk opened (the map may wait at the door, no scene read yet), or put away
-- ---------------------------------------------------------
TL.On("opened", function() if TL.LightRibbon then TL.LightRibbon(TL.at) end end)
TL.On("closed", function() TL.pingT, TL.reveal = nil, nil end)

-- ---------------------------------------------------------
-- (1.3 polish) A lord's hover card carries its picture above the title:
-- the best of ns.BossVisuals (Stories/StoryDecor.lua): a 3D model, the
-- journal's portrait, another journal addon's, or Retold's ink shape. A
-- model that does not load in time steps down to the next tier. What the
-- game really drew, and why the tiers above it were empty, goes to the
-- self-check and the debug log (once per lord a session).
-- ---------------------------------------------------------
TL.BOSS_PIC = { model = 128, icon = 64, gap = 8, wait = 1.2 }
do
    local pop = TL.pop
    local pic = CreateFrame("Frame", nil, pop)
    pic:SetPoint("TOP", pop, "TOP", 0, -12)
    pic:SetSize(TL.BOSS_PIC.model, TL.BOSS_PIC.model)
    pic:Hide()
    pic.tex = pic:CreateTexture(nil, "ARTWORK")
    pic.tex:SetPoint("CENTER")
    local okM, m = pcall(CreateFrame, "PlayerModel", nil, pic)
    if okM and m then
        m:SetAllPoints(pic)
        m:Hide()
        pic.model = m
    end
    ns.WatchFrame(pic, "tale boss picture")
    TL.bossPic = pic
    local settled, said = {}, {}

    local function Say(name, c, missed)
        if not c or said[name] == c.tier .. c.kind then return end
        said[name] = c.tier .. c.kind
        local above = (missed and #missed > 0) and table.concat(missed, "; ") or "none"
        -- (the self-check keeps 80 letters a line: the tier first, the reasons on their own key)
        if ns.SelfCheckSeen then
            ns.SelfCheckSeen("tale boss picture", string.format("%s: tier %d %s (%s)", name, c.tier, c.kind, tostring(c.why)))
            if #(missed or {}) > 0 then ns.SelfCheckSeen("tale boss picture skipped", above) end
        end
        if ns.Debug then
            ns.Debug("ui", string.format("tale boss picture: %s: tier %d %s (%s); tiers above it empty: %s", name, c.tier, c.kind, tostring(c.why), above))
        end
    end

    -- puts candidate i up; true when something stands
    local function Put(i)
        local c = pic.list and pic.list[i]
        if not c then return false end
        pic.i, pic.since, pic.ready = i, GetTime and GetTime() or 0, false
        if pic.model then pic.model:Hide() pcall(pic.model.ClearModel, pic.model) end
        pic.tex:Hide()
        if c.kind == "model" then
            local m = pic.model
            if not m then return Put(i + 1) end
            local shown = false
            if c.display and m.SetDisplayInfo then shown = pcall(m.SetDisplayInfo, m, c.display) end
            if not shown and c.npc and m.SetCreature then shown = pcall(m.SetCreature, m, c.npc) end
            if not shown then
                pic.missed[#pic.missed + 1] = "tier " .. c.tier .. " model would not set"
                return Put(i + 1)
            end
            pcall(m.SetFacing, m, -0.5)
            m:Show()
            pic:SetSize(TL.BOSS_PIC.model, TL.BOSS_PIC.model)
        else
            local ok = pcall(pic.tex.SetTexture, pic.tex, c.icon)
            if not ok then
                pic.missed[#pic.missed + 1] = "tier " .. c.tier .. " icon would not set"
                return Put(i + 1)
            end
            local s = TL.BOSS_PIC.icon
            pic.tex:SetSize(s, s)
            pic.tex:SetTexCoord(0, 1, 0, 1)
            if c.tier == 4 then pic.tex:SetVertexColor(0.55, 0.42, 0.30, 0.85) else pic.tex:SetVertexColor(1, 1, 1, 1) end
            pic.tex:Show()
            pic:SetSize(s, s)
            pic.ready = true
            settled[pic.name] = i
            Say(pic.name, c, pic.missed)
        end
        return true
    end

    -- TL.ShowPersonSlip asks: the height to keep clear above the title (0: none)
    function TL.SlipPicture(slip, key)
        local c = key and TL.tale and TL.tale.cards and TL.tale.cards[key]
        if not (type(c) == "table" and c.kind == "boss" and type(c.boss) == "string") then
            pic:Hide()
            pic.key = nil
            return 0
        end
        if pic.key ~= key or not pic:IsShown() then
            pic.key, pic.name = key, c.boss
            local okV, list, missed = pcall(ns.BossVisuals, TL.st, c.boss)
            pic.list = okV and type(list) == "table" and list or { { tier = 4, kind = "icon", icon = ns.BOSS_SAFE_ICON, why = "the lookup failed" } }
            pic.missed = okV and type(missed) == "table" and missed or { "the lookup failed: " .. tostring(list) }
            pic:Show()
            Put(settled[c.boss] or 1)
        end
        local c2 = pic.list[pic.i or 1]
        return ((c2 and c2.kind == "model") and TL.BOSS_PIC.model or TL.BOSS_PIC.icon) + TL.BOSS_PIC.gap
    end

    -- a model must show it loaded; one that does not in time gives way
    pic:SetScript("OnUpdate", function(self)
        local c = self.list and self.list[self.i or 1]
        if self.ready or not c or c.kind ~= "model" then return end
        local ready = UI.BossModelReady and UI.BossModelReady(self.model)
        local age = (GetTime and GetTime() or 0) - (self.since or 0)
        if ready or (ready == nil and age > 0.4) then
            self.ready = true
            settled[self.name] = self.i
            Say(self.name, c, self.missed)
        elseif age > TL.BOSS_PIC.wait then
            self.missed[#self.missed + 1] = "tier " .. c.tier .. " model (" .. tostring(c.why) .. ") did not load"
            local was = self.list[self.i]
            Put(self.i + 1)
            -- (the slip is laid again for the new height, where it stands)
            local now = self.list[self.i]
            if was ~= now and TL.pop:IsShown() and TL.pop.key == self.key and TL.pop.args then
                local a = TL.pop.args
                TL.ShowPersonSlip(a[1], a[2], a[3], a[4], a[5])
            end
        end
    end)
    pop:HookScript("OnHide", function() pic:Hide() pic.key = nil end)
end

-- (1.3 polish) A block of several dings as slip lines: the shared moment and
-- cheer once at the top, then a blank line and each one's head in ember with
-- only their own lines under it. What the slip held goes to the self-check.
function TL.BlockLines(blocks)
    local lines = {}
    for _, l in ipairs(blocks.shared or {}) do lines[#lines + 1] = "|cff" .. TL.MUTED .. l .. "|r" end
    local heads = 0
    for _, p in ipairs(blocks.people or {}) do
        if #lines > 0 then lines[#lines + 1] = " " end
        if p.t then
            heads = heads + 1
            lines[#lines + 1] = "|cff" .. TL.EMBER .. p.t .. "|r"
        end
        for _, l in ipairs(p.f or {}) do lines[#lines + 1] = l end
    end
    local said = string.format("%d shared line(s), %d people, %d lines in all", #(blocks.shared or {}), heads, #lines)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale level block card", said) end
    if ns.Debug then ns.Debug("ui", "tale level block card: " .. said) end
    return lines
end

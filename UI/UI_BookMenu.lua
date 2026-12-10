local ADDON_NAME, ns = ...
-- Boss names as links in the pages, and the Book menu (0.8.0: split out of
-- UI_Book.lua).
local UI = ns.UI
local B = UI.storyBook
local S = UI.shelf
local K = UI.book

local GOLD = K.GOLD

-- =========================================================
-- 0.7.0: hovering a boss's name in the story shows the boss in 3D
-- (the chapter boss scenes are gone). Each page's text gets its boss
-- names as links when it is drawn, so a name is never split by a page.
-- =========================================================
do
    -- 0.8.1 part 3: every mention of a boss is a link (only the first
    -- one in a paragraph was, so hovering a later one showed nothing), and
    -- never inside another link
    local function LinkSegment(seg, bosses, storyId)
        local low = seg:lower()
        local out, i = {}, 1
        while i <= #seg do
            local bestS, bestE, bestI
            -- (1.0: a boss told by its look is a link too, Stories/BossWords.lua)
            local tries = {}
            for bi, name in ipairs(bosses) do
                if bi > 40 then break end
                tries[#tries + 1] = { name, bi }
                -- (its long look only: a short one, "the druid", is too plain a word)
                local look = ns.BossWords and ns.BossWords(name)
                if look then tries[#tries + 1] = { look, bi } end
            end
            for _, try in ipairs(tries) do
                local name, bi = try[1], try[2]
                local s0 = low:find(name:lower(), i, true)
                while s0 do
                    local e0 = s0 + #name - 1
                    local before, after = seg:sub(s0 - 1, s0 - 1), seg:sub(e0 + 1, e0 + 1)
                    if not before:match("[%w']") and not after:match("%w") then break end
                    s0 = low:find(name:lower(), s0 + 1, true)
                end
                if s0 and (not bestS or s0 < bestS or (s0 == bestS and #name > bestE - bestS + 1)) then
                    bestS, bestE, bestI = s0, s0 + #name - 1, bi
                end
            end
            if not bestS then break end
            local pre = seg:sub(i, bestS - 1)
            local linkStart = bestS
            local iconBefore = pre:match("(|T[^|]*|t%s*)$") or pre:match("(|A[^|]*|a%s*)$")
            if iconBefore then
                pre = pre:sub(1, #pre - #iconBefore)
                linkStart = bestS - #iconBefore
            end
            table.insert(out, pre)
            table.insert(out, "|Hrpcboss:" .. storyId .. ":" .. bestI .. "|h" .. seg:sub(linkStart, bestE) .. "|h")
            i = bestE + 1
        end
        table.insert(out, seg:sub(i))
        return table.concat(out)
    end
    function K.BossLinks(text, storyId)
        local bosses = storyId and K.storyBosses and K.storyBosses[storyId]
        if not bosses or #bosses == 0 or type(text) ~= "string" then return text end
        local ok, out = pcall(function()
            local parts, i = {}, 1
            while true do
                local a = text:find("|H", i, true)
                local b = a and text:find("|h", a + 2, true)
                local c = b and text:find("|h", b + 2, true)
                if not c then break end
                table.insert(parts, LinkSegment(text:sub(i, a - 1), bosses, storyId))
                table.insert(parts, text:sub(a, c + 1))
                i = c + 2
            end
            table.insert(parts, LinkSegment(text:sub(i), bosses, storyId))
            return table.concat(parts)
        end)
        return ok and out or text
    end

    local pop = CreateFrame("Frame", "RetoldBossPopup", UIParent, UI.BACKDROP)
    ns.WatchFrame(pop, "boss popup")
    pop:SetSize(190, 230)
    pop:SetFrameStrata("TOOLTIP")
    pop:Hide()
    UI.ApplyStoryTomeLook(pop)
    pop.name = pop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pop.name:SetPoint("BOTTOM", 0, 8)
    pop.name:SetWidth(176)
    pop.name:SetWordWrap(false)
    -- 0.8.0: a dark shape of a boss stands in the box until the model
    -- has loaded (it used to be a gray box with a skull)
    pop.shape = pop:CreateTexture(nil, "ARTWORK")
    -- (0.8.1: a soft wash of ink, not a solid black shape)
    pop.shape:SetTexture(UI.BookArt("bossInk"))
    pop.shape:SetVertexColor(0.55, 0.42, 0.30, 0.85)
    pop.shape:SetSize(150, 150)
    pop.shape:SetPoint("CENTER", 0, 12)
    local okM, m = pcall(CreateFrame, "PlayerModel", nil, pop)
    if okM and m then
        m:SetPoint("TOPLEFT", 6, -6)
        m:SetPoint("BOTTOMRIGHT", -6, 26)
        pop.model = m
        -- the model takes the shape's place only once it can be drawn
        -- (0.8.1 part 3: and only a model of the boss now asked for; a
        -- late "loaded" of the last one left an empty box)
        pcall(m.SetScript, m, "OnModelLoaded", function(self)
            if pop.set and pop.waitName and UI.BossModelReady(self) ~= false then
                pop.loaded = true
                pop.shape:Hide()
            end
        end)
    end
    K.bossPopup = pop
    -- it fades in and out, and stays up for a moment after the mouse
    -- leaves, so moving from one boss's name to the next does not blink
    local FADE, GRACE = 0.1, 0.25
    local missed, said = {}, {}
    -- 0.8.1 part 3: what each boss's box showed, once per boss a session
    local function Said(name, what)
        if not name or said[name] then return end
        said[name] = true
        ns.Debug("info", "boss popup: " .. name .. " showed " .. what)
    end
    pop.to, pop.at = 0, 0
    pop:SetAlpha(0)
    pop:SetScript("OnUpdate", function(self, elapsed)
        if self.hideAt and GetTime() >= self.hideAt then self.hideAt, self.to = nil, 0 end
        local step = (elapsed or 0) / FADE
        if self.at < self.to then self.at = math.min(self.to, self.at + step)
        elseif self.at > self.to then self.at = math.max(self.to, self.at - step) end
        self:SetAlpha(self.at)
        if self.at <= 0 and self.to <= 0 then self:Hide() return end
        if not self.waitName or self.loaded then return end
        -- a boss whose look was not known at first (the journal's data
        -- comes a moment late) is asked for again while its box is up
        if not self.set and self.model and GetTime() >= (self.retryAt or 0) then
            self.retryAt = GetTime() + 0.3
            self.set = UI.SetBossModel(self.model, self.waitStory, self.waitName) or false
            if self.set then self.model:Show() end
        end
        if self.set then
            local ready = UI.BossModelReady(self.model)
            if ready or (ready == nil and GetTime() - (self.since or 0) > 0.4) then
                self.loaded = true
                self.shape:Hide()
                Said(self.waitName, "the model")
                return
            end
        end
        -- a look that never came: say so once in the debug log (the ink
        -- shape stays, so the box is never empty)
        if GetTime() - (self.since or 0) > 1.5 then
            if not missed[self.waitName] then
                missed[self.waitName] = true
                local display, npc = ns.BossLooks(self.waitStory, self.waitName)
                ns.Debug("info", "boss picture: no model for " .. self.waitName .. " (" ..
                    (self.set and "set but not loaded" or "no look on record") ..
                    ", display " .. tostring(display) .. ", npc " .. tostring(npc) .. "): the ink shape shows")
            end
            if self.model and not self.loaded then self.model:Hide() end
            self.shape:Show()
            self.waitName = nil
        end
    end)
    local function PopOut(now)
        if now or not ns.Get("bookMotion") then
            pop.hideAt, pop.to, pop.at = nil, 0, 0
            pop:Hide()
        elseif pop:IsShown() then
            pop.hideAt = GetTime() + GRACE
        end
    end

    -- A fixed spot at the outer edge of the page being read, inside the
    -- book: at its top, or at its bottom when the name is in the top half
    local function PlacePop(owner)
        local page = (owner and owner.GetCenter) and owner or K.pages[1]
        local right = page == K.pages[2]
        local _, y = nil, nil
        if GetCursorPosition then _, y = GetCursorPosition() end
        local sc = (page.GetEffectiveScale and page:GetEffectiveScale()) or 1
        local top, bottom = page.GetTop and page:GetTop(), page.GetBottom and page:GetBottom()
        local upper = top and bottom and ((y or 0) / sc) > (top + bottom) / 2
        local v = upper and "BOTTOM" or "TOP"
        local h = (right or K.single) and "RIGHT" or "LEFT"
        pop:ClearAllPoints()
        pop:SetPoint(v .. h, page, v .. h, (h == "RIGHT") and -6 or 6, upper and 34 or -6)
    end

    -- 1.0: a level-up beat shows its card on the other page (one page:
    -- at the page's outer top corner)
    local function LevelCard(owner, link)
        local LC = UI.levelCard
        local name, level = LC and LC.Parse(link)
        if not name then return false end
        local page = (owner and owner.GetCenter) and owner or K.pages[1]
        local other = (not K.single) and (page == K.pages[1] and K.pages[2] or K.pages[1]) or nil
        local anchor = other and { "TOP", other, "TOP", 0, -36 } or { "TOPRIGHT", page, "TOPRIGHT", -8, -8 }
        LC.Show(owner, name, level, K.CurrentStory and K.CurrentStory() or nil, anchor)
        return true
    end

    local function Enter(owner, link)
        if LevelCard(owner, link) then return end
        -- 1.0: the red "Told freely" mark says what it means
        if link == "rpcnote:free" then
            GameTooltip:SetOwner(owner or UIParent, "ANCHOR_CURSOR")
            GameTooltip:SetText("Told freely", 0.70, 0.08, 0.06)
            GameTooltip:AddLine(ns.TOLD_FREELY_TIP, 1, 1, 1, true)
            -- (1.1.0: and which numbers, at most 8; a friend's book has none)
            local st = K.CurrentStory and K.CurrentStory() or nil
            local free = st and ns.StoryToldFreely and ns.StoryToldFreely(st)
            for _, e in ipairs(free and free.list or {}) do
                GameTooltip:AddLine(ns.StripColors(ns.StrayWords(e)), 0.85, 0.80, 0.70, true)
            end
            GameTooltip:Show()
            return
        end
        -- 0.7.1: an item icon shows the real item (without side-by-side gear comparison)
        local itemId, itemName = tostring(link or ""):match("^rpcitem:(%d+):(.*)$")
        if itemId then
            local id = tonumber(itemId) or 0
            local itemLink = id > 0 and ("item:" .. id) or nil
            if not itemLink and C_Item and C_Item.GetItemInfo then
                local ok, _, l = pcall(C_Item.GetItemInfo, ((itemName or ""):gsub("_", " ")))
                if ok and type(l) == "string" then itemLink = l end
            end
            if itemLink and UI.ItemTip and UI.ItemTip(owner or UIParent, "ANCHOR_CURSOR", itemLink) then return end
            GameTooltip:SetOwner(owner or UIParent, "ANCHOR_CURSOR")
            GameTooltip:SetText(((itemName or ""):gsub("_", " ")))
            GameTooltip:Show()
            return
        end
        local sid, idx = tostring(link or ""):match("^rpcboss:(.-):(%d+)$")
        local st = sid and ns.FindStory(sid)
        local name = st and K.storyBosses and K.storyBosses[sid] and K.storyBosses[sid][tonumber(idx)]
        if not name then return end
        pop.hideAt = nil
        if pop.bossName ~= name or not pop:IsShown() then
            pop.bossName = name
            pop.name:SetText("|cffdc143c" .. name .. "|r")
            pop.loaded = false
            pop.shape:Show()
            local set = pop.model and UI.SetBossModel and UI.SetBossModel(pop.model, st, name) or false
            if pop.model then if set then pop.model:Show() else pop.model:Hide() end end
            pop.set, pop.retryAt = set, GetTime() + 0.3
            pop.waitName, pop.waitStory, pop.since = name, st, GetTime()
        end
        PlacePop(owner)
        pop.to = 1
        if not ns.Get("bookMotion") then pop.at = 1; pop:SetAlpha(1) end
        pop:Show()
    end
    local function Leave()
        PopOut()
        UI.HideItemTip()
        GameTooltip:Hide()
        if UI.levelCard then UI.levelCard.Hide() end
    end
    for _, pg in ipairs(K.pages) do
        if pg.SetHyperlinksEnabled then pcall(pg.SetHyperlinksEnabled, pg, true) end
        pcall(pg.SetScript, pg, "OnHyperlinkEnter", Enter)
        pcall(pg.SetScript, pg, "OnHyperlinkLeave", Leave)
        pcall(pg.SetScript, pg, "OnHyperlinkClick", function() end)
    end
    K.frame:HookScript("OnHide", function()
        PopOut(true)
        UI.HideItemTip()
        GameTooltip:Hide()
        if UI.levelCard then UI.levelCard.Hide() end
    end)
end

-- From the shelf: open a story or a chronicle as a closed book (showing the short tale card alongside when it has one)
function B.OpenBook(open)
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    if UI.tale and UI.tale.frame and UI.tale.frame:IsShown() then UI.tale.frame:Hide() end
    ns.state.bookView = "BOOK"
    ns.state.bookOpen = open
    K.animateOpen = true
    UI.RefreshStoryBook()
end

-- 1.1.0: opening a book from the shelf opens its Chronicle (the two pages,
-- or a field note); the "Full book" tab there opens the book. A book with
-- no tale, or a chronicle of books, opens as a closed book as before.
function B.OpenFromShelf(open)
    local S = UI.shelf
    if S and S.CloseCloseup then S.CloseCloseup() end
    if open and open.kind == "story" and UI.OpenChronicle and UI.OpenChronicle(open.id) then return end
    return B.OpenBook and B.OpenBook(open)
end

-- The Book menu and the story's details are pages of the book since 0.8.1
-- part 5 (UI_BookSpread.lua).

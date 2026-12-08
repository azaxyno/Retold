local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE STARS ON THE MAP (1.0, M4: level-ups mockup 5). A level up on a
-- run's map is a star where it happened: your own a larger gold star
-- with its step written under it ("Level 21"), a friend's a small star in
-- their class colour ("Cid grew"), and every tenth step a thin ring round
-- the star. Under the mouse it shows the book's level card (the same card
-- as the book's star, UI_LevelCard.lua); a click opens the book at the
-- page of that beat.
-- The map draws its marks (UI_MapDraw.lua) and hands each pin here; a pin
-- is pooled, so one that was a star and is now another mark is put back.
--   Mp.StarPin(p, m)       styles pin p for mark m (or undoes the star)
--   Mp.BeatPage(name, level)  the open book's page with that beat, or nil
-- =========================================================
local Mp = UI.wayMap
if not Mp then return end
local L = UI.BOOK_THEME and UI.BOOK_THEME.level or { star = "star" }

Mp.STAR = { own = 26, friend = 15, ring = 1.75, gold = { 1, 0.86, 0.55 } }

local function First(name) return tostring(name or ""):match("^(%S+)") or "" end

-- Is this level up the book's own character's (the run's author)?
function Mp.OwnLevel(who)
    local me = (Mp.adv and Mp.adv.char) or (ns.PlayerName and ns.PlayerName()) or ""
    return who ~= nil and First(who) ~= "" and First(who) == First(me)
end

local function ClassRGB(name)
    local who = Mp.Who and Mp.Who(First(name)) or {}
    local token = ns.ClassToken and (ns.ClassToken(who.classFile) or ns.ClassToken(who.class))
    local hex = token and ns.CLASS_COLORS and ns.CLASS_COLORS[token]
    if type(hex) ~= "string" or #hex < 6 then return 0.62, 0.78, 0.55 end
    hex = hex:sub(-6)
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- The page of the open book whose words hold this beat's level mark
function Mp.BeatPage(name, level)
    local K = UI.book
    if not (K and type(K.list) == "table") then return nil end
    local tag = "rpclevel:" .. tostring(level) .. ":"
    local first, fallback = First(name), nil
    for n, pg in ipairs(K.list) do
        for _, it in ipairs(pg.items or {}) do
            local text = type(it.text) == "string" and it.text
            local at = text and text:find(tag, 1, true)
            if at then
                local key = text:sub(at + #tag):match("^([^|]*)") or ""
                if key:gsub("_", " "):match("^(%S+)") == first then return n end
                fallback = fallback or n
            end
        end
    end
    return fallback
end

-- Opens the book of the map's story at the beat (the story opens first
-- when another one, or none, is open)
local function OpenAt(name, level)
    local st = Mp.story
    if not st or st.example then return end
    local K = UI.book
    local open = ns.state and ns.state.bookOpen
    local function Go()
        local n = Mp.BeatPage(name, level)
        if n and K and K.GoTo then
            K.GoTo(n)
            ns.Debug("ui", "map star: book opened at page " .. n .. " (level " .. tostring(level) .. ")")
        end
    end
    if K and K.frame and K.frame:IsShown() and open and open.id == st.id then return Go() end
    if UI.OpenStoryBook then UI.OpenStoryBook(st.id) end
    if C_Timer and C_Timer.After then C_Timer.After(1.2, Go) end
end

local function Hook(p)
    if p.starHooked then return end
    p.starHooked = true
    p.starRing = p:CreateTexture(nil, "BACKGROUND", nil, 1)
    if Mp.Tile then Mp.Tile(p.starRing, "marks", "ring") end
    p.starRing:SetPoint("CENTER")
    p.starRing:Hide()
    p.starLabel = Mp.Text and Mp.Text(p, "title", 12) or p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.starLabel:SetPoint("TOP", p, "BOTTOM", 0, 2)
    p.starLabel:SetJustifyH("CENTER")
    p.starLabel:Hide()
    p:HookScript("OnEnter", function(self)
        local lv = self.levelOf
        if not (lv and UI.levelCard) then return end
        UI.HideTooltip()
        UI.levelCard.Show(self, lv.name, lv.level, Mp.story, { "BOTTOMLEFT", self, "TOPRIGHT", 6, 6 })
    end)
    p:HookScript("OnLeave", function(self)
        if self.levelOf and UI.levelCard then UI.levelCard.Hide() end
    end)
    p:HookScript("OnClick", function(self)
        local lv = self.levelOf
        if lv then OpenAt(lv.name, lv.level) end
    end)
end

function Mp.StarPin(p, m)
    local e = m.kind == "level" and m.e
    local level = e and tonumber(e.n)
    if not level then
        p.levelOf = nil
        if p.starRing then p.starRing:Hide() p.starLabel:Hide() end
        return
    end
    Hook(p)
    local own = Mp.OwnLevel(e.who)
    p.levelOf = { name = e.who, level = level }
    p.tex:SetTexture(UI.BookArt and UI.BookArt(L.star) or "Interface\\AddOns\\Retold\\Media\\Book\\star.png")
    p.tex:SetTexCoord(0, 1, 0, 1)
    p.rise = nil
    p.base0 = own and Mp.STAR.own or Mp.STAR.friend
    if own then
        p.tex:SetVertexColor(1, 1, 1)
    else
        p.tex:SetVertexColor(ClassRGB(e.who))
    end
    local ring = ns.IsMilestone and ns.IsMilestone(level)
    local rs = p.base0 * Mp.STAR.ring
    p.starRing:SetSize(rs, rs)
    p.starRing:SetVertexColor(0.55, 0.36, 0.14, 0.9)
    p.starRing:SetShown(ring and true or false)
    local words = own and (ns.Say and ns.Say("level", level) or ("level " .. level)) or (First(e.who) .. " grew")
    p.starLabel:SetText((words:gsub("^%l", string.upper)))
    p.starLabel:SetTextColor(0.31, 0.06, 0.03)
    p.starLabel:SetAlpha(own and 1 or 0.8)
    p.starLabel:Show()
    p.tipTitle = own and (words:gsub("^%l", string.upper)) or (First(e.who) .. ", " .. (ns.Say and ns.Say("level", level) or ("level " .. level)))
end

-- ---------------------------------------------------------
-- 1.0.1 (the author 5 Dec, map style B): a fall in the party is a small grave:
-- a dark cross on a round tan token, and beside it who struck the blow
-- ("Sneed's Shredder"), placed by the time of the fall. Drawn from plain
-- shapes (no new picture). A pooled pin that is something else again
-- puts the grave away.
--   Mp.GravePin(p, m)
-- ---------------------------------------------------------
Mp.GRAVE = { size = 16, token = { 0.86, 0.76, 0.58 }, rim = { 0.36, 0.24, 0.14 }, cross = { 0.22, 0.14, 0.08 } }
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function Grave(p)
    if p.grave then return p.grave end
    local g, G = {}, Mp.GRAVE
    g.rim = p:CreateTexture(nil, "ARTWORK", nil, 1)
    g.rim:SetTexture(MASK)
    g.rim:SetVertexColor(G.rim[1], G.rim[2], G.rim[3])
    g.rim:SetPoint("CENTER")
    g.token = p:CreateTexture(nil, "ARTWORK", nil, 2)
    g.token:SetTexture(MASK)
    g.token:SetVertexColor(G.token[1], G.token[2], G.token[3])
    g.token:SetPoint("CENTER")
    g.up = p:CreateTexture(nil, "ARTWORK", nil, 3)
    g.up:SetColorTexture(G.cross[1], G.cross[2], G.cross[3], 1)
    g.bar = p:CreateTexture(nil, "ARTWORK", nil, 3)
    g.bar:SetColorTexture(G.cross[1], G.cross[2], G.cross[3], 1)
    g.name = p:CreateFontString(nil, "OVERLAY")
    if UI.BookFont then UI.BookFont(g.name, "italic", 11) else g.name:SetFontObject("GameFontNormalSmall") end
    g.name:SetTextColor(0.24, 0.16, 0.09)
    g.name:SetPoint("LEFT", g.rim, "RIGHT", 3, 0)
    g.name:SetWordWrap(false)
    p.grave = g
    return g
end
local function Show(g, on)
    for _, t in pairs(g) do t:SetShown(on) end
end
-- who struck the blow, from the fall's line ("Sneed's Shredder")
function Mp.GraveFoe(e)
    local foe = type(e) == "table" and ns.SafeStr(e.foe) or nil
    if not foe or foe == "" then return nil end
    foe = foe:gsub("^fighting ", ""):gsub("^a blow from ", "")
    return #foe <= 28 and foe or nil
end
function Mp.GravePin(p, m)
    local on = m.kind == "death" and not (Mp.PieceOf and Mp.PieceOf(m))
    if not on then
        if p.grave then Show(p.grave, false) end
        return
    end
    local g, G = Grave(p), Mp.GRAVE
    local s = G.size
    p.base0 = s
    p.tex:SetAlpha(0)
    g.rim:SetSize(s, s)
    g.token:SetSize(s - 2, s - 2)
    g.up:ClearAllPoints()
    g.up:SetSize(2, s * 0.62)
    g.up:SetPoint("CENTER", g.token, "CENTER", 0, 0)
    g.bar:ClearAllPoints()
    g.bar:SetSize(s * 0.42, 2)
    g.bar:SetPoint("CENTER", g.token, "CENTER", 0, s * 0.1)
    g.name:SetText(Mp.GraveFoe(m.e) or "")
    Show(g, true)
end

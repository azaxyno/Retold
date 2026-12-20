local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE COMPANIONS LIST (1.0): the wall's third view (`companionView` =
-- LIST), twelve rows a page for people who travel with many. A row is the
-- brass pin, a round face cut from the ink drawing of their race (a teal
-- ring while they are near you), their class crest and their name in
-- their class colour with
-- their epithet under it, and on the right the books you share or when
-- you last saw them. A red rule falls under the last pinned row.
-- The wall (UI_CompanionWall.lua) sorts and pages; this file draws rows.
-- In character, the right-hand words would read "three tales together",
-- "last met a fortnight ago" (the facts are counts and stamps).
-- =========================================================
local P, F = UI.companions, UI.figures
local wall = P.wall
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local TEAL = { 0.25, 0.85, 0.80 }
local BRASS = { 0.62, 0.47, 0.20 }
-- the face: this share of the figure's height, from the top of the head
local HEAD = 0.38

local L = { rows = {} }
P.list = L

local function Circle(parent, layer, sub)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(CIRCLE)
    return t
end

-- Cuts a round face out of the figure's texture
local function Mask(parent, tex)
    if not parent.CreateMaskTexture or not tex.AddMaskTexture then return end
    local ok, m = pcall(parent.CreateMaskTexture, parent)
    if not ok or not m then return end
    if not pcall(m.SetTexture, m, CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then return end
    m:SetAllPoints(tex)
    pcall(tex.AddMaskTexture, tex, m)
end

local function NewRow()
    local r = CreateFrame("Button", nil, wall)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.wash = r:CreateTexture(nil, "BACKGROUND")
    r.wash:SetAllPoints(r)
    r.wash:SetTexture(UI.SOLID_TEX)
    r.wash:SetVertexColor(0.79, 0.63, 0.24, 0.14)
    r.wash:Hide()
    r.line = r:CreateTexture(nil, "BORDER")
    r.line:SetTexture(UI.SOLID_TEX)
    r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT", 4, 0)
    r.line:SetPoint("BOTTOMRIGHT", -4, 0)
    r.line:SetVertexColor(0.47, 0.35, 0.20, 0.22)
    -- the red rule under the last pinned row
    r.rule = r:CreateTexture(nil, "ARTWORK")
    r.rule:SetTexture(UI.SOLID_TEX)
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", 4, 0)
    r.rule:SetPoint("BOTTOMRIGHT", -4, 0)
    r.rule:SetVertexColor(0.54, 0.16, 0.10, 0.75)
    r.rule:Hide()
    r.pin = P.NewPin(r, r)
    r.pin:SetPoint("LEFT", 2, 0)
    -- the face: a ring, the paper under it, the figure's head
    r.ring = Circle(r, "ARTWORK", 0)
    r.ring:SetPoint("LEFT", 24, 0)
    r.paper = Circle(r, "ARTWORK", 1)
    r.paper:SetPoint("CENTER", r.ring, "CENTER", 0, 0)
    r.paper:SetVertexColor(0.89, 0.81, 0.65, 1)
    r.face = r:CreateTexture(nil, "ARTWORK", nil, 2)
    r.face:SetPoint("CENTER", r.ring, "CENTER", 0, 0)
    Mask(r, r.face)
    r.name = UI.BookText(r, "OVERLAY", "label", 12)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.epithet = UI.BookText(r, "OVERLAY", "body", 12)
    r.epithet:SetJustifyH("LEFT")
    r.epithet:SetWordWrap(false)
    r.fact = UI.BookText(r, "OVERLAY", "body", 12)
    r.fact:SetJustifyH("RIGHT")
    r.fact:SetWordWrap(false)
    r.fact:SetPoint("RIGHT", -6, 0)
    r.Look = function(self)
        self.wash:SetShown((self.over or (self.key and self.key == (P.pickedKey or ns.state.selectedPlayerKey))) and true or false)
        P.PinLook(self.pin, self.key, self.over)
    end
    r:SetScript("OnEnter", function(self)
        self.over = true
        self:Look()
        if self.tipTitle then UI.Tooltip(self, self.tipTitle) end
    end)
    r:SetScript("OnLeave", function(self)
        self.over = nil
        self:Look()
        UI.HideTooltip()
    end)
    r:SetScript("OnClick", function(self, button)
        if not self.key then return end
        if P.RoadClick and not RetoldDB.players[self.key] then return P.RoadClick(self, button) end
        if button == "RightButton" then P.OpenPersonMenu(self, self.key) else UI.OpenCompanion(self.key) end
    end)
    r.tipAnchor = "ANCHOR_RIGHT"
    return r
end

-- The face from the figure's texture: the top of the head down HEAD of
-- the figure, a square around its middle
local function DrawFace(r, key, near, seen)
    local look = seen or ns.CompanionLook(key)
    local tex, unknown = ns.ShadowTexture(look.race, look.sex)
    local top = F.SHADOW_TOP[tostring(tex):match("([%w_]+)%.png$") or ""] or F.SHADOW_TOP.unknown
    local side = math.max(0.12, (F.SHADOW_FEET - top) * HEAD)
    local y = math.max(0, top - side * 0.06)
    r.face:SetTexture(tex)
    r.face:SetTexCoord(0.5 - side / 2, 0.5 + side / 2, y, math.min(1, y + side))
    F.InkFigure(r.face, unknown, true)
    local c = near and TEAL or BRASS
    r.ring:SetVertexColor(c[1], c[2], c[3], 1)
    r.near = near and true or nil
end

-- What the right side says: the books you share, or when you last met
local function Fact(key, data)
    local seen = ns.AgoText and ns.StampTime and ns.AgoText(ns.StampTime(data.lastSeen))
    local n = P.BookCount(key)
    if P.SortOf() ~= "SEEN" and n > 0 then
        return n .. (n == 1 and " book together" or " books together")
    end
    return seen and ("seen " .. seen) or ""
end

-- Draws a page of rows. keys: who, in order; near: [key] = true;
-- pinnedHere: how many of the first rows are pinned
function L.Fill(keys, near, top, bottom, pinnedHere)
    local W, H = wall:GetWidth() or 0, wall:GetHeight() or 0
    if W < 60 or H < 60 then W, H = 480, 440 end
    local n = P.VIEW.LIST.rows
    local rowH = math.max(22, math.floor((H - top - bottom) / n))
    local faceS = math.max(18, math.min(34, rowH - 6))
    local PA = UI.PAPER
    local muted = string.format("%02x%02x%02x", PA.muted[1] * 255, PA.muted[2] * 255, PA.muted[3] * 255)
    for i = 1, math.max(n, #L.rows) do
        local key = i <= n and keys[i] or nil
        local r = L.rows[i]
        local data = key and RetoldDB.players[key]
        if data then
            if not r then
                r = NewRow()
                L.rows[i] = r
            end
            r:ClearAllPoints()
            r:SetSize(W - 8, rowH)
            r:SetPoint("TOPLEFT", 4, -(top + (i - 1) * rowH))
            r.ring:SetSize(faceS, faceS)
            r.paper:SetSize(faceS - 3, faceS - 3)
            r.face:SetSize(faceS - 3, faceS - 3)
            r.key = key
            local isNear = near[key] or (data.kind ~= "npc" and data.kind ~= "pet" and F.NearUnit(key) ~= nil)
            DrawFace(r, key, isNear)
            local cf = ns.CompanionLook(key).classFile
            -- (their class crest before the name)
            -- (Round B2: as big as the row allows, 18 in a tall row, 16 in most, 14 at the least)
            local crestS = rowH >= 36 and 18 or rowH >= 28 and 16 or 14
            L.crestSeen = crestS .. " in a " .. rowH .. " row"
            r.name:SetText(cf and UI.ClassName(key, cf, crestS) or ("|cff" .. PA.headHex .. key .. "|r"))
            local kind = (data.kind == "npc" and "NPC") or (data.kind == "pet" and "Companion pet") or nil
            local ep = P.Trim(data.epithet)
            local sub = ep ~= "" and ep or (kind or P.WhoLine(data))
            r.epithet:SetText(sub ~= "" and ("|cff" .. muted .. ns.StripColors(sub) .. "|r") or "")
            r.fact:SetText("|cff" .. muted .. Fact(key, data) .. "|r")
            local textL = 24 + faceS + 8
            local factW = math.ceil((r.fact:GetStringWidth() or 0) + 2)
            local hasSub = (r.epithet:GetText() or "") ~= ""
            r.name:ClearAllPoints()
            r.name:SetPoint("LEFT", textL, hasSub and 6 or 0)
            r.name:SetWidth(math.max(60, W - 8 - textL - factW - 14))
            r.epithet:ClearAllPoints()
            r.epithet:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
            r.epithet:SetWidth(math.max(60, W - 8 - textL - factW - 14))
            -- the red rule under the last pinned row, when others follow it
            local lastPinned = pinnedHere > 0 and i == pinnedHere and keys[i + 1] ~= nil
            r.rule:SetShown(lastPinned)
            r.line:SetShown(not lastPinned)
            local who = P.WhoLine(data)
            r.tipTitle = "|cffffd100" .. key .. "|r"
            r.tipText = (who ~= "" and (who .. "\n") or "") .. (r.near and "Near you now.\n" or "") ..
                (data.pinned and "|cffd7b46aPinned to the top.|r\n" or "") ..
                "|cff8f9ba8Click for their page; right-click to pin.|r"
            r:Look()
            r:Show()
        elseif key and P.FillRoadRow then
            -- (1.4, Everyone Met on the open book: a face from the road)
            if not r then
                r = NewRow()
                L.rows[i] = r
            end
            r:ClearAllPoints()
            r:SetSize(W - 8, rowH)
            r:SetPoint("TOPLEFT", 4, -(top + (i - 1) * rowH))
            r.ring:SetSize(faceS, faceS)
            r.paper:SetSize(faceS - 3, faceS - 3)
            r.face:SetSize(faceS - 3, faceS - 3)
            r.rule:Hide()
            r.line:Show()
            P.FillRoadRow(r, key, W, faceS)
            r:Show()
        elseif r then
            r.key = nil
            r:Hide()
        end
    end
    if P.InkRows then P.InkRows() end
end

-- (the faces from the road, UI_CompanionTabs.lua, draw rows the same way)
L.NewRow, L.DrawFace = NewRow, DrawFace

function L.Hide()
    for _, r in ipairs(L.rows) do r.key = nil r:Hide() end
end

-- Every two seconds while the list is open: the teal ring follows who is near
function L.KeepNear()
    if P.mode == "EDIT" then return end
    for _, r in ipairs(L.rows) do
        local d = r.key and r:IsShown() and RetoldDB.players[r.key]
        if d then
            local isNear = d.kind ~= "npc" and d.kind ~= "pet" and F.NearUnit(r.key) ~= nil
            if not isNear then
                for _, n in ipairs(ns.NearbyCompanions()) do
                    if n.key == r.key then isNear = true break end
                end
            end
            if (isNear and true or nil) ~= r.near then
                local c = isNear and TEAL or BRASS
                r.ring:SetVertexColor(c[1], c[2], c[3], 1)
                r.near = isNear and true or nil
            end
        end
    end
end

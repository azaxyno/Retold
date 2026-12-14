local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- KEEPSAKES ON THE MANTEL (1.1.0, sets C5). Each armor set you made
-- whole stands on the study's mantel between the two candles: the game's
-- own picture of the set's helm (else its chest, else the piece that made
-- it whole) in a round brass rim, in the mantel's light, with a soft
-- shadow under it. The newest stand there (theme `trophies`), pointing at
-- one names the set and the day; nothing moves and nothing glows, and a
-- click does nothing. The facts are ns.SetTrophies() (Recording/SetGrind.lua);
-- nothing is saved here.
-- =========================================================
local R, T = UI.room, UI.ROOM_THEME
local D = T and T.trophies
if not (R and R.stage and D) then return end
local K = { pieces = {} }
UI.trophies = K

local function IconOf(itemId)
    itemId = tonumber(itemId)
    if not itemId or not C_Item then return nil end
    local look = ns.ItemLook and ns.ItemLook({ id = itemId })
    return look and look.icon or nil
end

local function Day(t)
    if not t or not date then return nil end
    local ok, s = pcall(date, "%d %B %Y", t)
    return ok and type(s) == "string" and s:gsub("^0", "") or nil
end

local function Piece(i)
    local b = K.pieces[i]
    if b then return b end
    b = CreateFrame("Button", nil, R.stage)
    b:SetFrameLevel(R.stage:GetFrameLevel() + 2)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    R.Steady(b.icon)
    if b.CreateMaskTexture then
        pcall(function()
            local m = b:CreateMaskTexture()
            m:SetAllPoints(b.icon)
            m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            b.icon:AddMaskTexture(m)
        end)
    end
    if b.icon.SetDesaturation then pcall(b.icon.SetDesaturation, b.icon, D.tone.desaturate) end
    R.Shade(b.icon, D.shade)
    R.Tint(b.icon, D.tone.tint[1], D.tone.tint[2], D.tone.tint[3])
    b.rim = b:CreateTexture(nil, "OVERLAY")
    b.rim:SetAllPoints(b)
    b.rim:SetTexture(D.rim)
    R.Steady(b.rim)
    R.Shade(b.rim, D.shade)
    R.Ground(b, D.ground)
    local function Fit()
        local w = b:GetWidth() or 0
        b.icon:SetSize(math.max(1, w * D.icon), math.max(1, w * D.icon))
    end
    b:HookScript("OnSizeChanged", Fit)
    Fit()
    b:SetScript("OnEnter", function(self)
        R.Tint(self.icon, D.hover[1], D.hover[2], D.hover[3])
        local tr = self.trophy or {}
        local lines = { "A set made whole" .. (Day(tr.doneAt) and (", " .. Day(tr.doneAt)) or "") .. "." }
        if K.more > 0 then lines[#lines + 1] = "|cff8f9ba8And " .. K.more .. " more " .. (K.more == 1 and "set" or "sets") .. " made whole before.|r" end
        -- (1.3) one more line: which set, won where (a fact, the place only when it came from one)
        local caption
        if ns.SetTrophyWords and tr.setName then
            local place
            local c = ns.CharState and ns.CharState()
            local e = type(c) == "table" and type(c.setGrind) == "table" and c.setGrind[tr.setID] or nil
            if type(e) == "table" and type(e.places) == "table" then
                local only, many
                for name in pairs(e.places) do
                    if only then many = true else only = name end
                end
                if only and not many then place = only end
            end
            local ok, text = pcall(ns.SetTrophyWords, tr.setName, place, tr.setID)
            if ok and type(text) == "string" and text ~= "" then
                caption = text
                table.insert(lines, 1, caption)
            end
        end
        if caption and ns.SelfCheckSeen then ns.SelfCheckSeen("mantel trophy hover", tostring(tr.setName) .. " | " .. caption) end
        UI.Tooltip(self, tr.setName or "A matched harness", unpack(lines))
    end)
    b:SetScript("OnLeave", function(self)
        R.Tint(self.icon, D.tone.tint[1], D.tone.tint[2], D.tone.tint[3])
        UI.HideTooltip()
    end)
    b:Hide()
    ns.WatchFrame(b, "keepsake on the mantel")
    K.pieces[i] = b
    return b
end

-- where the i-th of n stands: spread along the mantel's stretch, foot on its top
function K.At(i, n)
    local span = D.to - D.from
    local cx = D.from + span * (i - 0.5) / math.max(1, n)
    local cy = D.foot - D.size * (T.aspect or 1.6) / 2
    return cx, cy
end

function K.Sync()
    local list = ns.SetTrophies and ns.SetTrophies() or {}
    K.waiting = false
    local n = math.min(#list, D.most)
    K.more = math.max(0, #list - n)
    for i = 1, n do
        local b = Piece(i)
        local tr = list[i]
        b.trophy = tr
        local icon = IconOf(tr.itemId)
        -- (the game may not have the piece's picture yet: it comes with
        -- GET_ITEM_INFO_RECEIVED, and the keepsake waits for it unseen)
        K.waiting = K.waiting or (icon == nil and tr.itemId ~= nil)
        b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        if not b.placed then
            b.placed = true
            local cx, cy = K.At(i, n)
            R.PlaceAround(b, cx, cy, D.size)
        else
            -- (how many stand changes where each stands: placed again in R.placed)
            for _, p in ipairs(R.placed) do
                if p.frame == b and p.around then
                    p.around[1], p.around[2] = K.At(i, n)
                end
            end
            R.Reflow()
        end
        b:SetShown(icon ~= nil or tr.itemId == nil)
    end
    for i = n + 1, #K.pieces do K.pieces[i]:Hide() end
    local note = n == 0 and "none" or (n .. " on the mantel" .. (K.more > 0 and (", " .. K.more .. " more") or ""))
    if note ~= K.note then
        K.note = note
        ns.Debug("ui", "keepsakes: " .. note)
        if n > 0 and ns.SelfCheckSeen then ns.SelfCheckSeen("keepsakes on the mantel", tostring(n)) end
    end
end

ns.Listen("setTrophies", function() if UI.frame:IsShown() then K.Sync() end end)
ns.On("GET_ITEM_INFO_RECEIVED", function() if K.waiting and UI.frame:IsShown() then K.Sync() end end)
UI.frame:HookScript("OnShow", function() K.Sync() end)

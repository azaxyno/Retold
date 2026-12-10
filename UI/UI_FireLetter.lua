local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- BY THE FIRE (1.1.0, companions overhaul 3.1): letters.
-- While you read by the fire (UI_Away.lua) one small thing belongs to
-- the companions: ONE envelope leans on the mantel when letters wait for
-- you, never a pile and never a number. Pointing at it says who wrote; a
-- click closes the view and opens the letters window (a click is the only
-- way it opens; it asks nothing, and Escape just closes the view).
-- Nothing here says where a companion is or whether they are online.
--   UI.fireLetter.Sync()   lays it again (the view opens, letters change)
-- =========================================================
local AW = UI.away
local R, T = UI.room, UI.ROOM_THEME
if not (AW and AW.scene and R and T and T.objects and T.objects.letters) then return end
local scene = AW.scene
local O = T.objects.letters
local A = T.away
local FL = { }
UI.fireLetter = FL

-- where it leans: the middle of its foot on the mantel, a share of the room;
-- its width a share of the room's width (the picture is twice as wide as high)
FL.at, FL.width = { 0.815, 0.545 }, 0.070

local function Names(keys, most)
    local names = {}
    for i = 1, math.min(#keys, most) do names[i] = (keys[i]:match("^(%S+)") or keys[i]) end
    local more = #keys - #names
    if more > 0 then return table.concat(names, ", ") .. " and " .. more .. " more" end
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

local env = CreateFrame("Button", nil, scene)
env:SetFrameLevel(scene:GetFrameLevel() + 3)
env:RegisterForClicks("LeftButtonUp")
env.picture = env:CreateTexture(nil, "ARTWORK")
env.picture:SetAllPoints(env)
env.picture:SetTexture(O.piles[1])
env.picture:SetVertexColor(0.88, 0.84, 0.80)
env:Hide()
ns.WatchFrame(env, "envelope by the fire")
FL.envelope = env

local function Place()
    local w, h = scene:GetWidth() or 0, scene:GetHeight() or 0
    if w <= 1 or h <= 1 then return end
    local ew = math.max(24, math.floor(w * FL.width + 0.5))
    env:SetSize(ew, ew / 2)
    env:ClearAllPoints()
    env:SetPoint("BOTTOM", scene, "TOPLEFT", FL.at[1] * w, -FL.at[2] * h)
end

function FL.Sync()
    if not scene:IsShown() then
        env:Hide()
        return
    end
    Place()
    local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
    local why = UI.letterPile and UI.letterPile.Hidden and UI.letterPile.Hidden(true)
    local on = #keys > 0 and not why
    env:SetShown(on)
    local note = (on and ("an envelope, " .. #keys .. " waiting")) or "none"
    if note ~= FL.note then
        FL.note = note
        ns.Debug("ui", "by the fire: letters " .. note)
        if on and ns.SelfCheckSeen then ns.SelfCheckSeen("letters by the fire", "one envelope") end
    end
end

env:SetScript("OnEnter", function(self)
    self.picture:SetVertexColor(1, 0.97, 0.92)
    local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
    UI.Tooltip(self, "Letters", "Letters from " .. Names(keys, 2) .. ".", "|cff8f9ba8Click to read them.|r")
end)
env:SetScript("OnLeave", function(self)
    self.picture:SetVertexColor(0.88, 0.84, 0.80)
    UI.HideTooltip()
end)
env:SetScript("OnClick", function()
    if ns.AwayIsOpen() then ns.AwayClose("open letters") end
end)

scene:HookScript("OnShow", function() FL.Sync() end)
scene:HookScript("OnHide", function() env:Hide() UI.HideTooltip() end)
scene:HookScript("OnSizeChanged", function() if scene:IsShown() then Place() end end)
ns.Listen("lettersChanged", function() if scene:IsShown() then FL.Sync() end end)

local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- BY THE FIRE (1.1.0, companions overhaul 3.1; 1.4.0 on the away stage):
-- letters. While you read by the fire (UI_Away.lua) one small thing belongs
-- to the companions: ONE envelope, straight on, in the bottom right corner
-- of the stage (the painting away-envelope at its registry rect), only while
-- letters wait for you. A count seal only when more than one waits (the
-- blank wax seal, 2 to 9, then 9+). A click closes the view and opens New
-- Faces (the old letters window while the new study is off); it asks
-- nothing, and Escape just closes the view. Nothing here says where a
-- companion is or whether they are online.
--   UI.fireLetter.Sync()    shows it or not (the view opens, letters change)
--   UI.fireLetter.Place()   lays it at its rect (the stage's size changed)
-- =========================================================
local AW = UI.away
if not (AW and AW.stage) then return end
local stage = AW.stage
local INK = UI.ROOM_THEME.away.ink
local FL = {}
UI.fireLetter = FL

local env = CreateFrame("Button", nil, stage)
env:SetFrameLevel(AW.LEVELS.envelope)
env:RegisterForClicks("LeftButtonUp")
env.picture = env:CreateTexture(nil, "ARTWORK")
env.picture:SetAllPoints(env)
env.picture:SetVertexColor(0.90, 0.86, 0.82)
env:Hide()
ns.WatchFrame(env, "envelope by the fire")
FL.envelope = env

-- the count seal, on the envelope's top right corner
local seal = CreateFrame("Frame", nil, env)
seal:SetFrameLevel(AW.LEVELS.envelope + 1)
seal.wax = seal:CreateTexture(nil, "ARTWORK")
seal.wax:SetAllPoints(seal)
seal.word = UI.BookText(seal, "OVERLAY", "bold", 12)
seal.word:SetPoint("CENTER", seal, "CENTER", 0, 0)
seal.word:SetTextColor(INK[1], INK[2], INK[3])
seal:Hide()
FL.seal = seal

function FL.Place()
    local w, h = stage:GetWidth() or 0, stage:GetHeight() or 0
    if w <= 1 or h <= 1 then return end
    AW.Paint(env.picture, "away-envelope", env)
    local s = math.max(24, math.floor((env:GetHeight() or 48) * 0.42 + 0.5))
    seal:SetSize(s, s)
    seal:ClearAllPoints()
    seal:SetPoint("CENTER", env, "TOPRIGHT", -s * 0.25, -s * 0.25)
    UI.BookFont(seal.word, "bold", math.max(12, math.floor(s * 0.5 + 0.5)), "OUTLINE")
end

function FL.Sync()
    if not stage:IsShown() then
        env:Hide()
        return
    end
    FL.Place()
    local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
    local hidden = UI.deskLetters and UI.deskLetters.Hidden and UI.deskLetters.Hidden(true)
    local n = #keys
    local on = n > 0 and not hidden
    env:SetShown(on)
    if on and n > 1 then
        local _, how = ns.Art.Place(seal.wax, "ui", "wax-blank")
        local ph = ns.Art.PlaceholderOf and ns.Art.PlaceholderOf(seal.wax)
        if ph and ph.label then ph.label:Hide() end
        if how ~= "art" then
            seal.wax:SetTexture(UI.SOLID_TEX)
            seal.wax:SetVertexColor(0.55, 0.12, 0.08, 1)
            seal.wax:Show()
        end
        seal.word:SetText(n > 9 and "9+" or tostring(n))
        seal:Show()
    else
        seal:Hide()
    end
    FL.why = on and ("envelope shown, " .. n .. " waiting") or (n > 0 and ("envelope hidden: " .. tostring(hidden)) or "envelope hidden: no letters wait")
    if FL.why ~= FL.note then
        FL.note = FL.why
        ns.Debug("ui", "by the fire: " .. FL.why)
        if on and ns.SelfCheckSeen then ns.SelfCheckSeen("letters by the fire", "one envelope") end
    end
end

env:SetScript("OnEnter", function(self) self.picture:SetVertexColor(1, 0.97, 0.92) end)
env:SetScript("OnLeave", function(self) self.picture:SetVertexColor(0.90, 0.86, 0.82) end)
env:SetScript("OnClick", function()
    if AW.Shut then AW.Shut("open letters") end
end)

stage:HookScript("OnShow", function() FL.Sync() end)
stage:HookScript("OnHide", function() env:Hide() end)
ns.Listen("lettersChanged", function() if stage:IsShown() then FL.Sync() end end)

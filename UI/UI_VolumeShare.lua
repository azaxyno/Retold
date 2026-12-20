local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The solo book's ways out (1.4, package P2, after the sharing and the AI
-- template were merged): sharing the book with a friend, the richer
-- telling, and reading a volume a friend gave.
--   Share: a small slip in the left page with one box, "Name the other
--   players in this copy" (off every time it opens: a shared volume names
--   nobody but you unless it is ticked), then "Send to a friend" (their
--   name; ns.ShareVolumeWith) or "Copy a share code" (ns.VolumeShareCode),
--   or "Not now". Escape closes the desk, which sends nothing.
--   Tell it richer: the volume's book, made fresh, on the Tell it richer
--   page (UI.OpenTellRicherVolume).
--   A gift: UI.OpenVolume(book or book id) of a volume a friend gave opens
--   the same pages, read only (ns.GiftVolume / ns.GiftVolumeMoment): no
--   binding, no leaving out, no sharing on, seals at rest.
-- =========================================================
local VD = UI.volume
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local f = TL.frame
local lp = VD.left
local L = VD.LEFT

-- ---------------------------------------------------------
-- A gift: the book a friend gave, as a stand-in volume the pages read
-- ---------------------------------------------------------
function VD.GiftOf(vol, volOrId)
    if type(vol) == "table" and not vol.giftVolume then return nil end
    local st = (type(vol) == "table" and vol) or (type(volOrId) == "table" and volOrId)
        or (volOrId ~= nil and ns.FindStory and ns.FindStory(volOrId)) or nil
    local g = st and ns.GiftVolume and ns.GiftVolume(st)
    if not g then return nil end
    local h = g.head or {}
    VD.giftVols = VD.giftVols or setmetatable({}, { __mode = "k" })
    local v = VD.giftVols[st]
    if not v then
        v = { id = "gift:" .. tostring(st.id), giftStory = st }
        VD.giftVols[st] = v
    end
    v.mode, v.state, v.mapId, v.place, v.month = h.mode, h.state, tonumber(h.mapId), h.place, h.month
    ns.Debug("ui", string.format("volume gift %s: %d cards, from %s", tostring(st.id), #(g.cards or {}), tostring(g.from)))
    return v
end

-- ---------------------------------------------------------
-- Share
-- ---------------------------------------------------------
local slip = CreateFrame("Frame", nil, lp)
slip:SetSize(L.w - 20, 132)
slip:SetPoint("TOPLEFT", lp, "TOPLEFT", 0, -(VD.LIST_Y - 4))
slip:SetFrameLevel(lp:GetFrameLevel() + 22)
slip:EnableMouse(true)
slip:Hide()
Tex(slip, "slip-long.png", "BACKGROUND"):SetAllPoints()
slip.text = Text(slip, "italic", 15, "CENTER")
slip.text:SetPoint("TOP", 0, -14)
slip.text:SetWidth(L.w - 70)
slip.text:SetText("Share this book with a friend.")
local box = CreateFrame("CheckButton", nil, slip, "UICheckButtonTemplate")
if TL.WatchClick then TL.WatchClick(box, "share tick box") end
box:SetSize(24, 24)
box:SetPoint("TOPLEFT", slip, "TOPLEFT", 40, -38)
box.words = Text(slip, "body", 15)
box.words:SetPoint("LEFT", box, "RIGHT", 4, 1)
box.words:SetWidth(L.w - 120)
box.words:SetText("Name the other players in this copy")
slip.box = box
slip.send = TL.WordLink(slip, 130, 18, "Send to a friend", function() VD.ShareSend() end)
slip.send:SetPoint("BOTTOMRIGHT", slip, "BOTTOM", -8, 40)
slip.code = TL.WordLink(slip, 150, 18, "Copy a share code", function() VD.ShareCode() end)
slip.code:SetPoint("BOTTOMLEFT", slip, "BOTTOM", 8, 40)
slip.code.text:ClearAllPoints()
slip.code.text:SetPoint("LEFT", 2, 0)
slip.code.text:SetJustifyH("LEFT")
slip.no = TL.WordLink(slip, 90, 18, "Not now", function() VD.HideShare() ns.Debug("ui", "volume share: not now") end)
slip.no:SetPoint("BOTTOM", slip, "BOTTOM", 0, 12)
VD.shareSlip = slip
ns.WatchFrame(slip, "volume share slip")

function VD.HideShare() slip:Hide() end
function VD.AskShare()
    if not VD.vol or VD.IsGift() then return false end
    VD.HideAsk()
    box:SetChecked(false)
    slip:Show()
    slip:Raise()
    ns.Debug("ui", string.format("volume share slip: %dx%d, shown %s, names box %s", N(slip:GetWidth()), N(slip:GetHeight()),
        tostring(slip:IsVisible()), tostring(box:GetChecked() and true or false)))
    return true
end
local function Names() return box:GetChecked() and true or nil end

-- the friend's name, then the usual way (a ping, Accept / Decline / Block)
function VD.ShareSend()
    local vol, names = VD.vol, Names()
    slip:Hide()
    if not (vol and ns.ShareVolumeWith) then return false end
    local function Send(name)
        local ok, why = ns.ShareVolumeWith(vol.id, name or "", { names = names })
        ns.Debug("ui", string.format("volume share: sent %s, names %s, %s", tostring(ok and true or false), tostring(names and true or false),
            tostring(why)))
        if UI.SetStatus then
            if ok then UI.SetStatus("Looking for " .. tostring(name) .. "... The answer shows in your chat.", "good")
            else UI.SetStatus(why or "Could not share.", "error") end
        end
        return ok
    end
    VD.lastShareNames = names
    if UI.AskLine then
        UI.AskLine({ title = "Share with a friend",
            sub = "Their character name, first and last (Corwin Hale). They get a popup to accept it." ..
                (names and " Other players are named in this copy." or " Nobody but you is named in this copy."),
            placeholder = "Corwin Hale", okText = "Send", complete = ns.ShareNameComplete,
            onAccept = function(text) Send(text) end })
        return true
    end
    return false
end

-- a share code to paste anywhere
function VD.ShareCode()
    local vol, names = VD.vol, Names()
    slip:Hide()
    if not (vol and ns.VolumeShareCode) then return false end
    local code, why = ns.VolumeShareCode(vol.id, { names = names })
    ns.Debug("ui", string.format("volume share code: %s, names %s", code and (#code .. " letters") or tostring(why), tostring(names and true or false)))
    if not code then
        if UI.SetStatus then UI.SetStatus(ns.SHARE_WHY and ns.SHARE_WHY[why] or "Could not make the share code.", "error") end
        return false
    end
    if UI.ShowCopyBox then
        UI.ShowCopyBox("|cffffd100Share code:|r |cfff5e6c8" .. ns.StripColors(tostring(VD.head and VD.head.place or "")) .. "|r",
            "|cffb0bac5Press Ctrl+C and send it any way you like. Anyone with Retold pastes it into Import in their Library (the scroll in the study)." ..
            (names and " Other players are named in this copy." or " Nobody but you is named in this copy.") .. "|r", code)
    end
    return true
end

-- ---------------------------------------------------------
-- Tell it richer: the volume's book on the Tell it richer page
-- ---------------------------------------------------------
function VD.TellRicher()
    local vol = VD.vol
    if not vol or VD.IsGift() or not UI.OpenTellRicherVolume then return false end
    local id = ns.VolumeBookFresh and ns.VolumeBookFresh(vol)
    local st = id and ns.FindStory and ns.FindStory(id)
    ns.Debug("ui", "volume tell it richer: " .. tostring(vol.id) .. " -> " .. tostring(id))
    if not st then return false end
    f:Hide()
    UI.OpenTellRicherVolume(st)
    return true
end

TL.On("closed", function() slip:Hide() end)
TL.On("layout", function(layout) if layout ~= "volume" then slip:Hide() end end)

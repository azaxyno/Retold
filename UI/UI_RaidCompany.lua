local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- A raid's Company (1.1.0): the page names you and the inner circle (at most
-- six rows, Stories/TaleRaidWire.lua); everyone else of the host is a number,
-- never a name. Under the rows, one quiet line, "and N others of the host";
-- click it and the drawer says who the rows are to you, and that the rest
-- were only counted. Nothing is saved here.
-- In character: the clerk names those who stood beside you and only counts
-- the banners of the host.
-- (1.4, package 2C) The line lies on the book's right column (TL.right,
-- inside TL.pageR) and takes its width; a click still opens the slip.
-- =========================================================
local N, Text = TL.N, TL.Text
local right = TL.right
local W = TL.RIGHT.w

local WHY = { you = "You.", companion = "A companion of yours.", friend = "On your friends list.",
    party = "Of your own party before the raid.", met = "Someone you had met.",
    save = "Stood by you in a hard moment.", rez = "Raised you from the dust." }
TL.RAID_WHY = WHY

local foot = CreateFrame("Frame", nil, right)
foot:SetSize(W, 18)
foot:EnableMouse(true)
foot.text = Text(foot, "italic", 14)
foot.text:SetPoint("TOPLEFT", 0, 0)
foot.text:SetWidth(W)
foot:Hide()
foot:SetScript("OnEnter", function() if TL.ShowRaidCompany then TL.ShowRaidCompany() end end)
foot:SetScript("OnMouseUp", function() if TL.ShowRaidCompany then TL.ShowRaidCompany() end end)
ns.WatchFrame(foot, "raid company foot")
TL.companyFoot = foot

function TL.CompanyFoot(tale, y)
    local n = N(tale and tale.hostOthers, 0)
    if not tale or tale.kind ~= "raid" or n <= 0 then foot:Hide() return 0 end
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -y)
    foot.text:SetText("|cff" .. TL.MUTED .. "and " .. n .. (n == 1 and " other" or " others") .. " of the host|r")
    foot:Show()
    return 22
end

-- the drawer card: the rows by why they are here
function TL.ShowRaidCompany()
    local tale, card = TL.tale, TL.cardView
    if not tale or not card then return end
    card.key = "raid:company"
    card.name:SetText("The company")
    card.line:SetText("|cff" .. TL.MUTED .. "Who stood with you in the raid|r")
    local lines = {}
    for _, p in ipairs(tale.party or {}) do
        local why = WHY[p.why or ""] or "There on the night."
        lines[#lines + 1] = (p.first or "?") .. ": |cff" .. TL.MUTED .. why .. "|r"
    end
    local n = N(tale.hostOthers, 0)
    if n > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cff" .. TL.MUTED .. n .. (n == 1 and " other" or " others") .. " of the host were with you. They are counted, not named, and nothing about them is kept.|r"
    end
    card.body:SetText(table.concat(lines, "\n"))
    card.figure:Hide()
    TL.ShowDrawer("company")
end

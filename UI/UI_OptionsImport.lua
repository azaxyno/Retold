local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Companions & People > Other addons (1.2): which of your other
-- addons Retold may read people from, how much of each, and the three
-- ways it keeps up (Features/People/ImportCore.lua). The Ready to Pull
-- page's "Source settings" button opens this section (key "IMPORT").
-- Everything is read on this PC from the other addon's saved data and
-- nothing is written to it or sent anywhere.
-- Below: the people you hid on the Ready to Pull page, each with a way back.
-- =========================================================
local O = UI.options
local K = O.kit
if not O.Section then return end

local HIDDEN_MAX = 4

do
    local sec = O.Section("PEOPLE", 15, "IMPORT", "Other addons")
    sec:Text(function()
        local found = {}
        for _, def in ipairs(ns.ImportSources and ns.ImportSources() or {}) do
            if def.addon and ns.ImportAddonLoaded(def.addon) then found[#found + 1] = tostring(def.label or def.id) end
        end
        if #found == 0 then return "None of Social Diary, Total RP 3 or Road to Sixty is loaded for this character." end
        return "Found for this character: " .. table.concat(found, ", ") .. "."
    end)
    sec:Text("Read on this PC from their saved data. Nothing is changed in those addons and nothing is sent.")
    sec:Rows({
        { key = "importSocialDiary", label = "Social Diary",
          names = { INKED = "People I inked in", FREQUENT = "Inked, and often together", OFF = "Off" },
          tip = "People you wrote into your Social Diary on purpose. 'Often together' also offers people you ran with again and again." },
        { key = "importTrp3", label = "Total RP 3",
          names = { RELATIONS = "Relations and notes", ENRICH = "Only link my companions", OFF = "Off" },
          tip = "People you gave a relation or a note in Total RP 3. 'Only link my companions' adds nobody: it only fills in details for companions you already have." },
        { key = "importRoadToSixty", label = "Road to Sixty",
          names = { RECEIPTS = "Runs as times together", PARTNERS = "Runs, and repeat partners", OFF = "Off" },
          tip = "Its group runs count as times together for the companions you have. 'Repeat partners' also offers people you ran with often." },
    })
    sec:Number("importRepeatRuns", "Runs together to count as often",
        "How many runs with the same person make them someone you ran with often.", { gapAbove = 4 })
    sec:Rows({
        { key = "importStage", label = "Refresh the Ready to Pull list at login",
          tip = "Reads your other addons quietly once after you log in. Off: the list is read only when you open From other addons." },
        { key = "importEnrich", label = "Link other addons' details to my companions",
          tip = "For people already on your wall: fills in empty details such as a note or relation. Never overwrites what you wrote." },
        { key = "importAutoAdd", label = "Add people I marked in other addons by themselves",
          tip = "People you marked on purpose (inked in Social Diary, a relation in Total RP 3) come onto the wall without asking. Everyone else still waits on the Ready to Pull list. People marked 'avoid' are never added." },
    }, { gapAbove = 4 })

    -- the people hidden on the Ready to Pull page, each with a way back
    sec:Text(function()
        local list = ns.ImportDismissedList and ns.ImportDismissedList() or {}
        if #list == 0 then return "Nobody is hidden. People you Hide on the Ready to Pull page are listed here." end
        return string.format("Hidden from Ready to Pull: %d. Click a name to show them again.", #list)
    end, { gapAbove = 12 })
    local btns = {}
    for i = 1, HIDDEN_MAX do
        local b = K.Button(sec.frame, "", "They can be offered on the Ready to Pull list again.", function(self)
            if self.key then ns.ImportClearDismissed(self.key) pcall(ns.ImportRefresh, "option") end
            UI.RefreshOptionsPage()
        end, "tool")
        btns[i] = b
    end
    local clear = K.Button(sec.frame, "Clear hidden people", "Everyone hidden can be offered again.", function()
        ns.ImportClearDismissed()
        pcall(ns.ImportRefresh, "option")
        UI.RefreshOptionsPage()
    end, "tool")
    local all = { unpack(btns) }
    all[#all + 1] = clear
    O.importHiddenBtns = btns
    sec:Buttons(all, { shown = function() return #(ns.ImportDismissedList and ns.ImportDismissedList() or {}) > 0 end, before = function()
        local list = ns.ImportDismissedList and ns.ImportDismissedList() or {}
        for i, b in ipairs(btns) do
            local e = list[i]
            b.key = e and e.key or nil
            if e then b:SetText(e.key .. " (show again)") end
            b:SetShown(e ~= nil)
        end
        clear:SetShown(#list > 0)
    end })
end

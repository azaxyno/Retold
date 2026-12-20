local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE QUILL'S MENU AND ITS STATE (0.8.2; Build 6A: the old room's quill in
-- the inkwell left; the desk's quill, UI_StudyQuill.lua, is the one quill).
-- A click starts a recording; while one runs, a click opens its menu:
-- Pause, Mark this moment, Stop. Stopping asks first, and then "Write this
-- story now?" comes as it always did.
--   UI.QuillState()            "idle", "recording" or "paused"
--   UI.OpenQuillMenu(anchor, opts)   the menu under `anchor`
--   UI.RefreshQuill()          notes the state (and checks a run goes on)
-- =========================================================

-- What the quill does now (also what the tests read)
function UI.QuillState()
    local run = ns.GetActiveAdventure()
    if not run then return "idle" end
    return run.paused and "paused" or "recording"
end

-- End this adventure? End (saved to the Journal), Discard (nothing of it
-- is kept, at once: one Discard is final) or Keep recording (also Escape)
local function AskStop(run)
    UI.ShowPrompt("|cffffd100End this adventure?|r\n|cffd7c4a3End saves " .. tostring(run.title or "it") ..
        " to your Journal, waiting for its story. Discard throws it away.|r",
        "End adventure", function() if Retold_EndRun then Retold_EndRun() end end,
        "|cffa0302aDiscard|r", function()
            if ns.GetActiveAdventure() ~= run then return end
            local ok, msg = ns.DiscardActiveRun()
            UI.SetStatus(ok and ("Discarded " .. msg .. ".") or msg, ok and "info" or "error")
        end,
        "Keep recording", nil)
end

function UI.OpenQuillMenu(anchor, opts)
    local run = ns.GetActiveAdventure()
    if not run or not anchor then return end
    opts = opts or {}
    opts.width = opts.width or 190
    return UI.OpenMenu(anchor, {
        { text = tostring(run.title or "Adventure"), head = true },
        { text = run.paused and "|cff5cb85cResume|r" or "Pause", fn = function() Retold_ToggleRunPause() UI.RefreshQuill() end },
        { text = "Mark this moment", disabled = run.paused, fn = function()
            local ok, msg = ns.MarkOwnMoment(nil)
            UI.SetStatus(msg, ok and "good" or "error")
        end },
        { text = "|cffa0302aStop...|r", fn = function() AskStop(run) end },
    }, opts)
end

-- (shown while a run records, for the check below)
UI.quillWatch = CreateFrame("Frame", nil, UIParent)
UI.quillWatch:Hide()

function UI.RefreshQuill()
    local state = UI.QuillState()
    UI.quillWatch:SetShown(state ~= "idle")
    if state ~= UI.quillSaid then
        UI.quillSaid = state
        ns.Debug("ui", "quill: " .. state)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("quill", state) end
    end
end

ns.Listen("runChanged", function() UI.RefreshQuill() end)
if ns.OnRun then ns.OnRun("ended", function() UI.RefreshQuill() end) end
-- (while a run records, it checks once a second that the run goes on)
do
    local acc = 0
    UI.quillWatch:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 1 then return end
        acc = 0
        UI.RefreshQuill()
    end)
end
ns.On("PLAYER_LOGIN", function() UI.RefreshQuill() end)

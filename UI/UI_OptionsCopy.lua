local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Story templates (1.4: was Clipboard & Export; Copy for RP, its
-- Ctrl+C, copy tabs and RP template are gone): the optional templates for
-- your own AI, for Tell it richer. The tab's inside key stays COPY, so a
-- saved last page and the search still find it. Rows are built from
-- ns.SETTINGS like every tab.
-- =========================================================
local O = UI.options
local K = O.kit

-- ---------------------------------------------------------
-- Optional AI story templates (last on the tab, quietly)
-- ---------------------------------------------------------
do
    local sec = O.Section("COPY", 30, "TEMPLATES", "Optional AI story templates")
    sec:Text("|cffd8dee9A richer telling of a book:|r " .. K.MUTED .. "open a run in the Journal and click |cffffd100Tell it richer...|r" .. K.MUTED ..
        ": the adventure is already selected, so press Ctrl+C, paste it into any AI chat, then paste the story it writes back on the same page. " ..
        "Advanced: make a template below a skill in your AI (Dungeon: 'use " .. ns.STORY_SKILLS.dungeon .. "', Adventure: 'use " .. ns.STORY_SKILLS.world ..
        "', Raid: 'use " .. ns.STORY_SKILLS.raid .. "', Solo: 'use " .. ns.STORY_SKILLS.volume .. "') and tick My AI already has the Retold skill.|r", { muted = false })
    local dBtn = K.Button(sec.frame, "Dungeon Template", "The template for a dungeon's story.", function() UI.OpenSkillTemplateModal("STORY") end)
    local aBtn = K.Button(sec.frame, "Adventure Template", "The template for an open-world adventure's story.", function() UI.OpenSkillTemplateModal("ADVENTURE") end)
    local rBtn = K.Button(sec.frame, "Raid Template", "The template for a raid night's story.", function() UI.OpenSkillTemplateModal("RAID") end)
    local vBtn = K.Button(sec.frame, "Solo Template", "The template for a solo book's story.", function() UI.OpenSkillTemplateModal("VOLUME") end)
    for _, b in ipairs({ dBtn, aBtn, rBtn, vBtn }) do b:SetIcon(UI.ICONS.STORY, 16) end
    UI.SetButtonLabels(dBtn, "Dungeon Template", "Dungeon")
    UI.SetButtonLabels(aBtn, "Adventure Template", "Adventure")
    UI.SetButtonLabels(rBtn, "Raid Template", "Raid")
    UI.SetButtonLabels(vBtn, "Solo Template", "Solo")
    sec:Buttons({ dBtn, aBtn, rBtn, vBtn })
    sec:Rows({
        { key = "storyFirstNames", label = "Natural name mix",
          tip = "On (default): the story templates ask the AI for a person's full name on first mention in a chapter and their first name after that. Off: full names every time. If you use a skill, copy the template again after changing it." },
        { key = "aiSkill", label = "My AI already has the Retold skill",
          tip = "Off (default): Tell it richer copies the adventure with the story rules, so any AI chat can write it. On: it copies the adventure alone, for an AI that already has a story template as a skill. The same tick is on the Tell it richer page." },
    })
    sec:Text("Which AI and which plan? See the README's Requirements section.")
end

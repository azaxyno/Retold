local ADDON_NAME, ns = ...

-- =========================================================
-- A story's format (0.8.2 plan, part 8): old stories keep working.
--
-- Every story carries the format it was written in (st.format; a story
-- from before 0.8.1's part 8 has none, which is 0). When a book opens,
-- ns.UpgradeStory brings its text to today's format, silently: the steps
-- below run once each, in order, and the colors are brought up to date
-- (the auto-color that used to run on its own in UI_StoryBook.lua).
-- The text as it was before the first change is kept untouched in
-- st.original, in case it is ever needed. A story whose words were
-- untouched keeps a clean seal (StoryTrust.lua): the addon's own upgrade
-- is never an "edit".
--
-- STORY FORMAT STEPS. Rules, as for the saved data's steps:
--   * Add a new step at the END with the next number, and raise
--     ns.STORY_FORMAT to it. Never reorder, renumber or delete a step.
--   * A step gets the text and the story and returns the new text. It
--     must leave a text it does not recognise as it is.
--   * Every step has a case on old text in Dev/harness/scenarios/stories.lua.
-- A new import, a built-in book and a shared book are in today's format.
-- =========================================================

ns.STORY_FORMAT_STEPS = {
    { n = 1, name = "0.8.1: an old Quick Chronicle's note becomes the Quick Book's label",
      run = function(text)
        -- 0.6.x Quick Chronicles opened with a note that pointed to buttons
        -- that are gone ("... open the Full Log, click Copy for AI ...");
        -- the book showed it as the first paragraph. Today's label is read
        -- by the title page and kept off the pages.
        local out, n, changed = {}, 0, false
        for line in (text .. "\n"):gmatch("([^\n]*)\n") do
            n = n + 1
            if n <= 8 and not changed and ns.StripColors(line):match("^%s*Quick Chronicle, written by RP Chronicler without AI") then
                local color = line:match("^%s*(|c%x%x%x%x%x%x%x%x)")
                -- (the label of its day; step 2 words it as today)
                local label = "A Quick Book, written by RP Chronicler without AI."
                line = color and (color .. label .. "|r") or label
                changed = true
            end
            out[#out + 1] = line
        end
        if not changed then return text end
        if out[#out] == "" and text:sub(-1) ~= "\n" then table.remove(out) end
        return table.concat(out, "\n")
      end },
    { n = 2, name = "0.8.3: the built-in book's label in today's words",
      run = function(text)
        -- "A Quick Book, written by Retold without AI." becomes "Told
        -- by the built-in writer, ...": the title page shows the label of
        -- every built-in book the same way. The tale itself is not rewritten.
        local old = "A Quick Book, written by RP Chronicler without AI."
        local now = ns.NarratorWords().lines["label"]
        local out, n, changed = {}, 0, false
        for line in (text .. "\n"):gmatch("([^\n]*)\n") do
            n = n + 1
            if n <= 10 and not changed and ns.StripColors(line):match("^%s*(.-)%s*$") == old then
                local color = line:match("^%s*(|c%x%x%x%x%x%x%x%x)")
                line = color and (color .. now .. "|r") or now
                changed = true
            end
            out[#out + 1] = line
        end
        if not changed then return text end
        if out[#out] == "" and text:sub(-1) ~= "\n" then table.remove(out) end
        return table.concat(out, "\n")
      end },
    -- Add new steps here: { n = 3, name = "0.8.x: ...", run = function(text, st) return text end },
}
ns.STORY_FORMAT = #ns.STORY_FORMAT_STEPS

-- A story that just came in is in today's format: no steps, no original
function ns.StampStoryFormat(st)
    if type(st) ~= "table" then return end
    st.format = ns.STORY_FORMAT
    st.original = nil
end

-- Brings one story to today's format and colors. Returns true when its
-- text changed. Safe to call on every open: it does nothing once done.
function ns.UpgradeStory(st)
    if type(st) ~= "table" or type(st.story) ~= "string" or st.story == "" then return false end
    local fmt = tonumber(st.format) or 0
    local recolor = st.autoColored ~= ns.AUTOCOLOR_VERSION
    if fmt >= ns.STORY_FORMAT and not recolor then return false end
    local before = st.story
    local wordsClean = type(st.trust) == "table" and st.trust.words == ns.StoryFingerprint(before)
    local text = before
    for _, step in ipairs(ns.STORY_FORMAT_STEPS) do
        if fmt < step.n then
            local ok, out = pcall(step.run, text, st)
            if not ok or type(out) ~= "string" then
                -- the later steps wait; the next open tries again
                ns.Debug("error", "story format step " .. step.n .. " failed (" .. step.name .. "): " .. tostring(out))
                break
            end
            text = out
            fmt = step.n
        end
    end
    -- 0.5.3: the stored text is auto-colored once (markers kept), and
    -- again when the colors change (StoryDecor.lua)
    if recolor then
        local shown = ns.CleanStoryHeader(ns.NormalizeStoryText(text))
        local ok, colored = pcall(ns.AutoColorStory, shown, st)
        if ok and type(colored) == "string" then
            text = colored
            st.autoColored = ns.AUTOCOLOR_VERSION
        end
    end
    st.format = fmt
    if text == before then return false end
    if st.original == nil and not st.example then st.original = before end
    st.story = text
    st.emblemCache = nil
    if wordsClean then st.trust.words = ns.StoryFingerprint(text) end
    ns.Debug("info", string.format("story upgraded to format %d: %s (%d to %d chars, original kept)",
        fmt, tostring(st.title), #before, #text))
    return true
end

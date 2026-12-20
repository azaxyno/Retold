local ADDON_NAME, ns = ...

-- =========================================================
-- Story Book: metadata parsed from an imported story
-- The templates ask the AI for:
--   line 1: "Title: <story title>" (0.6.1: the AI names the story; the
--           addon reads this line and never guesses a title from prose)
--   line 2: <dungeon or region> | <duration> | <zone>
--   line 3 (optional): Date: ... | Party: ...
--   0.8.0: "Cover: <one line for the front cover>" and
--           "Back cover: <a short summary>" right under the header (or at
--           the very end); the import keeps them for the covers and takes
--           them out of the story
--   chapter headers "Chapter N: ..." and a footer line
--   "Bosses: N | Wipes: N | Deaths: N"
-- Anything missing falls back to the run's own data.
-- =========================================================
local function Trim(s) return (s or ""):match("^%s*(.-)%s*$") end

-- 0.6.0: the story's own line 2 sometimes repeats the place
-- ("Zephras Isle - Valanaar | 17m 18s | Zephras Isle - Valanaar"). Drop the
-- last part when the first part already names it. Colors are kept.
function ns.CleanStoryHeader(text)
    if type(text) ~= "string" or text == "" then return text end
    local lines, seen, idx = {}, 0, nil
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        table.insert(lines, line)
        if not idx and Trim(ns.StripColors(line)) ~= "" then
            seen = seen + 1
            if seen == 2 then idx = #lines end
        end
    end
    if not idx then return text end
    local line = lines[idx]
    local s1, e1 = line:find("%s+|%s+")
    if not s1 then return text end
    local s2, e2 = line:find("%s+|%s+", e1 + 1)
    if not s2 or line:find("%s+|%s+", e2 + 1) then return text end
    local last, tail = line:sub(e2 + 1), ""
    while last:find("|r%s*$") do
        last = last:gsub("|r%s*$", "", 1)
        tail = tail .. "|r"
    end
    local first = Trim(ns.StripColors(line:sub(1, s1 - 1))):lower()
    last = Trim(ns.StripColors(last)):lower()
    if last == "" or not first:find(last, 1, true) then return text end
    lines[idx] = line:sub(1, s2 - 1) .. tail
    return table.concat(lines, "\n")
end

-- Drops the "Title: " label from the first "Title:" line (colors kept)
function ns.StripTitleLabel(text)
    if type(text) ~= "string" then return text end
    local out, n, done = {}, 0, false
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        if not done and n < 3 and Trim(ns.StripColors(line)) ~= "" then
            n = n + 1
            local plain = Trim(ns.StripColors(line)):gsub("^#+%s*", "")
            if plain:match("^[Tt]itle:") then
                line = line:gsub("[Tt]itle:%s*", "", 1)
                done = true
            elseif plain:match("^@[Tt]itle") then
                line = line:gsub("@[Tt]itle:?%s*", "", 1)
                done = true
            end
        end
        table.insert(out, line)
    end
    if out[#out] == "" and text:sub(-1) ~= "\n" then table.remove(out) end
    return table.concat(out, "\n")
end

-- 0.8.0: the cover lines. Returns "front" or "back" and the words, or nil.
local function CoverLine(plain)
    local l = Trim(plain):gsub("^#+%s*", "")
    local t = l:match("^[Bb]ack[%s%-]*[Cc]over:%s*(.-)%s*$")
    if t then return "back", t end
    t = l:match("^[Ff]ront[%s%-]*[Cc]over:%s*(.-)%s*$") or l:match("^[Cc]over:%s*(.-)%s*$")
    if t then return "front", t end
    return nil
end
-- 0.8.0: the built-in book's highlight card, three header lines
-- ("Closest call: ...", "Hardest fight: ...", "Item of the run: ...").
-- Returns the label and the words, or nil.
ns.HIGHLIGHT_LABELS = { "Closest call", "Hardest fight", "Item of the run" }
function ns.HighlightLine(plain)
    local l = Trim(ns.StripColors(tostring(plain or "")))
    for _, label in ipairs(ns.HIGHLIGHT_LABELS) do
        local words = l:match("^" .. label .. ":%s*(.-)%s*$")
        if words and words ~= "" then return label, words end
    end
    return nil
end
local function Clip(t, max)
    if #t <= max then return t end
    return (t:sub(1, max):match("^(.*[%.!?])%s") or t:sub(1, max))
end
-- Takes the cover lines out of a story (colors and the rest kept)
function ns.StripCoverLines(text)
    if type(text) ~= "string" or not text:lower():find("cover:", 1, true) then return text end
    local out, n, total = {}, 0, 0
    for _ in (text .. "\n"):gmatch("([^\n]*)\n") do total = total + 1 end
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        local plain = ns.StripColors(line)
        if not ((n <= 10 or n > total - 6) and CoverLine(plain)) then table.insert(out, line) end
    end
    if out[#out] == "" and text:sub(-1) ~= "\n" then table.remove(out) end
    return (table.concat(out, "\n"):gsub("\n\n\n+", "\n\n"))
end

function ns.ParseStoryMeta(text)
    local meta = { chapters = {} }
    -- (a telling's short tale stands after the footer: read the book without
    -- it, or the footer is no longer among the last lines)
    if type(text) == "string" and ns.TakeShortTale and text:lower():find("short tale:", 1, true) then
        local ok, body = pcall(ns.TakeShortTale, ns.NormalizeStoryText(text))
        if ok and type(body) == "string" and body ~= "" then text = body end
    end
    local plain = ns.StripColors(ns.NormalizeStoryText(text or ""))
    plain = plain:gsub("|T.-|t", ""):gsub("|A.-|a", "")
    local lines = {}
    for line in (plain .. "\n"):gmatch("([^\n]*)\n") do
        line = Trim(line)
        if line ~= "" then table.insert(lines, line) end
    end
    if #lines == 0 then return meta end
    -- 0.6.1: the title is the "Title:" line in the first three lines. A
    -- story without one keeps the run's title (the player can rename it).
    local titleAt
    for i = 1, math.min(3, #lines) do
        local t = lines[i]:gsub("^#+%s*", ""):match("^[Tt]itle:%s*(.-)%s*$")
        if t and t ~= "" then meta.title = t:sub(1, 120); titleAt = i; break end
    end
    -- 0.6.3: a story from an older template has no "Title:" label; when
    -- line 2 is the "<place> | <duration> | <zone>" header, line 1 is the title
    if not titleAt and #lines >= 2 and lines[2]:find("|", 1, true)
        and not lines[1]:find("|", 1, true) and not lines[1]:match("^[Cc]hapter%s") and #lines[1] <= 120 then
        meta.title = lines[1]:gsub("^#+%s*", ""):gsub("^@[Tt]itle:?%s*", "")
        titleAt = 1
    end
    -- 0.6.4: "@title ..." or a heading line ("# ...", or a short first line
    -- that isn't a sentence or a chapter) is the title too, so a story
    -- whose AI dropped the "Title:" label never takes the zone's name
    if not titleAt then
        local first = lines[1]
        local t = first:match("^@[Tt]itle:?%s*(.-)%s*$") or first:match("^#+%s*(.-)%s*$")
        if not t and #first <= 100 and not first:find("|", 1, true) and not first:match("^[Cc]hapter%s")
            and not first:match("[%.!?\"]$") and not first:lower():match("^%a+ ?%a*:%s") then
            t = first
        end
        if t and t ~= "" then meta.title = t:sub(1, 120); titleAt = 1 end
    end
    local second = lines[(titleAt or 1) + 1] or ""
    if second:find("|", 1, true) then
        local parts = {}
        for piece in (second .. "|"):gmatch("([^|]*)|") do table.insert(parts, Trim(piece)) end
        meta.instance = parts[1] ~= "" and parts[1] or nil
        meta.duration = parts[2] ~= "" and parts[2] or nil
        meta.zone = parts[3] ~= "" and parts[3] or nil
        -- 0.5.0: "Zephras Isle | 29m | Zephras Isle" - the zone said twice
        if meta.zone and meta.instance and meta.instance:lower():find(meta.zone:lower(), 1, true) then meta.zone = nil end
    end
    -- (a header field starts its line or follows a bar; the first one
    -- found counts, so "the party: ..." in a cover's words never does)
    local function Field(line, label)
        return line:match("^%s*" .. label .. ":%s*([^|]+)") or line:match("|%s*" .. label .. ":%s*([^|]+)")
    end
    for i = 2, math.min(#lines, 6) do
        local line = lines[i]
        if not CoverLine(line) then
            local d = Field(line, "[Dd]ate")
            -- (a shared copy from an older version lost its bars: the date
            -- ends where "Party:" starts)
            if d and not meta.date then meta.date = Trim((d:gsub("%s*[Pp]arty:.*$", ""))) end
            local party = Field(line, "[Pp]arty") or (d and line:match("[Dd]ate:.-%s[Pp]arty:%s*([^|]+)"))
            if party and not meta.party then meta.party = Trim(party) end
        end
    end
    for _, line in ipairs(lines) do
        if line:match("^[Cc]hapter%s+[%w]+") then
            table.insert(meta.chapters, line)
        end
    end
    for i = 2, math.min(#lines, 12) do
        if lines[i]:match("^[Cc]hapter%s") then break end
        local label, words = ns.HighlightLine(lines[i])
        if label then
            meta.highlights = meta.highlights or {}
            table.insert(meta.highlights, label .. ": " .. Clip(words, 120))
        end
    end
    for i, line in ipairs(lines) do
        if i <= 8 or i > #lines - 5 then
            local which, words = CoverLine(line)
            if which == "front" and words ~= "" then meta.cover = meta.cover or Clip(words, 200) end
            if which == "back" and words ~= "" then meta.back = meta.back or Clip(words, 600) end
        end
    end
    for i = #lines, math.max(1, #lines - 4), -1 do
        local line = lines[i]:lower()
        local b = line:match("boss[%w%s]-:%s*(%d+)") or line:match("bosses[%w%s]-:%s*(%d+)")
        local w = line:match("wipes?:%s*(%d+)")
        local de = line:match("deaths?:%s*(%d+)")
        local fo = line:match("foes[%w%s]-:%s*(%d+)")
        local qu = line:match("quests?[%w%s]-:%s*(%d+)")
        local lv = line:match("levels?[%w%s]-:%s*([%d%s%->]+%d)")
        if b or w or de or fo or qu or lv then
            meta.kills = meta.kills or tonumber(b)
            meta.wipes = meta.wipes or tonumber(w)
            meta.deaths = meta.deaths or tonumber(de)
            meta.foes = meta.foes or tonumber(fo)
            meta.quests = meta.quests or tonumber(qu)
            meta.levels = meta.levels or (lv and Trim(lv))
        end
    end
    return meta
end

-- Book fields with fallbacks to the run's data. Edited fields win.
function ns.GetBookInfo(adv)
    local b = (adv and type(adv.book) == "table") and adv.book or {}
    -- 0.6.5: each member once ("Corwin" and "Corwin Hale" are one)
    local partyNames = {}
    local roster = ns.MergedRoster and ns.MergedRoster((adv and adv.participants) or {}) or ((adv and adv.participants) or {})
    for _, p in ipairs(roster) do table.insert(partyNames, p.name) end
    local info = {
        title = b.title or (adv and adv.title) or "Untitled Story",
        instance = b.instance or (adv and (adv.instanceName or adv.zone)) or "",
        zone = b.zone or (adv and adv.zone) or "",
        duration = b.duration or ns.FormatDuration(ns.GetRunDuration(adv)),
        date = b.date or (adv and adv.startDate) or "",
        party = b.party or table.concat(partyNames, ", "),
        kills = b.kills or #((adv and adv.bossKills) or {}),
        wipes = b.wipes or (adv and adv.wipes) or 0,
        deaths = b.deaths or (adv and adv.deaths) or 0,
        foes = b.foes or (adv and adv.foesDefeated) or 0,
        quests = b.quests or (adv and adv.questsDone) or 0,
        levels = b.levels or (adv and ns.GetRunLevels(adv)) or "",
        chapters = b.chapters or {},
        kind = (adv and adv.kind) or "world",
    }
    -- 0.6.5: a dungeon or raid saved before the instance name was
    -- recorded was named after the city at its entrance (Orgrimmar): its
    -- first boss tells the real place (Ragefire Chasm)
    if adv and info.kind ~= "world" and (info.instance == "" or info.instance == adv.zone) then
        local real
        for i, boss in ipairs(type(adv.bossKills) == "table" and adv.bossKills or {}) do
            if real or i > 4 or not ns.JournalInstanceOfBoss then break end
            real = ns.JournalInstanceOfBoss(boss)
        end
        if real and real ~= "" then
            if info.zone == "" then info.zone = info.instance end
            info.instance = real
        end
    end
    -- an old book's party line kept the duplicates: merge it the same way
    -- (a short name goes when exactly one full name starts with it)
    if b.party then
        local names, firsts = {}, {}
        for n in tostring(b.party):gmatch("[^,]+") do
            n = Trim(n)
            if n ~= "" then table.insert(names, n) end
        end
        for _, n in ipairs(names) do
            local f = n:match("^(%S+)%s+%S")
            if f then firsts[f] = (firsts[f] or 0) + 1 end
        end
        local keep, seen = {}, {}
        for _, n in ipairs(names) do
            if not seen[n] and not (not n:find("%s") and firsts[n] == 1) then table.insert(keep, n) end
            seen[n] = true
        end
        info.party = table.concat(keep, ", ")
    end
    if info.zone ~= "" and info.zone:lower() == (info.instance or ""):lower() then info.zone = "" end
    -- a shared copy saved by an earlier build kept "Party: ..." in its date
    if type(info.date) == "string" then info.date = Trim((info.date:gsub("%s+[Pp]arty:.*$", ""))) end
    -- (1.4 Pass 1b: no long dash on a title page or a cover card)
    if ns.NoLongDash then
        for _, k in ipairs({ "title", "date", "instance", "zone", "duration" }) do info[k] = ns.NoLongDash(info[k]) end
    end
    info.name = info.title
    return info
end

-- 0.8.1: whether a name on a book's party line is this roster member:
-- the same name, or one of them is the other with a family name after it
-- ("Mortodefame" and "Mortodefame Astu"), realms and colours left out
function ns.SameMember(lineName, rosterName)
    local a = Trim(ns.StripColors(tostring(lineName or "")):gsub("%-[^%s]*$", ""):gsub("%s*%(.-%)", "")):lower()
    local b = Trim(tostring(rosterName or ""):gsub("%-[^%s]*$", "")):lower()
    if a == "" or b == "" then return false end
    return a == b or a:sub(1, #b + 1) == b .. " " or b:sub(1, #a + 1) == a .. " "
end

-- 0.8.1: the people of a story, as its party scene shows them: the run's
-- roster (each person once), kept to the people its party line names when
-- that line names any of them, so the scene and the party line always list
-- the same people (a built-in book showed five figures over a party of three)
function ns.StoryParty(st)
    local roster = ns.MergedRoster and ns.MergedRoster((st and st.participants) or {}) or {}
    local line = type(st) == "table" and type(st.book) == "table" and st.book.party
    if type(line) ~= "string" or line == "" then return roster end
    local names = {}
    for n in ns.StripColors(line):gmatch("[^,]+") do
        n = Trim(n)
        if n ~= "" then names[#names + 1] = n end
    end
    local keep = {}
    for _, p in ipairs(roster) do
        for _, n in ipairs(names) do
            if ns.SameMember(n, p.name) then keep[#keep + 1] = p break end
        end
    end
    -- a line that names nobody of the roster (written another way) keeps them all
    if #keep == 0 then return roster end
    return keep
end

-- The place line of a cover or title page (part 7): the instance, then at
-- most two more places, each name once ("Blackfathom Deeps, Blackfathom
-- Deeps, Ashenvale, Zoram'gar Outpost, ..." was shown in full)
function ns.BookPlace(info)
    if type(info) ~= "table" then return "" end
    local out, seen = {}, {}
    local function Put(text)
        for piece in tostring(text or ""):gmatch("[^,]+") do
            for part in (piece .. " - "):gmatch("(.-) %- ") do
                part = Trim(part)
                local low = part:lower()
                if part ~= "" and not seen[low] and #out < 3 then
                    seen[low] = true
                    table.insert(out, part)
                end
            end
        end
    end
    Put(info.instance)
    Put(info.zone)
    return table.concat(out, ", ")
end

-- 0.5.0: "[Shot 3]" markers place screenshots in the exported page; the
-- reader and the plain text leave them out
function ns.StripShotMarkers(text)
    -- [Shot 3] (before 0.6.3) and [Shot TPX8OK-3]
    text = (text or ""):gsub("%s*%[[Ss][Hh][Oo][Tt]%s*[%w]*%-?%d+%]", "")
    return text
end

-- 0.6.2: "Copy for viewer". The game writes SavedVariables only at logout,
-- so a story imported this session isn't on disk yet. This text carries it
-- to StoryViewer.html by copy and paste: "@key value" lines, then "@story"
-- and the story itself (colors and [Shot N] markers kept).
local function OneLine(v)
    return (tostring(v or ""):gsub("[\r\n]+", " "))
end

function ns.BuildViewerText(st)
    if type(st) ~= "table" or not st.story then return "" end
    local info = ns.GetBookInfo(st)
    local out = { "Retold story for StoryViewer.html (paste it there)" }
    local function Put(key, v)
        if v ~= nil and v ~= "" then table.insert(out, "@" .. key .. " " .. OneLine(v)) end
    end
    Put("title", info.name)
    Put("zone", info.instance ~= "" and info.instance or info.zone)
    Put("date", info.date)
    Put("start", st.startTime and math.floor(st.startTime))
    local endT = st.endTime
    if not endT and st.startTime and (tonumber(st.duration) or 0) > 0 then endT = st.startTime + st.duration end
    Put("end", endT and math.floor(endT))
    Put("duration", tonumber(st.duration) and math.floor(st.duration))
    -- 0.6.3: the Run ID, and each shot as "<ID> <time> <file name> <caption>"
    Put("run", ns.RunCode(st))
    Put("version", st.importedWith or st.addonVersion)
    for i, sh in ipairs(st.shots or {}) do
        if type(sh) == "table" and sh.at then
            local file = sh.file or ns.ShotFileStem(sh.at) or "-"
            Put("shot", ns.ShotId(st, sh, i) .. " " .. math.floor(sh.at) .. " " .. file .. " " .. OneLine(sh.description))
        end
    end
    for name, kind in pairs(ns.GetRunBossKinds(st)) do Put("boss", kind .. " " .. name) end
    -- 0.8.0: the party and their classes, so the page colours people as the book does
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" and p.name ~= "" then
            Put("who", (ns.ClassToken(p.classFile) or ns.ClassToken(p.class) or "-") .. " " .. p.name)
        end
    end
    -- 0.6.4: items as "<quality> <class> <subclass> <name>", for colors and icons
    for name, it in pairs(ns.RunItems(st)) do
        Put("item", (it.q or 1) .. " " .. (it.cls or -1) .. " " .. (it.sub or -1) .. " " .. name)
    end
    -- 0.6.3: the run's key moments for the viewer's timeline
    local run = ns.StoryRun(st)
    for _, line in ipairs(ns.TimelineMarks(run)) do Put("mark", line) end
    table.insert(out, "@story")
    table.insert(out, (tostring(st.story):gsub("||", "|")))
    -- Pipes doubled, so the copy box shows the color codes as text and the
    -- clipboard keeps them (the viewer turns || back into |)
    return (table.concat(out, "\n"):gsub("|", "||"))
end

-- 0.6.3: StoryViewer.html's address, to paste into a browser. An addon
-- can't see where the game is installed, so Retold never guesses:
-- StoryViewer.html shows its own address with a Copy button, the player
-- pastes it into the Viewer path box once, and it is kept from then on.
-- A Windows path (E:\World of Warcraft\...) is turned into the
-- browser-ready form ("file:///E:/World%20of%20Warcraft/...").
ns.VIEWER_REL_PATH = "_forever_\\Interface\\AddOns\\Retold\\StoryViewer.html"
ns.VIEWER_PATH_EXAMPLE = "file:///C:/Program%20Files%20(x86)/World%20of%20Warcraft/_forever_/Interface/AddOns/Retold/StoryViewer.html"
function ns.ViewerUrl(path)
    path = tostring(path or ""):gsub("[\r\n]", ""):match("^%s*(.-)%s*$")
    if path == "" then return "" end
    if path:match("^%a:[\\/]") then
        path = "file:///" .. path:gsub("\\", "/")
    elseif path:match("^\\\\") then
        path = "file:" .. path:gsub("\\", "/")
    end
    if path:match("^file:") then path = path:gsub(" ", "%%20") end
    return path
end
-- The saved address, or "" when the player hasn't pasted one yet
function ns.StoryViewerPath()
    local p = ns.Get("viewerPath")
    return (type(p) == "string" and p:match("%S")) and ns.ViewerUrl(p) or ""
end
function ns.SetStoryViewerPath(path)
    return ns.Set("viewerPath", ns.ViewerUrl(path))
end

-- 0.6.3: the key moments of a run (bosses, wipes, deaths, fights, shots,
-- levels, quests, places, notes) as "HH:MM:SS [TAG] text" lines, for the
-- Story Viewer's timeline. At most 300.
local MARK_TAGS = { "BOSS ENGAGED", "BOSS KILL", "BOSS RESET", "WIPE", "DEATH", "FIGHT", "KILL", "SHOT", "LEVEL",
    "QUEST", "PLACE", "NOTE", "HIGHLIGHT", "MILESTONE", "LOOT" }
function ns.TimelineMarks(run)
    local out = {}
    if type(run) ~= "table" then return out end
    for _, line in ipairs(run.fullTimeline or {}) do
        local stamp, tag = tostring(line):match("^%[(%d%d:%d%d:%d%d)%]%s*%[([%u ]+)")
        if stamp and tag then
            for _, t in ipairs(MARK_TAGS) do
                if tag == t or tag:sub(1, #t + 1) == t .. " " then
                    local text = ns.ApplyRunFixes(run, ns.StripColors(tostring(line):sub(12)))
                    table.insert(out, stamp .. " " .. text:sub(1, 160))
                    break
                end
            end
        end
        if #out >= 300 then break end
    end
    return out
end

-- Story as clean plain text (no color codes or icons), for Discord or forums
function ns.GetStoryPlainText(adv)
    if not adv or not adv.story or adv.story == "" then return "" end
    local text = ns.StripEmblemLines(ns.StripShotMarkers(ns.NormalizeStoryText(adv.story)))
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1")
    text = ns.StripColors(text):gsub("|n", "\n"):gsub("||", "|")
    text = text:gsub("\n\n\n+", "\n\n")
    return Trim(text) .. "\n\n(Chronicle recorded with Retold)"
end

-- 0.8.0: "Previously": the last story before this run with the same
-- character or the same companions, as one header line of the Full Log
-- (title and one sentence), so stories link up as a saga
local function FirstSentence(st)
    local book = type(st.book) == "table" and st.book or {}
    local src = book.back
    if not src or src == "" then
        for line in (ns.StripColors(ns.NormalizeStoryText(st.story or "")) .. "\n"):gmatch("([^\n]*)\n") do
            local l = Trim(line)
            if #l >= 40 and not l:find(" | ", 1, true) and not l:match("^[Tt]itle:") and not l:match("^[Cc]hapter%s")
                and not l:match("^%[") and not l:match("^[Dd]ate:") then
                src = l
                break
            end
        end
    end
    if not src then return nil end
    src = ns.LevelMarkers(src:gsub("|T.-|t", "")):gsub("%[item:[^=%]]*=%s*([^%]]-)%s*%]", "%1"):gsub("%s+", " ")
    local one = src:match("^(.-[%.!?])%s") or src
    return Clip(one, 220)
end
ns.RegisterLogHeader(40, function(adv)
    if not ns.GetStories then return nil end
    local people = {}
    local function Add(n) n = ns.StripRealm(n or "") if n and n ~= "" then people[n:lower()] = true end end
    Add(adv.char)
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do Add(p.name) end
    local started = adv.startTime or time()
    local best
    -- (0.8.3: the books of the run's own character)
    for _, st in ipairs(ns.GetStories(ns.OwnerOf(adv))) do
        if st.runId ~= adv.id and not st.shared and not st.example and (st.startTime or st.importedAt or 0) < started then
            local shares = st.char and people[(ns.StripRealm(st.char) or ""):lower()]
            for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
                if people[(ns.StripRealm(p.name or "") or ""):lower()] then shares = true end
            end
            if shares and (not best or (st.startTime or st.importedAt or 0) > (best.startTime or best.importedAt or 0)) then best = st end
        end
    end
    if not best then return nil end
    local info = ns.GetBookInfo(best)
    local title = ns.StripColors(info.name or best.title or "")
    if title == "" then return nil end
    local one = FirstSentence(best)
    return { "Previously: \"" .. title .. "\"" .. ((info.date or "") ~= "" and (" (" .. info.date .. ")") or "")
        .. (one and (": " .. one) or "") }
end)

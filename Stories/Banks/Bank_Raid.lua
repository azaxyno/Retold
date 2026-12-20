-- Retold - Banks/Bank_Raid.lua (1.1.0, raid writer, phase 2B)
-- The words of a raid night, for the raid realizer
-- (NarratorRaidRealize.lua, through pen.Bank: the book's own seed and
-- cooldown ring). Data only, one table per language. The words that
-- open a night which follows an earlier one are Bank_RaidReturn.lua's.
--
-- A raid is ten, twenty or forty people of whom the book knows a few by
-- name (the inner circle) and the rest only as a crowd. So every line
-- here is safe for a crowd: it tells what the saved facts of the night
-- hold (Dev/RAID_CONTRACT.md) and nothing else. A group is said only
-- when every fact it needs is held:
--   open, band | warband | host    the size of the raid, as a word
--   circle     friends of the inner circle were there ({friends})
--   company    and people beyond them     noCircle   nobody known by name
--   tank, healer    exactly one of the inner circle holds that part
--   wing       the stretch of the place has a name ({wing})
--   later      an act after the first     rest   ten minutes or more of
--              pause before it
--   single     the place holds one lord   again  a later meeting with it
--   lords      the place's own list of lords: many | several
--   meet       a lord told in a paragraph of its own
--   done       every lord of the act fell   longest   the act's longest fight
--   few        some of the company fell to this lord
--   hours, brief    the length of the night   together   no friend left early
--   montage    lords that fell in one meeting each, with no fall of a
--              friend: one | some | many of them
--   wipes      the lord turned them back: once, some (more than once),
--              wall (again and again); the count is Page 2's, never here
--   heavy      a good part of the company fell to this lord
--   firstKill  the recorder had not seen this lord fall before;
--              after (it had turned them back first) | clean
--   wallBreak, wallStand    the wall fell, or stood to the end
--   final      the last lord of the place     killed   it fell
--   long, quick, nofall     the fight's length; nobody lost in it
--   save, fall     a friend of the inner circle kept someone standing,
--                  or fell ({who})
--   noName     the lord has no name the night kept (inner.save.plain)
--   inKill, afterWall, many, lastLord, one, again    (1.3, switch on)
--              what the fight was when a friend fell; "again" is never set
--   callout    a line of the raid's leader that the night kept ({quote})
--   set, bonus | full    the recorder's own set ({set}): the plain line
--                  only; the set's own telling is the sets thread's
--   find       the recorder's own best find ({item})
--   talk       a friend's own line, fit to quote ({who}, {quote});
--              afterWipe | afterKill where it was said; answer, the
--              line another friend gave back ({other}, {reply})
--   none       no lord was met that night
--   end + the night's shape; cleared (every lord open to them fell),
--   more (some still stand)
-- Slots: {me} the recorder, {friends} {who} names in ink, {crowd}
-- {Crowd} "the band" / "the warband" / "the host", {acrowd} {Acrowd} "a
-- small company" / "a company" / "a host", {place}, {lord} {Lord}
-- {lords} lords in ink ("the Candle Twins" inside a sentence), {wing}
-- {Wing}, {tank} {healer}, {quote}, {set}, {item}.
-- Rules for a line:
--  * never a figure or a count as a word ("three times"): a crowd is
--    its word, many tries are "again and again";
--  * never the game's words (raid, boss, pull, wipe, lockout, tier, set
--    bonus, level, loot);
--  * never a stranger's name, spell or blow, never weather, never a mood
--    nobody stated; a lord is named, never "he", "she" or "it";
--  * plain letters, two wordings or more (three where it is said often).
-- In character later: only these wordings change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- ---- the opening ------------------------------------------------
    ["open.band"] = { need = { "open", "band" }, lines = {
        "A small company gathered before {place}.",
        "It was a small company that came to {place}.",
        "They were few, the band that went into {place}.",
    } },
    ["open.warband"] = { need = { "open", "warband" }, lines = {
        "A company gathered before {place}.",
        "It was a full company that came to {place}.",
        "A warband went into {place}.",
    } },
    ["open.host"] = { need = { "open", "host" }, lines = {
        "A host gathered before {place}.",
        "They came to {place} as a host, too many to know each by name.",
        "So many came to {place} that they could only be called a host.",
    } },
    -- how much of a place it is (the game's own list of its lords)
    ["open.lords.many"] = { need = { "lords", "many" }, lines = {
        "Many lords kept {place}, hall after hall.",
        "A long line of lords waited inside.",
        "It was a place of many lords.",
    } },
    ["open.lords.several"] = { need = { "lords", "several" }, lines = {
        "Several lords waited inside.",
        "The place had more than one master.",
        "A handful of lords kept {place}.",
    } },
    -- who the recorder knew among them
    ["open.circle"] = { need = { "circle", "company" }, lines = {
        "{me} went in with {friends} close by, and {crowd} around them.",
        "Among {crowd}, the ones {me} knew best were {friends}.",
        "{friends} were there with {me}; the rest were {crowd}.",
    } },
    ["open.circleOnly"] = { need = { "circle", "noCompany" }, lines = {
        "{me} went in with {friends}.",
        "It was {me} and {friends}, and nobody besides.",
        "{friends} were there with {me}, and that was the whole of them.",
    } },
    ["open.alone"] = { need = { "noCircle" }, lines = {
        "{me} went in as one of {crowd}.",
        "{me} walked in among {crowd}.",
        "{me} was one among {crowd} that night.",
    } },
    ["open.roles"] = { need = { "tank", "healer" }, lines = {
        "{tank} would stand in front and {healer} would do the mending.",
        "{tank} was to hold the front, {healer} to keep them on their feet.",
    } },
    ["open.tank"] = { need = { "tank" }, lines = {
        "{tank} would stand in front.",
        "{tank} was to hold the front.",
    } },
    ["open.healer"] = { need = { "healer" }, lines = {
        "{healer} would do the mending.",
        "{healer} was there to keep them on their feet.",
    } },

    -- ---- the way through --------------------------------------------
    ["enter.wing"] = { need = { "wing" }, lines = {
        "{Wing} came first.",
        "The way led first through {wing}.",
        "{Crowd} began in {wing}.",
    } },
    ["next.wing"] = { need = { "wing", "later" }, lines = {
        "After that the way led into {wing}.",
        "Beyond lay {wing}.",
        "{Wing} was next.",
    } },
    ["next.plain"] = { need = { "later" }, lines = {
        "The way went on.",
        "More of the place lay ahead, and {crowd} went on into it.",
        "{Crowd} went deeper.",
        "There was no stopping, and {crowd} moved on.",
        "{Crowd} did not linger and went further in.",
        "Another stretch opened ahead, and {crowd} took it.",
        "On went {crowd}, into what was left of the place.",
        "{Crowd} pressed forward.",
        "The next of the place was already waiting.",
    } },
    ["rest"] = { need = { "rest" }, lines = {
        "{Crowd} rested a while before going on.",
        "A long pause came before {crowd} moved again.",
        "The way on had to wait: {crowd} rested first.",
    } },
    ["single.meet"] = { need = { "single" }, lines = {
        "Only {lord} waited inside.",
        "No other foe waited there but {lord}.",
        "The place held {lord}, and no other foe worth the name.",
    } },
    ["single.again"] = { need = { "single", "again" }, lines = {
        "{Crowd} went in again.",
        "Once more {crowd} stood before {lord}.",
        "{Crowd} gathered and went back in.",
    } },
    ["single.first"] = { need = { "single", "wipes" }, lines = {
        "The first meeting with {lord} went badly.",
        "{Lord} threw {crowd} back at the first meeting.",
        "The first time, {lord} proved too much for them.",
    } },
    ["single.still"] = { need = { "single", "wall" }, lines = {
        "And still {lord} stood.",
        "{Lord} had not moved.",
    } },
    -- a lord worth a paragraph of its own is met first
    ["meet.lord"] = { need = { "meet" }, lines = {
        "Next in the way stood {lord}.",
        "{Lord} waited further on.",
        "The way led on to {lord}.",
        "Beyond that threshold lay {lord}.",
    } },
    -- every lord of an act fell, and the night went on
    ["act.done"] = { need = { "done" }, lines = {
        "That stretch of the place was behind them.",
        "So much of the place was theirs now.",
        "Behind them that part of the place lay quiet.",
        "Nothing stood behind them any more.",
        "That ground, at least, was theirs.",
        "The way behind them lay still.",
        "It was quiet where they had been.",
        "What had held that ground held it no longer.",
        "They left that part of the place empty of enemies.",
    } },
    ["late.join"] = { need = { "who", "join" }, lines = {
        "{who} joined them late.",
        "{who} was not there at the start, and came in along the way.",
    } },
    ["leave.early"] = { need = { "who", "leave" }, lines = {
        "{who} left before the end.",
        "Before it was over, {who} was gone from among them.",
    } },

    -- ---- lords that fell in one meeting, told together ---------------
    ["montage.one"] = { need = { "montage", "one" }, lines = {
        "{Lord} gave them no trouble.",
        "{Lord} fell without holding them up.",
        "{Lord} fell, and nobody had to face that fight again.",
    } },
    ["montage.some"] = { need = { "montage", "some" }, lines = {
        "{Lords} fell one after the other.",
        "{Lords} fell in turn, and none of them held {crowd} long.",
        "Neither time nor trouble was lost on {lords}.",
    } },
    ["montage.many"] = { need = { "montage", "many" }, lines = {
        "{Lords} and the others after them fell one by one.",
        "{Lords} fell, and more after them, each in a single meeting.",
        "One by one they fell: {lords}, and the rest of that stretch with them.",
    } },

    -- ---- a lord that turned them back ---------------------------------
    ["tries.once"] = { need = { "wipes", "once", "killed" }, lines = {
        "{Lord} threw them back once before giving way.",
        "The first meeting with {lord} went badly; the next did not.",
        "{Lord} had to be faced again before the fight went their way.",
    } },
    ["tries.onceStands"] = { need = { "wipes", "once" }, lines = {
        "{Lord} threw them back, and they did not go in again.",
        "The meeting with {lord} went badly, and it was the only one.",
    } },
    ["tries.some"] = { need = { "wipes", "some" }, lines = {
        "{Lord} turned {crowd} back more than once.",
        "More than once {crowd} went at {lord} and came away beaten.",
        "{Lord} would not yield easily, and {crowd} had to gather and go back in.",
    } },
    ["tries.wall"] = { need = { "wipes", "wall" }, lines = {
        "Again and again {crowd} went in against {lord}, and again and again came out beaten.",
        "{Lord} stood as a wall. {Crowd} broke on that wall, gathered, and broke again.",
        "Time after time they went in against {lord}, and time after time it ended the same way.",
    } },
    ["tries.wall.on"] = { need = { "wipes", "wall" }, lines = {
        "It went on like that for a long while.",
        "So it went, meeting after meeting.",
    } },
    ["cost.few"] = { need = { "few" }, lines = {
        "Not all of {crowd} saw the end of that fight standing.",
        "Some of {crowd} fell along the way.",
        "It was not done without some of {crowd} falling.",
    } },
    ["cost.heavy"] = { need = { "heavy" }, lines = {
        "Many of {crowd} fell before it was over.",
        "It cost {crowd} dearly: many fell.",
        "A good part of {crowd} was down by the end of it.",
    } },

    -- ---- what an act turns on -----------------------------------------
    ["spot.firstKill.after"] = { need = { "firstKill", "after" }, lines = {
        "When {lord} fell at last, it was a thing {me} had not seen before.",
        "And at the end of it {lord} fell, for the first time that {me} had seen.",
        "The last time they went in, {lord} did not stand through it, and that was new to {me}.",
    } },
    ["spot.firstKill.clean"] = { need = { "firstKill", "clean" }, lines = {
        "{me} had never seen {lord} fall. Now {me} did, and at the first asking.",
        "{Lord} fell at the first meeting, and {me} had not seen that fall before.",
        "It was the first time {me} stood over {lord}, and a single meeting had been enough.",
    } },
    ["spot.wallBreak"] = { need = { "wallBreak" }, lines = {
        "And then the wall gave: {lord} fell.",
        "At last {lord} broke, and {crowd} stood where so many meetings had ended badly.",
        "The last time they went in, it was {lord} that fell.",
    } },
    ["spot.wallStand"] = { need = { "wallStand" }, lines = {
        "{Lord} did not fall that night.",
        "When {crowd} stopped at last, {lord} still stood.",
        "{Lord} held to the end.",
    } },
    ["spot.final"] = { need = { "final", "killed" }, lines = {
        "Last of all came {lord}, and {lord} fell like the rest.",
        "{Lord} waited at the very end of the place, and {crowd} did not turn away.",
        "At the end only {lord} remained, and soon not even that.",
    } },
    -- a lord with no saved name: the end is told of the place, never of "a lord"
    ["spot.nameless"] = { need = { "nameless", "killed" }, lines = {
        "In the end, the chamber was theirs.",
        "When it was over, the chamber belonged to them." } },
    ["spot.lord"] = { need = { "lord", "killed" }, lines = {
        "{Crowd} brought down {lord}.",
        "{Lord} fell to {crowd}.",
        "{Lord} stood in the way, and fell in turn.",
        "{Crowd} met {lord} next, and that fight went their way too.",
        "{Lord} closed that stretch of the way, and did not close it for long.",
    } },
    -- the longest fight among the lords of its act
    ["spot.longest"] = { need = { "lord", "killed", "longest" }, lines = {
        "Of that stretch {lord} held out the longest, and fell all the same.",
        "{Lord} took more time than the others, and no more than time.",
        "The longest stand of that stretch was made by {lord}, and it ended like the others.",
    } },
    ["spot.lordStands"] = { need = { "lord", "stands" }, lines = {
        "They met {lord}, and the fight was not won.",
        "{Crowd} faced {lord} and left that fight unfinished.",
    } },
    ["fight.long"] = { need = { "long" }, lines = {
        "The fight was a long one.",
        "It took a long time.",
        "Nothing about that fight was quick.",
    } },
    ["fight.quick"] = { need = { "quick", "killed" }, lines = {
        "It was over quickly.",
        "The fight was short.",
        "It did not last.",
    } },
    ["fight.nofall"] = { need = { "nofall", "killed" }, lines = {
        "Nobody fell in it.",
        "Not one of them was lost in it.",
        "Everyone who went in walked out.",
    } },

    -- ---- the inner circle ---------------------------------------------
    ["inner.save"] = { need = { "save", "who" }, lines = {
        "Before {lord}, {who} caught one of them at the very edge and would not let go.",
        "{who} kept one of them standing before {lord} when it was nearly too late.",
        "It was {who} who held one of them back from falling, there before {lord}.",
    } },
    -- (1.3) the same, for a lord the night kept no name for
    ["inner.save.plain"] = { need = { "save", "who", "noName" }, lines = {
        "{who} caught one of them at the very edge and would not let go.",
        "{who} kept one of them standing when it was nearly too late.",
        "It was {who} who held one of them back from falling.",
    } },
    ["inner.fall"] = { need = { "fall", "who" }, lines = {
        "{who} fell before {lord}.",
        "{who} dropped in the fight with {lord}.",
        "The fight with {lord} put {who} on the ground.",
    } },
    -- (1.3, with the chronicler's switch on) a friend's fall by what the
    -- night saved of that fight; the plain inner.fall stays the fallback
    ["inner.fall.kill"] = { need = { "fall", "who", "inKill" }, lines = {
        "{who} dropped in the final push as {lord} fell.",
        "{who} was put down before {lord} fell.",
    } },
    ["inner.fall.wall"] = { need = { "fall", "who", "afterWall" }, lines = {
        "In another hard try against {lord}, {who} was put down.",
        "The fight with {lord} put {who} on the ground.",
    } },
    ["inner.fall.many"] = { need = { "fall", "who", "many" }, lines = {
        "{Lord} tore through {crowd}, putting {who} down among the fallen.",
        "{who} fell before {lord}.",
    } },
    ["inner.fall.last"] = { need = { "fall", "who", "lastLord" }, lines = {
        "{who} dropped in the final stand before {lord}.",
        "{who} fell before {lord}.",
    } },
    ["inner.fall.one"] = { need = { "fall", "who", "one" }, lines = {
        "{who} caught the worst of {lord}'s assault and dropped.",
        "{who} dropped in the fight with {lord}.",
    } },
    -- (banked only: the night saves a friend once a lord, so "again" is
    -- never known in 1.3 and this need is never set)
    ["inner.fall.again"] = { need = { "fall", "who", "again" }, lines = {
        "{Lord} put {who} down again before the fight was done.",
        "{who} dropped in the fight with {lord}.",
    } },
    ["callout"] = { need = { "callout" }, lines = {
        "A call went out over {crowd}: {quote}",
        "The word that went through {crowd} was short: {quote}",
        "Over all of {crowd} came the order: {quote}",
    } },

    -- ---- the recorder's own set and find (the plain line only) --------
    -- (1.1.0 wrap-up) a set made stronger or whole away from the halls
    -- since the last raid night: one quiet line of the opening
    ["open.away.bonus"] = { need = { "away", "bonus" }, lines = {
        "Away from the great halls, the pieces {me} wore had begun to answer one another.",
        "{me} came wearing more of one matched harness than before, and it had begun to sit as one.",
    } },
    ["open.away.full"] = { need = { "away", "full" }, lines = {
        "Away from the great halls, {me} had made a matched harness whole.",
        "{me} came wearing a harness made whole since the last time, every piece of it answering the rest.",
    } },
    ["set.bonus"] = { need = { "set", "bonus" }, lines = {
        "That night another piece of {set} came to {me}, and the pieces began to answer one another.",
        "{me} added to {set} that night, enough of it now for the pieces to wake together.",
    } },
    ["set.full"] = { need = { "set", "full" }, lines = {
        "That night {me} held the last piece of {set}: nothing of it was missing any more.",
        "With that night's find {set} was whole, and all of it was with {me}.",
    } },
    ["spoils.mine"] = { need = { "find" }, lines = {
        "{item} went to {me}.",
        "Out of it all, {item} went home with {me}.",
        "{me} carried {item} away from it.",
    } },

    -- ---- the ending, by the night's shape ------------------------------
    ["end.breakthrough"] = { need = { "end", "the_breakthrough" }, lines = {
        "It had taken everything {crowd} had, and it had been enough.",
        "They went home having done what they could not do before.",
        "Something had been barred to them and was barred no longer; that was the worth of the night.",
    } },
    ["end.held"] = { need = { "end", "the_long_night" }, lines = {
        "The hall held this time; they would return.",
        "Nothing had given way, and nobody had given up either.",
        "{Crowd} left with nothing settled; the door would still be there.",
    } },
    ["end.crisp"] = { need = { "end", "the_short_wing" }, lines = {
        "They did not stay long, and wasted none of it.",
        "A short road, walked cleanly, and then home.",
        "It was a short visit, and a full one.",
    } },
    ["end.hardvisit"] = { need = { "end", "the_hard_visit" }, lines = {
        "It was a short visit, and it was not an easy one.",
        "They did not stay long, and every try of it was hard-fought.",
        "The visit was brief, and it cost them more than its length let on.",
    } },
    ["end.smooth"] = { need = { "end", "the_clean_clear" }, lines = {
        "It went the way such nights go when everyone knows the work.",
        "No part of it was strange to them.",
        "It was steady work from the first door to the last.",
    } },
    -- (a long, clean night in a place whose count of lords is not known:
    -- long, never "short", and never the whole place walked)
    ["end.steady"] = { need = { "end", "the_steady_road" }, lines = {
        "It was long, steady work, and nobody lost their footing.",
        "Hour after hour they kept on, and the night never turned on them.",
        "{Crowd} kept its footing all night long.",
    } },
    ["end.single"] = { need = { "end", "the_single_foe", "killed" }, lines = {
        "There had been only {lord} to face, and that fight was won.",
        "{Crowd} had come for {lord} alone, and went home with that done.",
        "One foe, and it was done: {lord} had fallen.",
    } },
    ["end.singleStands"] = { need = { "end", "the_single_foe" }, lines = {
        "There had been only {lord} to face, and {lord} still stood.",
        "{Crowd} had come for {lord} alone, and would have to come again.",
    } },
    ["end.hours"] = { need = { "hours" }, lines = {
        "Hours had gone by since the first door.",
        "It had been a long night by any count.",
        "The night was old by the time they were done.",
    } },
    ["end.brief"] = { need = { "brief" }, lines = {
        "It had not taken long.",
        "Little of the night was spent on it.",
    } },
    ["end.together"] = { need = { "together" }, lines = {
        "{me} walked out with the same friends who had walked in.",
        "The friends who went in with {me} were all there at the end.",
        "Whoever of {me}'s own had gone in was there to come out.",
    } },
    ["end.nofall"] = { need = { "nofall" }, lines = {
        "Nobody had fallen, from the first door to the last.",
        "Not one of them had been lost on the way.",
        "Everyone who went in had stayed on their feet throughout.",
    } },
    ["end.cleared"] = { need = { "cleared" }, lines = {
        "Nothing was left standing behind them.",
        "Every lord of the place had fallen.",
        "They left the place empty of its masters.",
    } },
    ["end.more"] = { need = { "more" }, lines = {
        "More of the place still waited, deeper in.",
        "They had not seen the end of the place; that was for another night.",
        "The rest of the place would keep.",
    } },

    -- ---- the cover ------------------------------------------------------
    ["cover.circle"] = { need = { "circle" }, lines = {
        "{me} and {friends} among {crowd}, in {place}.",
        "{me} with {friends}, among {crowd} in {place}.",
    } },
    ["cover.alone"] = { need = { "noCircle" }, lines = {
        "{me} among {crowd} in {place}.",
        "{me}, one of {crowd}, in {place}.",
    } },
    ["back.the_breakthrough"] = { need = { "back", "the_breakthrough" }, lines = {
        "{Acrowd} went into {place}, and what had been barred to them gave way.",
        "{Acrowd} came to {place} for a door that had not opened before. This time it did.",
    } },
    ["back.the_long_night"] = { need = { "back", "the_long_night" }, lines = {
        "{Acrowd} went into {place} and met a wall that would not fall.",
        "{Acrowd} spent a long night before a door in {place}, and the door held.",
    } },
    ["back.the_short_wing"] = { need = { "back", "the_short_wing" }, lines = {
        "{Acrowd} paid {place} a short visit.",
        "{Acrowd} walked a short road in {place}.",
    } },
    ["back.the_clean_clear"] = { need = { "back", "the_clean_clear" }, lines = {
        "{Acrowd} walked {place} from end to end.",
        "{Acrowd} went through {place} in good order.",
    } },
    ["back.the_steady_road"] = { need = { "back", "the_steady_road" }, lines = {
        "{Acrowd} spent a long, steady night in {place}.",
        "{Acrowd} went deep into {place} and kept its footing.",
    } },
    ["back.the_single_foe"] = { need = { "back", "the_single_foe" }, lines = {
        "{Acrowd} came to {place} for a single foe.",
        "{Acrowd} went into {place}, where one foe waited.",
    } },
    ["back.friends"] = { need = { "circle" }, lines = {
        "{friends} were there.",
        "{me} had {friends} to go in with.",
    } },

    -- ---- what friends said (NarratorRaidTalk.lua picks one exchange an
    -- act; only the recorder and the inner circle are ever quoted) ----
    ["talk.one"] = { need = { "talk" }, lines = {
        "{who} said, {quote}",
        "{who} put it plainly: {quote}",
        "{who} had something to say about it: {quote}",
        "What {who} said was this: {quote}",
    } },
    ["talk.afterWipe"] = { need = { "talk", "afterWipe" }, lines = {
        "After they were thrown back, {who} said, {quote}",
        "{who} was the first to speak when they had gathered again: {quote}",
        "Beaten back, {who} still had this to say: {quote}",
        "When they had got their breath, {who} said, {quote}",
    } },
    ["talk.afterKill"] = { need = { "talk", "afterKill" }, lines = {
        "When it was over, {who} said, {quote}",
        "{who} spoke first when it was done: {quote}",
        "With the fight behind them, {who} said, {quote}",
    } },
    ["talk.answer"] = { need = { "talk", "answer" }, lines = {
        "{other} answered, {reply}",
        "To which {other} said, {reply}",
        "{other} had an answer ready: {reply}",
    } },

    -- ---- a night on which no lord was met: a short book all the same,
    -- told with the crowd and the friends like any other ----
    ["none.in"] = { need = { "none" }, lines = {
        "They went in, and that night no lord of {place} was met.",
        "{Crowd} went a little way into {place}, and came no nearer to its lords than that.",
        "It was a night of going in and coming out again: none of the lords of {place} was met.",
    } },
    ["none.end"] = { need = { "none", "end" }, lines = {
        "The lords of {place} would keep for another night.",
        "Whatever {place} held, it held still when they left.",
        "It was a short night, and {place} was no different for it.",
    } },
    ["back.none"] = { need = { "back", "none" }, lines = {
        "{Acrowd} went into {place}, and came out again before any of its lords was met.",
        "{Acrowd} looked into {place}, and left its lords for another night.",
    } },
}

-- A book's title, by the night's shape (the first that fits the cover's
-- plate and is not another book's is taken): {lord} the lord the night
-- turned on, {place} the place inside a title
local TITLES = {
    the_breakthrough = { "The Fall of {lord}", "Past {lord}", "A Door Opens in {place}", "A Door Opens" },
    the_long_night = { "The Long Night", "Before {lord}", "The Wall in {place}", "{place}, Unbroken" },
    the_short_wing = { "A Short Road in {place}", "A Visit to {place}", "Into {place}" },
    the_hard_visit = { "Hard-Fought in {place}", "A Hard Night in {place}", "Before {lord}", "Into {place}" },
    the_clean_clear = { "Through {place}", "The Halls of {place}", "{place}, End to End" },
    the_single_foe = { "Against {lord}", "Before {lord}", "Into {place}" },
    the_steady_road = { "A Long Road in {place}", "Deep in {place}", "The Steady Night" },
    -- no lord met
    none = { "At the Door of {place}", "A Look Into {place}", "Into {place}", "At the Threshold" },
}

-- An act's heading on Page 1 and in the book. The first is the planner's
-- own (RP.ACT_TITLES); the others stand when a book has two acts of one
-- kind, so no heading is read twice.
local ACTS = {
    ["act.climb"] = { "The Climb", "The Way In", "The First Halls" },
    ["act.deep"] = { "The Deep", "Further In", "The Long Middle", "Deeper Still" },
    ["act.wall"] = { "The Wall", "The Door That Held" },
    ["act.breakthrough"] = { "The Breakthrough", "The Wall Gives" },
    ["act.dawn"] = { "The Final Push", "The Final Hour", "The Last Stand", "The Last Stretch", "The Way Out" },
    -- only for a night whose last hour was before dawn (RP.DAWN)
    ["act.dawn.early"] = { "Before Dawn" },
    -- a night on which no lord was met
    ["act.none"] = { "At the Threshold", "Before the First Door", "A Short Way In" },
}

ns.NARRATOR_BANKS.raid = { enUS = enUS, TITLES = { enUS = TITLES }, ACTS = { enUS = ACTS } }

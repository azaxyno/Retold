-- Retold - NarratorPlanWords.lua (1.1.0, writer overhaul phase 3)
-- The sentences the story plan needs (NarratorPlan.lua), added to the
-- built-in writer's own table (NarratorWords.lua) and picked the same
-- way: by the run's seed, through the cooldown ring. The same rules
-- hold: a line is printed only when the log has its fact, no numbers, no
-- game terms, nothing invented (no blow struck, no weather, no mood).
-- What each line needs is said beside it.
local _, ns = ...
local T = ns.NARRATOR_WORDS.enUS.lines

-- ---------------------------------------------------------
-- Acts: a room of the place where the story turns, and the chapters
-- the plan names itself
-- ---------------------------------------------------------
T["act.place"] = { "Then came {place}.", "{place} came next.", "From there the way led into {place}." }
T["act.words"] = { "Hard Words", "Words Between Fights" }
T["act.comeback"] = { "On Their Feet Again", "Up and On", "After the Fall" }
T["act.reset"] = { "Driven Back", "A Step Back" }
T["act.lastStand"] = { "As Far as They Got", "Where It Ended" }

-- ---------------------------------------------------------
-- A montage: routine bosses in a row, in one sentence. {list} the
-- bosses, {foe} one alone, {foes} the fights on the way to them.
-- ---------------------------------------------------------
T["boss.montage"] = { "{list} fell one after the other.", "{list} went down in turn.", "One after the other, {list} fell." }
T["boss.montageWay"] = { "Past {foes}, {list} fell one after the other.", "The way led through {foes}; {list} went down in turn.",
    "Through {foes} they went, and {list} fell one after the other." }
T["boss.montageOne"] = { "On the way, {foe} fell.", "{foe} went down on the way.", "Along the way they brought down {foe}." }
T["boss.montageOneWay"] = { "Past {foes}, {foe} went down.", "The way led through {foes}, and {foe} fell on it.",
    "Through {foes} they went, and brought down {foe}." }
-- (the last boss of the run, when it fell after the last lord)
T["boss.coda"] = { "Last of all, {foe} went down.", "{foe} was the last to fall." }

-- ---------------------------------------------------------
-- A boss in the spotlight: what the recording itself saw of the fight
--  * spotCounsel: the party talked the fight through right before it
--    (an exchange of tactics or of the way, three voices or many lines);
--  * spotMoves: the recorder's own moves, never anyone else's;
--  * spotCc: someone of the party was hit by a foe's crowd control in it;
--  * spotPet: a pet died in it;
--  * spotMaster: the boss is the place's last lord (BossWords.lua);
--  * spotCheer: an exchange of cheers right after it.
-- ---------------------------------------------------------
-- (the last lord's own fall, when nothing else is known of the fight:
-- never "next to fall")
T["boss.killLord"] = { "{foe} fell.", "{foe} went down.", "They brought down {foe}." }
T["boss.spotCounsel"] = { "Before the fight they stopped and talked it through.", "They talked it through before they went in." }
T["boss.spotMoves"] = { "{who} fought with {moves}.", "{who} threw {moves} into the fight.", "{who}'s part in it was {moves}." }
T["boss.spotCc"] = { "{who} was caught in {what} in the middle of the fight.", "In the middle of the fight {who} was caught in {what}." }
T["boss.spotPet"] = "{owner}'s pet {pet} did not see the end of it."
T["boss.spotMaster"] = { "With that, {place} had lost its master.", "{place} had lost its master." }
T["boss.spotCheer"] = { "There was cheering when it was over.", "When it was over, they cheered." }

-- ---------------------------------------------------------
-- Hard words between friends (an exchange with blame from two voices).
-- {who} the ones who had them, {topic} what about when the lines say
-- so, {lead} "With {foe} down, " right after a boss. What was said is
-- never quoted: table talk stays at the table.
--  * frictionOn: a boss fell after it and nobody left;
--  * frictionLeft: one of them left the party soon after.
-- ---------------------------------------------------------
-- ({a} and {z} stand around the words that open what was really said
-- on the short tale's page: NarratorCards.lua)
T["talk.friction"] = { "{who} {a}had words{z}{topic}.", "{who} {a}did not see eye to eye{z}{topic}, and said so." }
T["talk.dispute"] = { "{who} {a}argued{z}{topic}.", "{who} {a}fell to arguing{z}{topic}." }
T["talk.topic.pace"] = { " over the pace of it", " about how fast to go" }
T["talk.afterBoss"] = "With {foe} down, "
T["talk.frictionOn"] = { "They went on all the same.", "It did not stop them going on." }
T["talk.frictionLeft"] = { "Not long after, {who} left the party.", "{who} left the party soon after." }

-- ---------------------------------------------------------
-- The answer a chant or a cheer got from the next voice (ex.reply),
-- told right after the chant in the narrator's own words; the line
-- itself is table talk and is never quoted. {S} who answered, {him2}
-- {his2} the one who sang.
--  * both: the line brushed the chant off and named whom to fight;
--  * brush: it only brushed it off; target: it only named whom to fight;
--  * ...Plain: the same when the writer knows no "her" or "him" for the
--    singer;
--  * hurry: the line also pressed for time ("we are losing time").
-- {target} is the line's own word for the foe, or a foe the run met.
-- ---------------------------------------------------------
T["talk.reply.both"] = { "{S} told {him2} to save {his2} breath for {target}.", "{S} was having none of it, and pointed {him2} at {target}.",
    "{S} told {him2} to keep it for {target}." }
T["talk.reply.brush"] = { "{S} told {him2} to save {his2} breath.", "{S} was having none of it." }
T["talk.reply.target"] = { "{S} pointed {him2} back at {target}.", "{S} told {him2} to keep {his2} mind on {target}." }
T["talk.reply.bothPlain"] = { "{S} was having none of it, and pointed {him2} at {target}.", "{S} told {him2} to keep it for {target}." }
T["talk.reply.brushPlain"] = { "{S} was having none of it." }
T["talk.reply.targetPlain"] = { "{S} pointed {him2} back at {target}." }
T["talk.reply.hurry"] = { "They were wasting time, {he} said.", "Time was wasting, {he} said." }

-- ---------------------------------------------------------
-- The open road, one place at a time (a leg): {foes} whom they fought
-- there, {moves} the recorder's own moves, {they} {them} the party (or
-- the one alone).
--  * fled: more than one foe turned to run; left: fights broken off;
--  * longest: the road's longest single fight, two or more foes in it
--    and nobody of the party down ({foes}: "a Dire Condor and two
--    Whelps"; more than four of a kind are "many", never a tally);
--  * took: quest things taken there; cc: someone hit by the same foe's
--    crowd control three times or more.
--  (1.3) {They} and {their} as well: the party's "they", or the one
--  traveller's own pronoun ("She met ... in her path"). A wording that
--  ends in "there." is not drawn after a sentence that ends the same way,
--  "further on" never opens the first leg (NarratorRealizeRoad.lua).
-- ---------------------------------------------------------
T["road.foes"] = { "{foes} stood in the way there.", "There the fight was with {foes}.", "{foes} came at {them} there.",
    "{foes} blocked the path ahead.", "{They} had to cut through {foes} along that stretch.",
    "More trouble waited further on in the shape of {foes}.", "{foes} closed in from the roadside." }
T["road.foesFirst"] = { "The first fights were against {foes}.", "It began with {foes}.", "{foes} came at {them} first.",
    "The first trouble on that road came from {foes}.", "Not far into the march, {foes} stood in {their} path.",
    "{They} met {foes} early along the way.", "The road was barely underfoot before {foes} barred it." }
T["road.moves"] = { "{who} met them with {moves}.", "{who} answered with {moves}.", "{who} pressed the attack using {moves}.",
    "{moves} carried {who} through the thick of it.", "{who} fought on with {moves} until the path was clear." }
T["road.fled"] = { "More than one of them turned to run.", "Some of them turned and ran." }
T["road.leftOnce"] = { "One fight {they} broke off and left behind.", "Once {they} broke away from a fight and went on." }
T["road.left"] = { "More than once {they} broke away from a fight and went on.", "Some fights {they} broke off and left behind." }
T["road.longest"] = { "The longest fight of the road was there, against {foes}.", "Nowhere on the road did a fight last longer than there, against {foes}.",
    "The hardest scrape of the road was against {foes}.", "Nothing along that stretch held {them} up longer than {foes}.",
    "The fiercest fight of the journey came against {foes}." }
-- (1.3) the longest fight, only where that fight was won (drawn with road.longest)
T["road.longestWon"] = { "It took a long, hard fight to put down {foes}." }
T["road.took"] = { "{who} came away with {items}.", "{who} took {items} from there." }
T["road.cc"] = { "{who} was caught in {what} again and again.", "Again and again {who} was caught in {what}." }
T["road.parted"] = { "There {a} and {b} parted ways.", "At the end {a} and {b} went their own ways." }
T["road.partedOne"] = { "At the end {who} left the party.", "{who} left them at the end." }
-- (1.3) the road set out on, after the book's first lines, and the day's
-- end where nobody parted ways: {they} {They} {them} {their} are the party's,
-- or the one traveller's own pronoun on a day alone; FILL lines, never in a note
T["road.open"] = { "The road lay open ahead of {them}.", "{They} set out along the road with plenty of ground to cover.",
    "{They} took to the open road with the wilds stretching ahead." }
T["road.close"] = { "With the road behind {them}, {they} called the journey done.", "{They} had covered enough ground for now and stopped there.",
    "The road quieted behind {them} as the journey came to an end." }

-- ---------------------------------------------------------
-- Meanwhile: what a friend did while away from the party, from the
-- [APART] facts of the log only (NarratorMeanwhile.lua). {S} the friend,
-- {he} theirs; {place} where they went, {last} the last place of a
-- longer way. A line needs its fact: a place they went to, a step
-- (never its number), a fall, getting up again, coming back. Nothing
-- says why they went, what they did there or who was with them.
-- ---------------------------------------------------------
T["meanwhile.went"] = { "Meanwhile, {S} had gone to {place}.", "{S}, meanwhile, had gone off to {place}.", "Apart from the party, {S} had made for {place}." }
T["meanwhile.far"] = { "Meanwhile, {S} had gone to {place} and on to {last}.", "{S}, meanwhile, went by way of {place} to {last}.",
    "Apart from the party, {S} went to {place}, then on to {last}." }
T["meanwhile.off"] = { "Meanwhile, {S} was away from the party.", "{S}, meanwhile, was elsewhere." }
T["meanwhile.went2"] = { "Away from the others, {S} had gone to {place}.", "Apart from the party, {S} had made for {place}." }
T["meanwhile.far2"] = { "Away from the others, {S} went to {place} and on to {last}.", "Apart from the party, {S} went by way of {place} to {last}." }
T["meanwhile.off2"] = { "{S} too was away from the party for a while.", "For a while {S} was away from the others too." }
T["meanwhile.step"] = { "{he} grew stronger out there.", "Out there {he} came into new strength." }
T["meanwhile.steps"] = { "{he} grew stronger out there, more than once.", "More than once out there {he} came into new strength." }
T["meanwhile.fell"] = { "{he} fell out there, away from the party.", "Away from the party, {he} went down." }
T["meanwhile.fellUp"] = { "{he} fell out there, and got up again.", "Away from the party {he} went down, and rose again." }
T["meanwhile.fellMore"] = { "More than once {he} fell out there.", "{he} fell out there, more than once." }
T["meanwhile.back"] = { "Then {he} came back.", "After that {he} rejoined the party.", "In the end {he} found the way back to the party." }

-- ---------------------------------------------------------
-- The ending of a delve that was not finished: {foe} still stood (it
-- was met after the last boss that fell and never beaten), or only that
-- the run ended on a defeat
-- ---------------------------------------------------------
T["end.unbeaten"] = { "{foe} still stood when they left.", "They left with {foe} still standing." }
T["end.unfinished"] = { "They did not see the end of {place} that day.", "The end of {place} was not theirs to see that day." }

-- ---------------------------------------------------------
-- (phase 3 wrap-up) The same one down again within a short while
-- (Plan.FELL_AGAIN): one rough stretch. Needs: two falls of {who} in
-- the log that close together; {foes} the foes of the later fall;
-- "the same" only when both falls name the same foes; "third" only
-- on a third fall inside the same stretch. {whom} / {whose} are "her"
-- or the name. No count as a figure, no reason, no blame.
-- ---------------------------------------------------------
T["fall.againTo"] = { "{who} fell again, this time to {foes}.", "Then {who} went down once more, to {foes}." }
T["fall.stretch"] = { "Both falls came within a short while of each other.", "That made it twice in a short while, a rough stretch of the day for {whom}.",
    "Twice down, and close together: it was a hard stretch for {whom}." }
T["fall.stretchSame"] = { "The same foes had brought {whom} down only a short while before.", "Both falls came close together, and to the same foes.",
    "Twice now, and to the same foes: it was a rough stretch for {whom}." }
T["fall.stretchMore"] = { "It was the third time in a short while. It was not {whose} day.", "Three times down, and close together: the day was not going {whose} way." }

-- ---------------------------------------------------------
-- (phase 3 wrap-up) A familiar face (Pe.Tier): three or more recorded
-- runs and roads together, or a saved companion. Never the look
-- ("a gnome warrior"); the history instead. Each line needs its fact:
--   met     where the two first met ({place}, from the companion page
--           or the first meeting the addon saw);
--   many    Pe.FAMILIAR or more runs and roads together in the books;
--   before  at least one;
--   comp    saved as a companion, nothing else known.
-- appos.* follows the name between commas; intro.* stands alone when
-- the tale has no place for it. {owner} is the book's owner by name,
-- so a shared book still reads right.
-- ---------------------------------------------------------
T["appos.known.met"] = { "{owner}'s companion since {place}", "whom {owner} had known since {place}", "at {owner}'s side since {place}" }
T["appos.known.many"] = { "who had shared many a road with {owner}", "no stranger at {owner}'s side", "an old companion of {owner}'s road" }
T["appos.known.before"] = { "who had travelled with {owner} before", "no stranger to {owner}" }
T["appos.known.comp"] = { "one of {owner}'s own companions", "a companion of {owner}'s" }
T["intro.known.met"] = { "{name} had been at {owner}'s side since {place}.", "{owner} had known {name} since {place}." }
T["intro.known.many"] = { "{name} had shared many a road with {owner}.", "{name} was no stranger at {owner}'s side." }
T["intro.known.before"] = { "{name} had travelled with {owner} before.", "{name} was no stranger to {owner}." }
T["intro.known.comp"] = { "{name} was one of {owner}'s own companions.", "{owner} counted {name} as a companion." }

-- ---------------------------------------------------------
-- (12 Dec) The ordeal: a dungeon run of Plan.ORDEAL (many wipes, or
-- hours inside with heavy falls). Needs: {hours} the run's own length
-- in words (W.Hours, two hours or more), {times} how often all of them
-- fell (W.Times, two or more). Nothing of how it felt: only how long
-- and how often. In character the same words stand.
-- ---------------------------------------------------------
T["open.ordeal"] = { "They would not come out again for {hours}.", "It would be {hours} before they came out again.",
    "What lay ahead of them would take {hours}." }
T["end.ordeal"] = { "{hours} inside, thrown back {times}, and still they had seen it through.",
    "It had taken {hours} and they had been thrown back {times}, but they had seen it through." }
T["end.ordealLong"] = { "It had taken {hours}, and they had seen it through.", "{hours} inside, and they had seen it to the end." }
T["end.ordealLeft"] = { "They had given the place {hours} and been thrown back {times}.", "After {hours} inside, thrown back {times}, they left." }
T["end.ordealLeftLong"] = { "They had given the place {hours}.", "After {hours} inside, they left." }
-- (12 Dec) A wall in a dungeon: one lord that threw the whole party back
-- Plan.DWALL times or more. The first time is told with who fell; the
-- tries after it are not listed one by one but named by their count,
-- here, once. {times}: how often it threw them back in all ("three
-- times"); {nth}: the attempt it fell on; {n} the same as a word.
T["boss.wall"] = { "It was the first of {times} that {foe} would throw them back.", "{foe} would throw them back {times} in all before it was over." }
T["boss.killWall"] = { "On the {nth} attempt, {foe} fell at last.", "It took {n} attempts, but {foe} fell at last." }

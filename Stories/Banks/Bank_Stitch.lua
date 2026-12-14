-- Retold - Banks/Bank_Stitch.lua (1.3, pass 2b: the joins of one moment)
-- The few words that tie two beats of one moment together, or a line said
-- to the beat it was said at (Stories/NarratorStitch.lua). The chronicler
-- only (plan.voice == 2). Every group names the fact it needs; the fact is
-- read from the run (times, who fell, which lord), never guessed.
--   tie.*    a lead before a line said within the tie window of a beat
--            (it ends in ", " or " when "; the sentence it leads keeps its
--            own words): tie.fellSelf (the speaker had just fallen),
--            tie.fellOther ({who} had just fallen), tie.kill ({foe} had just
--            fallen), tie.pull (the fight with {foe} began right after),
--            tie.fight (a fight began right after), tie.fought (a fight had
--            just ended)
--   join.never   the pause someone asked for, and the fall that came first
--   clause.all   the end of a fall sentence: nobody was left standing
-- Slots {who}, {foe}. No "went down", no game word, no figure, no long
-- dash, plain ASCII, nothing felt or thought.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    ["tie.fellSelf"] = { need = { "tie:fellSelf" }, lines = {
        "From the floor, ", "Still on the floor, ", "Flat on the floor, " } },
    ["tie.fellOther"] = { need = { "tie:fellOther" }, lines = {
        "With {who} on the floor, ", "{who} had only just fallen when ", "{who} had just hit the floor when " } },
    ["tie.kill"] = { need = { "tie:kill" }, lines = {
        "{foe} had barely fallen when ", "With {foe} just finished, ", "Fresh from the end of {foe}, " } },
    ["tie.pull"] = { need = { "tie:pull" }, lines = {
        "Right before the fight with {foe}, ", "At the very edge of the fight with {foe}, ", "Just before they took on {foe}, " } },
    ["tie.fight"] = { need = { "tie:fight" }, lines = {
        "Right before the next fight, ", "Just as the next fight began, ", "With the next fight about to start, " } },
    ["tie.fought"] = { need = { "tie:fought" }, lines = {
        "With that fight done, ", "As the fighting stopped, ", "The fight was barely over when " } },
    ["join.never"] = { need = { "join:never" }, lines = {
        "No pause came: ", "There was no time for a pause: ", "The pause never came: " } },
    -- (pass 2c) the tail of a fall line: who fell after it, and whether anyone stood
    -- (NarratorFalls F.Group; it takes the line's stop; {n} is a count as a word)
    ["tail.one"] = { need = { "tail:one" }, lines = {
        ", and {who} fell soon after", ", and {who} was not far behind" } },
    ["tail.more"] = { need = { "tail:more" }, lines = {
        ", and {n} more fell soon after", ", and {n} more followed" } },
    ["tail.oneAll"] = { need = { "tail:oneAll" }, lines = {
        ", and {who} fell soon after, which left nobody on their feet", ", and once {who} followed, nobody was left standing" } },
    ["tail.restAll"] = { need = { "tail:restAll" }, lines = {
        ", and the rest followed one by one until nobody was left on their feet",
        ", and the others came down after, one by one, until not one of them was standing" } },
    ["tail.noneAll"] = { need = { "tail:noneAll" }, lines = {
        ", and that left nobody on their feet", ", and then nobody was left standing" } },
    -- (pass 2d) the reader's own fall told first, with who had already fallen
    ["tail.beforeOne"] = { need = { "tail:beforeOne" }, lines = {
        ", after {who} had already fallen", ", though {who} had fallen before that" } },
    ["tail.beforeMore"] = { need = { "tail:beforeMore" }, lines = {
        ", after {n} others had already fallen", ", though {n} others had fallen before that" } },
    -- (pass 2c) before the second killer's line in one fight, by the seconds between
    -- the two falls: "Seconds later" only when they were that close
    ["join.seconds"] = { need = { "join:seconds" }, lines = {
        "Seconds later, ", "Only seconds later, " } },
    ["join.later"] = { need = { "join:later" }, lines = {
        "Soon after, ", "In the same fight, " } },
    ["clause.all"] = { need = { "clause:all" }, lines = {
        ", until nobody was left on their feet", ", until not one of them was standing", ", and then there was nobody left to fall" } },
}

ns.NARRATOR_BANKS.stitch = { enUS = enUS }

-- Retold - Banks/Bank_Recall.lua (1.1.0)
-- The words of a memory from an old book (Features/Recall). Data only,
-- one table per language; picked through ns.BankSay (BankPick.lua).
--
-- A group is said only when every fact it needs is held (`need`). The
-- slots: {who} a first name, {place} where the book is set, {when} the
-- time words below, {quote} the line as it was said (already in quotes),
-- {item} the find with its "the" ({Item} opens a sentence), {foe} {last}
-- {pet} {old} {feat}, {n} and {size} as words ({steps} is held but no
-- longer said: a count of steps read oddly), {replier} who answered a
-- chant, {char} this character's own first name (headings only).
-- A wording for spoken words that has no {quote} is the line under the
-- quote (who said it, where, when); one that has it takes the quote into
-- its own sentence. "<group>.foe" is the wording that names the foe, and
-- "<group>.short" the form of at most 90 letters for a flight.
-- Rules for a line:
--  * short and true: only what the slots hold, nothing the book did not keep;
--  * the frame never explains the joke;
--  * plain letters only (the game's fonts), straight quotes;
--  * no numbers and no game words (the tests hold every bank to it).
-- Five wordings a group, each with its short form ("<group>.short", at
-- most 90 letters, for flights) and the tails ("tail.*"). A tail is said
-- after a memory on at most one in three and only when its fact holds.
-- {Place} {Foe} are the slot with a capital; {they} {them} {their}
-- follow the friend's own words (he, she, or they when the book does not know).
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- the small heading, anchored on the character: {char} is this
    -- character's first name. A preview never speaks of a fire (it can be
    -- asked for anywhere). "head.plain" is said only when the name is not
    -- known yet.
    ["head.campfire"] = { need = { "head", "char" }, lines = {
        "{char} remembers, by the fire",
        "By the embers, {char} recalls",
        "A memory returns to {char}",
        "As the fire settles, {char} thinks back",
        "In the firelight, {char} remembers",
    } },
    ["head.flight"] = { need = { "head", "char" }, lines = {
        "High above the road, {char} remembers",
        "On the wing, {char} recalls",
        "Between one sky and the next, {char} thinks back",
        "The land drifts by below. {char} remembers",
        "Far above it all, a thought finds {char}",
    } },
    ["head.reunion"] = { need = { "head", "char" }, lines = {
        "Seeing a familiar face, {char} remembers",
        "Old company stirs a memory for {char}",
        "The road crosses again, and {char} remembers",
        "A face {char} knows brings it back",
        "Well met again. {char} thinks back",
    } },
    ["head.preview"] = { need = { "head", "char" }, lines = {
        "From {char}'s chronicle",
        "A page turns in {char}'s memory",
        "{char} recalls",
        "From the books {char} keeps",
        "{char} thinks back",
    } },
    ["head.plain"] = { need = { "head" }, lines = { "A memory returns", "From the chronicle", "Thinking back", "A page turns", "Remembered" } },

    -- a character with no book yet (no slots): a rare look ahead, never a
    -- nag. Wistful and inviting, never a how-to.
    ["empty.shelf"] = { need = { "empty" }, lines = {
        "The pages are still blank. Perhaps it is time for a proper adventure.",
        "Nothing to look back on yet. The road ahead will have to see to that.",
        "The fire has no tale for you yet. Give it one.",
        "The chronicle waits, every page of it unwritten.",
        "Nothing yet worth the telling. Give it time, and a road or two.",
    } },
    ["empty.shelf.short"] = { need = { "empty" }, lines = { "The pages are still blank. The road will fill them.", "Nothing to look back on yet. Soon." } },

    -- time words ({when})
    ["when.nights"] = { need = { "when", "n" }, lines = { "{n} nights ago", "{n} days ago", "{n} days back" } },
    ["when.week"] = { need = { "when" }, lines = { "last week", "a week ago", "about a week ago" } },
    ["when.weeks"] = { need = { "when", "n" }, lines = { "{n} weeks ago", "{n} weeks back", "some {n} weeks ago" } },
    ["when.month"] = { need = { "when" }, lines = { "last month", "a month ago", "about a month ago" } },
    ["when.months"] = { need = { "when", "n" }, lines = { "{n} months ago", "{n} months back", "some {n} months ago" } },
    ["when.long"] = { need = { "when" }, lines = { "long ago", "a long while ago", "many seasons ago" } },

    -- a friend owning up
    ["owned.plain"] = { need = { "plain" }, lines = {
        "{who}, in {place}, {when}.",
        "{who} owned up to it in {place}, {when}.",
        "{who} said it plainly in {place}, {when}.",
        "{who}, straight out, in {place}, {when}.",
        "{who} did not dodge it, in {place}, {when}.",
    } },
    ["owned.plain.short"] = { need = { "plain" }, lines = { "{who}, in {place}.", "{who} owned up in {place}.", "{who}, straight out, in {place}." } },
    ["owned.wipe"] = { need = { "wipe" }, lines = {
        "{who}, from the floor in {place}, {when}.",
        "{Place} had laid you all low. Then {who}: {quote}",
        "Everyone was down in {place}, {when}. {who} spoke first.",
        "On the floor of {place}, {when}, {who} said it.",
        "After {place} had turned you back, {who}, {when}.",
    } },
    ["owned.wipe.size"] = { need = { "wipe", "size" }, lines = {
        "{Place} laid all {size} of you low. Then {who}, from the floor: {quote}",
        "All {size} of you lay still in {place}. Then {who}: {quote}",
        "{who}, from the floor in {place}, with all {size} of you down, {when}.",
        "All {size} of you were down in {place}, {when}. {who} spoke first.",
        "{Place} had the better of all {size} of you. {who} owned it, {when}.",
    } },
    ["owned.wipe.foe"] = { need = { "wipe", "foe" }, lines = {
        "{Foe} laid you all low in {place}. Then {who}: {quote}",
        "{Foe} had just put you all on the floor. {who}, {when}.",
        "{who}, from the floor, with {foe} still standing, {when}.",
        "You lay beaten by {foe} in {place}, {when}. {who} spoke up.",
        "{who} owned it after {foe} in {place}, {when}.",
    } },
    ["owned.wipe.short"] = { need = { "wipe" }, lines = { "{who}, from the floor in {place}.", "{who}, after {place} turned you back.", "{who}, flat on the floor in {place}." } },
    ["owned.fall"] = { need = { "fall" }, lines = {
        "{who}, just back on {their} feet in {place}, {when}.",
        "{who}, after the fall in {place}, {when}.",
        "{who} got up and said it in {place}, {when}.",
        "{who}, once the dust had settled in {place}, {when}.",
        "{who}, first words after the fall in {place}, {when}.",
    } },
    ["owned.fall.short"] = { need = { "fall" }, lines = { "{who}, back on {their} feet in {place}.", "{who}, after the fall in {place}.", "{who}, up again in {place}." } },

    -- party lines
    ["quote.companion"] = { need = { "quote" }, lines = {
        "{who}, in {place}, {when}.",
        "{who} said it in {place}, {when}.",
        "{who}, clear as anything, in {place}, {when}.",
        "{who}, somewhere in {place}, {when}.",
        "That was {who}, in {place}, {when}.",
    } },
    ["quote.stranger"] = { need = { "quote" }, lines = {
        "{who}, who walked with you in {place}, {when}.",
        "{who}, in {place}, {when}.",
        "{who} said it in {place}, {when}.",
        "{who}, a name from {place}, {when}.",
        "{who}, who shared the road in {place}, {when}.",
    } },
    ["quote.own"] = { need = { "quote" }, lines = {
        "Your own words in {place}, {when}.",
        "You said it yourself in {place}, {when}.",
        "You, in {place}, {when}.",
        "Words of your own from {place}, {when}.",
        "That was you, in {place}, {when}.",
    } },
    ["chant.own"] = { need = { "quote" }, lines = {
        "Your own battle song in {place}, {when}.",
        "You sang it yourself in {place}, {when}.",
        "Your own war cry in {place}, {when}.",
        "You were in fine voice in {place}, {when}.",
        "Sung by you, in {place}, {when}.",
    } },
    ["chant.other"] = { need = { "quote" }, lines = {
        "{who}'s battle song in {place}, {when}.",
        "{who} sang it in {place}, {when}.",
        "{who}'s war cry in {place}, {when}.",
        "{who}, in fine voice in {place}, {when}.",
        "Sung by {who}, in {place}, {when}.",
    } },
    ["chant.answered"] = { need = { "quote", "answered" }, lines = {
        "{who}'s battle song in {place}, {when}. {replier} had an answer ready.",
        "{who} sang it in {place}, {when}, and {replier} answered.",
        "{who} sang, {replier} answered, in {place}, {when}.",
        "{who}'s war cry in {place}, {when}, and {replier} did not let it hang.",
        "In {place}, {when}, {who} began it and {replier} finished it.",
    } },
    ["quote.own.short"] = { need = { "quote" }, lines = { "Your own words in {place}.", "You, in {place}.", "You said it yourself in {place}." } },
    ["chant.own.short"] = { need = { "quote" }, lines = { "Your own battle song in {place}.", "You sang it in {place}." } },
    ["chant.other.short"] = { need = { "quote" }, lines = { "{who}'s battle song in {place}.", "{who} sang it in {place}." } },
    ["chant.answered.short"] = { need = { "quote", "answered" }, lines = { "{who} sang it, {replier} answered.", "{who}'s battle song in {place}." } },
    ["short.quote"] = { need = { "quote" }, lines = { "{who}, in {place}.", "{who} said it in {place}.", "{who}, somewhere in {place}." } },

    -- finds
    ["find.worn"] = { need = { "item", "worn" }, lines = {
        "{Item} you carry came from {place}, {when}.",
        "You found {item} in {place}, {when}. You carry it still.",
        "{Item} on you now was found in {place}, {when}.",
        "You still wear {item} from {place}, {when}.",
        "{Item} has been with you since {place}, {when}.",
    } },
    ["find.worn.short"] = { need = { "item", "worn" }, lines = { "{Item} you carry came from {place}.", "You still wear {item} from {place}." } },
    ["find.kept"] = { need = { "item", "kept" }, lines = {
        "{Item} from {place} is still among your things. You found it {when}.",
        "You kept {item} you found in {place}, {when}.",
        "{Item} from {place} rests in your bags, {when}.",
        "You never parted with {item} from {place}, {when}.",
        "{Item} is still with you, from {place}, {when}.",
    } },
    ["find.kept.short"] = { need = { "item", "kept" }, lines = { "{Item} from {place} is still among your things.", "You kept {item} from {place}." } },
    ["find.gone"] = { need = { "item", "gone" }, lines = {
        "You once carried {item}. It came from {place}, {when}.",
        "{Item} was yours for a while. You found it in {place}, {when}.",
        "{Item} was yours once. It came out of {place} with you, {when}.",
        "You found {item} in {place}, {when}, and carried it a while.",
        "{Item}, once yours, came from {place}, {when}.",
        "Once yours: {item}, from {place}, {when}.",
    } },
    ["find.gone.short"] = { need = { "item", "gone" }, lines = { "{Item} was yours for a while, from {place}.", "You once carried {item} from {place}." } },
    ["find.plain"] = { need = { "item" }, lines = {
        "You found {item} in {place}, {when}.",
        "{Item} came to you in {place}, {when}.",
        "{Item} fell to you in {place}, {when}.",
        "You came away from {place} with {item}, {when}.",
        "In {place}, {when}, {item} was yours.",
    } },
    ["find.plain.short"] = { need = { "item" }, lines = { "You found {item} in {place}.", "{Item} came to you in {place}." } },
    ["find.friend"] = { need = { "item" }, lines = {
        "{Item} went to {who} in {place}, {when}.",
        "{who} came away from {place} with {item}, {when}.",
        "{who} carried {item} out of {place}, {when}.",
        "{Item} was {who}'s in the end, in {place}, {when}.",
        "In {place}, {when}, {item} went to {who}.",
    } },
    ["find.friend.short"] = { need = { "item" }, lines = { "{Item} went to {who} in {place}.", "{who} came away with {item}." } },
    ["find.worn.foe"] = { need = { "item", "worn", "foe" }, lines = {
        "{Item} you carry came off {foe}, {when}.",
        "You took {item} from {foe} in {place}, {when}. You carry it still.",
        "{Foe} gave up {item}, and you wear it still, {when}.",
        "You wear {item} still. It came off {foe}, {when}.",
        "{Item} on you now came off {foe} in {place}, {when}.",
    } },
    ["find.worn.foe.short"] = { need = { "item", "worn", "foe" }, lines = { "{Item} you carry came off {foe}.", "You wear {item} from {foe}." } },
    ["find.plain.foe"] = { need = { "item", "foe" }, lines = {
        "{Item} came off {foe} in {place}, {when}.",
        "You took {item} from {foe}, {when}.",
        "{Foe} fell, and {item} was yours, {when}.",
        "{Item} was {foe}'s before it was yours. {Place}, {when}.",
        "From {foe} in {place} you took {item}, {when}.",
    } },
    ["find.plain.foe.short"] = { need = { "item", "foe" }, lines = { "{Item} came off {foe}.", "You took {item} from {foe}." } },
    ["find.friend.foe"] = { need = { "item", "foe" }, lines = {
        "{Item} went to {who} when {foe} fell, {when}.",
        "{who} took {item} from {foe} in {place}, {when}.",
        "When {foe} fell, {item} went to {who}, {when}.",
        "{who} walked away with {item} from {foe}, {when}.",
        "{Foe} gave up {item} to {who}, {when}.",
    } },
    ["find.friend.foe.short"] = { need = { "item", "foe" }, lines = { "{Item} went to {who} when {foe} fell.", "{who} took {item} from {foe}." } },
    ["left.behind"] = { need = { "item" }, lines = {
        "{Item} stayed behind in {place}, {when}. Nobody took it.",
        "Nobody took {item} in {place}, {when}. It may lie there yet.",
        "{Item} was left in {place}, {when}, for no one.",
        "Somewhere in {place} {item} waits for a hand that never came.",
        "In {place}, {when}, {item} went unclaimed.",
    } },
    ["left.behind.short"] = { need = { "item" }, lines = { "{Item} still lies somewhere in {place}.", "Nobody took {item} in {place}." } },

    -- hard fights
    ["wall.won"] = { need = { "foe" }, lines = {
        "{foe} laid you all low in {place}. Then {foe} fell.",
        "It took more than one try, {when}, but {foe} fell in the end.",
        "{Foe} would not give in at first, in {place}, {when}. In the end it did.",
        "You fell to {foe} in {place}, {when}, and got up to finish it.",
        "{Foe} won the first round in {place}. You won the last.",
    } },
    ["wall.won.short"] = { need = { "foe" }, lines = { "{Foe} laid you all low in {place}. Then it fell.", "It took more than one try, but {foe} fell." } },
    ["wall.lost"] = { need = { "foe" }, lines = {
        "{Foe} stood firm against you in {place}, {when}.",
        "{foe} had the better of you in {place}, {when}.",
        "{Foe} sent you home from {place}, {when}.",
        "You left {foe} standing in {place}, {when}.",
        "{Foe} was still standing when you left {place}, {when}.",
    } },
    ["wall.lost.short"] = { need = { "foe" }, lines = { "{Foe} stood firm against you in {place}.", "{Foe} had the better of you in {place}." } },
    ["wall.hardest"] = { need = { "foe" }, lines = {
        "Of all that stood in your way in {place}, {foe} stood longest.",
        "{foe} was the hard one in {place}, {when}.",
        "{Foe} gave you the most trouble in {place}, {when}.",
        "In {place}, {when}, it was {foe} that held you longest.",
        "No one in {place} held out like {foe}, {when}.",
    } },
    ["wall.hardest.short"] = { need = { "foe" }, lines = { "{Foe} was the hard one in {place}.", "No one in {place} held out like {foe}." } },
    ["clear.clean"] = { need = { "bosses" }, lines = {
        "{n} masters of {place}, and not one of you fell. {last} was the last.",
        "You went through {place} {when} and nobody fell. {last} was the last to stand against you.",
        "{Place}, {when}, and nobody fell. {last} had the last word, and lost it.",
        "Not one of you fell in {place}, {when}. {last} stood last.",
        "{n} masters met you in {place}. {last} was the last, and none of you fell.",
    } },
    ["clear.clean.short"] = { need = { "bosses" }, lines = { "Nobody fell in {place}. {last} was the last.", "A clean road through {place}; {last} last." } },
    ["clear.rough"] = { need = { "bosses" }, lines = {
        "{n} masters of {place} fell to you, {when}. {last} was the last.",
        "{Place} did not go easy on you, {when}. {last} fell all the same.",
        "{Place}, {when}, took its toll. {last} was the last to fall.",
        "You bled for {place}, {when}. {last} fell last.",
        "It was not a clean road through {place}, {when}. {last} was the last.",
    } },
    ["clear.rough.short"] = { need = { "bosses" }, lines = { "{Place} did not go easy. {last} fell last.", "A hard road through {place}; {last} last." } },

    -- alone on the road
    ["fall.plain"] = { need = { "foe" }, lines = {
        "{foe} got the better of you in {place}, {when}.",
        "You fell to {foe} in {place}, {when}.",
        "{Foe} put you down in {place}, {when}.",
        "In {place}, {when}, {foe} was the end of that walk.",
        "{Foe} won that one, in {place}, {when}.",
    } },
    ["fall.plain.short"] = { need = { "foe" }, lines = { "{Foe} got the better of you in {place}.", "You fell to {foe} in {place}." } },
    ["fall.grown"] = { need = { "foe", "grown" }, lines = {
        "{foe} got the better of you in {place}, back when you were greener. It would not, now.",
        "You fell to {foe} in {place}, {when}. You have grown since.",
        "{Foe} put you down in {place}, {when}. Not now.",
        "In {place}, {when}, {foe} was too much for you. It would not be, now.",
        "{Foe} won that one in {place}, {when}. You have come a long way since.",
    } },
    ["fall.grown.short"] = { need = { "foe", "grown" }, lines = { "{Foe} beat you in {place}. It would not, now.", "You fell to {foe} in {place}. Not now." } },

    -- firsts
    ["first.pet"] = { need = { "pet" }, lines = {
        "The day {pet} first walked beside you: {place}, {when}.",
        "{pet} joined you in {place}, {when}.",
        "{pet} found you in {place}, {when}, and stayed.",
        "A new friend at your heel in {place}: {pet}, {when}.",
        "You first met {pet} in {place}, {when}.",
    } },
    ["first.pet.short"] = { need = { "pet" }, lines = { "{pet} joined you in {place}.", "The day {pet} first walked beside you." } },
    ["first.renamed"] = { need = { "pet" }, lines = {
        "The day {old} got a proper name: {old} became {pet}. {place}, {when}.",
        "{old} became {pet} in {place}, {when}.",
        "{old} was a good name, until {pet} was a better one, in {place}, {when}.",
        "In {place}, {when}, {old} turned into {pet}.",
        "{old} answered to {pet} from then on. {place}, {when}.",
    } },
    ["first.renamed.short"] = { need = { "pet" }, lines = { "{old} became {pet} in {place}.", "The day {old} became {pet}." } },
    ["first.feat"] = { need = { "feat" }, lines = {
        "{feat}: you earned it in {place}, {when}.",
        "In {place}, {when}, you earned {feat}.",
        "{feat} was yours from {place} on, {when}.",
        "{place}, {when}: {feat}.",
        "You came away from {place} with {feat}, {when}.",
    } },
    ["first.feat.short"] = { need = { "feat" }, lines = { "{feat}: you earned it in {place}.", "In {place} you earned {feat}." } },
    ["first.step"] = { need = { "step" }, lines = {
        "You came away from {place} sharper than you went in, {when}.",
        "{Place} left you stronger than it found you, {when}.",
        "You found your footing in {place}, {when}.",
        "You came out of {place} harder to rattle, {when}.",
        "You walked into {place} one person and out another, {when}.",
    } },
    ["first.step.short"] = { need = { "step" }, lines = { "You came out of {place} harder to rattle.", "{Place} left you stronger than it found you." } },

    -- the world's own voices
    ["world.boss"] = { need = { "boss" }, lines = {
        "{who}, before the end in {place}, {when}.",
        "{who} said it to your face in {place}, {when}.",
        "{who}, in {place}, with little time left, {when}.",
        "{who}, in {place}, {when}, before the fight was done.",
        "The words of {who}, in {place}, {when}.",
    } },
    ["world.boss.short"] = { need = { "boss" }, lines = { "{who}, before the end in {place}.", "{who} said it to your face." } },
    ["world.voice"] = { need = { "voice" }, lines = {
        "{who}, in {place}, {when}.",
        "You heard {who} say it in {place}, {when}.",
        "{who}, from {place}, {when}.",
        "A voice from {place}, {when}: {who}.",
        "{who} called it out in {place}, {when}.",
    } },
    ["world.voice.short"] = { need = { "voice" }, lines = { "{who}, in {place}.", "You heard {who} in {place}." } },

    -- a reunion
    ["person.last"] = { need = { "person" }, lines = {
        "You and {who} last walked together in {place}, {when}.",
        "The last time with {who} was {place}, {when}.",
        "{who} and you, last, in {place}, {when}.",
        "It was {place}, {when}, the last time you stood beside {who}.",
        "Your last road with {who} was {place}, {when}.",
    } },
    ["person.last.short"] = { need = { "person" }, lines = { "You and {who} last walked together in {place}.", "Your last road with {who} was {place}." } },
    ["person.first"] = { need = { "person" }, lines = {
        "You and {who} first walked together in {place}, {when}.",
        "It began with {who} in {place}, {when}.",
        "You first stood beside {who} in {place}, {when}.",
        "{who} and you, first, in {place}, {when}.",
        "{place}, {when}: the first road with {who}.",
    } },
    ["person.first.short"] = { need = { "person" }, lines = { "You and {who} first walked together in {place}.", "It began with {who} in {place}." } },

    -- a tail, said after the memory on at most one in three, and only when
    -- its fact holds: {they} {them} {their} follow the friend's own words
    ["tail.gone"] = { need = { "gone" }, lines = {
        "You wonder where the road has taken {them} since.",
        "{They} may be anywhere by now.",
        "Your paths have crossed only the once.",
        "One road together, so far.",
        "You wonder if {they} would remember it too.",
    } },
    ["tail.more"] = { need = { "more" }, lines = {
        "You have shared more roads than this one.",
        "This was not the only road you walked together.",
        "{Their} name is in more than one of your books.",
        "You know {them} from other pages too.",
        "There were other roads with {them}.",
    } },

    -- an inner thought, said after a memory now and then (RECALL.thought):
    -- one quiet line of the player's own, kept so plain it fits any
    -- character. It stands on a fact the book keeps, never on a guess, and
    -- the facts are the memory's own (the group it ended in, base name).
    ["thought.find.worn"] = { need = { "worn" }, lines = {
        "It has served you well.", "You would not trade it.", "A good find, that one.", "It has earned its place.", "Still a good fit.",
    } },
    ["thought.find.gone"] = { need = { "gone" }, lines = {
        "It had its day.", "It was good while it lasted.", "Things go their own way.", "It served its time.", "Still, you remember it.",
    } },
    ["thought.find.lostRoll"] = { need = { "lostRoll" }, lines = {
        "You had your eye on that one too.", "Still stings a little.", "It would have suited you.", "Ah well. Someone had to have it.", "You wanted that one, and said so.",
    } },
    ["thought.wall.won"] = { need = { "won" }, lines = {
        "Worth every try.", "It tasted better for the wait.", "You earned that one.", "Some things take a few tries.", "Quietly satisfying, even now.",
    } },
    ["thought.left.behind"] = { need = { "item" }, lines = {
        "You still wonder.", "A small regret, that one.", "Easy to miss, easy to remember.", "Perhaps another day.", "Someone should go back for it.",
    } },
    ["thought.owned.wipe"] = { need = { "wipe" }, lines = {
        "Nobody blamed anyone for long.", "A kind of honesty, that.", "It was a fair thing to say.", "You think well of them for it.", "Easier to laugh about now.",
    } },
    ["thought.fall.grown"] = { need = { "grown" }, lines = {
        "You smile at it now.", "A long road since.", "It seems small now.", "Not that you hold a grudge.", "You were younger then.",
    } },
    -- 1.1.0 (companions overhaul 3.1): a companion at the fire. The moment
    -- is a clause ({did}), the same for every frame; none uses was or were.
    ["companion.memory"] = { need = { "companion" }, lines = {
        "{When}, in {place}, {who} {did}.",
        "{Place}, {when}. {who} {did}.",
        "It was {place}, {when}, and {who} {did}.",
        "{who} {did}. That was {place}, {when}.",
        "The fire brings back {place}: {who} {did}, {when}.",
    } },
    ["companion.memory.quote"] = { need = { "quote", "companion" }, lines = {
        "{When}, in {place}, {who} {did}. Somewhere in it: {quote}",
        "{Place}, {when}. {who} {did}, and said: {quote}",
        "{quote} That was {who}, in {place}, {when}, the night {they} {did}.",
        "You can still hear {who} in {place}: {quote}",
        "{who} {did}, {when}. One thing stayed with you: {quote}",
    } },
    ["companion.memory.short"] = { need = { "companion" }, lines = { "{who} {did}, in {place}.", "{Place}: {who} {did}." } },
    ["companion.did.hardClear"] = { need = { "did" }, lines = { "walked back in every time it threw you out", "got up and went in again beside you" } },
    ["companion.did.raidSave"] = { need = { "did" }, lines = { "would not let you fall", "kept you standing when it was nearly over", "stood between you and the end of it" } },
    ["companion.did.raidBreakthrough"] = { need = { "did" }, lines = { "stood beside you when it fell at last", "was there the night the way opened" } },
    ["companion.did.raidFullSet"] = { need = { "did" }, lines = { "saw the last piece come to you", "was there when your long gathering was done" } },
    ["companion.did.longNight"] = { need = { "did" }, lines = { "stayed until the very end of a long night", "never once asked how late it had grown" } },
    ["companion.did.talk"] = { need = { "did" }, lines = { "talked with you the whole way through", "kept the talk going the whole way" } },
    ["companion.did.byTheFire"] = { need = { "did" }, lines = { "sat by the fire with you a while", "shared the fire and stayed a while" } },
    ["companion.did.whole"] = { need = { "did" }, lines = {
        "walked it with you from the first step to the last",
        "saw it through with you, start to finish",
        "stayed at your side the whole way",
        "kept beside you from beginning to end",
        "stuck with you to the very end",
    } },
    ["companion.did.keptGoing"] = { need = { "did" }, lines = { "would not call it a night", "went on with you when it could have ended there" } },
    ["companion.did.shortHanded"] = { need = { "did" }, lines = { "stood with you when there were too few", "held on beside you with too few to do it" } },
    ["companion.did.laugh"] = { need = { "did" }, lines = { "laughed with you most of the way", "made you laugh more than once" } },
    ["companion.did.midnight"] = { need = { "did" }, lines = { "stayed on beside you past midnight", "kept you company past midnight" } },
    ["companion.did.errands"] = { need = { "did" }, lines = { "ran small errands with you", "shared the day's errands with you" } },

}

ns.NARRATOR_BANKS.recall = { enUS = enUS }

-- The quiet line under a memory, naming the book it came from (a
-- citation, not prose, so one form each; the UI sets it small and muted).
-- Slots: {title} the book's own title, {vol} its number among this
-- character's books of the same place (a Roman numeral II to XII; from
-- the thirteenth on, "entry" with the plain number), {page} only when
-- the book really keeps one, {when} the time words. The game's fonts
-- carry no long dash or middle dot, so the parts are set apart by commas.
--   single: the only book of that place    vol: 2 to 12    entry: 13 on
--   short: a flight    empty: a character with no book yet
ns.RECALL_ATTR = { enUS = {
    ["single"] = 'Retold, "{title}"',
    ["single.page"] = 'Retold, "{title}", page {page}',
    ["single.when"] = 'Retold, "{title}", {when}',
    ["vol"] = 'Retold, "{title}", Vol. {vol}',
    ["vol.page"] = 'Retold, "{title}" ({vol}), page {page}',
    ["entry"] = 'Retold, "{title}", Entry {vol}',
    ["short"] = 'Retold, "{title}"',
    ["short.vol"] = 'Retold, "{title}" ({vol})',
    ["empty"] = "Retold, an unwritten chronicle",
} }

-- Places that read with "the" inside a sentence (lower case key)
ns.RECALL_PLACES = { enUS = {
    ["wailing caverns"] = "the Wailing Caverns", ["deadmines"] = "the Deadmines", ["stockade"] = "the Stockade",
    ["barrens"] = "the Barrens", ["hinterlands"] = "the Hinterlands", ["scarlet monastery"] = "the Scarlet Monastery",
    ["ruins of lordaeron"] = "the Ruins of Lordaeron", ["badlands"] = "the Badlands", ["arathi highlands"] = "the Arathi Highlands",
    ["wetlands"] = "the Wetlands", ["swamp of sorrows"] = "the Swamp of Sorrows", ["blasted lands"] = "the Blasted Lands",
    ["burning steppes"] = "the Burning Steppes", ["eastern plaguelands"] = "the Eastern Plaguelands",
    ["western plaguelands"] = "the Western Plaguelands", ["temple of atal'hakkar"] = "the Temple of Atal'Hakkar",
} }

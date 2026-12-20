-- Retold - Banks/Bank_Volume.lua (1.4, Solo Living Volumes, milestone 3)
-- The words of a living volume: a character's road through one zone, or one
-- month at the top of the road. Stories/NarratorVolume.lua picks and fills
-- them (ns.BankBest / ns.BankLines, seeded by the volume and the card, so the
-- same volume always reads the same). A fall itself is never worded here: the
-- fall narrator tells it (Stories/NarratorFalls.lua, F.Solo). Data only.
--
-- The slots:
--   {who}        the character's first name
--   {they} {them} {their} {themself} {were}   the character's own words
--                ("she", "her", "her", "herself", "was"; "they ... were"
--                where the game did not say)
--   {place}      the zone ("the Barrens" inside a sentence), {Place} in a title
--   {sub}        the part of the zone ("Raven Hill")
--   {month}      the month of a volume at the top of the road, in words
--   {foe}        a foe as the line needs it: a named one by name, a kind of
--                foe with its article ("a Defias Pillager") or, where a line
--                says "every {foe}", bare; {foes} the kind in the plural
--   {name}       a stranger's full name; {Name} the same in a title (a title
--                names a person in full, never the first name alone)
--   {names}      the names of a short band, {with} who stood with you
--   {n} {times} {nth} {evenings} {visits}   counts, always in words
--   {item} {mount} {quest}   a thing's own name, as the game gave it;
--                {quests} two or three of them; {ItemT} {QuestT} in a title
--   {blow}       the blow a player's killing stroke was, as the game named it
--   {words}      a line as typed (only inside quotation marks)
--   {zone}       where a retired piece was first worn; {steps} how many steps
--                of the road it was kept ("five steps"), in words; in a
--                memory line, where the earlier moment was
--   {dungeon} {prev}   a place gone into together; the zone walked before
--   {deed}       an emote as an action (the game's or the player's words,
--                filled in last, never in quotation marks)
--   {first}      in the full telling's stitches: a stranger's first name
--                (said in full just before), or "the stranger" / "one of them"
-- Every group declares its need and has three wordings or more. No figure,
-- no game word, no weather, no feeling or thought of the character's that
-- nobody logged, no long dash, plain ASCII. The narrator may keep its own dry
-- word on how things went (CLAUDE.md, "Narrator asides in solo books"), and
-- says a physical thing only from the facts (a potion only when the moment
-- logged one). The narrator never swears. A title is short.
-- In character later: only these wordings change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local function G(need, lines) return { need = need, lines = lines } end

local enUS = {
    -- ---- the book ---------------------------------------------------
    ["title.zone"] = G({ "title", "zone" }, {
        "{Place}",
        "Days in {Place}",
        "The Road Through {Place}",
        "{Who} in {Place}",
    }),
    ["title.month"] = G({ "title", "month" }, {
        "{Month}",
        "{Month} at the Top",
        "A {Month} Road",
        "The Long {Month}",
    }),
    ["cover.zone"] = G({ "cover", "zone" }, {
        "{Who}'s road through {place}.",
        "{Place}, as {who} walked it alone.",
        "The days {who} spent in {place}.",
    }),
    ["cover.month"] = G({ "cover", "month" }, {
        "{Month}, at the far end of the road.",
        "{Who}'s {month}, with the long climb behind {them}.",
        "A month of {who}'s days, after the long climb.",
    }),
    ["open.zone"] = G({ "open", "zone" }, {
        "What follows is {place} as {who} walked it.",
        "These are the days {who} spent in {place}, told in the order they came.",
        "This is the road {who} walked through {place}, a little at a time.",
    }),
    ["open.month"] = G({ "open", "month" }, {
        "By {month} the long climb was behind {who}, and the days went on all the same.",
        "These are {who}'s days in {month}, after the road had been walked to its end.",
        "In {month}, {who} was at the far end of the road, and still out on it.",
    }),
    ["back.zone"] = G({ "back", "zone" }, {
        "Not one great tale but many small ones, all from {place}.",
        "{Place}, kept the way {who} lived it, a moment at a time.",
        "The falls, the faces and the steps along the way: {place}, as {who} walked it.",
    }),
    ["back.month"] = G({ "back", "month" }, {
        "Not one great tale but many small ones, all from {month}.",
        "{Month}, kept the way {who} lived it, a moment at a time.",
        "The falls, the faces and the small things of {month}, as {who} lived them.",
    }),
    ["back.count"] = G({ "back", "count" }, {
        "All of it over {evenings}.",
        "It took {evenings}, all told.",
        "{Evenings} of it, all told.",
    }),
    ["back.settled"] = G({ "back", "settled" }, {
        "One old debt was paid along the way.",
        "And before the end, a score was settled.",
        "Before the end, {who} paid back what was owed.",
    }),
    ["bound.level60"] = G({ "bound", "level60" }, {
        "That was where the climb ended, at the very top of the road.",
        "{Who} had come as far as the road goes, and the book was closed.",
        "And then the road ran out, and the book with it.",
    }),
    ["bound.outleveled"] = G({ "bound", "outleveled" }, {
        "{Who} had outgrown {place} by then, and the book was closed.",
        "By then {place} had nothing left that could stand against {them}, and the book was closed.",
        "{Place} was behind {them} now, and the book was closed.",
    }),
    ["bound.manual"] = G({ "bound", "manual" }, {
        "{Who} closed the book by {their} own hand.",
        "Here {who} chose to close the book.",
        "{Who} decided this was the end of it, and closed the book.",
    }),
    ["bound.month"] = G({ "bound", "month" }, {
        "Then the month turned, and the book was closed.",
        "{Month} ended, and the book with it.",
        "The month ran out, and so did the book.",
    }),

    -- ---- chapters -------------------------------------------------
    ["chapter.first"] = G({ "chapter", "first" }, {
        "Into {Place}",
        "First Steps",
        "The Way In",
    }),
    ["chapter.again"] = G({ "chapter", "again" }, {
        "Back to {Place}",
        "{Place} Again",
        "The Way Back",
    }),
    ["chapter.again.nth"] = G({ "chapter", "again", "nth" }, {
        "Back to {Place}",
        "{Place} Again",
        "The {Nth} Visit",
    }),
    ["chapter.day"] = G({ "chapter", "day" }, {
        "The {Day} of {Month}",
        "{Month}, the {Day}",
        "On the {Day}",
    }),
    ["chapter.later"] = G({ "chapter", "later" }, {
        "Afterwards",
        "After the Book Closed",
        "Later On",
    }),

    -- ---- card titles ------------------------------------------------
    ["t.arrival"] = G({ "t", "arrival" }, { "Into {Place}", "First Steps in {Place}", "The Way Into {Place}" }),
    ["t.arrival.sub"] = G({ "t", "arrival", "sub" }, { "Arrival at {Sub}", "First Steps at {Sub}", "Into {Sub}" }),
    ["t.return"] = G({ "t", "return" }, { "Back to {Place}", "Return to {Place}", "{Place} Again" }),
    ["t.return.sub"] = G({ "t", "return", "sub" }, { "Back at {Sub}", "Return to {Sub}", "{Sub} Again" }),
    ["t.fall"] = G({ "t", "fall" }, { "A Fall on the Road", "Down on the Road", "A Hard Day" }),
    ["t.fall.sub"] = G({ "t", "fall", "sub" }, { "A Fall at {Sub}", "Down at {Sub}", "Stopped at {Sub}" }),
    ["t.fall.falling"] = G({ "t", "fall", "world:falling" }, { "A Long Drop", "Over the Edge", "Too Far Down" }),
    ["t.fall.water"] = G({ "t", "fall", "world:water" }, { "Deep Water", "Out of Breath", "Too Far Out" }),
    ["t.fall.fire"] = G({ "t", "fall", "world:fire" }, { "Too Close to the Fire", "Burned", "The Heat" }),
    ["t.fall.slime"] = G({ "t", "fall", "world:slime" }, { "The Green Slime", "Bad Footing", "Into the Slime" }),
    ["t.debt"] = G({ "t", "debt" }, { "A Debt on the Road", "An Old Score Begins", "Something Owed" }),
    ["t.debt.sub"] = G({ "t", "debt", "sub" }, { "A Debt at {Sub}", "Owed at {Sub}", "A Score Begun at {Sub}" }),
    ["t.debt.one"] = G({ "t", "debt", "one" }, { "A Debt to {FoeT}", "Owed by {FoeT}", "{FoeT}, Remembered" }),
    ["t.debt.kind"] = G({ "t", "debt", "kind" }, { "A Quarrel with {FoesT}", "Bad Blood", "{FoesT}" }),
    ["t.settled"] = G({ "t", "settled" }, { "Debt Settled", "Paid in Full", "The Score Settled" }),
    ["t.settled.one"] = G({ "t", "settled", "one" }, { "{FoeT}, Answered", "Even with {FoeT}", "Paid Back in Full" }),
    ["t.settled.kind"] = G({ "t", "settled", "kind" }, { "Even with {FoesT}", "Paid Back in Kind", "The Score Settled" }),
    ["t.stranger"] = G({ "t", "stranger" }, { "A Stranger on the Road", "A Passing Stranger", "Someone on the Road" }),
    -- (a title names the person in full and says what passed between you)
    ["t.stranger.named"] = G({ "t", "stranger", "named" }, { "Words with {Name}", "A Talk with {Name}", "{Name} on the Road" }),
    ["t.stranger.save"] = G({ "t", "stranger", "save" }, { "A Stranger's Hand", "Pulled Back", "Saved on the Road" }),
    ["t.stranger.save.named"] = G({ "t", "stranger", "save", "named" }, { "Saved by {Name}", "{Name}'s Hand", "Pulled Back by {Name}" }),
    ["t.stranger.res"] = G({ "t", "stranger", "res" }, { "Raised by a Stranger", "Brought Back", "A Stranger's Mercy" }),
    ["t.stranger.res.named"] = G({ "t", "stranger", "res", "named" }, { "Raised by {Name}", "Brought Back by {Name}", "{Name}'s Mercy" }),
    ["t.stranger.buff.named"] = G({ "t", "stranger", "buff", "named" }, { "A Blessing from {Name}", "{Name}'s Blessing", "Blessed by {Name}" }),
    ["t.stranger.duel.named"] = G({ "t", "stranger", "duel", "named" }, { "A Duel with {Name}", "A Friendly Duel with {Name}", "Crossing Blades with {Name}" }),
    ["t.stranger.gift.named"] = G({ "t", "stranger", "gift", "named" }, { "A Gift from {Name}", "{Name}'s Gift", "Given by {Name}" }),
    ["t.stranger.craft.named"] = G({ "t", "stranger", "craft", "named" }, { "Made by {Name}", "{Name}'s Handiwork", "A Gift from {Name}" }),
    ["t.stranger.trade.named"] = G({ "t", "stranger", "trade", "named" }, { "A Trade with {Name}", "Trading with {Name}", "A Bargain with {Name}" }),
    ["t.company"] = G({ "t", "company" }, { "Company on the Road", "A Short Band", "Fellow Travellers" }),
    ["t.company.friend"] = G({ "t", "company", "friend" }, { "{Name} Again", "Meeting {Name} Again", "{Name}, an Old Friend" }),
    ["t.named"] = G({ "t", "named" }, { "{FoeT}", "The End of {FoeT}", "{FoeT} Falls" }),
    ["t.road"] = G({ "t", "road" }, { "On the Road", "Along the Way", "Small Steps", "Quiet Days" }),
    -- (a road card names its thing: the piece put away, the errand, the tenth step)
    ["t.road.gear"] = G({ "t", "road", "gear" }, { "{ItemT} Put Away", "Farewell to {ItemT}", "The Last of {ItemT}" }),
    ["t.road.errand"] = G({ "t", "road", "errand" }, { "{QuestT}", "{QuestT}, Seen Through", "Seeing {QuestT} Through" }),
    ["t.road.tenth"] = G({ "t", "road", "tenth" }, { "The {Nth} Step", "Up to the {Nth} Step", "The {Nth} Step of the Road" }),
    ["t.errand"] = G({ "t", "errand" }, { "An Errand Done", "Seen Through", "Done and Delivered" }),
    ["t.errand.title"] = G({ "t", "errand", "title" }, { "{QuestT}", "{QuestT}, Seen Through", "Seeing {QuestT} Through" }),
    ["t.edge"] = G({ "t", "edge" }, { "A Close Thing", "On the Edge", "Nearly" }),
    ["t.kept.mount"] = G({ "t", "kept", "mount" }, { "A New Mount", "Riding On", "In the Saddle" }),
    ["t.kept.tame"] = G({ "t", "kept", "tame" }, { "A Tamed Beast", "A New Companion", "Won Over" }),
    ["t.mark"] = G({ "t", "mark" }, { "A Moment Kept", "In {Their} Own Words", "A Mark on the Road" }),
    ["t.tale"] = G({ "t", "tale" }, { "A Tale of {Place}", "Down into {Place}", "{Place}" }),
    ["t.later"] = G({ "t", "later" }, { "Afterwards", "After the Book Closed", "One More Moment" }),

    -- ---- arrivals ---------------------------------------------------
    ["arrive"] = G({ "arrive" }, {
        "{who} came into {place}.",
        "{who} set foot in {place} for the first time.",
        "The road brought {who} into {place}.",
    }),
    ["arrive.sub"] = G({ "arrive", "sub" }, {
        "{who} came into {place} by way of {sub}.",
        "The road brought {who} into {place}, by {sub} first.",
        "{who} first set foot in {place} near {sub}.",
    }),
    ["return"] = G({ "return" }, {
        "{who} came back to {place}.",
        "The road led {who} back into {place}.",
        "{place} again, and {who} out on its roads.",
    }),
    ["return.nth"] = G({ "return", "nth" }, {
        "{who} came back to {place}, for the {nth} time.",
        "For the {nth} time the road led {who} into {place}.",
        "{place} again, and the {nth} visit.",
    }),

    -- ---- a fall (the fall line itself is the fall narrator's) -------------
    ["fall.first"] = G({ "fall", "first" }, {
        "It was the first time the road had put {who} on the ground.",
        "Never before had the road laid {who} low.",
        "That was the first fall of {their} road.",
    }),
    ["fall.more"] = G({ "fall", "more" }, {
        "{times} on that road it ended the same way.",
        "It happened {times} before {who} moved on.",
        "The same thing happened {times} there.",
    }),
    ["fall.more.foe"] = G({ "fall", "more", "foe" }, {
        "{foe} put {who} on the ground {times} in that stretch.",
        "That was {times} now that {foe} had the better of {who}.",
        "In all, {foe} won {times} there.",
    }),
    -- a player's killing blow, by the blow's own name (the line names the foe once)
    ["fall.player.blow"] = G({ "fall", "player", "blow" }, {
        "{foe} ended it for {who} with {blow}, out on the open road.",
        "It was {foe}'s {blow} that put {who} on the ground.",
        "{who} fell to {foe}'s {blow}, far from any help.",
    }),

    -- the same way of dying again in one volume (the world: a long drop, fire or
    -- lava, deep water): from the second time, the narrator's dry word replaces
    -- the fall line (the fall narrator still tells the first one, and every foe)
    ["fall.again.falling"] = G({ "fall", "again", "falling" }, {
        "{who} went over an edge again, and the ground won the argument again.",
        "Still not clear on where the ledges ended, {who} found the bottom of another one.",
        "Gravity had the better of {who} once more, and did not even have to try.",
    }),
    ["fall.again.fire"] = G({ "fall", "again", "fire" }, {
        "{who} stepped too close to the fire again, as if the first lesson had not stuck.",
        "The fire took {who} once more, as though the last time had not been warning enough.",
        "{who} found the burning ground again, and it was no kinder than before.",
    }),
    ["fall.again.water"] = G({ "fall", "again", "water" }, {
        "{who} trusted the deep water once too often.",
        "The water took {who} again, and it had not grown any shallower.",
        "Once more {who} stayed out too long in the deep, and the water kept {them}.",
    }),
    -- ---- a debt (a grudge opened) -----------------------------------------
    -- (a creature of a kind: the grudge is with that kind of creature, never one beast;
    -- the card says the fact first, then this vow)
    ["debt.kind"] = G({ "debt", "kind" }, {
        "After that, {who} had a quarrel with every {foe} on that road.",
        "From then on, that kind of creature was {who}'s to settle with.",
        "From then on, any {foe} that crossed {their} path would answer for it.",
    }),
    ["debt.one"] = G({ "debt", "one" }, {
        "From that day on, {foe} was {who}'s to find.",
        "{who} would not forget {foe}.",
        "Some day {who} meant to come back for {foe}.",
    }),
    -- (an enemy player the book does not name: a shared book, by default)
    ["debt.player.unnamed"] = G({ "debt", "player", "unnamed" }, {
        "{who} did not know the name, but would know the face again.",
        "Whoever it was, {who} meant to meet them on the road again.",
        "{who} did not mean to let that one go unanswered.",
    }),
    ["debt.player"] = G({ "debt", "player" }, {
        "{who} would remember the name {foe}.",
        "{foe} was not a name {who} meant to forget.",
        "Some day {who} would find {foe} again.",
    }),
    ["debt.count"] = G({ "debt", "count" }, {
        "It had happened {times} by then.",
        "That made it {times}.",
        "By then it was {times}, and {times} was enough.",
    }),

    -- ---- a debt settled (revenge) -----------------------------------------
    ["settled.one"] = G({ "settled", "one" }, {
        "{who} found {foe} again, and this time it did not end the same way.",
        "{foe} met {who} once more, and did not get up from it.",
        "The debt to {foe} was paid that day.",
    }),
    ["settled.kind"] = G({ "settled", "kind" }, {
        "{who} came back for the {foes}, and this time one of them fell by {their} hand.",
        "This time it was {foe} on the ground, and {who} standing over it.",
        "{who} paid the {foes} back in kind.",
    }),
    ["settled.player.unnamed"] = G({ "settled", "player", "unnamed" }, {
        "The one who had put {who} on the ground met {them} again, and this time it ended the other way.",
        "{who} met that player on the road once more, and this time {they} {were} the one left standing.",
        "The score with that player was settled on the open road.",
    }),
    ["settled.player"] = G({ "settled", "player" }, {
        "{who} found {foe} again, and this time {they} {were} the one left standing.",
        "{foe} got what was owed.",
        "The score with {foe} was settled on the open road.",
    }),
    -- how much stronger since the grudge began: bands, never a count
    ["settled.same"] = G({ "settled", "same" }, {
        "{who} was no stronger than the last time, and it went the other way all the same.",
        "Nothing had changed in {who} since then but the ending.",
        "{who} came back no stronger than before, and still won.",
    }),
    ["settled.little"] = G({ "settled", "little" }, {
        "{who} had grown a little stronger since the last meeting.",
        "A little stronger than before, {who} stayed on {their} feet this time.",
        "{who} came back a little stronger, and it was enough.",
    }),
    ["settled.much"] = G({ "settled", "much" }, {
        "{who} had grown a good deal stronger since the last meeting.",
        "With many steps of the road behind {them} since then, {who} stayed on {their} feet this time.",
        "{who} came back far stronger than the last time.",
        "The road had made {who} much harder to put down since then.",
    }),
    ["settled.with"] = G({ "settled", "with" }, {
        "{with} stood with {who} that day.",
        "{who} did not do it alone: {with} fought at {their} side.",
        "{who} had {with} at {their} side.",
    }),
    ["settled.alone"] = G({ "settled", "alone" }, {
        "{who} did it alone.",
        "Nobody stood with {them} that day.",
        "No one stood at {their} side, and it was enough.",
    }),
    ["settled.unfinished"] = G({ "settled", "unfinished" }, {
        "The book of that road was long closed, and {who} had not forgotten.",
        "It had waited a long time, past the closing of that road's book.",
        "Even after that road's book was closed, the debt had stayed open.",
    }),

    -- ---- strangers ------------------------------------------------------
    ["stranger.save"] = G({ "stranger", "save" }, {
        "A stranger's hand pulled {who} back from the edge.",
        "{who} was all but gone when a stranger pulled {them} back.",
        "Help came from a stranger, just in time.",
    }),
    ["stranger.save.named"] = G({ "stranger", "save", "named" }, {
        "{name}'s hand pulled {who} back from the edge.",
        "{who} was all but gone when {name} pulled {them} back.",
        "Help came from {name}, just in time.",
    }),
    -- raised from death by someone passing (the same proof as a blessing: who cast it)
    ["stranger.res"] = G({ "stranger", "res" }, {
        "A stranger stopped and brought {who} back to life.",
        "{who} lay dead on the road until a stranger raised {them}.",
        "Someone passing by raised {who} from where {they} had fallen.",
    }),
    ["stranger.res.named"] = G({ "stranger", "res", "named" }, {
        "{name} stopped and brought {who} back to life.",
        "{who} lay dead on the road until {name} raised {them}.",
        "{name} raised {who} from where {they} had fallen.",
    }),
    ["stranger.buff"] = G({ "stranger", "buff" }, {
        "A stranger passing by left {who} a blessing.",
        "Someone {who} never knew stopped to bless {them}.",
        "A blessing came from a passing stranger.",
    }),
    ["stranger.buff.named"] = G({ "stranger", "buff", "named" }, {
        "{name} stopped long enough to bless {who} on the way.",
        "{name} passed by and left {who} a blessing.",
        "On the road, {name} spared a blessing for {who}.",
    }),
    ["stranger.duel.named"] = G({ "stranger", "duel", "named" }, {
        "{who} crossed blades with {name} for sport, and lost.",
        "{name} had the better of {who} in a duel.",
        "{who} lost a duel to {name}, with no harm done.",
    }),
    ["stranger.duel.won"] = G({ "stranger", "duel", "named", "won" }, {
        "{who} crossed blades with {name} for sport, and won.",
        "{who} and {name} fought a duel, and {who} had the better of it.",
        "In a duel with {name}, {who} came out on top.",
    }),
    ["stranger.trade.named"] = G({ "stranger", "trade", "named" }, {
        "{who} made a trade with {name} there on the road.",
        "{name} and {who} did some trading.",
        "{who} and {name} struck a trade.",
    }),
    ["stranger.gift.named"] = G({ "stranger", "gift", "named" }, {
        "{name} gave {who} something for the road.",
        "{who} came away with a gift from {name}.",
        "{name} left {who} a gift.",
    }),
    ["stranger.craft.named"] = G({ "stranger", "craft", "named" }, {
        "{name} made something for {who}.",
        "{who} had something made by {name}.",
        "{name} worked a little craft for {who}.",
    }),
    ["stranger.talk.named"] = G({ "stranger", "talk", "named" }, {
        "{who} and {name} stopped to talk a while.",
        "{name} and {who} talked for a time, there on the road.",
        "{who} spent a while talking with {name}.",
    }),
    ["stranger.talk"] = G({ "stranger", "talk" }, {
        "{who} stopped to talk a while with a stranger.",
        "A stranger and {who} talked for a time, there on the road.",
        "{who} spent a while talking with someone passing through.",
    }),
    ["stranger.also"] = G({ "stranger", "also" }, {
        "They talked a while as well.",
        "There were words between them too.",
        "And they talked for a time.",
    }),

    -- ---- company --------------------------------------------------------
    ["company.friend.named"] = G({ "company", "friend", "named" }, {
        "An old friend, {name}, crossed {who}'s road there.",
        "{who} ran into {name} again, an old friend.",
        "{name}, a friend from before, turned up on the same road.",
    }),
    -- (a book that names nobody)
    ["company.friend"] = G({ "company", "friend" }, {
        "An old friend crossed {who}'s road there.",
        "{who} ran into an old friend again.",
        "A friend from before turned up on the same road.",
    }),
    ["company.pug"] = G({ "company", "pug" }, {
        "For a short while {who} went along with a band of {n}.",
        "{who} joined a band of {n} for a short stretch.",
        "A band of {n} took {who} along for a while.",
    }),
    ["company.pug.names"] = G({ "company", "pug", "names" }, {
        "For a short while {who} went along with {names}.",
        "{who} joined up with {names} for a short stretch.",
        "{who} fell in with {names} for a little while.",
    }),

    -- ---- a named foe brought down ---------------------------------------------
    ["named"] = G({ "named" }, {
        "{who} brought down {foe}.",
        "{foe} did not survive meeting {who}.",
        "{who} put an end to {foe}.",
    }),
    ["named.sub"] = G({ "named", "sub" }, {
        "{foe} fell to {who} near {sub}.",
        "Near {sub}, {who} brought down {foe}.",
        "{who} put an end to {foe} at {sub}.",
    }),
    ["named.rare"] = G({ "named", "rare" }, {
        "{who} came across {foe}, one that few ever find, and brought it down.",
        "{foe} was a rare sight, and {who} made it the last one.",
        "Few ever see {foe}. {who} saw it, and ended it.",
    }),
    ["named.first"] = G({ "named", "first" }, {
        "It was the first of its like {who} had brought down.",
        "No foe of that kind had fallen to {who} before.",
        "It was the first of its kind {they} had hunted.",
    }),
    ["named.first.rare"] = G({ "named", "first", "rare" }, {
        "It was {their} first rare creature on this road.",
        "No rare creature had fallen to {who} on this road before.",
        "It was the first rare creature {who} had found on this road.",
    }),

    -- ---- the road between ------------------------------------------------
    -- (a level up: each wording has its own head verb, and the ring never
    -- takes the same head twice in a row; NarratorVolume VN.HEADS)
    ["road.level"] = G({ "road", "level" }, {
        "{who} left that stretch a little sharper than {they} had gone into it.",
        "The road made {who} a step harder to put down.",
        "{who} came out of that stretch tougher than {they} went in.",
        "{who} took another step up the long road, which went on regardless.",
        "{who} rose another step, and the road did not seem impressed.",
        "Somewhere along that stretch, {who} grew stronger without much ceremony.",
        "The road carried {who} a step further up, as roads do.",
        "{who} gained another step on the long climb, earned the plain way.",
    }),
    ["road.levels"] = G({ "road", "levels" }, {
        "{who} grew stronger {times} along that stretch, and the road kept count.",
        "Along the way {who} took {n} steps up the long road.",
        "{who} rose {n} steps along that stretch, one stubborn stride at a time.",
        "That stretch carried {who} {n} steps further up the road.",
        "{who} gained {n} steps on the long climb before it was done.",
        "By the end of that stretch the road had made {who} stronger {times} over.",
    }),
    -- (the volume's very first card: the road starting through the place, named)
    ["road.level.start"] = G({ "road", "level", "start" }, {
        "{who} grew stronger before {they} had properly started through {place}.",
        "{place} had barely begun, and already the road had made {who} stronger.",
        "{who} took a step up the road early on in {place}.",
    }),
    ["road.levels.start"] = G({ "road", "levels", "start" }, {
        "{place} was only just begun, and the road had made {who} stronger {times}.",
        "{who} grew stronger {times} in {their} first stretch of {place}.",
        "{who} rose {n} steps in the first stretch of {place}.",
    }),
    -- a tenth step of the road (the step's own words, as the run books keep a tenth step plain)
    ["road.tenth"] = G({ "road", "tenth" }, {
        "{who} reached the {nth} step of the road, a round mark, and walked on past it.",
        "The {nth} step of the road, and {who} had walked every bit of it.",
        "{who} came to the {nth} step of the long climb, a round mark on a long road.",
    }),
    ["road.tenth.among"] = G({ "road", "tenth", "among" }, {
        "The {nth} step of the long road was one of them.",
        "Among them was the {nth} step of the road.",
        "One of them was the {nth} step of the long climb.",
    }),
    ["road.errand.title"] = G({ "road", "errand", "title" }, {
        "{who} settled the business of {quest} before moving on.",
        "{who} put {quest} behind {them} and kept walking.",
        "{quest} was done with, and {who} was on {their} way again.",
    }),
    ["road.errands.titles"] = G({ "road", "errands", "titles" }, {
        "{who} saw to {quests} and kept walking.",
        "Along the way {who} settled {quests}, one after another.",
        "{who} put {quests} behind {them} before moving on.",
    }),
    ["road.errand"] = G({ "road", "errand" }, {
        "{who} did someone there a good turn, and moved on.",
        "There was an errand to see to, and {who} saw to it.",
        "{who} settled someone's business there before moving on.",
    }),
    ["road.errands"] = G({ "road", "errands" }, {
        "{who} saw {n} errands through and kept walking.",
        "Along the way {who} saw to {n} errands, none of them {their} own.",
        "{who} settled {n} errands along the way, one after another.",
    }),
    ["road.gear"] = G({ "road", "gear" }, {
        "{who} finally set {item} aside after a long road together.",
        "{item} had done its share, and {who} laid it aside at last.",
        "{who} retired {item} at last.",
    }),

    -- (a piece put away, told by where it was first worn: eqZone, and how many
    -- steps of the road it was kept, in words; old moments without it keep road.gear)
    ["road.gear.origin"] = G({ "road", "gear", "origin" }, {
        "{item}, first worn in {zone}, was finally laid aside.",
        "{who} set aside {item}, first strapped on in {zone}.",
        "{who} had worn {item} since {zone}, and finally put it away.",
    }),
    ["road.gear.origin.worn"] = G({ "road", "gear", "origin", "worn" }, {
        "{item}, first worn in {zone} and kept through {steps} of the road, was finally laid aside.",
        "{who} set aside {item}, first strapped on in {zone} and carried through {steps} of the road.",
        "{who} had worn {item} since {zone}, through {steps} of the road, and finally put it away.",
    }),
    -- ---- an errand that mattered ------------------------------------------------
    ["errand"] = G({ "errand" }, {
        "{who} carried an errand that mattered all the way to its end.",
        "It was an errand that mattered, and {who} saw it done.",
        "{who} took on an errand of some weight, and finished it.",
    }),
    ["errand.title"] = G({ "errand", "title" }, {
        "{who} saw {quest} through to the end.",
        "{quest} was finished, and {who} was the one who finished it.",
        "{who} carried {quest} all the way to its end.",
    }),

    -- ---- close calls ------------------------------------------------------
    ["edge"] = G({ "edge" }, {
        "{who} came within a breath of the ground, and somehow stayed off it.",
        "It was close, very close, and {who} walked away from it anyway.",
        "{who} was nearly lost there, and declined the offer.",
    }),
    ["edge.potion"] = G({ "edge", "potion" }, {
        "Down to {their} last breath, {who} reached for a potion, the only argument left.",
        "A potion pulled {who} back from the very edge, and not a moment early.",
        "{who} was nearly gone when a potion brought {them} back.",
    }),
    ["edge.heal"] = G({ "edge", "heal" }, {
        "With almost nothing left, {who} mended {themself} and stayed upright.",
        "{who} had one foot over the edge before a quick mend pulled {them} back.",
        "A last mend, with almost nothing left, kept {who} on {their} feet.",
    }),
    ["edge.more"] = G({ "edge", "more" }, {
        "It came that close {times} along that stretch.",
        "That happened {times} before the stretch was done, which is pushing it.",
        "And it was not the only time: {times} in all.",
    }),

    -- ---- things kept --------------------------------------------------------
    ["kept.mount"] = G({ "kept", "mount" }, {
        "From then on {who} rode.",
        "{who} had a mount of {their} own at last.",
        "The walking days were over, and {who} rode from then on.",
    }),
    ["kept.mount.named"] = G({ "kept", "mount", "named" }, {
        "{who} rode on from there on {mount}.",
        "{mount} carried {who} from then on.",
        "From then on {who} rode, on {mount}.",
    }),
    ["kept.tame"] = G({ "kept", "tame" }, {
        "{who} tamed a beast there, and kept it.",
        "A wild beast became {who}'s own there.",
        "{who} won over a beast there, and it stayed.",
    }),
    ["kept.tame.named"] = G({ "kept", "tame", "named" }, {
        "{who} tamed {mount}, and it stayed at {their} side.",
        "{mount} was {who}'s from then on.",
        "{who} won over {mount}, and kept it.",
    }),

    -- ---- a mark ------------------------------------------------------------
    ["mark"] = G({ "mark" }, {
        "{who} marked the moment.",
        "{who} stopped there and made a mark of it.",
        "That moment {who} chose to keep.",
    }),
    ["mark.words"] = G({ "mark", "words" }, {
        "{who} stopped there to set down a few words of {their} own.",
        "{who} marked the moment in {their} own words.",
        "There {who} paused and wrote something down.",
    }),
    ["mark.quote"] = G({ "mark", "quote" }, {
        "The words were {their} own: \"{words}\"",
        "In {their} own words: \"{words}\"",
        "{who} wrote: \"{words}\"",
    }),

    -- ---- a tale of its own -----------------------------------------------------
    ["tale"] = G({ "tale" }, {
        "{who} stepped off the road for {place}, a tale kept between its own covers.",
        "The road turned aside into {place} for a while, and that tale has a book of its own.",
        "{who} took the way into {place}, and that tale is kept between its own covers.",
    }),

    -- ---- the full telling's stitches (NarratorVolumeBook.lua): never on a card ----
    -- a stranger raised the character soon after a fall, at the same spot: the
    -- second sentence of one arc ({name}: the stranger in full, or "a stranger")
    ["fall.raised"] = G({ "fall", "raised" }, {
        "It was {name} who came along and brought {them} back.",
        "{name} found {them} there and raised {them} up.",
        "Then {name} stopped and brought {them} back to life.",
    }),
    -- a step up the road, and a fall within the quarter hour after it
    ["irony.level"] = G({ "irony", "level" }, {
        "{who} had only just grown stronger, and the road was not impressed.",
        "A fresh step up the road bought {who} only a short while.",
        "{who} had been stronger for a quarter of an hour at most when the road pushed back.",
    }),
    -- the same person in the very next moment: no second introduction
    -- ({first}: the stranger's first name; in a book that names nobody "the
    -- stranger", or "one of them" right after a band)
    ["bridge.gift"] = G({ "bridge", "gift" }, {
        "Before they parted ways, {first} pressed something into {their} hand for the road.",
        "{first} did not leave without a parting gift for {who}.",
        "When they went their separate ways, {first} left {them} something for the road.",
    }),
    ["bridge.trade"] = G({ "bridge", "trade" }, {
        "Before they parted, {first} and {who} struck a trade as well.",
        "{first} stayed long enough to trade with {them}.",
        "There was a trade between them too before they went their separate ways.",
    }),
    ["bridge.craft"] = G({ "bridge", "craft" }, {
        "{first} also made something for {them} before they parted.",
        "Before they went their separate ways, {first} worked a small craft for {who}.",
        "{first} had a little craft to spare for {them} as well.",
    }),
    ["bridge.talk"] = G({ "bridge", "talk" }, {
        "{first} lingered long enough after to trade a few words.",
        "They did not part at once, and {first} and {who} talked a while.",
        "Afterwards, {first} stayed for a few words.",
    }),
    ["bridge.buff"] = G({ "bridge", "buff" }, {
        "{first} left {them} a blessing for the road on the way out.",
        "Before moving on, {first} spared {them} a blessing.",
        "{first} added a blessing before they parted.",
    }),
    ["bridge.duel"] = G({ "bridge", "duel" }, {
        "Then they crossed blades for sport, and {first} had the better of it.",
        "Before parting they fought a duel for sport, and {who} lost it.",
        "There was a duel between them after, for sport, and {first} won it.",
    }),
    ["bridge.duel.won"] = G({ "bridge", "duel", "won" }, {
        "Then they crossed blades for sport, and {who} had the better of it.",
        "Before parting they fought a duel for sport, and {who} won it.",
        "There was a duel between them after, for sport, and {first} lost it.",
    }),
    ["bridge.save"] = G({ "bridge", "save" }, {
        "Not long after, {first} pulled {them} back from the edge.",
        "{first} was still close by when {who} nearly fell, and pulled {them} back.",
        "Later {first} came to {their} aid, just in time.",
    }),
    ["bridge.res"] = G({ "bridge", "res" }, {
        "It was {first} who stopped and raised {them}.",
        "{first} came back for {them} and raised {them} where {they} lay.",
        "{first} turned up once more, this time to raise {them} from where {they} lay.",
    }),

    -- ---- where it was: led into a card's first sentence when the spot changed
    ["at.sub"] = G({ "at", "sub" }, {
        "At {sub},",
        "Near {sub},",
        "Out by {sub},",
    }),
    -- (the same spot at the end of a one-sentence line, about half the time;
    -- in the same order as at.sub, so a card keeps its pick)
    ["at.sub.end"] = G({ "at", "sub", "end" }, {
        "at {sub}",
        "near {sub}",
        "close by {sub}",
    }),

    -- ---- what was said, as typed (a talk, a short band) -------------------------
    -- (the narrator pass of 18 Dec: plain verbs, never "In {name}'s words")
    ["quote.said"] = G({ "quote", "said" }, {
        "{name} said: \"{words}\"",
        "{name} spoke up: \"{words}\"",
        "{name} said it plainly: \"{words}\"",
    }),
    -- the same voice again, right after its own line
    ["quote.added"] = G({ "quote", "added" }, {
        "{name} added: \"{words}\"",
        "{name} went on: \"{words}\"",
        "Then {name} again: \"{words}\"",
    }),
    ["quote.asked"] = G({ "quote", "asked" }, {
        "{name} asked: \"{words}\"",
        "{name} wanted to know: \"{words}\"",
        "{name} put the question: \"{words}\"",
    }),
    ["quote.answer"] = G({ "quote", "answer" }, {
        "{name} answered: \"{words}\"",
        "{name} said back: \"{words}\"",
        "{name} replied: \"{words}\"",
    }),
    -- a line yelled: louder verbs, the words as typed
    ["quote.yell"] = G({ "quote", "yell" }, {
        "{name} shouted: \"{words}\"",
        "{name} called across the road: \"{words}\"",
        "{name} yelled: \"{words}\"",
    }),
    -- an emote made nearby just before or after a moment ({deed}: the
    -- action as the game or the player gave it, never in quotation marks)
    ["emote.near"] = G({ "emote", "near" }, {
        "Nearby, {deed}",
        "Close by, {deed}",
        "Not far off, {deed}",
    }),

    -- ---- the connected world (the full telling only, never a card) -----------
    -- {first}: the person, said in full just before; {zone}: where that
    -- earlier moment was; {dungeon}: a place they went into together
    ["memory.person.res"] = G({ "memory", "person", "res" }, {
        "It was the same hand that had raised {them} once before, back in {zone}.",
        "{first} had raised {them} once already, in {zone}.",
        "It was not the first time {first} had brought {them} back; the last time was in {zone}.",
    }),
    ["memory.person.save"] = G({ "memory", "person", "save" }, {
        "{first} had pulled {them} back from the edge once before, in {zone}.",
        "It was not the first time {first} had come to {their} aid; the last time was in {zone}.",
        "{first} had done as much for {them} once already, back in {zone}.",
    }),
    ["memory.person.revenge"] = G({ "memory", "person", "revenge" }, {
        "{first} had stood beside {them} against {foe} in {zone}.",
        "Once before, {first} had stood with {them} against {foe}, back in {zone}.",
        "{first} was no stranger: they had faced {foe} together in {zone}.",
    }),
    ["memory.person.road"] = G({ "memory", "person", "road" }, {
        "{first} had crossed {their} road before, back in {zone}.",
        "It was not their first meeting; that had been in {zone}.",
        "{who} had met {first} once already, in {zone}.",
    }),
    ["memory.person.dungeon"] = G({ "memory", "person", "dungeon" }, {
        "{first} and {who} had been through {dungeon} together before this.",
        "It was not the first time: {first} had gone into {dungeon} at {their} side.",
        "{first} was no stranger; they had walked {dungeon} together once.",
    }),
    -- a score settled far from where it began ({zone}: where it began)
    ["memory.grudge.far"] = G({ "memory", "grudge", "far" }, {
        "That score had been carried all the way from {zone}.",
        "It was an old debt, owed since {zone}.",
        "The account had stood open ever since {zone}.",
    }),
    -- back in a place where a score still waits
    ["memory.grudge.open"] = G({ "memory", "grudge", "open" }, {
        "Somewhere out here, {foe} was still owed a visit.",
        "{foe} was still about, and still owed a visit.",
        "An old score with {foe} still waited in {place}.",
    }),
    ["memory.grudge.open.kind"] = G({ "memory", "grudge", "open", "kind" }, {
        "The {foes} of {place} were still owed a visit.",
        "An old score with the {foes} still waited in {place}.",
        "Somewhere out here, the {foes} were still owed a visit.",
    }),
    ["memory.grudge.open.unnamed"] = G({ "memory", "grudge", "open", "unnamed" }, {
        "An old score still waited somewhere in {place}.",
        "Somewhere out here, an old debt was still owed.",
        "Not every score in {place} had been settled yet.",
    }),
    -- the road there: the place walked just before ({prev})
    ["memory.trail"] = G({ "memory", "trail" }, {
        "Before that, the road had run through {prev}.",
        "{prev} lay behind {them} by then.",
        "{who} had come in off the road from {prev}.",
    }),
    -- a tale of its own, when its book is on the shelf ({names}: who went too)
    ["tale.party.falls"] = G({ "tale", "party", "falls" }, {
        "{who} left the road long enough to go into {place} with {names}, and there were falls before they came back out.",
        "{who} went down into {place} beside {names}, and not everyone stayed on their feet.",
        "With {names}, {who} took the way into {place}; it cost them some falls, and that tale is kept between its own covers.",
    }),
    ["tale.party.clean"] = G({ "tale", "party", "clean" }, {
        "{who} stepped into {place} beside {names}, and walked back out without leaving anyone on the floor.",
        "{who} went into {place} with {names}, and all of them came back out on their feet.",
        "With {names}, {who} took the way into {place}, and nobody fell.",
    }),
}

ns.NARRATOR_BANKS.volume = { enUS = enUS }

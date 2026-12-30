## MeebSwap 0.99.25

- **Get gear only uses Wardrobes that are yours right now.** It could try to put gear into a Wardrobe 3 to 8 you don't pay for, 20 seconds a piece, and end with a long red line.
- If the game takes nothing into a bag, Get gear leaves that bag alone for the run. Its gear goes to the next Wardrobe with room, or stays in Inventory and is named.

## MeebSwap 0.99.24

0.99.22 was held back to go out together with MeebUI. Everything in it is here.

The short version:
- **Get gear and Pack clean up after themselves**: slips go back to their bag, job gear moves to a Wardrobe with room, and anything left out is named.
- **Gear swaps are faster**, with nothing to set.
- **Coming from GearSwap is easier**: more files import, their keys come along, and old `/console gs c` macros keep working.
- Off until you turn them on: a low ammo warning, burst gear mid-cast, and the bar as a small tab.

Everything:

- **Walking away from the Porter Moogle no longer gets you stuck.** Leave in the middle of Pack or Get gear and MeebSwap now closes the moogle's menu from where you are, says what's packed and what's left, and puts your slips back. Before, you could walk but do nothing else until LuAshitacast was reloaded. `/meeb pack stop` also lets you out, from anywhere.
- Pack, swap and Get gear put your storage slips back in the bag they came from when they finish, and find them there next time. If that bag is full or out of reach, the slip goes to Case, Satchel or Sack. A slip you keep in Inventory stays there. Stopping early, walking off, zoning or changing jobs puts them back too.
- Get gear: pieces just taken off a slip no longer come back "not moved" and stay in Inventory. Bag moves wait a moment after the Porter Moogle's menu closes, and a move the server didn't make is tried again (up to 3 times, never twice once it lands). Before moving, it says how many pieces go to which Wardrobe.
- Get gear no longer ends with a red "did not fit" line when everything did. It counted a piece that had no room for a moment, while a slip's gear was still coming into Inventory, even though it was moved a few seconds later. When something really has no room, the line names each piece and the bag or slip it is in, says which bags are full and what to do. With a full Inventory, gear goes to your Wardrobes first, so supplies and the rest come in on the same run.
- Pack and Get gear say what they're doing as they go: how many pieces go onto which slips, what stays out and why (its slip isn't with you, it's worn, or its augments can't go on a slip), each slip as it's stored or emptied (a few names, then "+3 more"), and the total at the end.
- **/meeb pack out** lists every piece Pack leaves out and why, with where its slip is (for example in your Storage, out of reach here). The Pack window in the editor shows the same list, and the chat line points to it.
- Get gear says which pieces stay in Inventory and why (no Wardrobe room left, or no set asks for that copy), instead of moving fewer than it took off the slips without a word.
- **This job's gear no longer sits in Inventory with room in a Wardrobe.** Pack now ends by moving it into the room it just made (before, Get gear first and Pack after left it there). A piece you wear from Inventory comes off, moves and goes back on by itself while you stand idle. If you walk off or zone in the middle, the moves finish once you've loaded. Weapons and ammo you hold stay put, for your TP, and Get gear names what stays and why.
- Set editor: its messages show at the top beside the Messages button, not over your gear, and go away sooner (1.5 seconds after you pick a piece).
- Set editor: drag the line between the set list and the gear grid to make the list wider (up to 600 pixels) or narrower. The grid keeps its four cards, so the room comes from the right side. It's kept for next time, and a double-click on the line goes back to the usual width. A Weapon_ set no longer shows its /wm command twice on its row.
- Set list rows no longer get cut off. A row that doesn't fit puts its notes (/wm, "no dual wield", the counts) on a second line under the name, and a very long set name wraps. Clicking or dragging works on the whole row.
- Supplies past their Packer count: Get gear now puts the extras away by itself into your put-away bags, whole stacks only and never below the count (12 + 10 with a count of 15: nothing moves). Only items with a number in a Packer list, never "all" or gear. The chat says what went where, and the setting "Get gear: put extra supplies away" turns it off. The Bags page says, for example, "Grape Daifuku: keeps 12, puts away 10", and its buttons do the same. Stacks another addon merges in the meantime no longer show up as "no longer in Inventory".
- **Check my file** counts only what won't work as written: an empty Idle, Tp or Ws set, a typo in a set's name, or gear you don't own. With none of those the button has no number. Sets nothing puts on, gear Get gear moves for you and new gear sit under a closed "Nice to have" heading.
- Settings > Items & Packer > **Pack: never store** finds gear names as you type, from the game's own list: type part of a name (volte har) and click the match to add it. Capacity capes and the element gear's "never swapped out" list do the same. Matches under a box at the window's bottom scroll into view.
- App > Hotbars: picking another palette works again when a subjob is in the Job box (BRD/DNC). It stayed on the same one, so Delete could remove the wrong palette.
- App > Hotbars: New, Copy, Rename and Delete sit beside the palette list. Delete names the palette and how many slots it holds, and a deleted one can be put back later (**Deleted**), here or in game. Each bar says, with your own actions, what goes away and what stays when you change subjob, and right-click > **Show only on** puts an action on one subjob only.
- Gear swaps do less work and make far less throwaway memory: MeebSwap keeps each item name after reading it once, instead of having LuAshitacast convert it again at every check. The gear you wear doesn't change, and there's nothing to set.
- MeebSwap bar: a pill at its default or off has a thin, dim, solid outline instead of dashes, so the bar takes less work to draw every frame. It keeps its ring and dim text; what's on still has its colour, tint and dot.
- BST: Acid Mist, Acid Spray and Drainkiss wear Ready_Magic, and Predatory Glare wears Ready_Magic with Ready_Debuff over it. They wore Ready_Physical before.
- SMN example job file: more blood pacts wear their own kind of set instead of the physical one. Magical: Judgment Bolt (its name was misspelled), Impact, Sonic Buffet, Tornado II, Clarsach Call, Zantetsuken. Enfeebling: Lunar Cry, Lunatic Voice, Bitter Elegy. Skill: Chinook, Katabatic Blades. New SMN files get this; one you already have isn't changed.
- From GearSwap: gear with a path augment (`'Path: A'`) now comes over so it really equips. Before, `/meeb import` wrote the path as an augment text LuAshitacast never matches, so those pieces stayed off. If a job file you imported earlier has `Augment = { 'Path: A' }` in it, change it to `AugPath = 'A'` or import again.
- From GearSwap: files that keep their gear in a separate gear library or globals file import with all their gear, and sets for a buff, an aftermath level or a mode land where MeebSwap wears them. The top of the draft says what was left out.
- From GearSwap: simple files that need no other files (`sets.TP`, `sets.WS`, `sets.JA`, `sets.aftercast`...) land under names MeebSwap wears.
- From GearSwap: PLD, SCH and WHM get their weapon sets as `/wm` modes like the other jobs. GEO's Indi set, SMN's avatar idle, PUP's pet idles, COR's Quick Draw and Summoning Magic sets are worn too, and a weapon skill set named with a typo gets the game's spelling.
- **Old GearSwap macros keep working.** A macro in your game like `/console gs c cycle OffenseMode` or `/con gs c set DefenseMode Physical` now does the same thing in MeebSwap (`/mset`, `/def dt`...): modes, defense, kiting, Treasure Hunter, weapon lock, `gs disable` / `enable`, SCH's `scholar` commands, `use <item>`. One with nothing like it here says so once.
- **A GearSwap file's own keys come along** with the import, on that job only (Ctrl+` for Hasso, for example). Keys with nothing like them here are listed at the top of the draft.
- **Import every job** (+ New job file > Find my GearSwap files): one click makes a job file from each GearSwap file of yours, only for jobs that have none yet (a `Name_WAR.lua` in the luashitacast folder counts as one). Files you have are never touched, and each new one shows what to look at the first time you open it.
- **Find my GearSwap files** also looks in GearSwap's `common` folder and in `%APPDATA%\Windower\GearSwap`.
- **Gear swaps are faster.** MeebSwap remembers which bag slot each piece is in instead of looking through every bag on every swap. If a piece moved, it looks again in that same swap. A set with a piece you don't carry no longer sets off a look through every bag on each swap. The gear you wear doesn't change. Settings > All (advanced) > **Faster swaps** turns it off.
- Less work around your swaps too: when something in your bags changes, only that one spot is read again, so the first swap after a drop, a trade or a move is as quick as the others. The check MeebSwap makes between your actions takes about a third less time. The gear you wear doesn't change.
- Even less work in the background. The MeebSwap bar is drawn again from memory while nothing on it changes, in a crowd each battle packet is read in about half the time, and the check between your actions got lighter again. The bar looks and clicks the same, and the gear you wear doesn't change.
- New setting: **Fewer checks between actions** (Settings > All (advanced)), on unless you turned it off. While nothing about you changed, MeebSwap checks your gear once a second instead of about every 0.4 seconds. Casts, weapon skills, abilities and shots work as before, and rules that go by the time, the weather or your target keep every check.
- The gear grid asks the game about half as much each frame, and with the companion app open MeebSwap looks only at the bags that changed, two at a time, so its short peaks get smaller. The grid looks and clicks the same.
- **/meeb perf** also says which version runs, whether the app is open, how often the bar was drawn as it was last drawn, and, with Fewer checks on, how many checks were left out and why the others ran.
- New setting, off at first: **Bar as a tab** (right-click any pill on the bar > **shrink the bar to a small tab**, or Settings > Bar & HUD, or **/meeb bar tab**; the same menu puts the whole bar back). The bar shrinks to your Atk and Def and what is set or changed since it loaded, the weapon too; hover it and the whole bar opens, with your other boxes under it when **/meeb hud** is on.
- No Moonshade Earring on you: a weapon skill now wears its set's own earring there. Before, that ear kept your TP earring when your TP was under the Moonshade setting.
- **High-HP pieces go on first by themselves**, so your max HP doesn't dip in the middle of a swap. HP comes from the game's item text and your copy's augments. A Priority you wrote in a job file still wins, and Main, Sub, Range and Ammo keep their order. Settings > All (advanced) > **High-HP pieces first** turns it off.
- **Burst gear mid-cast** (off at first: turn it on in Settings > Casting > **Burst gear mid-cast**). A skillchain that lands after you press the spell, or while you're casting it, puts your burst gear on for that cast, when the spell's element fits it. Your locks and /dt work as they do at the start of a cast.
- Burst gear stays on after a weapon skill with no skillchain property (Sanguine Blade, Mystic Boon, Spirit Taker, Spirits Within, Myrkr...), a Jump, a Bash or Steal on the mob. These don't end the magic burst window, and MeebSwap took them as if they did.
- An error that closes the set editor (in game or in the app), stops Hotbars or stops the MeebSuite app itself is saved, and the app offers to send it, after a restart too. A crash report holds every new crash file and the app's details.
- Monstrosity: no more red "No ???.lua" message when you become a monster.
- MeebUI's Inventory and Equipment windows show what a path augment gives, not only its path and rank: a Murky Ring at rank 25 adds "Accuracy+15 Rng. Acc.+15 Mag. Acc.+15" and "Evasion+10 Mag. Evasion+10". The gear totals in the Equipment window count those stats too, as the set editor does. A path MeebSwap doesn't know yet still shows its path and rank.
- App: every character's whole name stays readable on the top row, however many there are. When they don't fit beside the page buttons, Home gets shorter first, then the rest go on a line below. The open file's name no longer shows as a cut "D..." next to them.
- App: a character logged out for a minute no longer keeps a button on the top row while another game is connected (a mule you logged into for a trade). It stays under **Characters** with its saved data, and its button is back when it logs in. The one whose file is open always keeps its button.
- Set editor, Rules page: two rules for the same moment say how they stack ("put on Midshot_Acc, under Barrage", then "put on Barrage, over Midshot_Acc"). A rule whose set has no gear in it is marked **empty set**, and a shot rule that goes by /mset is marked **melee mode**, with what that means on hover.
- RNG example job file: Barrage is one rule and one set (accuracy gear with the Orion Bracers in it) instead of two rules, and it wins over DoubleShot when both are up. New RNG files get this; one you already have isn't changed.
- Rules page > Convert: a shot check for accuracy becomes a /rset rule on a job file that has /rset modes. It became a /mset rule before, so /mset acc changed your shots too.
- /rset (accuracy mode and any other ranged mode) leaves the gear of your Barrage, Double Shot, Triple Shot and Overkill rules on. `/rset acc` put Midshot_Acc over it before, so Orion Bracers came off under Barrage. Midshot_Acc still fills the other slots. If you want other pieces there in accuracy mode, make `Barrage_Acc` or `TripleShot_Acc`. Without /rset modes, or with a rule on Always wins, nothing changes.
- Midshot_TrueShot leaves those pieces on too: in True Shot range it took Orion Bracers off under Barrage. Make `Barrage_TrueShot` to change them there.
- **Low ammo warning** (off by default): Settings > Weapon skills > Low ammo warning. At 20 left (you can change it) the chat says so once, and the count in the gear grid turns red. Hauksbok, Animikii and Bayeux ammo is left out; add your own under Low ammo: never for.
- Set editor > Create sets from this: a set that only an **Always wins** rule wears on your shots (TripleShot, for example) is no longer offered /rset, True Shot and /shotset versions, since that rule goes on last and hides them. A line there says so, and how to set the rule to Normal to use them.

## MeebSwap 0.99.21

The last big step before 1.0. The big changes are a set editor that shows you what to do next, job files made or imported with a few clicks, and a BST that brings its own jugs.

**New players**
- The MeebSwap bar is on by default, with an **Edit** button that opens the set editor. If you had turned the bar off, it stays off. Right-click Edit to take it off the bar.
- On a new job file the editor opens by itself once, gives a three-step tour, and a **Next:** line says the one thing to do now while a soft frame shows where to click. Hide tips turns it off; Editor > Show tips again brings it back.
- **+ New job file** asks which job, then starts from MeebSwap's example, the gear you carry, a friend's MeebSwap file (only its sets are taken) or a GearSwap file. **Find my GearSwap files** lists the ones on your PC. Everything opens as a draft: nothing changes until you Save.
- On BST, PUP, COR, RNG, BRD, THF and SMN a short card says once what MeebSwap already does by itself.

**Set editor**
- **Check my file** shows how many problems it found on its button. Gear that Get gear moves for you (on a slip, in your Satchel or Safe) is listed apart and doesn't count.
- **Check my file** lists what needs a look, in plain words: empty main sets, gear you don't own or can't reach, names that look like typos, sets nothing puts on, new gear no set has yet. Each line takes you there.
- Undo and Redo for every change (Ctrl+Z / Ctrl+Y), and **Undo last save** for 10 minutes after a Save. 10 backups are kept per job file (a number you set stays).
- Unsaved edits survive a job change, `/lac reload` or a crash: the editor puts them back.
- Save says "Heads up" before it leaves Idle or Tp_Default empty or takes one piece out of 5 or more sets.
- **On now** shows the sets your last action put on. The main sets say when they're worn (standing, fighting, fast cast...), and the sets a mode changes are marked while that mode is on.
- A set's More menu: **Wear it now (15 seconds)**, **Copy set as text** to send a friend, and **Paste gear from text** (MeebSwap, LuAshitacast or GearSwap).
- Gear you got this session shows NEW. The search box also finds settings and commands.
- Ranged sets and pet sets have headings of their own (Ranged, Pet). Your own heading order is kept.
- + New set warns about a name MeebSwap never wears and offers the near miss.
- Get gear and bag moves never call the Bellhop plugin any more (its "no space" lines read as MeebSwap's): MeebSwap moves every piece itself. With no Wardrobe room, a piece stays in or comes to Inventory.
- Get gear and Pack ask you to save first, and Pack shows what goes on which slip before anything moves.
- Messages show in the middle of the editor, and the Messages button lists the last 20.

**Rules**
- **Or start from:** buttons (HP low, A buff is up, Asleep, In a zone, One spell, Pet HP low) open the builder filled in. Buffs, spells and abilities are picked from lists, and one the game doesn't know is pointed out.

**Jobs**
- BST: Call Beast and Bestial Loyalty put a jug in Ammo by themselves: your set's, else the one picked with `/jug`, else the first you carry. Reward uses your best pet food. Anything over your level is skipped. With none you can use, the ability is stopped and chat says why. `gcinclude.PetItemAuto = false` turns this off.
- BLU: Orcish Counterstance counts as a buff spell (it was listed by a name the game doesn't use).
- BST: Ready moves by kind: `Ready_Physical`, `Ready_Magic`, `Ready_Debuff`, `Ready_MultiHit` and `Ready_PhysicalDebuff`.
- PUP: `/pupmode auto` follows your automaton's head and frame. Off by default.
- BST and PUP examples have `Tp_Pet`, for when you and your pet both fight.
- BRD example: Pining Nocturne and Maiden's Virelai wear Wind, like the other enemy songs. Your own BRD file is not changed.

**App**
- The open set editor picks up bags that arrive late and gear you get while it is open. **Rescan bags** on Home reads them again by hand.
- The editor stays open while a weapon mode is on, when you hold Ctrl, and when you pick a job under New job file.

**Also better**
- `/meeb import` reads more GearSwap files correctly: Mirdain's BST and DRG pet sets, Selindrile's and Mote's BRD song sets, and misspelled spell, ability and weapon skill names. What it changed or left out is listed at the top of the draft.
- Bar menus (right-click a pill) are roomier, name their commands for macros and say what each button does.
- MeebSwap settings has one Save + reload button for whatever is waiting. Lists add a found item with one click.
- Plainer words across the editor, the rules and chat lines.

## MeebSwap 0.99.18

**New**
- `/shotset` (bar pill `shot`): a Double/Triple Shot mode apart from `/rset`. Make `Buffs_MultiShot_TP['Double Shot']` and `Buffs_MultiShot_Dmg['Double Shot']` (also `Triple Shot`, `Overkill`) and `/shotset tp|dmg|default` picks which one goes on over your `Buffs_Midshot` sets; `Default` keeps `Buffs_Midshot` alone. On the bar for RNG and COR (hide it with the bar's hide list); other jobs only with such a set or `gcinclude.ShotModes`. Create sets from this on `Midshot` offers them. A set your rule wears on a shot (`TripleShot` on Triple Shot) takes `TripleShot_TP` / `TripleShot_Dmg` the same way (Create sets from this on it offers them, with its `/rset` and True Shot versions).

**Changed**
- Set editor: Create sets from this on a /rset mode's shot set (`Midshot_TP`, `Midshot_TP_TrueShot`) offers that mode's buff sets (`Buffs_Midshot_TP['Aftermath: Lv.3']`...).

## MeebSwap 0.99.17

**Fixed**
- Get gear / Pack: no gear is put on while it runs, so pieces that come off a slip into Inventory reach your Wardrobes instead of being worn by your idle or town set (and left in Inventory).

## MeebSwap 0.99.16

**New**
- Buff sets for shots by weapon, /rset mode and True Shot: `Buffs_Midshot_Gandiva_PDL['Aftermath: Lv.3&Double Shot']`, `Buffs_Midshot_Gandiva_PDL_TrueShot[...]` and every step between, each over the one before (made with + New set).

## MeebSwap 0.99.15

**Fixed**
- Set editor: a buff set typed in + New set (Buffs_Midshot['Aftermath: Lv.3&Double Shot']) is made inside its holder, each buff checked; a buff set's page has + Buff to make the same set with another buff; its line wraps instead of being cut off.

## MeebSwap 0.99.14

**New**
- Set editor: right-click a set for New set (in its heading), Use worn, Copy from... and Create sets from this....
- Buff sets are picked from the game's buff list (+ Buff, with a filter; & another buff for a set worn while all are up) instead of typed, so a misspelt buff name can't be made.

## MeebSwap 0.99.13

**New**
- COR: Quick Draw mode (`/qdset damage|tp`, bar pill `qd`). On TP, every Quick Draw but Light Shot and Dark Shot wears your `Quick Draw_TP` set over the Quick Draw gear; Light and Dark Shot keep your accuracy gear. Quick Draw no longer follows `/mset`: `/mset Acc` stops putting `Quick Draw_Acc` on every shot, so that set is only your Light and Dark Shot set. Only COR has it. Make `Quick Draw_TP` in the set editor to use it.
- Buff sets for shots: `Buffs_Preshot` and `Buffs_Midshot` (like `Buffs_Midshot['Aftermath: Lv.3']` or `['Aftermath: Lv.3&Flurry']`) go on over the shot's gear while the buff is up, and `Buffs_Midshot_TrueShot` in True Shot range. Create sets from a shot set offers them.
- App Home: a meebhide column per character (on / off), with the steps to turn it on on hover.
- Worn stats: answers MeebUI's ask for a piece's augments (meeb Equipment's item box).

**Changed**
- Protected ammo is a setting now: Settings > Weapon skills > Protected ammo (Hauksbok by default; add or remove names). The ammo put on when a shot is stopped stays per job: Settings > Job > Ammo when a shot is stopped.
- Magic mode (`/magset`, the `mag` pill) only on WHM, BLM, RDM, BRD, SMN, BLU, SCH and GEO by default. Any other job gets it once you add a mode in Settings > Job > Your modes; No /magset on this job (same place) takes it off a casting job.
- Set editor: hovering a set whose name is cut at the list's edge shows the whole name.

**Fixed**
- Get gear: a Wardrobe (3-8) the game reports a size for is used even when LuAshitacast's account check says no, so gear no longer stays in Inventory with room in that Wardrobe. Each run says its gear bags' free slots.

## MeebSwap 0.99.12

**New**
- Gear grid: Copy to every character (its right-click menu, its settings page, or `/meeb grid copy`) sends its spot, scale, opacity, background and lock to your other characters, so you set it up once. Characters already logged in with the grid shown take it within a few seconds, with no reload.

**Fixed**
- Get gear by a Porter Moogle: with Inventory nearly full it kept moving this job's gear into the Wardrobes and taking more off your slips only three times, then stopped with "Inventory is full". Now it goes on as long as each round makes room, and stops only when nothing more fits.

## MeebSwap 0.99.11

**Fixed**
- The "won't go on" ammo stop from 0.99.10 is gone: it could stop set ammo like BLU's pebble by mistake. Ammo that doesn't fit your ranged weapon is still never sent.

## MeebSwap 0.99.10

Auto True Shot now knows your bow, crossbow or gun by itself, and you can make True Shot sets for Double Shot and other shot buffs.

**New**
- Auto True Shot reads the weapon kind from the item (longbow, shortbow, crossbow, gun, cannon; list from LandSandBoat), so most players need no TrueShotWeapons list. A TrueShotWeapons entry still wins. `/trueshot` shows the item and where its kind came from.
- True Shot combo sets: in True Shot range, after `Midshot_TrueShot`, each set the shot wore gets its `<set>_TrueShot`, like `DoubleShot_TrueShot`, so you pick which pieces win when both apply.
- Ammo that fits your ranged weapon: RangeAmmo now takes a kind (Bow, Crossbow, Gun, Cannon) as well as a weapon name, and a TP and a WS ammo, like `Gun = { TP = 'Chrono Bullet', WS = 'Living Bullet' }`. A set's own ammo stays when it fits (a magical WS set's bullet); ammo that doesn't fit the weapon you have on becomes your pick, or isn't sent at all.
- Sets your job rules put on (like a Double Shot rule's set) now also get their /rset versions, like `DoubleShot_Acc`.
- Shot sets by gun: with no `Midshot_<mode>` for your /wm mode, `Midshot_<gun>` goes on by the gun in your Range slot (`Midshot_Anarchy` for Anarchy +2, `Midshot_DeathPenalty` for Death Penalty), so two weapon modes on one gun share its shot sets. Case, spaces, `_` and +N don't matter. The same for Preshot.
- Buff sets for one weapon skill: `['Buffs_Ws_Last Stand'] = { ['Aftermath: Lv.3'] = {...}, ['Aftermath: Lv.3&Haste'] = {...} }` goes on for that weapon skill only, over `Buffs_Ws`. `&` means all of those buffs are up.
- Set editor: More > Create sets from this... lists every layered set a set can have (weapon mode, gun, /mset, /wsset, /rset, /magset, buffs, /idleset), named for you: tick, Make. Or type an ending, checked as you type.
- Set naming guide: `docs/set-naming.md`, every ending and when it's worn.
- Set editor Issues: a set name with a near-miss word (`Midshot_Armagedon`) asks "did you mean", and two sets for the same gun say which one is worn.

**Fixed**
- Updates use the new GitHub names (meebSwap, MeebUI, meebSuite) first; the old names still work.
- Set editor: a weapon-mode version's "Used for" line says it goes on while /wm is that mode's name, not whenever you hold that weapon.
- Ammo the game won't put on (like bullets with a crossbow from Ammo mode) is no longer re-sent every moment, which made your character blink. MeebSwap stops after a few seconds, says so once, and tries again when you change the ranged weapon.

## MeebSwap 0.99.9

The app is MeebSuite.exe now, and only one copy opens at a time.

**New**
- The app is MeebSuite.exe, with Meeble as its icon. Old GoomSuite.exe shortcuts still open it.
- One app at a time: a second start says MeebSuite is already open.
- MeebUI's App button starts the app, and its Equipment window shows your worn gear's totals and augments.
- Gear grid: kept on screen and sized by screen height (1440p and 4K), with a reset.
- App Home: Characters and Updates in one card, and Reload all beside Characters.

## MeebSwap 0.99.8

GoomSwap is MeebSwap now, with `/meeb` commands, ranged and magic modes, and a new app Home. Your GoomSwap data comes over by itself.

**New**
- New name: MeebSwap, in the MeebSuite app. Commands are `/meeb <word>` or `/mb <word>` (`/meeb edit` was `/gcedit`); `/gce` is now `/mbu`. A key still bound to an old `/gc...` command keeps working. GoomSwap's data carries over on load.
- Ranged modes (`/rset`, bar pill "ra"): a job file with `gcinclude.RangedModes = { 'Acc', ... }` wears `Preshot_<mode>` / `Midshot_<mode>` on shots.
- Magic modes (`/magset`, bar pill "mag", Shift+F11) on every job, replacing nuke modes. Built in: Default, Macc and OccultAcumen; `gcinclude.MagicModes = { ... }` sets your own. Each wears `Midcast_<mode>` and `<set>_<mode>` (like `Nuke_Macc`) on every spell's midcast, and rules can check it. Fast cast is left alone.
- `/nukeset`, `gcinclude.NukeModes` and rules that check nukeset still work: they are read as `/magset` (Power is Default).
- Auto True Shot (`/trueshot`, on by default): wears `Midshot_TrueShot` when you shoot from the weapon's sweet spot. It does nothing without that set.
- App Home: cards for Characters, Updates and Open. Updates shows each part (MeebSwap, MeebUI, LuAshitacast, DecentWarp) with its own Update, plus Update all and Reload all.
- Gear grid settings have their own page (`/meeb grid settings`, or right-click the grid > All grid settings).
- Set up: Loaded at start reads `/exec` scripts and load lines with arguments, and names the lines it misses.

**Fixed**
- Right-clicking the gear grid no longer turns it off with an error.
- After zoning, MeebSwap waits until your bags are loaded, so a carried weapon no longer reads as missing.

## MeebSwap next

**New**
- App: the open set editor picks up bags that arrive late (opened just after a login) and gear you get while it is open, by itself, unsaved edits kept. (untested in game)
- App Home: Rescan bags, under the characters. Every connected game sends its bags again and the open set editor reads them, unsaved edits kept: for items missing when the app was opened just after a login. (untested in game)
- Bar pill menus look: more room around and between rows, a thin border, the title bright with a line under it, the round buttons shown in a legend with words (loads on it, the key skips it), and hide this pill / reset all on one row. (untested)
- Bar pill menus (right-click): the title shows its command (Tank mode /tankset); hovering a value shows the command that picks it (/tankset 2), for macros; a line says what the two round buttons are; plainer words (Changes here are for, hide this pill, reset all to how they loaded, Hotkey). (untested)
- Set editor: New job file asks which job first. In the companion app, From my gear's draft opens (it stayed on the waiting screen). (untested)
- Settings, Packer and Get gear lists: one click on a found item adds it (with a stack; change the count in its row). Was a pick, then + Add. (untested)
- Item tooltips no longer name a color for augments ("In blue"): a theme can change it. (untested)
- Companion app: the set editor no longer closes when a /wm weapon mode is on (mode pills called a function the app doesn't have). (untested)
- Bar: right-click Edit to take it off the bar (saved as `edit` in Hidden on the bar, Settings > Bar & HUD, which brings it back); /meeb edit still opens the editor. (untested)
- Set editor: "Check my file" shows how many things it found, in yellow ("Check my file (3)"), counted again on each edit and every few seconds; new gear doesn't count. Each typo it lists has "Rename to <the name it likely meant>", which opens the rename box filled in. (untested)
- Set editor: while /wm, /mset, /idleset, /rset, /magset, /shotset or /qdset has a mode on, the sets made for that mode (Tp_Acc, Idle_Chango, Nuke_Macc...) show a green "/mset Acc"-style pill in the list, so you can see what the mode changes. (untested)
- Set editor: the set search box finds more than sets. Under it, "Also:" offers Settings with "<what you typed>" (opens MeebSwap settings searched for it) and up to 4 matching commands from /meeb help (hover for the line, click for it in chat). (untested)
- Set editor, New job file: "From a friend's MeebSwap file" (its whole path) takes only that file's sets, checked to be plain gear (anything that runs code is refused), puts them in MeebSwap's own example code for the job picked, and opens it as a draft; their rules and code are not copied, and nothing changes until Save. (untested)
- Set editor: the first time it shows BST, PUP, COR, RNG, BRD, THF or SMN for a character, a short card says what MeebSwap does by itself on that job (jugs and pet food, /pupmode auto, Quick Draw, True Shot, songs, TH, Blood Pacts), until Got it. (untested)
- Set editor: gear you got since the editor first opened this game session shows "NEW" in the gear list, and Check my file lists new pieces that no set has yet. (untested)
- Set editor, Save review: "Heads up" lines in plain words when this save leaves Idle or Tp_Default empty or deletes one, or takes one piece out of 5 or more sets. Saving still works; it only says so first. (untested)
- Set editor, a set's More menu: "Wear it now (15 seconds)" puts the set on and holds it for 15 seconds, so you can look at it in the game's equipment and status screens, then gear swaps as before. Unsaved pieces go on by name. Locked slots are left alone. (untested)
- Set editor: "Undo last save" for 10 minutes after a Save (while nothing new is unsaved): after a Yes, it puts the job file back as it was before that save, from the backup the save made, and reloads it. The file as it was is kept as a backup too. (untested)
- Set editor: a quick tour, three steps on the Next: line, each pulsing its pane (your sets on the left, the slots in the middle, the gear on the right and Save + reload), with Next and Skip tour. It runs once per character on a new job file (when Getting started shows); the Editor menu's "Quick tour" runs it again any time. (untested)
- Set editor, an imported draft (/meeb import, Find my GearSwap files): "From your import:" at the top lists what the import renamed, merged or left out, how many sets your file didn't have, and a button to each set it names, until "Done, hide this". (untested)
- Set editor, a set's More menu: "Copy set as text" puts its gear on the clipboard (as a job file has it) to send a friend; "Paste gear from text..." opens a box to paste a set into the open set, MeebSwap / LuAshitacast or GearSwap text (`sets.engaged = { head=... }` works too). Unsaved until Save; gear you don't own shows in To fill. (untested)
- Set editor: an "On now" line under Next: shows the sets your last action put on, in order (Engaged: Tp_Default, Tp_Acc...; a weapon skill: its sets), with how long ago; click one to open it. Hidden with the tips. (untested)
- Set editor: "Check my file" beside the set list's filters lists what needs a look, in plain words and grouped: an empty Idle / Tp_Default / Ws_Default, gear you don't own, gear in a bag sets can't use (safe, storage, satchel...), set names that read like typos, sets nothing puts on. Each line has Go there (the set, and the slot when it's one piece). (untested)
- Set editor, set list: the main sets say when they're on in a word beside their name (Idle standing, Tp_Default fighting, Ws_Default weapon skills, Precast fast cast, Midcast casting, Dt with /dt, Movement running, PetAction pet moves, Idle_Pet, Preshot snapshot, Midshot ranged shots), and each Weapon_ set its /wm command (Weapon_Naegling: /wm naegling); an open weapon set's Next: line says what it does. (untested)
- Set editor: a "Next:" line under the top bar says the one thing to do now (open a set, fill an empty set, pick the piece for the slot you clicked, the To fill tab, Save + reload when edits wait, the Rules page's steps), and a soft pulsing frame shows where to click: the set list, the slots, the right pane, the To fill tab or the Save button. The layout is the same. "Hide tips" turns it off for the character; the Editor menu's "Show tips again" brings it back. While Getting started is shown it has the steps, and Next waits. (untested)
- PUP: `gcinclude.PupAutoMode = true` (or MeebSwap settings, This job: "Pup mode follows the automaton") sets /pupmode from your automaton's head and frame when they change: Valoredge Frame Melee (with a Soulsoother Head Tank), Sharpshot Frame Ranger, a Sharpshot / Stormwaker / Spiritreaver Head Mage, Harlequin Frame Melee with its own head, else Tank. Read from the game's job data packet (0x0044). Off by default until tested; `/pupmode auto` turns it on or off for the session and says what it reads now. (untested)
- Rules: "Or start from:" buttons beside + New rule (HP low, A buff is up, Asleep, In a zone, One spell, Pet HP low) open the rule builder filled in: change the value, pick the set, Save rule. (untested)
- Set editor, + New job file: "Find my GearSwap files" lists the GearSwap files that make sets (Selindrile's `Name_BST_Gear.lua`, Mote's, your own) in your character's folder, luashitacast\, luashitacast\gearswap\ and Windower's `addons\GearSwap\data` (and its folder for your character) at the usual install places, each with an Import button, plus a box for a file's whole path. Import is `/meeb import` without typing: a `<JOB>.proposed.lua` draft to check, nothing changed until Save. (untested)
- Set editor: its messages show in the middle of the screen for a few seconds (longer ones stay longer), and a Messages button on the top bar lists the last 20 (dev 12-22: they were small, at the top right). (untested)
- Set editor: one Undo / Redo for every change, with Ctrl+Z and Ctrl+Y: slot edits, Copy from, Use worn, Revert set, new / deleted / renamed sets, rules and settings staged for this job (100 steps; a Save or reload starts it over). Undo slot stays for one slot. (untested)
- The MeebSwap bar is on by default, with an **Edit** button that opens the set editor in one click. Anyone who turned the bar off (`/meeb bar`, or `DisplayBar = false` in char.lua) keeps it off. On the example file (a new player), the set editor opens by itself once per character. (untested)
- BST: Call Beast and Bestial Loyalty put a jug in Ammo by themselves (your set's jug when you carry it, else the one `/jug` picked, else the first carried), and Reward puts in your best carried pet food. With none carried the ability is stopped with "no jug in your bags" instead of failing. `/jug` cycles carried jugs, `/jug furious` picks one. Reward, Ready, Repair and Maintenance with no pet out are stopped with a line saying so. A jug of your own not on MeebSwap's list: `gcinclude.Jugs = { 'My Broth' }`; turn it all off with `gcinclude.PetItemAuto = false`. (untested)

- BST: Ready moves by kind. Make `Ready_Physical`, `Ready_Magic`, `Ready_Debuff` (over Ready_Magic), `Ready_MultiHit` or `Ready_PhysicalDebuff` and MeebSwap knows each move's kind: they go on over `PetAction`, and a set named after the move goes over them. The BST example has them empty; the set editor says when each goes on. New BST, PUP and DRG files call `gcinclude.WearPetAction` (PetAction, kind, move: each over the last, where a move's own set used to replace PetAction). Your own job file is not changed. `/meeb import` of a Selindrile BST file puts its MagicReady / DebuffReady / MultiHitReady / PhysicalDebuffReady there, and notes that its JugMode / RewardMode sets are no longer needed. (untested)

- BST and PUP examples: `Tp_Pet`, worn over your Tp set while you and your pet both fight (empty: nothing changes). New files only. (untested)

**Fixed**
- Set editor: Preshot, Midshot, DoubleShot, TripleShot and their versions have their own Ranged heading, after Melee. They were under Casting or Other. "Wear this when..." on one starts from a shot, not a spell. (untested)
- App: the set editor no longer closes with an error when you hold Ctrl (Ctrl+Z / Ctrl+Y undo and redo there now) or pick a job under New job file, and Copy set as text copies. (Ctrl tested in the app)
- Set editor: one note at a time over the sets, the most pressing first (a problem, the tour, an import's checklist, Getting started, the job card, then Next: or On now); the next comes up when you finish or hide the one before. They used to stack, up to eight. "Undo last save" is beside "saved" at the top, and a draft says "draft" there. (untested in game)
- Set editor: the job card (what MeebSwap does by itself on BST, PUP, COR, RNG, BRD, THF, SMN) never showed; now it does, once per job. (untested in game)
- Set editor: its messages show over the editor's own window, not the middle of the game screen, and Confirm save + reload blinks as Save + reload does. (untested in game)
- `/meeb` with a word it doesn't know says where MeebUI's commands are too (`/mui help`).
- Chat lines in plain words with what to do: no ranged modes / no weapon modes say where in the editor to add them, a skipped or misplaced rule points to the Rules page and the fix, and a part that failed to load says to copy MeebSwap's common folder again. (untested)
- `/meeb import`: a set named after a spell, ability or weapon skill with a typo or other spelling (`Eviceration`, `Ragin Axe`, `HealingBreath`, `Chant Du Cygne`) gets the game's name (`Evisceration`, `Raging Axe`, `Healing Breath`...), so it is worn; only when one game name is that close, never a name MeebSwap itself uses. Listed in the draft's notes. (untested)
- Set editor, Getting started on the example file: "Coming from GearSwap? Import my GearSwap file" under its first step. (untested)
- `/meeb import` of Mirdain's files (checked on all 22 of its sample jobs): BST's `Pet_Midcast.TP` / `.MAB` / `.MACC` / `.Multi` become `Ready_Physical` / `Ready_Magic` / `Ready_Debuff` / `Ready_MultiHit` (they were sets named TP, MAB, MACC and Multi that nothing wears); its base tables that are only copied into other sets (`WS.MAB`, `Midcast.MAB`, `QuickDraw.ACC` / `.DMG` / `.STP`, DRG's `Pet_Midcast.Breath`) and the example `Pet_Midcast['TP Drainkiss']` are left out with a note instead of landing as dead sets. Selindrile's and the maintained fork's files import as before. (untested in game)
- Set editor, Create sets from this on pet sets: on BST's `PetAction`, the five Ready kinds (`Ready_Physical`, `Ready_Magic`...); on PUP's `Idle_Pet`, `Pet_Only_Tp` and `Pet_WS`, their /pupmode versions (`Idle_Pet_Tank`, `Pet_Melee`, `Pet_WS_Ranger`...); and on `PetAction` or a `Ready_` kind, a set for each move your pet used this session (of that kind), one tick each instead of typing move names. (untested)
- Set editor, Create sets from this on a weapon mode's shot set (`Midshot_Gandiva`, `Midshot_Gandiva_PDL`, `Midshot_Gandiva_TrueShot`, Preshot too) offers that weapon's buff sets (`Buffs_Midshot_Gandiva['Aftermath: Lv.3']`...), which were only reachable by typing the whole name. (untested)
- Set editor, new weapon mode (/wm): the name starts filled in from your main hand (Naegling; Mpu Gandring -> Mpu) when that name is free. New melee mode (/mset): the usual names (Acc, MidAcc, HighAcc, Hybrid, DT, SubtleBlow, Refresh) are one click each, minus the ones you have. (untested)
- MeebSwap settings: one way to put changes to use. Whatever waits, a change for this job (written by Save) or a setting saved for all jobs or everyone (used after a reload), one "Save + reload" button at the top of the window does it, and says what waits. Messages name the setting the way the window does ("Gear on job change", not `AutoSwapOnJob`). (untested)
- Set editor: Pack first shows what it would store on which storage slip, with Pack these / Cancel; nothing moves on one click. (untested)
- Set editor, New job file: "From my gear" for a job you're not on is greyed and says "change to BST first" (it reads the gear you carry for that job), instead of a chat line after the click. (untested)
- Rules: Buff up / Buffs all up / Buff not up get a "+ Buff" pick list from the game's buffs, Action name a "+ Pick" list of the spells and abilities you know; a typed buff, action or item (One item) the game doesn't know is said under the box ("this never matches"). (untested)
- Set editor: when Save finds the job file changed on disk, "Save mine anyway" keeps the other version as a backup and saves your edits (before, the only choice dropped them). (untested)
- Set editor: 10 backups kept per job file by default (was 3); a number you set in EditorBackupKeep is kept. (untested)
- Set editor: Getting started's Hide (and finishing it) is remembered after a game restart, per character and file, and Getting started also shows on a job file whose sets are all empty (New job file, Empty sets). (untested)
- Set editor, plain words: "Keep only my gear (/meeb build)" -> "Keep only gear I own", "Set displaced rule" -> "Leave empty (2-handed weapon)", "Drop commented line" -> "Clear this slot", "Rename on Save" -> "Rename", "/meeb build notes" -> "build notes", "Weapon cycle removals" -> "Weapon modes removed"; Rules: "Job layer / Over everything" -> "Normal / Always wins", "with its weapon and /mset versions" -> "also its weapon and Acc versions", "More: layer, cancel it, note" -> "More options", "(Lua pattern)" -> "a pattern (advanced)"; the Save review says "Rules: N" instead of code. Commands stay in the hover text. (untested)
- Set editor, set list: a set name with a likely typo shows a "typo?" mark and one nothing ever puts on shows "never worn", on the row itself (hover for what to do), not only in the hover or the filters. (untested)
- Set editor: a "+ New job file" button beside the file name (it was inside the file list). (untested)
- Set editor, + New set: shot sets (Preshot, Midshot, Midshot_Acc, Buffs_Preshot, Buffs_Midshot, Buffs_Midshot_TrueShot) and a buff row's Shot button are offered only on RNG and COR or a file whose Preshot / Midshot sets have gear; Buffs_MultiShot_TP / _Dmg only on RNG and COR. (dev 12-22: an RDM file was offered them) (untested)
- Set editor: pet sets have a Pet heading of their own (PetAction, Pet_*, Idle_Pet, Ready_*, Tp_Pet, BloodPact*, BP_Delay), so a BST / PUP / SMN player finds them in one place. Your own heading order is kept; Pet joins it. (untested)
- Set editor: Get gear and Pack with unsaved edits read "(save first)" and open Save instead of running on your old sets. (untested)
- Set editor never loses unsaved edits: a job change, `/lac reload` or a crash keeps them beside the job file, and the editor puts them back the next time it opens on that job (a plain `/lac reload` opens it again by itself). If the job file changed in the meantime they're kept in `<JOB>.lua.gcedit-unsaved.old` instead of being put back. (untested)
- Set editor, + New set: a typed name MeebSwap never wears no longer gets a plain Make. It says so, offers the near-miss as one click (`Tp_Acurracy` -> Make `Tp_Accuracy` instead) and keeps a small "Make anyway (only my own code wears it)". "from..." is now "Copy of...". (untested)
- Set editor, Rename: a buff set's new name must be the game's buff name(s), as + Buff checks. (untested)
- Rules: Wear has a Pick set list beside the box, and Save rule refuses a set you don't have (or, ticked, its _weapon / _mode versions). (untested)
- `/meeb import` of a Selindrile / Mote BRD file: its song precast sets get names MeebSwap wears (`SongDebuff_Precast` -> `Wind_Precast`, `DaurdablaDummy_Precast` -> `Dummy_Precast`, `Lullaby_Precast` -> `Foe Lullaby_Precast`, each worn by a rule; `Mazurka_Precast` by a rule) and its FullLength `Daurdabla` set becomes `Harp` (`/forcestring`). CastingMode AoE / Resistant precast sets, a tier's precast that is the same as its family's (`Horde Lullaby II_Precast`) and the unused `SongRecast` are left out with a note, instead of sitting in the file as sets nothing wears. (untested)
- BRD example: Pining Nocturne and Maiden's Virelai (enemy songs, bg-wiki) wear Wind like the other enemy songs. Only new files and imports get it; your BRD.lua is not changed. (untested)
- Set editor: the X with unsaved edits asks every time (Save first / Discard them / Keep editing); a second X no longer throws them away. (untested)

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

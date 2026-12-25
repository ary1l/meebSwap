# From GearSwap: `/meeb import`

[← Back to the README](../README.md)

Ashita can't run GearSwap files. `/meeb import` puts a GearSwap file's gear into MeebSwap's example file. Your gear is
kept; GearSwap logic (functions, `if`s) is not: add rules in the editor ([Rules](rules.md)).

**Easiest:** drag the GearSwap file onto the companion app's window.

**In game:**

1. Load MeebSwap's example: copy `examples/<JOB>.lua` into your character folder, `/lac load`.
2. Put your GearSwap file beside it as `<Name>_<JOB>.lua` (not `<JOB>.lua`).
3. `/meeb import <Name>_<JOB>.lua`. The editor opens with the example's logic and your gear.
4. **Save + reload**. The example copy is kept as a backup; your GearSwap file is only read.

**Every job at once:** set editor, **+ New job file**, **Find my GearSwap files**, **Import every job**. Only jobs that
have no file yet, straight into use; each shows its notes the first time you open it.

**Old macros** keep working: `/console gs c cycle OffenseMode` is `/mset`, and so on (modes, defense, weapon lock,
`gs disable` / `enable`, SCH `scholar`, `use`). One with nothing like it here says so once.

**Keys** the file binds itself (Ctrl+` for Hasso) come along, on that job only.

Your weapon sets become `/wm` modes, your `OffenseMode` options `/mset` modes. Set names the example spells
differently are renamed (`Cure_Self` → `Self_Cure`...); the top of the new file lists every change.

The file's own gear entries (`gear.X`) are read too, also when they sit in a file it includes: a gear library, a
`<Name>-Globals.lua`. Import the file where GearSwap has it (**Find my GearSwap files**, or its whole path), so those
are found.

-- /meeb import: GearSwap file layouts beyond Mote's, Selindrile's and Mirdain's (gcgsimport.lua reads this).
-- 1. Gear kept in another file: gear.X from a gear library or globals file the job file includes.
-- 2. The gear library layout: a file that includes GearSets-Include. Set names as Mirdain's, plus child sets keyed by a
--    mode, a buff, Self / Others, Burst, a buff level, and pet sets split into the command and the move.
-- 3. Plain GearSwap files (no include): sets.JA, sets.WS, sets.TP, sets.aftercast, sets.precast_X...
local L = {}

-- Lua text without its comments (modes and includes a comment only talks about don't count)
function L.Plain(text)
    return (string.gsub(string.gsub(text, '%-%-%[(=*)%[.-%]%1%]', ''), '%-%-[^\n]*', ''))
end
function L.IsLibrary(plain) return string.find(plain, 'include%s*%(?%s*[\'"][^\'"\n]*GearSets%-Include') ~= nil end

-- == 1. Gear kept in another file ==
-- The includes a job file names, then the globals files Mote's include loads by itself (<Char>-Globals, User-Globals).
local function gear_files(path, plain)
    local names, dirs = {}, {}
    for _, n in string.gmatch(plain, "include%s*%(?%s*(['\"])(.-)%1") do
        names[#names + 1] = string.gsub(string.gsub(n, '/', '\\'), '%.lua$', '') .. '.lua'
    end
    local dir, base = string.match(path or '', '^(.*[\\/])([^\\/]*)$')
    if dir == nil then return {} end
    local up = string.match(dir, '^(.*[\\/])[^\\/]+[\\/]$')
    local char = string.match(base, '^(%a+)[_%-]%a+%.lua$') or string.match(dir, '([^\\/]+)[\\/]$')
    for _, c in ipairs({ char or 'User', 'User' }) do names[#names + 1] = c .. '-Globals.lua' end
    -- GearSwap looks in data\<character>\, data\common\ and data\ (its refresh.lua, pathsearch)
    dirs = { dir, dir .. 'common\\' }
    if up ~= nil then dirs[3], dirs[4] = up .. 'common\\', up end
    local out = {}
    for _, n in ipairs(names) do
        for _, d in ipairs(dirs) do out[#out + 1] = { d .. n, n } end
    end
    return out
end
-- An entry's value at i: a call, a table, a text or another gear.X; nil when it is anything else.
local function value_at(t, i)
    return string.match(t, '^[%a_][%w_]*%s*%b()', i) or string.match(t, '^%b{}', i)
        or string.match(t, '^"[^"\n]*"', i) or string.match(t, "^'[^'\n]*'", i) or string.match(t, '^gear%.[%w_]+', i)
end
-- The gear.X lines the job file reads and doesn't set, as Lua text, with the names of the files they came from.
-- Only those lines are taken: a library has thousands. looked: false when an included gear library isn't there.
function L.GearText(path, text, open)
    local plain = L.Plain(text)
    local want, list = {}, {}
    local function need(k)
        if want[k] == nil then want[k], list[#list + 1] = true, k end
    end
    for k in string.gmatch(plain, '%f[%w_]gear%.([%a_][%w_]*)') do need(k) end
    for k in string.gmatch(plain, '\n%s*gear%.([%a_][%w_]*)%s*=[^=]') do want[k] = false end
    local out, from, seen, library = {}, {}, {}, false
    if #list == 0 then return '', from, true end
    for _, f in ipairs(gear_files(path, plain)) do
        local h = not seen[string.lower(f[1])] and open(f[1], 'rb') or nil
        seen[string.lower(f[1])] = true
        if h ~= nil then
            local t = '\n' .. h:read('*a')
            h:close()
            local isLib = string.find(f[2], 'GearSets-Include', 1, true) ~= nil
            library = library or isLib
            local at = {}
            for i, k, j in string.gmatch(t, '\n%s*()gear%.([%a_][%w_]*)%s*=%s*()[^=]') do at[k] = { i, j } end
            local n, got = 1, {}
            while n <= #list do -- (grows: an entry can name another)
                local k = list[n]
                if want[k] and (at[k] ~= nil) then
                    local v = value_at(t, at[k][2])
                    if v ~= nil then
                        want[k] = false
                        got[#got + 1] = 'gear.' .. k .. ' = ' .. v
                        local other = string.match(v, '^gear%.([%w_]+)$')
                        if other ~= nil then need(other) end
                    end
                end
                n = n + 1
            end
            if #got > 0 then
                for i = #got, 1, -1 do out[#out + 1] = got[i] end -- the ones named by others first
                from[#from + 1] = string.match(f[2], '([^\\/]+)$')
            end
        end
    end
    local missing = false
    for _, k in ipairs(list) do missing = missing or want[k] end
    return table.concat(out, '\n'), from, library or (not missing) or not L.IsLibrary(plain)
end
-- The same file with those lines written into it, for a copy that leaves the gear library behind (a file dropped on
-- the companion app). As it was when it needs none.
function L.WithGear(path, text, open)
    local ok, gear, from = pcall(L.GearText, path, text, open)
    if (not ok) or (#from == 0) then return text end
    return '-- gear this file reads from ' .. table.concat(from, ', ') .. ', written in when it was copied here\n' .. gear
        .. '\n\n' .. text
end
-- A gear library's entry makers: name, the number it orders by (HP; MP counts a tenth, 10 at most; a rank), extras.
function L.Maker(fn, args)
    if (fn ~= 'hp_gear') and (fn ~= 'mp_gear') and (fn ~= 'rank_gear') then return nil end
    local name, n, more = args[1], tonumber(args[2]) or 0, args[3]
    if type(name) ~= 'string' then return nil end
    if fn == 'mp_gear' then n = (n > 0) and math.min(10, math.ceil(n / 10)) or 0 end
    local out = { name = name }
    if n ~= 0 then out.priority = n end
    for k, v in pairs((type(more) == 'table') and more or {}) do out[k] = v end
    return out
end

-- == 2. The gear library layout ==
local function nospace(s) return (string.gsub(tostring(s), '[^%w]', '')) end
local function q(s) return "'" .. string.gsub(tostring(s), "'", "\\'") .. "'" end
local AM = { am = 'Aftermath', am1 = 'Aftermath: Lv.1', am2 = 'Aftermath: Lv.2', am3 = 'Aftermath: Lv.3' }
-- what a midcast family's spells are, as a rule's conditions; [1] the set's name here
local FAMILY = {
    nuke = { 'Elemental Magic', "skill = 'Elemental Magic'" }, burst = { 'Elemental Magic', "skill = 'Elemental Magic'" },
    enfeebling = { 'Enfeebling Magic', "skill = 'Enfeebling Magic'" },
    enhancing = { 'Enhancing Magic', "skill = 'Enhancing Magic'" }, dark = { 'Dark Magic', "skill = 'Dark Magic'" },
    divine = { 'Divine Magic', "skill = 'Divine Magic'" }, summon = { 'Summoning', "skill = 'Summoning'" },
    songs = { 'Singing', "skill = 'Singing'" }, ra = { 'Midshot', '' },
}
for _, f in ipairs({ 'Cure', 'Curaga', 'Cura', 'Cursna', 'Regen', 'Refresh', 'Phalanx', 'Utsusemi', 'Aspir', 'Drain',
    'Haste' }) do FAMILY[string.lower(f)] = { f, "family = '" .. f .. "'" } end
-- blue magic by category: MeebSwap's BLU sets and its own spell lists (Breath: the spells that follow your HP)
local BLUE = {
    physical = { 'BluPhysical', "inlist = 'BluMagPhysical'" }, buff = { 'CMP', "inlist = 'BluMagBuff'" },
    skill = { 'BluSkill', "inlist = 'BluMagSkill'" }, healing = { 'BluCure', "inlist = 'BluMagCure'" },
    enmity = { 'BluEnmity', "inlist = 'BluMagEnmity'" }, acc = { 'BluMagicAccuracy', "inlist = 'BluMagDebuff'" },
    nuke = { 'BluMagical', "skill = 'Blue Magic', inlist = { isnt = { 'BluMagPhysical', 'BluMagBuff', 'BluMagSkill', "
        .. "'BluMagCure', 'BluMagEnmity', 'BluMagDebuff', 'BluMagStun' } }" },
    breath = { 'BluBreath', "name = { 'Bad Breath', 'Flying Hip Press', 'Frost Breath', 'Heat Breath', 'Hecatomb Wave', "
        .. "'Magnetite Cloud', 'Poison Breath', 'Radiant Breath', 'Self-Destruct', 'Thunder Breath', 'Vapor Spray', "
        .. "'Wind Breath' }" },
}
local BLUE_ORDER = { nuke = 1, breath = 2 } -- worn first / over the first, the lists over both
local ELEMENT = { fire = 1, ice = 1, wind = 1, earth = 1, thunder = 1, lightning = 1, water = 1, light = 1, dark = 1 }

-- x: { modes = { [lower] = true }, mode = fn(word), isBuff = fn(name), isSpell = fn(name), base = fn(path) the name
-- Mirdain's layout gives, lists = its spell lists as conditions, ranged = ranged weapon skills }
-- Returns a set name (and its rule lines; the set it is a version of and the rule for when that one is empty),
-- { holder, buff }, false and why (left out), or nil: Mirdain's name.
function L.Name(path, x)
    local n, l = #path, {}
    for i, k in ipairs(path) do l[i] = string.lower(tostring(k)) end
    local top = l[1]
    if n == 1 then
        if top == 'cursna_received' then return 'Cursna_Received' end
        if top == 'holy_water' then
            return 'Holy_Water', { "{ on = 'Item', when = { name = { has = { 'Holy Water', 'Hallowed Water' } } }, wear = "
                .. "'Holy_Water' }," }
        end
        return nil
    end
    if (top == 'weapons') and (n == 2) then
        if l[2] == 'light bonus' then
            return 'Cure_LightBonus', { "{ on = 'Midcast', when = { family = { 'Cure', 'Cura', 'Curaga' }, any = { { "
                .. "weather = 'Light' }, { day = 'Light' } } }, wear = 'Cure_LightBonus' }," }
        end
        if x.weapons and not x.weapons[l[2]] and x.jobmodes[l[2]] then
            return false, 'an offhand its job mode puts on: make it a weapon mode of its own (/wm)'
        end
        return nil
    end

    -- the set this one sits under: base name, conditions, phase, holder for buff sets, and where its child words start
    local base, plain, cond, on, holder, i
    if top == 'idle' then
        base, plain, cond, on, holder, i = 'Idle', 'Idle', "status = 'Idle'", 'Default', 'Buffs_Idle', 2
        if l[2] == 'pet' then return L.PetIdle(path, l, x) end
        if (l[2] == 'resting') or (l[2] == 'sublimation') then return nil end
    elseif top == 'offensemode' then
        base, plain, cond, on, holder, i = 'Tp', 'Tp_Default', "status = 'Engaged'", 'Default', 'Buffs_Tp', 2
    elseif top == 'ws' then
        on, i = 'Weaponskill', 2
        if l[2] == 'ra' then
            base, plain, cond, i = 'Ws_Ranged', 'Ws_Ranged', 'name = { ' .. x.ranged .. ' }', 3
            if n == 2 then return nil end
        elseif x.modes[l[2]] or AM[l[2]] or (l[2] == 'highbuff') or (l[2] == 'midbuff') or (l[2] == 'xiroll')
            or (x.isBuff(path[2]) and not x.isWs(path[2])) then
            base, plain, cond, holder = 'Ws', 'Ws_Default', '', 'Buffs_Ws'
        else
            base, plain, cond, holder, i = tostring(path[2]), tostring(path[2]), 'name = ' .. q(path[2]),
                'Buffs_Ws_' .. tostring(path[2]), 3
        end
    elseif top == 'midcast' then
        on, i = 'Midcast', 3
        local blue = (l[2] == 'bluemagic') and BLUE[l[3] or ''] or nil
        if l[2] == 'sird' then
            if n == 2 then return nil end
            return false, 'its engine reads nothing under this set'
        elseif l[2] == 'bluemagic' then
            if blue == nil then return false, 'its engine never wears this set' end
            base, plain, cond, i = blue[1], blue[1], blue[2], 4
        elseif (x.modes[l[2]] or (l[2] == 'self') or (l[2] == 'others') or (l[2] == 'xiroll')
            or (x.isBuff(path[2]) and not x.isSpell(path[2]))) and (FAMILY[l[2]] == nil) then
            base, plain, cond, holder, i = 'Midcast', 'Midcast', '', 'Buffs_Midcast', 2
        elseif FAMILY[l[2]] ~= nil then
            base, cond = FAMILY[l[2]][1], FAMILY[l[2]][2]
            plain = base
            if l[2] == 'ra' then on, holder = 'Midshot', 'Buffs_Midshot' end
            if (l[2] == 'burst') then base = 'Elemental Magic' end
            -- its spell tiers (Enfeebling.Potency, Dark.Absorb, Enhancing.Status...): Mirdain's kinds
            if (n >= 3) and not x.modes[l[3]] and (l[3] ~= 'others') and (l[3] ~= 'self') then
                local kind = x.base({ path[1], path[2], path[3] })
                if (kind ~= nil) and (x.lists[kind] ~= nil) then
                    base, plain, cond, i = kind, kind, x.lists[kind], 4
                end
            end
        elseif x.isSpell(path[2]) then
            base, plain, cond = tostring(path[2]), tostring(path[2]), 'name = ' .. q(path[2])
        else
            if n == 2 then return nil end -- a song kind (March), or a set for its own code
            base = tostring(path[2])
            plain, cond = base, "name = { has = " .. q(base) .. " }"
        end
    elseif top == 'helix' then
        base, plain, cond, on, i = 'Helix', 'Helix', "name = { has = 'helix' }", 'Midcast', 2
        if (l[2] == 'dark') or (l[2] == 'light') then return nil end
    elseif (top == 'pet_command') or (top == 'pet_midcast') or (top == 'pet_ws') then
        return L.PetMove(path, l, x)
    elseif top == 'quickdraw' and x.modes[l[2]] then
        return 'Quick Draw_' .. x.mode(path[2])
    else
        return nil
    end

    -- the child words: mode, buffs, Self / Others, Burst, buff level, Aftermath, one spell, an element
    local mode, level, am, burst, who, roll, buffs = nil, nil, nil, (top == 'midcast') and (l[2] == 'burst'), nil, nil, {}
    local w, spell, element = nil, nil, nil
    for k = i, n do
        local word = path[k]
        local lw = l[k]
        if (am ~= nil) and (w == nil) then w = nospace(word)
        elseif lw == 'tp' then -- mode TP is the plain one
        elseif x.modes[lw] and (mode == nil) then mode = x.mode(word)
        elseif (lw == 'highbuff') then level = 'HighBuff'
        elseif (lw == 'midbuff') then level = nil
        elseif (lw == 'burst') and (on == 'Midcast') then burst = true
        elseif ((lw == 'self') or (lw == 'others')) and (on == 'Midcast') then who = (lw == 'self') and 'Self' or 'Others'
        elseif AM[lw] ~= nil and (on ~= 'Midcast') then am = lw
        elseif lw == 'xiroll' then roll = true
        elseif (on == 'Midshot') and ((lw == 'tripleshot') or (lw == 'doubleshot') or (lw == 'barrage')) then
            buffs[#buffs + 1] = (lw == 'barrage') and 'Barrage' or ((lw == 'tripleshot') and 'Triple Shot' or 'Double Shot')
        elseif (on == 'Midcast') and x.isSpell(word) and (spell == nil) then spell = tostring(word)
        elseif (top == 'midcast') and (l[2] == 'nuke') and ELEMENT[lw] then element = (lw == 'lightning') and 'Thunder' or word
        elseif x.isBuff(word) then buffs[#buffs + 1] = tostring(word)
        elseif x.petname[lw] and ((on == 'Default')) then
            local name = base .. (mode and ('_' .. mode) or '') .. '_' .. nospace(word)
            return name, { "{ on = 'Default', when = { " .. cond .. ", petname = " .. q(word)
                .. (mode and (", mode = { mset = " .. q(mode) .. " }") or '') .. " }, wear = " .. q(name) .. " }," }
        else return false, 'nothing in the file says when "' .. tostring(word) .. '" is on' end
    end
    if roll then
        if (on == 'Default') and (top == 'idle') and (mode == nil) then return 'XIRoll' end
        return false, 'gear for a roll at 11: MeebSwap has one set for it, XIRoll, worn standing idle'
    end
    if spell ~= nil then
        base, plain, cond = spell, spell, 'name = ' .. q(spell)
    end
    if am ~= nil then
        local name = base .. '_' .. string.upper(am) .. ((w ~= nil) and ('_' .. w) or '')
        return name, { "{ on = '" .. on .. "', when = { " .. ((cond ~= '') and (cond .. ', ') or '') .. "buff = "
            .. q(AM[am]) .. ((w ~= nil) and (", mode = { wm = " .. q(w) .. " }") or '') .. " }, wear = " .. q(name) .. " }," }
    end
    if #buffs > 0 then
        table.sort(buffs)
        if (holder ~= nil) and (mode == nil) and (level == nil) and (who == nil) and not burst and (spell == nil) then
            return { holder = holder, buff = table.concat(buffs, '&') }
        end
        local name, c = base .. (mode and ('_' .. mode) or ''), {}
        for _, b in ipairs(buffs) do name = name .. '_' .. nospace(b) end
        if cond ~= '' then c[1] = cond end
        c[#c + 1] = (#buffs == 1) and ('buff = ' .. q(buffs[1])) or ("allbuffs = { " .. q(buffs[1]) .. ", "
            .. q(buffs[2]) .. (buffs[3] and (', ' .. q(buffs[3])) or '') .. " }")
        if mode ~= nil then c[#c + 1] = "mode = { mset = " .. q(mode) .. " }" end
        if who ~= nil then c[#c + 1] = "target = '" .. ((who == 'Self') and 'me' or 'other') .. "'" end
        if burst then c[#c + 1] = 'burst = true' end
        if string.find(cond, '^skill') then c[#c + 1] = 'nameset = false' end -- a spell's own set skips the family's
        return name, { "{ on = '" .. on .. "', when = { " .. table.concat(c, ', ') .. " }, wear = " .. q(name) .. " }," }
    end
    if element ~= nil then
        local name = 'Elemental Magic_' .. tostring(element)
        return name .. (burst and '_Burst' or ''), { "{ on = 'Midcast', when = { skill = 'Elemental Magic', element = "
            .. q(element) .. (burst and ', burst = true' or '') .. " }, wear = " .. q(name .. (burst and '_Burst' or ''))
            .. ", exact = true }," }
    end
    local tail = (mode and ('_' .. mode) or '') .. (level and ('_' .. level) or '') .. (who and ('_' .. who) or '')
        .. (burst and '_Burst' or '')
    if tail == '' then return plain end
    -- worn as a version of the set it sits under (Cure_Self over Cure). With no gear in that one MeebSwap never gets to
    -- the version: a rule then (the caller looks). Helix is worn exact by the SCH example: a rule there too
    local c = {}
    if cond ~= '' then c[1] = cond end
    if mode ~= nil then c[#c + 1] = "mode = { mset = " .. q(mode) .. " }" end
    if who ~= nil then c[#c + 1] = "target = '" .. ((who == 'Self') and 'me' or 'other') .. "'" end
    if burst then c[#c + 1] = 'burst = true' end
    local rule = (level == nil) and { "{ on = '" .. on .. "', when = { " .. table.concat(c, ', ') .. " }, wear = "
        .. q(base .. tail) .. ", exact = true }," } or nil
    if top == 'helix' then return base .. tail, rule end
    return base .. tail, nil, plain, rule
end

-- sets.Idle.Pet: standing idle with a pet out; .Engaged while the pet fights; a child by mode, or by the pet's name.
local PUPMODE = { tank = 'Tank', melee = 'Melee', ranged = 'Ranger', heal = 'Mage', nuke = 'Mage', magic = 'Mage' }
function L.PetIdle(path, l, x)
    local fight, mode, who = false, nil, nil
    for k = 3, #path do
        if l[k] == 'engaged' then fight = true
        elseif l[k] == 'tp' then -- the plain mode
        elseif x.modes[l[k]] then mode = x.mode(path[k])
        else who = path[k] end
    end
    if (who ~= nil) and x.pupmodes and PUPMODE[string.lower(who)] and (mode == nil) then
        if not fight then return 'Idle_Pet_' .. PUPMODE[string.lower(who)] end
        return 'Pet_' .. PUPMODE[string.lower(who)]
    end
    if (who ~= nil) and not x.petname[string.lower(who)] then
        return false, 'a pet mode MeebSwap has no switch for'
    end
    if (who == nil) and fight and x.petonly then return 'Pet_Only_Tp_' .. (mode or 'Default') end
    local name = 'Idle_Pet' .. (fight and '_Engaged' or '') .. (mode and ('_' .. mode) or '') .. (who and ('_' .. nospace(who)) or '')
    if name == 'Idle_Pet' then return name end
    return name, { "{ on = 'Default', when = { pet = true, status = { isnt = 'Engaged' }"
        .. (fight and ", petstatus = 'Engaged'" or '') .. (mode and (", mode = { mset = " .. q(mode) .. " }") or '')
        .. (who and (", petname = " .. ((string.lower(who) == 'spirit') and "{ has = 'Spirit' }" or q(who))) or '')
        .. " }, wear = " .. q(name) .. " }," }
end

-- Pet_Command: gear at your command (delay). Pet_Midcast: gear while the pet's move is on its way, by kind. Pet_WS: the
-- automaton's, by frame. BASE_ names are merged into the others after (L.Post).
local COMMAND = { bloodpact = 'BP_Delay', ready = 'Ready_Delay', maneuver = 'Maneuver' }
local MOVE = { -- kind = { SMN's name, BST's name, DRG's / PUP's rule on the move's name }
    physical = { 'BloodPact_Physical', 'Ready_Physical' }, magical = { 'BloodPact_Magical', 'Ready_Magic' },
    hybrid = { 'BloodPact_Hybrid' }, multi = { nil, 'Ready_MultiHit' }, debuff = { 'BloodPact_Enfeebling', 'Ready_Debuff' },
    buff = { 'BloodPact_Skill' }, healing = { 'BloodPact_Healing', nil, "{ has = 'Healing Breath' }" },
    breath = { nil, nil, "{ has = 'Breath', isnt = { 'Healing Breath', 'Healing Breath II', 'Healing Breath III', "
        .. "'Healing Breath IV' } }" },
}
local FRAME = { ['valoredge frame'] = 'Melee', ['harlequin frame'] = 'Tank', ['sharpshot frame'] = 'Ranger',
    ['stormwaker frame'] = 'Mage' }
function L.PetMove(path, l, x)
    local a, n = l[2], #path
    if l[1] == 'pet_command' then
        if COMMAND[a] ~= nil then
            if n == 2 then return COMMAND[a] end
            return false, 'gear at a pet command by buff or mode: a rule on ' .. COMMAND[a] .. ' does it'
        end
        return tostring(path[2])
    end
    if l[1] == 'pet_ws' then
        if FRAME[a] ~= nil then return 'Pet_WS_' .. FRAME[a] end
        return false, 'the automaton\'s weapon skill set by mode: MeebSwap has one a /pupmode (Pet_WS_Melee...)'
    end
    if (a == 'bloodpact') or (a == 'ready') or (a == 'wyvern') then return 'BASE_Family' end
    if a == 'tpbonus' then
        if x.job == 'BST' then return 'Pet_TPBonus' end
        return false, 'gear for moves that follow the pet\'s TP: put it in those moves\' own sets'
    end
    local m = MOVE[a]
    if m == nil then return tostring(path[2]) end -- one move, by name
    local name = ((x.job == 'SMN') and m[1]) or ((x.job == 'BST') and m[2]) or nil
    local rule = nil
    if (name == nil) and (m[3] ~= nil) and (x.job == 'DRG') then
        name = 'Pet_' .. tostring(path[2])
        rule = "{ on = 'Pet', when = { name = " .. m[3] .. " }, wear = '" .. name .. "' },"
    end
    if name == nil then return false, 'a kind of pet move MeebSwap has no set for: name a set after the move' end
    if n == 2 then return name, { rule } end
    local mode = x.modes[l[3]] and x.mode(path[3]) or nil
    if mode == nil then return false, 'gear by a word this kind of pet move doesn\'t have' end
    if x.job == 'SMN' then return name .. '_' .. mode end -- worn with /mset, as the pact's own sets
    return false, 'gear for a pet move by mode: a rule on Pet with /mset does it'
end

-- After the sets are named: the pet sets' shared layers put under each kind (Pet_Midcast, then the family), the doom
-- gear, and Pet_WS under each frame. merge(from, into) lays into's gear over from's.
function L.Post(out, x)
    local sets = out.sets
    local function over(a, b)
        local c = {}
        for k, v in pairs(a or {}) do c[k] = v end
        for k, v in pairs(b or {}) do c[k] = v end
        return c
    end
    local function put(name, set, from)
        if sets[name] == nil then out.order[#out.order + 1] = name end
        sets[name], out.from[name] = set, out.from[name] or from
    end
    local function drop(name)
        for i, n in ipairs(out.order) do if n == name then table.remove(out.order, i) break end end
        sets[name] = nil
    end
    local base, family = sets.PetAction, sets.BASE_Family
    local shared = ((base ~= nil) or (family ~= nil)) and over(base, family) or nil
    local from = out.from.BASE_Family or out.from.PetAction
    if x.job == 'SMN' then
        if (shared ~= nil) or (sets.BloodPact_Physical ~= nil) then
            put('BloodPact', over(shared, sets.BloodPact_Physical), out.from.BloodPact_Physical or from)
        end
        if (sets.BloodPact_Physical ~= nil) then drop('BloodPact_Physical') end
        if base ~= nil then drop('PetAction') end
        if sets.BloodPact_Physical_Acc ~= nil then
            put('BloodPact_Acc', sets.BloodPact_Physical_Acc, out.from.BloodPact_Physical_Acc)
            drop('BloodPact_Physical_Acc')
        end
        -- each kind goes on over BloodPact, the physical set: the shared layer under it keeps physical gear off
        for _, k in ipairs({ 'Magical', 'Hybrid', 'Skill', 'Enfeebling', 'Healing' }) do
            local n = 'BloodPact_' .. k
            if (shared ~= nil) and (sets[n] ~= nil) then sets[n] = over(shared, sets[n]) end
        end
    elseif shared ~= nil then
        put('PetAction', shared, from)
    end
    if family ~= nil then drop('BASE_Family') end
    local ws = sets.Pet_WS
    if ws ~= nil then
        for _, m in ipairs({ 'Melee', 'Tank', 'Ranger', 'Mage' }) do
            put('Pet_WS_' .. m, over(ws, sets['Pet_WS_' .. m]), out.from.Pet_WS)
        end
        drop('Pet_WS')
    end
    if (sets.Cursna_Received ~= nil) and (sets.Doomed == nil) then
        put('Doomed', over(sets.Cursna_Received), out.from.Cursna_Received)
        out.notes[#out.notes + 1] = 'sets.Cursna_Received is its doom set too: Doomed has the same gear'
    end
end

-- == Sets nothing puts on ==
-- The import's sets with a name neither MeebSwap nor the example's code wears, for a note at the draft's top. code:
-- the draft without its sets. A name it can't rule out is left off the list.
local WORN = {}
for w in string.gmatch('idle dt mdt movement resting town th tp_default tp_dw ws_default ws_proc precast midcast preshot '
    .. 'midshot sir proc pet_dt xiroll sleeping doomed incapacitated aminon lightbonus petaction ready_physical ready_magic '
    .. 'ready_debuff ready_multihit ready_physicaldebuff absorb_tp', '%S+') do WORN[w] = true end
local SKILLS = { ['healing magic'] = 1, ['enhancing magic'] = 1, ['enfeebling magic'] = 1, ['elemental magic'] = 1,
    ['dark magic'] = 1, ['divine magic'] = 1, ninjutsu = 1, singing = 1, ['blue magic'] = 1, geomancy = 1, summoning = 1 }
local ENDS = { dw = 1, ['1h'] = 1, ['2h'] = 1, dt = 1, self = 1, others = 1, burst = 1, trueshot = 1, refresh = 1, regen = 1,
    regain = 1, reraise = 1, lowbuff = 1, highbuff = 1, pdl = 1, acc = 1, subtleblow = 1, sa = 1, ta = 1, sata = 1 }
function L.Unworn(imported, code, G)
    code = string.lower(L.Plain(code))
    local ends = {}
    for w in pairs(ENDS) do ends[w] = true end
    for _, list in ipairs({ 'weaponmodes', 'meleemodes', 'rangedmodes', 'magicmodes' }) do
        for _, w in string.gmatch(string.match(code, 'gcinclude%.' .. list .. '%s*=%s*t?(%b{})') or '', "(['\"])(.-)%1") do
            ends[w] = true
        end
    end
    local families = {}
    pcall(function()
        local res = AshitaCore:GetResourceManager()
        for i = 1, 0x400 do
            local r = res:GetSpellById(i)
            if (r ~= nil) and (r.Name ~= nil) and (type(r.Name[1]) == 'string') then
                local n = string.lower(r.Name[1])
                families[n] = true
                families[(string.gsub(string.match(n, '^(.-):') or n, ' [ivx]+$', ''))] = true
            end
        end
    end)
    if next(families) == nil then return {} end -- no game resources: can't tell
    local starts = {} -- a name the code builds: FindSet('Pet_' .. mode)
    for pre in string.gmatch(code, "'([%w ]+_)'") do starts[#starts + 1] = pre end
    local function named(n) -- quoted in the code (not in a list of modes), or sets.<name>
        local p = string.gsub(n, '%p', '%%%0')
        return (string.find(code, "'" .. p .. "'") ~= nil) or (string.find(code, 'sets%.' .. p .. '%f[^%w_]') ~= nil)
    end
    local function worn(l)
        if WORN[l] or SKILLS[l] or families[l] or G.IsAbility(l) or named(l) or string.find(l, '_received$') then return true end
        for _, pre in ipairs(starts) do if string.sub(l, 1, #pre) == pre then return true end end
        local cast = string.match(l, '^(.*)_precast$')
        return (cast ~= nil) and (SKILLS[cast] ~= nil or families[cast] ~= nil)
    end
    local BASE = { tp = 1, ws = 1, idle = 1, dt = 1, midshot = 1, preshot = 1, midcast = 1, weapon = 1 }
    local out = {}
    for _, n in ipairs(imported.order) do
        local l = string.lower(n)
        local ok = worn(l)
        local at = 1
        while not ok do -- a base that is worn, then only words MeebSwap has: modes, _Self, _DW...
            local i = string.find(l, '_', at, true)
            if i == nil then break end
            local base, all = string.sub(l, 1, i - 1), true
            if (BASE[base] ~= nil) or worn(base) then
                for w in string.gmatch(string.sub(l, i + 1), '[^_]+') do all = all and (ends[w] == true) end
                ok = all
            end
            at = i + 1
        end
        if not ok then out[#out + 1] = n end
    end
    return out
end

-- == 3. Plain GearSwap files ==
-- A path as Mote's layout would have it, for the names files without an include use: sets.JA.X, sets.WS.X, sets.TP.X,
-- sets.aftercast.Idle, sets.midcast_Cure, sets.FastCast, sets.MA.X. nil: not one of them.
local SKILL = { darkmagic = 'Dark Magic', elementalmagic = 'Elemental Magic', enhancingmagic = 'Enhancing Magic',
    enfeeblingmagic = 'Enfeebling Magic', healingmagic = 'Healing Magic', divinemagic = 'Divine Magic',
    bluemagic = 'Blue Magic', song = 'Singing', songs = 'Singing', ['bard song'] = 'Singing' }
local ENGAGED = { engaged = true, tp = true, melee = true }
local PLAIN_WORD = { normal = true, default = true, standard = true, base = true }
-- full: a file with none of Mote's words for them, so its idle, precast and midcast names are read this way too.
-- isAbility(name): a job ability or weapon skill (sets.precast.Berserk: worn by name).
function L.PlainPath(path, full, isAbility)
    local p = {}
    for i, k in ipairs(path) do p[i] = k end
    local a, b = string.match(tostring(p[1]), '^(%a+)_(.+)$')
    local PHASE = { precast = 1, midcast = 1, aftercast = 1, ws = 1, ja = 1, tp = 1, idle = 1, engaged = 1 }
    if (a ~= nil) and PHASE[string.lower(a)] then
        table.remove(p, 1)
        table.insert(p, 1, b)
        table.insert(p, 1, a)
    end
    local function rest(from, ...)
        local out = { ... }
        for i = from, #p do out[#out + 1] = p[i] end
        if (#out > 1) and PLAIN_WORD[string.lower(tostring(out[#out]))] then out[#out] = nil end
        return out
    end
    local function low(i) return string.lower(tostring(p[i] or '')) end
    local t, s = low(1), low(2)
    if (t == 'ja') or (t == 'jobability') or (t == 'abilities') then
        return ((s == 'waltz') or (s == 'step') or (s == 'samba') or (s == 'jig')) and rest(2, 'precast') or rest(2, 'precast', 'JA')
    end
    if (t == 'ws') or (t == 'weaponskill') or (t == 'weaponskills') then
        -- Sneak / Trick Attack versions the other way round (sets.WS.SA["Rudra's Storm"]): <WS>_SA here
        if ((s == 'sa') or (s == 'ta') or (s == 'sata')) and (#p == 3) then
            return { 'precast', 'WS', p[3], string.upper(s) }
        end
        return rest(2, 'precast', 'WS')
    end
    if (t == 'tp') or (t == 'melee') then return rest(2, 'engaged') end
    if (t == 'aftercast') or (t == 'status') then
        if #p == 1 then return nil end
        if s == 'idle' then return rest(3, 'idle') end
        if (s == 'avatar') or (s == 'pet') then return rest(3, 'idle', 'Pet') end
        if ENGAGED[s] then return rest(3, 'engaged') end
        if s == 'resting' then return { 'resting' } end
        return rest(2, 'engaged')
    end
    if (t == 'fc') or (t == 'fastcast') then return rest(2, 'precast', 'FC') end
    if (t == 'ma') or (t == 'magic') then
        if (s == 'fastcast') or (s == 'fc') then return rest(3, 'precast', 'FC') end
        return rest(2, 'midcast')
    end
    if not full then return nil end
    if (t == 'dt') and (#p == 1) then return { 'defense', 'DT' } end
    if (t == 'idle') and ((s == 'dt') or (s == 'pdt') or (s == 'mdt')) and (#p == 2) then return { 'defense', p[2] } end
    if t == 'precast' then
        if (s == 'fastcast') or (s == 'fc') then
            if SKILL[low(3)] ~= nil then return { 'precast', 'FC', SKILL[low(3)] } end
            return rest(3, 'precast', 'FC')
        end
        if (s == 'ja') and ((low(3) == 'waltz') or (low(3) == 'step')) then return rest(3, 'precast') end
        if SKILL[s] ~= nil then return { 'precast', 'FC', SKILL[s] } end
        if (s == 'ws') or (s == 'ja') or (s == 'ra') then return rest(3, 'precast', p[2]) end
        if (#p == 2) and isAbility(p[2]) then return { 'precast', 'JA', p[2] } end
        return nil
    end
    if t == 'midcast' then
        if SKILL[s] ~= nil then return rest(3, 'midcast', SKILL[s]) end
        if (s == 'base') or (s == 'default') or (s == 'magic_base') or (s == 'magic') then return { 'midcast' } end
        if ((s == 'mb') or (s == 'magicburst')) and (#p == 2) then return { 'midcast', 'Elemental Magic', 'Burst' } end
        if s == 'ws' then return rest(3, 'precast', 'WS') end
        if (s == 'geo') and (#p == 2) then return { 'midcast', 'Geomancy' } end
        if (s == 'ja') then return rest(3, 'precast', 'JA') end
        return rest(2, 'midcast')
    end
    if (t == 'idle') or (t == 'engaged') then return rest(2, p[1]) end
    if (t == 'pet_midcast') and (#p <= 2) then return { 'midcast', p[2] or 'PetAction' } end -- a move's set, by its name
    return nil
end

-- A mode no plain set stands under becomes the plain one: TP sets with no sets.TP of their own (the file's own first,
-- as it starts there), idle and weapon skill sets the same. order: the file's names for them (TP_Set_Names).
function L.PlainFirst(out, plain)
    local function first(prefix, base, listed)
        if out.sets[base] ~= nil then return end
        local pick, at = nil, nil
        for _, n in ipairs(out.order) do
            local word = string.match(n, '^' .. prefix .. '_(.+)$')
            local from = tostring(out.from[n])
            if (word ~= nil) and not string.find(word, '_') then
                local last = string.match(from, '([^%.]+)$') or from
                -- (its list of modes, then the first one written)
                local i = listed[string.lower(last)] or (1000 + (string.find(plain, last, 1, true) or 1e6))
                if (at == nil) or (i < at) then pick, at = n, i end
            end
        end
        if pick == nil then return end
        out.sets[base], out.from[base], out.sets[pick] = out.sets[pick], out.from[pick], nil
        for i, n in ipairs(out.order) do if n == pick then out.order[i] = base end end
        out.notes[#out.notes + 1] = 'the file has no plain one, so its first is: sets.' .. out.from[base] .. ' -> ' .. base
    end
    local function listed(word)
        local t = string.match(plain, word .. '[%w_]*[Nn]ames?%s*=%s*(%b{})') or string.match(plain, 'sets%.' .. word
            .. '%.index%s*=%s*(%b{})') or string.match(plain, 'sets%.' .. word .. '%.keys%s*=%s*(%b{})') or ''
        local r, n = {}, 0
        for _, s in string.gmatch(t, "(['\"])(.-)%1") do n = n + 1 r[string.lower(s)] = r[string.lower(s)] or n end
        return r
    end
    first('Tp', 'Tp_Default', listed('TP'))
    first('Idle', 'Idle', listed('Idle'))
end
return L

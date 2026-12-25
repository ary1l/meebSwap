-- GearSwap commands in MeebSwap's words: a game macro written for Windower (/console gs c cycle OffenseMode, /con ...)
-- runs what it means here (gcinclude.OldMacro), and a GearSwap file's own key binds come along with /meeb import
-- (M.Keys). Each command is one key press or macro line of yours: nothing here acts by itself.
local M = {}

local function low(s) return string.lower(tostring(s or '')) end
local function tight(s) return (string.gsub(tostring(s or ''), '[^%w]', '')) end
local PLAIN = { normal = true, none = true, default = true, off = true, tp = true } -- a mode's plain value: Default here

-- a mode's command here and what its values are called
local function cycle(cmd, values)
    return function(v)
        if v == nil then return { { cmd } } end
        local l = low(v)
        if PLAIN[l] then return { { cmd, 'default' } } end
        return { { cmd, (values or {})[l] or tight(v) } }
    end
end
local function onoff(cmd)
    return function(v)
        if v == nil then return { { cmd } } end
        return { { cmd, (PLAIN[low(v)] or (low(v) == 'false')) and 'off' or 'on' } }
    end
end
local DEFENSE = { physical = 'dt', pdt = 'dt', dt = 'dt', magical = 'mdt', mdt = 'mdt', resist = 'mdt', meva = 'mdt' }
local STATE = {
    offensemode = cycle('mset'), hybridmode = cycle('mset'), -- (/meeb import puts both lists in /mset)
    weaponskillmode = cycle('wsset', { fullacc = 'acc', match = 'default', uncappedatt = 'low', highbuff = 'high' }),
    rangedmode = cycle('rset'),
    castingmode = cycle('magset', { resistant = 'macc', acc = 'macc', occultacumen = 'oa' }),
    treasuremode = onoff('th'), treasurehunter = onoff('th'), kiting = onoff('kite'),
    magicburstmode = onoff('burst'), extrasongsmode = onoff('forcestring'), petmode = cycle('pupmode'),
    weapons = function(v)
        if v == nil then return { { 'wm' } } end
        return { { 'wm', ((low(v) == 'default') or (low(v) == 'none')) and low(v) or tight(v) } }
    end,
    idlemode = function(v)
        if DEFENSE[low(v)] ~= nil then return { { 'def', DEFENSE[low(v)] } } end
        return cycle('idleset')(v)
    end,
    defensemode = function(v)
        if v == nil then return { { 'def' } } end
        return { { 'def', DEFENSE[low(v)] or 'off' } }
    end,
    physicaldefensemode = function(v, x)
        if (x.job == 'PLD') or (x.job == 'RUN') then return { { 'tankset' } } end
        return nil, 'MeebSwap has one Dt set here: /dt'
    end,
    bufflevel = function(v, x)
        if v ~= nil then return { { 'wsset', (low(v) == 'highbuff') and 'high' or 'default' } } end
        if x.cycle == nil then return nil, 'live' end
        return { { 'wsset', (x.cycle('WsSet') == 'High') and 'default' or 'high' } }
    end,
    hoxne = function(v)
        if v == nil then return { { 'hoxne' } } end
        return { { 'hoxne', (low(v) == 'off') and 'off' or 'on' } }
    end,
    weaponlock = function(v, x)
        local l = low(v)
        if v == nil then
            if x.locked == nil then return nil, 'live' end
            l = x.locked(1) and 'unlocked' or 'locked'
        end
        if l == 'unlocked' then return { { 'unlock', 'main', 'sub', 'range' } } end
        if l == 'locked+r' then return { { 'lock', 'main', 'sub', 'range' } } end
        if l == 'locked' then return { { 'lock', 'main', 'sub' } } end
        return nil, 'no such lock here: /lock main sub, /unlock'
    end,
}
STATE.weaponmode, STATE.weaponsets, STATE.weaponset = STATE.weapons, STATE.weapons, STATE.weapons
STATE.magicaldefensemode, STATE.resistdefensemode = STATE.physicaldefensemode, STATE.physicaldefensemode

local AUTO = 'MeebSwap casts and attacks nothing by itself, so it has no Auto modes'
local function state(name, v, x)
    local f = STATE[low(name)]
    if f ~= nil then return f(v, x) end
    if string.sub(low(name), 1, 4) == 'auto' then return nil, AUTO end
    return nil, nil
end

-- gs c scholar <strategem>: by the Arts that are up (Light, Dark)
local SCHOLAR = {
    cost = { 'Penury', 'Parsimony' }, speed = { 'Celerity', 'Alacrity' }, aoe = { 'Accession', 'Manifestation' },
    power = { 'Rapture', 'Ebullience' }, duration = { 'Perpetuance' }, accuracy = { 'Altruism', 'Focalization' },
    enmity = { 'Tranquility', 'Equanimity' }, skillchain = { nil, 'Immanence' },
    addendum = { 'Addendum: White', 'Addendum: Black' },
}
local function scholar(word, x)
    if x.buff == nil then return nil, 'live' end
    local white, black = x.buff('Addendum: White'), x.buff('Addendum: Black')
    local light, dark = white or x.buff('Light Arts'), black or x.buff('Dark Arts')
    local ja = nil
    if word == 'light' then ja = white and 'Accession' or (light and 'Addendum: White' or 'Light Arts')
    elseif word == 'dark' then ja = black and 'Manifestation' or (dark and 'Addendum: Black' or 'Dark Arts')
    elseif SCHOLAR[word] == nil then return nil, nil
    elseif not (light or dark) then return nil, 'no Arts are up yet'
    else ja = SCHOLAR[word][light and 1 or 2] end
    if ja == nil then return nil, 'there is none under ' .. (light and 'Light' or 'Dark') .. ' Arts' end
    return { '/ja "' .. ja .. '" <me>' }
end

local ONE = { -- gs c <word>: the same thing here
    checksets = 'checksets', siphon = 'siphon', warp = 'warpring', holla = 'holla', mea = 'mea', dem = 'dem',
    cp = 'capacity', capacity = 'capacity', abysseaproc = 'abyproc', help = 'gchelp',
}
local QUIET = { update = true, showtp = true, info = true, warn = true, save = true } -- needs nothing here

local function rest(words, i)
    local t = {}
    for n = i, #words do t[#t + 1] = tostring(words[n]) end
    return (#t > 0) and table.concat(t, ' ') or nil
end
local SLOT = { left_ear = 'ear1', right_ear = 'ear2', left_ring = 'ring1', right_ring = 'ring2', learring = 'ear1',
    rearring = 'ear2', lring = 'ring1', rring = 'ring2', ranged = 'range' }

-- words: what follows "gs". x: { job =, buff = fn(name), cycle = fn(cycle name), locked = fn(slot) }; without the
-- functions (an import) a command that goes by what is up now answers nil, 'live'.
-- Returns a list of commands (a table: MeebSwap's own words; a text: a chat line), empty when nothing is needed; or
-- nil and why (nil: nothing like it here).
function M.Map(words, x)
    x = x or {}
    local top = low(words[1])
    if (top == 'enable') or (top == 'disable') then
        local out = { (top == 'enable') and 'unlock' or 'lock' }
        for i = 2, #words do
            for w in string.gmatch(low(words[i]), '[%w_]+') do out[#out + 1] = SLOT[w] or w end
        end
        if (#out == 1) and (top == 'disable') then out[2] = 'all' end
        if (top == 'enable') and (out[2] == 'all') then out[2] = nil end
        return { out }
    end
    if top == 'reload' then return { '/lac reload' } end
    if (top == 'org') or (top == 'organize') then return { { 'gcgear' } } end
    if top == 'validate' then return { { 'checksets' } } end
    if top ~= 'c' then return nil, nil end
    local w, a, v = low(words[2]), words[3], rest(words, 4)
    if (w == 'cycle') or (w == 'cycleback') or (w == 'toggle') then return state(a, v, x) end
    if w == 'set' then return state(a, v or 'on', x) end
    if (w == 'reset') or (w == 'unset') then return state(a, 'none', x) end
    if w == 'scholar' then return scholar(low(a), x) end
    if (w == 'use') and (a ~= nil) then return { { 'gce', rest(words, 3) } } end
    if (w == 'useitem') and (v ~= nil) then return { { 'gce', v } } end -- useitem ring Warp Ring
    if QUIET[w] then return {} end
    if ONE[w] ~= nil then return { { ONE[w] } } end
    if (w ~= '') and (STATE[w] ~= nil) then return state(w, rest(words, 3), x) end
    if string.sub(w, 1, 4) == 'auto' then return nil, AUTO end
    return nil, nil
end

-- == Key binds in a GearSwap file: send_command('bind ^` input /ja "Hasso" <me>') ==
local KEY = { backspace = 'BACK', enter = 'RETURN', ['return'] = 'RETURN', esc = 'ESCAPE', escape = 'ESCAPE',
    capslock = 'CAPITAL', scrolllock = 'SCROLL', numlock = 'NUMLOCK', pageup = 'PRIOR', pagedown = 'NEXT',
    delete = 'DELETE', insert = 'INSERT', home = 'HOME', ['end'] = 'END', pause = 'PAUSE', sysrq = 'SYSRQ',
    space = 'SPACE', tab = 'TAB', up = 'UP', down = 'DOWN', left = 'LEFT', right = 'RIGHT', numpadenter = 'NUMPADENTER' }
local MOD = { ['^'] = '^', ['!'] = '!', ['@'] = '@', ['#'] = '#', ['~'] = '+', ['%'] = '' }
function M.Key(k) -- Windower's key name as Ashita's /bind takes it; nil: no such key
    local mods, name = string.match(k, '^([%^!@#~%%%$]*)(.+)$')
    if (mods == nil) or string.find(mods, '$', 1, true) then return nil end -- ($: only while typing)
    mods = string.gsub(mods, '.', MOD)
    local l = string.lower(name)
    if KEY[l] ~= nil then return mods .. KEY[l] end
    if l == '\\\\' then return mods .. '\\' end
    if string.match(l, '^f1?%d$') or string.match(l, '^numpad[%d%+%-%*%.]$') then return mods .. string.upper(l) end
    if #l == 1 then return mods .. string.upper(l) end
    return nil
end
function M.KeyName(k) -- '^BACK' -> 'Ctrl+BACK'
    local mods, name = string.match(k, '^([%^!@#%+]*)(.+)$')
    local words = { ['^'] = 'Ctrl+', ['!'] = 'Alt+', ['@'] = 'Win+', ['#'] = 'Apps+', ['+'] = 'Shift+' }
    return string.gsub(mods, '.', words) .. name
end
-- text: the file, without its comments. Returns the keys { key, command } to add to Keybinds, and what was left out.
function M.Keys(text, job)
    local out, left, at = {}, {}, {}
    for open, i in string.gmatch(text, 'send_command%s*%(?%s*(["\'])()') do
        local n, s, done = i, {}, false
        while n <= #text do -- the text as Lua reads it
            local c = string.sub(text, n, n)
            if c == '\\' then s[#s + 1] = string.sub(text, n + 1, n + 1); n = n + 2
            elseif c == open then done = true break
            elseif c == '\n' then break
            else s[#s + 1] = c; n = n + 1 end
        end
        local joined = string.match(text, '^%s*%.%.', n + 1) ~= nil -- (.. a value: known only while it runs)
        local all = table.concat(s)
        if done and string.match(all, '^%s*bind%s') then
            local parts, many = { all }, string.find(all, ';', 1, true) ~= nil
            if many then
                parts = {}
                for p in string.gmatch(all, '[^;]+') do parts[#parts + 1] = p end
                for _, p in ipairs(parts) do if not string.match(p, '^%s*bind%s') then parts = { all } break end end
            end
            for _, p in ipairs(parts) do
                local k, cmd = string.match(p, '^%s*bind%s+(%S+)%s+(.-)%s*$')
                local key = (k ~= nil) and M.Key(k) or nil
                local run = nil
                if (key ~= nil) and not joined and not string.find(cmd, ';', 1, true) then
                    local line = string.match(cmd, '^[iI]nput%s+(/.+)$')
                    if line ~= nil then run = line
                    elseif string.match(cmd, '^gs%s') then
                        local words = {}
                        for w in string.gmatch(cmd, '%S+') do words[#words + 1] = w end
                        table.remove(words, 1)
                        local got, why = M.Map(words, { job = job })
                        if (got ~= nil) and (#got == 1) then
                            run = (type(got[1]) == 'table') and table.concat(got[1], ' ') or got[1]
                        elseif why == 'live' then run = cmd end -- gcinclude.OldMacro works it out on the press
                    end
                end
                if run == nil then
                    if (k ~= nil) then left[#left + 1] = k .. ' (' .. cmd .. (joined and '...' or '') .. ')' end
                elseif at[key] ~= nil then at[key][2] = run -- the later bind wins
                else
                    at[key] = { key, run }
                    out[#out + 1] = at[key]
                end
            end
        end
    end
    return out, left
end
return M

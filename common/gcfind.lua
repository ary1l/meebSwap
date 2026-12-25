-- Where each piece is: LuAshitacast looks through every slot of every gear bag for a swap's pieces, each time. This
-- remembers (in memory only) which slots hold which name, and looks only there. What it finds is checked live, with
-- LuAshitacast's own check (name, job, level, bag, augments). A piece that isn't where it was: the bags are looked
-- through again in that same swap. Anything it can't settle goes the old way, LuAshitacast's full search.
-- settings.FastSwaps = false: LuAshitacast's search every time.
local M = {}
local index, builtAt, dirty, staleAt = nil, -100, false, -100
M.Looks = 0 -- times the bags were looked through (/meeb perf)
local encoding = require('encoding')
local function inv() return AshitaCore:GetMemoryManager():GetInventory() end
local function res(id) return AshitaCore:GetResourceManager():GetItemById(id) end

local function build()
    index, builtAt, dirty = {}, os.clock(), false
    M.Looks = M.Looks + 1
    local I = inv()
    for _, bag in ipairs(gSettings.EquipBags) do
        if gData.GetContainerAvailable(bag) == true then
            for i = 1, gData.GetContainerMax(bag) do
                local it = I:GetContainerItem(bag, i)
                if (it ~= nil) and (it.Count > 0) and (it.Id > 0) then
                    local r = res(it.Id)
                    if (r ~= nil) and (bit.band(r.Flags, 0x800) ~= 0) then
                        local n = string.lower(encoding:ShiftJIS_To_UTF8(r.Name[1]))
                        local l = index[n]
                        if l == nil then l = {} index[n] = l end
                        l[#l + 1] = { bag, i, it.Id }
                    end
                end
            end
        end
    end
end
-- A bag, zone or job packet came in (gcruntime.lua): the next piece not found gets a fresh look at once, any other
-- swap one within 2 seconds (a new copy of a piece).
function M.Stale() dirty, staleAt = true, os.clock() end
-- The last look still tells which pieces no bag has: made within 2 seconds, or (for a minute) made a second or more
-- after the last bag packet, once the game had put that change in its bags.
local function sure()
    local age = os.clock() - builtAt
    return (not dirty) and ((age < 2) or ((age < 60) and ((builtAt - staleAt) >= 1)))
end
-- Is a piece of this name in an equip bag, by the last look.
function M.Has(name)
    if (index == nil) or (dirty and ((os.clock() - builtAt) >= 2)) then build() end
    if (index[string.lower(name)] == nil) and not sure() and ((os.clock() - builtAt) >= 2) then build() end
    return index[string.lower(name)] ~= nil
end

-- set: [slot] = LuAshitacast's item table.
-- 'on': it is all worn, nothing to send. true, places: { bag index, bag } for each slot's piece that is there to wear
-- and not worn yet. false: something isn't where it was, look again (never when final).
-- known: the bags were looked through a moment ago with no change since, so a piece no bag had isn't looked for again.
local function try(set, known, final)
    local worn, off, need, other = {}, {}, {}, false
    for s = 1, 16 do
        local cur, t = gEquip.GetCurrentEquip(s), set[s]
        local held = (gState.Encumbrance[s] == true) or (gState.Disabled[s] == true)
        if (t ~= nil) and (t.Index ~= nil) then other = true end -- 'remove', 'displaced'
        if cur.Item ~= nil then
            local match = (t ~= nil) and gEquip.CheckItemMatch(cur.Container, cur.Item, t)
            local at = (t ~= nil) and (match or held) and worn or off
            at[cur.Container * 256 + cur.Item.Index] = true
            if match then t = nil end
        end
        if (t ~= nil) and (t.Index == nil) and not held then need[#need + 1] = s end
    end
    if #need == 0 then return other or 'on', {} end
    local I, got, used = inv(), {}, {}
    for _, s in ipairs(need) do
        local t, moved = set[s], false
        for _, c in ipairs(index[t.Name] or {}) do
            local key = c[1] * 256 + c[2]
            if not worn[key] and not used[key] and (gData.GetContainerAvailable(c[1]) == true) then
                local it = I:GetContainerItem(c[1], c[2])
                if (it == nil) or (it.Count == 0) or (it.Id ~= c[3]) then moved = true
                elseif (it.Flags ~= 19) and (bit.band(res(it.Id).Slots, 2 ^ (s - 1)) ~= 0)
                    and gEquip.CheckItemMatch(c[1], it, t) then
                    got[s], used[key] = { it.Index, c[1] }, true
                    -- it's on in another slot and the bags changed since: is there a second copy now?
                    moved = moved or (off[key] and dirty)
                    break
                end
            end
        end
        if not final and (moved or ((got[s] == nil) and not known)) then return false end
    end
    return true, got
end
function M.Settle(set)
    gEquip.UpdateJobLevel()
    if (index == nil) or (dirty and ((os.clock() - builtAt) >= 2)) then build() end
    -- a piece in no bag (a set names gear you don't carry): a full look, only when the last one can't be trusted for it
    local r, got = try(set, sure(), false)
    if r == false then
        build()
        r, got = try(set, true, true)
    end
    return r, got
end

-- == HP order (settings.HPOrder): what adds the most max HP over the piece it takes off goes on first, so max HP never
-- dips below where the swap ends. HP: the game's own item text, and the copy's augments. Main, Sub, Range, Ammo keep
-- their order, ahead of the rest (after the pieces that add HP when the weapons themselves take HP off). A Priority
-- written in the job file (not 0) wins. ==
local base, copies, bundles, ranks = {}, {}, nil, nil
-- The HP a piece's text always gives; and whether it takes another slot ("Cannot equip headgear").
function M.TextHP(text)
    local low = string.lower(text)
    local cloak = (string.find(low, 'cannot%s+equip') ~= nil) or (string.find(low, 'unable%s+to%s+equip') ~= nil)
    text = string.gsub(text, '\226\136\146', '-')
    text = string.gsub(text, '[Cc]annot%s+[Ee]quip%s+%a+', ' ')
    text = ' ' .. string.gsub(text, 'Unity%s+Ranking:%s*(HP%+%d+)', '%1') .. ' ' -- its least, whatever the rank
    -- from the first condition on, nothing counts: Latent effect, Set:, Pet:, Daytime:, Unity Ranking:...
    local cut = #text + 1
    for at, word in string.gmatch(text, '()(%u[%a\' %.%(%)]*):') do
        word = string.match(word, '(%S+)$')
        if (word ~= 'DEF') and (word ~= 'DMG') and (word ~= 'Delay') and (word ~= 'delay') then cut = at break end
    end
    text = string.sub(text, 1, math.min(cut, string.find(text, 'Latent') or cut) - 1)
    local hp = 0
    for sign, n, after in string.gmatch(text, '%f[%w]HP([%+%-])(%d+)(.)') do
        if after ~= '%' then hp = hp + tonumber(sign .. n) end
    end
    for n, from in string.gmatch(text, '[Cc]onverts%s+(%d+)%s+(%a)P%s+to%s+%aP') do
        hp = hp + ((from == 'M') and tonumber(n) or -tonumber(n))
    end
    return hp, cloak
end
local function augHP(item)
    local hp = 0
    local a = gData.GetAugment(item)
    for _, v in pairs((type(a) == 'table') and a.Augs or {}) do
        hp = hp + (tonumber(string.match(tostring((type(v) == 'table') and v.String or v), '^HP([%+%-]%d+)$')) or 0)
    end
    local lo, kind = string.byte(item.Extra, 1, 2)
    if ((lo == 2) or (lo == 3)) and (kind == 131) then -- ranked (Odyssey, Dynamis): kept only for bundles with HP
        if bundles == nil then
            bundles, ranks = {}, gFunc.LoadFile('common\\gcaugments.lua').Rank
            for id, effects in pairs(gFunc.LoadFile('common\\gcaugmentdata.lua') or {}) do
                for _, e in ipairs(effects) do
                    for _, f in ipairs(e[1]) do if f == 'HP+%d' then bundles[id] = effects end end
                end
            end
        end
        local r = ranks.Read(item.Extra, bundles)
        for _, v in ipairs((r ~= nil) and r.augs or {}) do hp = hp + (tonumber(string.match(v, '^HP([%+%-]%d+)$')) or 0) end
    end
    return hp
end
function M.HP(item)
    local b = base[item.Id]
    if b == nil then
        local r = res(item.Id)
        b = { M.TextHP(((r ~= nil) and (r.Description ~= nil) and (type(r.Description[1]) == 'string')) and r.Description[1] or '') }
        base[item.Id], copies[item.Id] = b, {}
    end
    if (type(item.Extra) ~= 'string') or (#item.Extra < 12) then return b[1], b[2] end
    local lo = string.byte(item.Extra, 1)
    if (lo ~= 2) and (lo ~= 3) then return b[1], b[2] end -- no augments
    local key = string.sub(item.Extra, 1, 12)
    local mine = copies[item.Id]
    if mine[key] == nil then
        local ok, hp = pcall(augHP, item)
        mine[key] = ok and hp or 0
    end
    return b[1] + mine[key], b[2]
end
-- got: Settle's places. Sets each piece's Priority, always under 1 and over -1: a Priority of 1 or more in the job file
-- stays ahead, a negative one and 'remove' stay behind. A cloak or the like in the swap: the order stays as it was.
function M.Order(set, got)
    local I, gain, weapons, any = inv(), {}, 0, false
    for s, g in pairs(got) do
        local cur = gEquip.GetCurrentEquip(s).Item
        local hp, cloak = M.HP(I:GetContainerItem(g[2], g[1]))
        local old, wasCloak = 0, false
        if cur ~= nil then old, wasCloak = M.HP(cur) end
        if cloak or wasCloak then return end
        gain[s] = hp - old
        any = any or (gain[s] ~= 0)
        if s <= 4 then weapons = weapons + gain[s] end
    end
    if not any then return end
    for s, t in pairs(set) do
        if t.Priority == 0 then
            if s > 4 then t.Priority = (gain[s] or 0) / 10000
            else t.Priority = (weapons < 0) and ((5 - s) / 100000) or (1 - s / 10) end
        end
    end
end
return M

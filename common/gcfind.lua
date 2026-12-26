-- Where each piece is: LuAshitacast looks through every slot of every gear bag for a swap's pieces, each time. This
-- remembers (in memory only) which slots hold which name, and looks only there; a packet about one slot has only that
-- slot read again. What it finds is checked live, with
-- LuAshitacast's own check (name, job, level, bag, augments). A piece that isn't where it was: the bags are looked
-- through again in that same swap. Anything it can't settle goes the old way, LuAshitacast's full search.
-- settings.FastSwaps = false: LuAshitacast's search every time.
local M = {}
local index, builtAt, dirty, staleAt = nil, -100, false, -100
M.Looks = 0 -- times the bags were looked through (/meeb perf)
-- index: name -> its places { bag, bag slot, item id }, in the order LuAshitacast looks. at: a place's key -> its item id.
local at, rank = {}, {}
local open, openAt = {}, -100 -- each bag's size as last looked (0: can't be used), and when
local touched, soft = {}, false -- places a packet named -> when; a bag packet since the last full look
local encoding = require('encoding')
local function inv() return AshitaCore:GetMemoryManager():GetInventory() end
local function res(id) return AshitaCore:GetResourceManager():GetItemById(id) end
local names = {} -- item id -> the name sets use, false: not gear. The game's own data, the same all session.
local function nameOf(id)
    local n = names[id]
    if n == nil then
        local r = res(id)
        n = (r ~= nil) and (bit.band(r.Flags, 0x800) ~= 0) and string.lower(encoding:ShiftJIS_To_UTF8(r.Name[1])) or false
        names[id] = n
    end
    return n
end

local function size(bag) return (gData.GetContainerAvailable(bag) == true) and gData.GetContainerMax(bag) or 0 end
local function build()
    index, builtAt, dirty, at, rank, touched, soft = {}, os.clock(), false, {}, {}, touched, false
    M.Looks = M.Looks + 1
    open, openAt = {}, builtAt
    local I = inv()
    for order, bag in ipairs(gSettings.EquipBags) do
        rank[bag] = rank[bag] or order
        open[bag] = size(bag)
        for i = 1, open[bag] do
            local it = I:GetContainerItem(bag, i)
            if (it ~= nil) and (it.Count > 0) and (it.Id > 0) then
                local n = nameOf(it.Id)
                if n then
                    local l = index[n]
                    if l == nil then l = {} index[n] = l end
                    l[#l + 1] = { bag, i, it.Id }
                    at[bag * 256 + i] = it.Id
                end
            end
        end
    end
end
-- Once a second: a bag that opened, closed or changed size since the list was made (a Wardrobe just after login)?
local function reopened()
    if (os.clock() - openAt) < 1 then return false end
    openAt = os.clock()
    for _, bag in ipairs(gSettings.EquipBags) do if size(bag) ~= open[bag] then return true end end
    return false
end
-- One place read again: what it holds now goes in, what it held comes out.
local function reread(key)
    local bag, i = math.floor(key / 256), key % 256
    if rank[bag] == nil then return end -- not a gear bag
    local id = nil
    if gData.GetContainerAvailable(bag) == true then
        local it = inv():GetContainerItem(bag, i)
        if (it ~= nil) and (it.Count > 0) and (it.Id > 0) and nameOf(it.Id) then id = it.Id end
    end
    local old = at[key]
    if id == old then return end
    if old ~= nil then
        local l = index[nameOf(old)] or {}
        for n = #l, 1, -1 do if (l[n][1] == bag) and (l[n][2] == i) then table.remove(l, n) end end
    end
    at[key] = id
    if id == nil then return end
    local name = nameOf(id)
    local l = index[name]
    if l == nil then l = {} index[name] = l end
    local n = 1
    while (l[n] ~= nil) and ((rank[l[n][1]] < rank[bag]) or ((l[n][1] == bag) and (l[n][2] < i))) do n = n + 1 end
    table.insert(l, n, { bag, i, id })
end
-- The list up to date: a full look when it needs one, else only the places packets named. The game takes a packet in
-- after we see it, so a place is read again until its packet is a second old.
local function refresh()
    if (index == nil) or (dirty and ((os.clock() - builtAt) >= 2)) or reopened() then build() end
    if next(touched) == nil then return end
    local now = os.clock()
    for key, t in pairs(touched) do
        reread(key)
        if (now - t) > 1 then touched[key] = nil end
    end
end
-- Bag packets (gcruntime.lua). bag, slot: one place changed (0x01E, 0x01F, 0x020), only it is read again. No place: a
-- zone or the bags' sizes changed, the next piece not found gets a fresh look at once, any other swap one within 2
-- seconds. bag == false: the game says the bags are whole again (0x01D), every place was named already.
function M.Stale(bag, slot)
    if bag == nil then dirty, staleAt = true, os.clock() return end
    soft = true
    if bag then touched[bag * 256 + slot] = os.clock() end
end
-- The list still tells which pieces no bag has: looked through within 2 seconds, or (for a minute) no named place still
-- to be read again, and made a second or more after a zone, once the game had put that change in its bags.
local function sure()
    local age = os.clock() - builtAt
    return (not dirty) and ((age < 2) or ((age < 60) and (next(touched) == nil) and ((builtAt - staleAt) >= 1)))
end
-- Is a piece of this name in an equip bag, by the list.
function M.Has(name)
    refresh()
    name = string.lower(name)
    if (next(index[name] or {}) == nil) and not sure() and ((os.clock() - builtAt) >= 2) then build() end
    return next(index[name] or {}) ~= nil
end
-- The first copy of a piece you carry, and how many, by its name in small letters. nil: not in the list.
function M.Carried(name)
    if dirty then return nil end
    refresh()
    local I, first, count = inv(), nil, 0
    for _, c in ipairs(index[name] or {}) do
        local it = (gData.GetContainerAvailable(c[1]) == true) and I:GetContainerItem(c[1], c[2]) or nil
        if (it ~= nil) and (it.Id == c[3]) and (it.Count > 0) then first, count = first or it, count + it.Count end
    end
    return first, count
end

-- LuAshitacast's own check (gEquip.CheckItemMatch), its answer kept per item id and name: for a set piece that names no
-- augment or bag it hangs on those, your job and your level alone (equip.lua CheckResource).
local known_, knownFor = {}, nil
local function jobs()
    local p = AshitaCore:GetMemoryManager():GetPlayer()
    local key = p:GetMainJob() * 256 + p:GetMainJobLevel()
        + (p:GetJobLevel(p:GetMainJob()) + (gSettings.AllowSyncEquip and 256 or 0)) * 65536
    if key ~= knownFor then known_, knownFor = {}, key end
end
local function matches(bag, it, t)
    if (t.Augment ~= nil) or (t.Bag ~= nil) or (t.AugPath ~= nil) or (t.AugRank ~= nil) or (t.AugTrial ~= nil)
        or (t.Name == nil) or (it.Id == 0) then
        return gEquip.CheckItemMatch(bag, it, t)
    end
    local by = known_[it.Id]
    if by == nil then by = {} known_[it.Id] = by end
    local r = by[t.Name]
    if r == nil then r = gEquip.CheckItemMatch(bag, it, t) by[t.Name] = r end
    return r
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
            local match = (t ~= nil) and matches(cur.Container, cur.Item, t)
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
                    and matches(c[1], it, t) then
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
    jobs()
    refresh()
    -- a piece in no bag (a set names gear you don't carry): a full look, only when the list can't be trusted for it
    local r, got = try(set, sure(), false)
    if r == false then
        build()
        r, got = try(set, true, true)
    end
    -- nothing to put on: a good moment for a full look after the bags changed, every 10 seconds at most
    if (r == 'on') and soft and ((os.clock() - builtAt) >= 10) then build() end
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

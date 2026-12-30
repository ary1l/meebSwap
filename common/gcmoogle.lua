-- Get gear and Pack without Thorny's Packer plugin or Porter addon: MeebSwap does both itself.
--   Get gear: by a Porter Moogle, this job's pieces you don't own come off your storage slips first (Unpack); then
--     the pieces this job uses are moved out of your other bags (Satchel, Sack, Case; Safe, Storage, Locker, Safe 2
--     where in reach) into your gear bags, the first with room (settings.GearBags, in order: Wardrobe 1-8, then
--     Inventory). Gear there this job doesn't use goes out to settings.PutAwayBags (Satchel, Sack, Case, Safe,
--     Safe 2 by default, in order) only when there is no room. Nothing goes to a bag not in those lists.
--   Pack: by a Porter Moogle, the gear this job does not use that one of your slips can hold goes onto that slip.
--   Slips: the moogle takes a slip from Inventory only, so one in another bag comes to Inventory for its trade. When the
--     run ends it goes back to the bag it came from (dev 12-26), else to Case, Satchel or Sack, the first with room;
--     sooner when Inventory runs low. A slip that was in Inventory already stays there. A run that stops early (you walk
--     off, zone, change job) puts them back too. The next run finds them in any bag you can open.
-- Gear only, with one exception: an item with no equip slot (its resource Slots is 0) is never traded or stored, and
-- moves only as a supply: one named in a Packer list (everyone's, this character's or this job's: gcpackerlist.Merged)
-- comes into Inventory, whole stacks from your other bags, until Inventory holds the count asked (food, Remedies,
-- Silent Oil...). Nothing is ever moved out of Inventory that isn't gear. Stacks are never split or merged (a stack,
-- ammo or a supply, moves whole). Never touched either: an item whose Flags is not 0 (worn 5, linkshell
-- 19, bazaar 25...), and linkshells, linkpearls and pearlsacks by name. Every loop is bounded: a trade or menu answer
-- is sent M.TRIES times at most, a slip the moogle took nothing from is not traded again, and a run trades M.ROUNDS
-- times at most per step. The list: every set's gear plus profile.Packer, built as
-- LuAshitacast's integration.lua CreateOrderStruct does (MIT, ThornyFFXI) so a job file reads the same as /lac gear.
--
-- The moogle (from Thorny's Porter addon, MIT, ThornyFFXI: pack.lua, unpack.lua, data.lua; packet layouts checked
-- against atom0s' XiPackets):
--   - trade: outgoing 0x036 GP_CLI_ITEM_TRANSFER (UniqueNo u32 @4, ItemNumTbl u32[10] @8, PropertyItemIndexTbl
--     u8[10] @0x30, ActIndex u16 @0x3A, ItemNum u8 @0x3C; 0x40 bytes), from Inventory only, 8 items at most.
--   - the moogle's menu: incoming 0x034 GP_SERV_EVENTNUM (UniqueNo @4, num[8] @8, ActIndex @0x28, EventNum @0x2A,
--     EventPara @0x2C: the menu id below). It is blocked, so no menu opens. For a slip traded to take items off, num[0..5]
--     (@8, 192 bits) are the items on it and the byte @0x24 is the slip's number - 1.
--   - incoming 0x05C GP_SERV_PENDINGNUM (num[8] @4): the menu after an item is taken off (items bits @4, slip item id
--     u16 @0x1C).
--   - answers: outgoing 0x05B GP_CLI_EVENTEND (UniqueNo @4, EndPara u32 @8, ActIndex @0x0C, Mode u16 @0x0E,
--     EventNum @0x10, EventPara @0x12). Take an item off: Mode 1, EndPara = its place in the menu's list. Store what
--     was traded: Mode 0, EndPara 0. Leave: Mode 0, EndPara 0x40000000 (the client's own cancel value).
--   - in a menu, your entity status is 4 (an event); out of it, not.
-- Bag moves go through gcmove.lua (0x029, paced and confirmed one at a time).
local M = {}

M.RETRY = 6         -- s: a trade or menu answer not answered is sent again (Porter's RetryDelay)
M.TRIES = 3         -- sends of one trade or answer before the run stops
M.MOVE_TIMEOUT = 120 -- s for gcmove to finish one batch
M.SETTLE = 2        -- s after the moogle's event ends before bag moves start (dev 12-24: the first 3 moves
                    -- right after the last slip came back 'not moved'; inferred: sent while the server still held the event)
M.SETTLE_MAX = 20   -- s: still in an event after this, the moves go anyway (gcmove waits per leg too)
M.LOW = 3           -- free Inventory slots: with fewer, slips not in use go back before the run is over
M.SLIP_BAGS = { 7, 5, 6 } -- Case, Satchel, Sack: where a slip goes when its own bag is full or out of reach
M.BACK_WAIT = 60    -- s: after a zone, how long to wait for your bags to be read again before leaving the slips
M.CLOSE_GAP = 2     -- s between answers that close a menu a stopped run left open (you walked off: dev 12-28)
M.CLOSE_TRIES = 60  -- of those, at most while the moogle is out of reach (coming near it starts them again)
M.LATE = 10         -- s: a trade's menu that comes after its run stopped is still ours, and is closed
M.ROUNDS = 60       -- trades in one run at most (a guard: each stores up to 7 or takes off one slip's pieces)

-- Menu ids by zone (Porter pack.lua / unpack.lua MenuIdByZone; Windower PorterPacker has the same, one apart).
M.STORE_MENU = { [26] = 620, [50] = 958, [53] = 329, [80] = 660, [87] = 602, [94] = 524, [231] = 873, [235] = 546,
    [240] = 869, [245] = 10105, [247] = 137, [248] = 1138, [249] = 337, [250] = 308, [252] = 245, [256] = 42,
    [279] = 12, [280] = 801, [298] = 12 }
M.TAKE_MENU = { [26] = 621, [50] = 959, [53] = 330, [80] = 661, [87] = 603, [94] = 525, [231] = 874, [235] = 547,
    [240] = 870, [245] = 10106, [247] = 138, [248] = 1139, [249] = 338, [250] = 309, [252] = 246, [256] = 43,
    [279] = 13, [280] = 802, [298] = 13 }
M.SLIP_IDS = {}
for i = 1, 33 do M.SLIP_IDS[i] = 29311 + i end -- Storage Slip 01..33: 29312..29344
local RELIC_SLIPS = { [29324] = true, [29328] = true, [29329] = true, [29337] = true, [29338] = true }
M.EQUIP_BAGS = { 0, 8, 10, 11, 12, 13, 14, 15, 16 }  -- Inventory and the Wardrobes
M.WARDROBES = { 8, 10, 11, 12, 13, 14, 15, 16 }
M.STORE_BAGS = { 5, 6, 7, 1, 9 }                     -- Satchel, Sack, Case, Safe, Safe 2 (PutAwayBags' default)
M.ALL_BAGS = { 0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 } -- not Temporary (3)
local KEYWORDS = { displaced = true, remove = true, ignore = true }
-- Bag names for the GearBags / PutAwayBags settings (any case, spaces ignored), by id.
M.BAG_IDS = { inventory = 0, safe = 1, mogsafe = 1, storage = 2, locker = 4, satchel = 5, sack = 6, case = 7,
    wardrobe = 8, wardrobe1 = 8, safe2 = 9, mogsafe2 = 9, wardrobe2 = 10, wardrobe3 = 11, wardrobe4 = 12,
    wardrobe5 = 13, wardrobe6 = 14, wardrobe7 = 15, wardrobe8 = 16 }
M.GEAR_BAGS = { 8, 10, 11, 12, 13, 14, 15, 16, 0 } -- defaults: the Wardrobes in order, then Inventory
-- Bags as the settings name them, in order: ids and what was refused. equip: only Inventory and the Wardrobes (gear
-- you can wear); else only the storage bags (never Inventory or a Wardrobe).
function M.Bags(list, equip, default)
    if type(list) ~= 'table' then return default, {} end
    local out, bad, seen = {}, {}, {}
    for _, v in ipairs(list) do
        local id = (type(v) == 'number') and v or M.BAG_IDS[string.gsub(string.lower(tostring(v)), '%s', '')]
        local isEquip = false
        for _, b in ipairs(M.EQUIP_BAGS) do if b == id then isEquip = true end end
        if (id == nil) or (id == 3) or (id < 0) or (id > 16) or (isEquip ~= equip) then
            bad[#bad + 1] = tostring(v)
        elseif not seen[id] then
            seen[id], out[#out + 1] = true, id
        end
    end
    return out, bad
end
local NEVER = { linkshell = true, linkpearl = true, pearlsack = true }
-- An item MeebSwap may move: gear, in no use (Flags 0: not worn, in a bazaar or an equipped linkshell), not a
-- linkshell / linkpearl / pearlsack.
function M.Movable(c) return c.gear and (c.flags == 0) and not NEVER[c.lname] end

-- == The list (LAC integration.lua CreateOrder / CombineItems / IntegrateItems) ==
local function order_of(item, supply)
    if type(item) == 'string' then
        if KEYWORDS[string.lower(item)] then return nil end
        return { name = string.lower(item), qty = 1, augs = {}, supply = supply }
    end
    if (type(item) ~= 'table') or (type(item.Name) ~= 'string') or KEYWORDS[string.lower(item.Name)] then
        return nil
    end
    local o = { name = string.lower(item.Name), augs = {}, supply = supply }
    local q = item.Quantity
    if q == 'all' then o.qty = -1 elseif type(q) == 'number' then o.qty, o.numbered = math.floor(q), true else o.qty = 1 end
    if type(item.AugPath) == 'string' then o.path = string.upper(item.AugPath) end
    if type(item.AugRank) == 'number' then o.rank = item.AugRank end
    if type(item.AugTrial) == 'number' then o.trial = item.AugTrial end
    if type(item.Augment) == 'table' then
        for k, v in ipairs(item.Augment) do o.augs[k] = (string.gsub(v, '"', "'")) end
    elseif type(item.Augment) == 'string' then
        o.augs[1] = (string.gsub(item.Augment, '"', "'"))
    end
    return o
end
local function same(a, b)
    if (a.name ~= b.name) or (a.path ~= b.path) or (a.rank ~= b.rank) or (a.trial ~= b.trial) then return false end
    if #a.augs ~= #b.augs then return false end
    for i = 1, #a.augs do if a.augs[i] ~= b.augs[i] then return false end end
    return true
end
local function integrate(base, orders)
    for _, o in ipairs(orders) do
        local found = false
        for _, v in ipairs(base) do
            if same(o, v) then
                if (o.qty == -1) or (v.qty == -1) then v.qty = -1 elseif o.qty > v.qty then v.qty = o.qty end
                v.supply, v.numbered = v.supply or o.supply, v.numbered or o.numbered
                found = true
            end
        end
        if not found then base[#base + 1] = o end
    end
end
-- sets: profile.Sets; packer: profile.Packer (gcinclude.FillPacker's: the three Packer lists and MeebSwap's own;
-- its orders are .supply: a non-gear one is kept in Inventory). Each set counts its own copies (two of a ring:
-- 2); across sets the larger count wins.
function M.Orders(sets, packer)
    local all = {}
    for _, set in pairs((type(sets) == 'table') and sets or {}) do
        if type(set) == 'table' then
            local mine = {}
            for _, equip in pairs(set) do
                local o = order_of(equip)
                if o ~= nil then
                    local hit = false
                    for _, v in ipairs(mine) do
                        if same(o, v) then
                            if (o.qty == -1) or (v.qty == -1) then v.qty = -1 else v.qty = v.qty + o.qty end
                            hit = true
                            break
                        end
                    end
                    if not hit then mine[#mine + 1] = o end
                end
            end
            integrate(all, mine)
        end
    end
    for _, item in pairs((type(packer) == 'table') and packer or {}) do
        local o = order_of(item, true)
        if o ~= nil then integrate(all, { o }) end
    end
    return all
end

-- Does an owned copy fit an order? c: { lname, aug = { path, rank, augs } or nil } (aug read only when asked for).
function M.Fits(o, c, augOf)
    if o.name ~= c.lname then return false end
    if (o.path == nil) and (o.rank == nil) and (#o.augs == 0) then return true end
    local a = augOf(c)
    if a == nil then return false end
    if (o.path ~= nil) and (string.upper(tostring(a.path or '')) ~= o.path) then return false end
    if (o.rank ~= nil) and (a.rank ~= o.rank) then return false end
    for _, want in ipairs(o.augs) do
        local hit = false
        for _, have in ipairs(a.augs or {}) do if have == want then hit = true; break end end
        if not hit then return false end
    end
    return true
end

-- == Slips ==
local slipIndex = nil -- item id -> { slip item id, bit index (1-based) }
function M.SlipOf(slips, id)
    if slipIndex == nil then
        slipIndex = {}
        for _, sid in ipairs(M.SLIP_IDS) do
            for i, iid in ipairs(slips[sid] or {}) do
                if (iid ~= 0) and (slipIndex[iid] == nil) then slipIndex[iid] = { sid, i } end
            end
        end
    end
    local s = slipIndex[id]
    if s == nil then return nil end
    return s[1], s[2]
end
-- Bit n (1-based) of a byte string, low bit first, from byte `from` (1-based).
function M.Bit(data, from, n)
    local byte = string.byte(data, from + math.floor((n - 1) / 8))
    if byte == nil then return false end
    return math.floor(byte / 2 ^ ((n - 1) % 8)) % 2 == 1
end
-- The item ids a slip's bits say are on it, in menu order (bit order).
function M.OnSlip(slips, sid, data, from)
    local out = {}
    for i, iid in ipairs(slips[sid] or {}) do
        if (iid ~= 0) and M.Bit(data, from, i) then out[#out + 1] = iid end
    end
    return out
end
-- Can this copy go on its slip? (Porter data.lua CheckAugment.) bits(extraTable, offset, count): ashita.bits.unpack_be.
function M.CanSlip(sid, extra, bits)
    if type(extra) ~= 'string' then return true end
    local t = { string.byte(extra, 1, -1) }
    local augType, augFlag = t[1] or 0, t[2] or 0
    local maxAugs = 5
    if math.floor(augFlag / 0x40) % 2 == 1 then -- Magian: an unfinished trial can't be stored
        maxAugs = 4
        if (bits(t, 80, 15) ~= 0) and (bits(t, 95, 1) == 0) then return false end
    end
    local augmented = (augType == 2) or (augType == 3)
    if sid == 29313 then return not augmented end -- Storage Slip 02: never augmented
    if RELIC_SLIPS[sid] then -- relic slips: only augmented copies
        if not augmented then return false end
        for i = 1, maxAugs do if bits(t, 16 * i, 11) > 0 then return true end end
        return false
    end
    return true
end

-- == Packets ==
local function u32(n) return { n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256 } end
local function u16(n) return { n % 256, math.floor(n / 256) % 256 } end
local function put(t, at, bytes) for i, b in ipairs(bytes) do t[at + i] = b end end -- at: 0-based offset
-- 0x036: up to 8 { index, count } from Inventory.
function M.TradePacket(npcId, npcIndex, items)
    local p = {}
    for i = 1, 0x40 do p[i] = 0 end
    put(p, 0, { 0x36, 0x20, 0, 0 }) -- id 0x036, size 0x40 / 4 = 0x10 dwords in the top 7 bits
    put(p, 4, u32(npcId))
    for i, it in ipairs(items) do
        put(p, 8 + (i - 1) * 4, u32(it.count))
        p[0x30 + i] = it.index
    end
    put(p, 0x3A, u16(npcIndex))
    p[0x3C + 1] = #items
    return p
end
-- 0x05B: mode 1 (take an item off) or 0 (end).
function M.MenuPacket(npcId, npcIndex, endPara, mode, zone, menu)
    local p = {}
    for i = 1, 0x14 do p[i] = 0 end
    put(p, 0, { 0x5B, 0x0A, 0, 0 }) -- size 0x14 / 4 = 5 dwords
    put(p, 4, u32(npcId))
    put(p, 8, u32(endPara))
    put(p, 0x0C, u16(npcIndex))
    put(p, 0x0E, u16(mode))
    put(p, 0x10, u16(zone))
    put(p, 0x12, u16(menu))
    return p
end
M.LEAVE = 0x40000000
local function struct_u16(data, at) -- little-endian, at: 0-based
    local a, b = string.byte(data, at + 1, at + 2)
    return (a or 0) + (b or 0) * 256
end
local function struct_u32(data, at)
    local a, b, c, d = string.byte(data, at + 1, at + 4)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end

-- == The runner ==
-- g: the game (M.Game below, or a fake): scan() -> { { bag, index, id, count, flags, extra, lname, gear } },
--   available(bag), free(bag), move(pieces, to) (gcmove.Move), moving() (gcmove.Busy), porter() -> index, id or nil,
--   status() (your entity status), zone(), send(id, bytes), now(), keep (a table for the open menu, kept over a job change; nil: this runner's own), slips (gcslips), bits, augOf(copy),
--   ids(lname) -> item ids with that name that a slip holds, nameOf(id), say(text), err(text), listen(bool),
--   homes() -> { [slip id] = the bag it came from }, kept over a job change for this character (nil: this runner's own),
--   packExclude() -> item names Pack never stores (settings.PackExclude; nil: none), bagName(bag).
-- orders(): M.Orders of the loaded job file (read when a run starts).
function M.New(g, orders)
    local r = {}
    local run = nil -- { label, steps = { 'unpack' | 'fill' | 'pack' }, step, st, ... }
    local ownHomes = {}
    local function homes() return (g.homes ~= nil) and g.homes() or ownHomes end
    -- slips on their way back: tries by slip, where each was sent, where each landed; idle: when a run that
    -- stopped early began to wait to put them back (nil: nothing to do), at: when it looks next
    local back = { tries = {}, to = {}, landed = {} }
    -- The moogle's event as we know it. The game never sees its menu (blocked), so only our answer ends it: until it's over
    -- the server lets you walk but do nothing else. open: { npcId, npcIndex, menuId, zone, at, seen (your status said
    -- event), ended (when an answer that ends it was sent), storing }; kept over a job file's load (g.keep). sent: a trade not
    -- answered yet. bye: a run you walked away from, its line said once the menu is closed.
    -- (dev 12-28: walked away in the middle of Pack and got stuck. The leave was only sent with the moogle in reach.)
    local keep = g.keep or {}
    local sent, bye = nil, nil
    local lastMenu = nil -- the last moogle menu answered (r.Reset, when nothing is known to be open)
    local function answer(m, para)
        g.send(0x5B, M.MenuPacket(m.npcId, m.npcIndex, para, 0, m.zone, m.menuId))
        m.ended = g.now()
    end
    -- over: your status went to event and back, or an end was sent and the status never said event, or you zoned
    local function track(now)
        local m = keep.open
        if m == nil then return end
        local z, ev = g.zone(), g.status() == 4
        if ev then m.seen = true end
        if ((z ~= m.zone) and (z ~= 0)) or (m.seen and not ev) or ((not m.seen) and (m.ended ~= nil) and (now - m.ended > M.RETRY)) then
            keep.open = nil
        end
    end
    -- Close what a run left open: at once, then every CLOSE_GAP until it's over. What was traded to store is stored first (as
    -- the run would have), then plainly left: the pieces stay with you then, nothing is lost either way.
    local function close_menu(now, leave)
        local m = keep.open
        if m == nil then return false end
        if (m.closeAt ~= nil) and (now < m.closeAt) then return true end
        local npc = g.porter()
        local near = (npc ~= nil) and (npc.index == m.npcIndex)
        if near and not m.near then m.closes = 0 end
        m.near, m.closes, m.closeAt = near, (m.closes or 0) + 1, now + M.CLOSE_GAP
        if m.closes <= M.CLOSE_TRIES then answer(m, (m.storing and (not leave) and (m.closes == 1)) and 0 or M.LEAVE) end
        if (m.closes == 4) and not m.told then
            m.told = true
            g.err((m.label or 'Pack') .. ': the Porter Moogle still holds you in its menu, so you can\'t do anything. Walk back to it: '
                .. 'it lets you go by itself.')
        end
        return true
    end

    local function stop(why, bad, cut)
        if run == nil then return end
        local label = run.label
        -- cut short by the game (you walked off or zoned), not by you: what came off your slips so far still goes to your
        -- Wardrobes once it's quiet (r.Tick), as the slips go home
        local fill = false
        for _, s in ipairs(run.steps) do if (s == 'fill') or (s == 'tidy') then fill = s end end
        back.fill = cut and fill and { label = label, step = fill } or nil
        if back.fill ~= nil then back.tries, back.landed, back.idle, back.at = {}, {}, g.now(), g.now() + M.SETTLE end
        if not run.slipsDone and (next(homes()) ~= nil) then -- stopped early: the slips go back once it's quiet (r.Tick)
            back.tries, back.landed, back.idle, back.at = {}, {}, g.now(), g.now() + M.SETTLE
        end
        if keep.open ~= nil then -- never leave you in the moogle's (blocked, unseen) menu, however far it is now
            keep.open.label, keep.open.closeAt = label, nil
            close_menu(g.now(), not cut)
        end
        bye = cut and { run = run, why = why, at = g.now() + 1 } or nil
        run = nil
        g.listen(false)
        if (why ~= nil) and not cut then
            if bad then g.err(label .. ': ' .. why) else g.say(label .. ': ' .. why) end
        end
    end
    local function owned_anywhere(items, id)
        for _, c in ipairs(items) do if c.id == id then return true end end
        return false
    end

    -- Copies each order keeps: the best ones first (already in an equip bag), never one copy for two orders.
    local function claim(items, list)
        local used, plan = {}, {}
        for _, o in ipairs(list) do
            local have, extra = {}, {}
            for _, c in ipairs(items) do
                if (not used[c]) and c.gear and (not NEVER[c.lname]) and M.Fits(o, c, g.augOf) then
                    local eq = false
                    for _, b in ipairs(M.EQUIP_BAGS) do if c.bag == b then eq = true end end
                    if eq then have[#have + 1] = c else extra[#extra + 1] = c end
                end
            end
            local n = 0
            for _, c in ipairs(have) do
                if (o.qty ~= -1) and (n >= o.qty) then break end
                used[c], n = true, n + c.count
            end
            for _, c in ipairs(extra) do
                if (o.qty ~= -1) and (n >= o.qty) then break end
                if g.available(c.bag) and M.Movable(c) and not (run.closed or {})[c.bag] then
                    used[c], n = true, n + c.count
                    plan[#plan + 1] = c
                end
            end
        end
        return used, plan
    end
    local function names(list)
        local t = {}
        for _, o in ipairs(list) do t[o.name] = true end
        return t
    end

    -- == Fill: this job's gear into the Wardrobes ==
    -- mid: slips still have pieces to come off, and this fill only makes Inventory room for them: Inventory's gear goes
    -- to your gear bags, nothing comes in. run.short is this plan's own (dev 12-26: a stack left out while Inventory was
    -- full for a moment was still counted at the end, after a later fill had brought it).
    local function fill_plan(mid)
        local items, list = g.scan(), run.orders
        local used, fetch = claim(items, list)
        local free = {}
        local closed = run.closed or {} -- bags the server refused in this run: nothing more goes in or out (dev 12-30)
        for _, b in ipairs(M.ALL_BAGS) do free[b] = (g.available(b) and (not closed[b]) and not run.halt) and g.free(b) or 0 end
        local moves = {} -- { copy, to }, in order
        run.stayFull, run.stayUnused, run.stayHeld, run.short = {}, {}, {}, {}
        local mine = {} -- listed gear in Inventory: goes to a Wardrobe (keeps Inventory free)
        for _, c in ipairs(items) do if used[c] and (c.bag == 0) and M.Movable(c) then mine[#mine + 1] = c end end
        -- worn from Inventory, or in your bazaar: before 12-27 skipped without a word (dev: DNC pieces stayed in Inventory
        -- with room in Wardrobe 5). Idle, armor comes off, moves and is worn again; not while you fight, and never a
        -- weapon, shield, ranged weapon or ammo (your TP).
        local idle = g.status() == 0
        for _, c in ipairs(mid and {} or items) do
            if used[c] and (c.bag == 0) and c.gear and (c.flags ~= 0) and not NEVER[c.lname] then
                if (c.flags == 5) and idle and (c.weapon == false) then mine[#mine + 1] = c
                else run.stayHeld[#run.stayHeld + 1] = c end
            end
        end
        if mid then fetch = {} end
        local need = #fetch -- pieces that need a gear bag's room (gear in Inventory can stay)
        local gearBags, putBags = run.gearBags, run.putBags
        local room = 0
        for _, b in ipairs(gearBags) do if b ~= 0 then room = room + free[b] end end
        local function target(c) -- the first of your gear bags with room (gear in Inventory stays there unless a bag
            for _, b in ipairs(gearBags) do -- before Inventory has room)
                if b == c.bag then return nil end
                if free[b] > 0 then return b end
            end
            return nil
        end
        local function go(c, to)
            moves[#moves + 1] = { c, to }
            free[to], free[c.bag] = free[to] - 1, free[c.bag] + 1
        end
        -- Inventory's gear first: each piece that leaves makes the room the rest needs
        local rest = {}
        for _, c in ipairs(mine) do
            local to = target(c)
            if to ~= nil then go(c, to) else rest[#rest + 1] = c end
        end
        -- no room: gear in the Wardrobes no order names goes out to a storage bag, as much as is needed
        -- (a move between two bags that aren't Inventory goes through it: gcmove; it needs one free Inventory slot)
        if (room < need) and (free[0] > 0) then
            local keep = names(list)
            for _, c in ipairs(items) do
                if room >= need then break end
                local inGearBag = false -- only your gear bags are made room in (never Inventory)
                for _, b in ipairs(gearBags) do if (b ~= 0) and (c.bag == b) and not closed[b] then inGearBag = true end end
                if inGearBag and M.Movable(c) and (not keep[c.lname]) then
                    for _, b in ipairs(putBags) do
                        if free[b] > 0 then
                            moves[#moves + 1] = { c, b }
                            free[b], free[c.bag], room = free[b] - 1, free[c.bag] + 1, room + 1
                            break
                        end
                    end
                end
            end
        end
        for _, c in ipairs(rest) do
            local to = target(c)
            if to ~= nil then go(c, to)
            else run.stayFull[#run.stayFull + 1] = c end -- no room before Inventory in your gear bags (said, dev 12-24:
        end                                              -- "10 off your slips" but 7 moved)
        -- then your other bags' gear that goes to a Wardrobe (through Inventory, so before anything fills it up)
        rest = {}
        for _, c in ipairs(fetch) do
            local to = target(c)
            if (to ~= nil) and (to ~= 0) and (free[0] > 0) then go(c, to) else rest[#rest + 1] = c end
        end
        -- supplies (not gear) into Inventory, whole stacks, until it holds the count
        for _, o in ipairs(mid and {} or list) do
            if o.supply then
                local have, stacks = 0, {}
                for _, c in ipairs(items) do
                    if (not c.gear) and (c.lname == o.name) and not NEVER[c.lname] then
                        if c.bag == 0 then have = have + c.count
                        elseif (c.flags == 0) and g.available(c.bag) and not closed[c.bag] then stacks[#stacks + 1] = c end
                    end
                end
                local had, got, name = have, 0, nil
                for _, c in ipairs(stacks) do
                    if (o.qty ~= -1) and (have >= o.qty) then break end
                    if free[0] > 0 then
                        moves[#moves + 1] = { c, 0 }
                        free[0], free[c.bag], have = free[0] - 1, free[c.bag] + 1, have + c.count
                        got, name = got + c.count, name or g.nameOf(c.id)
                    else
                        run.short[#run.short + 1] = c
                    end
                end
                if got > 0 then -- said when the run starts: what Inventory held, so a count that looks wrong can be seen
                    run.supplies = run.supplies or {}
                    run.supplies[#run.supplies + 1] = string.format('%s %d (Inventory had %d, keeps %s)', tostring(name),
                        got, had, (o.qty == -1) and 'all' or tostring(o.qty))
                end
            end
        end
        for _, c in ipairs(rest) do -- the gear no Wardrobe has room for: Inventory
            local to = target(c)
            if (to ~= nil) and ((to == 0) or (free[0] > 0)) then go(c, to) else run.short[#run.short + 1] = c end
        end
        -- taken off a slip this run but no set or Packer list claimed that copy (augments that don't match, or the
        -- order's count was met by another copy): it stays where it came, in Inventory
        for _, c in ipairs(items) do
            if (c.bag == 0) and (run.tookIds or {})[c.id] and not used[c] then run.stayUnused[#run.stayUnused + 1] = c end
        end
        return moves
    end
    local function queue_moves(moves, opts)
        -- in the order planned (room made first, then what fills it): one gcmove call per run of the same target,
        -- so nothing goes into a bag before what leaves it has gone (gcmove runs its queue in order)
        local n, batch, batchTo, batchOff = 0, nil, nil, false
        local function flush()
            if batch ~= nil then n = n + (g.move(batch, batchTo, { takeOff = batchOff and 'run' or nil,
                run = (opts ~= nil) and opts.run, quiet = (opts ~= nil) and opts.quiet }) or 0) end
            batch, batchTo = nil, nil
        end
        for _, m in ipairs(moves) do
            local c, to = m[1], m[2]
            local off = c.flags == 5 -- worn: taken off first
            if (to ~= batchTo) or (off ~= batchOff) then flush(); batch, batchTo, batchOff = {}, to, off end
            batch[#batch + 1] = { bag = c.bag, index = c.index, id = c.id, name = g.nameOf(c.id), extra = c.extra }
        end
        flush()
        return n
    end

    -- GearBags / PutAwayBags into r (run or a preview): bag ids; returns the names left out of each.
    local function bag_prefs(r)
        local gearList, putList = nil, nil
        if g.bagPrefs ~= nil then gearList, putList = g.bagPrefs() end
        local bad1, bad2
        r.gearBags, bad1 = M.Bags(gearList, true, M.GEAR_BAGS)
        r.putBags, bad2 = M.Bags(putList, false, M.STORE_BAGS)
        for _, b in ipairs(r.gearBags) do if b == 0 then r.invIsGearBag = true end end
        -- dev 12-24: with no Wardrobe room a piece stays in (or comes to) Inventory, even when GearBags leaves it out
        if not r.invIsGearBag then r.gearBags[#r.gearBags + 1], r.invIsGearBag = 0, true end
        return bad1, bad2
    end

    -- == Unpack: this job's pieces you own nowhere, off your slips ==
    local function wanted_ids(items)
        local out = {}
        for _, o in ipairs(run.orders) do
            for _, id in ipairs(g.ids(o.name)) do
                if not owned_anywhere(items, id) then out[id] = true end
            end
        end
        return out
    end
    -- Your slips: slip item id -> copy (the first reachable one).
    local function my_slips(items)
        local out = {}
        for _, c in ipairs(items) do
            if (g.slips[c.id] ~= nil) and (c.flags == 0) and g.available(c.bag) and (out[c.id] == nil) then out[c.id] = c end
        end
        return out
    end

    -- == Pack: gear this job does not use, onto your slips ==
    -- orders: this job's (run.orders); the character's PackExclude names are kept too (g.packExclude).
    local function pack_candidates(items, orders)
        local keep, mine, bySlip = names(orders), my_slips(items), {}
        for _, n in ipairs((g.packExclude ~= nil) and g.packExclude() or {}) do
            if type(n) == 'string' then keep[string.lower(n)] = true end
        end
        for _, c in ipairs(items) do
            if M.Movable(c) and (c.count == 1) and (c.stack == 1) and (not keep[c.lname]) and g.available(c.bag) then
                local sid, bitN = M.SlipOf(g.slips, c.id)
                local slip = (sid ~= nil) and mine[sid] or nil
                if (slip ~= nil) and (not M.Bit(slip.extra or '', 1, bitN)) and M.CanSlip(sid, c.extra, g.bits) then
                    local t = bySlip[sid]
                    if t == nil then t = { slip = slip, items = {}, ids = {} }; bySlip[sid] = t end
                    if not t.ids[c.id] then t.ids[c.id] = true; t.items[#t.items + 1] = c end -- one copy of an id
                end
            end
        end
        return bySlip
    end

    -- Gear Pack leaves out, by why (said when Pack starts, so a piece that stays isn't a mystery): it has a slip, this
    -- job doesn't use it (nor PackExclude), but the slip isn't carried here, it is worn, or its augments don't fit.
    local function pack_left_out(items, orders, cands) -- (cands: a worn copy of a piece that goes anyway isn't named)
        local keep, mine = names(orders), my_slips(items)
        for _, n in ipairs((g.packExclude ~= nil) and g.packExclude() or {}) do
            if type(n) == 'string' then keep[string.lower(n)] = true end
        end
        local out = { noSlip = {}, worn = {}, augs = {}, dup = {} }
        local where = {} -- slip id -> the bag it sits in, out of reach here (nil: in none of your bags)
        for _, c in ipairs(items) do
            if (g.slips[c.id] ~= nil) and (mine[c.id] == nil) and (where[c.id] == nil) then where[c.id] = c.bag end
        end
        for _, c in ipairs(items) do
            local sid, bitN = M.SlipOf(g.slips, c.id)
            if (sid ~= nil) and c.gear and (not NEVER[c.lname]) and (not keep[c.lname]) and g.available(c.bag) then
                if c.flags ~= 0 then
                    if not (cands ~= nil and cands[sid] ~= nil and cands[sid].ids[c.id]) then out.worn[#out.worn + 1] = c end
                elseif mine[sid] == nil then out.noSlip[#out.noSlip + 1] = { c = c, sid = sid, bag = where[sid] }
                elseif M.Bit(mine[sid].extra or '', 1, bitN) then
                    out.dup[#out.dup + 1] = { c = c, sid = sid } -- a copy is on the slip already: one per slip
                elseif not M.CanSlip(sid, c.extra, g.bits) then
                    out.augs[#out.augs + 1] = c
                end
            end
        end
        return out
    end
    -- "A, B, C +4 more": a few names, so a big run doesn't flood chat
    local function few(list, max)
        max = max or 4
        local out = {}
        for i = 1, math.min(#list, max) do out[i] = list[i] end
        local t = table.concat(out, ', ')
        if #list > max then t = t .. ' +' .. (#list - max) .. ' more' end
        return t
    end
    local function slip_name(sid) return (string.gsub(g.nameOf(sid), '^Storage ', '')) end
    local function plural(n, one, many) return n .. ' ' .. ((n == 1) and one or many) end

    -- == Slips back to the bag they came from ==
    -- A slip about to come to Inventory: its bag, for the way back.
    local function note_home(slip)
        if slip.bag ~= 0 then homes()[slip.id] = slip.bag; back.tries[slip.id] = nil end
    end
    -- Queue the slips we brought to Inventory back to their bags, but for `keep` (a slip id, in use). Returns how many were
    -- queued and the ones that stay: no room in any bag, or not moved after two tries.
    local function put_back(items, keep)
        local inInv, elsewhere, free = {}, {}, {}
        for _, c in ipairs(items) do
            if g.slips[c.id] ~= nil then
                if c.bag == 0 then inInv[c.id] = c else elsewhere[c.id] = c.bag end
            end
        end
        local list, ids, byBag, order, stay, n = homes(), {}, {}, {}, {}, 0
        for sid in pairs(list) do ids[#ids + 1] = sid end
        table.sort(ids)
        for _, sid in ipairs(ids) do
            local c = inInv[sid]
            if c == nil then
                if elsewhere[sid] ~= nil then -- back in a bag (ours landed, or you moved it): done
                    if back.to[sid] == elsewhere[sid] then back.landed[sid] = elsewhere[sid] end
                    list[sid], back.to[sid] = nil, nil
                end
            elseif (sid ~= keep) and (c.flags == 0) then
                local to = nil
                for _, b in ipairs({ list[sid], M.SLIP_BAGS[1], M.SLIP_BAGS[2], M.SLIP_BAGS[3] }) do
                    if free[b] == nil then free[b] = g.available(b) and g.free(b) or 0 end
                    if (to == nil) and (free[b] > 0) then to = b end
                end
                if (to == nil) or ((back.tries[sid] or 0) >= 2) then
                    stay[#stay + 1] = sid
                else
                    free[to], back.to[sid], back.tries[sid] = free[to] - 1, to, (back.tries[sid] or 0) + 1
                    if byBag[to] == nil then byBag[to] = {}; order[#order + 1] = to end
                    table.insert(byBag[to], { bag = 0, index = c.index, id = sid, name = g.nameOf(sid), loose = true })
                end
            end
        end
        for _, b in ipairs(order) do n = n + (g.move(byBag[b], b, { quiet = true }) or 0) end
        return n, stay
    end
    -- "12 slips back in Case", or nil; and why some stay in Inventory, or nil
    local function back_words(stay)
        local parts, bags, n = {}, {}, {}
        for _, b in pairs(back.landed) do
            if n[b] == nil then n[b] = 0; bags[#bags + 1] = b end
            n[b] = n[b] + 1
        end
        table.sort(bags)
        for _, b in ipairs(bags) do
            parts[#parts + 1] = plural(n[b], 'slip', 'slips') .. ' back in ' .. g.bagName(b)
        end
        local why = nil
        if #stay > 0 then
            local nm = {}
            for _, sid in ipairs(stay) do nm[#nm + 1] = slip_name(sid) end
            why = plural(#stay, 'slip stays', 'slips stay') .. ' in Inventory (' .. few(nm, 3)
                .. '): no room in its bag, Case, Satchel or Sack, or it would not move'
        end
        return (#parts > 0) and table.concat(parts, ', ') or nil, why
    end

    -- What found no room, by name with where it is now, which bags are full, and what to do; nil: everything fitted.
    local function no_room()
        local items, left, gear, seen = g.scan(), {}, false, {}
        for _, c in ipairs(run.short or {}) do
            local x = nil -- still in that bag? (it may have been moved by hand since, or be in another place in it)
            for _, i in ipairs(items) do
                if (i.bag == c.bag) and (i.id == c.id) and (i.extra == c.extra) and not seen[i] then x = i; break end
            end
            if x ~= nil then
                seen[x], gear = true, gear or c.gear
                left[#left + 1] = g.nameOf(c.id) .. ' (' .. g.bagName(c.bag) .. ')'
            end
        end
        if run.noRoom then -- pieces still on your slips
            local want, slips = wanted_ids(items), my_slips(items)
            for _, sid in ipairs(M.SLIP_IDS) do
                for _, iid in ipairs((slips[sid] ~= nil) and M.OnSlip(g.slips, sid, slips[sid].extra or '', 1) or {}) do
                    if want[iid] then left[#left + 1], gear = g.nameOf(iid) .. ' (' .. slip_name(sid) .. ')', true end
                end
            end
        end
        if run.halt and ((run.moved or 0) == 0) and (#left == 0) then
            return 'the game isn\'t moving gear right now. Close any menu, then run it again'
        end
        if #left == 0 then return nil end
        local open, all, names_ = false, true, {} -- the Wardrobes gear may go to: room in one? all of yours?
        for _, b in ipairs(M.WARDROBES) do
            if g.available(b) then
                local used = false
                for _, x in ipairs(run.gearBags) do if x == b then used = true end end
                if not used then all = false
                elseif not (run.closed or {})[b] then names_[#names_ + 1] = g.bagName(b); if g.free(b) > 0 then open = true end end
            end
        end
        if run.halt then
            return few(left, 6) .. ' didn\'t move: the game isn\'t moving gear right now. Close any menu, then run it again'
        end
        local n = g.free(0)
        local inv = (n == 0) and 'Inventory is full' or ('Inventory has only ' .. plural(n, 'free slot', 'free slots'))
        if gear and (not open) and (#names_ > 0) then
            local w = all and 'your Wardrobes' or few(names_, 3)
            inv = (n == 0) and ('Inventory and ' .. w .. ' are full') or (inv .. ', and ' .. w .. ' are full')
        end
        return 'no room for ' .. few(left, 6) .. '. ' .. inv .. '. Free some Inventory slots, then run it again'
    end

    -- == Steps ==
    local function next_step()
        run.step, run.st, run.at, run.tries, run.rounds = table.remove(run.steps, 1), 'start', g.now(), 0, 0
        if (run.step == nil) and not run.slipsDone then run.step = 'slips'; return end -- last: the slips go home
        if run.step == nil then
            local parts = {}
            if (run.took or 0) > 0 then parts[#parts + 1] = run.took .. ' off your slips' end
            if (run.moved or 0) > 0 then parts[#parts + 1] = 'bag moves done' end -- gcmove reports each batch
            if (run.stored or 0) > 0 then
                local n = 0
                for _ in pairs(run.storedOn or {}) do n = n + 1 end
                parts[#parts + 1] = run.stored .. ' stored on ' .. ((n > 1) and (n .. ' slips') or 'your slip')
            end
            if run.slipsBack ~= nil then parts[#parts + 1] = run.slipsBack end
            local t = (#parts > 0) and (table.concat(parts, ', ') .. '.') or 'nothing to do.'
            local bad = {}
            for _, n in ipairs(run.notes or {}) do bad[#bad + 1] = n end
            if run.slipsStay ~= nil then bad[#bad + 1] = run.slipsStay end
            local full = no_room()
            if full ~= nil then bad[#bad + 1] = full end
            if #bad > 0 then
                if #parts == 0 then t = '' else t = t .. ' ' end
                stop(t .. 'Not done: ' .. table.concat(bad, '; ') .. '.', true)
            else
                stop(not ((#parts == 0) and run.resumed) and t or nil)
            end
        end
    end
    local function wait_moves(now)
        if g.moving() then
            if now - run.at > M.MOVE_TIMEOUT then stop('bag moves did not finish; stopped.', true) end
            return true
        end
        return false
    end
    local function in_menu() return g.status() == 4 end

    local function settling(now) -- the moogle's event may still be open on the server: out of it, then M.SETTLE more
        return in_menu() or ((run.eventAt ~= nil) and (now - run.eventAt < M.SETTLE))
    end
    -- The run's last step: every slip it brought, back where it was. A second look sends one that didn't go again.
    local function tick_slips(now)
        if run.st == 'start' then
            run.slipWait = run.slipWait or now
            if (next(homes()) ~= nil) and settling(now) and (now - run.slipWait < M.SETTLE_MAX) then return end
            local n, stay = put_back(g.scan())
            if n > 0 then
                if not run.slipSaid then
                    run.slipSaid = true
                    g.say(run.label .. ': putting ' .. plural(n, 'slip', 'slips') .. ' back.')
                end
                run.st, run.at = 'moving', now
                return
            end
            run.slipsDone = true
            run.slipsBack, run.slipsStay = back_words(stay)
            next_step()
        elseif not wait_moves(now) then
            run.st = 'start'
        end
    end
    -- Inventory nearly full: the slips not in use go back now. True: some are on their way (state 'slipback').
    local function make_room(items, keep, now)
        if (g.free(0) >= M.LOW) or (next(homes()) == nil) then return false end
        if put_back(items, keep) == 0 then return false end
        run.st, run.at = 'slipback', now
        return true
    end
    local function trade(npc, list, menus)
        g.send(0x36, M.TradePacket(npc.id, npc.index, list))
        sent = { npcIndex = npc.index, menu = menus[g.zone()], at = g.now(), n = ((sent ~= nil) and sent.n or 0) + 1 }
        run.menuWant = menus
        run.st, run.at, run.tries = 'traded', g.now(), (run.tries or 0) + 1
    end

    local function tick_fill(now)
        if run.st == 'start' then
            -- not while the moogle's event may still be open on the server: out of it, then M.SETTLE more
            run.fillWait = run.fillWait or now
            if settling(now) and (now - run.fillWait < M.SETTLE_MAX) then return end
            -- the last of the run: slips first, so their Inventory slots are free for what comes in and their own bag
            -- isn't filled by gear going out
            if (#run.steps == 0) and (run.step == 'fill') and not run.slipsFirst then
                run.slipsFirst = true
                if put_back(g.scan()) > 0 then run.st, run.at = 'slipback', now; return end
            end
            run.fillWait = nil
            local mid = (#run.steps > 0) or (run.step == 'tidy')
            local moves = fill_plan(mid)
            -- what goes where, before it moves (dev 12-24: a list of every gear bag's free room, Inventory last,
            -- read as if gear was being kept in Inventory)
            local to, order = {}, {}
            for _, m in ipairs(moves) do
                if to[m[2]] == nil then to[m[2]] = 0; order[#order + 1] = m[2] end
                to[m[2]] = to[m[2]] + 1
            end
            if #moves > 0 then
                local parts = {}
                for _, b in ipairs(order) do parts[#parts + 1] = to[b] .. ' to ' .. g.bagName(b) end
                g.say(run.label .. ': moving ' .. #moves .. ((#moves == 1) and ' piece: ' or ' pieces: ')
                    .. table.concat(parts, ', ') .. '.')
            end
            local stay = {}
            if (#run.stayFull > 0) and not mid then -- (said once, by the last fill)
                local nm = {}
                for _, c in ipairs(run.stayFull) do nm[#nm + 1] = g.nameOf(c.id) end
                local why = (run.halt and (((run.moved or 0) > 0) and 'the game takes nothing into your other Wardrobes right now'
                    or 'the game isn\'t moving gear right now'))
                    or ((next(run.closed or {}) ~= nil) and 'no other Wardrobe has room') or 'no Wardrobe room left'
                local inv = false -- GearBags with Inventory before a bag that has room: your list, kept
                for _, b in ipairs(run.gearBags) do
                    if b == 0 then inv = true
                    elseif inv and g.available(b) and (g.free(b) > 0) and not (run.closed or {})[b] then why = 'your GearBags setting has Inventory before ' .. g.bagName(b); break end
                end
                local tip = (why == 'no Wardrobe room left') and '. /meeb pack at a Porter Moogle makes room and puts them away' or ''
                stay[#stay + 1] = plural(#nm, 'piece stays', 'pieces stay') .. ' in Inventory, ' .. why .. ': '
                    .. few(nm, 6) .. tip
            end
            if (#run.stayHeld > 0) and not mid then
                local worn, wep, baz = {}, {}, {}
                for _, c in ipairs(run.stayHeld) do
                    local t = (c.flags ~= 5) and baz or ((c.weapon ~= false) and wep or worn)
                    t[#t + 1] = g.nameOf(c.id)
                end
                if #worn > 0 then stay[#stay + 1] = 'worn now, so still in Inventory: ' .. few(worn, 6) .. '. Run /meeb gear again when you\'re not fighting' end
                if #wep > 0 then stay[#stay + 1] = 'in Inventory while you hold it (taking it off costs your TP): ' .. few(wep, 4) end
                if #baz > 0 then stay[#stay + 1] = 'in your bazaar, so still in Inventory: ' .. few(baz, 4) end
            end
            if (#run.stayUnused > 0) and not mid then
                local nm = {}
                for _, c in ipairs(run.stayUnused) do nm[#nm + 1] = g.nameOf(c.id) end
                stay[#stay + 1] = plural(#nm, 'piece off a slip stays', 'pieces off a slip stay') .. ' in Inventory, no '
                    .. 'set asks for that copy (augments differ?): ' .. few(nm, 6)
            end
            stay = table.concat(stay, '; ')
            if (stay ~= '') and (stay ~= run.staySaid) then run.staySaid = stay; g.say(run.label .. ': ' .. stay .. '.') end
            if run.supplies ~= nil then g.say(run.label .. ': supplies to Inventory: ' .. table.concat(run.supplies, ', ') .. '.') end
            run.supplies = nil
            run.moved = (run.moved or 0) + queue_moves(moves, { run = true })
            -- then Inventory down toward Packer's counts, whole stacks only, never below (a number only, never 'all',
            -- never gear), the extras into PutAwayBags: queued after the supplies that come in, and worked out again before each move (gcmove.Trim),
            -- so what came in is counted and nothing goes back and forth. PutAwayExtras = false: not done.
            if (g.trim ~= nil) and (run.step == 'fill') and ((g.putExtras == nil) or g.putExtras()) then
                local trims, seen, items = {}, {}, g.scan()
                for _, o in ipairs(run.orders) do
                    if o.supply and o.numbered and (type(o.qty) == 'number') and (o.qty >= 0) and not seen[o.name] then
                        seen[o.name] = true
                        local id, n, counts = nil, 0, {} -- Inventory's now, plus what this run brings in
                        for _, c in ipairs(items) do
                            if (not c.gear) and (c.lname == o.name) and (c.bag == 0) and (c.flags == 0) then
                                id, n = c.id, n + c.count
                                counts[#counts + 1] = c.count
                            end
                        end
                        for _, m in ipairs(moves) do
                            if (m[2] == 0) and (m[1].lname == o.name) then
                                id, n = m[1].id, n + m[1].count
                                counts[#counts + 1] = m[1].count
                            end
                        end
                        -- only when a whole stack can go (none: nothing said, Inventory keeps it)
                        local spare = ((id ~= nil) and (n > o.qty)) and ((g.spare ~= nil) and g.spare(counts, o.qty) or 1) or 0
                        if spare > 0 then
                            trims[#trims + 1] = { id = id, name = g.nameOf(id), keep = o.qty }
                        end
                    end
                end
                if #trims > 0 then
                    g.trim(trims, run.putBags or M.STORE_BAGS)
                    run.moved = (run.moved or 0) + #trims -- (the end line says the bag moves are done)
                end
            end
            run.st, run.at = 'moving', now
        elseif run.st == 'slipback' then
            if not wait_moves(now) then run.st = 'start' end
        elseif (run.st == 'moving') and not wait_moves(now) then
            -- the last fill is done and Inventory has room after all (what left it, extras put away): go again, a few times
            -- at most, so "no room" is only said when there is none
            -- a bag the server moved nothing into: left alone for the rest of this run, and its pieces planned again (the next
            -- Wardrobe with room, else Inventory). A second one: it isn't the bag, the server moves nothing now.
            local new = {}
            run.closed = run.closed or {}
            local refused, back_ = {}, 0
            if g.refused ~= nil then refused, back_ = g.refused() end
            run.moved = math.max(0, (run.moved or 0) - back_)
            for b in pairs(refused) do
                if not run.closed[b] then run.closed[b], new[#new + 1] = true, b end
            end
            if #new > 0 then
                table.sort(new)
                local off = g.flagOff or function() return false end
                local forced = false -- (LuAshitacast's ForceEnableBags opened it, the account doesn't have it)
                for _, b in ipairs(new) do forced = forced or off(b) end
                if forced then for _, b in ipairs(M.WARDROBES) do if off(b) then run.closed[b] = true end end end
                local n = 0
                for b in pairs(run.closed) do if not off(b) then n = n + 1 end end
                if n > 1 then run.halt = true
                else
                    g.say(run.label .. ': the game takes nothing into or out of ' .. g.bagName(new[1]) .. ' right now, so it\'s left alone.')
                end
                run.st = 'start'
                return
            end
            if (back_ > 0) and (not run.halt) and ((run.redo or 0) < 3) then -- a bag filled up meanwhile: planned again
                run.redo, run.st = (run.redo or 0) + 1, 'start'
                return
            end
            if (#run.steps == 0) and not run.halt then
                if (#run.short > 0) and (g.free(0) > 0) and ((run.again or 0) < 2) then
                    run.again, run.st = (run.again or 0) + 1, 'start'
                    return
                end
                if run.noRoom and (g.free(0) > 1) and (run.noRoomTook ~= (run.took or 0)) and (g.porter() ~= nil) then
                    run.noRoom, run.noRoomTook, run.refillTook, run.slipsFirst = nil, run.took or 0, nil, nil
                    run.steps = { 'unpack', 'fill' }
                end
            end
            next_step()
        end
    end

    local function tick_unpack(now)
        local npc = g.porter()
        if npc == nil then return stop('you walked away from the Porter Moogle, so it stopped.', true, true) end
        local st = run.st
        if st == 'start' then
            if (run.rounds or 0) >= M.ROUNDS then return next_step() end
            local items = g.scan()
            local want = wanted_ids(items)
            -- the slip holding most wanted pieces
            local best, bestN = nil, 0
            for sid, slip in pairs(my_slips(items)) do
                local n = 0
                for _, iid in ipairs(M.OnSlip(g.slips, sid, slip.extra or '', 1)) do if want[iid] then n = n + 1 end end
                if (n > bestN) and not (run.doneSlips or {})[sid] then best, bestN = slip, n end
            end
            if best == nil then return next_step() end
            if make_room(items, best.id, now) then return end
            -- (a slip still in its bag takes a slot itself)
            if g.free(0) - ((best.bag ~= 0) and 1 or 0) < 1 then -- full: this job's gear into the Wardrobes, then on with the slips
                -- stop only when the last fill made no room (nothing came off a slip since it). Before, 3 fills at
                -- most: with a few slots free each round takes a few pieces, so a run with many stopped half done
                -- (dev 12-18: "Inventory is full" after the Wardrobes took 2 pieces)
                if (run.refillTook ~= nil) and (run.refillTook == (run.took or 0)) then
                    run.noRoom = true -- the rest stays on the slips (said at the end); your other bags' gear still goes
                    return next_step()
                end
                run.refillTook = run.took or 0
                table.insert(run.steps, 1, 'unpack')
                table.insert(run.steps, 1, 'fill')
                return next_step()
            end
            run.want, run.slip = want, best
            local nm = {}
            for _, iid in ipairs(M.OnSlip(g.slips, best.id, best.extra or '', 1)) do
                if want[iid] then nm[#nm + 1] = g.nameOf(iid) end
            end
            g.say(run.label .. ': taking ' .. #nm .. ' off ' .. slip_name(best.id) .. ': ' .. few(nm) .. '.')
            if best.bag ~= 0 then
                note_home(best)
                g.move({ { bag = best.bag, index = best.index, id = best.id, name = g.nameOf(best.id), extra = best.extra } }, 0,
                    { quiet = true })
                run.st, run.at = 'slipmove', now
            else
                run.st = 'trade'
            end
        elseif st == 'slipmove' then
            if not wait_moves(now) then run.st = 'trade' end
        elseif st == 'slipback' then
            if not wait_moves(now) then run.st = 'start' end
        elseif st == 'trade' then
            local slip = nil
            for _, c in ipairs(g.scan()) do if (c.bag == 0) and (c.id == run.slip.id) then slip = c end end
            if slip == nil then -- the move failed (gcmove said why): leave this slip
                run.doneSlips = run.doneSlips or {}
                run.doneSlips[run.slip.id] = true
                run.st = 'start'
                return
            end
            run.rounds, run.tries = (run.rounds or 0) + 1, 0
            run.st = 'trade_send'
            run.tradeItem = { index = slip.index, count = 1 }
        elseif st == 'trade_send' then
            if run.tries >= M.TRIES then return stop('the Porter Moogle did not answer the trade; stopped.', true) end
            trade(npc, { run.tradeItem }, M.TAKE_MENU)
        elseif st == 'traded' then
            if now - run.at > M.RETRY then run.st = 'trade_send' end
        elseif st == 'menu' then -- the 0x034 came (OnPacket): wait to be in the event
            if in_menu() then run.st, run.tries = 'request', 0
            elseif now - run.at > M.RETRY then run.st = 'leave' end
        elseif st == 'request' then
            local items = g.scan()
            if g.free(0) == 0 then run.full, run.st = true, 'leave'; return end
            -- one at a time (Porter's MaxPackets 1); last first, so the places of the others don't move
            for i = #run.menu, 1, -1 do
                local iid = run.menu[i]
                if run.want[iid] and not owned_anywhere(items, iid) then
                    if run.pendingId == iid then run.tries = run.tries + 1 else run.tries = 0 end
                    if run.tries >= M.TRIES then
                        run.notes = run.notes or {}
                        run.notes[#run.notes + 1] = g.nameOf(iid) .. ' did not come off ' .. g.nameOf(run.slip.id)
                        run.st = 'leave'
                        return
                    end
                    g.send(0x5B, M.MenuPacket(run.npcId, run.npcIndex, i - 1, 1, g.zone(), run.menuId))
                    run.pendingId, run.st, run.at = iid, 'requested', now
                    return
                end
            end
            run.st = 'leave'
        elseif st == 'requested' then
            local got = false
            for _, c in ipairs(g.scan()) do if c.id == run.pendingId then got = true end end
            if got then
                run.took = (run.took or 0) + 1
                run.tookIds = run.tookIds or {}
                run.tookIds[run.pendingId] = true
                for i = #run.menu, 1, -1 do if run.menu[i] == run.pendingId then table.remove(run.menu, i) end end
                run.pendingId, run.st = nil, 'request'
            elseif now - run.at > M.RETRY then
                run.st = 'request'
            end
        elseif st == 'leave' then
            run.tries = 0
            run.st = 'leave_send'
        elseif st == 'leave_send' then
            if run.tries >= M.TRIES then return stop('could not leave the Porter Moogle\'s menu; stopped.', true) end
            g.send(0x5B, M.MenuPacket(run.npcId, run.npcIndex, M.LEAVE, 0, g.zone(), run.menuId))
            if keep.open ~= nil then keep.open.ended = now end
            run.st, run.at, run.tries = 'leaving', now, run.tries + 1
        elseif st == 'leaving' then
            if not in_menu() then
                if not run.full then -- left with Inventory full: this slip still has pieces to take off
                    run.doneSlips = run.doneSlips or {}
                    run.doneSlips[run.slip.id] = true
                end
                run.full, run.st = nil, 'start'
            elseif now - run.at > M.RETRY then
                run.st = 'leave_send'
            end
        end
    end

    local function tick_pack(now)
        local npc = g.porter()
        if npc == nil then return stop('you walked away from the Porter Moogle, so it stopped.', true, true) end
        local st = run.st
        if st == 'start' then
            if (run.rounds or 0) >= M.ROUNDS then return next_step() end
            local items = g.scan()
            local cands = pack_candidates(items, run.orders)
            if not run.packSaid then -- once: what goes, onto which slips, and what stays and why
                run.packSaid = true
                local total, per = 0, {}
                for sid, t in pairs(cands) do
                    total = total + #t.items
                    per[#per + 1] = { sid = sid, n = #t.items }
                end
                table.sort(per, function(a, b) return a.sid < b.sid end)
                if total > 0 then
                    local parts = {}
                    for _, x in ipairs(per) do parts[#parts + 1] = slip_name(x.sid) .. ' ' .. x.n end
                    g.say(run.label .. ': ' .. plural(total, 'piece', 'pieces') .. ' this job doesn\'t use go onto '
                        .. plural(#per, 'slip', 'slips') .. ': ' .. few(parts, 6) .. '.')
                else
                    g.say(run.label .. ': nothing to store on the slips you carry.')
                end
                local lo, why = pack_left_out(items, run.orders, cands), {}
                if #lo.noSlip > 0 then
                    local nm, seen = {}, {}
                    for _, x in ipairs(lo.noSlip) do
                        if not seen[x.sid] then seen[x.sid] = true; nm[#nm + 1] = slip_name(x.sid) end
                    end
                    why[#why + 1] = plural(#lo.noSlip, 'piece', 'pieces') .. ' whose slip isn\'t with you (' .. few(nm, 3) .. ')'
                end
                if #lo.worn > 0 then
                    local nm = {}
                    for _, c in ipairs(lo.worn) do nm[#nm + 1] = g.nameOf(c.id) end
                    why[#why + 1] = plural(#lo.worn, 'piece', 'pieces') .. ' worn or in your bazaar (' .. few(nm, 3) .. ')'
                end
                if #lo.augs > 0 then
                    local nm = {}
                    for _, c in ipairs(lo.augs) do nm[#nm + 1] = g.nameOf(c.id) end
                    why[#why + 1] = plural(#lo.augs, 'piece', 'pieces') .. ' with augments a slip can\'t keep ('
                        .. few(nm, 3) .. ')'
                end
                if #lo.dup > 0 then
                    local nm = {}
                    for _, x in ipairs(lo.dup) do nm[#nm + 1] = g.nameOf(x.c.id) end
                    why[#why + 1] = plural(#lo.dup, 'piece', 'pieces') .. ' already on its slip once (' .. few(nm, 3) .. ')'
                end
                if #why > 0 then
                    g.say(run.label .. ': staying out: ' .. table.concat(why, '; ') .. '. Every piece: /meeb pack out.')
                end
            end
            local best, bestN = nil, 0
            for sid, t in pairs(cands) do
                if (#t.items > bestN) and not (run.noProgress or {})[sid] then best, bestN = t, #t.items end
            end
            if best == nil then return next_step() end
            if make_room(items, best.slip.id, now) then return end
            -- the slip and up to 7 of its pieces into Inventory, as far as there is room
            local room = g.free(0)
            local moves, inInv = {}, 0
            if best.slip.bag ~= 0 then
                if room < 2 then return stop('no room to store on your slips. Free 2 Inventory slots, then run it again.', true) end
                note_home(best.slip)
                moves[#moves + 1] = { best.slip, 0 }
                room = room - 1
            end
            for _, c in ipairs(best.items) do
                if inInv >= 7 then break end
                if c.bag == 0 then
                    inInv = inInv + 1
                elseif room > 0 then
                    moves[#moves + 1] = { c, 0 }
                    room, inInv = room - 1, inInv + 1
                end
            end
            if inInv == 0 then return stop('no room to store on your slips. Free 2 Inventory slots, then run it again.', true) end
            run.sid, run.before = best.slip.id, bestN
            queue_moves(moves, { quiet = true }) -- (its result shows in the storing line; a failed move still says so)
            run.st, run.at = 'moving', now
        elseif st == 'moving' then
            if not wait_moves(now) then run.st = 'trade' end
        elseif st == 'slipback' then
            if not wait_moves(now) then run.st = 'start' end
        elseif st == 'trade' then
            local t = pack_candidates(g.scan(), run.orders)[run.sid]
            if (t == nil) or (t.slip.bag ~= 0) then -- nothing left for it, or the slip didn't reach Inventory
                run.noProgress = run.noProgress or {}
                run.noProgress[run.sid] = true
                run.st = 'start'
                return
            end
            local list = { { index = t.slip.index, count = 1 } }
            for _, c in ipairs(t.items) do
                if #list >= 8 then break end
                if c.bag == 0 then list[#list + 1] = { index = c.index, count = 1 } end
            end
            if #list < 2 then
                run.noProgress = run.noProgress or {}
                run.noProgress[run.sid] = true
                run.st = 'start'
                return
            end
            run.tradeList, run.tries, run.rounds = list, 0, (run.rounds or 0) + 1
            local nm = {}
            for _, c in ipairs(t.items) do
                if #nm >= #list - 1 then break end
                if c.bag == 0 then nm[#nm + 1] = g.nameOf(c.id) end
            end
            g.say(run.label .. ': storing ' .. (#list - 1) .. ' on ' .. slip_name(run.sid) .. ': ' .. few(nm) .. '.')
            run.st = 'trade_send'
        elseif st == 'trade_send' then
            if run.tries >= M.TRIES then return stop('the Porter Moogle did not answer the trade; stopped.', true) end
            trade(npc, run.tradeList, M.STORE_MENU)
        elseif st == 'traded' then
            if now - run.at > M.RETRY then run.st = 'trade_send' end
        elseif st == 'menu' then
            if in_menu() then run.st, run.tries = 'store_send', 0
            elseif now - run.at > M.RETRY then run.st = 'store_send' end
        elseif st == 'store_send' then
            if run.tries >= M.TRIES then return stop('could not finish storing on the slip; stopped.', true) end
            g.send(0x5B, M.MenuPacket(run.npcId, run.npcIndex, 0, 0, g.zone(), run.menuId))
            if keep.open ~= nil then keep.open.ended = now end
            run.st, run.at, run.tries = 'storing', now, run.tries + 1
        elseif st == 'storing' then
            if not in_menu() then
                local t = pack_candidates(g.scan(), run.orders)[run.sid]
                local left = (t ~= nil) and #t.items or 0
                run.stored = (run.stored or 0) + math.max(0, run.before - left)
                if run.before > left then run.storedOn = run.storedOn or {}; run.storedOn[run.sid] = true end
                if left >= run.before then -- the moogle took nothing: don't trade this slip again
                    run.notes = run.notes or {}
                    run.notes[#run.notes + 1] = 'the moogle stored nothing on ' .. g.nameOf(run.sid)
                    run.noProgress = run.noProgress or {}
                    run.noProgress[run.sid] = true
                end
                run.st = 'start'
            elseif now - run.at > M.RETRY then
                run.st = 'store_send'
            end
        end
    end

    function r.Busy() return run ~= nil end
    -- Pack's left-out pieces, every one, by why: { { name = heading, items = { names } } }. Works with no run going
    -- (/meeb pack out, the editor's Pack window): read from your bags as they are now.
    function r.LeftOut()
        local items = g.scan()
        local saved = run
        run = run or { orders = orders() }
        local ok, res = pcall(function()
            local lo = pack_left_out(items, run.orders, pack_candidates(items, run.orders))
            local out, bySlip, order = {}, {}, {}
            for _, x in ipairs(lo.noSlip) do
                local k = x.sid
                if bySlip[k] == nil then
                    local at
                    if x.bag == nil then at = 'not in any of your bags'
                    else at = 'it is in your ' .. g.bagName(x.bag) .. ', out of reach here' end
                    bySlip[k] = { name = slip_name(k) .. ' (' .. at .. ')', items = {} }
                    order[#order + 1] = k
                end
                table.insert(bySlip[k].items, g.nameOf(x.c.id))
            end
            table.sort(order)
            for _, k in ipairs(order) do table.sort(bySlip[k].items); out[#out + 1] = bySlip[k] end
            local function one(title, list, get)
                if #list == 0 then return end
                local nm = {}
                for _, x in ipairs(list) do nm[#nm + 1] = get(x) end
                table.sort(nm)
                out[#out + 1] = { name = title, items = nm }
            end
            one('Worn or in your bazaar (take it off first)', lo.worn, function(c) return g.nameOf(c.id) end)
            one('Augments a slip can\'t keep', lo.augs, function(c) return g.nameOf(c.id) end)
            one('A copy is on its slip already (a slip holds one)', lo.dup,
                function(x) return g.nameOf(x.c.id) .. ' (' .. slip_name(x.sid) .. ')' end)
            return out
        end)
        run = saved
        if not ok then return nil, tostring(res) end
        return res
    end
    function r.Cancel() stop('stopped.', true) end
    -- The escape (/meeb swap stop): end the run, drop queued bag moves, and back out of the moogle's menu if you are
    -- still in it. Works with no run going too. Returns what it did. The slips still go back; said again, they stay.
    function r.Reset()
        local did = {}
        if run ~= nil then
            stop() -- leaves the menu itself
            did[#did + 1] = 'run stopped'
            if keep.open ~= nil then did[#did + 1] = 'leaving the moogle\'s menu' end
            if back.idle ~= nil then did[#did + 1] = 'your slips go back to their bags' end
        elseif keep.open ~= nil then -- one a stopped run left open: again, now
            keep.open.closeAt, keep.open.closes = nil, 0
            close_menu(g.now(), true)
            did[#did + 1] = 'leaving the moogle\'s menu'
        elseif back.idle ~= nil then
            back.idle, back.fill = nil, nil
            did[#did + 1] = 'slips left in Inventory'
        elseif (lastMenu ~= nil) and (g.status() == 4) and (lastMenu.zone == g.zone()) and (g.porter() ~= nil)
            and (g.porter().index == lastMenu.npcIndex) then -- (by that same moogle: not some other NPC's menu)
            answer(lastMenu, M.LEAVE)
            did[#did + 1] = 'left the moogle\'s menu'
        end
        if (g.cancelMoves ~= nil) and g.moving() then g.cancelMoves(); did[#did + 1] = 'bag moves dropped' end
        bye = nil
        g.listen(false)
        return did
    end
    -- What /meeb swap would do now, in a run's order, moving and trading nothing. Each part: { { name, items = { names } } },
    -- sorted by name. pack: by slip; unpack: by slip; fill: by the bag each piece goes to. short: pieces fill finds no
    -- room for, 'Name (bag it is in)'. Only slips you carry in a bag you can open here count, as in a run. Fill is
    -- planned on your bags as they are now: pieces unpack would take off a slip are not in it yet.
    function r.Preview()
        if run ~= nil then return nil, run.label .. ' is running' end
        local function group(map)
            local out = {}
            for k, list in pairs(map) do
                table.sort(list)
                out[#out + 1] = { name = k, items = list }
            end
            table.sort(out, function(a, b) return a.name < b.name end)
            return out
        end
        local res = {}
        run = { label = 'Preview', steps = {}, orders = orders() } -- fill_plan and wanted_ids read run
        local ok, err = pcall(function()
            bag_prefs(run)
            local items = g.scan()
            local packed = {}
            for sid, t in pairs(pack_candidates(items, run.orders)) do
                local list = {}
                for _, c in ipairs(t.items) do list[#list + 1] = g.nameOf(c.id) end
                packed[g.nameOf(sid)] = list
            end
            res.pack = group(packed)
            res.out = r.LeftOut() or {}
            local want, taken = wanted_ids(items), {}
            for sid, slip in pairs(my_slips(items)) do
                for _, iid in ipairs(M.OnSlip(g.slips, sid, slip.extra or '', 1)) do
                    if want[iid] then
                        local k = g.nameOf(sid)
                        taken[k] = taken[k] or {}
                        table.insert(taken[k], g.nameOf(iid))
                    end
                end
            end
            res.unpack = group(taken)
            local filled = {}
            for _, m in ipairs(fill_plan()) do
                local k = (g.bagName ~= nil) and g.bagName(m[2]) or tostring(m[2])
                filled[k] = filled[k] or {}
                table.insert(filled[k], g.nameOf(m[1].id))
            end
            res.fill, res.short = group(filled), {}
            for _, c in ipairs(run.short) do
                res.short[#res.short + 1] = g.nameOf(c.id) .. ' (' .. g.bagName(c.bag) .. ')'
            end
        end)
        run = nil
        if not ok then return nil, tostring(err) end
        return res
    end
    -- steps: list of 'unpack', 'fill', 'pack'
    function r.Start(label, steps)
        if run ~= nil then g.err(run.label .. ' is still running.'); return false end
        run = { label = label, steps = steps, orders = orders() }
        back.tries, back.landed, back.idle, back.fill = {}, {}, nil, nil -- (slips a stopped run left out: this one uses them, then puts them back)
        -- no gear put on while a run goes (dev 12-21: the idle / town set put on what came off a slip into Inventory,
        -- and worn gear can't move, so it stayed there): every slot held until the run and its bag moves are done
        if (g.hold ~= nil) and not g.holding then g.holding = true; pcall(g.hold, true) end
        local bad1, bad2 = bag_prefs(run)
        if #bad1 > 0 then g.err(label .. ': GearBags takes Inventory and Wardrobe 1-8 only; left out: '
            .. table.concat(bad1, ', ') .. '.') end
        if #bad2 > 0 then g.err(label .. ': PutAwayBags takes Satchel, Sack, Case, Safe, Safe 2, Locker, Storage only; '
            .. 'left out: ' .. table.concat(bad2, ', ') .. '.') end
        if g.free(0) == 0 then -- said at once; the run goes on (Get gear can free some by moving gear to the Wardrobes)
            g.err(label .. ': Inventory is full, so not everything may fit.')
        end
        g.listen(true)
        next_step()
        return true
    end
    -- A run stopped early, or the job changed in the middle of one: its slips still go back, once you're out of the
    -- moogle's menu and your bags read (r.Resume: from a new job file's load, after its own Get gear had time to start).
    local function tick_home(now)
        if g.moving() or in_menu() or ((g.loading ~= nil) and g.loading()) then back.at = now + M.SETTLE; return end
        if now < back.at then return end
        back.at = now + M.SETTLE
        local items, seen, missing = g.scan(), {}, false
        for _, c in ipairs(items) do seen[c.id] = true end
        for sid in pairs(homes()) do if not seen[sid] then missing = true end end
        if missing and (now - back.idle < M.BACK_WAIT) then return end -- (zoning: the bags aren't read yet)
        local n, stay = put_back(items)
        if n > 0 then return end
        back.idle = nil
        local said, why = back_words(stay)
        if said ~= nil then g.say('Slips: ' .. said .. '.') end
        if why ~= nil then g.err('Slips: ' .. why .. '.') end
        local f = back.fill
        back.fill = nil
        if (f ~= nil) and r.Start(f.label, { f.step }) then run.resumed = true end
    end
    function r.Resume(wait)
        if (run ~= nil) or (next(homes()) == nil) then return false end
        back.tries, back.landed, back.idle, back.at = {}, {}, g.now(), g.now() + (wait or M.SETTLE)
        g.listen(true)
        return true
    end
    -- A menu the last job file's run left open (it was unloaded in the middle): closed from here on.
    function r.MenuOpen() return keep.open ~= nil end
    function r.CloseMenu()
        if keep.open == nil then return false end
        g.listen(true)
        return true
    end
    -- The line of a run you walked away from: what got done and what didn't.
    local function say_bye()
        local b = bye
        bye = nil
        if run ~= nil then return end
        run = b.run -- (the counts read run)
        local ok, line = pcall(function()
            local items, t = g.scan(), {}
            local packing = run.step == 'pack'
            for _, st in ipairs(run.steps) do if st == 'pack' then packing = true end end
            local left = 0
            for _, c in pairs(pack_candidates(items, run.orders)) do left = left + #c.items end
            if (run.before ~= nil) and (run.step == 'pack') then -- (the last trade may have gone through as you left)
                local c = pack_candidates(items, run.orders)[run.sid]
                if (run.st == 'menu') or (run.st == 'store_send') or (run.st == 'storing') or (run.st == 'traded') then
                    run.stored = (run.stored or 0) + math.max(0, run.before - ((c ~= nil) and #c.items or 0))
                end
            end
            if packing or ((run.stored or 0) > 0) then
                t[#t + 1] = plural(run.stored or 0, 'piece', 'pieces') .. ' packed' .. (packing and (', ' .. left .. ' left') or '')
            end
            if run.step == 'unpack' then
                local n, want = 0, wanted_ids(items)
                for sid, slip in pairs(my_slips(items)) do
                    for _, iid in ipairs(M.OnSlip(g.slips, sid, slip.extra or '', 1)) do if want[iid] then n = n + 1 end end
                end
                t[#t + 1] = (run.took or 0) .. ' off your slips, ' .. n .. ' still on them'
            end
            return table.concat(t, '; ')
        end)
        local label = run.label
        run = nil
        g.err(label .. ': ' .. b.why .. ((ok and (line ~= '')) and (' ' .. line .. '.') or '')
            .. ' Run it again by the moogle for the rest.')
    end
    function r.ForgetSlips() back.idle, back.fill = nil, nil end -- (after a fault: nothing more is tried)
    function r.Tick()
        local t = g.now()
        track(t)
        if (sent ~= nil) and (t - sent.at > M.LATE) then sent = nil end
        if (keep.open ~= nil) and ((run == nil) or keep.open.late) then -- nothing else goes on until you're out of it
            close_menu(t)
            return
        end
        if (run == nil) and (bye ~= nil) and (t >= bye.at) then say_bye() end
        if (run == nil) and (back.idle ~= nil) then tick_home(t) end
        if run == nil then
            if g.holding and not ((g.moving ~= nil) and g.moving()) then
                g.holding = false
                if g.hold ~= nil then pcall(g.hold, false) end
            end
            return
        end
        local now = g.now()
        if in_menu() then run.eventAt = now end -- (tick_fill waits M.SETTLE after the last of it)
        if (run.step == 'fill') or (run.step == 'tidy') then tick_fill(now)
        elseif run.step == 'unpack' then tick_unpack(now)
        elseif run.step == 'pack' then tick_pack(now)
        elseif run.step == 'slips' then tick_slips(now) end
    end
    -- Incoming 0x032 / 0x033 / 0x034 / 0x05C. Returns true to block the packet (the moogle's menu, while we answer it).
    function r.OnPacket(id, data)
        if (id == 0x32) or (id == 0x33) then keep.open = nil; return false end -- another talk starts: ours is over
        if id == 0x34 then
            local index, menu = struct_u16(data, 0x28), struct_u16(data, 0x2C)
            local mine = (sent ~= nil) and (index == sent.npcIndex) and (g.now() - sent.at <= math.max(M.RETRY, M.LATE))
            local waiting = (run ~= nil) and ((run.step == 'unpack') or (run.step == 'pack')) and (run.st == 'traded')
            if not mine then keep.open = nil; return false end
            local expect = sent.menu
            sent.n = sent.n - 1
            if sent.n <= 0 then sent = nil end
            if menu ~= expect then -- not ours: the menu shows as usual, and nothing is answered for it
                lastMenu, keep.open = nil, nil
                if waiting then
                    stop(string.format('the Porter Moogle\'s menu is %d, not %s; stopped.', menu, tostring(expect)), true)
                end
                return false
            end
            keep.open = { npcId = struct_u32(data, 0x04), npcIndex = index, menuId = menu, zone = g.zone(), at = g.now(),
                storing = menu == M.STORE_MENU[g.zone()], label = (run ~= nil) and run.label or nil }
            lastMenu = keep.open
            if not waiting then -- its run stopped, or a trade sent twice was answered twice: closed (r.Tick), never shown
                keep.open.late = true
                keep.open.storing = keep.open.storing and (run == nil)
                return true
            end
            run.menuId, run.npcIndex, run.npcId = menu, index, keep.open.npcId
            if run.step == 'unpack' then
                local sid = M.SLIP_IDS[(string.byte(data, 0x24 + 1) or 0) + 1]
                run.menu = (sid ~= nil) and M.OnSlip(g.slips, sid, data, 0x08 + 1) or {}
            end
            run.st, run.at = 'menu', g.now()
            return true
        end
        if (run == nil) or ((run.step ~= 'unpack') and (run.step ~= 'pack')) then return false end
        if (id == 0x5C) and (run.step == 'unpack') and ((run.st == 'request') or (run.st == 'requested')) then
            local sid = struct_u16(data, 0x1C)
            if g.slips[sid] ~= nil then run.menu = M.OnSlip(g.slips, sid, data, 0x04 + 1) end
        end
        return false
    end
    return r
end

-- == The game's side ==
-- Within Porter's reach of a Porter Moogle (Porter data.lua GetPorterIndex): its entity index and server id, or nil.
function M.Porter()
    local ent = AshitaCore:GetMemoryManager():GetEntity()
    for i = 1, 0x400 do
        if (ent:GetRawEntity(i) ~= nil) and (ent:GetName(i) == 'Porter Moogle') and (ent:GetDistance(i) < 35) then
            return { index = i, id = ent:GetServerId(i) }
        end
    end
    return nil
end
function M.PorterNear() return M.Porter() ~= nil end
-- Slips a run brought to Inventory and didn't put back (the job changed in the middle of it).
-- The moogle's menu a run left open when its job file was unloaded.
function M.MenuOpen() return (type(GcMoogleOpen) == 'table') and (GcMoogleOpen.open ~= nil) end
function M.SlipsOut() return (type(GcSlipHomes) == 'table') and (next(GcSlipHomes.bags or {}) ~= nil) end

-- engine: gcinclude (Say, Err, StackOf...); gcmove, slips, augmentInfo: the modules.
function M.Game(engine, gcmove, slips, augmentInfo, listen)
    local res = AshitaCore:GetResourceManager()
    local nameIds = nil -- lowercase name -> ids a slip holds (Porter integration.lua CreateItemList)
    local g = { slips = slips, bits = ashita.bits.unpack_be, listen = listen, now = os.clock,
        say = engine.Say, err = engine.Err, available = gcmove.Available, free = gcmove.Free,
        bagPrefs = function() local st = engine.settings or {}; return st.GearBags, st.PutAwayBags end,
        packExclude = function() local st = engine.settings or {}; return st.PackExclude end,
        bagName = function(b) return gcmove.BAG_NAMES[b] or tostring(b) end, loading = gcmove.Loading,
        move = gcmove.Move, moving = gcmove.Busy, cancelMoves = gcmove.Cancel, porter = M.Porter, refused = gcmove.Refused, flagOff = gcmove.FlagOff, trim = gcmove.Trim, spare = gcmove.Spare,
        putExtras = function() return (engine.settings or {}).PutAwayExtras ~= false end,
        hold = engine.MoogleHold }
    if type(GcMoogleOpen) ~= 'table' then GcMoogleOpen = {} end -- (a global: outlives a job file's load, as GcSlipHomes)
    g.keep = GcMoogleOpen
    -- GcSlipHomes: a global, so it outlives a job file's load (as GcLastJob); one character's at a time
    function g.homes()
        local who = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0) or 0
        if (type(GcSlipHomes) ~= 'table') or ((who ~= 0) and (GcSlipHomes.who ~= who)) then
            GcSlipHomes = { who = who, bags = {} }
        end
        return GcSlipHomes.bags
    end
    function g.scan()
        local inv, out = AshitaCore:GetMemoryManager():GetInventory(), {}
        for _, bag in ipairs(M.ALL_BAGS) do
            for i = 1, (gData.GetContainerMax(bag) or 0) do
                local it = inv:GetContainerItem(bag, i)
                if (it ~= nil) and (it.Id ~= 0) and (it.Id ~= 65535) and ((it.Count or 0) > 0) then
                    local r = res:GetItemById(it.Id)
                    local name = (r ~= nil) and (r.Name ~= nil) and r.Name[1] or nil
                    out[#out + 1] = { bag = bag, index = i, id = it.Id, count = it.Count, flags = it.Flags,
                        extra = it.Extra, lname = (name ~= nil) and string.lower(name) or '',
                        gear = (r ~= nil) and ((r.Slots or 0) > 0) or false,
                        weapon = (r == nil) or (bit.band(r.Slots or 0, 0x0F) ~= 0), -- Main, Sub, Range, Ammo
                        stack = (r ~= nil) and (r.StackSize or 1) or 1, raw = it }
                end
            end
        end
        return out
    end
    function g.augOf(c)
        if c.aug == nil then
            local a = (augmentInfo ~= nil) and augmentInfo.Read(c.raw, gData.GetAugment) or nil
            c.aug = (a ~= nil) and { path = a.path, rank = a.rank, augs = a.augs } or false
        end
        return c.aug or nil
    end
    function g.ids(lname)
        if nameIds == nil then
            nameIds = {}
            for _, sid in ipairs(M.SLIP_IDS) do
                for _, iid in ipairs(slips[sid] or {}) do
                    local r = (iid ~= 0) and res:GetItemById(iid) or nil
                    if (r ~= nil) and (r.Name ~= nil) and (r.Name[1] ~= nil) and ((r.StackSize or 1) == 1) then
                        local k = string.lower(r.Name[1])
                        nameIds[k] = nameIds[k] or {}
                        table.insert(nameIds[k], iid)
                    end
                end
            end
        end
        return nameIds[lname] or {}
    end
    function g.nameOf(id)
        local r = res:GetItemById(id)
        return ((r ~= nil) and (r.Name ~= nil) and r.Name[1]) or tostring(id)
    end
    function g.status()
        local mm = AshitaCore:GetMemoryManager()
        return mm:GetEntity():GetStatus(mm:GetParty():GetMemberTargetIndex(0))
    end
    function g.zone() return AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0) end
    function g.send(id, bytes) AshitaCore:GetPacketManager():AddOutgoingPacket(id, bytes) end
    return g
end

-- Events registered on first use, idle until Uninstall (gcinclude's unload), as gcmove's pump does.
local registered = false
function M.Install(engine, gcmove, slips, augmentInfo, orders)
    local runner
    local function listen(on)
        if (not on) or registered then return end
        registered = true
        ashita.events.register('d3d_present', 'gcmoogle_tick', function()
            local ok, e = xpcall(runner.Tick, debug.traceback)
            if not ok then -- a fault every frame would spam: stop, say it once
                runner.Cancel()
                runner.ForgetSlips()
                engine.Crash('Get gear / Pack stopped', e)
            end
        end)
        ashita.events.register('packet_in', 'gcmoogle_in', function(e)
            if (e.id ~= 0x34) and (e.id ~= 0x5C) and (e.id ~= 0x32) and (e.id ~= 0x33) then return end
            local ok, block = pcall(runner.OnPacket, e.id, e.data)
            if ok and block then e.blocked = true end
        end)
    end
    runner = M.New(M.Game(engine, gcmove, slips, augmentInfo, listen), orders)
    return runner
end
function M.Uninstall()
    if not registered then return end
    registered = false
    ashita.events.unregister('d3d_present', 'gcmoogle_tick')
    ashita.events.unregister('packet_in', 'gcmoogle_in')
end

return M

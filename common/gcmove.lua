-- Moving gear between bags, one leg at a time, each confirmed before the next goes.
--
-- How a leg goes (outgoing 0x029, atom0s XiPackets GP_CLI_COMMAND_ITEM_MOVE: ItemNum u32 @4, Category1 @8,
-- Category2 @9, ItemIndex1 @10, ItemIndex2 @11; 82 = 0x52 when moving to another container):
--   - always the packet itself, for that exact slot: two augmented copies of one item move the one asked for.
--     (Before 12-24 a loaded Bellhop plugin was asked instead, /bh get / put; its own "no space" refusals then showed
--     up as MeebSwap's, so MeebSwap no longer calls Bellhop at all.)
-- A move between two bags that aren't Inventory goes through Inventory.
-- Paced: one leg in flight, then MOVE_GAP before the next (a burst of item moves reads as a flood to the server).
-- Dropping (M.Drop) goes through the same queue: outgoing 0x028 (atom0s XiPackets GP_CLI_COMMAND_ITEM_DUMP: ItemNum
-- u32 @4, Category @8, ItemIndex @9; 12 bytes), from Inventory only, as the game's own menu, each confirmed (Inventory
-- holds less of it) before the next.
-- Bags you can reach from here: LuAshitacast's gData.GetContainerAvailable (Mog House / Nomad Moogle for Safe,
-- Storage, Locker, Safe 2; account flags for Satchel and Wardrobes 3-8).
local M = {}

M.BAG_NAMES = { [0] = 'Inventory', 'Safe', 'Storage', 'Temporary', 'Locker', 'Satchel', 'Sack', 'Case', 'Wardrobe',
    'Safe 2', 'Wardrobe 2', 'Wardrobe 3', 'Wardrobe 4', 'Wardrobe 5', 'Wardrobe 6', 'Wardrobe 7', 'Wardrobe 8' }
M.WARDROBES = { 8, 10, 11, 12, 13, 14, 15, 16 }
M.STORE_BAGS = { 5, 6, 7, 1, 9, 4, 2 } -- Satchel, Sack, Case, Safe, Safe 2, Locker, Storage: where unused gear goes
M.TO_BAGS = { 5, 6, 7, 1, 9, 4, 2, 0, 8, 10, 11, 12, 13, 14, 15, 16 } -- every bag a piece can go to: those, then
-- Inventory and the Wardrobes (not Temporary); the ones in reach here are offered (M.Available)

local MOVE_GAP = 0.25 -- s between legs
local LEG_WAIT = 6 -- s for a sent leg to land before it counts as refused
local OFF_WAIT = 4 -- s for a piece taken off to leave its slot
local LEG_TRIES = 3 -- sends of one leg before it counts as refused (dev 12-24: 3 pieces 'not moved' right after the
-- moogle's event, the 7 after them fine); each try looks first whether the last one landed late (never moved twice)
local RETRY_GAP = 1 -- s before a leg is sent again
local ZONE_WAIT = 60 -- s a leg waits while you zone (your bags read empty then: 'no longer in Inventory', dev 12-27)
local ZONE_SETTLE = 4 -- s more after it, for the bags to come in
local EVENT_WAIT = 20 -- s a leg waits while you are in an event (an NPC's menu: the server moves nothing then)
-- Flags the game sets on an item that can't move (Bellhop skips the same): equipped, in your bazaar, equipped LS
-- (Windower packets/fields.lua enum itemstat: 0x05 Equipped, 0x13 Active linkshell, 0x19 Bazaaring)
local STUCK = { [5] = 'equipped', [19] = 'an equipped linkshell', [25] = 'in your bazaar' }
M.STUCK = STUCK

local inc = nil -- gcinclude: Say / Err and the slot locks (M.SetEngine)
local legs, active, nextAt, report = {}, nil, 0, nil
local unplaced = 0 -- pieces of a Get gear run that had no place after all in the last run of moves (M.Refused)
local strikes, refused = {}, {} -- bag -> the pieces refused there since one last landed; the bags given up on (M.Refused)
local registered = false -- the d3d_present pump
local homes = {} -- slot kept empty -> { id, name, extra, bag }: the piece taken off there and the bag it came from
local zoneSince = nil -- when the zoning now going on was first seen
local releaseAfter = false -- unlock the kept slots once the put-back moves are done
M.OnChange = nil -- fn(): the bags changed (the editor rescans)
M.OnReport = nil -- fn(text, bad): how a run of moves went (the companion link)

function M.SetEngine(include) inc = include end

local function inventory() return AshitaCore:GetMemoryManager():GetInventory() end
local function say(t) if inc ~= nil then inc.Say(t) else print('[MeebSwap] ' .. t) end end
local function err(t) if inc ~= nil then inc.Err(t) else print('[MeebSwap] ' .. t) end end

-- Wardrobe 3-8 are optional services: yours only while the account flag for each is on (LuAshitacast's data.lua; XiPackets
-- 0x001C, Container Access), and LuAshitacast wears nothing from one whose flag is off. A size alone says nothing: when the
-- service ends the bag and what is in it still show (Square Enix support, FAQ 78032) but nothing goes in or out. From 12-19
-- to 12-30 a size was enough here: gear was sent to such a bag and the server refused every piece (dev 12-30).
function M.Available(bag)
    if bag == 3 then return false end
    return gData.GetContainerAvailable(bag) == true
end

-- Wardrobe 3-8 whose account flag is off, though LuAshitacast's ForceEnableBags setting opens it (a server without the
-- flags needs that). Still tried, but once one of them refuses gear, none of them is yours.
function M.FlagOff(bag)
    if (bag < 11) or (bag > 16) then return false end
    local ok, flags = pcall(function() return gData.GetAccountFlags() end)
    return ok and (type(flags) == 'number') and (math.floor(flags / 2 ^ (bag - 9)) % 2 == 0)
end

-- Usable slots in a bag: Ashita's size as is, for every bag (as atom0s' invmon shows it; seen in game: a full
-- Inventory and a full Wardrobe both read 80). Capped at 80; over 81 (the game's own most, XiPackets 0x001C) is no size.
function M.Size(bag)
    local n = inventory():GetContainerCountMax(bag) or 0
    if (n < 0) or (n > 81) then return 0 end
    return (n > 80) and 80 or n
end

function M.Free(bag)
    local used, size = 0, M.Size(bag)
    local inv = inventory()
    for i = 1, size do
        local it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id ~= 0) and (it.Id ~= 65535) and ((it.Count or 0) > 0) then used = used + 1 end
    end
    return math.max(0, size - used)
end

-- The copy at bag/index if it is still the one (same id and extra data), else where that copy is now in bag, or nil.
local function find(bag, index, id, extra)
    local inv = inventory()
    local it = (index ~= nil) and inv:GetContainerItem(bag, index) or nil
    if (it ~= nil) and (it.Id == id) and ((extra == nil) or (it.Extra == extra)) and ((it.Count or 0) > 0) then
        return it, index
    end
    for i = 1, (gData.GetContainerMax(bag) or 0) do
        it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id == id) and ((extra == nil) or (it.Extra == extra)) and ((it.Count or 0) > 0) then
            return it, i
        end
    end
    return nil
end

-- How many of this copy (same id and extra data) a bag holds.
local function count_of(bag, id, extra)
    local n, inv = 0, inventory()
    for i = 1, (gData.GetContainerMax(bag) or 0) do
        local it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id == id) and ((extra == nil) or (it.Extra == extra)) then n = n + (it.Count or 0) end
    end
    return n
end

local function copies_in(bag, id)
    local n, inv = 0, inventory()
    for i = 1, (gData.GetContainerMax(bag) or 0) do
        local it = inv:GetContainerItem(bag, i)
        if (it ~= nil) and (it.Id == id) and ((it.Count or 0) > 0) then n = n + 1 end
    end
    return n
end

-- The packet: 12 bytes, header id 0x029 with size 3 (dwords) in its top 7 bits, sync 0.
local function send_packet(from, to, index, count)
    local p = { 0x29, 0x06, 0x00, 0x00,
        count % 256, math.floor(count / 256) % 256, math.floor(count / 65536) % 256, math.floor(count / 16777216) % 256,
        from, to, index, 0x52 }
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x29, p)
end

-- The drop packet: 12 bytes, header id 0x028 with size 3 (dwords) in its top 7 bits, sync 0; Category 0 (Inventory).
local function send_drop(index, count)
    local p = { 0x28, 0x06, 0x00, 0x00,
        count % 256, math.floor(count / 256) % 256, math.floor(count / 65536) % 256, math.floor(count / 16777216) % 256,
        0, index, 0x00, 0x00 }
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x28, p)
end

local function send(leg, it, index)
    local count = leg.count or it.Count or 1
    send_packet(leg.from, leg.to, index, count)
end

-- The equip slot (LAC's 1-16) wearing bag/index, or nil.
local function worn_slot(bag, index)
    local inv = inventory()
    for s = 0, 15 do
        local e = inv:GetEquippedItem(s)
        if (e ~= nil) and ((e.Index or 0) ~= 0) and (bit.band(e.Index, 0xFF) == index)
            and (math.floor(bit.band(e.Index, 0xFF00) / 256) == bag) then
            return s + 1
        end
    end
    return nil
end

-- In an event (entity status 4: an NPC's menu or a cutscene), as gcmoogle's in_menu reads it.
local function in_event()
    local ok, st = pcall(function()
        local mm = AshitaCore:GetMemoryManager()
        return mm:GetEntity():GetStatus(mm:GetParty():GetMemberTargetIndex(0))
    end)
    return ok and (st == 4)
end

-- Zoning, or Inventory not read yet after it.
function M.Loading()
    local ok, z = pcall(function() return AshitaCore:GetMemoryManager():GetPlayer():GetIsZoning() end)
    if ok and (z ~= nil) and (z ~= 0) then return true end
    return M.Size(0) == 0
end

local function slot_name(s) return (inc ~= nil) and inc.SlotName(s) or tostring(s) end

-- Take a worn piece off and keep its slot empty (lock owner 'move') until M.Release. False: someone else holds it.
local function take_off(slot, leg)
    if inc == nil then return false, 'MeebSwap is not loaded' end
    local owners = inc.LockedSlots[slot] or {}
    for o in pairs(owners) do
        if (o ~= 'move') and not ((leg.takeOff == 'run') and (o == 'getgear')) then
            return false, slot_name(slot) .. ' is locked (' .. tostring(inc.LockOwnerFix(o, slot)) .. ' first)'
        end
    end
    if inc.HeldSlots[slot] ~= nil then return false, slot_name(slot) .. ' is held for your TP' end
    -- LuAshitacast skips a disabled slot even for a force equip and 'remove' (equip.lua CheckEquipTable,
    -- PrepareEquip): free it, take the piece off, then lock it
    gState.Disabled[slot] = false
    gFunc.ForceEquipSet({ [slot_name(slot)] = 'remove' })
    if leg.takeOff == 'run' then gState.Disabled[slot] = true; return true end -- Get gear holds every slot itself and lets
    -- go at its end; the piece is worn again from its new bag then, so nothing is put back here
    inc.LockSlots({ slot }, 'move')
    homes[slot] = { id = leg.id, name = leg.name, extra = leg.extra, bag = leg.from } -- Release puts it back
    return true
end

-- The slots kept empty for moves, by name.
function M.Kept()
    local out = {}
    for slot, owners in pairs((inc ~= nil) and inc.LockedSlots or {}) do
        if owners.move then out[#out + 1] = slot_name(slot) end
    end
    table.sort(out)
    return out
end

local function unlock_kept()
    releaseAfter = false
    homes = {}
    local freed = inc.UnlockSlots(nil, 'move')
    if #freed > 0 then say('Moves: ' .. #freed .. ' slot' .. ((#freed == 1) and '' or 's') .. ' swap again.') end
end

-- Put each piece taken off for a move back in the bag it came from (found in Inventory by its data, or, augmented
-- since, as the only copy of its id there), then let the kept slots swap again. Left where it is when it isn't in
-- Inventory (moved by hand) or two copies could be it.
function M.Release()
    if inc == nil then return end
    local back, unsure = {}, {}
    for _, h in pairs(homes) do
        if h.bag ~= 0 then
            local it, index = find(0, nil, h.id, h.extra)
            if (it == nil) and (copies_in(0, h.id) == 1) then it, index = find(0, nil, h.id, nil) end
            if it ~= nil then
                back[h.bag] = back[h.bag] or {}
                table.insert(back[h.bag], { bag = 0, index = index, id = h.id, name = h.name, extra = it.Extra })
            elseif copies_in(0, h.id) > 1 then
                unsure[#unsure + 1] = h.name
            end
        end
    end
    if #unsure > 0 then err('Moves: not put back, two copies in Inventory: ' .. table.concat(unsure, ', ')) end
    local queued = 0
    for bag, pieces in pairs(back) do queued = queued + (M.Move(pieces, bag)) end
    if queued > 0 then
        releaseAfter = true -- after they land: unlocked now, a set could wear one from Inventory and pin it there
        say('Moves: putting ' .. queued .. ((queued == 1) and ' piece' or ' pieces') .. ' back, then the slots swap '
            .. 'again.')
    else
        unlock_kept()
    end
end

function M.Busy() return (active ~= nil) or (#legs > 0) or (report ~= nil) end -- (report: its line not said yet;
-- Get gear's own end line waits for it, dev 12-24 'bag moves done' came before 'Moved 7 of 7')
function M.Pending() return #legs + ((active ~= nil) and 1 or 0) end
-- The bags the server would move nothing into (or out of) in the last run of moves: { [bag] = true }; and how many of
-- that run's opts.run pieces were given back for it, or because their bag had filled up.
-- Read once: the next call starts empty.
function M.Refused()
    local r, n = refused, unplaced
    refused, unplaced = {}, 0
    return r, n
end
function M.Cancel()
    legs, active, strikes = {}, nil, {}
    if report ~= nil then report.cancelled = true end
end

local pump -- below
local start_pump -- below

local function finish()
    local r = report
    report = nil
    if r == nil then return end
    local parts = {}
    if r.asked > 0 then parts[#parts + 1] = 'Moved ' .. r.moved .. ' of ' .. r.asked .. ((r.asked == 1) and ' piece' or ' pieces') end
    if (r.askedDrop or 0) > 0 then
        parts[#parts + 1] = 'Dropped ' .. (r.dropped or 0) .. ' of ' .. r.askedDrop .. ((r.askedDrop == 1) and ' item' or ' items')
    end
    if #(r.trimmed or {}) > 0 then parts[#parts + 1] = 'Put away past Packer\'s counts: ' .. table.concat(r.trimmed, ', ') end
    local t = table.concat(parts, '; ')
    if #r.failed > 0 then -- by reason: 'A, B: why; C: why'
        local by, order = {}, {}
        for _, f in ipairs(r.failed) do
            if by[f[2]] == nil then by[f[2]] = {}; order[#order + 1] = f[2] end
            table.insert(by[f[2]], f[1])
        end
        for i, why in ipairs(order) do order[i] = table.concat(by[why], ', ') .. ': ' .. why end
        t = t .. ((t ~= '') and '. ' or '') .. 'Not done: ' .. table.concat(order, '; ')
    end
    if r.cancelled then t = t .. ' (stopped)' end
    if (#r.failed > 0) or r.cancelled then err(t) elseif (not r.quiet) and (t ~= '') then say(t) end -- ('': a trim
    -- with no whole stack to spare: nothing to say) -- quiet: the caller says it
    if M.OnReport ~= nil then pcall(M.OnReport, t, (#r.failed > 0) or r.cancelled) end -- the companion app (gclink)
    if releaseAfter and (inc ~= nil) then unlock_kept() end
    if M.OnChange ~= nil then pcall(M.OnChange) end
end

local trim_send, trim_landed -- below: Packer extras put away (M.Trim)

local function drop_piece(leg) -- the rest of this piece's route goes with it
    local keep = {}
    for _, l in ipairs(legs) do if l.piece ~= leg.piece then keep[#keep + 1] = l end end
    legs = keep
end
local function fail(leg, why)
    if report ~= nil then report.failed[#report.failed + 1] = { leg.name, why } end
    drop_piece(leg)
end
local function give_back(leg) -- (leg.run: the caller plans this piece again, so it isn't a failed one)
    unplaced = unplaced + 1
    if report ~= nil then report.asked = report.asked - 1 end
end

-- A leg the server didn't make. Is it the piece or the bag? The next piece for that bag is tried once: it lands, and only
-- the first is said as not done; it doesn't (or there is no other), and the bag is given up on: nothing more is sent to it.
-- (dev 12-30: 9 pieces for a bag that takes none, 3 tries of 6 s each). leg.run (gcmoogle): nothing said here, it plans
-- the pieces again without that bag.
local WHY = 'the server did not move it (a menu open, or the bag full?)'
local function suspect(leg) return (leg.to ~= 0) and leg.to or leg.from end
local function give_up(bag)
    local list = strikes[bag]
    refused[bag], strikes[bag] = true, nil
    local left, seen = {}, {}
    for _, l in ipairs(legs) do
        if (l.drop == nil) and (not l.trim) and (not l.loose) and ((l.to == bag) or (l.from == bag)) and not seen[l.piece] then
            seen[l.piece], left[#left + 1] = true, l
        end
    end
    for _, l in ipairs(left) do drop_piece(l) end
    for i, l in ipairs(list) do table.insert(left, i, l) end
    for _, l in ipairs(left) do
        if l.run then give_back(l)
        elseif report ~= nil then report.failed[#report.failed + 1] = { l.name, 'the server moved nothing ' .. ((l.to == bag) and 'into ' or 'out of ')
            .. M.BAG_NAMES[bag] .. ' (a menu open, or the bag full?)' } end
    end
end
local function strike(leg)
    local bag = suspect(leg)
    strikes[bag] = strikes[bag] or {}
    table.insert(strikes[bag], leg)
    drop_piece(leg)
    if #strikes[bag] >= 2 then give_up(bag) end -- (one alone: at the next piece for it, or when the moves are done)
end

-- landed: the target holds more of it and the source less (an identical copy may sit in either already); a drop:
-- Inventory holds less of it
local function landed(leg)
    if leg.drop ~= nil then return count_of(0, leg.id, leg.extra) < leg.fromN end
    return (count_of(leg.to, leg.id, leg.extra) > leg.toN) and (count_of(leg.from, leg.id, leg.extra) < leg.fromN)
end
local function done(leg, now)
    active, nextAt = nil, now + MOVE_GAP
    if (leg.drop == nil) and (strikes[suspect(leg)] ~= nil) then -- the bag works: it was the piece
        for _, l in ipairs(strikes[suspect(leg)]) do
            if report ~= nil then report.failed[#report.failed + 1] = { l.name, WHY } end
        end
        strikes[suspect(leg)] = nil
    end
    if (report ~= nil) and (leg.drop ~= nil) then report.dropped = (report.dropped or 0) + 1
    elseif leg.last and (report ~= nil) then report.moved = report.moved + 1 end
end

pump = function()
    local now = os.clock()
    if ((active ~= nil) or (legs[1] ~= nil)) and M.Loading() then -- zoning: nothing is sent or given up on until it's over
        zoneSince = zoneSince or now
        if now - zoneSince < ZONE_WAIT then
            nextAt = now + ZONE_SETTLE
            if active ~= nil then active.deadline = nextAt + LEG_WAIT end
            return
        end
    else zoneSince = nil end
    if active ~= nil then
        if (now < nextAt) and (active.deadline > nextAt) then return end -- (just zoned: the bags are coming in)
        local leg = active
        if landed(leg) then
            if leg.trim then trim_landed(leg, now) else done(leg, now) end
        elseif now > leg.deadline then
            active, nextAt = nil, now + MOVE_GAP
            leg.tries = (leg.tries or 1)
            local most = ((not leg.trim) and (leg.drop == nil) and (strikes[suspect(leg)] ~= nil)) and 1 or LEG_TRIES
            if (leg.drop == nil) and (leg.tries < most) then -- again, after a short wait (a drop never is)
                leg.tries, leg.retry = leg.tries + 1, true
                table.insert(legs, 1, leg)
                nextAt = now + RETRY_GAP
            elseif (leg.drop ~= nil) then fail(leg, 'the server did not drop it (a menu open?)')
            elseif leg.trim or leg.loose then fail(leg, WHY)
            else strike(leg) end
        end
        return
    end
    if now < nextAt then return end
    local leg = legs[1]
    if leg == nil then -- all done: say how it went, once
        while next(strikes) ~= nil do give_up((next(strikes))) end
        if report ~= nil then finish() end
        return
    end
    -- the server moves nothing while you are in an NPC's menu: wait it out (it ends, or the leg fails)
    if in_event() then
        leg.eventSince = leg.eventSince or now
        if now - leg.eventSince < EVENT_WAIT then nextAt = now + 0.5; return end
    end
    table.remove(legs, 1)
    -- sent before and timed out: it may have landed late. Then it's done, not sent twice.
    if leg.retry and (leg.fromN ~= nil) and landed(leg) then
        active = leg
        if leg.trim then trim_landed(leg, now) else done(leg, now) end
        return
    end
    if leg.trim then trim_send(leg, now); return end
    -- checks at send time: the bags can have changed since it was queued
    local it, index = find(leg.from, leg.index, leg.id, leg.extra)
    if it == nil then fail(leg, 'no longer in ' .. M.BAG_NAMES[leg.from]); return end
    if leg.drop ~= nil then -- a drop: from Inventory, not worn or otherwise held
        if it.Flags == 5 then fail(leg, 'worn: take it off first'); return end
        if STUCK[it.Flags] ~= nil then fail(leg, STUCK[it.Flags]); return end
        leg.index, leg.extra, leg.deadline = index, leg.extra or it.Extra, now + LEG_WAIT
        leg.fromN = count_of(0, leg.id, leg.extra)
        send_drop(index, math.max(1, math.min(leg.drop, it.Count or 1)))
        active = leg
        return
    end
    if not M.Available(leg.from) then fail(leg, M.BAG_NAMES[leg.from] .. ' is out of reach here'); return end
    if not M.Available(leg.to) then fail(leg, M.BAG_NAMES[leg.to] .. ' is out of reach here'); return end
    if (M.Free(leg.to) < 1) and leg.run then drop_piece(leg); give_back(leg); return end
    if M.Free(leg.to) < 1 then fail(leg, M.BAG_NAMES[leg.to] .. ' is full'); return end
    if (it.Flags == 5) and not leg.takeOff then fail(leg, 'worn now'); return end
    if it.Flags == 5 then -- worn: take it off first (and keep the slot empty), then try again
        local slot = worn_slot(leg.from, index)
        if leg.offSince == nil then
            local ok, why = false, 'worn, but not found in an equip slot'
            if slot ~= nil then ok, why = take_off(slot, leg) end
            if not ok then fail(leg, why or 'worn'); return end
            leg.offSince = now
        elseif now > leg.offSince + OFF_WAIT then
            fail(leg, 'still worn'); return
        end
        table.insert(legs, 1, leg)
        nextAt = now + MOVE_GAP
        return
    end
    if STUCK[it.Flags] ~= nil then fail(leg, STUCK[it.Flags]); return end
    leg.index, leg.extra, leg.deadline = index, leg.extra or ((not leg.loose) and it.Extra or nil), now + LEG_WAIT
    leg.fromN, leg.toN = count_of(leg.from, leg.id, leg.extra), count_of(leg.to, leg.id, leg.extra)
    send(leg, it, index)
    active = leg
end

-- The pump, registered once while there is work (idle when nothing is queued; gcinclude's unload unregisters it).
start_pump = function(queued)
    if (queued > 0) and not registered then
        registered = true
        ashita.events.register('d3d_present', 'gcmove_pump', function()
            local ok, e = xpcall(pump, debug.traceback)
            if not ok then -- a fault every frame would spam: stop the moves, say it once
                M.Cancel()
                if inc ~= nil then inc.Crash('Moves stopped', e) else err('Moves stopped: ' .. tostring(e)) end
                pcall(finish)
            end
        end)
    end
    if (queued == 0) and (active == nil) and (#legs == 0) then
        report = nil
    end
end

-- Queue moves. pieces: { { bag, index, id, name, extra?, loose? } } (extra: the copy's Extra, to know it again; loose:
-- by its id alone, for a storage slip, whose Extra changes as things go on and off it);
-- to: a bag id. Each piece goes through Inventory when neither end is Inventory. opts.takeOff: a worn piece is taken
-- off first and its slot kept empty (lock owner 'move', /meeb move release); else a worn piece isn't moved. 'run':
-- taken off under Get gear's own hold (owner 'getgear'), no slot kept after it. opts.run: a bag that refuses gear isn't
-- said here; the caller reads M.Refused and plans again.
-- Returns how many were queued and why any were not.
function M.Move(pieces, to, opts)
    local queued, skipped = 0, {}
    local fresh = (report == nil)
    if fresh then strikes, refused, unplaced = {}, {}, 0 end
    report = report or { asked = 0, moved = 0, failed = {} }
    -- quiet (gcmoogle's own steps, which say what they do): no "Moved N of N" line when all went well; it joins a
    -- report already going only if that one is quiet too
    if fresh then report.quiet = (opts ~= nil) and (opts.quiet == true) or nil
    elseif not ((opts ~= nil) and (opts.quiet == true)) then report.quiet = nil end
    for _, p in ipairs(pieces) do
        if p.bag == to then
            skipped[#skipped + 1] = p.name .. ': already in ' .. M.BAG_NAMES[to]
        else
            local it = find(p.bag, p.index, p.id, p.extra)
            if it == nil then
                skipped[#skipped + 1] = p.name .. ': not found in ' .. tostring(M.BAG_NAMES[p.bag])
            else
                local piece = {}
                local route = ((p.bag ~= 0) and (to ~= 0)) and { { p.bag, 0 }, { 0, to } } or { { p.bag, to } }
                for i, r in ipairs(route) do
                    legs[#legs + 1] = { piece = piece, from = r[1], to = r[2], index = (i == 1) and p.index or nil,
                        id = p.id, extra = (not p.loose) and it.Extra or nil, loose = p.loose, count = it.Count, name = p.name, last = (i == #route),
                        run = (opts ~= nil) and (opts.run == true), takeOff = (opts ~= nil) and ((opts.takeOff == 'run') and 'run' or (opts.takeOff == true)) }
                end
                queued = queued + 1
            end
        end
    end
    report.asked = report.asked + queued
    start_pump(queued)
    return queued, skipped
end

-- == Packer extras: Inventory down to a count, worked out again before each move ==
-- One leg per item, sent again and again: each time it reads Inventory as it is now (another addon may have merged
-- stacks since: dev 12-24, LootWhore restacked Grape Daifuku and three planned moves found their stack gone), moves
-- the smallest stack whole when it is not more than what's over, and stops when no whole stack fits in what's over.
-- Never fewer than the count; never part of a stack.
-- M.Spare(counts, keep): what whole stacks would go, the same way (the editor's Bags page and Get gear say it first).
function M.Spare(counts, keep)
    local list = {}
    for i, n in ipairs(counts) do list[i] = n end
    table.sort(list)
    local over, put = 0, 0
    for _, n in ipairs(list) do over = over + n end
    over = over - keep
    for _, n in ipairs(list) do
        if n > over - put then break end
        put = put + n
    end
    return put
end
trim_send = function(leg, now)
    local inv = inventory()
    local stacks, total = {}, 0
    for i = 1, (gData.GetContainerMax(0) or 0) do
        local it = inv:GetContainerItem(0, i)
        if (it ~= nil) and (it.Id == leg.id) and ((it.Count or 0) > 0) and ((it.Flags or 0) == 0) then
            stacks[#stacks + 1] = { i = i, n = it.Count }
            total = total + it.Count
        end
    end
    table.sort(stacks, function(a, b) return a.n < b.n end)
    local over = total - leg.keep
    -- whole stacks only (dev 12-24: no part-stack moves, no doubt about what happens): the smallest first, while one
    -- fits in what's over; done when none does (Inventory may stay above the count: never below it)
    if (over <= 0) or (stacks[1] == nil) or (stacks[1].n > over) then -- done
        if (report ~= nil) and ((leg.put or 0) > 0) then
            local where = {}
            for b in pairs(leg.into or {}) do where[#where + 1] = M.BAG_NAMES[b] end
            table.sort(where)
            report.trimmed = report.trimmed or {}
            report.trimmed[#report.trimmed + 1] = leg.name .. ' ' .. leg.put .. ' to ' .. table.concat(where, ' and ')
                .. ' (' .. total .. ' kept)'
        end
        nextAt = now + MOVE_GAP
        return
    end
    local to = nil
    for _, b in ipairs(leg.bags) do if M.Available(b) and (M.Free(b) >= 1) then to = b; break end end
    if to == nil then
        local names = {}
        for _, b in ipairs(leg.bags) do names[#names + 1] = M.BAG_NAMES[b] end
        fail(leg, 'stays in Inventory (' .. total .. '): no room in ' .. table.concat(names, ', '))
        return
    end
    local pick, n = stacks[1], stacks[1].n -- the smallest, whole (the big ones stay: fewer Inventory slots)
    leg.from, leg.to, leg.index, leg.extra = 0, to, pick.i, nil
    leg.fromN, leg.toN = total, count_of(to, leg.id, nil)
    leg.deadline = now + LEG_WAIT
    send_packet(0, to, pick.i, n)
    active = leg
end
trim_landed = function(leg, now)
    leg.put = (leg.put or 0) + math.max(0, leg.fromN - count_of(0, leg.id, nil))
    leg.into = leg.into or {}
    leg.into[leg.to] = true
    active, nextAt = nil, now + MOVE_GAP
    leg.tries, leg.retry, leg.fromN = nil, nil, nil
    table.insert(legs, 1, leg) -- again: what's over now
end

-- items: { { id, name, keep } } (keep: Packer's count); bags: where the extras go, the first with room. A stack that
-- is part of a bazaar or worn isn't counted or moved. Returns how many items were queued.
function M.Trim(items, bags, opts)
    local fresh = (report == nil)
    report = report or { asked = 0, moved = 0, failed = {} }
    if fresh then report.quiet = (opts ~= nil) and (opts.quiet == true) or nil end
    local n = 0
    for _, t in ipairs(items) do
        if (tonumber(t.keep) ~= nil) and (t.keep >= 0) and (t.id ~= nil) then
            legs[#legs + 1] = { trim = true, piece = {}, id = t.id, name = t.name, keep = t.keep, bags = bags,
                last = true }
            n = n + 1
        end
    end
    report.trimAsked = (report.trimAsked or 0) + n
    start_pump(n)
    return n
end

-- Drop (throw away) items from Inventory, paced with the moves. pieces: { { index, id, name, extra?, count? } }
-- (count: how many of that stack; the whole stack when nil). Returns how many were queued and why any were not.
function M.Drop(pieces)
    local queued, skipped = 0, {}
    report = report or { asked = 0, moved = 0, failed = {} }
    for _, p in ipairs(pieces) do
        local it = find(0, p.index, p.id, p.extra)
        if it == nil then
            skipped[#skipped + 1] = tostring(p.name) .. ': not found in Inventory'
        elseif STUCK[it.Flags] ~= nil then
            skipped[#skipped + 1] = tostring(p.name) .. ': ' .. STUCK[it.Flags]
        else
            local n = math.max(1, math.min(tonumber(p.count) or it.Count or 1, it.Count or 1))
            legs[#legs + 1] = { piece = {}, from = 0, drop = n, index = p.index, id = p.id, extra = it.Extra,
                name = p.name, last = true }
            queued = queued + 1
        end
    end
    report.askedDrop = (report.askedDrop or 0) + queued
    start_pump(queued)
    return queued, skipped
end

-- Where gear for a set goes: the first reachable Wardrobe with room (keeps Inventory free), else Inventory.
function M.EquipTarget(need)
    for _, b in ipairs(M.WARDROBES) do
        if M.Available(b) and (M.Free(b) >= (need or 1)) then return b end
    end
    if M.Free(0) >= (need or 1) then return 0 end
    return nil
end

return M

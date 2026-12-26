-- The worn gear's stat totals for MeebUI's meeb Equipment window, by the set editor's own stat code (gceditstats
-- stats.Build, its Stats tab's rows), so both show the same numbers.
-- MeebUI asks by writing hud\<Name>.want (os.time()) about every second while its Equipment window is open; while
-- that is under 5s old, the worn gear is read twice a second and, when it changed, hud\<Name>.stats is rewritten
-- (not .gear: that is gcgear.lua's slot file other boxes read): one "group\tname\ttext" line per row (stats.Build
-- model.rows, nonzero, the editor's group order). Nothing is read
-- or written while MeebUI isn't asking. '#' lines: #items (pieces read), #err (why the totals failed), #aug (a worn
-- piece's augments by item id), #augat (the augments of the piece at 'container,index' on .want's second line).
-- Sources: game slots 0-15 (XiPackets SAVE_EQUIP_KIND) as the editor's slot names (gcsetfile SCREEN); the worn
-- item from IInventory:GetEquippedItem (as gcgear poll); augments by gcaugments Shown with gData.GetAugment, as
-- the set editor's bag scan (gceditbags); the description cleaned as the editor's describe (gceditinspect: element
-- icons and Shift-JIS signs from gceditdata).
local M = {}

local SLOT = { [0] = 'Main', 'Sub', 'Range', 'Ammo', 'Head', 'Body', 'Hands', 'Legs', 'Feet', 'Neck', 'Waist', 'Ear1',
    'Ear2', 'Ring1', 'Ring2', 'Back' }
local mods = nil
local function load()
    if mods == nil then
        local okS, s = pcall(gFunc.LoadFile, 'common\\gceditstats.lua')
        local okA, a = pcall(gFunc.LoadFile, 'common\\gcaugments.lua')
        local okD, d = pcall(gFunc.LoadFile, 'common\\gceditdata.lua')
        local okB, b = pcall(gFunc.LoadFile, 'common\\gcaugmentdata.lua') -- a path's stats at each rank
        mods = (okS and type(s) == 'table') and { stats = s, aug = (okA and type(a) == 'table') and a or nil,
            bundles = (okB and type(b) == 'table') and b or {},
            data = (okD and type(d) == 'table') and d or nil } or false
    end
    return mods
end

local function clean(text)
    local data = mods.data
    if data == nil then return (string.gsub(text, '[\128-\255]', '?')) end
    local d = string.gsub(text, '[\128-\255]([\31-\38])', function(c) return data.ELEM_ICON[string.byte(c)] end)
    d = string.gsub(d, '([\129-\159\224-\252])([\64-\252])', function(a, b)
        return data.SJIS[string.byte(a) * 256 + string.byte(b)] or '?'
    end)
    return (string.gsub(d, '[\128-\255]', '?'))
end

-- A piece's augments by the set editor's own read: the texts its stats count, and the lines MeebUI shows. Path / Rank
-- first (Odyssey, Unity, Sortie...), shown even when the stats can't be read (tester 12-18), then a path's stats at
-- that rank (dev 12-26: Murky Ring showed only 'Path: A', 'Rank: 25').
local function augments_of(it)
    local augs, lines = {}, {}
    if mods.aug == nil then return augs, lines end
    local ok, a = pcall(mods.aug.Shown, it, gData.GetAugment, mods.bundles)
    if not ok or (type(a) ~= 'table') then return augs, lines end
    if a.path ~= nil and tostring(a.path) ~= '' then lines[#lines + 1] = 'Path: ' .. tostring(a.path) end
    if a.rank ~= nil then lines[#lines + 1] = 'Rank: ' .. tostring(a.rank) end
    augs = a.displayAugs or a.augs or augs
    for _, t in ipairs(a.lines or augs) do lines[#lines + 1] = t end
    return augs, lines
end

local lastKey = nil
function M.Tick(dir, name) -- gchud calls it twice a second
    local f = io.open(dir .. name .. '.want', 'r')
    if f == nil then return end
    local at = tonumber(f:read('*l') or '') or 0
    -- a second line 'container,index': a piece from meeb Equipment's slot list (not worn) whose augments MeebUI shows
    -- in its item box (dev 12-18: "selecting equipment ... does not show augments"); written as '#augat'
    local ac, ai = string.match(f:read('*l') or '', '^(%d+),(%d+)')
    ac, ai = tonumber(ac), tonumber(ai)
    f:close()
    if os.time() - at > 5 then lastKey = nil; return end
    if not load() then
        local out = io.open(dir .. name .. '.stats', 'w')
        if out ~= nil then out:write('#err\tthe set editor\'s stat code (gceditstats.lua) did not load'); out:close() end
        return
    end
    local inv, res = AshitaCore:GetMemoryManager():GetInventory(), AshitaCore:GetResourceManager()
    local worn, key = {}, {}
    for slot = 0, 15 do
        local e = inv:GetEquippedItem(slot)
        local index = (e ~= nil) and bit.band(e.Index, 0x00FF) or 0
        local it = (index ~= 0) and inv:GetContainerItem(bit.band(e.Index, 0xFF00) / 256, index) or nil
        local id = ((it ~= nil) and (it.Count > 0) and (it.Id ~= 0) and (it.Id ~= 65535)) and it.Id or 0
        worn[slot] = (id ~= 0) and it or false
        key[#key + 1] = id .. ':' .. ((id ~= 0 and type(it.Extra) == 'string') and it.Extra or '')
    end
    local asked = (ac ~= nil and ai ~= nil and ai > 0) and inv:GetContainerItem(ac, ai) or nil
    if (asked ~= nil) and ((asked.Id == 0) or (asked.Id == 65535) or (asked.Count == 0)) then asked = nil end
    key[#key + 1] = 'at' .. tostring(ac) .. ',' .. tostring(ai) .. ':' .. ((asked ~= nil) and (asked.Id .. ':' ..
        ((type(asked.Extra) == 'string') and asked.Extra or '')) or '')
    key = table.concat(key, '|')
    if key == lastKey then return end
    lastKey = key
    local items = {}
    for slot = 0, 15 do
        local it = worn[slot]
        local r = it and res:GetItemById(it.Id) or nil
        if (r ~= nil) and (r.Name ~= nil) and (type(r.Name[1]) == 'string') then
            local text = (r.Description ~= nil) and (type(r.Description[1]) == 'string') and r.Description[1] or ''
            local augs, shown = augments_of(it)
            items[#items + 1] = { name = r.Name[1], slot = SLOT[slot], id = it.Id, description = clean(text),
                augments = augs, shown = shown }
        end
    end
    local ok, model = pcall(mods.stats.Build, items)
    local lines = { '#items\t' .. #items } -- '#' lines: for MeebUI's note (how many pieces read, or the error)
    if not ok then lines[#lines + 1] = '#err\t' .. string.gsub(tostring(model), '[\t\n]', ' ') end
    for _, item in ipairs(items) do -- each worn piece's augments, for MeebUI's item info: '#aug', id, then '|'-joined
        if #item.shown > 0 then
            lines[#lines + 1] = '#aug\t' .. item.id .. '\t' .. string.gsub(table.concat(item.shown, '|'), '[\t\n]', ' ')
        end
    end
    if asked ~= nil then
        local _, shown = augments_of(asked)
        if #shown > 0 then
            lines[#lines + 1] = '#augat\t' .. ac .. ',' .. ai .. '\t' ..
                string.gsub(table.concat(shown, '|'), '[\t\n]', ' ')
        end
    end
    if ok and (type(model) == 'table') then
        for _, row in ipairs(model.rows or {}) do
            if (row.text ~= nil) and (row.name ~= nil) then
                lines[#lines + 1] = tostring(row.group or 'Other') .. '\t' .. tostring(row.name) .. '\t' .. tostring(row.text)
            end
        end
    end
    local out = io.open(dir .. name .. '.stats', 'w')
    if out ~= nil then out:write(table.concat(lines, '\n')); out:close() end
end

return M

-- settings.LightChecks (off by default): between actions LuAshitacast works out your gear about every 0.4 seconds. With
-- this on, a check is left out while nothing it goes by has changed since the last one: the last one ended with
-- everything already on, no packet came that could change it (gcauto tells: M.Changed), and HP, MP, TP, status,
-- movement, target, pet, job, modes and locks (print_now) are as they were. A full check still runs every EVERY
-- seconds, so what slips past is at most that late.
-- A check that read anything else (the time, the weather, your target's HP: any other gData.Get...) is never left out
-- until one runs without it; nor for a job file that reads the game or the clock itself (AshitaCore, os.time...).
-- Anything you do (cast, weapon skill, ability, shot, item, a command) goes the full way, as always.
local M = {}
local EVERY = 1 -- seconds (not a game value)
-- What a check may read: these come with a packet (Changed) or are in print_now.
local KNOWN = { GetPlayer = true, GetBuffCount = true, GetEquipment = true, GetPet = true, GetPetAction = true,
    GetAction = true, GetActionTarget = true, GetEquipSlot = true, GetAugment = true, GetAugmentResource = true,
    GetAugmentPath = true, GetAugmentSingle = true, GetContainerAvailable = true, GetContainerMax = true,
    GetAccountFlags = true, GetCurrentCall = true, GetCurrentSet = true }
-- Packets that change nothing a check reads: other players and mobs (your pet and your status are in print_now),
-- chat, emotes, party HP (yours is in print_now). Every other one counts as a change; of the actions (0x0028), yours
-- and what lands on you (gcauto). Ids: XiPackets.
M.QUIET = { [0x00D] = true, [0x00E] = true, [0x017] = true, [0x028] = true, [0x05A] = true, [0x0DD] = true, [0x0DF] = true }

local inc, disp = nil, nil
local COMBAT_ONLY = {} -- no status: only whether a fight is on (gcinclude.InCombat)
local changed, other, fullAt = true, false, -100
local was, now_ = {}, {}
local readOf, reads = nil, false -- the job file looked at, and whether it reads the game itself
M.Full, M.Left = 0, 0 -- checks run and left out

function M.Changed() changed = true end

local function print_now(t)
    local mm = AshitaCore:GetMemoryManager()
    local party, player, ent = mm:GetParty(), mm:GetPlayer(), mm:GetEntity()
    local me = party:GetMemberTargetIndex(0)
    t[1], t[2], t[3] = party:GetMemberHP(0), party:GetMemberMP(0), party:GetMemberTP(0)
    t[4], t[5] = party:GetMemberHPPercent(0), party:GetMemberMPPercent(0)
    t[6] = ent:GetStatus(me)
    t[7] = (ent:GetLocalPositionX(me) ~= gState.PositionX) or (ent:GetLocalPositionY(me) ~= gState.PositionY)
    t[8], t[9], t[10] = player:GetMainJob(), player:GetMainJobLevel(), player:GetSubJob()
    t[11] = mm:GetTarget():GetTargetIndex(0)
    t[12] = disp.Version()
    t[13] = inc.InCombat(COMBAT_ONLY)
    local locks, bit_ = 0, 1
    for i = 1, 16 do
        if (gState.Disabled[i] == true) then locks = locks + bit_ end
        if (gState.Encumbrance[i] == true) then locks = locks + bit_ * 65536 end
        bit_ = bit_ * 2
    end
    t[14] = locks
    local pet = ent:GetPetTargetIndex(me)
    t[15] = pet
    if (pet ~= 0) then t[16], t[17], t[18] = ent:GetHPPercent(pet), ent:GetStatus(pet), player:GetPetTP()
    else t[16], t[17], t[18] = 0, 0, 0 end
    t[19] = me
end

local function job_reads() -- the job file reads the game or the clock on its own
    local path = (gProfile ~= nil) and gProfile.FilePath or nil
    if (path == readOf) and (path ~= nil) then return reads end
    readOf, reads = path, true
    local f = (type(path) == 'string') and io.open(path, 'r') or nil
    if (f == nil) then return true end
    local text = string.gsub(f:read('*a') or '', '%-%-[^\n]*', '')
    f:close()
    text = string.gsub(text, 'LoadFile%s*%(%s*[\'"]common[\\/]+gcinclude%.lua[\'"]%s*%)', '') -- every job file's first line
    reads = false
    for _, w in ipairs({ 'AshitaCore', 'ashita%s*[%.%[]', '%f[%w_]os%s*[%.%[]', 'LoadFile', '%f[%w_]require%f[^%w_]',
        '%f[%w_]_G%f[^%w_]', 'gEquip', 'gState', 'math%.random' }) do
        if string.find(text, w) then reads = true end
    end
    return reads
end

local function same()
    if changed or other or (gState.PetAction ~= nil) or (gState.ForceSet ~= nil) then return false end
    if (os.clock() - fullAt) >= EVERY or job_reads() then return false end
    print_now(now_)
    for i = 1, 19 do if (now_[i] ~= was[i]) then return false end end
    return true
end

-- gState.HandleEquipEvent, LuAshitacast's one way into every handler.
function M.Install(gcinclude, gcdisplay)
    inc, disp, changed = gcinclude, gcdisplay, true
    if (gState.GcRawEvent ~= nil) then return end
    gState.GcRawEvent = gState.HandleEquipEvent
    M.Raw = {}
    for name, fn in pairs(gData) do
        if (type(fn) == 'function') and (string.sub(name, 1, 3) == 'Get') and not KNOWN[name] then
            M.Raw[name] = fn
            gData[name] = function(...) other = true return fn(...) end
        end
    end
    gState.HandleEquipEvent = function(event, style)
        if (inc.settings.LightChecks ~= true) then return gState.GcRawEvent(event, style) end
        if (event ~= 'HandleDefault') then
            changed = true
            return gState.GcRawEvent(event, style)
        end
        local ok, unchanged = pcall(same)
        if ok and unchanged then M.Left = M.Left + 1 return end
        if not pcall(print_now, was) then was = {} end -- before: a change during the check counts as one after it
        changed, other, fullAt, inc.AllOn = false, false, os.clock(), false
        M.Full = M.Full + 1
        gState.GcRawEvent(event, style)
        if (inc.AllOn ~= true) then changed = true end -- something went out, or it couldn't be told
    end
end
function M.Uninstall()
    if (gState.GcRawEvent == nil) then return end
    gState.HandleEquipEvent, gState.GcRawEvent = gState.GcRawEvent, nil
    for name, fn in pairs(M.Raw or {}) do gData[name] = fn end
end

return M

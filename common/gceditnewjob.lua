-- /meeb edit's file menu: a new job file for any job, without a text editor. From your gear (/meeb build: the example
-- with only what you own, as a draft to fill), the example as it is, or the example's sets emptied (its set names,
-- handlers and rules, no gear). The last two are written as <JOB>.lua in the character's folder, only when it has
-- none; LuAshitacast loads it on that job (on this job: now).
-- o: { imgui, palette, set_tip, feedback, read }
return function(o)
    local imgui, palette, set_tip, feedback = o.imgui, o.palette, o.set_tip, o.feedback
    local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG',
        'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
    local M = {}
    local pick = nil

    local function paths(job)
        local root = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\'
        local dir = string.format('%s%s_%u\\', root, gState.PlayerName, gState.PlayerId)
        return root .. 'examples\\' .. job .. '.lua', dir .. job .. '.lua', dir
    end
    local read = o.read -- (gcedit's read_file: the whole file, nil when it can't open)
    local function current_job()
        return JOBS[AshitaCore:GetMemoryManager():GetPlayer():GetMainJob()]
    end
    local function write_new(job, text, what)
        local _, target = paths(job)
        if read(target) ~= nil then
            feedback(job .. '.lua already exists in your character folder: open it from the list above.')
            return
        end
        local f = io.open(target, 'wb')
        if f == nil then
            feedback('Could not write ' .. target .. '.')
            return
        end
        f:write(text)
        f:close()
        if current_job() == job then
            feedback(job .. '.lua written (' .. what .. '): loading it.')
            AshitaCore:GetChatManager():QueueCommand(1, '/lac load')
        else
            feedback(job .. '.lua written (' .. what .. '): it loads when you change to ' .. job .. '.')
        end
    end

    -- Opening the menu asks for the job first (dev 12-22: it started on the job you're on, one click from making it)
    local haveFile = nil -- job -> its file is there, read once each time the menu opens
    function M.Reset() pick, haveFile = nil, nil end
    function M.Draw()
        imgui.Separator()
        imgui.TextUnformatted('New job file')
        if pick == nil then
            imgui.TextColored(palette.dim, 'Which job is it for?')
            local now = current_job()
            for i, j in ipairs(JOBS) do
                if (i - 1) % 6 ~= 0 then imgui.SameLine() end
                haveFile = haveFile or {}
                if haveFile[j] == nil then
                    local _, t = paths(j)
                    haveFile[j] = read(t) ~= nil
                end
                local have = haveFile[j]
                if imgui.SmallButton(j .. ((j == now) and '*' or '') .. '##newjob_first_' .. j) then pick = j end
                if imgui.IsItemHovered() then
                    set_tip(((j == now) and 'The job you are on. ' or '') .. (have and ('You have ' .. j .. '.lua already.')
                        or ('No ' .. j .. '.lua yet.')))
                end
            end
            M.DrawImport()
            return
        end
        imgui.SameLine()
        if imgui.SmallButton(pick .. ' (change)##newjob_pick') then imgui.OpenPopup('##newjob_jobs') end
        if imgui.BeginPopup('##newjob_jobs') then
            for i, j in ipairs(JOBS) do
                if (i - 1) % 6 ~= 0 then imgui.SameLine() end
                if imgui.SmallButton(j .. '##newjob_' .. j) then
                    pick = j
                    imgui.CloseCurrentPopup()
                end
            end
            imgui.EndPopup()
        end
        local example, target = paths(pick)
        local exists = read(target) ~= nil
        if exists then
            imgui.SameLine()
            imgui.TextColored(palette.dim, '(you have ' .. pick .. '.lua)')
        end
        -- From my gear reads the gear you carry for the job you're on: another job's is greyed, saying so
        local otherJob = (current_job() ~= pick)
        local greyed = otherJob and (imgui.BeginDisabled ~= nil)
        if greyed then imgui.BeginDisabled() end
        if imgui.SmallButton((otherJob and ('From my gear (change to ' .. pick .. ' first)') or 'From my gear')
            .. '##newjob_gear') and not otherJob then
            local ok, build = pcall(gFunc.LoadFile, 'common\\gcbuild.lua')
            if (not ok) or (type(build) ~= 'table') then
                feedback('common\\gcbuild.lua failed to load.')
            else
                local job, proposed, dir = build.Run({ pick }, gcinclude.Say, gcinclude.Err)
                if job ~= nil then
                    imgui.CloseCurrentPopup()
                    gcinclude.EditorDraft(job, proposed, dir)
                end
            end
        end
        if imgui.IsItemHovered(ImGuiHoveredFlags_AllowWhenDisabled or 0) then
            set_tip(otherJob and ('Change your job to ' .. pick .. ' first: this reads the gear you carry for it. '
                .. 'The example or Empty sets work from any job.')
                or ('The ' .. pick .. ' example with only the gear you own, as ' .. pick .. '.proposed.lua: it opens here '
                .. 'to fill, and its Save makes it your ' .. pick .. '.lua (/meeb build).'))
        end
        if greyed then imgui.EndDisabled() end
        imgui.SameLine()
        local off = exists and (imgui.BeginDisabled ~= nil)
        if off then imgui.BeginDisabled() end
        if imgui.SmallButton('The example##newjob_example') and not exists then
            local text = read(example)
            if text == nil then feedback('No luashitacast\\examples\\' .. pick .. '.lua: copy MeebSwap\'s examples there.')
            else write_new(pick, text, 'the example as it is') end
        end
        if imgui.IsItemHovered(ImGuiHoveredFlags_AllowWhenDisabled or 0) then
            set_tip(exists and ('You have ' .. pick .. '.lua already.') or ('The ' .. pick .. ' example as it is, as your '
                .. pick .. '.lua: its sets name gear you may not own (Keep only gear I own sorts that out).'))
        end
        imgui.SameLine()
        if imgui.SmallButton('Empty sets##newjob_empty') and not exists then
            local text = read(example)
            local setFile = gFunc.LoadFile('common\\gcsetfile.lua')
            local model = (text ~= nil) and setFile.Parse(text) or nil
            if model == nil then
                feedback('No luashitacast\\examples\\' .. pick .. '.lua to start from.')
            else
                -- every set kept by name, empty: the handlers, modes and rules stay as the example has them
                local lines = { '{' }
                for _, set in ipairs(model.list) do
                    if set.parentName == nil then
                        lines[#lines + 1] = '    ' .. setFile.FormatKey(set.name) .. ' = {},'
                    end
                end
                lines[#lines + 1] = '}'
                write_new(pick, string.sub(text, 1, model.open - 1) .. table.concat(lines, '\n')
                    .. string.sub(text, model.close + 1), 'the example\'s sets, empty')
            end
        end
        if imgui.IsItemHovered(ImGuiHoveredFlags_AllowWhenDisabled or 0) then
            set_tip(exists and ('You have ' .. pick .. '.lua already.') or ('The ' .. pick .. ' example\'s set names, '
                .. 'handlers and rules with no gear: fill each set here with Use worn or Gear.'))
        end
        if off then imgui.EndDisabled() end
        M.DrawImport()
        M.DrawFriend()
    end

    -- == From a friend's MeebSwap file (dev 12-22) ==
    -- Their sets only, put into the example's own code (their rules and code are not copied): the sets block must be
    -- a plain table (nothing that runs), checked in an empty sandbox. Written as <JOB>.proposed.lua and opened here as
    -- a draft; nothing changes until Save.
    local friend = { '' }
    function M.FriendSets(text) -- the sets block's text, or nil and why (no imgui: tested offline)
        local setFile = gFunc.LoadFile('common\\gcsetfile.lua')
        local model = (text ~= nil) and setFile.Parse(text) or nil
        if (model == nil) or (model.open == nil) or (model.close == nil) then
            return nil, 'That file has no MeebSwap sets in it.'
        end
        local block = string.sub(text, model.open, model.close)
        -- words that run something, outside strings (an item's name) and comments
        local parts, i, n = {}, 1, #block
        while i <= n do -- one pass, left to right: a quote inside a comment or the other quote doesn't fool it
            local c = string.sub(block, i, i)
            if (c == "'") or (c == '"') then
                local j = i + 1
                while j <= n do
                    local d = string.sub(block, j, j)
                    if d == '\\' then j = j + 1 elseif (d == c) or (d == '\n') then break end
                    j = j + 1
                end
                parts[#parts + 1] = ' '
                i = j + 1
            elseif string.sub(block, i, i + 3) == '--[[' then
                local e = string.find(block, ']]', i + 4, true)
                i = (e or n) + 2
            elseif string.sub(block, i, i + 1) == '--' then
                local e = string.find(block, '\n', i, true)
                i = e or (n + 1)
            elseif string.sub(block, i, i + 1) == '[[' then -- a long string: code reading it is still refused below
                parts[#parts + 1] = ' function '
                i = i + 2
            else
                parts[#parts + 1] = c
                i = i + 1
            end
        end
        local bare = table.concat(parts)
        for _, w in ipairs({ 'function', 'while', 'repeat', 'for', 'goto', 'loadstring', 'load', 'dofile', 'require',
            'setmetatable', 'setfenv', 'getfenv', 'rawset', 'io', 'os', 'gFunc', 'gcinclude', 'AshitaCore' }) do
            if string.find(bare, '%f[%w_]' .. w .. '%f[^%w_]') then
                return nil, 'Its sets use code (' .. w .. '): copy them one at a time with Paste gear instead.'
            end
        end
        local f = loadstring('return ' .. block)
        if f == nil then return nil, 'Its sets could not be read.' end
        setfenv(f, {})
        local ok, t = pcall(f)
        if (not ok) or (type(t) ~= 'table') then
            return nil, 'Its sets use code: copy them one at a time with Paste gear instead.'
        end
        return block
    end
    local function from_friend(path)
        path = string.gsub(path, '^%s*"?(.-)"?%s*$', '%1')
        local text = read(path)
        if text == nil then feedback('Could not open ' .. path .. '.') return end
        local block, why = M.FriendSets(text)
        if block == nil then feedback(why) return end
        local example, _, dir = paths(pick)
        local ex = read(example)
        local setFile = gFunc.LoadFile('common\\gcsetfile.lua')
        local model = (ex ~= nil) and setFile.Parse(ex) or nil
        if model == nil then feedback('No luashitacast\\examples\\' .. pick .. '.lua to start from.') return end
        local out = io.open(dir .. pick .. '.proposed.lua', 'wb')
        if out == nil then feedback('Could not write ' .. dir .. pick .. '.proposed.lua.') return end
        out:write(string.sub(ex, 1, model.open - 1) .. block .. string.sub(ex, model.close + 1))
        out:close()
        imgui.CloseCurrentPopup()
        gcinclude.EditorDraft(pick, dir .. pick .. '.proposed.lua', dir, '/meeb import')
    end
    function M.DrawFriend()
        imgui.TextUnformatted('From a friend\'s MeebSwap file:')
        imgui.SameLine()
        imgui.SetNextItemWidth(260)
        imgui.InputTextWithHint('##newjob_friend', 'its whole path: C:\\...\\' .. tostring(pick) .. '.lua', friend, 512)
        imgui.SameLine()
        if imgui.SmallButton('Use as ' .. tostring(pick) .. '##newjob_friendgo') and (friend[1] ~= '') then
            from_friend(friend[1])
        end
        if imgui.IsItemHovered() then
            set_tip('Takes only the sets from a friend\'s ' .. tostring(pick) .. ' file and puts them in MeebSwap\'s own '
                .. tostring(pick) .. ' file (their rules and code are not copied). It opens here as a draft to check: '
                .. 'gear you don\'t own shows red, and nothing changes until you Save.')
        end
    end

    -- == From a GearSwap file (/meeb import, without typing) ==
    -- Looks in the character's folder, luashitacast\, luashitacast\gearswap\ and a Windower GearSwap data folder at
    -- the usual places (and its <character> and common folders, and %APPDATA%\Windower\GearSwap) for
    -- .lua files that look like GearSwap job files.
    local found, typed = nil, { '' }
    local able = {} -- what Import every job would take (job_files)
    local WINDOWER = { 'C:\\Windower\\', 'C:\\Windower4\\', 'C:\\Program Files (x86)\\Windower\\',
        'C:\\Program Files (x86)\\Windower4\\', 'C:\\Program Files\\Windower\\', 'D:\\Windower\\', 'D:\\Windower4\\' }
    local function looks_gearswap(text)
        if (text == nil) or string.find(text, 'gcinclude', 1, true) or string.find(text, 'gFunc', 1, true) then return false end
        -- a file that makes sets (Name_BST_Gear.lua), not one with only the job's logic (Selindrile's BST.lua)
        return string.find(text, '\n%s*sets%.[%a_]') ~= nil
    end
    local function scan()
        local root = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\'
        local _, _, dir = paths('WAR')
        local dirs = { dir, root, root .. 'gearswap\\' }
        for _, w in ipairs(WINDOWER) do
            local data = w .. 'addons\\GearSwap\\data\\'
            dirs[#dirs + 1] = data
            dirs[#dirs + 1] = data .. gState.PlayerName .. '\\'
            dirs[#dirs + 1] = data .. 'common\\'
        end
        local okA, appdata = pcall(os.getenv, 'APPDATA') -- GearSwap looks there too
        if okA and (type(appdata) == 'string') and (appdata ~= '') then
            dirs[#dirs + 1] = appdata .. '\\Windower\\GearSwap\\'
            dirs[#dirs + 1] = appdata .. '\\Windower\\GearSwap\\' .. gState.PlayerName .. '\\'
        end
        local out, seen = {}, {}
        for _, d in ipairs(dirs) do
            local ok, names = pcall(ashita.fs.get_directory, d, '.*')
            if ok and (type(names) == 'table') then
                for _, n in pairs(names) do
                    local full = d .. tostring(n)
                    local ln = string.lower(tostring(n))
                    -- library files (Mote-Include, Sel-Include, Mirdain-Include, -Utility, -Items...) aren't job files
                    local lib = false
                    for _, w in ipairs({ 'include', 'utility', 'mappings', 'globals', '%-items', 'selfcommands',
                        'organizer', '^modes%.lua$', 'libs' }) do
                        if string.find(ln, w) then lib = true end
                    end
                    if string.match(ln, '%.lua$') and not seen[string.lower(full)] and not lib
                        and not string.match(ln, '%.proposed%.lua$') then
                        seen[string.lower(full)] = true
                        if looks_gearswap(read(full)) then
                            out[#out + 1] = { path = full, name = tostring(n), where = d }
                        end
                    end
                    if #out >= 80 then break end
                end
            end
        end
        table.sort(out, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
        return out
    end
    -- Import every job: one GearSwap file for each job that has no <JOB>.lua yet, a job a frame. A name before the job
    -- (Name_WAR.lua, Name_War_Gear.lua) has to be this character's: another's file is only imported by its own button.
    local bulk = nil -- { list = { { job, path, name } }, at = the next one, ok = {}, bad = {} }
    local function job_files(files)
        local ok, mod = pcall(gFunc.LoadFile, 'common\\gcgsimport.lua')
        if (not ok) or (type(mod) ~= 'table') then return {} end
        local _, _, dir = paths('WAR')
        local me, best = string.lower(gState.PlayerName), {}
        for _, f in ipairs(files) do
            local bare = string.lower(f.name) -- (a character called Sam: Sam_RUN.lua is RUN)
            if string.sub(bare, 1, #me) == me then bare = string.gsub(string.sub(bare, #me + 1), '^[_%-]', '') end
            local job = mod.JobOf(bare)
            if (job ~= nil) and (read(dir .. job .. '.lua') == nil) then
                local who = string.match(string.lower(f.name), '^(%a+)[_%-]')
                if (who ~= nil) and (string.upper(who) == job) then who = nil end -- (WAR_Gear.lua)
                if (who == nil) or (who == me) then
                    -- its own folder first, then a name, then the _Gear file (Selindrile's: the job's logic is beside it)
                    local rank = (string.find(string.lower(f.where), '\\' .. me, 1, true) and 4 or 0) + ((who == me) and 2 or 0)
                        + (string.find(string.lower(f.name), 'gear', 1, true) and 1 or 0)
                    if (best[job] == nil) or (rank > best[job].rank) then
                        best[job] = { job = job, path = f.path, name = f.name, rank = rank }
                    end
                end
            end
        end
        local list = {}
        for _, b in pairs(best) do list[#list + 1] = b end
        table.sort(list, function(a, b) return a.job < b.job end)
        return list
    end
    local function bulk_step()
        local b = bulk.list[bulk.at]
        if b == nil then return end
        bulk.at = bulk.at + 1
        local why = nil
        local okM, mod = pcall(gFunc.LoadFile, 'common\\gcgsimport.lua')
        local okF, setFile = pcall(gFunc.LoadFile, 'common\\gcsetfile.lua')
        local ok, job = pcall(function()
            return okM and okF and mod.Run({ b.path, b.job }, function() end, function(t) why = t end, setFile, true) or nil
        end)
        if ok and (job ~= nil) then bulk.ok[#bulk.ok + 1] = b.job
        else bulk.bad[#bulk.bad + 1] = b.name .. ': ' .. tostring(why or job or 'did not load') end
    end
    local function import(path)
        local ok, mod = pcall(gFunc.LoadFile, 'common\\gcgsimport.lua')
        local okF, setFile = pcall(gFunc.LoadFile, 'common\\gcsetfile.lua')
        if (not ok) or (type(mod) ~= 'table') or not okF then
            feedback('common\\gcgsimport.lua failed to load.')
            return
        end
        local args = { path }
        if mod.JobOf(path) == nil then args[2] = pick end -- the file's name says no job: the job picked above
        local job, proposed, dir = mod.Run(args, gcinclude.Say, function(t) gcinclude.Err(t) feedback(t) end, setFile)
        if job ~= nil then
            imgui.CloseCurrentPopup()
            gcinclude.EditorDraft(job, proposed, dir, '/meeb import')
        end
    end
    function M.DrawImport()
        imgui.Separator()
        imgui.TextUnformatted('Coming from GearSwap?')
        imgui.SameLine()
        if imgui.SmallButton((found == nil) and 'Find my GearSwap files##newjob_gsfind' or 'Look again##newjob_gsfind') then
            found = scan()
            bulk, able = nil, job_files(found)
        end
        if imgui.IsItemHovered() then
            set_tip('Finds GearSwap files that make sets (Name_BST_Gear.lua, Mote\'s or your own job file) in your '
                .. 'character\'s folder, luashitacast\\, '
                .. 'luashitacast\\gearswap\\ and Windower\'s GearSwap\\data folder. Import makes <JOB>.proposed.lua with '
                .. 'its sets under MeebSwap\'s names, opened here to check: nothing is changed until you Save '
                .. '(/meeb import <file>).')
        end
        if found ~= nil then
            if #found == 0 then
                imgui.TextColored(palette.dim, 'None found. Copy your GearSwap file (and its _Gear file) into your '
                    .. 'character\'s luashitacast folder, or type its whole path below.')
            else
                if bulk ~= nil then
                    if bulk.at <= #bulk.list then
                        bulk_step()
                        imgui.TextColored(palette.dim, 'Importing ' .. math.min(bulk.at, #bulk.list) .. ' of ' .. #bulk.list .. '...')
                    else
                        if #bulk.ok > 0 then
                            imgui.TextColored(palette.blue, 'Made: ' .. table.concat(bulk.ok, ', ') .. '.')
                            imgui.PushTextWrapPos(0)
                            imgui.TextColored(palette.dim, 'Each loads when you change to that job (on it now: /lac reload). '
                                .. 'The editor shows what to look at on each one.')
                            imgui.PopTextWrapPos()
                        end
                        for _, t in ipairs(bulk.bad) do
                            imgui.PushTextWrapPos(0)
                            imgui.TextColored(palette.dim, 'Not made: ' .. t)
                            imgui.PopTextWrapPos()
                        end
                    end
                elseif #able > 1 then
                    if imgui.SmallButton('Import every job (' .. #able .. ')##newjob_gsall') then
                        bulk = { list = able, at = 1, ok = {}, bad = {} }
                        able = {}
                    end
                    if imgui.IsItemHovered() then
                        local names = {}
                        for _, b in ipairs(able) do names[#names + 1] = b.job .. ': ' .. b.name end
                        set_tip('Makes a job file from each of these, only for jobs that have none yet. Nothing you have '
                            .. 'is changed.\n' .. table.concat(names, '\n'))
                    end
                end
                for i, f in ipairs(found) do
                    if imgui.SmallButton('Import##newjob_gs' .. i) then import(f.path) end
                    imgui.SameLine()
                    imgui.TextUnformatted(f.name)
                    if imgui.IsItemHovered() then set_tip(f.path) end
                end
            end
            imgui.SetNextItemWidth(320)
            imgui.InputTextWithHint('##newjob_gspath', 'or its whole path: C:\\...\\Name_BST.lua', typed, 512)
            imgui.SameLine()
            if imgui.SmallButton('Import##newjob_gstyped') and (typed[1] ~= '') then import(typed[1]) end
        end
    end
    return M
end

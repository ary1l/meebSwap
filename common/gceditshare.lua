-- common/gceditshare.lua: share a set as text (dev 12-22). Copy set: the set's slots as a LuAshitacast table on the
-- clipboard (what a job file has). Paste gear: a box to paste a friend's set into, LuAshitacast's ({ Head = 'X',
-- Body = { Name = 'Y', Augment = { 'Path: B' } } }) or GearSwap's ({ head="X", body={ name="Y", augments={...} } },
-- sets.X = ... in front or not); its pieces go into the open set as edits (unsaved until Save).
-- o: { imgui, palette, ctx, current, edit, SCREEN, setFile, feedback, set_tip }
return function(o)
    local imgui, palette, ctx = o.imgui, o.palette, o.ctx
    local M = { open = false, buf = { '' }, err = nil }
    local SLOT = {}
    for _, s in ipairs(o.SCREEN) do SLOT[string.lower(s)] = s end

    -- the set as text: ['Name'] = { Head = ..., ... },
    function M.Text(set)
        local lines = { o.setFile.FormatKey(set.name) .. ' = {' }
        for _, slot in ipairs(o.SCREEN) do
            local v = o.current(set, slot)
            if (v ~= nil) and (v.kind == 'item') and (v.name ~= nil) then
                local lit = v.text or v.raw or o.setFile.FormatItem(v.name, nil, v.path)
                lines[#lines + 1] = '    ' .. slot .. ' = ' .. tostring(lit) .. ','
            end
        end
        lines[#lines + 1] = '},'
        return table.concat(lines, '\n')
    end
    function M.Copy(set)
        local ok = pcall(imgui.SetClipboardText, M.Text(set))
        o.feedback(ok and (set.name .. ' copied as text: paste it to a friend (their Paste gear puts it in a set).')
            or 'Could not copy to the clipboard.')
    end

    -- pieces from pasted text: { { slot, name, augs, path } ... }, or nil and why
    local function lac_pieces(text)
        -- a table literal only: nothing that can run
        for _, w in ipairs({ 'function', 'while', 'repeat', 'loadstring', 'dofile', 'require', 'setmetatable' }) do
            if string.find(text, w, 1, true) then return nil end
        end
        local body = string.match(text, '%b{}')
        if body == nil then return nil end
        local f = loadstring('return ' .. body)
        if f == nil then return nil end
        setfenv(f, {})
        local ok, t = pcall(f)
        if (not ok) or (type(t) ~= 'table') then return nil end
        local out = {}
        for k, v in pairs(t) do
            local slot = (type(k) == 'string') and SLOT[string.lower(k)] or nil
            if slot ~= nil then
                if type(v) == 'string' then
                    out[#out + 1] = { slot = slot, name = v }
                elseif (type(v) == 'table') and (type(v.Name) == 'string') then
                    local augs = v.Augment
                    if type(augs) == 'string' then augs = { augs } end
                    out[#out + 1] = { slot = slot, name = v.Name, augs = (type(augs) == 'table') and augs or nil,
                        path = v.AugPath }
                end
            end
        end
        return (#out > 0) and out or nil
    end
    local function gearswap_pieces(text)
        local ok, G = pcall(gFunc.LoadFile, 'common\\gcgsimport.lua')
        if (not ok) or (type(G) ~= 'table') then return nil end
        local body = string.match(text, '%b{}')
        if body == nil then return nil end
        local okI, imp = pcall(G.Import, 'sets.Pasted = ' .. body, nil)
        if (not okI) or (imp == nil) or (imp.order[1] == nil) then return nil end
        local out = {}
        for k, v in pairs(imp.sets[imp.order[1]] or {}) do
            local slot = SLOT[string.lower(tostring(k))]
            if slot ~= nil then
                if type(v) == 'string' then out[#out + 1] = { slot = slot, name = v }
                elseif (type(v) == 'table') and (type(v.Name) == 'string') then
                    local augs = v.Augment
                    if type(augs) == 'string' then augs = { augs } end
                    out[#out + 1] = { slot = slot, name = v.Name, augs = augs, path = v.AugPath }
                end
            end
        end
        return (#out > 0) and out or nil
    end
    function M.Parse(text)
        text = tostring(text or '')
        local lacStyle = string.find(text, 'Name%s*=') or string.find(text, '%f[%w]Head%s*=')
            or string.find(text, '%f[%w]Body%s*=') or string.find(text, '%f[%w]Ear1%s*=')
        local p = lacStyle and lac_pieces(text) or nil
        p = p or gearswap_pieces(text) or (not lacStyle and lac_pieces(text)) or nil
        if p == nil then return nil, 'No gear found in that text: paste a set like { Head = \'Nyame Helm\', ... }.' end
        return p
    end

    -- the Paste gear box (opened by M.Request from the set's More menu)
    function M.Request(set) M.want, M.buf[1], M.err = set.name, '', nil end
    function M.Draw(set)
        if (M.want ~= nil) and (set ~= nil) and (M.want == set.name) then
            M.want = nil
            imgui.OpenPopup('##gcshare_paste')
        end
        if not imgui.BeginPopup('##gcshare_paste') then return end
        imgui.TextUnformatted('Paste gear into ' .. tostring(set and set.name))
        imgui.TextColored(palette.dim, 'Paste a set a friend sent (Ctrl+V in the box): MeebSwap / LuAshitacast or GearSwap.')
        imgui.InputTextMultiline('##gcshare_buf', M.buf, 8192, { 520, 180 })
        if M.err ~= nil then imgui.TextColored(palette.warn or palette.dim, M.err) end
        if imgui.Button('Put it in##gcshare_go') and (set ~= nil) then
            local pieces, why = M.Parse(M.buf[1])
            if pieces == nil then
                M.err = why
            else
                for _, p in ipairs(pieces) do o.edit(set, p.slot, { name = p.name, augs = p.augs, path = p.path }) end
                o.feedback(#pieces .. ' piece' .. ((#pieces == 1) and '' or 's') .. ' put in ' .. set.name
                    .. ' (unsaved). Slots it left out are as they were; gear you don\'t own shows in To fill.')
                imgui.CloseCurrentPopup()
            end
        end
        imgui.SameLine()
        if imgui.Button('Cancel##gcshare_no') then imgui.CloseCurrentPopup() end
        imgui.EndPopup()
    end
    return M
end

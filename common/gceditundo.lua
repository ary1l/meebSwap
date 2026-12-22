-- /meeb edit: one Undo / Redo for every change made in the editor (dev 12-22: slot edits had their own undo, and
-- Copy from, Revert set, Discard new set, deleting, renaming, rules and settings had none). Works by snapshots: each
-- time the document's revision moves, its unsaved state (edits, new sets, deletions, renames, new modes, staged
-- settings and rules...) is read; when it differs from the last one, the last one goes on the Undo stack. Undo puts
-- a snapshot back, the new sets it held back in the set list where they were. Nothing here touches the file: Save
-- still writes it. A reload, a Save or another file starts it empty.
-- getState: returns the editor's state (gcedit replaces that table when a file opens).
return function(getState, ctx)
    local U = { past = {}, future = {}, cur = nil, rev = nil, doc = nil, model = nil, applying = false }
    local serial = gFunc.LoadFile('common\\gcserial.lua')
    local FIELDS = { 'edits', 'deleted', 'renames', 'renameRefs', 'newModes', 'jobSettings', 'wmOrder', 'convert',
        'dropNotes' }
    local MAX = 100

    local function deep(v, depth)
        if type(v) ~= 'table' then return (type(v) == 'function') and nil or v end
        if (depth or 0) > 20 then return nil end
        local out = {}
        for k, x in pairs(v) do
            if (type(k) ~= 'table') and (type(k) ~= 'function') then out[k] = deep(x, (depth or 0) + 1) end
        end
        return out
    end

    local function take()
        local st = getState()
        local doc = st.document
        local snap = { data = {}, sets = {} }
        for _, f in ipairs(FIELDS) do snap.data[f] = deep(doc[f]) end
        local names = {}
        for i, s in ipairs(doc.newSets or {}) do
            local at = nil
            for j, m in ipairs(doc.model.list) do
                if m == s then at = j; break end
            end
            snap.sets[i] = { ref = s, name = s.name, lname = s.lname, key = s.key, bracket = s.bracket,
                parentName = s.parentName, group = s.group, builtin = s.builtin, after = s.after, at = at }
            names[i] = s.name
        end
        local ok, text = pcall(serial.Value, { snap.data, names })
        snap.text = ok and text or tostring(os.clock())
        snap.set, snap.slot = st.selection.setName, st.selection.slot
        return snap
    end

    local function apply(snap)
        local st = getState()
        local doc, model = st.document, st.document.model
        -- the sets made since: out of the list; the snapshot's: back in, as they were then
        for _, s in ipairs(doc.newSets or {}) do
            for j = #model.list, 1, -1 do
                if model.list[j] == s then table.remove(model.list, j) end
            end
            if model.byName[s.name] == s then model.byName[s.name] = nil end
            if (s.lname ~= nil) and (model.byLower[s.lname] == s) then model.byLower[s.lname] = nil end
        end
        local order = {}
        for i, info in ipairs(snap.sets) do order[i] = info end
        table.sort(order, function(a, b) return (a.at or 1e9) < (b.at or 1e9) end)
        for _, info in ipairs(order) do
            local s = info.ref
            s.name, s.lname, s.key, s.bracket = info.name, info.lname, info.key, info.bracket
            s.parentName, s.group, s.builtin, s.after = info.parentName, info.group, info.builtin, info.after
            table.insert(model.list, math.min(info.at or (#model.list + 1), #model.list + 1), s)
            model.byName[s.name] = s
            if s.lname ~= nil then model.byLower[s.lname] = s end
        end
        local list = {}
        for i, info in ipairs(snap.sets) do list[i] = info.ref end
        doc.newSets = list
        for _, f in ipairs(FIELDS) do doc[f] = deep(snap.data[f]) end
        doc.edits, doc.deleted, doc.renames = doc.edits or {}, doc.deleted or {}, doc.renames or {}
        doc.renameRefs, doc.newModes = doc.renameRefs or {}, doc.newModes or {}
        doc.revision = (doc.revision or 0) + 1
        st.cache = {}
        local want = snap.set
        if (want == nil) or (model.byName[want] == nil) then
            want = (model.byName[st.selection.setName or ''] ~= nil) and st.selection.setName
                or ((model.byName.Idle ~= nil) and 'Idle') or (model.list[1] and model.list[1].name)
        end
        st.selection.setName = want
        U.applying = true
    end

    -- Every frame, before drawing: a change since the last snapshot goes on the Undo stack.
    function U.Tick()
        local st = getState()
        local doc = (st ~= nil) and st.document or nil
        if (doc == nil) or (doc.model == nil) then return end
        if (U.doc ~= doc) or (U.model ~= doc.model) then -- another file, a reload or a Save: start over
            U.doc, U.model, U.past, U.future, U.rev, U.applying = doc, doc.model, {}, {}, doc.revision, false
            U.cur = take()
            return
        end
        if doc.revision == U.rev then return end
        U.rev = doc.revision
        if U.applying then
            U.applying = false
            U.cur = take()
            return
        end
        local now = take()
        if now.text ~= U.cur.text then
            U.past[#U.past + 1] = U.cur
            if #U.past > MAX then table.remove(U.past, 1) end
            U.future = {}
            U.cur = now
        else
            U.cur.set, U.cur.slot = now.set, now.slot
        end
    end

    function U.CanUndo() return #U.past > 0 end
    function U.CanRedo() return #U.future > 0 end
    function U.Undo()
        if #U.past == 0 then return false end
        U.future[#U.future + 1] = U.cur
        U.cur = table.remove(U.past)
        apply(U.cur)
        return true
    end
    function U.Redo()
        if #U.future == 0 then return false end
        U.past[#U.past + 1] = U.cur
        U.cur = table.remove(U.future)
        apply(U.cur)
        return true
    end
    return U
end

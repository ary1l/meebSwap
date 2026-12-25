-- common/gceditguide.lua: the set editor's "Next:" line (dev 12-22: new players don't know where to click next).
-- One plain step at a time, worked out from what the editor shows (no set open, an empty set, unsaved edits, slots
-- left to fill), with a soft pulsing frame on the place to click. The layout itself does not change. "Hide tips"
-- turns it off for the character (gcedit-hints-off.txt in the character's folder); Getting started, when shown,
-- covers the first steps and this line waits for it.
-- o: { imgui, palette, state (returns the editor's state), ctx, read, write, char_dir }
return function(o)
    local imgui, palette, ctx = o.imgui, o.palette, o.ctx
    local M = { target = nil, text = nil }
    local off = nil -- nil: not read yet

    local function hidden_file()
        local d = o.char_dir()
        return (d ~= nil) and (d .. 'gcedit-hints-off.txt') or nil
    end
    local function is_off()
        if off == nil then
            local f = hidden_file()
            off = (f ~= nil) and (o.read(f) ~= nil) or false
        end
        return off
    end

    -- Quick tour (dev 12-22): the first time the editor opens for a character, three steps naming the panes, each
    -- with its pulse, Next / Skip; gcedit-tour-done.txt in the character's folder after
    local TOUR = {
        { 'sets', 'Quick tour 1 of 3: on the left are your sets. Each one is the gear for a moment (standing, fighting, '
            .. 'a weapon skill...). Click one to open it.' },
        { 'slots', 'Quick tour 2 of 3: in the middle are the open set\'s 16 slots. Click a slot to change what goes '
            .. 'there.' },
        { 'fill', 'Quick tour 3 of 3: on the right you pick the gear for that slot. When you\'re done, Save + reload '
            .. '(top right) puts your changes to use.' },
    }
    local tour = nil -- nil: not read yet; false: done; a number: the step shown
    local forced = false -- the Editor menu's Quick tour: shown on any file
    local function tour_file()
        local d = o.char_dir()
        return (d ~= nil) and (d .. 'gcedit-tour-done.txt') or nil
    end
    local function tour_done()
        tour, forced = false, false
        local f = tour_file()
        if f ~= nil then o.write(f, 'done\n') end
    end
    local function tour_step()
        if tour == nil then
            local f = tour_file()
            tour = ((f ~= nil) and (o.read(f) == nil)) and 1 or false
        end
        return tour
    end
    function M.TourAgain() tour, forced = 1, true end

    -- the step for now. set: the open set (nil: none); rules: the Rules page is open; unsaved: edits not saved;
    -- fill: slots To fill lists; starting: Getting started is shown
    -- slot / tab: the slot picked and the right pane's tab
    function M.Compute(set, rules, unsaved, fill, starting, slot, tab)
        M.target, M.text, M.touring, M.idle = nil, nil, nil, nil
        if ((o.state() or {}).ui or {}).saving then return end
        -- the tour: on a new job file (Getting started shown) the first time, or when asked for
        local t = tour_step()
        if t and (starting or forced) then
            M.target, M.text, M.touring = TOUR[t][1], TOUR[t][2], t
            return
        end
        if is_off() then return end
        if rules then
            M.target, M.text = nil, 'Rules: + New rule (or a start beside it), pick when and what it wears, Save rule. '
                .. '"<  SETS" goes back to your sets.'
        elseif (set ~= nil) and (slot ~= nil) and (tab == 'gear') and ((set.slots or {})[slot] == nil) then
            M.target, M.text = 'fill', 'Now pick the gear for ' .. tostring(slot) .. ' in the list on the right: click '
                .. 'a piece to put it in (the box at its top finds one by name or stat).'
        elseif (unsaved or 0) > 0 then
            M.target, M.text = 'save', 'Your changes are not in use yet: press Save + reload (top right) when done. '
                .. 'It shows what changes first.'
        elseif starting then
            return -- Getting started has the steps
        elseif set == nil then
            M.target, M.text = 'sets', 'Click a set in the list on the left to open it. Idle (standing still) and '
                .. 'Tp_Default (fighting) are good first ones.'
        elseif (next(set.slots or {}) ~= nil) and string.match(set.name or '', '^[Ww]eapon_([%w]+)$') then
            local w = string.match(set.name, '^[Ww]eapon_([%w]+)$')
            M.target, M.text = 'sets', 'A weapon set: /wm ' .. string.lower(w) .. ' puts these weapons on. Only Main, '
                .. 'Sub, Range and Ammo go in it. Pick another set on the left when done.'
        elseif next(set.slots or {}) == nil then
            M.target, M.text = 'slots', 'This set is empty: click a slot square to pick its gear from your bags, or '
                .. 'More > Use worn to copy what you are wearing now.'
        elseif (fill or 0) > 0 then
            M.idle = true -- nothing pressing: On now can take the line
            M.target, M.text = (tab == 'fill') and nil or 'filltab', fill .. ' slot' .. ((fill == 1) and '' or 's')
                .. ' still need gear: the To fill tab on the right lists them, one click each.'
        else
            M.idle = true
            M.target, M.text = 'sets', 'Click another set on the left, or a slot here to change its gear. "What goes '
                .. 'on" on the right shows when this set is worn.'
        end
    end

    -- the line itself, with its Hide tips button
    function M.Draw()
        if M.text == nil then return end
        imgui.TextColored(palette.blue, 'Next:')
        imgui.SameLine()
        imgui.PushTextWrapPos(math.max(200, (imgui.GetWindowWidth() or 600) - 110))
        imgui.TextUnformatted(M.text)
        imgui.PopTextWrapPos()
        imgui.SameLine()
        if M.touring ~= nil then
            if imgui.SmallButton(((M.touring < #TOUR) and 'Next' or 'Got it') .. '##gctour_next') then
                if M.touring < #TOUR then tour = M.touring + 1 else tour_done() end
            end
            imgui.SameLine()
            if imgui.SmallButton('Skip tour##gctour_skip') then tour_done() end
            return
        end
        if imgui.SmallButton('Hide tips##gcguide_off') then
            off = true
            local f = hidden_file()
            if f ~= nil then o.write(f, 'hidden\n') end
            if ctx.feedback ~= nil then ctx.feedback('Tips hidden. The Editor menu (top right) brings them back.') end
        end
    end

    -- a pulsing frame around the item just drawn, when it is where the step says to click
    function M.Mark(id)
        if (M.target ~= id) or (imgui.GetItemRectMin == nil) or (imgui.GetColorU32 == nil) then return end
        local xy = ctx.xy
        local x1, y1 = xy(imgui.GetItemRectMin())
        local x2, y2 = xy(imgui.GetItemRectMax())
        if (x1 == nil) or (x2 == nil) then return end
        local dl = (imgui.GetForegroundDrawList ~= nil) and imgui.GetForegroundDrawList()
            or ((imgui.GetWindowDrawList ~= nil) and imgui.GetWindowDrawList()) or nil
        if (dl == nil) or (type(dl) == 'boolean') then return end
        local a = 0.45 + 0.4 * math.sin(os.clock() * 4)
        local c = palette.blue or { 0.4, 0.7, 1, 1 }
        dl:AddRect({ x1 - 3, y1 - 3 }, { x2 + 3, y2 + 3 }, imgui.GetColorU32({ c[1], c[2], c[3], a }), 6, 0, 2.5)
    end

    -- On now: the sets the last recorded action put on (gcaction's GcRecords, the newest for this job), in order,
    -- each a button to it when the file has that set. job: the editor's job id; go: go_to(name); has: name -> set
    local onNow = { seq = nil, names = nil, what = nil, at = nil }
    -- (true: drawn; so for the job card and the import list)
    function M.DrawOnNow(job, go, has)
        if (GcRecords == nil) or (GcRecords.byKey == nil) then return end
        if onNow.seq ~= GcRecords.n then
            onNow.seq = GcRecords.n
            local best = nil
            for _, r in pairs(GcRecords.byKey) do
                if ((job == nil) or (r.job == job)) and ((best == nil) or ((r.seq or 0) > (best.seq or 0))) then best = r end
            end
            onNow.names, onNow.what, onNow.at = nil, nil, nil
            if best ~= nil then
                local seen, names = {}, {}
                for _, w in ipairs(best.writes or {}) do
                    local b = w.by
                    if (type(b) == 'string') and (b ~= '?') and not seen[b] and (not w.blocked) and (not w.off) then
                        seen[b] = true
                        names[#names + 1] = b
                    end
                end
                onNow.names = names
                onNow.what = (best.event == 'Default') and tostring(best.key or ''):gsub('^%d+ ', '')
                    or (tostring(best.event) .. ': ' .. tostring(best.action or ''))
                onNow.at = best.time
            end
        end
        if (onNow.names == nil) or (#onNow.names == 0) then return end
        local ago = (onNow.at ~= nil) and math.max(0, os.time() - onNow.at) or nil
        imgui.TextColored(palette.dim, 'On now (' .. tostring(onNow.what) .. ((ago ~= nil) and (', ' .. ago .. 's ago') or '')
            .. '):')
        for i, n in ipairs(onNow.names) do
            if i > 8 then
                imgui.SameLine()
                imgui.TextColored(palette.dim, '+' .. (#onNow.names - 8))
                break
            end
            imgui.SameLine()
            if has(n) then
                if imgui.SmallButton(n .. '##gconnow' .. i) then go(n) end
                if imgui.IsItemHovered() and (ctx.set_tip ~= nil) then
                    ctx.set_tip('Put on by your last ' .. tostring(onNow.what) .. ', in this order (later ones win a '
                        .. 'shared slot). Click to open it.')
                end
            else
                imgui.TextColored(palette.dim, n)
            end
        end
        return true
    end

    -- Job card (dev 12-22): the first time the editor shows a job for this character, what MeebSwap does by itself
    -- on that job (from docs/commands.md), until Got it; gcedit-jobcards.txt in the character's folder lists the
    -- jobs done
    local JOB_CARD = {
        BST = { 'Call Beast and Bestial Loyalty: MeebSwap puts a carried jug in Ammo for that use only (/jug picks '
            .. 'which). Reward gets your best carried pet food the same way.',
            'Ready moves wear PetAction, then Ready_Physical, Ready_Magic (+ Ready_Debuff), Ready_PhysicalDebuff or '
            .. 'Ready_MultiHit by the move, then a set with the move\'s own name. They are under the Pet heading.' },
        PUP = { '/pupmode picks your pet sets\' version. /pupmode auto makes it follow the automaton\'s head and frame '
            .. '(off until you turn it on).' },
        COR = { 'Quick Draw wears your Quick Draw gear; /qdset tp adds Quick Draw_TP on all but Light and Dark Shot.',
            'Auto True Shot is on: in the weapon\'s sweet spot your shots wear Midshot_TrueShot (/trueshot off stops '
            .. 'it). /shotset picks Double and Triple Shot gear.' },
        RNG = { 'Auto True Shot is on: in the weapon\'s sweet spot your shots wear Midshot_TrueShot (/trueshot off stops '
            .. 'it).', '/shotset picks Double Shot, Triple Shot and Overkill gear.' },
        BRD = { '/forcestring wears Daurdabla for every song. /songlock keeps Main and Sub on for enemy songs.' },
        THF = { 'With /th on, your TH set (Treasure Hunter) stays on the whole time on THF, tagged or not.',
            'A weapon skill with Sneak Attack or Trick Attack up wears <WS>_SATA, _SA or _TA when you have one.' },
        SMN = { 'The SMN file wears BP_Delay as you use a Blood Pact, then BloodPact (or a set with the pact\'s name) when '
            .. 'the avatar acts.' },
    }
    local cards = nil -- jobs done, read once
    local function cards_file()
        local d = o.char_dir()
        return (d ~= nil) and (d .. 'gcedit-jobcards.txt') or nil
    end
    local function card_done(word) -- nil: no folder yet
        if cards == nil then
            local f = cards_file()
            cards = (f ~= nil) and (o.read(f) or '') or nil
        end
        if cards == nil then return nil end
        return string.find('\n' .. cards, '\n' .. word .. '\n', 1, true) ~= nil
    end
    local function card_mark(word)
        cards = (cards or '') .. word .. '\n'
        local f = cards_file()
        if f ~= nil then pcall(o.write, f, cards) end
    end
    function M.DrawJobCard(job)
        if (job == nil) or (JOB_CARD[job] == nil) or (card_done(job) ~= false) then return end
        imgui.TextColored(palette.blue, 'On ' .. job .. ', MeebSwap does this by itself:')
        for _, line in ipairs(JOB_CARD[job]) do
            imgui.TextWrapped('- ' .. line)
        end
        if imgui.SmallButton('Got it##gcjobcard') then card_mark(job) end
        return true
    end

    -- After an import (/meeb import, Find my GearSwap files): its notes (the draft's header lines) as a checklist,
    -- each set it names (-> Name) a button to it, until Done. doc: the editor's document; go / has as DrawOnNow;
    -- prefs: this file's session memory (prefs.importDone)
    local imp = { text = nil, lines = nil, empty = 0 }
    function M.DrawImport(doc, go, has, prefs)
        local text = (doc ~= nil) and (doc.model ~= nil) and doc.model.text or nil
        -- only while it is the draft (a proposed file); once saved it is your job file. One written by Import every
        -- job (its third line says so) was never a draft: until Done, kept in cards_file
        if (type(text) ~= 'string') or (prefs == nil) or prefs.importDone then return end
        if string.sub(text, 1, 17) ~= '-- Imported from ' then return end
        local whole = nil
        if doc.sourcePath == nil then
            if string.match(text, '^[^\n]*\n[^\n]*\n(%-%- in use as it is)') == nil then return end
            whole = 'import ' .. (string.match(tostring(doc.path), '([^\\/]+)%.lua$') or '')
            if card_done(whole) ~= false then return end
        end
        if imp.text ~= text then
            imp.text, imp.lines, imp.empty = text, {}, 0
            local first = true
            for line in string.gmatch(text, '([^\n]*)\n') do
                local c = string.match(line, '^%-%-%s?(.*)$')
                if c == nil then break end
                if first then first = false -- the "Imported from" line itself
                elseif not string.match(c, '^imported: add what you need') then imp.lines[#imp.lines + 1] = c end
            end
            for _ in string.gmatch(text, '%-%- not in the GearSwap file') do imp.empty = imp.empty + 1 end
        end
        imgui.TextColored(palette.blue, 'From your import:')
        imgui.SameLine()
        if imgui.SmallButton('Done, hide this##gcimp_done') then
            prefs.importDone = true
            if whole ~= nil then card_mark(whole) end
        end
        imgui.Indent(12)
        if imp.empty > 0 then
            imgui.TextColored(palette.dim, imp.empty .. ' sets your file did not have are empty here: To fill and the '
                .. 'set list show them.')
        end
        for i, l in ipairs(imp.lines) do
            if i > 12 then imgui.TextColored(palette.dim, '... and ' .. (#imp.lines - 12) .. ' more at the top of the file.') break end
            imgui.PushTextWrapPos(0)
            imgui.TextColored(palette.dim, '- ' .. l)
            imgui.PopTextWrapPos()
            local shown = 0
            for name in string.gmatch(l, '%->%s*([%w_\' %-]+)') do
                name = string.gsub(name, '%s+$', '')
                if (shown < 6) and has(name) then
                    shown = shown + 1
                    imgui.SameLine()
                    if imgui.SmallButton(name .. '##gcimp_' .. i .. '_' .. shown) then go(name) end
                end
            end
        end
        imgui.Unindent(12)
        return true
    end

    -- the Editor menu: tips back on
    function M.TurnOn()
        off = false
        local f = hidden_file()
        if f ~= nil then os.remove(f) end
    end
    function M.IsOff() return is_off() end

    return M
end

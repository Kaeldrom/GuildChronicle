-- Guild Chronicle's pages in the guild window: Dashboard, Activity and Raid points behind its own side tab, and the
-- member list in place of Blizzard's Roster.
local GC = GuildChronicle
local T = GuildTabs
if not GC.PROFS then      -- updated while the game was running: it only notices new files after a restart
    GC.Print("Guild Chronicle was updated. Please close the game completely and start it again.")
    return
end
local UI = {}
GC.UI = UI

UI.open = {}      -- people whose alts are showing
local PAGE_W = T.PAGE_W
local BLUE, ORANGE = T.BLUE, T.ORANGE

UI.filter = "all"
UI.search = ""
UI.memberSort = "seen"
UI.memberFilter = "all"
UI.lootView = "drops"

local text, button, editbox, solid, tooltip = T.Text, T.Button, T.EditBox, T.Solid, T.Tooltip
local card, rowBase, setSelected, cell, header, legend = T.Card, T.RowBase, T.SetSelected, T.Cell, T.Header, T.Legend
local function dropdown(p, w, options, get, set)
    return T.Dropdown(p, w, options, get, function(k) set(k); UI.Refresh() end)
end

---------------------------------------------------------------- page frame
local page = T.NewPage({
    name = "Guild Chronicle", frameName = "GuildChronicleFrame", order = 10,
    icon = "Interface\\Icons\\INV_Misc_Book_09",
    tabs = { { "dash", "Dashboard" }, { "activity", "Activity" }, { "loot", "Raid SP" } },
    onShow = function() GC.RequestRoster(); GC.RequestEventLog() end,
    build = function(p)
        UI.tabs, UI.pages, UI.foot = p.tabs, p.pages, p.foot
        UI.BuildDash(p.pages.dash)
        UI.BuildActivity(p.pages.activity)
        UI.BuildLoot(p.pages.loot)
    end,
    refresh = function(p)
        local g = GC.Guild()
        p:SetTabText("loot", "Raid " .. GC.S().label)
        if p.tab == "dash" then UI.RefreshDash(g)
        elseif p.tab == "activity" then UI.RefreshActivity(g)
        else UI.RefreshLoot(g) end
    end,
})
UI.page = page

local roster = T.NewPage({
    name = "Roster", frameName = "GuildChronicleRosterFrame", order = 11, covers = "RosterTab",
    tabs = { { "members", "Roster" } },
    coverOff = function() return GC.S().blizzardRoster end,
    backLabel = "Guild Chronicle roster", onBack = function() GC.S().blizzardRoster = nil end,
    onShow = function() GC.RequestRoster() end,
    build = function(p)
        p.foot:Hide()
        UI.BuildStats(p.frame)
        UI.BuildMembers(p.pages.members)
        local b = button(p.frame, "Blizzard's roster", 120, function() UI.BlizzardRoster() end)
        b:SetPoint("BOTTOMLEFT", p.inset, "TOPLEFT", 4, 7)
        tooltip(b, function(_, tt)
            tt:AddLine("Blizzard's roster")
            tt:AddLine("For promoting, removing, editing notes and guild control. A button there brings you back.", 1, 1, 1, true)
        end)
    end,
    refresh = function() UI.RefreshMembers(GC.Guild()) end,
})
UI.roster = roster

-- Blizzard's Preferred Play Styles tab is hardly ever needed, so it's hidden to make room: /gch playstyles on|off.
-- Blizzard shows it again each time it lays out the tabs, which is just before T.Place runs.
local place = T.Place
function T.Place()
    local tab = T.host.GuildPreferredPlaySettingsTab
    if tab and not GC.S().playStyles then tab:Hide() end
    place()
end
function UI.BlizzardRoster()
    GC.S().blizzardRoster = true
    T.Close()
    -- Opened from the Dashboard, Blizzard's window is still on another tab: only a real click may switch it.
    if T.host.RosterTab.displayMode ~= T.host.displayMode then GC.Print("Click the Roster tab to see Blizzard's roster.") end
    T.Cover()
end

function UI.Refresh() page:Refresh(); roster:Refresh() end
function UI.ShowTab(key) page:ShowTab(key) end

local function searchBox(p)
    local s = CreateFrame("EditBox", nil, p.tools, "SearchBoxTemplate")
    s:SetSize(120, 20)
    s:SetAutoFocus(false)
    s:SetPoint("RIGHT", p.tools, "RIGHT", -4, 0)
    s:HookScript("OnTextChanged", function(self)
        local v = (self:GetText() or ""):lower()
        if v ~= UI.search then UI.search = v; UI.Refresh() end
    end)
    p:SetScript("OnShow", function() s:SetText(UI.search) end)
    return s
end

---------------------------------------------------------------- dashboard
function UI.BuildDash(p)
    UI.rangeDrop = dropdown(p.tools, 170, GC.RANGES, GC.RangeKey, function(k) GC.S().range = k end)
    UI.rangeDrop:SetPoint("RIGHT", p.tools, "RIGHT", -4, 0)

    -- headline numbers
    UI.tiles = {}
    local function goActivity() UI.filter = "members"; UI.search = ""; UI.ShowTab("activity") end
    local function goMembers() UI.search = ""; UI.memberFilter = "all"; roster:Open() end
    local defs = {
        { "members", "Members", goMembers, "Everyone in the guild right now. The change is joins minus departures in this period." },
        { "joined", "Joined", goActivity, "New members in this period." },
        { "left", "Left", goActivity, "Members who left or were removed in this period." },
        { "levels", "Levels gained", false, "Every level gained by every member in this period, added together." },
        { "active", "Active members", goMembers, "Members seen online at some point in this period." },
        { "avg", "Average level", goMembers, "The average level across the whole guild." },
    }
    local w, gap = 96, 6
    for i, d in ipairs(defs) do
        local c = card(p, w, 50)
        c:SetPoint("TOPLEFT", p, "TOPLEFT", (i - 1) * (w + gap), 0)
        local b = CreateFrame("Button", nil, c)
        b:SetAllPoints()
        b.hl = solid(b, "HIGHLIGHT", 1, 1, 1, 0.06); b.hl:SetAllPoints()
        b.label = text(b, "GameFontNormalSmall"); b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -6); b.label:SetText(d[2])
        b.value = text(b, "GameFontHighlightLarge"); b.value:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 7, 8)
        b.sub = text(b, "GameFontDisableSmall", "RIGHT"); b.sub:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 9)
        if d[3] then b:SetScript("OnClick", d[3]) end
        tooltip(b, function(self, tt)
            tt:AddLine(d[2])
            tt:AddLine(d[4], 1, 1, 1, true)
            for _, l in ipairs(self.more or {}) do tt:AddLine(l, 0.75, 0.75, 0.75, true) end
        end)
        UI.tiles[d[1]] = b
    end

    -- charts
    local cw, ch = 186, 131
    UI.levelChart = T.Columns(p, cw, ch, "Levels gained", 30)
    UI.levelChart:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -56)
    UI.flowChart = T.Columns(p, cw, ch, "Members", 30)
    UI.flowChart:SetPoint("TOPLEFT", p, "TOPLEFT", cw + 6, -56)
    legend(UI.flowChart, BLUE, "Joined", -86)
    legend(UI.flowChart, ORANGE, "Left", -32)
    UI.bracketChart = T.Columns(p, cw, ch, "Members by level", 8)
    UI.bracketChart:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -56 - ch - 6)

    local cc = card(p, cw, ch, "Members by class")
    cc:SetPoint("TOPLEFT", p, "TOPLEFT", cw + 6, -56 - ch - 6)
    UI.classCard = cc
    cc.rows = {}
    for i = 1, 10 do
        local r = CreateFrame("Button", nil, cc)
        r:SetSize(cw - 12, 10.5)
        r:SetPoint("TOPLEFT", cc, "TOPLEFT", 6, -22 - (i - 1) * 10.5)
        r.hl = solid(r, "HIGHLIGHT", 1, 1, 1, 0.08); r.hl:SetAllPoints()
        r.name = cell(r, 2, 58)
        r.bar = solid(r, "ARTWORK", 1, 1, 1)
        r.bar:SetPoint("LEFT", r, "LEFT", 64, 0)
        r.n = text(r); r.n:SetPoint("LEFT", r.bar, "RIGHT", 4, 0)
        tooltip(r, function(self, tt)
            local c = self.c
            if not c then return end
            tt:AddLine(GC.ClassName(c.class), GC.ClassColor(c.class))
            tt:AddLine(c.n .. (c.n == 1 and " member" or " members") .. ", average level " .. string.format("%.0f", c.sum / c.n), 1, 1, 1)
        end)
        r:Hide()
        cc.rows[i] = r
    end

    -- who levelled
    local lw = PAGE_W - 2 * (cw + 6)
    local lc = card(p, lw, 268, "Who levelled up")
    lc:SetPoint("TOPLEFT", p, "TOPLEFT", 2 * (cw + 6), -56)
    UI.gzAll = button(lc, "Gz everyone", 96, function() GC.Gratz(UI.stats and UI.stats.levellers or {}) end)
    UI.gzAll:SetPoint("TOPRIGHT", lc, "TOPRIGHT", -5, -4)
    tooltip(UI.gzAll, function(_, tt)
        tt:AddLine("Gz everyone")
        tt:AddLine("Congratulates everyone in this list in guild chat, skipping people you've already done.", 1, 1, 1, true)
    end)
    UI.levelList = T.List(lc, lw - 8, 11, function(box)
        local r = rowBase(box)
        r.name = cell(r, 4, 108)
        r.lv = cell(r, 112, 44, "RIGHT")
        r.gz = button(r, "Gz", 34, function() if r.p then GC.Gratz({ r.p }) end end)
        r.gz:SetSize(34, 18)
        r.gz:SetPoint("RIGHT", r, "RIGHT", -1, 0)
        r.done = text(r, "GameFontDisableSmall", "CENTER")
        r.done:SetPoint("CENTER", r.gz, "CENTER", 0, 0)
        tooltip(r, function(self, tt)
            local x = self.p
            if not x then return end
            tt:AddLine(x.name, GC.ClassColor(x.class))
            tt:AddLine("Level " .. x.from .. " to " .. x.to .. " (+" .. x.gained .. ")", 1, 1, 1)
            tt:AddLine("Last level spotted " .. GC.Ago(x.last), 0.75, 0.75, 0.75)
            if not x.inGuild then tt:AddLine("No longer in the guild", 1, 0.5, 0.3)
            elseif x.online then tt:AddLine("Online now", 0.3, 1, 0.3)
            else tt:AddLine("Offline, so they won't see a gz in guild chat", 0.75, 0.75, 0.75, true) end
        end)
        return r
    end, function(r, x)
        r.p = x
        r.name:SetText(x.name or "?")
        r.name:SetTextColor(GC.ClassColor(x.class))
        r.name:SetAlpha(x.online and 1 or 0.65)
        r.lv:SetText(x.to .. " |cffffd100+" .. x.gained .. "|r")
        local me = GC.Key(GC.Me()) == GC.Key(x.name)
        if x.done or me or not x.inGuild then
            r.gz:Hide()
            r.done:SetText(me and "You" or x.done and "Sent" or "Left")
        else
            r.gz:Show()
            r.done:SetText("")
        end
    end, "No level-ups seen in this period yet.")
    UI.levelList.box:SetPoint("TOPLEFT", lc, "TOPLEFT", 4, -32)
end

function UI.RefreshDash(g)
    if not g then
        UI.foot:SetText("You are not in a guild.")
        return
    end
    local s = GC.Stats(g, GC.RangeKey())
    UI.stats = s
    local function set(k, v, sub, ...)
        local t = UI.tiles[k]
        t.value:SetText(tostring(v)); t.sub:SetText(sub or ""); t.more = { ... }
    end
    local net = s.joined - s.left
    set("members", s.members, net ~= 0 and ((net > 0 and "+" or "") .. net) or "", s.online .. " online now",
        "Most online at once: " .. s.peak .. " (only counted while you're logged in)")
    set("joined", s.joined)
    set("left", s.left, s.kicked > 0 and (s.kicked .. " kicked") or "")
    set("levels", s.levels, #s.levellers > 0 and (#s.levellers .. (#s.levellers == 1 and " player" or " players")) or "",
        "Levels gained while you were offline are counted when you next log in.")
    set("active", s.active, s.members > 0 and (math.floor(s.active / s.members * 100 + 0.5) .. "%") or "", s.online .. " online now")
    set("avg", s.members > 0 and string.format("%.1f", s.avg) or "-", s.maxed > 0 and (s.maxed .. " at " .. GC.MaxLevel()) or "")

    local n, long = #s.buckets, (s.to - s.from) > 2 * 86400
    local lv, fl = {}, {}
    for i, b in ipairs(s.buckets) do
        local label
        if n == 7 then label = date("%a", b.to - 1)
        elseif i == 1 then label = date(long and "%d %b" or "%H:%M", b.from)
        elseif i == n then label = "Now" end
        local when = date("%d %b %H:%M", b.from) .. " to " .. date("%d %b %H:%M", b.to)
        lv[i] = { up = b.levels, label = label, tip = function(tt)
            tt:AddLine(when); tt:AddLine(b.levels .. (b.levels == 1 and " level gained" or " levels gained"), 1, 1, 1) end }
        fl[i] = { up = b.joined, down = b.left, label = label, tip = function(tt)
            tt:AddLine(when); tt:AddLine(b.joined .. " joined", 1, 1, 1); tt:AddLine(b.left .. " left", 1, 1, 1) end }
    end
    UI.levelChart:SetBars(lv, "No levels seen in this period yet")
    UI.flowChart:SetBars(fl, "Nobody joined or left")
    local br = {}
    for i, b in ipairs(s.brackets) do
        br[i] = { up = b.n, label = b.label, show = true, tip = function(tt)
            tt:AddLine("Level " .. b.range); tt:AddLine(b.n .. (b.n == 1 and " member" or " members"), 1, 1, 1) end }
    end
    UI.bracketChart:SetBars(br, "Waiting for the guild roster")

    local top = s.classes[1] and s.classes[1].n or 1
    for i, r in ipairs(UI.classCard.rows) do
        local c = s.classes[i]
        if c then
            r.c = c
            r.name:SetText(GC.ClassName(c.class))
            r.bar:SetVertexColor(GC.ClassColor(c.class))
            r.bar:SetSize(math.max(2, 88 * c.n / top), 7)
            r.n:SetText(tostring(c.n))
            r:Show()
        else r:Hide() end
    end

    UI.levelList:SetData(s.levellers)
    local todo, me = 0, GC.Key(GC.Me())
    for _, x in ipairs(s.levellers) do if not x.done and x.inGuild and GC.Key(x.name) ~= me then todo = todo + 1 end end
    UI.gzAll:SetEnabled(todo > 0)

    local line = date("%d %b %H:%M", s.from) .. " to now"
    if s.partial then line = line .. "  -  level tracking only began on " .. date("%d %b", s.partial) end
    UI.foot:SetText(line)
end

---------------------------------------------------------------- activity
local FILTERS = { { key = "all", label = "All activity" }, { key = "members", label = "Joins and leaves" },
                  { key = "ranks", label = "Rank changes" }, { key = "levels", label = "Level-ups" },
                  { key = "notes", label = "Notes" } }
local ICON = {
    join = "Spell_ChargePositive", invite = "INV_Letter_15", decline = "INV_Letter_15",
    leave = "Spell_ChargeNegative", kick = "Spell_ChargeNegative", rename = "INV_Misc_Note_01",
    promote = "Spell_Holy_PowerInfusion", demote = "Spell_Shadow_AntiShadow", leader = "INV_Crown_01",
    level = "Spell_Holy_SurgeOfLight", note = "INV_Misc_Note_01", onote = "INV_Misc_Note_01", motd = "INV_Misc_Horn_01",
    craft = "INV_Crown_01", craftoff = "INV_Misc_Note_01",
}

function UI.BuildActivity(p)
    UI.searchA = searchBox(p)
    UI.filterDrop = dropdown(p.tools, 140, FILTERS, function() return UI.filter end, function(k) UI.filter = k end)
    UI.filterDrop:SetPoint("RIGHT", UI.searchA, "LEFT", -12, 0)

    UI.activityList = T.List(p, PAGE_W, 16, function(box)
        local r = rowBase(box)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(15, 15)
        r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.what = cell(r, 28, 470)
        r.when = text(r, "GameFontDisableSmall", "RIGHT")
        r.when:SetPoint("RIGHT", r, "RIGHT", -6, 0)
        r.head = text(r, "GameFontNormal")
        r.head:SetPoint("LEFT", r, "LEFT", 6, 0)
        tooltip(r, function(self, tt)
            local e = self.entry
            if not e then return end
            tt:AddLine(GC.Stamp(e.t))
            tt:AddLine(GC.Describe(e), 1, 1, 1, true)
            if e.from and (e.k == "note" or e.k == "onote") then tt:AddLine("Was: \"" .. e.from .. "\"", 0.7, 0.7, 0.7, true) end
            local src = { chat = "Seen live", log = "From the guild event log (time is approximate)", roster = "Spotted in the roster",
                          sync = "Shared by Guild Chronicle" }
            tt:AddLine(src[e.src] or "", 0.5, 0.5, 0.5)
        end)
        return r
    end, function(r, item)
        local e = item.entry
        r.entry = e
        if not e then
            r.head:SetText(item.head)
            r.what:SetText(""); r.when:SetText(""); r.icon:Hide()
            return
        end
        r.head:SetText("")
        r.when:SetText(GC.Ago(e.t))
        r.icon:SetTexture("Interface\\Icons\\" .. (ICON[e.k] or "INV_Misc_Note_01"))
        r.icon:Show()
        r.what:SetText("|cff" .. ((GC.KINDS[e.k] or {}).color or "ffffff") .. GC.Describe(e) .. "|r")
    end, "Nothing matches.")
    UI.activityList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
end

function UI.ActivityData(g)
    local out = {}
    if not g then return out end
    for _, e in ipairs(g.log) do
        local meta = GC.KINDS[e.k]
        if meta and (UI.filter == "all" or meta.cat == UI.filter)
           and (UI.search == "" or GC.Describe(e):lower():find(UI.search, 1, true)) then
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

-- The same events with a heading before each day.
function UI.ByDay(events)
    local out, last = {}, nil
    local today, yesterday = date("%Y%m%d", GC.Now()), date("%Y%m%d", GC.Now() - 86400)
    for _, e in ipairs(events) do
        local d = date("%Y%m%d", e.t)
        if d ~= last then
            last = d
            out[#out + 1] = { head = d == today and "Today" or d == yesterday and "Yesterday" or date("%A %d %B %Y", e.t) }
        end
        out[#out + 1] = { entry = e }
    end
    return out
end

function UI.RefreshActivity(g)
    if UI.filterDrop.GenerateMenu then UI.filterDrop:GenerateMenu() end
    local events = UI.ActivityData(g)
    UI.activityList:SetData(UI.ByDay(events))
    UI.foot:SetText(g and (#events .. (#events == 1 and " event" or " events") .. "  -  tracking since " .. date("%d %b %Y", g.since or GC.Now()))
        or "You are not in a guild.")
end

---------------------------------------------------------------- members
-- sort key, heading, normal width, the row's text. The same order as Blizzard's roster, with Professions as the extra
-- column at the end. Like theirs, Zone says when someone was last on if they're offline.
local COLS = { { "level", "Level", 42, "lvl" }, { "class", "Class", 42, "cls" }, { "name", "Name", 122, "name" },
               { "seen", "Zone", 96, "seen" }, { "rank", "Rank", 74, "rank" }, { false, "Note", 66, "note" },
               { "prof", "Professions", 146, "prof" } }
local COLS_W, MIN_COL = 588, 30

-- The saved widths, or the normal ones if there are none that fit.
function UI.ColWidths()
    local w, total, saved = {}, 0, GC.S().cols
    for i, c in ipairs(COLS) do
        w[i] = type(saved) == "table" and tonumber(saved[i]) or 0
        if w[i] < MIN_COL then total = -1 break end
        total = total + w[i]
    end
    if math.abs(total - COLS_W) > 0.5 then for i, c in ipairs(COLS) do w[i] = c[3] end end
    return w
end

-- Column i becomes this wide and the ones after it move along, like a spreadsheet. The page can't grow, so the last
-- one takes up the slack; once it's at its smallest, the columns before it give way.
function UI.ResizeCol(start, i, want)
    local w, room = {}, 0
    for n, v in ipairs(start) do w[n] = v; if n > i then room = room + v - MIN_COL end end
    w[i] = math.floor(math.max(MIN_COL, math.min(start[i] + room, want)) + 0.5)
    local extra = w[i] - start[i]
    for n = #w, i + 1, -1 do
        local new = math.max(MIN_COL, w[n] - extra)
        extra = extra - (w[n] - new)
        w[n] = new
    end
    return w
end

-- People with alts get a + in front of their name, and the alts sit further in.
function UI.IndentName(r)
    local m = r.member
    local by = m and (m.child and 22 or m.alts and 14) or 0
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r, "LEFT", (r.nameX or 0) + 8 + by, 0)
    r.name:SetWidth(math.max(10, (r.nameW or 116) - by))
    return by
end

local function placeCells(r, w)
    local x = 0
    for i, c in ipairs(COLS) do
        r[c[4]]:ClearAllPoints()
        r[c[4]]:SetPoint("LEFT", r, "LEFT", x + 8, 0)
        r[c[4]]:SetWidth(w[i] - 10)
        if c[4] == "name" then r.nameX, r.nameW = x, w[i] - 10 end
        x = x + w[i]
    end
    r.fold:ClearAllPoints()
    r.fold:SetPoint("LEFT", r, "LEFT", r.nameX + 5, 0)
    UI.IndentName(r)
end

function UI.LayoutCols(w)
    w = w or UI.ColWidths()
    local x = 0
    for i in ipairs(COLS) do
        local h = UI.colHeads[i]
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", h:GetParent(), "TOPLEFT", x, 0)
        h:SetWidth(w[i])
        x = x + w[i]
    end
    for _, r in ipairs(UI.memberList.rows) do placeCells(r, w) end
end

local function saveCols(w) GC.S().cols = w; UI.LayoutCols() end

-- As wide as the longest text in the column, counting everyone in the list and not just the rows on screen.
function UI.FitCol(i)
    local r, key, wide = UI.fitRow, COLS[i][4], UI.colHeads[i]:GetTextWidth() + 16
    for _, m in ipairs(UI.memberList.data) do
        UI.FillMember(r, m)
        wide = math.max(wide, r[key]:GetUnboundedStringWidth() + 12 + (key == "name" and UI.IndentName(r) or 0))
    end
    r.member = nil
    saveCols(UI.ResizeCol(UI.ColWidths(), i, math.ceil(wide)))
end

-- The strip on a column's right edge: drag to resize, double-click to fit, right-click for the normal widths.
local function colEdge(p, i)
    local e = CreateFrame("Button", nil, p)
    e:SetSize(9, 19)
    e:SetPoint("CENTER", UI.colHeads[i], "RIGHT", 0, 0)
    e:SetFrameLevel(UI.colHeads[i]:GetFrameLevel() + 5)
    e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    e.line = solid(e, "OVERLAY", 1, 0.82, 0, 0.9)
    e.line:SetSize(2, 19)
    e.line:SetPoint("CENTER", e, "CENTER", 0, 0)
    e.line:Hide()
    local function mouseX() return (GetCursorPosition()) / e:GetEffectiveScale() end
    local function leave()
        e.line:Hide()
        if ResetCursor then ResetCursor() end
        GameTooltip:Hide()
    end
    local function stop()
        if not e.start then return end
        e.start = nil
        e:SetScript("OnUpdate", nil)
        if e.now then GC.S().cols = e.now; e.now = nil end
        if not e:IsMouseOver() then leave() end
    end
    e:SetScript("OnEnter", function()
        e.line:Show()
        if SetCursor then SetCursor("UI_RESIZE_CURSOR") end
        if e.start then return end
        GameTooltip:SetOwner(e, "ANCHOR_TOP")
        GameTooltip:AddLine("Drag to resize")
        GameTooltip:AddLine("Double-click to fit, right-click to reset all columns", 1, 1, 1)
        GameTooltip:Show()
    end)
    e:SetScript("OnLeave", function() if not e.start then leave() end end)
    e:SetScript("OnMouseDown", function(_, b)
        if b ~= "LeftButton" then return end
        GameTooltip:Hide()
        e.start, e.from, e.now = UI.ColWidths(), mouseX(), nil
        e:SetScript("OnUpdate", function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then stop() return end
            local d = mouseX() - e.from
            if not e.now and math.abs(d) < 2 then return end      -- a click, not a drag
            e.now = UI.ResizeCol(e.start, i, e.start[i] + d)
            UI.LayoutCols(e.now)
        end)
    end)
    e:SetScript("OnMouseUp", stop)
    e:SetScript("OnHide", function() stop(); leave() end)
    e:SetScript("OnClick", function(_, b) if b == "RightButton" then saveCols(nil) end end)
    e:SetScript("OnDoubleClick", function(_, b) if b ~= "RightButton" then stop(); UI.FitCol(i) end end)
    return e
end

local function icon(p, dim) return "|TInterface\\Icons\\" .. p.icon .. ":14:14:0:0:64:64:5:59:5:59" .. (dim and ":110:110:110" or "") .. "|t" end

-- The class icon Blizzard's roster uses.
local function classIcon(class)
    local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if not c then return "" end
    return string.format("|TInterface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes:16:16:0:0:256:256:%d:%d:%d:%d|t",
        c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256)
end

local function memberFilters()
    local o = { { key = "all", label = "Everyone" }, { key = "chars", label = "Every character" }, { key = "away", label = "Away 14+ days" },
                { key = "crafters", label = "Guild crafters" } }
    for _, p in ipairs(GC.PROFS) do o[#o + 1] = { key = p.id, label = p.name } end
    return o
end

-- Why someone's profession levels are missing: a few words for the column, a sentence for the tooltip.
local function whyNoLevel(m)
    if (tonumber(m.lvl) or 99) < 10 then
        return "Below level 10", "The Armoury only lists characters from level 10, once they have logged out."
    elseif GC.ArmouryTime(GC.Guild()) then
        return "Not in Armoury yet", "Blizzard's Armoury doesn't list them yet, or their profile is private."
    end
    return "Level not known", "Levels come from the Armoury, or from guildmates who use Guild Chronicle."
end

-- "[icon] 300  [icon] Guild Engineer 300", with the title in gold. All grey for someone offline.
function UI.ProfText(m, dim)
    local gold, grey, off = "|cffffd100", "|cff888888", "|r"
    if dim then gold, grey, off = "", "", "" end
    local parts, seen = {}, {}
    local titled = {}
    for _, p in ipairs(m.titles or {}) do titled[p.id] = p end
    local short = #(m.titles or {}) > 1      -- no room for the numbers as well
    local missing = false
    for _, e in ipairs(m.profs and m.profs.list or {}) do
        local p, t = GC.Prof(e.id), titled[e.id]
        seen[e.id] = true
        parts[#parts + 1] = icon(p, dim) .. (t and (" " .. gold .. t.title .. off) or "")
            .. ((e.r and not (t and short)) and (" " .. e.r) or "")
        missing = missing or not e.r
    end
    for _, p in ipairs(m.titles or {}) do
        if not seen[p.id] then parts[#parts + 1] = icon(p, dim) .. " " .. gold .. p.title .. off end
    end
    if missing then parts[#parts + 1] = grey .. (whyNoLevel(m)) .. off end
    if #parts > 0 then return table.concat(parts, "  ") end
    return grey .. (m.profs and "None" or "None known") .. off
end

local function profTip(tt, m)
    local titled = {}
    for _, p in ipairs(m.titles or {}) do
        titled[p.id] = true
        tt:AddLine(icon(p) .. " " .. p.title, 1, 0.82, 0)
    end
    local x = m.profs
    if x then
        local missing = false
        local function lines(list)
            for _, e in ipairs(list or {}) do
                local p = GC.Prof(e.id)
                tt:AddLine(icon(p) .. " " .. p.name .. (e.r and (" " .. e.r .. (e.m and ("/" .. e.m) or "")) or "")
                    .. (e.s and (" - " .. e.s) or ""), 1, 1, 1)
                missing = missing or not e.r
            end
        end
        lines(x.list); lines(x.sec)
        if missing then tt:AddLine("Level not known. " .. select(2, whyNoLevel(m)), 0.7, 0.7, 0.7, true) end
        tt:AddLine("Professions from " .. GC.PROF_SRC[x.src] .. ", " .. GC.Ago(x.t), 0.5, 0.5, 0.5)
    end
    local a = GC.Armoury(GC.Guild(), m.id, m.name)
    if a and (a.ilvl or a.spec or a.stats) then
        tt:AddLine("Armoury", 1, 0.82, 0)
        if a.ilvl then tt:AddLine("Item level " .. a.ilvl, 1, 1, 1) end
        if a.spec then tt:AddLine("Talents: " .. a.spec, 1, 1, 1) end
        for _, l in ipairs(a.stats or {}) do tt:AddLine(l, 1, 1, 1) end
        tt:AddLine("As of " .. GC.Ago(a.t), 0.5, 0.5, 0.5)
    end
end

-- Click a member: hand out or take back the guild's crafter titles.
function UI.MemberMenu(owner, m)
    if not MenuUtil then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(m.name)
        if GC.Key(m.name) ~= GC.Key(GC.Me()) then
            local tell = ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
            if tell then root:CreateButton("Whisper", function() tell(m.name) end) end
            if m.online and C_PartyInfo and C_PartyInfo.InviteUnit then
                root:CreateButton("Invite to group", function() C_PartyInfo.InviteUnit(m.name) end)
            end
        end
        if not GC.CanDesignate() then return end
        local g = GC.Guild()
        local sub = root:CreateButton("Guild professions")
        for _, p in ipairs(GC.PROFS) do
            local id, holder = GC.Crafter(g, p.id)
            local label = p.title
            if holder and id ~= m.id then label = label .. " |cff888888(now " .. holder.name .. ")|r" end
            sub:CreateCheckbox(label, function() return (GC.Crafter(g, p.id)) == m.id end, function()
                GC.Designate(p.id, (GC.Crafter(g, p.id)) ~= m.id and m.id or nil)
            end)
        end
    end)
end

---------------------------------------------------------------- left click: Blizzard's member card
-- Addons aren't allowed to change guild notes, the game's own member card is. So a left click on our row is passed on,
-- by a secure button lying over it, to the row for the same member in Blizzard's roster, which is still there behind
-- our page. Nothing of Blizzard's is called or written to from here, or the game would block the note.
local function theirList() return CommunitiesFrame and CommunitiesFrame.MemberList end

-- Blizzard only makes rows for what fits in its list. Scaled down, everybody fits.
function UI.FitTheirList(on)
    local list = theirList()
    local box = list and list.ScrollBox
    if not box then return end
    local scale = 1
    if on then
        local h, n = list:GetHeight() or 0, (GetNumGuildMembers() or 0) + 5
        if h > 0 then scale = math.max(0.05, math.min(1, h / (n * 20))) end
    end
    if UI.theirScale ~= scale then UI.theirScale = scale; box:SetScale(scale) end
end

function UI.TheirRow(id)
    local list = theirList()
    if not list or not list.ScrollBox or not list.ScrollBox.GetFrames then return nil end
    local found
    for _, r in ipairs(list.ScrollBox:GetFrames() or {}) do
        local info = r.memberInfo
        if info and info.guid == id and not r.professionId then found = r end
    end
    return found
end

local function run(frame, script)
    local fn = frame and frame:GetScript(script)
    if fn then fn(frame) end
end

function UI.BuildCard()
    local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    UI.card = b
    b:Hide()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "click")
    b:SetScript("PreClick", function(self, key)
        self.why = nil
        if key ~= "LeftButton" or InCombatLockdown() then return end
        local m, list = self.row and self.row.member, theirList()
        local target = m and UI.TheirRow(m.id)
        if m and not target and list and list.ShowOfflineButton and not list.ShowOfflineButton:GetChecked() then
            target, self.why = list.ShowOfflineButton, "offline"
        elseif not target then self.why = "none" end
        self:SetAttribute("clickbutton1", target)
    end)
    b:SetScript("PostClick", function(self, key)
        local m = self.row and self.row.member
        if not m then return end
        if key == "RightButton" then UI.MemberMenu(self.row, m)
        elseif self.why == "offline" then GC.Print("Blizzard's list was hiding offline members. It shows them now: click again.")
        elseif self.why == "none" then GC.Print("Couldn't open " .. m.name .. "'s card. Use the Blizzard's roster button for this one.") end
    end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(self, d)
        UI.memberList:Scroll(-d * 3)
        run(self.row, "OnEnter")
    end)
    b:SetScript("OnEnter", function(self) run(self.row, "OnEnter") end)
    b:SetScript("OnLeave", function(self)
        run(self.row, "OnLeave")
        if self.row then self.row:UnlockHighlight() end
        if not InCombatLockdown() then self:Hide() end
    end)
    b:RegisterEvent("PLAYER_REGEN_DISABLED")      -- still allowed to hide it at this moment
    b:SetScript("OnEvent", function(self) self:Hide() end)
    UI.memberList.box:HookScript("OnShow", function() UI.FitTheirList(true) end)
    UI.memberList.box:HookScript("OnHide", function()
        UI.FitTheirList(false)
        if not InCombatLockdown() then b:Hide() end
    end)
    UI.FitTheirList(true)
end

function UI.PlaceCard(r)
    local b = UI.card
    if not b or not r.member or InCombatLockdown() then return end
    local left, bottom, w, h = r:GetRect()
    if not left then return end
    local k = r:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if b.row and b.row ~= r then b.row:UnlockHighlight() end
    b.row = r
    b:SetFrameStrata(r:GetFrameStrata())
    b:SetFrameLevel(r:GetFrameLevel() + 5)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * k, bottom * k)
    b:SetSize(w * k, h * k)
    r.fold:SetFrameLevel(b:GetFrameLevel() + 1)      -- the + stays clickable
    r:LockHighlight()
    b:Show()
end

function UI.BuildMembers(p)
    UI.searchM = searchBox(p)
    UI.memberDrop = dropdown(p.tools, 130, memberFilters, function() return UI.memberFilter end, function(k)
        UI.memberFilter = k
        if type(k) == "number" then UI.memberSort = "prof" end
    end)
    UI.memberDrop:SetPoint("RIGHT", UI.searchM, "LEFT", -12, 0)

    UI.sortButtons, UI.colHeads, UI.colEdges = {}, {}, {}
    for i, c in ipairs(COLS) do
        local k = c[1]
        local b = header(p, 0, 0, c[3], c[2], k and function() UI.memberSort = k; UI.Refresh() end)
        UI.colHeads[i] = b
        if k then UI.sortButtons[k] = b end
    end
    for i = 1, #COLS - 1 do UI.colEdges[i] = colEdge(p, i) end

    local function build(box)
        local r = rowBase(box)
        for _, c in ipairs(COLS) do r[c[4]] = cell(r, 0, 10) end      -- UI.LayoutCols puts them in place
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self, key)      -- only gets here in combat
            if not self.member then return end
            if key == "RightButton" then UI.MemberMenu(self, self.member)
            elseif InCombatLockdown() then GC.Print("The member card can't be opened in combat.") end
        end)
        r.fold = CreateFrame("Button", nil, r)
        r.fold:SetSize(14, 14)
        r.fold:SetScript("OnClick", function()
            UI.open[r.member.id] = not UI.open[r.member.id] or nil
            UI.Refresh()
        end)
        r.fold:Hide()
        tooltip(r, function(self, tt)
            local m = self.member
            if not m then return end
            tt:AddLine(m.name, GC.ClassColor(m.class))
            tt:AddLine("Level " .. tostring(m.lvl or "?") .. " " .. GC.ClassName(m.class) .. ", " .. tostring(m.rank or ""), 1, 1, 1)
            if m.online then tt:AddLine("Online now" .. (m.zone and (" - " .. m.zone) or ""), 0.3, 1, 0.3)
            elseif m.seen then tt:AddLine("Last seen " .. GC.Ago(m.seen), 0.8, 0.8, 0.8) end
            local g = GC.Guild()
            local main = GC.MainOf(g, m.id)
            if main ~= m.id then tt:AddLine("Alt of " .. g.roster[main].name, 0.4, 0.8, 1)
            else
                for i, a in ipairs(GC.People(g)[main]) do
                    local x = g.roster[a]
                    if i > 1 then
                        tt:AddLine("Alt: " .. x.name .. " (" .. (x.lvl or "?") .. " " .. GC.ClassName(x.class) .. ")"
                            .. (x.online and ", online" or ""), 0.4, 0.8, 1)
                    end
                end
            end
            profTip(tt, m)
            local joined = m.joined or m.first
            tt:AddLine(joined and ("Joined " .. GC.Stamp(joined)) or "Joined before tracking started", 0.7, 0.7, 0.7)
            if m.note and m.note ~= "" then tt:AddLine("Note: " .. m.note, 1, 0.82, 0, true) end
            if m.onote and m.onote ~= "" then tt:AddLine("Officer: " .. m.onote, 0.73, 0.67, 1, true) end
            tt:AddLine("Left click: notes and rank", 0.3, 1, 0.3)
            tt:AddLine(GC.CanDesignate() and "Right click: whisper, invite, guild professions" or "Right click: whisper, invite", 0.3, 1, 0.3)
        end)
        r:HookScript("OnEnter", UI.PlaceCard)
        return r
    end
    function UI.FillMember(r, m)
        r.member = m
        local on = m.last or m      -- for a person: whichever of their characters was on last
        local dim = not on.online
        r.name:SetText(m.name .. (m.alts and (dim and " +" .. m.alts or " |cff888888+" .. m.alts .. "|r") or ""))
        UI.IndentName(r)
        r.fold:SetShown(m.alts ~= nil)
        if m.alts then r.fold:SetNormalTexture("Interface\\Buttons\\UI-" .. (UI.open[m.id] and "Minus" or "Plus") .. "Button-Up") end
        r.lvl:SetText(tostring(m.lvl or ""))
        r.cls:SetText(classIcon(m.class))
        r.rank:SetText(m.rank or "")
        r.prof:SetText(UI.ProfText(m, dim))
        r.note:SetText(m.note or "")
        if dim then r.seen:SetText(on.seen and GC.Ago(on.seen) or "Offline")
        elseif on.name ~= m.name then r.seen:SetText("On " .. (on.name:match("^%S+") or on.name))
        else r.seen:SetText(m.zone and m.zone ~= "" and m.zone or "Online") end
        -- as in Blizzard's roster: class color and white when online, everything grey when not
        local c = dim and 0.5 or 1
        for _, col in ipairs(COLS) do if col[4] ~= "cls" then r[col[4]]:SetTextColor(c, c, c) end end
        if not dim then r.name:SetTextColor(GC.ClassColor(m.class)) end
    end
    UI.memberList = T.List(p, PAGE_W, 15, build, UI.FillMember, "Nobody matches.")
    UI.memberList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -22)
    UI.BuildCard()
    UI.fitRow = build(p)      -- never shown, only for measuring
    UI.fitRow:Hide()
    UI.LayoutCols()
end

-- The roster rows are saved with the guild, so these are copies with the extras added.
function UI.MemberData(g)
    local out, byId = {}, {}
    if not g or not g.roster then return out end
    local t, want = GC.Now(), UI.memberFilter
    local titles = {}
    for _, p in ipairs(GC.PROFS) do
        local id = GC.Crafter(g, p.id)
        if id then titles[id] = titles[id] or {}; table.insert(titles[id], p) end
    end
    local people = GC.People(g)
    local grouped = want == "all" and UI.search == ""
    for id, row in pairs(g.roster) do
        local m = setmetatable({ id = id, main = GC.MainOf(g, id), titles = titles[id], profs = GC.ProfsOf(g, id, row.name) }, { __index = row })
        local words, skill = {}, nil
        for _, list in ipairs({ m.profs and m.profs.list or {}, m.profs and m.profs.sec or {} }) do
            for _, e in ipairs(list) do
                words[#words + 1] = GC.Prof(e.id).name .. " " .. (e.s or "")
                if e.id == want then skill = e.r or 0 end
            end
        end
        for _, p in ipairs(m.titles or {}) do
            words[#words + 1] = p.title
            if p.id == want then skill = 10000 end      -- the guild's own crafter comes first
        end
        m.skill = skill
        local show
        if want == "all" or want == "chars" then show = true
        elseif want == "away" then      -- a person is only away when none of their characters has been on
            if m.main == id then
                m.last = GC.LastOn(g, people[id])
                show = not m.last.online and m.last.seen and (t - m.last.seen) >= 14 * 86400
            end
        elseif want == "crafters" then show = m.titles ~= nil
        else show = skill ~= nil end
        local hay = ((m.name or "") .. " " .. (m.rank or "") .. " " .. (m.note or "") .. " " .. GC.ClassName(m.class)
            .. " " .. (m.main ~= id and g.roster[m.main].name or "") .. " " .. table.concat(words, " ")):lower()
        if show and (UI.search == "" or hay:find(UI.search, 1, true)) then
            m.joined = GC.JoinedAt(g, m.name)
            if grouped then byId[id] = m end
            if not grouped then
                out[#out + 1] = m
            elseif m.main == id then
                if #people[id] > 1 then m.alts = #people[id] - 1; m.last = GC.LastOn(g, people[id]) end
                out[#out + 1] = m
            end
        end
    end
    local function first(m)
        local e = m.profs and m.profs.list[1]
        return e and GC.Prof(e.id).name or "~", e and e.r or 0
    end
    local s = UI.memberSort
    table.sort(out, function(a, b)
        if s == "prof" then
            -- with a profession picked: best first; otherwise guild crafters, then by first profession
            if (a.skill or -1) ~= (b.skill or -1) then return (a.skill or -1) > (b.skill or -1) end
            if (a.titles ~= nil) ~= (b.titles ~= nil) then return a.titles ~= nil end
            local an, ar = first(a)
            local bn, br = first(b)
            if an ~= bn then return an < bn end
            if ar ~= br then return ar > br end
        end
        if s == "rank" and (a.ri or 99) ~= (b.ri or 99) then return (a.ri or 99) < (b.ri or 99) end
        if s == "class" and a.class ~= b.class then return GC.ClassName(a.class) < GC.ClassName(b.class) end
        if s == "level" and (a.lvl or 0) ~= (b.lvl or 0) then return (a.lvl or 0) > (b.lvl or 0) end
        if s == "seen" then
            local x, y = a.last or a, b.last or b
            local as = x.online and math.huge or (x.seen or 0)
            local bs = y.online and math.huge or (y.seen or 0)
            if as ~= bs then return as > bs end
        end
        return (a.name or "") < (b.name or "")
    end)
    if not grouped or not next(UI.open) then return out end
    local full = {}
    for _, m in ipairs(out) do
        full[#full + 1] = m
        if m.alts and UI.open[m.id] then
            for i = 2, #people[m.id] do
                local a = byId[people[m.id][i]]
                a.child = true
                full[#full + 1] = a
            end
        end
    end
    return full
end

-- The bar along the bottom: a colored mark, a white number and what it counts, for each figure.
function UI.BuildStats(f)
    local bar = CreateFrame("Frame", nil, f)
    UI.statsBar = bar
    bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 3, 1)
    bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 1)
    bar:SetHeight(20)
    solid(bar, "BACKGROUND", 0, 0, 0, 0.75):SetAllPoints()
    local line = solid(bar, "BORDER", 0.45, 0.36, 0.18, 0.9)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    bar.parts = {}
    for i, c in ipairs({ { 0.33, 0.93, 0.33 }, { 0.5, 0.5, 0.5 }, { 1, 0.55, 0.2 }, { 1, 0.82, 0 } }) do
        local s = CreateFrame("Frame", nil, bar)
        s.mark = solid(s, "ARTWORK", c[1], c[2], c[3])
        s.mark:SetSize(7, 7)
        s.mark:SetPoint("LEFT", s, "LEFT", 0, 0)
        s.num = text(s, "GameFontHighlight")
        s.num:SetPoint("LEFT", s.mark, "RIGHT", 5, 0)
        s.label = text(s, "GameFontNormalSmall")
        s.label:SetPoint("LEFT", s.num, "RIGHT", 4, 0)
        bar.parts[i] = s
    end
    bar.note = text(bar, "GameFontHighlightSmall", "RIGHT")      -- what's filtered, or how fresh the Armoury is
    bar.note:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
end

-- figures = { { number, label }, ... }; none leaves just the note.
function UI.SetStats(figures, note)
    local x = 8
    for i, s in ipairs(UI.statsBar.parts) do
        local v = figures[i]
        s:SetShown(v ~= nil)
        if v then
            s.num:SetText(tostring(v[1]))
            s.label:SetText(v[2])
            local w = 7 + 5 + s.num:GetUnboundedStringWidth() + 4 + s.label:GetUnboundedStringWidth()
            s:SetSize(w, 20)
            s:ClearAllPoints()
            s:SetPoint("LEFT", UI.statsBar, "LEFT", x, 0)
            x = x + w + 18
        end
    end
    UI.statsBar.note:SetText(note or "")
end

function UI.RefreshMembers(g)
    for k, b in pairs(UI.sortButtons) do
        if k == UI.memberSort then b:LockHighlight() else b:UnlockHighlight() end
    end
    if UI.memberDrop.GenerateMenu then UI.memberDrop:GenerateMenu() end
    local data = UI.MemberData(g)
    UI.memberList:SetData(data)
    if not g or not g.roster then
        UI.SetStats({}, g and "Waiting for the guild roster..." or "You are not in a guild.")
        return
    end
    local total, online, away30 = 0, 0, 0
    for _ in pairs(g.roster) do total = total + 1 end
    local people, count = GC.People(g)
    for _, ids in pairs(people) do
        local m = GC.LastOn(g, ids)
        if m.online then online = online + 1
        elseif m.seen and GC.Now() - m.seen >= 30 * 86400 then away30 = away30 + 1 end
    end
    local shown = UI.memberFilter ~= "all" or UI.search ~= ""
    local at = GC.ArmouryTime(g)
    UI.SetStats({ { online, "Online" }, { count - online, "Offline" }, { away30, "Away 30+ days" },
                  { count, count < total and "Members (" .. total .. " characters)" or "Members" } },
        shown and "Showing " .. #data or at and "Armoury checked " .. GC.Ago(at) or "")
end

---------------------------------------------------------------- raid points
function UI.BuildLoot(p)
    local function amount()
        local v = tonumber(UI.amountBox:GetText())
        if not v then GC.Print("Type a number in Amount first.") end
        return v
    end
    local function reason() return UI.reasonBox:GetText() or "" end
    local function picked()
        if UI.pickedName then return UI.pickedName end
        local t = GC.UnitFull("target")
        if t and UnitIsPlayer and UnitIsPlayer("target") then return t end
        GC.Print("Click a name in the list (or target a player) first.")
    end
    local function decay()
        local v = amount(); if not v then return end
        if v <= 0 or v > 100 then GC.Print("Decay needs a percent between 1 and 100 in Amount.") return end
        GC.Decay(v)
    end
    local function undo()
        local h = GC.Undo()
        GC.Print(h and ("Undid: " .. GC.DescribeHist(h)) or "Nothing to undo.")
    end

    UI.lootMenu = button(p.tools, "More options", 110, function(self)
        if not MenuUtil then return end
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateButton("Undo last change", undo)
            root:CreateButton("Decay everyone by Amount %", decay)
            root:CreateButton("Announce standings to the raid", function() GC.Announce() end)
            root:CreateButton("Export as text", function() UI.ShowExport() end)
        end)
    end)
    UI.lootMenu:SetPoint("RIGHT", p.tools, "RIGHT", -4, 0)

    -- standings
    header(p, 0, 0, 140, "Player")
    UI.standHead = header(p, 140, 0, 60, "SP")
    UI.standList = T.List(p, 200, 15, function(box)
        local r = rowBase(box)
        r.name = cell(r, 8, 122)
        r.pts = text(r, nil, "RIGHT"); r.pts:SetPoint("RIGHT", r, "RIGHT", -6, 0)
        r:SetScript("OnClick", function(self)
            UI.pickedName = (UI.pickedName ~= self.who) and self.who or nil
            UI.Refresh()
        end)
        return r
    end, function(r, s)
        r.who = s.name
        r.name:SetText(s.name)
        local L = GC.Loot()
        local cls = L and L.class[s.name]
        if not cls then
            local g = GC.Guild()
            if g and g.roster then
                local k = GC.Key(s.name)
                for _, m in pairs(g.roster) do if GC.Key(m.name) == k then cls = m.class break end end
            end
        end
        r.name:SetTextColor(GC.ClassColor(cls))
        r.pts:SetText(GC.Num(s.pts))
        setSelected(r, UI.pickedName == s.name)
    end, "No points yet. Get a raid together and use Award raid.")
    UI.standList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -22)

    -- drops / history
    local X, W = 208, PAGE_W - 208
    UI.dropsBtn = header(p, X, 0, W / 2, "Raid drops", function() UI.lootView = "drops"; UI.Refresh() end)
    UI.histBtn = header(p, X + W / 2, 0, W / 2, "Points history", function() UI.lootView = "hist"; UI.Refresh() end)
    UI.lootList = T.List(p, W, 10, function(box)
        local r = rowBase(box)
        r.main = cell(r, 8, W - 110)
        r.side = text(r, nil, "RIGHT"); r.side:SetPoint("RIGHT", r, "RIGHT", -6, 0)
        r:SetScript("OnClick", function(self)
            if self.drop then
                UI.pickedDrop = (UI.pickedDrop ~= self.drop.id) and self.drop.id or nil
                UI.Refresh()
            end
        end)
        tooltip(r, function(self, tt)
            if self.drop then
                if self.drop.link then pcall(tt.SetHyperlink, tt, self.drop.link) end
                tt:AddLine("Looted by " .. self.drop.who .. " " .. GC.Ago(self.drop.t)
                    .. (self.drop.zone and (" in " .. self.drop.zone) or ""), 0.8, 0.8, 0.8)
                tt:AddLine(self.drop.cost and ("Charged " .. GC.Num(self.drop.cost) .. " " .. GC.S().label)
                    or "Click to select, then Charge drop.", 1, 0.82, 0, true)
            elseif self.hist then
                tt:AddLine(GC.Stamp(self.hist.t))
                tt:AddLine(GC.DescribeHist(self.hist), 1, 1, 1, true)
            end
        end)
        return r
    end, function(r, item)
        r.drop, r.hist = nil, nil
        if UI.lootView == "drops" then
            r.drop = item
            r.main:SetText(item.who .. ": " .. (item.link or "?"))
            r.side:SetText(item.cost and ("|cffffd100-" .. GC.Num(item.cost) .. "|r") or "|cff888888Not charged|r")
            setSelected(r, UI.pickedDrop == item.id)
        else
            r.hist = item
            r.main:SetText(GC.DescribeHist(item))
            r.side:SetText("|cff888888" .. GC.Ago(item.t) .. "|r")
            setSelected(r, false)
        end
    end)
    UI.lootList.box:SetPoint("TOPLEFT", p, "TOPLEFT", X, -22)

    -- actions
    local a = card(p, W, 92, "Change points")
    a:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 6)
    UI.pickText = text(a, nil, "RIGHT")
    UI.pickText:SetPoint("TOPRIGHT", a, "TOPRIGHT", -8, -7)
    local al = text(a); al:SetPoint("TOPLEFT", a, "TOPLEFT", 8, -34); al:SetText("Amount")
    UI.amountBox = editbox(a, 50); UI.amountBox:SetPoint("LEFT", al, "RIGHT", 10, 0); UI.amountBox:SetText("10")
    local rl = text(a); rl:SetPoint("LEFT", UI.amountBox, "RIGHT", 14, 0); rl:SetText("Reason")
    UI.reasonBox = editbox(a, 200); UI.reasonBox:SetPoint("LEFT", rl, "RIGHT", 10, 0)
    local acts = {
        { "Award raid", function()
            local v = amount(); if not v then return end
            local names = GC.GroupNames()
            if #names <= 1 and not (IsInGroup and IsInGroup()) then GC.Print("You are not in a raid or group.") return end
            GC.Award(names, v, reason())
            GC.Print(string.format("Gave %s %s to %d players.", GC.Num(v), GC.S().label, #names))
        end },
        { "Add", function()
            local v = amount(); local n = v and picked(); if not n then return end
            GC.Award({ n }, math.abs(v), reason())
        end },
        { "Take away", function()
            local v = amount(); local n = v and picked(); if not n then return end
            GC.Award({ n }, -math.abs(v), reason())
        end },
        { "Charge drop", function()
            local v = amount(); if not v then return end
            if not UI.pickedDrop then GC.Print("Click a drop in the Raid drops list first.") return end
            local d = GC.FindDrop(UI.pickedDrop)
            if d and d.cost then GC.Print("That drop is already charged. Use Undo to change it.") return end
            GC.Charge(UI.pickedDrop, math.abs(v))
        end },
    }
    for i, b in ipairs(acts) do
        button(a, b[1], 92, b[2]):SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 8 + (i - 1) * 96, 8)
    end
end

function UI.RefreshLoot(g)
    UI.standHead:SetText(GC.S().label)
    UI.standList:SetData(GC.Standings())
    UI.pickText:SetText(UI.pickedName or "|cff888888Click a player to select them|r")
    if UI.lootView == "drops" then UI.dropsBtn:LockHighlight(); UI.histBtn:UnlockHighlight()
    else UI.histBtn:LockHighlight(); UI.dropsBtn:UnlockHighlight() end
    local L, items = g and g.loot, {}
    if L then
        local src = UI.lootView == "drops" and L.drops or L.hist
        for i = #src, 1, -1 do items[#items + 1] = src[i] end
    end
    UI.lootList.emptyText = UI.lootView == "drops" and "Epic loot from your raids shows up here." or "No points given out yet."
    UI.lootList:SetData(items)
    UI.foot:SetText(g and "Points are kept on this computer only." or "You are not in a guild.")
end

function UI.ShowExport()
    if not UI.export then
        local e = CreateFrame("Frame", "GuildChronicleExport", UIParent, "BasicFrameTemplateWithInset")
        e:SetSize(260, 320)
        e:SetPoint("CENTER")
        e:SetFrameStrata("DIALOG")
        local sf = CreateFrame("ScrollFrame", nil, e, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", e, "TOPLEFT", 12, -30)
        sf:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -30, 12)
        local box = CreateFrame("EditBox", nil, sf)
        box:SetMultiLine(true)
        box:SetFontObject(ChatFontNormal)
        box:SetWidth(210)
        box:SetAutoFocus(false)
        box:SetScript("OnEscapePressed", function() e:Hide() end)
        sf:SetScrollChild(box)
        e.box = box
        if UISpecialFrames then tinsert(UISpecialFrames, "GuildChronicleExport") end
        UI.export = e
    end
    UI.export.box:SetText("name," .. GC.S().label .. "\n" .. GC.ExportText())
    UI.export:Show()
    UI.export.box:HighlightText()
    UI.export.box:SetFocus()
end

---------------------------------------------------------------- /gch
function UI.Open(tab)
    if not GC.GuildName() then GC.Print("You are not in a guild.") return end
    local ok, why = (tab == "members" and roster or page):OpenWindow(tab)
    if not ok then GC.Print(why) end
end

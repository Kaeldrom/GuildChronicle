-- Guild Chronicle's pages in the guild window: Dashboard, Activity and Raid points behind its own side tab, and the
-- member list in place of Blizzard's Roster.
local GC = GuildChronicle
local T = GuildTabs
if not GC.PROFS or not GC.SortBoard or not GC.Foes then      -- updated while the game was running: it only notices new files after a restart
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
local PAGES = { dash = "pageDash", activity = "pageActivity", loot = "pageLoot", pvp = "pagePvp", hunt = "pageHunt" }      -- the setting that switches each one on
function UI.AllOff()
    for _, k in pairs(PAGES) do if GC.S()[k] then return false end end
    return true
end

-- The cog in the top right corner, with the filters moved over to make room.
function UI.AddCog(p)
    local b = CreateFrame("Button", nil, p.frame)
    p.cog = b
    b:SetSize(20, 20)
    b:SetPoint("BOTTOMRIGHT", p.inset, "TOPRIGHT", -5, 9)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAtlas("questlog-icon-setting")
    t:SetSize(16, 17)
    t:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetHighlightAtlas("questlog-icon-setting", "ADD")
    b:SetScript("OnClick", function()
        if GC.OpenSettings then GC.OpenSettings() else GC.Print("Please close the game completely and start it again to get the settings page.") end
    end)
    tooltip(b, function(_, tt) tt:AddLine("Settings"); tt:AddLine("Choose what Guild Chronicle shows and does.", 1, 1, 1, true) end)
    for _, page in pairs(p.pages) do
        page.tools:ClearAllPoints()
        page.tools:SetPoint("BOTTOMRIGHT", p.inset, "TOPRIGHT", -26, 4)
    end
end

local page = T.NewPage({
    name = "Guild Chronicle", frameName = "GuildChronicleFrame", order = 10, top = true,
    icon = "Interface\\AddOns\\GuildChronicle\\Icon",
    tabs = { { "dash", "Dashboard" }, { "activity", "Activity" }, { "pvp", "PvP" }, { "hunt", "Bounties" }, { "loot", "Raid SP" } },
    onShow = function() GC.RequestRoster(); GC.RequestEventLog() end,
    tabOff = function(key) return not GC.S()[PAGES[key]] end,
    off = function() return UI.AllOff() end,
    build = function(p)
        UI.AddCog(p)
        UI.tabs, UI.pages, UI.foot = p.tabs, p.pages, p.foot
        UI.BuildDash(p.pages.dash)
        UI.BuildActivity(p.pages.activity)
        UI.BuildPvp(p.pages.pvp)
        UI.BuildHunt(p.pages.hunt)
        UI.BuildLoot(p.pages.loot)
    end,
    refresh = function(p)
        local g = GC.Guild()
        p:SetTabText("loot", "Raid " .. GC.S().label)
        UI.FitTools(p)
        if p.tab == "dash" then UI.RefreshDash(g)
        elseif p.tab == "activity" then UI.RefreshActivity(g)
        elseif p.tab == "pvp" then UI.RefreshPvp(g)
        elseif p.tab == "hunt" then UI.RefreshHunt(g)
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
        UI.AddCog(p)
        p.foot:Hide()
        UI.BuildStats(p.frame)
        UI.BuildMembers(p.pages.members)
        local b = button(p.frame, "Blizzard's roster", 120, function() UI.BlizzardRoster() end)
        b:SetPoint("LEFT", UI.offlineCheck.Text or UI.offlineCheck, "RIGHT", 14, 0)      -- after the words, however long they are
        b:SetFrameLevel(p.frame:GetFrameLevel() + 3)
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
    UI.PlaceChat()
end
function UI.BlizzardRoster()
    GC.S().blizzardRoster = true
    T.Close()
    -- Opened from the Dashboard, Blizzard's window is still on another tab: only a real click may switch it.
    if T.host.RosterTab.displayMode ~= T.host.displayMode then GC.Print("Click the Roster tab to see Blizzard's roster.") end
    T.Cover()
end

-- The filters share a row with the tabs, and how wide those are depends on the player's font. The filters get what is
-- left: first they narrow, each no further than its least, and if that isn't enough the lot is drawn smaller.
function UI.FitTools(p)
    local tools = p.pages[p.tab] and p.pages[p.tab].tools
    if not tools or not tools.fit then return end
    local tabs = 8
    for _, b in pairs(p.tabs) do if b:IsShown() then tabs = tabs + (b:GetWidth() or 0) + 1 end end
    local room, want, least = T.PAGE_W + 12 - 26 - 12 - tabs, 0, 0
    for _, x in ipairs(tools.fit) do if x[4] > 0 then want, least = want + x[2] + x[4], least + x[3] + x[4] end end      -- 0: takes another's place
    local share = want > least and math.max(0, math.min(1, (room - least) / (want - least))) or 1
    for _, x in ipairs(tools.fit) do x[1]:SetWidth(math.floor(x[3] + (x[2] - x[3]) * share)) end
    tools:SetScale(room < least and math.max(0.7, room / least) or 1)
end

function UI.Refresh() page:Refresh(); roster:Refresh(); UI.RefreshChatList() end

function UI.ApplySettings()
    if T.host then
        if T.current == roster and GC.S().blizzardRoster then T.Close() end
        T.Place()
    end
    if page.frame then page:ShowTab(page.tab) end
    UI.Refresh()
end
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
    p.tools.fit = { { UI.rangeDrop, 170, 110, 4 } }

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
    p.tools.fit = { { UI.searchA, 120, 84, 4 }, { UI.filterDrop, 140, 100, 12 } }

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
-- Everything here is laid out with the sizes, fonts and textures of Blizzard's own member list (CommunitiesMemberList).
-- sort key, heading, normal width, the row's field, where the text starts in the column, and how much narrower than the
-- column it is. The same order as Blizzard's roster, with Professions as the extra column at the end. Like theirs, Zone
-- says when someone was last on if they're offline.
local COLS = { { "level", "Level", 38, "lvl", 5, 5 }, { "class", "Class", 43, "cls", 15, 15 }, { "name", "Name", 98, "name", 6, 3 },
               { "seen", "Zone", 98, "seen", 11, 8 }, { "rank", "Rank", 83, "rank", 10, 8 }, { false, "Note", 112, "note", 10, 19 },
               { "prof", "Professions", 115, "prof", 11, 11 } }
local COLS_W, COLS_X, MIN_COL = 587, -1, 30
local LIST_W, LIST_H, LIST_ROWS = 592, 315, 15

local function rgb(color, r, g, b) if color and color.GetRGB then return color:GetRGB() end return r, g, b end

-- Who leads the guild, and who is away or busy: the icons next to the names in Blizzard's list.
local clubAt, club
function UI.ClubInfo(id)
    if not club or GC.Now() - clubAt > 10 then
        club, clubAt = {}, GC.Now()
        local guild = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
        for _, member in ipairs(guild and C_Club.GetClubMembers(guild) or {}) do
            local i = C_Club.GetMemberInfo(guild, member)
            if i and GC.Safe(i.guid) and i.guid then club[i.guid] = { role = i.role, presence = i.presence } end
        end
    end
    local i, E = club[id], Enum
    if not i or not E or not E.ClubRoleIdentifier or not E.ClubMemberPresence then return nil, nil end
    local R, P = E.ClubRoleIdentifier, E.ClubMemberPresence
    return (i.role == R.Owner or i.role == R.Leader) and "Interface\\GroupFrame\\UI-Group-LeaderIcon"
            or i.role == R.Moderator and "Interface\\GroupFrame\\UI-Group-AssistantIcon" or nil,
        i.presence == P.Away and (FRIENDS_TEXTURE_AFK or "Interface\\FriendsFrame\\StatusIcon-Away")
            or i.presence == P.Busy and (FRIENDS_TEXTURE_DND or "Interface\\FriendsFrame\\StatusIcon-DnD") or nil
end

-- "3 days ago", in the words Blizzard's roster uses.
function UI.LastOnline(t)
    if not t then return COMMUNITIES_PRESENCE_OFFLINE or "Offline" end
    if not TimeUtil or not TimeUtil.GetRecentTimeDate then return GC.Ago(t) end
    local h = math.max(0, math.floor((GC.Now() - t) / 3600))
    local d = math.floor(h / 24)
    local y = math.floor(d / 365)
    local m = math.min(11, math.floor((d - y * 365) / 30))
    return TimeUtil.GetRecentTimeDate(y, m, d - y * 365 - m * 30, h % 24)
end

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

-- The game's green "online" dot, for the alt somebody is playing.
local ONLINE = FRIENDS_TEXTURE_ONLINE or "Interface\\FriendsFrame\\StatusIcon-Online"
local ONLINE_DOT = "|T" .. ONLINE .. ":12:12|t"

-- The name with the icons around it, as Blizzard does it. The + goes in the gap before it, and alts sit further in.
-- Returns how much room the extras take.
function UI.IndentName(r)
    local m = r.member
    local by = m and m.child and 10 or 0
    local lead, status = nil, nil
    if m then lead, status = UI.ClubInfo(m.id) end
    local left = by + (status and 16 or 0)
    local taken = by + (status and 20 or 0) + (lead and (status and 20 or 25) or 0)
    local x, w = r.nameX or 0, math.max(10, (r.nameW or 95) - taken)
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r, "LEFT", x + left, 0)
    r.name:SetWidth(w)
    r.dot:SetShown(m ~= nil and m.child and m.online and true or false)      -- in the gap where a main has the +
    r.dot:ClearAllPoints()
    r.dot:SetPoint("LEFT", r, "LEFT", x + by - 15, 0)
    r.status:SetShown(status ~= nil)
    if status then
        r.status:SetTexture(status)
        r.status:ClearAllPoints()
        r.status:SetPoint("LEFT", r, "LEFT", x + by, 0)
    end
    r.lead:SetShown(lead ~= nil)
    if lead then
        r.lead:SetTexture(lead)
        r.lead:ClearAllPoints()
        r.lead:SetPoint("LEFT", r, "LEFT", x + left + math.min(w, r.name:GetUnboundedStringWidth() or w), 0)
    end
    return taken
end

local function placeCells(r, w)
    local x = COLS_X
    for i, c in ipairs(COLS) do
        local f = r[c[4]]
        f:ClearAllPoints()
        f:SetPoint("LEFT", r, "LEFT", x + c[5], 0)
        if c[4] ~= "cls" then f:SetWidth(math.max(10, w[i] - c[6])) end
        if c[4] == "name" then r.nameX, r.nameW = x + c[5], w[i] - c[6] end
        x = x + w[i]
    end
    r.fold:ClearAllPoints()
    r.fold:SetPoint("RIGHT", r, "LEFT", r.nameX - 2, 0)
    UI.IndentName(r)
end

function UI.LayoutCols(w)
    w = w or UI.ColWidths()
    local x = COLS_X
    for i in ipairs(COLS) do
        local h = UI.colHeads[i]
        h:ClearAllPoints()
        h:SetPoint("BOTTOMLEFT", h:GetParent(), "TOPLEFT", x, 1)
        h:SetWidth(w[i] + (i < #COLS and 2 or 0))      -- Blizzard's headings overlap by 2
        x = x + w[i]
    end
    for _, r in ipairs(UI.memberList.rows) do placeCells(r, w) end
end

local function saveCols(w) GC.S().cols = w; UI.LayoutCols() end

-- As wide as the longest text in the column, counting everyone in the list and not just the rows on screen.
function UI.FitCol(i)
    local r, key, wide = UI.fitRow, COLS[i][4], UI.colHeads[i]:GetTextWidth() + 16
    if key == "cls" then return saveCols(UI.ResizeCol(UI.ColWidths(), i, math.ceil(wide))) end
    for _, m in ipairs(UI.memberList.data) do
        UI.FillMember(r, m)
        wide = math.max(wide, r[key]:GetUnboundedStringWidth() + COLS[i][6] + 2 + (key == "name" and UI.IndentName(r) or 0))
    end
    r.member = nil
    saveCols(UI.ResizeCol(UI.ColWidths(), i, math.ceil(wide)))
end

-- The strip on a column's right edge: drag to resize, double-click to fit, right-click for the normal widths.
local function colEdge(p, i)
    local e = CreateFrame("Button", nil, p)
    e:SetSize(9, 24)
    e:SetPoint("CENTER", UI.colHeads[i], "RIGHT", -1, 0)
    e:SetFrameLevel(UI.colHeads[i]:GetFrameLevel() + 5)
    e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    e.line = solid(e, "OVERLAY", 1, 0.82, 0, 0.9)
    e.line:SetSize(2, 24)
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

-- "[icon] 300  [icon] Guild Engineer 300", in the row's own color like Blizzard's text. The icons go grey with it.
function UI.ProfText(m, dim)
    local parts, seen = {}, {}
    local titled = {}
    for _, p in ipairs(m.titles or {}) do titled[p.id] = p end
    local short = #(m.titles or {}) > 1      -- no room for the numbers as well
    local missing = false
    for _, e in ipairs(m.profs and m.profs.list or {}) do
        local p, t = GC.Prof(e.id), titled[e.id]
        seen[e.id] = true
        parts[#parts + 1] = icon(p, dim) .. (t and (" " .. t.title) or "")
            .. ((e.r and not (t and short)) and (" " .. e.r) or "")
        missing = missing or not e.r
    end
    for _, p in ipairs(m.titles or {}) do
        if not seen[p.id] then parts[#parts + 1] = icon(p, dim) .. " " .. p.title end
    end
    if missing then parts[#parts + 1] = (whyNoLevel(m)) end
    if #parts > 0 then return table.concat(parts, "  ") end
    return m.profs and "None" or "None known"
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
        if self.row and self.row.list then self.row.list:Scroll(-d * 3) end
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
end

-- While this list of ours is on screen, everybody in it needs a row in Blizzard's.
function UI.UseCard(list)
    UI.cardLists = UI.cardLists or {}
    table.insert(UI.cardLists, list)
    for _, r in ipairs(list.rows) do r.list = list end
    list.box:HookScript("OnShow", function() UI.FitTheirList(true) end)
    list.box:HookScript("OnHide", function()
        local other = false
        for _, l in ipairs(UI.cardLists) do if l ~= list and l.box:IsVisible() then other = true end end
        UI.FitTheirList(other)
        if not InCombatLockdown() then UI.card:Hide() end
    end)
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

-- A row as in Blizzard's list: its background and highlight, 20 high, white 10 point text. Shared by the Roster and Chat tabs.
local function memberRow(box)
    local r = CreateFrame("Button", nil, box)
    r:SetSize(LIST_W, 20)
    local bg = r:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\GuildFrame\\GuildFrame")
    bg:SetTexCoord(0.36230469, 0.38183594, 0.95898438, 0.99804688)
    bg:SetAllPoints()
    r.stripe = r:CreateTexture(nil, "BACKGROUND")      -- T.List shows and hides it; Blizzard's rows are all the same
    r:SetHighlightTexture("Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar", "ADD")
    r.name = text(r, "GameFontHighlightSmall")
    r.lead = r:CreateTexture(nil, "OVERLAY")
    r.lead:SetSize(12, 12)
    r.status = r:CreateTexture(nil, "OVERLAY")
    r.status:SetSize(16, 16)
    r.dot = r:CreateTexture(nil, "OVERLAY")
    r.dot:SetTexture(ONLINE)
    r.dot:SetSize(14, 14)
    r.dot:Hide()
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
    if main ~= m.id then tt:AddLine("Alt of " .. g.roster[main].name, 0.4, 0.8, 1) end
    for i, a in ipairs(GC.People(g)[main]) do
        local x = g.roster[a]
        if i > 1 and a ~= m.id then
            tt:AddLine((main ~= m.id and "Other alt: " or "Alt: ") .. x.name .. " (" .. (x.lvl or "?") .. " " .. GC.ClassName(x.class) .. ")"
                .. (x.online and ", online " .. ONLINE_DOT or ""), 0.4, 0.8, 1)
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

-- Which alt someone is on: the first name, or all of it if that's the same as their main's.
local function onAlt(m, on)
    local short = GC.Short1(on.name)
    return short == GC.Short1(m.name) and on.name or short
end

-- The name, its icons and the +. Returns whether to grey the row, and the character this person was last on.
local function fillName(r, m, label)
    r.member = m
    local on = m.last or m
    local dim = not on.online
    r.name:SetText(label or m.name)
    if dim then r.name:SetTextColor(rgb(DISABLED_FONT_COLOR, 0.5, 0.5, 0.5)) else r.name:SetTextColor(GC.ClassColor(m.class)) end
    UI.IndentName(r)
    r.fold:SetShown(m.alts ~= nil)
    if m.alts then r.fold:SetNormalTexture("Interface\\Buttons\\UI-" .. (UI.open[m.id] and "Minus" or "Plus") .. "Button-Up") end
    return dim, on
end

-- The dark marble Blizzard has behind the list. Its rows are see-through, so this sets their color.
local function marble(f, sub)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble", "REPEAT", "REPEAT")
    t:SetHorizTile(true)
    t:SetVertTile(true)
    return t
end

-- Blizzard puts the scroll bar next to its list rather than in it, on marble.
local function besideList(list, p, h)
    local bar = list.bar
    bar:SetParent(p)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", list.box, "TOPLEFT", list.rowW + 4, -3)
    bar:SetPoint("BOTTOMLEFT", list.box, "TOPLEFT", list.rowW + 4, 2 - h)
    marble(bar):SetAllPoints()
    -- one more row than fits, cut off at the bottom like theirs
    list.box:SetHeight(h)
    list.box:SetClipsChildren(true)
    list.count = list.count - 1
    local border = CreateFrame("Frame", nil, p, "InsetFrameTemplate")
    border:SetPoint("TOPLEFT", list.box, "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", list.box, "TOPLEFT", list.rowW, -h - 2)
    if border.SetUsingParentLevel then border:SetUsingParentLevel(false) end
    border:SetFrameLevel((list.box:GetFrameLevel() or 1) + 20)
    border:EnableMouse(false)
    if border.Bg then border.Bg:Hide() end
end

function UI.BuildMembers(p)
    -- the same place in the window as Blizzard's list
    local f = UI.roster.frame
    UI.roster.inset:Hide()
    local back = marble(f, -7)
    back:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -38)
    back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 22)
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -61)
    p:SetSize(LIST_W, LIST_H)
    p.tools:ClearAllPoints()
    p.tools:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -14, 27)
    UI.roster.cog:ClearAllPoints()
    UI.roster.cog:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", 8, 32)

    local top = CreateFrame("Frame", nil, p, "ColumnDisplayTemplate")
    top:SetPoint("TOPLEFT", p, "TOPLEFT", -3, 60)
    top:SetPoint("TOPRIGHT", p, "TOPRIGHT", 20, 60)
    top:SetHeight(60)
    top:SetFrameLevel(f:GetFrameLevel() + 1)      -- over the marble, under the buttons
    UI.roster.cog:SetFrameLevel(f:GetFrameLevel() + 3)

    UI.searchM = searchBox(p)
    UI.memberDrop = dropdown(p.tools, 130, memberFilters, function() return UI.memberFilter end, function(k)
        UI.memberFilter = k
        if type(k) == "number" then UI.memberSort = "prof" end
    end)
    UI.memberDrop:SetPoint("RIGHT", UI.searchM, "LEFT", -12, 0)

    local off = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    UI.offlineCheck = off
    off:SetSize(32, 32)
    off:SetPoint("BOTTOMLEFT", p, "TOPLEFT", 0, 26)
    if off.Text then off.Text:SetText(COMMUNITIES_MEMBER_LIST_SHOW_OFFLINE or "Show Offline") end
    off:SetScript("OnClick", function(self)
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        GC.S().showOffline = self:GetChecked() and true or false
        UI.Refresh()
    end)

    UI.colHeads, UI.colEdges = {}, {}
    for i, c in ipairs(COLS) do
        local b = CreateFrame("Button", nil, p, "ColumnDisplayButtonNoScriptsTemplate")
        b:SetSize(c[3], 24)
        b:SetText(c[2])
        if c[1] then b:SetScript("OnClick", function() UI.memberSort = c[1]; UI.Refresh() end) else b:EnableMouse(false) end
        UI.colHeads[i] = b
    end
    for i = 1, #COLS - 1 do UI.colEdges[i] = colEdge(p, i) end

    local function build(box)
        local r = memberRow(box)
        for _, k in ipairs({ "lvl", "seen", "rank", "note", "prof" }) do r[k] = text(r, "GameFontHighlightSmall") end      -- UI.LayoutCols puts them in place
        r.cls = r:CreateTexture(nil, "OVERLAY")
        r.cls:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        r.cls:SetSize(16, 16)
        return r
    end
    function UI.FillMember(r, m)
        local dim, on = fillName(r, m)
        r.lvl:SetText(tostring(m.lvl or ""))
        local c = m.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[m.class]
        r.cls:SetShown(c ~= nil)
        if c then r.cls:SetTexCoord(c[1], c[2], c[3], c[4]) end
        r.rank:SetText(m.rank or "")
        r.prof:SetText(UI.ProfText(m, dim))
        r.note:SetText(m.note or "")
        if dim then r.seen:SetText(UI.LastOnline(on.seen))
        elseif on.name ~= m.name then r.seen:SetText("On " .. ONLINE_DOT .. onAlt(m, on))
        else r.seen:SetText(m.zone or "") end
        for _, k in ipairs({ "lvl", "seen", "rank", "note", "prof" }) do
            if dim then r[k]:SetTextColor(rgb(DISABLED_FONT_COLOR, 0.5, 0.5, 0.5)) else r[k]:SetTextColor(rgb(HIGHLIGHT_FONT_COLOR, 1, 1, 1)) end
        end
    end
    UI.memberList = T.List(p, LIST_W + 18, LIST_ROWS + 1, build, UI.FillMember, "Nobody matches.")
    UI.memberList.rowW = LIST_W
    UI.memberList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    besideList(UI.memberList, p, LIST_H)
    if not UI.card then UI.BuildCard() end
    UI.UseCard(UI.memberList)
    UI.FitTheirList(true)
    UI.fitRow = build(p)      -- never shown, only for measuring
    UI.fitRow:Hide()
    UI.LayoutCols()
end

---------------------------------------------------------------- the Chat tab
-- The names down the right of the guild chat, lying over Blizzard's list: the character each person is on, or was last
-- on, with their main's first name in grey at the right if it's an alt.
-- Its position is read from theirs; nothing of theirs is changed.
function UI.BuildChatList()
    local host = T.host
    local f = CreateFrame("Frame", nil, host)
    UI.chatFrame = f
    f:Hide()
    f:SetPoint("TOPLEFT", host.MemberList, "TOPLEFT", 0, 0)
    f:SetPoint("BOTTOMRIGHT", host.MemberList, "BOTTOMRIGHT", 14, 0)
    f:SetFrameLevel(110)      -- the border of Blizzard's list is at 100
    f:EnableMouse(true)
    marble(f, -8):SetAllPoints()
    local w, h = 139, 335
    local list = T.List(f, w + 18, math.floor(h / 20) + 1, function(box)
        local r = memberRow(box)
        r.nameX = 4
        r.who = text(r, "GameFontDisableSmall", "RIGHT")
        r.who:SetPoint("RIGHT", r, "RIGHT", -5, 0)
        return r
    end, function(r, m)
        local main = m.main ~= m.id and GC.Guild().roster[m.main]
        local short = main and GC.Short1(main.name)
        r.who:SetText(short and (short == GC.Short1(m.name) and "alt" or short) or "")      -- same first name: that says who it is
        -- a long name is cut short rather than running into whose it is
        local w = main and math.min(60, math.ceil(r.who:GetUnboundedStringWidth() or 60) + 1) or 0
        r.who:SetWidth(math.max(1, w))
        r.nameW = 130 - (main and w + 4 or 0)
        fillName(r, m)
    end, "")
    UI.chatList = list
    list.rowW = w
    list.box:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    besideList(list, f, h)
    if not UI.card then UI.BuildCard() end
    UI.UseCard(list)
    f:SetScript("OnShow", function() GC.RequestRoster(); UI.RefreshChatList() end)
end

function UI.RefreshChatList()
    if not UI.chatFrame or not UI.chatFrame:IsShown() then return end
    UI.chatList:SetData(UI.ChatPeople(GC.Guild()))
end

-- Every character that's online, and for people who aren't, the one they were last on.
function UI.ChatPeople(g)
    local out = {}
    if not g or not g.roster then return out end
    local people, last = GC.People(g), {}
    for main, ids in pairs(people) do last[main] = GC.LastOn(g, ids) end
    for _, m in ipairs(UI.MemberData(g, { want = "chars", search = "", sort = "online", offline = true })) do
        if m.online or last[m.main] == g.roster[m.id] then out[#out + 1] = m end
    end
    return out
end

-- Runs whenever Blizzard lays out the window's tabs. Only for your own guild, on the Chat tab at full size.
function UI.PlaceChat()
    local host = T.host
    UI.NameChat()
    local g = GC.Guild()
    local on = GC.S().chatList and GC.S().groupAlts and g and g.roster and host.MemberList and host.ChatTab
        and host.GuildInfoTab and host.GuildInfoTab:IsShown() and host.ChatTab.displayMode ~= nil and host.displayMode == host.ChatTab.displayMode
    if on and not UI.chatFrame then UI.BuildChatList() end
    if UI.chatFrame and UI.chatFrame:IsShown() ~= (on and true or false) then UI.chatFrame:SetShown(on and true or false) end
end

-- The main's name after an alt's, in the guild chat of the Chat tab. Blizzard writes those lines without asking addons
-- about names, so ours goes in after each redraw: on the visible lines only, the messages themselves stay as they were.
function UI.NameChat()
    local mf = T.host.Chat and T.host.Chat.MessageFrame
    if UI.chatNamed or not mf or not mf.AddOnDisplayRefreshedCallback then return end
    UI.chatNamed = true
    mf:AddOnDisplayRefreshedCallback(function(frame)
        if not GC.S().chatMains then return end
        for _, line in ipairs(frame.visibleLines or {}) do
            local t = line:IsShown() and line:GetText()
            if t and GC.Safe(t) then
                local new = GC.ChatLine(t)
                if new ~= t then line:SetText(new) end
            end
        end
    end)
end

-- The roster rows are saved with the guild, so these are copies with the extras added.
function UI.MemberData(g, o)
    local out, byId = {}, {}
    if not g or not g.roster then return out end
    o = o or { want = UI.memberFilter, search = UI.search, sort = UI.memberSort, offline = GC.S().showOffline }
    local t, want, search = GC.Now(), o.want, o.search
    local titles = {}
    for _, p in ipairs(GC.PROFS) do
        local id = GC.Crafter(g, p.id)
        if id then titles[id] = titles[id] or {}; table.insert(titles[id], p) end
    end
    local people = GC.People(g)
    local grouped = want == "all" and search == ""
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
        if show and not o.offline and want ~= "away" then      -- a person counts as online on any of their characters
            show = (grouped and GC.LastOn(g, people[m.main]) or row).online
        end
        if show and (search == "" or hay:find(search, 1, true)) then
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
    local s = o.sort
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
        if s == "online" then
            local x, y = (a.last or a).online and true or false, (b.last or b).online and true or false
            if x ~= y then return x end
        end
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

-- The line along the bottom, in the font of Blizzard's member count: a white number and what it counts, for each figure.
function UI.BuildStats(f)
    local bar = CreateFrame("Frame", nil, f)
    UI.statsBar = bar
    bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 3, 1)
    bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 1)
    bar:SetHeight(20)
    bar.parts = {}
    for i = 1, 4 do
        local s = CreateFrame("Frame", nil, bar)
        s.num = text(s, "GameFontHighlightSmall")
        s.num:SetPoint("LEFT", s, "LEFT", 0, 0)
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
            local w = s.num:GetUnboundedStringWidth() + 4 + s.label:GetUnboundedStringWidth()
            s:SetSize(w, 20)
            s:ClearAllPoints()
            s:SetPoint("LEFT", UI.statsBar, "LEFT", x, 0)
            x = x + w + 18
        end
    end
    UI.statsBar.note:SetText(note or "")
end

function UI.RefreshMembers(g)
    UI.offlineCheck:SetChecked(GC.S().showOffline)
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
    p.tools.fit = { { UI.lootMenu, 110, 96, 4 } }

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

---------------------------------------------------------------- PvP
UI.pvpBack = "all"      -- "all" = all time, 0 = this week, 1 = last week
UI.pvpSort, UI.pvpUp = "hk", false
local MEDAL = { "ffd100", "c7c7cf", "cd7f32" }
local PERIODS = { { "all", "All time" }, { 0, "This week" }, { 1, "Last week" } }

local function plural(n, one) return n .. " " .. one .. (n == 1 and "" or "s") end
local function pct(v) return v and string.format("%d%%", v * 100 + 0.5) or "-" end
local function ratio(v) return v and string.format(v >= 100 and "%.0f" or "%.1f", v) or "-" end

-- x, width, key, heading, what it means
local PVP_COLS = {
    { 0, 26, nil, "#" }, { 26, 118, "name", "Name" },
    { 144, 48, "hk", "Kills", "Honorable kills: every enemy player whose death you had a part in." },
    { 192, 52, "world", "World", "Honorable kills in the open world." },
    { 244, 44, "bgk", "BG", "Honorable kills in battlegrounds." },
    { 288, 52, "kb", "Blows", "Killing blows on players, a pet's included. The ones in battlegrounds are known for everyone. In the open world only people with Guild Chronicle can be counted, from the day they started using it." },
    { 340, 58, "d", "Deaths", "Times killed by other players." },
    { 398, 44, "kd", "K/D", "Honorable kills for each death to a player. For all time you need 10 kills to be ranked." },
    { 442, 44, "bg", "BGs", "Battlegrounds played." },
    { 486, 44, "won", "Won", "Battlegrounds won." },
    { 530, 58, "win", "Win %", "The share of battlegrounds won. For all time you need 5 battlegrounds to be ranked." },
}

local function cards(p, titles, tips)
    local out, w = {}, 96
    for i, title in ipairs(titles) do
        local c = card(p, w, 58, title)
        c:SetPoint("TOPLEFT", p, "TOPLEFT", (i - 1) * (w + 6), 0)
        c.title:SetPoint("TOPLEFT", c, "TOPLEFT", 6, -6)
        c.title:SetWidth(w - 8)
        c.big = text(c, "GameFontHighlightLarge")
        c.big:SetPoint("TOPLEFT", c, "TOPLEFT", 6, -21)
        c.sub = text(c, "GameFontDisableSmall")
        c.sub:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 6, 5)
        c.sub:SetWidth(w - 8)
        c:EnableMouse(true)
        tooltip(c, function(self, tt)
            tt:AddLine(title)
            tt:AddLine(tips[i], 1, 1, 1, true)
            for _, l in ipairs(self.more or {}) do tt:AddLine(l, 0.75, 0.75, 0.75, true) end
        end)
        out[i] = c
    end
    return out
end

-- Headings that sort. state() returns the key now sorted by; pick(key) is told about a click.
local function sortHeaders(p, cols, y, state, pick)
    local heads = {}
    for _, c in ipairs(cols) do
        local key = c[3]
        local h = header(p, c[1], y, c[2], c[4], key and function() pick(key); UI.Refresh() end)
        if key then
            tooltip(h, function(_, tt)
                tt:AddLine(c[4])
                if c[5] then tt:AddLine(c[5], 1, 1, 1, true) end
                tt:AddLine("Click to sort.", 0.6, 0.6, 0.6)
            end)
            h.key, h.label = key, c[4]
            heads[#heads + 1] = h
        end
    end
    function heads.mark()
        for _, h in ipairs(heads) do h:SetText(h.key == state() and "|cffffd100" .. h.label .. "|r" or h.label) end
    end
    return heads
end

local function pvpNumbers(tt, c, indent)
    local function line(s) tt:AddLine(indent .. s, 0.75, 0.75, 0.75) end
    line(plural(c.hk, "honorable kill") .. (c.world and " (" .. c.world .. " in the world, " .. c.bgk .. " in battlegrounds)" or ""))
    if c.known then line(plural(c.kb, "killing blow")) end
    if c.d then line("killed by players " .. GC.Times(c.d) .. ", K/D " .. ratio(GC.Ratio(c))) end
    if (c.bg or 0) > 0 then line("won " .. c.won .. " of " .. plural(c.bg, "battleground") .. " (" .. pct(GC.WinRate(c)) .. ")") end
end

function UI.BuildPvp(p)
    UI.pvpDrop = dropdown(p.tools, 110, { { key = "all", label = "All time" }, { key = 0, label = "This week" }, { key = 1, label = "Last week" } },
        function() return UI.pvpBack end, function(k) UI.pvpBack = k end)
    UI.pvpDrop:SetPoint("RIGHT", p.tools, "RIGHT", -4, 0)
    UI.pvpPost = button(p.tools, "Post top 5", 84, function() GC.PostKills(UI.pvpBack) end)
    UI.pvpPost:SetPoint("RIGHT", UI.pvpDrop, "LEFT", -8, 0)
    p.tools.fit = { { UI.pvpDrop, 110, 100, 4 }, { UI.pvpPost, 84, 78, 8 } }
    tooltip(UI.pvpPost, function(_, tt) tt:AddLine("Post top 5"); tt:AddLine("Puts the five with the most honorable kills in guild chat, for the time you picked.", 1, 1, 1, true) end)

    UI.pvpCards = cards(p, { "Guild kills", "Guild K/D", "BG wins", "Your kills", "Your K/D", "Your BGs" }, {
        "Honorable kills of everyone in the guild together.", "The guild's honorable kills for each death to a player.",
        "The share of battlegrounds won, everyone's together. Guildmates in the same battleground each count.",
        "Your honorable kills, alts included, and your place in the guild.", "Your honorable kills for each time a player killed you.",
        "The share of battlegrounds you won." })

    local board = CreateFrame("Frame", nil, p)
    board:SetAllPoints()
    UI.pvpBoard = board
    UI.pvpHeads = sortHeaders(board, PVP_COLS, -64, function() return UI.pvpSort end, function(key)
        if UI.pvpSort == key then UI.pvpUp = not UI.pvpUp else UI.pvpSort, UI.pvpUp = key, key == "name" end
    end)
    UI.pvpList = T.List(board, 606, 11, function(box)
        local r = rowBase(box)
        for i, k in ipairs({ "place", "name", "hk", "world", "bgk", "kb", "d", "kd", "bg", "won", "win" }) do
            r[k] = cell(r, PVP_COLS[i][1] + 8, PVP_COLS[i][2] - 8)
        end
        r:SetScript("OnClick", function(self) if self.entry then UI.pvpWho = self.entry.id; UI.Refresh() end end)
        tooltip(r, function(self, tt)
            local e = self.entry
            if not e then return end
            tt:AddLine(e.name, GC.ClassColor(e.class))
            if #e.chars > 1 then pvpNumbers(tt, e, "") end
            for _, c in ipairs(e.chars) do
                if #e.chars > 1 or c.name ~= e.name then tt:AddLine(c.name, GC.ClassColor(c.class)) end
                pvpNumbers(tt, c, #e.chars > 1 and "   " or "")
            end
            if not e.known then tt:AddLine("Killing blows aren't known yet for this player.", 0.6, 0.6, 0.6, true) end
            tt:AddLine("Click for everything about them.", 0.6, 0.6, 0.6)
        end)
        return r
    end, function(r, e)
        r.entry = e
        r.place:SetText(MEDAL[e.place] and "|cff" .. MEDAL[e.place] .. e.place .. "|r" or e.place or "")
        r.name:SetText(e.name)
        r.name:SetTextColor(GC.ClassColor(e.class))
        r.hk:SetText(e.hk)
        r.world:SetText(e.world or "-")
        r.bgk:SetText(e.bgk or "-")
        r.kb:SetText(e.known and e.kb or "-")
        r.d:SetText(e.d or "-")
        r.kd:SetText(ratio(GC.Ratio(e)))
        r.bg:SetText(e.bg or "-")
        r.won:SetText(e.won or "-")
        r.win:SetText(pct(GC.WinRate(e)))
        setSelected(r, e.me)
    end)
    UI.pvpList.box:SetPoint("TOPLEFT", board, "TOPLEFT", 0, -84)
    UI.BuildPvpPlayer(p)
end

-- One player: every number for all three periods, their battlegrounds, and a chart of their weeks.
local PLAYER_ROWS = {
    { "Honorable kills", function(e) return e.hk end }, { "  in the world", function(e) return e.world end },
    { "  in BGs", function(e) return e.bgk end }, { "Killing blows", function(e) return e.known and e.kb or nil end },
    { "Deaths", function(e) return e.d end }, { "K/D", function(e) return e.d and ratio(GC.Ratio(e)) end },
    { "BGs played", function(e) return e.bg end }, { "BGs won", function(e) return e.won end },
    { "Win %", function(e) return e.bg and pct(GC.WinRate(e)) end },
    { "Duels won", function(e) return e.x and (e.x[2] or 0) end }, { "Duels lost", function(e) return e.x and (e.x[3] or 0) end },
}

function UI.BuildPvpPlayer(p)
    local d = CreateFrame("Frame", nil, p)
    d:SetAllPoints()
    d:Hide()
    UI.pvpPlayer = d
    d.back = button(d, "Back", 60, function() UI.pvpWho = nil; UI.Refresh() end)
    d.back:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -62)
    d.name = text(d, "GameFontNormalLarge")
    d.name:SetPoint("LEFT", d.back, "RIGHT", 10, 0)
    d.sub = text(d, "GameFontDisableSmall")
    d.sub:SetPoint("LEFT", d.name, "RIGHT", 10, -1)

    local c = card(d, 297, 236, "Totals")
    c:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -88)
    for i, per in ipairs(PERIODS) do
        local h = text(c, "GameFontDisableSmall", "RIGHT")
        h:SetPoint("TOPRIGHT", c, "TOPLEFT", 165 + (i - 1) * 63, -22)
        h:SetText(per[2])
    end
    d.rows = {}
    for i, def in ipairs(PLAYER_ROWS) do
        local r = CreateFrame("Frame", nil, c)
        r:SetSize(289, 17)
        r:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -38 - (i - 1) * 17)
        if i % 2 == 1 then local s = solid(r, "BACKGROUND", 1, 1, 1, 0.035); s:SetAllPoints() end
        cell(r, 4, 100):SetText(def[1])
        r.v = {}
        for j = 1, 3 do r.v[j] = cell(r, 100 + (j - 1) * 63, 61, "RIGHT") end
        d.rows[i] = r
    end

    local b = card(d, 303, 112, "Battlegrounds, all time")
    b:SetPoint("TOPLEFT", d, "TOPLEFT", 303, -88)
    local at = { 70, 115, 160, 205, 250 }
    for i, h in ipairs({ "Played", "Won", "Kills", "Blows", "Deaths" }) do
        local t = text(b, "GameFontDisableSmall", "RIGHT")
        t:SetPoint("TOPRIGHT", b, "TOPLEFT", at[i] + 47, -22)
        t:SetText(h)
    end
    d.bgs = {}
    for i, bg in ipairs(GC.BGS) do
        local r = CreateFrame("Frame", nil, b)
        r:SetSize(295, 17)
        r:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -36 - (i - 1) * 17)
        if i % 2 == 1 then local s = solid(r, "BACKGROUND", 1, 1, 1, 0.035); s:SetAllPoints() end
        cell(r, 4, 66):SetText(bg[1]:match("^%S+"))
        r.v = {}
        for j = 1, 5 do r.v[j] = cell(r, at[j] - 4, 47, "RIGHT") end
        d.bgs[i] = r
    end
    b:EnableMouse(true)
    tooltip(b, function(_, tt)
        tt:AddLine("Battlegrounds")
        local x, any = d.entry and d.entry.x, false
        for _, o in ipairs(GC.OBJECTIVES) do
            if x and x[o[1]] then any = true; tt:AddDoubleLine(o[2], x[o[1]], 1, 1, 1, 1, 1, 1) end
        end
        if not any then tt:AddLine("No flags, bases or towers yet.", 0.7, 0.7, 0.7) end
    end)

    d.chart = T.Columns(d, 303, 118, "Kills by week", 12)
    d.chart:SetPoint("TOPLEFT", d, "TOPLEFT", 303, -206)
    legend(d.chart, BLUE, "Kills", -104)
    legend(d.chart, ORANGE, "Deaths", -58)
end

function UI.RefreshPvpPlayer(g)
    local d = UI.pvpPlayer
    local e = {}
    for i, per in ipairs(PERIODS) do
        for _, x in ipairs((GC.KillBoard(g, per[1]))) do if x.id == UI.pvpWho then e[i] = x end end
    end
    local any = e[1] or e[2] or e[3]
    if not any then UI.pvpWho = nil return false end
    d.entry = e[1]
    d.name:SetText(any.name)
    d.name:SetTextColor(GC.ClassColor(any.class))
    d.sub:SetText((e[1] and e[1].place and "Number " .. e[1].place .. " of all time" or "") .. (#any.chars > 1 and "   " .. #any.chars .. " characters together" or ""))
    for i, r in ipairs(d.rows) do
        for j = 1, 3 do
            local v = e[j] and PLAYER_ROWS[i][2](e[j])
            r.v[j]:SetText(v or "-")
        end
    end
    local x = e[1] and e[1].x
    for i, r in ipairs(d.bgs) do for j = 1, 5 do r.v[j]:SetText(x and (x[GC.BGS[i][2] + j - 1] or 0) or "-") end end
    local bars = {}
    for i, w in ipairs(GC.KillHistory(g, UI.pvpWho)) do
        local label = w.back == 0 and "This week" or w.back == 1 and "Last week" or w.back .. " weeks ago"
        bars[i] = { up = w.hk, down = w.d, label = w.back == 0 and "Now" or i == 1 and w.back .. "w ago" or nil, tip = function(tt)
            tt:AddLine(label); tt:AddLine(plural(w.hk, "kill"), 1, 1, 1); tt:AddLine(plural(w.d, "death"), 1, 1, 1) end }
    end
    d.chart:SetBars(bars, "No weeks to show yet")
    return true
end

function UI.RefreshPvp(g)
    if UI.pvpDrop.GenerateMenu then UI.pvpDrop:GenerateMenu() end
    local list, hk, _, all = GC.KillBoard(g, UI.pvpBack)
    local me
    for _, e in ipairs(list) do if e.me then me = e end end
    local place, people = me and me.place, #list
    local function put(i, big, sub, ...) local c = UI.pvpCards[i]; c.big:SetText(big); c.sub:SetText(sub or ""); c.more = { ... } end
    put(1, hk, people > 0 and plural(people, "player") or "")
    put(2, ratio(GC.Ratio(all)), all.d and plural(all.d, "death") or "")
    put(3, pct(GC.WinRate(all)), all.bg and all.won .. " of " .. all.bg or "")
    put(4, me and me.hk or 0, place and "Number " .. place .. " of " .. people or "", me and me.known and plural(me.kb, "killing blow") or nil)
    put(5, me and ratio(GC.Ratio(me)) or "-", me and me.d and plural(me.d, "death") or "")
    put(6, me and pct(GC.WinRate(me)) or "-", me and me.bg and me.won .. " of " .. me.bg or "")
    UI.pvpPost:SetEnabled(#list > 0)

    if UI.pvpWho and g and UI.RefreshPvpPlayer(g) then
        UI.pvpBoard:Hide()
        UI.pvpPlayer:Show()
        UI.foot:SetText("Updated after they log out. The weeks build up from when the guild started using this.")
        return
    end
    UI.pvpPlayer:Hide()
    UI.pvpBoard:Show()
    UI.pvpHeads.mark()
    GC.SortBoard(list, UI.pvpSort, UI.pvpBack, UI.pvpUp)
    UI.pvpList.emptyText = UI.pvpBack == "all" and "Nobody's kills are known yet." or UI.pvpBack == 1 and "No kills from last week." or "No kills yet this week."
    UI.pvpList:SetData(list)
    UI.foot:SetText(g and (UI.pvpBack == "all" and "Everyone's lifetime numbers, from Blizzard's Armoury. Updated after they log out. Click a player for more."
        or "Guildmates without the addon are updated after they log out. Starts again at the weekly reset.") or "You are not in a guild.")
end

---------------------------------------------------------------- hunt
UI.huntView = "guild"
UI.huntSort, UI.huntUp = nil, false      -- nil: whoever killed the guild most, or me most in my own list
local function huntKey() return UI.huntSort or UI.huntView == "guild" and "gd" or UI.huntView == "near" and "seen" or "d" end
local HUNT_VIEWS = { { key = "guild", label = "Wanted list" }, { key = "mine", label = "My enemies" }, { key = "near", label = "Nearby now" },
                     { key = "log", label = "My fights" }, { key = "stats", label = "My charts" } }
local FOE_COLS = {
    { 0, 150, "name", "Enemy", "Wanted players are always on top, with a star." },
    { 150, 36, "lvl", "Lvl" }, { 186, 108, "guild", "Guild" },
    { 294, 68, "d", "Got you", "Times they killed you, on any of your characters. In the open world only." },
    { 362, 68, "k", "You got", "Your killing blows on them." },
    { 430, 78, "gd", "All of us", "Times they killed anyone in the guild, and how often the guild killed them. Only known for wanted players, from guildmates who use Guild Chronicle." },
    { 508, 80, "seen", "Last seen" },
}
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12|t "
local SHORT_CLASS = { HUNTER = "Hun", ROGUE = "Rog", PALADIN = "Pal", DRUID = "Dru", MAGE = "Mag", SHAMAN = "Sha", WARLOCK = "Lck", WARRIOR = "War", PRIEST = "Pri" }
local WON, LOST = "|cff66dd66", "|cffff7755"

function UI.FoeMenu(owner, r)
    if not MenuUtil or not r then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(r.f.name)
        root:CreateButton(r.want and "Take off the wanted list" or "Put on the wanted list", function() GC.Want(r.f.name, not r.want, r.f.class) end)
        if r.seen and r.seen.map and r.seen.x then root:CreateButton("Map pin where last seen", function() GC.PinFoe(r.seen) end) end
        root:CreateButton("Tell the guild", function() GC.PostFoe(r) end)
        if not r.want and r.f.k + r.f.d + r.gk + r.gd > 0 then root:CreateButton("Forget them", function() GC.ForgetFoe(r.f.name) end) end
    end)
end

local function foeTip(self, tt)
    local r = self.entry
    if not r then return end
    local f = r.f
    tt:AddLine(f.name, GC.ClassColor(f.class))
    local what = ((r.seen and r.seen.lvl or f.lvl) and "Level " .. ((r.seen and r.seen.lvl or f.lvl) > 0 and (r.seen and r.seen.lvl or f.lvl) or "??") .. " " or "") .. (f.class and GC.ClassName(f.class) or "")
    if what ~= "" then tt:AddLine(what, 1, 1, 1) end
    if f.guild then tt:AddLine("<" .. f.guild .. ">", 1, 1, 1) end
    if r.want then tt:AddLine("Wanted by " .. (r.want.by or "the guild") .. " since " .. GC.Stamp(r.want.t), 1, 0.82, 0) end
    if f.d > 0 then tt:AddLine("Killed you " .. GC.Times(f.d) .. ", last " .. GC.Stamp(f.ld), 1, 0.47, 0.33) end
    if f.k > 0 then tt:AddLine("You got them " .. GC.Times(f.k) .. ", last " .. GC.Stamp(f.lk), 0.4, 0.87, 0.4) end
    if r.owed then tt:AddLine("You still owe them one.", 1, 0.82, 0) end
    local g = GC.Guild()
    for id, o in pairs(f.g or {}) do
        local m = g and g.roster and g.roster[id]
        if m then tt:AddDoubleLine(m.name, WON .. o.k .. " won|r, " .. LOST .. o.d .. " lost|r", 0.8, 0.8, 0.8) end
    end
    if r.seen then
        tt:AddLine("Last seen " .. GC.Ago(r.seen.t) .. (r.seen.zone and " in " .. r.seen.zone .. GC.Coords(r.seen.x, r.seen.y) or "") .. (r.seen.by and ", by " .. r.seen.by or ""), 0.75, 0.75, 0.75, true)
    end
    tt:AddLine("Click for the wanted list, a map pin and more.", 0.6, 0.6, 0.6)
end

function UI.BuildHunt(p)
    UI.huntDrop = dropdown(p.tools, 130, HUNT_VIEWS, function() return UI.huntView end, function(k) UI.huntView = k; UI.huntSort, UI.huntUp = nil, false end)
    UI.huntDrop:SetPoint("RIGHT", p.tools, "RIGHT", -4, 0)
    UI.huntHelp = button(p.tools, "Call for help", 96, function() GC.CallForHelp() end)
    UI.huntHelp:SetPoint("RIGHT", UI.huntDrop, "LEFT", -8, 0)
    tooltip(UI.huntHelp, function(_, tt)
        tt:AddLine("Call for help")
        tt:AddLine("Tells guild chat which enemy players are around you and where you are.", 1, 1, 1, true)
    end)

    UI.huntPost = button(p.tools, "Post wanted", 96, function() GC.PostWanted() end)
    UI.huntPost:SetPoint("RIGHT", UI.huntDrop, "LEFT", -8, 0)
    p.tools.fit = { { UI.huntDrop, 130, 104, 4 }, { UI.huntHelp, 96, 88, 8 }, { UI.huntPost, 96, 88, 0 } }
    tooltip(UI.huntPost, function(_, tt)
        tt:AddLine("Post the wanted list")
        tt:AddLine("Puts it in guild chat, with how to help. Members without the addon can type !seen or !wanted and a name there, and it's picked up for everyone who has it.", 1, 1, 1, true)
    end)

    UI.guildCards = cards(p, { "We got", "Got us", "Won per loss", "Wanted", "Counted", "Nearby now" }, {
        "The guild's killing blows on the players on the wanted list.", "Times the players on the wanted list killed someone in the guild.",
        "The guild's killing blows on them for each time they killed one of us.", "Players on the guild's wanted list. They come off when nobody has seen or fought them for two weeks.",
        "Members whose fights are in these numbers: the ones who use Guild Chronicle. The game doesn't tell anyone else who killed whom. Everyone's kills and deaths are on the PvP page.",
        "Enemy players your game has shown you in the last five minutes." })
    UI.huntCards = cards(p, { "You got", "Got you", "Won per loss", "Best streak", "Still owed", "Nearby now" }, {
        "Your killing blows on players in the open world. If you have a pet, its kills count too.", "Times a player killed you in the open world.",
        "Your killing blows for each time a player killed you, in the open world.", "The most killing blows in a row without a player killing you.",
        "Players who killed you more often than you killed them, and did so last.", "Enemy players your game has shown you in the last five minutes." })

    local foes = CreateFrame("Frame", nil, p)
    foes:SetAllPoints()
    UI.huntFoesPage = foes
    UI.huntHeads = sortHeaders(foes, FOE_COLS, -64, huntKey, function(key)
        if huntKey() == key then UI.huntSort = key; UI.huntUp = not UI.huntUp else UI.huntSort, UI.huntUp = key, key == "name" or key == "guild" end
    end)
    UI.huntFoes = T.List(foes, 606, 11, function(box)
        local r = rowBase(box)
        for _, c in ipairs(FOE_COLS) do r[c[3]] = cell(r, c[1] + 8, c[2] - 10) end
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self) UI.FoeMenu(self, self.entry) end)
        tooltip(r, foeTip)
        return r
    end, function(r, x)
        r.entry = x
        local f, lvl = x.f, x.seen and x.seen.lvl or x.f.lvl
        r.name:SetText((x.want and STAR or "") .. f.name)
        r.name:SetTextColor(GC.ClassColor(f.class))
        r.lvl:SetText(lvl and (lvl > 0 and lvl or "??") or "-")
        r.guild:SetText(f.guild or "-")
        r.d:SetText(x.d > 0 and LOST .. x.d .. "|r" or "-")
        r.k:SetText((x.k > 0 and WON .. x.k .. "|r" or x.owed and "" or "-") .. (x.owed and " |cffffd100owed|r" or ""))
        r.gd:SetText(x.gd + x.gk > 0 and LOST .. x.gd .. "|r / " .. WON .. x.gk .. "|r" or "-")
        r.seen:SetText(x.seen and GC.Ago(x.seen.t) or "-")
    end)
    UI.huntFoes.box:SetPoint("TOPLEFT", foes, "TOPLEFT", 0, -84)

    local log = CreateFrame("Frame", nil, p)
    log:SetAllPoints()
    UI.huntLogPage = log
    header(log, 0, -64, 100, "When")
    header(log, 100, -64, 90, "What")
    header(log, 190, -64, 150, "Who")
    header(log, 340, -64, 40, "Lvl")
    header(log, 380, -64, 208, "Where")
    UI.huntLog = T.List(log, 606, 11, function(box)
        local r = rowBase(box)
        r.when, r.what, r.who = cell(r, 8, 90), cell(r, 108, 80), cell(r, 198, 140)
        r.lvl, r.zone = cell(r, 348, 32), cell(r, 388, 196)
        tooltip(r, function(self, tt)
            local e = self.entry and self.entry.e
            if not e then return end
            tt:AddLine(e.name or "Unknown", GC.ClassColor(e.class))
            if e.guild then tt:AddLine("<" .. e.guild .. ">", 1, 1, 1) end
            if e.zone then tt:AddLine(e.zone .. GC.Coords(e.x, e.y), 1, 1, 1) end
            tt:AddLine(GC.Stamp(e.t), 0.7, 0.7, 0.7)
            if e.spell then tt:AddLine("With " .. e.spell, 0.7, 0.7, 0.7) end
            if e.pet then tt:AddLine("Your pet's killing blow", 0.7, 0.7, 0.7) end
        end)
        return r
    end, function(r, x)
        local e = x.e
        r.entry = x
        r.when:SetText(GC.Ago(e.t))
        r.what:SetText(x.won and WON .. (e.pet and "Your pet got" or "You got") .. "|r" or LOST .. "Killed by|r")
        r.who:SetText(e.name or "Unknown")
        r.who:SetTextColor(GC.ClassColor(e.class))
        r.lvl:SetText(e.lvl or "-")
        r.zone:SetText(e.zone or "-")
    end, "Fights with players in the open world show up here.")
    UI.huntLog.box:SetPoint("TOPLEFT", log, "TOPLEFT", 0, -84)

    local st = CreateFrame("Frame", nil, p)
    st:SetAllPoints()
    UI.huntStatsPage = st
    local function chart(title, n, x, y)
        local c = T.Columns(st, 300, 127, title, n)
        c:SetPoint("TOPLEFT", st, "TOPLEFT", x, y)
        legend(c, BLUE, "You got", -126)
        legend(c, ORANGE, "Got you", -62)
        return c
    end
    UI.huntDays = chart("Last 14 days", 14, 0, -64)
    UI.huntHours = chart("By time of day", 24, 306, -64)
    UI.huntClasses = chart("By class", 10, 0, -197)
    local z = card(st, 300, 127, "Where")
    z:SetPoint("TOPLEFT", st, "TOPLEFT", 306, -197)
    z.rows = {}
    for i = 1, 7 do
        local r = CreateFrame("Frame", nil, z)
        r:SetSize(292, 14)
        r:SetPoint("TOPLEFT", z, "TOPLEFT", 4, -24 - (i - 1) * 14)
        r.name = cell(r, 4, 120)
        r.k = solid(r, "ARTWORK", BLUE[1], BLUE[2], BLUE[3])
        r.k:SetPoint("LEFT", r, "LEFT", 128, 0)
        r.d = solid(r, "ARTWORK", ORANGE[1], ORANGE[2], ORANGE[3])
        r.n = text(r)
        z.rows[i] = r
    end
    UI.huntZones = z
end

function UI.RefreshHunt(g)
    if UI.huntDrop.GenerateMenu then UI.huntDrop:GenerateMenu() end
    local s, view = GC.HuntStats(g), UI.huntView
    local function put(i, big, sub, more) local c = UI.huntCards[i]; c.big:SetText(big); c.sub:SetText(sub or ""); c.more = { more } end
    put(1, s.k, s.pet > 0 and s.pet .. " by pet" or "", s.victim and "Most often: " .. s.victim.name .. ", " .. GC.Times(s.victim.k))
    put(2, s.d, "", s.nemesis and "Most often: " .. s.nemesis.name .. ", " .. GC.Times(s.nemesis.d))
    put(3, s.k + s.d > 0 and ratio(s.k / math.max(1, s.d)) or "-")
    put(4, s.best, "now " .. s.streak)
    put(5, s.owed)
    put(6, s.near)
    local gs = GC.GuildHunt(g)
    for i, v in ipairs({ gs.k, gs.d, gs.k + gs.d > 0 and ratio(gs.k / math.max(1, gs.d)) or "-", gs.wanted, gs.members, s.near }) do UI.guildCards[i].big:SetText(v) end
    UI.guildCards[2].more = { gs.worst and "Most often: " .. gs.worst.name .. ", " .. GC.Times(gs.most) }
    for i = 1, 6 do UI.guildCards[i]:SetShown(view == "guild"); UI.huntCards[i]:SetShown(view ~= "guild") end
    UI.huntHelp:SetEnabled(s.near > 0)
    UI.huntHelp:SetShown(view ~= "guild")
    UI.huntPost:SetShown(view == "guild")
    UI.huntPost:SetEnabled(gs.wanted > 0)
    local list = view == "mine" or view == "guild" or view == "near"
    UI.huntFoesPage:SetShown(list)
    UI.huntLogPage:SetShown(view == "log")
    UI.huntStatsPage:SetShown(view == "stats")
    local foot = "Open world only: names are hidden from addons in battlegrounds."
    if list then
        UI.huntHeads.mark()
        UI.huntFoes.emptyText = view == "near" and "No enemy players seen around you in the last few minutes."
            or view == "guild" and "Nobody is wanted. Target someone and type /gch want, or type !wanted and their name in guild chat." or "Nobody has killed you, and you've killed nobody. Yet."
        UI.huntFoes:SetData(GC.SortFoes(GC.Foes(g, view), huntKey(), UI.huntUp))
        foot = view == "near" and foot or (view == "mine" and "Only you see this. Owed: they killed you last and are ahead." or "")
        if view == "guild" then foot = "Anyone can type !wanted or !seen and a name in guild chat, with or without the addon." end
    elseif view == "log" then UI.huntLog:SetData(GC.HuntLog(g))
    else
        local function bar(x, label, title)
            return { up = x.k, down = x.d, label = label, tip = function(tt)
                tt:AddLine(title); tt:AddLine("You got " .. x.k, 1, 1, 1); tt:AddLine("Got you " .. x.d, 1, 1, 1) end }
        end
        local days, hours, classes = {}, {}, {}
        for i, x in ipairs(s.days) do days[i] = bar(x, i == 14 and "Today" or i == 1 and date("%d %b", x.t) or nil, date("%A %d %b", x.t)) end
        for h = 0, 23 do hours[h + 1] = bar(s.hours[h], h % 6 == 0 and h > 0 and string.format("%02d:00", h) or nil, string.format("%02d:00 to %02d:00", h, (h + 1) % 24)) end
        for i, x in ipairs(s.classes) do if i <= 10 then classes[i] = bar(x, SHORT_CLASS[x.key] or GC.ClassName(x.key):sub(1, 4), GC.ClassName(x.key)) end end
        UI.huntDays:SetBars(days, "No fights in the last 14 days")
        UI.huntHours:SetBars(hours, "No fights yet")
        UI.huntClasses:SetBars(classes, "No fights yet")
        local top = s.zones[1] and s.zones[1].k + s.zones[1].d or 1
        for i, r in ipairs(UI.huntZones.rows) do
            local x = s.zones[i]
            if x then
                r.name:SetText(x.key)
                local kw, dw = 118 * x.k / top, 118 * x.d / top
                r.k:SetSize(math.max(1, kw), 8)
                r.k:SetShown(x.k > 0)
                r.d:ClearAllPoints()
                r.d:SetPoint("LEFT", r, "LEFT", 128 + (x.k > 0 and math.max(1, kw) + 1 or 0), 0)
                r.d:SetSize(math.max(1, dw), 8)
                r.d:SetShown(x.d > 0)
                r.n:ClearAllPoints()
                r.n:SetPoint("LEFT", r, "LEFT", 134 + kw + dw, 0)
                r.n:SetText(x.k .. " / " .. x.d)
                r:Show()
            else r:Hide() end
        end
    end
    UI.foot:SetText(g and foot or "You are not in a guild.")
end

---------------------------------------------------------------- /gch
function UI.Open(tab)
    if not GC.GuildName() then GC.Print("You are not in a guild.") return end
    if tab ~= "members" and UI.AllOff() then GC.Print("All of the pages are switched off in the settings (/gch settings).") return end
    local ok, why = (tab == "members" and roster or page):OpenWindow(tab)
    if not ok then GC.Print(why) end
end

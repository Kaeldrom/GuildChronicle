-- Guild Chronicle window: docks beside the Guild & Communities window.
local GC = GuildChronicle
local UI = {}
GC.UI = UI

local W, H = 470, 500
local ROW_H = 18

UI.tab = "activity"
UI.filter = "all"
UI.search = ""
UI.memberSort = "seen"
UI.inactiveOnly = false
UI.lootView = "drops"

---------------------------------------------------------------- small builders
local function text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    if fs.SetJustifyH then fs:SetJustifyH(justify or "LEFT") end
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
end

local function button(parent, label, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 20)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

local function editbox(parent, w, numeric)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(w, 20)
    e:SetAutoFocus(false)
    if numeric and e.SetNumeric then e:SetNumeric(false) end
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return e
end

local function tooltip(owner, fn)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        fn(self, GameTooltip)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A plain scrolling list: fixed rows, mouse wheel and a thin scrollbar.
function UI.List(parent, rows, build, fill)
    local L = { rows = {}, data = {}, offset = 0, count = rows }
    local box = CreateFrame("Frame", nil, parent)
    L.box = box
    for i = 1, rows do
        local r = build(box, i)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * ROW_H)
        r:SetPoint("RIGHT", box, "RIGHT", -12, 0)
        L.rows[i] = r
    end
    local bar = CreateFrame("Slider", nil, box)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(8)
    bar:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    if track then track:SetAllPoints(); track:SetColorTexture(0, 0, 0, 0.35) end
    bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = bar:GetThumbTexture()
    if thumb then thumb:SetSize(8, 28); thumb:SetVertexColor(0.8, 0.65, 0.2, 0.8) end
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
    L.bar = bar
    bar:SetScript("OnValueChanged", function(_, v)
        v = math.floor((v or 0) + 0.5)
        if v ~= L.offset then L.offset = v; L:Refresh() end
    end)
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, d) L:Scroll(-(d or 0) * 3) end)

    function L:Max() return math.max(0, #self.data - self.count) end
    function L:Scroll(n)
        self.offset = math.max(0, math.min(self:Max(), self.offset + n))
        self.bar:SetValue(self.offset)
        self:Refresh()
    end
    function L:SetData(d)
        self.data = d or {}
        self.offset = math.max(0, math.min(self.offset, self:Max()))
        self.bar:SetMinMaxValues(0, self:Max())
        self.bar:SetValue(self.offset)
        if self:Max() > 0 then self.bar:Show() else self.bar:Hide() end
        self:Refresh()
    end
    function L:Refresh()
        for i, r in ipairs(self.rows) do
            local item = self.data[self.offset + i]
            if item then fill(r, item, self.offset + i); r:Show() else r:Hide() end
        end
    end
    return L
end

local function rowBase(parent)
    local r = CreateFrame("Button", nil, parent)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    if hl then hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.08) end
    local sel = r:CreateTexture(nil, "BACKGROUND")
    if sel then sel:SetAllPoints(); sel:SetColorTexture(1, 0.82, 0, 0.18); sel:Hide() end
    r.sel = sel
    return r
end

local function setSelected(r, on)
    if r.sel then if on then r.sel:Show() else r.sel:Hide() end end
end

---------------------------------------------------------------- frame
function UI.Build()
    if UI.frame then return UI.frame end
    local f = CreateFrame("Frame", "GuildChronicleFrame", UIParent, "BasicFrameTemplateWithInset")
    UI.frame = f
    f:SetSize(W, H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not UI.docked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetScript("OnShow", function() GC.RequestRoster(); GC.RequestEventLog(); UI.Refresh() end)
    f:Hide()
    if UISpecialFrames then tinsert(UISpecialFrames, "GuildChronicleFrame") end

    local title = type(f.TitleText) == "table" and f.TitleText
    if not title then
        title = text(f, "GameFontHighlight", "CENTER")
        title:SetPoint("TOP", f, "TOP", 0, -5)
    end
    title:SetText("Guild Chronicle")
    UI.title = title

    UI.tabs = {}
    local function tabButton(key, label, x)
        local b = button(f, label, 110, function() UI.ShowTab(key) end)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -28)
        UI.tabs[key] = b
        return b
    end
    tabButton("activity", "Activity", 10)
    tabButton("members", "Members", 124)
    tabButton("loot", "Raid Points", 238)

    UI.pages = {}
    for _, key in ipairs({ "activity", "members", "loot" }) do
        local p = CreateFrame("Frame", nil, f)
        p:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -54)
        p:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
        p:Hide()
        UI.pages[key] = p
    end
    UI.BuildActivity(UI.pages.activity)
    UI.BuildMembers(UI.pages.members)
    UI.BuildLoot(UI.pages.loot)
    UI.ShowTab(UI.tab)
    return f
end

function UI.ShowTab(key)
    UI.tab = key
    for k, p in pairs(UI.pages) do
        if k == key then p:Show() else p:Hide() end
        local b = UI.tabs[k]
        if b then if k == key then b:LockHighlight() else b:UnlockHighlight() end end
    end
    UI.Refresh()
end

---------------------------------------------------------------- activity tab
local FILTERS = { { "all", "All" }, { "members", "Members" }, { "ranks", "Ranks" },
                  { "levels", "Levels" }, { "notes", "Notes" } }

function UI.BuildActivity(p)
    UI.filterButtons = {}
    local x = 0
    for _, fl in ipairs(FILTERS) do
        local key = fl[1]
        local b = button(p, fl[2], 64, function() UI.filter = key; UI.Refresh() end)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", x, 0)
        UI.filterButtons[key] = b
        x = x + 66
    end
    local s = editbox(p, 100)
    s:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, 0)
    s:SetScript("OnTextChanged", function(self) UI.search = (self:GetText() or ""):lower(); UI.Refresh() end)
    UI.searchBox = s
    local hint = text(p, "GameFontDisableSmall")
    hint:SetPoint("RIGHT", s, "LEFT", -6, 0)
    hint:SetText("Name:")

    UI.activityList = UI.List(p, 20, function(box)
        local r = rowBase(box)
        r.when = text(r, "GameFontDisableSmall")
        r.when:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.when:SetWidth(62)
        r.what = text(r)
        r.what:SetPoint("LEFT", r, "LEFT", 68, 0)
        r.what:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        tooltip(r, function(self, tt)
            local e = self.entry
            if not e then return end
            tt:AddLine(GC.Stamp(e.t))
            tt:AddLine(GC.Describe(e), 1, 1, 1, true)
            if e.from and (e.k == "note" or e.k == "onote") then tt:AddLine("Was: \"" .. e.from .. "\"", 0.7, 0.7, 0.7, true) end
            local src = { chat = "seen live", log = "from the guild event log", roster = "spotted in the roster" }
            tt:AddLine(src[e.src] or e.src or "", 0.5, 0.5, 0.5)
        end)
        return r
    end, function(r, e)
        r.entry = e
        r.when:SetText(GC.Ago(e.t))
        local meta = GC.KINDS[e.k] or {}
        r.what:SetText("|cff" .. (meta.color or "ffffff") .. GC.Describe(e) .. "|r")
    end)
    UI.activityList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -26)
    UI.activityList.box:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 18)

    UI.activityFoot = text(p, "GameFontDisableSmall")
    UI.activityFoot:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 2, 2)
end

function UI.ActivityData(g)
    local out = {}
    if not g then return out end
    for _, e in ipairs(g.log) do
        local meta = GC.KINDS[e.k]
        if meta and (UI.filter == "all" or meta.cat == UI.filter) then
            if UI.search == "" or (GC.Describe(e):lower():find(UI.search, 1, true)) then
                out[#out + 1] = e
            end
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

function UI.RefreshActivity(g)
    for key, b in pairs(UI.filterButtons) do
        if key == UI.filter then b:LockHighlight() else b:UnlockHighlight() end
    end
    local data = UI.ActivityData(g)
    UI.activityList:SetData(data)
    if g then
        UI.activityFoot:SetText(#data .. " events  -  tracking since " .. date("%d %b %Y", g.since or GC.Now()))
    else
        UI.activityFoot:SetText("You are not in a guild.")
    end
end

---------------------------------------------------------------- members tab
local SORTS = { { "name", "Name" }, { "rank", "Rank" }, { "level", "Level" }, { "seen", "Last seen" } }

function UI.BuildMembers(p)
    UI.memberSummary = text(p, "GameFontNormalSmall")
    UI.memberSummary:SetPoint("TOPLEFT", p, "TOPLEFT", 2, -2)
    UI.memberSummary:SetPoint("RIGHT", p, "RIGHT", -2, 0)

    UI.sortButtons = {}
    local x = 0
    for _, s in ipairs(SORTS) do
        local key = s[1]
        local b = button(p, s[2], 74, function() UI.memberSort = key; UI.Refresh() end)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", x, -18)
        UI.sortButtons[key] = b
        x = x + 76
    end
    local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb:SetPoint("TOPLEFT", p, "TOPLEFT", x + 4, -17)
    cb:SetScript("OnClick", function(self) UI.inactiveOnly = self:GetChecked() and true or false; UI.Refresh() end)
    local cbl = text(p, "GameFontHighlightSmall")
    cbl:SetPoint("LEFT", cb, "RIGHT", 0, 0)
    cbl:SetText("Away 14+ days")
    UI.inactiveCheck = cb

    UI.memberList = UI.List(p, 19, function(box)
        local r = rowBase(box)
        r.name = text(r); r.name:SetPoint("LEFT", r, "LEFT", 2, 0); r.name:SetWidth(140)
        r.lvl = text(r, nil, "RIGHT"); r.lvl:SetPoint("LEFT", r, "LEFT", 144, 0); r.lvl:SetWidth(24)
        r.rank = text(r); r.rank:SetPoint("LEFT", r, "LEFT", 176, 0); r.rank:SetWidth(120)
        r.seen = text(r, nil, "RIGHT"); r.seen:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.seen:SetWidth(120)
        tooltip(r, function(self, tt)
            local m = self.member
            if not m then return end
            tt:AddLine(m.name, GC.ClassColor(m.class))
            tt:AddLine("Level " .. tostring(m.lvl or "?") .. "  " .. tostring(m.rank or ""), 1, 1, 1)
            if m.online then tt:AddLine("Online now" .. (m.zone and (" - " .. m.zone) or ""), 0.3, 1, 0.3)
            elseif m.seen then tt:AddLine("Last seen " .. GC.Ago(m.seen), 0.8, 0.8, 0.8) end
            local joined = m.joined or m.first
            tt:AddLine(joined and ("Joined " .. GC.Stamp(joined)) or "Joined before tracking started", 0.7, 0.7, 0.7)
            if m.note and m.note ~= "" then tt:AddLine("Note: " .. m.note, 1, 0.82, 0, true) end
            if m.onote and m.onote ~= "" then tt:AddLine("Officer: " .. m.onote, 0.73, 0.67, 1, true) end
        end)
        return r
    end, function(r, m)
        r.member = m
        r.name:SetText(m.name)
        r.name:SetTextColor(GC.ClassColor(m.class))
        r.lvl:SetText(tostring(m.lvl or ""))
        r.rank:SetText(m.rank or "")
        if m.online then
            r.seen:SetText("|cff55ee55online|r")
        elseif m.seen then
            local days = (GC.Now() - m.seen) / 86400
            local col = days >= 30 and "ff5555" or days >= 14 and "ffaa33" or "cccccc"
            r.seen:SetText("|cff" .. col .. GC.Ago(m.seen) .. "|r")
        else
            r.seen:SetText("|cff888888?|r")
        end
    end)
    UI.memberList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -44)
    UI.memberList.box:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 4)
end

function UI.MemberData(g)
    local out = {}
    if not g or not g.roster then return out end
    local t = GC.Now()
    for _, m in pairs(g.roster) do
        local away = (not m.online) and m.seen and (t - m.seen) >= 14 * 86400
        if not UI.inactiveOnly or away then
            m.joined = GC.JoinedAt(g, m.name)
            out[#out + 1] = m
        end
    end
    local s = UI.memberSort
    table.sort(out, function(a, b)
        if s == "rank" and (a.ri or 99) ~= (b.ri or 99) then return (a.ri or 99) < (b.ri or 99) end
        if s == "level" and (a.lvl or 0) ~= (b.lvl or 0) then return (a.lvl or 0) > (b.lvl or 0) end
        if s == "seen" then
            local as = a.online and math.huge or (a.seen or 0)
            local bs = b.online and math.huge or (b.seen or 0)
            if as ~= bs then return as > bs end
        end
        return (a.name or "") < (b.name or "")
    end)
    return out
end

function UI.RefreshMembers(g)
    for key, b in pairs(UI.sortButtons) do
        if key == UI.memberSort then b:LockHighlight() else b:UnlockHighlight() end
    end
    local data = UI.MemberData(g)
    UI.memberList:SetData(data)
    if not g or not g.roster then
        UI.memberSummary:SetText(g and "Waiting for the guild roster..." or "You are not in a guild.")
        return
    end
    local total, online, maxed, away30 = 0, 0, 0, 0
    local max, t = GC.MaxLevel(), GC.Now()
    for _, m in pairs(g.roster) do
        total = total + 1
        if m.online then online = online + 1 end
        if (m.lvl or 0) >= max then maxed = maxed + 1 end
        if not m.online and m.seen and t - m.seen >= 30 * 86400 then away30 = away30 + 1 end
    end
    UI.memberSummary:SetText(string.format("%d members  -  %d online  -  %d at level %d  -  %d away 30+ days",
        total, online, maxed, max, away30))
end

---------------------------------------------------------------- loot tab
function UI.BuildLoot(p)
    local amtLabel = text(p, "GameFontNormalSmall")
    amtLabel:SetPoint("TOPLEFT", p, "TOPLEFT", 2, -4)
    amtLabel:SetText("Amount")
    local amt = editbox(p, 50, true)
    amt:SetPoint("LEFT", amtLabel, "RIGHT", 8, 0)
    amt:SetText("10")
    UI.amountBox = amt
    local rsLabel = text(p, "GameFontNormalSmall")
    rsLabel:SetPoint("LEFT", amt, "RIGHT", 10, 0)
    rsLabel:SetText("Reason")
    local rs = editbox(p, 200)
    rs:SetPoint("LEFT", rsLabel, "RIGHT", 8, 0)
    UI.reasonBox = rs

    local function amount()
        local v = tonumber(UI.amountBox:GetText())
        if not v then GC.Print("Type a number in Amount first.") end
        return v
    end
    local function reason() return UI.reasonBox:GetText() or "" end
    local function picked()
        if UI.pickedName then return UI.pickedName end
        local t = UnitName and UnitName("target")
        if t and UnitIsPlayer and UnitIsPlayer("target") then return t end
        GC.Print("Click a name in the list (or target a player) first.")
    end

    local row1 = {
        { "Award group", 104, function()
            local v = amount(); if not v then return end
            local names = GC.GroupNames()
            if #names <= 1 and not (IsInGroup and IsInGroup()) then GC.Print("You are not in a raid or group.") return end
            GC.Award(names, v, reason())
            GC.Print(string.format("Gave %s %s to %d players.", GC.Num(v), GC.S().label, #names))
        end },
        { "+ Selected", 84, function()
            local v, n = amount(), picked(); if not v or not n then return end
            GC.Award({ n }, math.abs(v), reason())
        end },
        { "- Selected", 84, function()
            local v, n = amount(), picked(); if not v or not n then return end
            GC.Award({ n }, -math.abs(v), reason())
        end },
        { "Charge drop", 92, function()
            local v = amount(); if not v then return end
            if not UI.pickedDrop then GC.Print("Click a drop in the Drops list first.") return end
            local d = GC.FindDrop(UI.pickedDrop)
            if d and d.cost then GC.Print("That drop is already charged. Use Undo to change it.") return end
            GC.Charge(UI.pickedDrop, math.abs(v))
        end },
    }
    local row2 = {
        { "Decay %", 84, function()
            local v = amount(); if not v then return end
            if v <= 0 or v > 100 then GC.Print("Decay needs a percent between 1 and 100.") return end
            GC.Decay(v)
        end },
        { "Undo last", 84, function()
            local h = GC.Undo()
            GC.Print(h and ("Undid: " .. GC.DescribeHist(h)) or "Nothing to undo.")
        end },
        { "Announce", 84, function() GC.Announce() end },
        { "Export", 70, function() UI.ShowExport() end },
    }
    local function rowOf(list, y)
        local x = 0
        for _, b in ipairs(list) do
            local btn = button(p, b[1], b[2], b[3])
            btn:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
            x = x + b[2] + 2
        end
    end
    rowOf(row1, -26)
    rowOf(row2, -48)

    -- standings
    UI.standHead = text(p, "GameFontNormalSmall")
    UI.standHead:SetPoint("TOPLEFT", p, "TOPLEFT", 2, -74)
    UI.standList = UI.List(p, 17, function(box)
        local r = rowBase(box)
        r.name = text(r); r.name:SetPoint("LEFT", r, "LEFT", 2, 0); r.name:SetWidth(110)
        r.pts = text(r, nil, "RIGHT"); r.pts:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.pts:SetWidth(50)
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
                local key = GC.Key(s.name)
                for _, m in pairs(g.roster) do if GC.Key(m.name) == key then cls = m.class break end end
            end
        end
        r.name:SetTextColor(GC.ClassColor(cls))
        r.pts:SetText(GC.Num(s.pts))
        setSelected(r, UI.pickedName == s.name)
    end)
    UI.standList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -90)
    UI.standList.box:SetPoint("BOTTOMRIGHT", p, "BOTTOMLEFT", 180, 4)

    -- drops / history
    UI.dropsBtn = button(p, "Drops", 70, function() UI.lootView = "drops"; UI.Refresh() end)
    UI.dropsBtn:SetPoint("TOPLEFT", p, "TOPLEFT", 190, -70)
    UI.histBtn = button(p, "History", 70, function() UI.lootView = "hist"; UI.Refresh() end)
    UI.histBtn:SetPoint("LEFT", UI.dropsBtn, "RIGHT", 2, 0)
    UI.lootList = UI.List(p, 17, function(box)
        local r = rowBase(box)
        r.main = text(r); r.main:SetPoint("LEFT", r, "LEFT", 2, 0); r.main:SetPoint("RIGHT", r, "RIGHT", -60, 0)
        r.side = text(r, nil, "RIGHT"); r.side:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.side:SetWidth(58)
        r:SetScript("OnClick", function(self)
            if self.drop then
                UI.pickedDrop = (UI.pickedDrop ~= self.drop.id) and self.drop.id or nil
                UI.Refresh()
            end
        end)
        tooltip(r, function(self, tt)
            if self.drop then
                if self.drop.link and tt.SetHyperlink then pcall(tt.SetHyperlink, tt, self.drop.link) end
                tt:AddLine("Looted by " .. self.drop.who .. " " .. GC.Ago(self.drop.t)
                    .. (self.drop.zone and (" in " .. self.drop.zone) or ""), 0.8, 0.8, 0.8)
                tt:AddLine(self.drop.cost and ("Charged " .. GC.Num(self.drop.cost) .. " " .. GC.S().label)
                    or "Click, then Charge drop to charge the Amount.", 1, 0.82, 0, true)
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
            r.side:SetText(item.cost and ("|cffffd100-" .. GC.Num(item.cost) .. "|r") or "|cff888888uncharged|r")
            setSelected(r, UI.pickedDrop == item.id)
        else
            r.hist = item
            r.main:SetText(GC.DescribeHist(item))
            r.side:SetText("|cff888888" .. GC.Ago(item.t) .. "|r")
            setSelected(r, false)
        end
    end)
    UI.lootList.box:SetPoint("TOPLEFT", p, "TOPLEFT", 188, -90)
    UI.lootList.box:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 4)
end

function UI.RefreshLoot(g)
    local label = GC.S().label
    UI.tabs.loot:SetText("Raid " .. label)
    local pick = UI.pickedName and (" - |cffffffff" .. UI.pickedName .. "|r") or ""
    UI.standHead:SetText(label .. " standings" .. pick)
    UI.standList:SetData(GC.Standings())
    if UI.lootView == "drops" then UI.dropsBtn:LockHighlight(); UI.histBtn:UnlockHighlight()
    else UI.histBtn:LockHighlight(); UI.dropsBtn:UnlockHighlight() end
    local L = g and g.loot
    local items = {}
    if L then
        local src = UI.lootView == "drops" and L.drops or L.hist
        for i = #src, 1, -1 do items[#items + 1] = src[i] end
    end
    UI.lootList:SetData(items)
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

---------------------------------------------------------------- refresh / docking
function UI.Refresh()
    if not UI.frame or not UI.frame:IsShown() then return end
    local g, name = GC.Guild()
    UI.title:SetText(name and ("Guild Chronicle - " .. name) or "Guild Chronicle")
    if UI.tab == "activity" then UI.RefreshActivity(g)
    elseif UI.tab == "members" then UI.RefreshMembers(g)
    else UI.RefreshLoot(g) end
end

function UI.Host()
    local h = CommunitiesFrame or GuildFrame
    if h and h.IsShown and h:IsShown() then return h end
    if FriendsFrame and FriendsFrame:IsShown() and GuildFrame and GuildFrame:IsShown() then return FriendsFrame end
end

function UI.Place()
    local f = UI.frame
    local host = UI.Host()
    f:ClearAllPoints()
    if host then
        UI.docked = true
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 38, 0)
    else
        UI.docked = false
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

function UI.Open(tab)
    UI.Build()
    if tab then UI.tab = tab end
    UI.Place()
    UI.frame:Show()
    UI.ShowTab(UI.tab)
end

function UI.Toggle()
    UI.Build()
    if UI.frame:IsShown() then UI.frame:Hide() else UI.Open() end
end

UI.attached = {}
function UI.AttachTo(host)
    if not host or UI.attached[host] then return end
    UI.attached[host] = true
    local b = CreateFrame("Button", nil, host)
    b:SetSize(34, 34)
    local tabsAnchor
    for _, k in ipairs({ "GuildInfoTab", "GuildBenefitsTab", "RosterTab", "ChatTab" }) do
        if type(rawget(host, k)) == "table" then tabsAnchor = host[k] break end
    end
    if tabsAnchor and host == CommunitiesFrame then
        b:SetPoint("TOP", tabsAnchor, "BOTTOM", 0, -18)
    else
        b:SetPoint("TOPLEFT", host, "TOPRIGHT", 2, -190)
    end
    local bg = b:CreateTexture(nil, "BACKGROUND")
    if bg then bg:SetPoint("TOPLEFT", b, "TOPLEFT", -3, 11); bg:SetSize(64, 64)
        bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab") end
    local icon = b:CreateTexture(nil, "ARTWORK")
    if icon then icon:SetAllPoints(); icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09") end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    if hl then hl:SetAllPoints(); hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square"); hl:SetBlendMode("ADD") end
    b:SetScript("OnClick", function()
        UI.Build()
        if UI.frame:IsShown() then UI.frame:Hide() else UI.Open() end
    end)
    tooltip(b, function(_, tt)
        tt:AddLine("Guild Chronicle")
        tt:AddLine("Guild history, member activity and raid points.", 1, 1, 1, true)
    end)
    UI.toggleButtons = UI.toggleButtons or {}
    UI.toggleButtons[#UI.toggleButtons + 1] = b
    host:HookScript("OnHide", function()
        if UI.frame and UI.docked and UI.frame:IsShown() then UI.frame:Hide() end
    end)
end

function UI.TryAttach()
    if CommunitiesFrame then UI.AttachTo(CommunitiesFrame) end
    if GuildFrame then UI.AttachTo(GuildFrame) end
end

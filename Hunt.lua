-- Hunt: the players who killed me and the ones I killed, who the guild wants dead, and a warning when one is about.
-- The killer comes from the game's own death recap. Enemies are only noticed when the game shows them to me: a nameplate,
-- my target or my mouse. In battlegrounds the game hides names from addons, so nothing happens there.
-- Names are unique on Forever, so people are kept by name.
-- Everyone I fought is my own business. The guild only hears about players somebody put on the wanted list, or it would
-- drown in people who killed someone once.
local GC = GuildChronicle
if not GC.AddKill then return end      -- an older Pvp.lua is still loaded: Window.lua asks for a restart
local KEEP_DEATHS, KEEP_FOES = 500, 600
local NEAR, QUIET = 5 * 60, 5 * 60      -- how long someone counts as nearby; between two warnings about the same person
local MAX_WANTED = 10                  -- names one person can put on the list
local EXPIRE = 14 * 86400              -- off the list when nobody has seen or fought them for this long
local SUGGEST = { [2] = true, [5] = true, [10] = true, [20] = true }      -- deaths to one player after which I'm asked

local function str(v) return GC.Safe(v) and type(v) == "string" and v ~= "" and v or nil end
local function num(v) return GC.Safe(v) and tonumber(v) or nil end
local function on() return GC.S().pageHunt end
local function sharing() return on() and GC.S().shareHunt end
local function refresh() if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end end
local function isName(s) return type(s) == "string" and #s >= 2 and #s <= 48 and not s:find("[|~;%c]") end
function GC.Times(n) return n == 1 and "once" or n == 2 and "twice" or n .. " times" end

---------------------------------------------------------------- the book
local function hunt(g)
    local p = GC.PvpStore(g)
    p.deaths = p.deaths or {}      -- my deaths to players, oldest first: { t, name, class, race, lvl, guild, zone, map, x, y, spell, who }
    p.spy = p.spy or {}            -- [my character's id] = how far Spy's log has been read
    if not p.foes then             -- [name in lower case] = { name, class, race, lvl, guild, k = I killed them, d = they killed me, lk, ld = when last,
        p.foes = {}                --   seen = { t, zone, map, x, y, by }, g = { [guildmate's main] = { k, d, t } }, want = { t, by, id, off } }
        for _, k in ipairs(p.mine) do
            if k.name then
                local key = GC.Key(k.name)
                local f = p.foes[key] or { name = k.name, class = k.class, race = k.race, k = 0, d = 0 }
                p.foes[key] = f
                f.k, f.lk = f.k + 1, k.t
                f.seen = { t = k.t, zone = k.zone, map = k.map, x = k.x, y = k.y }
            end
        end
    end
    return p
end

local function last(f)
    local t = math.max(f.lk or 0, f.ld or 0, f.want and f.want.t or 0)
    for _, o in pairs(f.g or {}) do t = math.max(t, o.t or 0) end
    return t
end

local function foe(p, name, class)
    local key = GC.Key(name)
    local f = p.foes[key]
    if not f then
        local n, oldest = 0, nil
        for k, x in pairs(p.foes) do
            n = n + 1
            if not (x.want and not x.want.off) and (not oldest or last(x) < last(p.foes[oldest])) then oldest = k end
        end
        if n >= KEEP_FOES and oldest then p.foes[oldest] = nil end
        f = { name = name, k = 0, d = 0 }
        p.foes[key] = f
    end
    f.class = class or f.class
    return f
end

local function saw(f, t, zone, map, x, y, by)
    if f.seen and f.seen.t > t then return end
    f.seen = { t = t, zone = zone, map = map, x = x, y = y, by = by }
end

local function detail(f, e)      -- whatever either one knows
    for _, k in ipairs({ "class", "race", "lvl", "guild" }) do
        e[k] = e[k] or f[k]
        f[k] = e[k] or f[k]
    end
end

-- Killed by the guild and the guild's deaths, mine included.
function GC.FoeTotals(f)
    local k, d = f.k, f.d
    for _, o in pairs(f.g or {}) do k, d = k + (o.k or 0), d + (o.d or 0) end
    return k, d
end
local function active(f) return math.max(last(f), f.active or 0, f.seen and f.seen.t or 0) end
function GC.Wanted(f) return f.want and not f.want.off and GC.Now() - active(f) < EXPIRE and f.want or nil end
-- They got me last, and more often than I got them.
function GC.Owed(f) return f.d > f.k and (f.ld or 0) > (f.lk or 0) end

function GC.Foe(g, name) return g and name and hunt(g).foes[GC.Key(name)] end

---------------------------------------------------------------- warnings, only on my own screen
local toast
local function notify(msg, loud)
    GC.Print(msg)
    if not loud then return end
    if not toast then
        toast = CreateFrame("Frame", nil, UIParent)
        toast:SetSize(700, 40)
        toast:SetPoint("TOP", UIParent, "TOP", 0, -170)
        toast:SetFrameStrata("HIGH")
        toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        toast.text:SetPoint("CENTER", toast, "CENTER", 0, 0)
        toast.text:SetTextColor(1, 0.3, 0.2)
        GC.huntToast = toast
    end
    toast.text:SetText(msg)
    toast:Show()
    toast.n = (toast.n or 0) + 1
    local n = toast.n
    C_Timer.After(6, function() if toast.n == n then toast:Hide() end end)
    if GC.S().huntSound and PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.RAID_WARNING) end
end

local function describe(f)
    local class = f.class and GC.ClassName(f.class)
    local what = (f.lvl and f.lvl > 0 and "level " .. f.lvl .. " " or "") .. (class or "player")
    return f.name .. " (" .. what .. ")"
end

---------------------------------------------------------------- sharing
-- W;name~class~level~time~1            I want this player dead (0: not any more)
-- S;name~class~level~map~x~y           I can see someone the guild wants
--   ~~~last seen or fought. An officer passing someone else's on puts who wants it between those: member id~name
-- V;name~class~level~kills~deaths~last;...    me against these wanted players, for all time
-- R;member id;the same as V            an officer passing on what a guildmate said (only believed from officers)
-- Few members have the addon and they're rarely on together, so officers' copies pass on what they know. Anyone can take
-- part from guild chat, addon or not: !wanted First Surname, !unwanted First Surname, !seen First Surname (in Zone).
local dirty, queued = {}, false
local function clean(s) return (tostring(s or ""):gsub("[|~;%c]", "")) end

local function versus(list, chan, target, member)
    local head = member and "R;" .. member or "V"
    local line = head
    for _, f in ipairs(list) do
        local o = member and f.g[member] or { k = f.k, d = f.d, t = math.max(f.lk or 0, f.ld or 0) }
        local s = string.format(";%s~%s~%d~%d~%d~%d", clean(f.name), f.class or "", f.lvl or 0, o.k, o.d, o.t)
        if #line + #s > 250 then GC.Push(line, chan, target); line = head end
        line = line .. s
    end
    if line ~= head then GC.Push(line, chan, target) end
end

local function shareSoon(f)
    if not GC.Wanted(f) or f.k + f.d == 0 then return end
    dirty[f] = true
    if queued then return end
    queued = true
    C_Timer.After(20, function()
        local list = {}
        for x in pairs(dirty) do list[#list + 1] = x end
        dirty, queued = {}, false
        if sharing() then versus(list, "GUILD") end
    end)
end

local function sendWanted(f, chan, target, relay)
    local w = f.want
    GC.Push(string.format("W;%s~%s~%d~%d~%d~%s~%s~%d", clean(f.name), f.class or "", f.lvl or 0, w.t, w.off and 0 or 1,
        relay and clean(w.id) or "", relay and clean(w.by) or "", active(f)), chan, target)
end
local function worthSending(f) return GC.Wanted(f) or f.want.off and GC.Now() - f.want.t < 60 * 86400 end

-- Scores against players I haven't been told are wanted, in case that news is still on its way.
local early, earlyCount = {}, 0
local function setWant(f, w)
    f.want = w
    if w.off then return end
    local key = GC.Key(f.name)
    for main, o in pairs(early[key] or {}) do f.g = f.g or {}; f.g[main] = f.g[main] or o end
    early[key] = nil
    shareSoon(f)
end

-- Officers: what other members said, for someone who may never be on at the same time as them. The wanted list goes to
-- everyone when I log in; the scores only to someone who has just logged in (target).
local RELAY_WANTED, RELAY_ROWS = 25, 40
function GC.RelayHunt(chan, target)
    local g = GC.Guild()
    local id = g and GC.PvpMyId(g)
    if not id or not sharing() or not GC.CanDesignate() then return end
    local me, wants, rows = GC.MainOf(g, id), {}, {}
    local to = target and GC.FindMember(g, target)
    to = to and GC.MainOf(g, to)
    for _, f in pairs(hunt(g).foes) do
        local w = f.want
        if w and w.id ~= me and w.id ~= to and g.roster[w.id] and worthSending(f) then wants[#wants + 1] = f end
        if target and GC.Wanted(f) then
            for who, o in pairs(f.g or {}) do if who ~= to and g.roster[who] then rows[#rows + 1] = { f = f, who = who, o = o } end end
        end
    end
    table.sort(wants, function(a, b) if a.want.t ~= b.want.t then return a.want.t > b.want.t end return a.name < b.name end)
    for i = 1, math.min(RELAY_WANTED, #wants) do sendWanted(wants[i], chan, target, true) end
    table.sort(rows, function(a, b)
        if a.o.d ~= b.o.d then return a.o.d > b.o.d end
        if a.o.k ~= b.o.k then return a.o.k > b.o.k end
        if a.f.name ~= b.f.name then return a.f.name < b.f.name end
        return a.who < b.who
    end)
    local by, order = {}, {}
    for i = 1, math.min(RELAY_ROWS, #rows) do
        local r = rows[i]
        if not by[r.who] then by[r.who] = {}; order[#order + 1] = r.who end
        table.insert(by[r.who], r.f)
    end
    for _, who in ipairs(order) do versus(by[who], chan, target, who) end
end

function GC.SendHunt(chan, target)
    local g = GC.Guild()
    if not g or not sharing() then return end
    local list, me, sent = {}, GC.PvpMyId(g), 0
    for _, f in pairs(hunt(g).foes) do
        if f.k + f.d > 0 and GC.Wanted(f) then list[#list + 1] = f end
        if f.want and me and f.want.id == GC.MainOf(g, me) and sent < 2 * MAX_WANTED and worthSending(f) then
            sent = sent + 1
            sendWanted(f, chan, target)
        end
    end
    table.sort(list, function(a, b)
        if a.d ~= b.d then return a.d > b.d end
        if a.k ~= b.k then return a.k > b.k end
        return a.name < b.name
    end)
    versus(list, chan, target)
end

-- Put someone on the guild's wanted list, or take them off. Only who put them there, or an officer, can take them off.
function GC.Want(name, yes, class)
    local g = GC.Guild()
    local me = g and GC.PvpMyId(g)
    if not me or not on() then return end
    name = (name or ""):match("^%s*(.-)%s*$")
    if not isName(name) then GC.Print("Type their full name, or target them: /gch want First Surname") return end
    local p = hunt(g)
    local f, main = foe(p, name, class), GC.MainOf(g, me)
    if yes then
        if GC.Wanted(f) then return end
        local n = 0
        for _, x in pairs(p.foes) do if GC.Wanted(x) and x.want.id == main then n = n + 1 end end      -- mine
        if n >= MAX_WANTED then GC.Print("You already have " .. n .. " names on the wanted list. Take one off first.") return end
        setWant(f, { t = GC.Now(), by = GC.Me(), id = main })
        GC.Print(f.name .. " is now on the wanted list.")
    else
        if not GC.Wanted(f) then return end
        if f.want.id ~= main and not GC.CanDesignate() then GC.Print("Only " .. (f.want.by or "whoever added them") .. " or an officer can take " .. f.name .. " off the list.") return end
        f.want = { t = math.max(GC.Now(), f.want.t + 1), by = GC.Me(), id = f.want.id, off = true }
        GC.Print(f.name .. " is off the wanted list.")
    end
    if sharing() then sendWanted(f, "GUILD") end
    refresh()
end

local function wantedBy(p, main)
    local n = 0
    for _, x in pairs(p.foes) do if GC.Wanted(x) and x.want.id == main then n = n + 1 end end
    return n
end

local told = {}      -- [name] = when a guildmate's sighting was last mentioned
local function spotted(f, who, zone, map, x, y)
    local key, now = GC.Key(f.name), GC.Now()
    saw(f, now, zone, map, x, y, who)
    if GC.Key(who) == GC.Key(GC.Me()) or not GC.S().huntGuild or now - (told[key] or 0) <= QUIET then return end
    told[key] = now
    local here, hereMap = GC.Here()
    notify(who .. " can see " .. describe(f) .. ", wanted" .. (zone and ", in " .. zone or "") .. ".", map and hereMap == map or not map and zone and here == zone)
end

-- What anyone in the guild types in guild chat. Every copy of the addon reads it for itself; nothing is answered in chat.
function GC.OnGuildChat(msg, sender)
    msg, sender = str(msg), str(sender)
    if not msg or not sender or not sharing() then return end
    local cmd, rest = msg:match("^%s*!(%a+)%s+(.-)[%s%.!]*$")
    cmd = cmd and cmd:lower()
    if cmd ~= "wanted" and cmd ~= "unwanted" and cmd ~= "seen" then return end
    local g = GC.Guild()
    local id, m = nil, nil
    if g then id, m = GC.FindMember(g, sender) end
    if not m then return end
    local name, zone = rest, nil
    if cmd == "seen" then
        local a, b = rest:match("^(.-)%s+[iI][nN]%s+(.+)$")
        if a then name, zone = a, b:sub(1, 40) end
        zone = zone and clean(zone) or m.zone
    end
    if not isName(name) or name:find("%d") or select(2, name:gsub("%s+", " ")) > 2 then return end      -- a sentence, not a name
    if name == name:lower() then name = name:gsub("^%l", string.upper):gsub("(%s)(%l)", function(s, c) return s .. c:upper() end) end
    local p = hunt(g)
    local f, main, now = p.foes[GC.Key(name)], GC.MainOf(g, id), GC.Now()
    if cmd == "seen" then
        if f and GC.Wanted(f) then spotted(f, m.name, zone); refresh() end
    elseif GC.Key(sender) == GC.Key(GC.Me()) then GC.Want(name, cmd == "wanted")
    elseif cmd == "wanted" then
        if f and GC.Wanted(f) or wantedBy(p, main) >= MAX_WANTED then return end
        f = foe(p, name)
        setWant(f, { t = now, by = m.name, id = main })
        if GC.S().huntGuild then notify(m.name .. " put " .. describe(f) .. " on the wanted list.") end
        refresh()
    elseif f and GC.Wanted(f) and (f.want.id == main or GC.OfficerRank(m.rank, m.ri)) then
        f.want = { t = math.max(now, f.want.t + 1), by = m.name, id = f.want.id, off = true }
        refresh()
    end
end

function GC.OnHuntMessage(g, id, m, kind, rest)
    if not on() then return end
    local p, now = hunt(g), GC.Now()
    local main = GC.MainOf(g, id)
    local function level(s) s = tonumber(s); return s and s > 0 and s <= 100 and s or nil end
    local function class(s) return s and s:find("^%u+$") and #s <= 12 and s or nil end
    local relayed = false
    if kind == "R" then
        if not GC.OfficerRank(m.rank, m.ri) then return end
        local who, list = rest:match("^([^;~]+);(.*)$")
        local me = GC.PvpMyId(g)
        if not who or not g.roster[who] or me and GC.MainOf(g, me) == GC.MainOf(g, who) then return end      -- I know my own best
        main, rest, relayed = GC.MainOf(g, who), list, true
    end
    if kind == "V" or kind == "R" then
        for item in rest:gmatch("[^;]+") do
            local name, c, lvl, k, d, t = strsplit("~", item)
            k, d, t = tonumber(k), tonumber(d), tonumber(t)
            if isName(name) and k and d and t and k >= 0 and d >= 0 and k + d > 0 and k <= 5000 and d <= 5000 and t <= now + 600 then
                local f = p.foes[GC.Key(name)]
                f = f and GC.Wanted(f) and f
                local key = GC.Key(name)
                if not f then      -- kept for a moment, never shown
                    if not early[key] and earlyCount < 300 then early[key] = {}; earlyCount = earlyCount + 1 end
                    if early[key] then early[key][main] = { k = k, d = d, t = t } end
                else
                    f.class, f.lvl = f.class or class(c), level(lvl) or f.lvl
                    f.g = f.g or {}
                    local o = f.g[main]
                    if not relayed and o and k > o.k and f.d > 0 and now - t < 600 and GC.S().huntGuild then
                        notify(m.name .. " just killed " .. f.name .. ", who killed you " .. GC.Times(f.d) .. ".")
                    end
                    f.g[main] = { k = math.max(k, o and o.k or 0), d = math.max(d, o and o.d or 0), t = math.max(t, o and o.t or 0) }
                end
            end
        end
    elseif kind == "W" then
        local name, c, lvl, t, yes, owner, by, seenAt = strsplit("~", rest)
        by = by ~= "" and by or nil
        seenAt = tonumber(seenAt)
        if seenAt and seenAt > now + 600 then seenAt = nil end
        local officer = GC.OfficerRank(m.rank, m.ri)
        if by and (not officer or not g.roster[owner]) then return end
        if by then main, by = GC.MainOf(g, owner), g.roster[owner].name else by = m.name end
        t = tonumber(t)
        if not isName(name) or not t or t > now + 600 or yes ~= "1" and yes ~= "0" then return end
        local old = p.foes[GC.Key(name)]
        local w = old and old.want
        if w and w.id == main and seenAt then old.active = math.max(old.active or 0, seenAt) end
        if w and w.t >= t then return end
        if yes == "0" then
            if not w or w.off or w.id ~= main and not officer then return end
            old.want = { t = t, by = by, id = w.id, off = true }
        else
            if wantedBy(p, main) >= MAX_WANTED or old and GC.Wanted(old) then return end
            local f = foe(p, name, class(c))
            f.lvl = level(lvl) or f.lvl
            f.active = seenAt
            setWant(f, { t = t, by = by, id = main })
            if GC.S().huntGuild and now - t < 600 then notify(by .. " put " .. describe(f) .. " on the wanted list.") end
        end
    elseif kind == "S" then
        local name, c, lvl, map, x, y = strsplit("~", rest)
        map, x, y = tonumber(map), tonumber(x), tonumber(y)
        local f = name and p.foes[GC.Key(name)]
        if not f or not GC.Wanted(f) then return end
        f.class, f.lvl = class(c) or f.class, level(lvl) or f.lvl
        local info = map and map > 0 and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        local zone = info and str(info.name)
        if x and y and (x < 0 or x > 1 or y < 0 or y > 1) then x, y = nil, nil end
        spotted(f, m.name, zone, map, x, y)
    end
    refresh()
end

---------------------------------------------------------------- who is about
local near, warned, sentSight, lastDraw = {}, {}, {}, 0
GC.nearFoes = near

function GC.FoeSeen(unit)
    if not on() or GC.InBattleground() then return end
    local player = UnitIsPlayer(unit)
    if not GC.Safe(player) or not player then return end
    local side, mine = UnitFactionGroup(unit), UnitFactionGroup("player")
    side, mine = str(side), str(mine)
    if not side or not mine or side == mine or side == "Neutral" then return end
    local name = GC.UnitFull(unit)
    local g = GC.Guild()
    if not name or not g then return end
    local key, t = GC.Key(name), GC.Now()
    local n = near[key] or { name = name }
    near[key] = n
    local _, class = UnitClass(unit)
    local _, race = UnitRace(unit)
    n.t, n.class, n.race = t, str(class) or n.class, str(race) or n.race
    n.lvl = num(UnitLevel(unit)) or n.lvl      -- -1: too high for me to see
    n.guild = str(GetGuildInfo(unit)) or n.guild
    n.zone, n.map, n.x, n.y = GC.Here()
    local f = hunt(g).foes[key]
    if f then
        f.class, f.race, f.guild = n.class or f.class, n.race or f.race, n.guild or f.guild
        if n.lvl and n.lvl > 0 then f.lvl = n.lvl end
        saw(f, t, n.zone, n.map, n.x, n.y)
        local want = GC.Wanted(f)
        if want and sharing() and t - (sentSight[key] or 0) > QUIET then
            sentSight[key] = t
            GC.Push(string.format("S;%s~%s~%d~%d~%s~%s", clean(f.name), f.class or "", math.max(0, f.lvl or 0), n.map or 0, n.x or "", n.y or ""), "GUILD")
        end
        if (want and GC.S().huntAlerts or f.d > 0 and GC.S().huntKillers) and t - (warned[key] or 0) > QUIET then
            warned[key] = t
            local why = f.d > 0 and "killed you " .. GC.Times(f.d) .. (f.k > 0 and ", you got them " .. GC.Times(f.k) or "") or "wanted by " .. (want.by or "the guild")
            notify((want and "Wanted: " or "") .. describe(f) .. " is nearby - " .. why, true)
        end
    end
    if t - lastDraw >= 2 then lastDraw = t; refresh() end
end

-- The enemies seen in the last few minutes, newest first.
function GC.NearFoes()
    local out, t = {}, GC.Now()
    for k, n in pairs(near) do
        if t - n.t > NEAR then near[k] = nil else out[#out + 1] = n end
    end
    table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.name < b.name end)
    return out
end

---------------------------------------------------------------- kills and deaths
-- Called for each of my killing blows, before it goes in the books.
function GC.FoeKilled(g, k, old)
    if not k.name or not on() then return end
    local p = hunt(g)
    local n = not old and near[GC.Key(k.name)]
    if n then k.lvl, k.guild = n.lvl and n.lvl > 0 and n.lvl or nil, n.guild end
    local f = foe(p, k.name, k.class)
    detail(f, k)
    local owed = GC.Owed(f)
    f.k, f.lk = f.k + 1, math.max(f.lk or 0, k.t)
    saw(f, k.t, k.zone, k.map, k.x, k.y)
    if not old then
        if owed and GC.S().huntAlerts then notify("Revenge! You got " .. f.name .. ", who had killed you " .. GC.Times(f.d) .. ".") end
        shareSoon(f)
    end
end

function GC.AddDeath(g, id, d, old)
    local p = hunt(g)
    d.who = id
    local f = foe(p, d.name, d.class)
    detail(f, d)
    f.d, f.ld = f.d + 1, math.max(f.ld or 0, d.t)
    saw(f, d.t, d.zone, d.map, d.x, d.y)
    local at = #p.deaths + 1
    while at > 1 and p.deaths[at - 1].t > d.t do at = at - 1 end
    table.insert(p.deaths, at, d)
    while #p.deaths > KEEP_DEATHS do table.remove(p.deaths, 1) end
    if old then return end
    shareSoon(f)
    if SUGGEST[f.d] and not GC.Wanted(f) then      -- only I see this, and nothing happens without the click
        GC.Print(f.name .. " has killed you " .. GC.Times(f.d) .. ". |Haddon:GuildChronicle:want:" .. clean(f.name) .. "|h|cffffd100[Put them on the guild's wanted list]|r|h")
    end
end

local down, usedRecap = false, nil
local function recapLink()
    if not C_DeathRecap or not C_DeathRecap.GetRecapLink then return nil end
    local ok, link = pcall(C_DeathRecap.GetRecapLink)
    return ok and str(link) or nil
end

-- The enemy player closest to the end of the death recap. false: it was read, and there was none. nil: not there yet.
local function killer()
    if not C_DeathRecap or not C_DeathRecap.GetRecapEvents then return false end
    local link = recapLink()
    if link and link == usedRecap then return nil end      -- still the previous death's
    local ok, list = pcall(C_DeathRecap.GetRecapEvents)
    if not ok or not GC.Safe(list) or type(list) ~= "table" then return nil end
    local first = list[1]
    if not GC.Safe(first) or type(first) ~= "table" then return nil end
    local t = num(first.timestamp)
    if t and t > 1000000000 and math.abs(GC.Now() - t) > 60 then return nil end
    usedRecap = link
    for _, e in ipairs(list) do
        local id = GC.Safe(e) and type(e) == "table" and str(e.sourceGUID)
        if id and id:find("^Player%-") and id ~= str(UnitGUID("player")) then
            local name, class, race, side = GC.WhoIs(id)
            if name and not side then return { name = name, class = class, race = race, spell = str(e.spellName) } end
        end
    end
    return false
end

function GC.OnMyDeath()
    if down or not on() then return end      -- the game can say it twice for one death
    local feign = UnitIsFeignDeath and UnitIsFeignDeath("player")
    if GC.Safe(feign) and feign == true then return end
    down = true
    local g = GC.Guild()
    local id = g and GC.PvpMyId(g)
    if not id or GC.InBattleground() then return end
    local t = GC.Now()
    local zone, map, x, y = GC.Here()      -- now, not after releasing
    local function try(waits, i)
        C_Timer.After(waits[i], function()
            local d = killer()
            if d == nil and waits[i + 1] then return try(waits, i + 1) end
            if not d then return end
            local n = near[GC.Key(d.name)]
            d.t, d.zone, d.map, d.x, d.y = t, zone, map, x, y
            if n then d.lvl, d.guild = n.lvl and n.lvl > 0 and n.lvl or nil, n.guild end
            GC.AddDeath(g, id, d)
            refresh()
        end)
    end
    try({ 0.5, 1.5, 3 }, 1)
end

---------------------------------------------------------------- Spy's log, if that addon is there
-- It has kept my fights for longer than this has. Anything already in the books (same person, same moment) is left out.
function GC.ImportSpy()
    local g = GC.Guild()
    local id = g and GC.PvpMyId(g)
    local log = SpyPerCharDB and SpyPerCharDB.Encounters
    if not on() or not id or type(log) ~= "table" then return 0, 0 end
    local p, kills, deaths = hunt(g), 0, 0
    local from, newest = p.spy[id] or 0, p.spy[id] or 0
    local function known(list, name, t)
        for i = #list, 1, -1 do
            if list[i].t < t - 20 then return false end
            if list[i].name and list[i].t <= t + 20 and GC.Key(list[i].name) == GC.Key(name) then return true end
        end
        return false
    end
    for _, e in ipairs(log) do
        local t = type(e) == "table" and tonumber(e.t)
        if t and t > from and t <= GC.Now() + 60 and type(e.n) == "string" then
            newest = math.max(newest, t)
            local name = e.n:gsub("%-", " ", 1)
            local x = { t = t, name = name, class = e.c, lvl = tonumber(e.l), guild = e.g, map = e.m, x = e.x, y = e.y }
            if x.lvl and x.lvl <= 0 then x.lvl = nil end
            local info = e.m and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(e.m)
            x.zone = info and info.name
            if e.r == "W" and (e.k == "kill" or e.k == "pet") and not known(p.mine, name, t) then
                x.pet = e.k == "pet" or nil
                GC.FoeKilled(g, x, true)
                GC.AddKill(g, id, x)
                kills = kills + 1
            elseif e.r == "L" and e.k == "recap" and not known(p.deaths, name, t) then
                GC.AddDeath(g, id, x, true)
                deaths = deaths + 1
            end
        end
    end
    p.spy[id] = newest
    if kills + deaths > 0 then
        GC.Print("Added " .. kills .. (kills == 1 and " killing blow" or " killing blows") .. " and " .. deaths .. (deaths == 1 and " death" or " deaths")
            .. " to players from Spy's log that Guild Chronicle had missed.")
        refresh()
    end
    return kills, deaths
end

---------------------------------------------------------------- for the page
-- view: "mine" = who I fought, "guild" = the wanted list, "near" = seen in the last minutes.
function GC.Foes(g, view, search)
    local out = {}
    if not g then return out end
    local p = hunt(g)
    search = search and search:lower() or ""
    local function add(f, seen)
        local gk, gd = GC.FoeTotals(f)
        if search ~= "" and not (f.name .. " " .. (f.guild or "")):lower():find(search, 1, true) then return end
        out[#out + 1] = { f = f, k = f.k, d = f.d, gk = gk, gd = gd, want = GC.Wanted(f), owed = GC.Owed(f), seen = seen or f.seen }
    end
    if view == "near" then
        for _, n in ipairs(GC.NearFoes()) do
            local f = p.foes[GC.Key(n.name)]
            add(f or { name = n.name, class = n.class, race = n.race, lvl = n.lvl, guild = n.guild, k = 0, d = 0 }, n)
        end
        return out
    end
    for _, f in pairs(p.foes) do
        if view == "mine" and f.k + f.d > 0 or view == "guild" and GC.Wanted(f) then add(f) end
    end
    return out
end

local KEYS = { name = function(r) return r.f.name end, lvl = function(r) return r.f.lvl or 0 end, guild = function(r) return (r.f.guild or ""):lower() end,
    d = function(r) return r.d end, k = function(r) return r.k end, gd = function(r) return r.gd end, seen = function(r) return r.seen and r.seen.t or 0 end }
function GC.SortFoes(list, key, up)
    local get = KEYS[key] or KEYS.d
    table.sort(list, function(a, b)
        if (a.want ~= nil) ~= (b.want ~= nil) then return a.want ~= nil end      -- wanted always on top
        local x, y = get(a), get(b)
        if x ~= y then if up then return x < y end return x > y end
        local s, t = KEYS.seen(a), KEYS.seen(b)
        if s ~= t then return s > t end
        return a.f.name < b.f.name
    end)
    return list
end

-- My killing blows and deaths to players together, newest first.
function GC.HuntLog(g)
    local out = {}
    if not g then return out end
    local p = hunt(g)
    for _, k in ipairs(p.mine) do out[#out + 1] = { e = k, won = true } end
    for _, d in ipairs(p.deaths) do out[#out + 1] = { e = d } end
    table.sort(out, function(a, b)
        if a.e.t ~= b.e.t then return a.e.t > b.e.t end
        return (a.e.name or "") < (b.e.name or "")
    end)
    return out
end

function GC.HuntStats(g)
    local s = { k = 0, d = 0, pet = 0, best = 0, streak = 0, owed = 0, hours = {}, days = {}, classes = {}, zones = {} }
    for h = 0, 23 do s.hours[h] = { k = 0, d = 0 } end
    local log = GC.HuntLog(g)
    local today = date("*t", GC.Now())
    today.hour, today.min, today.sec = 12, 0, 0
    local byDay, byClass, byZone = {}, {}, {}
    for i = 13, 0, -1 do
        local t = time({ year = today.year, month = today.month, day = today.day - i, hour = 12 })
        local x = { t = t, k = 0, d = 0 }
        byDay[date("%Y%m%d", t)] = x
        s.days[#s.days + 1] = x
    end
    local function count(x, won) if x then if won then x.k = x.k + 1 else x.d = x.d + 1 end end end
    local function bucket(by, list, key)
        if not key then return end
        if not by[key] then by[key] = { key = key, k = 0, d = 0 }; list[#list + 1] = by[key] end
        return by[key]
    end
    for i = #log, 1, -1 do      -- oldest first, for the streak
        local e, won = log[i].e, log[i].won
        count(s, won)
        if won then
            s.streak = s.streak + 1
            s.best = math.max(s.best, s.streak)
            if e.pet then s.pet = s.pet + 1 end
        else s.streak = 0 end
        count(s.hours[tonumber(date("%H", e.t))], won)
        count(byDay[date("%Y%m%d", e.t)], won)
        count(bucket(byClass, s.classes, e.class), won)
        count(bucket(byZone, s.zones, e.zone), won)
    end
    for _, l in ipairs({ s.classes, s.zones }) do
        table.sort(l, function(a, b) if a.k + a.d ~= b.k + b.d then return a.k + a.d > b.k + b.d end return a.key < b.key end)
    end
    if g then
        for _, f in pairs(hunt(g).foes) do
            if GC.Owed(f) then s.owed = s.owed + 1 end
            if f.d > 0 and (not s.nemesis or f.d > s.nemesis.d or f.d == s.nemesis.d and f.name < s.nemesis.name) then s.nemesis = f end
            if f.k > 0 and (not s.victim or f.k > s.victim.k or f.k == s.victim.k and f.name < s.victim.name) then s.victim = f end
        end
    end
    s.near = #GC.NearFoes()
    return s
end

-- The guild against the players on the wanted list: kills, deaths, members counted, names wanted, and who got us most.
function GC.GuildHunt(g)
    local s, who = { k = 0, d = 0, members = 0, wanted = 0 }, {}
    if not g then return s end
    for _, f in pairs(hunt(g).foes) do
        if GC.Wanted(f) then
            local k, d = GC.FoeTotals(f)
            s.k, s.d = s.k + k, s.d + d
            s.wanted = s.wanted + 1
            if d > 0 and (not s.worst or d > s.most or d == s.most and f.name < s.worst.name) then s.worst, s.most = f, d end
            if f.k + f.d > 0 then who.me = true end
            for id in pairs(f.g or {}) do who[id] = true end
        end
    end
    for _ in pairs(who) do s.members = s.members + 1 end
    return s
end

function GC.ForgetFoe(name)
    local g = GC.Guild()
    if g and name then hunt(g).foes[GC.Key(name)] = nil; refresh() end
end

---------------------------------------------------------------- things to click
-- The game's own map pin where someone was last seen.
function GC.PinFoe(seen)
    if not seen or not seen.map or not seen.x or not seen.y or not C_Map or not C_Map.SetUserWaypoint or not UiMapPoint then return false end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(seen.map) then
        GC.Print("The game doesn't allow a pin on that map.")
        return false
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(seen.map, seen.x, seen.y))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    GC.Print("Map pin set" .. (seen.zone and " in " .. seen.zone or "") .. ".")
    return true
end

local function coords(x, y) return x and y and string.format(" (%d, %d)", x * 100 + 0.5, y * 100 + 0.5) or "" end
GC.Coords = coords

local function guildChat(msg)
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        GC.Print("The game doesn't let addons write in chat right now. Try again in a moment.")
        return
    end
    SendChatMessage(msg, "GUILD")
end

-- "Alliance in Tirisfal Glades (52, 41): ..." in guild chat. Only ever from a click.
function GC.CallForHelp()
    local list = GC.NearFoes()
    local zone, _, x, y = GC.Here()
    if #list == 0 then GC.Print("No enemy players have been seen around you in the last few minutes.") return end
    local t = {}
    for i = 1, math.min(4, #list) do
        local n = list[i]
        t[i] = n.name .. " (" .. (n.lvl and n.lvl > 0 and n.lvl or "??") .. (n.class and " " .. GC.ClassName(n.class) or "") .. ")"
    end
    local them = str(UnitFactionGroup("player")) == "Horde" and "Alliance" or "Horde"
    guildChat("Help! " .. them .. " in " .. (zone or "my area") .. coords(x, y) .. ": " .. table.concat(t, ", ") .. (#list > 4 and " and " .. #list - 4 .. " more" or ""))
end

-- The wanted list for those without the addon, and how they can help. Only ever from a click.
function GC.PostWanted()
    local g = GC.Guild()
    local list, t = {}, {}
    for _, r in ipairs(GC.SortFoes(GC.Foes(g, "guild"), "gd")) do if r.want then list[#list + 1] = r end end
    if #list == 0 then GC.Print("Nobody is on the wanted list yet.") return end
    local tail = ". Seen one? Type !seen and their name. To add someone: !wanted and their name."
    local room = 250 - #tail - #"Wanted: " - #" and 99 more"
    for _, r in ipairs(list) do
        local s = describe(r.f)
        if #table.concat(t, ", ") + #s + 2 > room then break end
        t[#t + 1] = s
    end
    guildChat("Wanted: " .. table.concat(t, ", ") .. (#list > #t and " and " .. #list - #t .. " more" or "") .. tail)
end

function GC.PostFoe(r)
    local f = r.f
    local s = describe(f) .. (f.guild and " of " .. f.guild or "")
    if r.gd > 0 then s = s .. " has killed us " .. GC.Times(r.gd) .. (r.gk > 0 and ", we got them " .. GC.Times(r.gk) or "")
    elseif r.gk > 0 then s = s .. ": we got them " .. GC.Times(r.gk) end
    if r.seen and r.seen.zone then s = s .. ". Last seen in " .. r.seen.zone .. coords(r.seen.x, r.seen.y) .. ", " .. GC.Ago(r.seen.t) end
    guildChat((r.want and "Wanted: " or "") .. s)
end

---------------------------------------------------------------- on the game's tooltip
function GC.HuntLines(name)
    local f = GC.Foe(GC.Guild(), name)
    if not f then return {} end
    local out, gk, gd = {}, GC.FoeTotals(f)
    local w = GC.Wanted(f)
    if w then out[#out + 1] = "Wanted by " .. (w.by or "the guild") end
    if f.d + f.k > 0 then
        out[#out + 1] = (f.d > 0 and "Killed you " .. GC.Times(f.d) or "Never killed you") .. (f.k > 0 and ", you got them " .. GC.Times(f.k) or "")
    end
    if gd + gk > f.d + f.k then out[#out + 1] = "Guild: lost to them " .. GC.Times(gd):gsub("^0 times$", "never") .. ", got them " .. GC.Times(gk):gsub("^0 times$", "never") end
    return out
end

local function onTooltip(tt, data)
    if not on() or not GC.S().huntTooltip or tt ~= GameTooltip or not data then return end
    local id = str(data.guid)
    if not id or not id:find("^Player%-") then return end
    local name, _, _, side = GC.WhoIs(id)
    if not name or side then return end
    for _, l in ipairs(GC.HuntLines(name)) do tt:AddLine(l, 1, 0.45, 0.35) end
end
if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onTooltip)
end

-- The link in "has killed you twice".
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link)
        local name = type(link) == "string" and link:match("^addon:GuildChronicle:want:(.+)$")
        if name then GC.Want(name, true) end
    end, GC)
end

---------------------------------------------------------------- events
local f = CreateFrame("Frame")
GC.huntEvents = f
f:SetScript("OnEvent", function(_, event, unit, sender)
    if event == "PLAYER_LOGIN" then
        usedRecap = recapLink()      -- one that's already there belongs to an earlier death
        C_Timer.After(14, function() GC.ImportSpy() end)      -- after the guild list, and after Spy Death Fix has tidied up
    elseif event == "CHAT_MSG_GUILD" then GC.OnGuildChat(unit, sender)
    elseif event == "PLAYER_DEAD" then GC.OnMyDeath()
    elseif event == "NAME_PLATE_UNIT_ADDED" then GC.FoeSeen(unit)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then GC.FoeSeen("mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then GC.FoeSeen("target")
    else
        local dead = UnitIsDeadOrGhost("player")
        if GC.Safe(dead) and not dead then down = false end
    end
end)
for _, e in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_GUILD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD",
                     "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED" }) do f:RegisterEvent(e) end

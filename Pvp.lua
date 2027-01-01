-- PvP: the guild's honorable kills, killing blows, deaths and battlegrounds, shared between copies of the addon.
-- Honorable kills come from the game's own lifetime counter, so battlegrounds count too. Killing blows in the open world
-- come from PARTY_KILL (and UNIT_DIED for a pet's). In battlegrounds the game hides from addons who died, so those come
-- from its statistics: my own straight from the game, everyone else's from Blizzard's Armoury through the shared database
-- (GuildSync_Data) once they have logged out. An officer's copy passes them on. The Armoury has no open world killing
-- blows of players, only of everything, so for guildmates without the addon those stay unknown.
local GC = GuildChronicle
if not GC.Push then return end      -- an older Professions.lua is still loaded: Window.lua asks for a restart
local WEEK = 7 * 86400
local MAX_KILLS, KEEP = 20000, 500      -- the most believed for one character in a week; killing blows remembered
local ALLIANCE = { Human = true, Dwarf = true, NightElf = true, Gnome = true, Draenei = true, Worgen = true }
local HORDE = { Orc = true, Scourge = true, Tauren = true, Troll = true, BloodElf = true, Goblin = true }

local function str(v) return GC.Safe(v) and type(v) == "string" and v ~= "" and v or nil end
local function num(v) return GC.Safe(v) and tonumber(v) or nil end
local function on() return GC.S().pagePvp end
local function refresh() if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end end

---------------------------------------------------------------- weeks
-- A number for the week that ends at the next weekly reset: the same on every guildmate's PC, whatever its clock says.
-- With a time in the past: the week that was in.
function GC.PvpWeek(at)
    local t = num(GetServerTime and GetServerTime()) or GC.Now()
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and num(C_DateAndTime.GetSecondsUntilWeeklyReset())
    if not left or left <= 0 or left > WEEK then return math.floor((at or t) / WEEK) + 1 end
    local week = math.floor((t + left) / WEEK)
    return at and week - math.max(0, math.floor((t + left - at) / WEEK)) or week
end

local function store(g)
    g.pvp = g.pvp or {}
    local p = g.pvp
    p.weeks = p.weeks or {}      -- [week] = { [member id] = { hk =, kb =, a = kills by the Armoury, bg =, won =, d =, x = the extras } }
    p.life = p.life or {}        -- [my character's id] = { n = lifetime kills last seen, w = week that was in }
    p.all = p.all or {}          -- [member id] = the same as a week's row, for all time
    p.mine = p.mine or {}        -- my last killing blows, oldest first
    if not p.own then            -- [my character's id] = open world killing blows since this was first counted
        p.own = {}
        for id in pairs(p.life) do
            for _, w in pairs(p.weeks) do if w[id] then p.own[id] = (p.own[id] or 0) + (w[id].kb or 0) end end
        end
    end
    return p
end
GC.PvpStore = store

local function row(p, week, id)
    p.weeks[week] = p.weeks[week] or {}
    local r = p.weeks[week][id] or { hk = 0, kb = 0 }
    p.weeks[week][id] = r
    return r
end

-- Both count the same kills, so they are never added up: the addon is ahead while someone plays, the Armoury when
-- they played without it.
local function kills(r) return math.max(r.hk, r.a or 0) end

-- The extras: numbers from the game's statistics page, in the order the shared database sends them. Only add to the end.
GC.STATS = { 381, 319, 320, 55, 51, 1114, 1496, 59, 52, 105, 1115, 1497, 56, 53, 49, 1113, 1495, 57, 64179, 64176, 64180, 64181, 64182,
             64348, 64349, 64350, 64352, 395, 586, 394, 393 }
-- Where each battleground's five start: played, won, honorable kills, killing blows, deaths.
GC.BGS = { { "Arathi Basin", 4 }, { "Warsong Gulch", 9 }, { "Alterac Valley", 14 }, { "Darkspear Islands", 19 } }
GC.OBJECTIVES = { { 24, "bases assaulted (Arathi)" }, { 25, "bases defended (Arathi)" }, { 26, "bases assaulted (Darkspear)" }, { 27, "flags captured (Darkspear)" },
                  { 28, "flags captured (Warsong)" }, { 29, "flags returned (Warsong)" }, { 30, "towers captured (Alterac)" }, { 31, "towers defended (Alterac)" } }

local function decode(s)
    if type(s) ~= "string" or s == "" then return nil end
    local x, i = {}, 0
    for n in (s .. ","):gmatch("([^,]*),") do
        i = i + 1
        n = tonumber(n)
        if i > #GC.STATS then break end
        if n and n > 0 and n <= 5000000 then x[i] = math.floor(n) end
    end
    return next(x) and x or nil
end
local function encode(x)
    local t = {}
    for i = 1, #GC.STATS do t[i] = x[i] and string.format("%d", x[i]) or "" end
    return (table.concat(t, ","):gsub(",+$", ""))
end
-- They only go up, so the higher number is the newer one.
local function merge(r, x)
    if not x then return end
    r.x = r.x or {}
    for i, n in pairs(x) do r.x[i] = math.max(r.x[i] or 0, n) end
end
local function bgSum(x, k)
    local n = 0
    for _, b in ipairs(GC.BGS) do n = n + (x and x[b[2] + k] or 0) end
    return n
end
local HISTORY = 12      -- weeks kept, for the chart
local function tidy(p, week)
    for w in pairs(p.weeks) do if w <= week - HISTORY or w > week + 1 then p.weeks[w] = nil end end
end

---------------------------------------------------------------- counting my own
local ready, queued = false, false

local function myId(g)
    local id = str(UnitGUID and UnitGUID("player"))
    if id and g.roster and g.roster[id] then return id end
    return (GC.FindMember(g, GC.Me()))
end

GC.PvpMyId = myId

-- My own lifetime numbers from the game's statistics page: ahead of the Armoury, which waits for a logout.
local function ownStat(id)
    local ok, v = pcall(GetStatistic, id)
    v = ok and str(v) or ok and num(v)
    return v and tonumber((tostring(v):gsub("[^%d]", ""))) or 0
end
function GC.ReadStats()
    if not on() or not ready or not GetStatistic then return end
    local g = GC.Guild()
    local id = g and myId(g)
    if not id then return end
    local hk = ownStat(588)
    if hk == 0 then return end      -- not loaded, or nothing to tell
    local x = {}
    for i, stat in ipairs(GC.STATS) do local n = ownStat(stat); if n > 0 then x[i] = n end end
    GC.PvpLifetime(store(g), id, hk, ownStat(839), ownStat(840), ownStat(1501), x)
end

-- Send once things have gone quiet for a moment, not after every kill.
local function sendSoon()
    if queued then return end
    queued = true
    C_Timer.After(30, function() queued = false; GC.SendKills("GUILD") end)
end

-- The game's counter against what it said last time.
function GC.ReadKills()
    if not on() or not ready or not GetPVPLifetimeStats then return end
    local g = GC.Guild()
    local id = g and myId(g)
    local ok, n = pcall(GetPVPLifetimeStats)
    n = ok and num(n)
    if not id or not n then return end
    local p, week = store(g), GC.PvpWeek()
    tidy(p, week)
    local old = p.life[id]
    p.life[id] = { n = n, w = week }
    -- Never seen, or not since an earlier week: there's no telling when those kills were. 0 is a counter not loaded yet.
    if not old or old.w ~= week or old.n == 0 and n > 50 or n <= old.n then
        if old and n < old.n then p.life[id] = old end
        return
    end
    local r = row(p, week, id)
    r.hk = math.min(MAX_KILLS, r.hk + n - old.n)
    sendSoon()
    refresh()
end

-- Where I am: zone name, map, x, y.
function GC.Here()
    local zone = str(GetRealZoneText and GetRealZoneText())
    if not C_Map or not C_Map.GetBestMapForUnit then return zone end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and num(map)
    if not map then return zone end
    local good, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not good or not pos or not pos.GetXY then return zone, map end
    local x, y = pos:GetXY()
    x, y = num(x), num(y)
    return zone, map, x and math.floor(x * 1000 + 0.5) / 1000, y and math.floor(y * 1000 + 0.5) / 1000
end

local function inBattleground()
    if not IsInInstance then return false end
    local _, kind = IsInInstance()
    return GC.Safe(kind) and (kind == "pvp" or kind == "arena")
end
GC.InBattleground = inBattleground

-- Who a player's GUID belongs to: name, class, race. side = "ours" for our own faction.
function GC.WhoIs(guid)
    local ok, _, class, _, race, _, name = pcall(GetPlayerInfoByGUID, guid)
    if not ok then return end
    race = str(race)
    local mine = UnitFactionGroup and str(UnitFactionGroup("player"))
    local side = race and (mine == "Horde" and HORDE[race] or mine == "Alliance" and ALLIANCE[race]) and "ours" or nil
    return str(name), str(class), race, side
end

-- Puts one of my killing blows in the books: k = { t, id, name, class, race, zone, map, x, y, lvl, guild, pet, who = my character }.
function GC.AddKill(g, id, k)
    local p, week = store(g), GC.PvpWeek()
    tidy(p, week)
    k.who = id
    if on() then
        local w = GC.PvpWeek(k.t)
        p.own[id] = (p.own[id] or 0) + 1
        if w > week - HISTORY then
            local r = row(p, w, id)
            r.kb = math.min(MAX_KILLS, r.kb + 1)
        end
    end
    local at = #p.mine + 1
    while at > 1 and p.mine[at - 1].t > k.t do at = at - 1 end
    table.insert(p.mine, at, k)
    while #p.mine > KEEP do table.remove(p.mine, 1) end
end

local function blow(victim, pet)
    local g = GC.Guild()
    local id = g and myId(g)
    if not id or inBattleground() then return end      -- those are in the game's statistics, and would count double
    local name, class, race, side = GC.WhoIs(victim)
    if side then return end      -- mind control and the like
    local k = { t = GC.Now(), id = victim, name = name, class = class, race = race, pet = pet or nil }
    k.zone, k.map, k.x, k.y = GC.Here()
    if GC.FoeKilled then GC.FoeKilled(g, k) end      -- adds what Hunt.lua knows: level and guild
    GC.AddKill(g, id, k)
    sendSoon()
    refresh()
end
local function counting() return on() or GC.S().pageHunt end

-- Someone in the group landed a killing blow.
local clock = GetTime or GC.Now
local credited = {}      -- [victim] = when the game last said who killed them
function GC.OnPartyKill(killer, victim)
    if not counting() then return end
    killer, victim = str(killer), str(victim)
    if not victim or not victim:find("^Player%-") then return end
    credited[victim] = clock()
    if not killer then return end
    local pet = killer == str(UnitGUID and UnitGUID("pet"))
    if pet or killer == str(UnitGUID and UnitGUID("player")) then blow(victim, pet) end
end

-- The game doesn't send PARTY_KILL for a pet's killing blow. So: a player my pet was on dies, and nobody in the group is
-- named for it. Someone from outside the group could have beaten the pet to it; there is no way to tell.
local PET_WINDOW = 4
local petOn, petWas = nil, {}
function GC.OnPetTarget()
    local id = str(UnitGUID and UnitGUID("pettarget"))
    if id and not id:find("^Player%-") then id = nil end
    if petOn and petOn ~= id then petWas = { id = petOn, t = clock() } end
    petOn = id
end

local function onlyPretending(guid)
    for _, u in ipairs({ "target", "pettarget", "mouseover" }) do
        if str(UnitGUID(u)) == guid then
            local feign, dead = UnitIsFeignDeath and UnitIsFeignDeath(u), UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)
            if GC.Safe(feign) and feign == true or GC.Safe(dead) and dead == false then return true end
        end
    end
    return false
end

function GC.OnUnitDied(victim)
    victim = str(victim)
    if not victim or not counting() then return end
    if victim ~= petOn and not (victim == petWas.id and clock() - petWas.t <= PET_WINDOW) then return end
    local died = clock()
    if victim == petOn then petOn = nil end
    petWas = {}
    C_Timer.After(0.6, function()      -- PARTY_KILL can come just before or just after
        if credited[victim] and credited[victim] >= died - 2 then return end
        if onlyPretending(victim) then return end
        blow(victim, true)
    end)
end

---------------------------------------------------------------- sharing
-- K;week~kills~blows;week~kills~blows     my own, this week and last
-- T;kills~open world blows~battlegrounds~won~deaths~extras     my own, for all time
-- L;week;member id~kills~blows~battlegrounds~won~deaths~extras;...    everyone's (only believed from officers; from
--                                         battlegrounds on it is left out when the Armoury hasn't said)
-- L;0;... is the same for all time
function GC.SendKills(chan, target)
    if not on() or not GC.S().sharePvp then return end
    local g = GC.Guild()
    local id = g and myId(g)
    if not id then return end
    local p, week, text = store(g), GC.PvpWeek(), "K"
    for w = week, week - 1, -1 do
        local r = p.weeks[w] and p.weeks[w][id]
        if r and r.hk + r.kb > 0 then text = text .. string.format(";%d~%d~%d", w, r.hk, r.kb) end
    end
    if text ~= "K" then GC.Push(text, chan, target) end
    GC.ReadStats()
    local a, blows = p.all[id], p.own[id] or 0
    local hk = math.max(a and a.hk or 0, p.life[id] and p.life[id].n or 0)
    if hk + blows > 0 then
        text = string.format("T;%d~%d~%d~%d~%d~", hk, blows, a and a.bg or 0, a and a.won or 0, a and a.d or 0) .. (a and a.x and encode(a.x) or "")
        if #text <= 250 then GC.Push(text, chan, target) end
    end
end

local function relayRow(id, r)
    local s = string.format(";%s~%d~%d", id, kills(r), r.kb)
    if not r.bg then return s end
    s = s .. string.format("~%d~%d~%d", r.bg, r.won, r.d)
    return r.x and s .. "~" .. encode(r.x) or s
end

-- Sends the rows that want(id, r) picks, as few messages as possible. sent runs once the last one has gone out.
local function sendRows(g, week, want, chan, target, sent)
    local head, lines = string.format("L;%d", week), {}
    local line, me = head, myId(g)
    for id, r in pairs(week == 0 and store(g).all or store(g).weeks[week] or {}) do
        if g.roster[id] and kills(r) + r.kb + (r.bg or 0) + (r.d or 0) > 0 and (id ~= me or GC.S().sharePvp) and want(id, r) then
            local s = relayRow(id, r)
            if #line + #s > 250 then lines[#lines + 1] = line; line = head end
            line = line .. s
        end
    end
    if line ~= head then lines[#lines + 1] = line end
    for i, l in ipairs(lines) do GC.Push(l, chan, target, i == #lines and sent or nil) end
    return #lines
end

-- For someone who has just logged in: everyone who can't tell them their own score.
function GC.RelayKills(target)
    if not on() or not GC.CanDesignate() then return end
    local g = GC.Guild()
    if not g or not g.roster then return end
    GC.ImportKills(g)
    local week = GC.PvpWeek()
    for w = week, week - 1, -1 do
        sendRows(g, w, function(id, r) return not g.roster[id].online or r.a end, "WHISPER", target)
    end
    sendRows(g, 0, function() return true end, "WHISPER", target)
end

---------------------------------------------------------------- the Armoury, through the shared database
local function fromArmoury(p, week, id, hk, bg, won, d, x)
    hk, bg, won, d = tonumber(hk), tonumber(bg), tonumber(won), tonumber(d)
    if not hk or not bg or not won or not d or math.max(hk, bg, won, d) > MAX_KILLS then return false end
    if hk + bg + won + d == 0 then return false end
    local r = row(p, week, id)
    r.a, r.bg, r.won, r.d = math.max(r.a or 0, hk), math.max(r.bg or 0, bg), math.max(r.won or 0, won), math.max(r.d or 0, d)
    merge(r, decode(x))
    return true
end

-- Lifetime totals only go up.
local function lifetime(p, id, hk, bg, won, d, x, blows)
    hk, bg, won, d = tonumber(hk), tonumber(bg), tonumber(won), tonumber(d)
    if not hk or not bg or not won or not d or math.max(hk, bg, won, d) > 5000000 or hk + bg + won + d == 0 then return false end
    local r = p.all[id] or { hk = 0, kb = 0, bg = 0, won = 0, d = 0 }
    p.all[id] = r
    r.hk, r.bg, r.won, r.d = math.max(r.hk, hk), math.max(r.bg, bg), math.max(r.won, won), math.max(r.d, d)
    r.kb = math.max(r.kb or 0, tonumber(blows) or 0)
    merge(r, type(x) == "table" and x or decode(x))
    return true
end
GC.PvpLifetime = lifetime

-- name~logged out~week~kills~battlegrounds~won~deaths~the same four for the week before~and for all time
-- ~extras this week~extras the week before~extras for all time
local readData, readGuild, readWeek, readRows
function GC.ImportKills(g)
    if not on() or not g or not g.roster or not GC.EachShared then return end
    local week = GC.PvpWeek()
    if readData == GuildSyncData and readGuild == g and readWeek == week then return end
    if not next(g.roster) then return end
    readData, readGuild, readWeek, readRows = GuildSyncData, g, week, {}
    local p, ids = store(g), nil
    for id in pairs(p.all) do if not g.roster[id] then p.all[id] = nil end end
    GC.EachShared(function(app, _, key, at, rest)
        if app ~= "pvp" then return end
        if not ids then
            ids = {}
            for id, m in pairs(g.roster) do ids[GC.Key(m.name)] = id end
        end
        local id = ids[GC.Key(key)]
        local _, _, w, hk, bg, won, d, hk1, bg1, won1, d1, hk2, bg2, won2, d2, x, x1, x2 = strsplit("~", rest)
        w = tonumber(w)
        if id and d2 and lifetime(p, id, hk2, bg2, won2, d2, x2) then readRows[id] = at end
        if not id or not d1 or w ~= week and w ~= week - 1 then return end
        local any = fromArmoury(p, w, id, hk, bg, won, d, x)
        if w == week then any = fromArmoury(p, week - 1, id, hk1, bg1, won1, d1, x1) or any end
        if any then readRows[id] = at end
    end)
    tidy(p, week)
end

-- Officers: whatever Connect fetched since last time goes to everyone who is online.
function GC.SendArmouryKills(g)
    if not on() or not GC.CanDesignate() then return end
    GC.ImportKills(g)
    local p, newest = store(g), 0
    local since = p.armSent or 0
    for _, at in pairs(readRows or {}) do newest = math.max(newest, at) end
    if newest <= since then return end
    local week, want = GC.PvpWeek(), function(id) return (readRows[id] or 0) > since end
    local done = function() p.armSent = newest end
    sendRows(g, week - 1, want, "GUILD")
    sendRows(g, 0, want, "GUILD")
    if sendRows(g, week, want, "GUILD", nil, done) == 0 then done() end
end

-- Scores only go up during a week, so the higher number is the newer one.
local function take(p, week, id, hk, kb)
    hk, kb = tonumber(hk), tonumber(kb)
    if not hk or not kb or hk > MAX_KILLS or kb > MAX_KILLS then return end
    local r = row(p, week, id)
    r.hk, r.kb = math.max(r.hk, hk), math.max(r.kb, kb)
end

function GC.OnKillMessage(g, id, m, kind, rest)
    if not on() then return end
    local p, now = store(g), GC.PvpWeek()
    tidy(p, now)
    if kind == "K" then
        for w, hk, kb in rest:gmatch("(%d+)~(%d+)~(%d+)") do
            w = tonumber(w)
            if w == now or w == now - 1 then take(p, w, id, hk, kb) end
        end
    elseif kind == "T" then
        local hk, blows, bg, won, d, x = strsplit("~", rest)
        blows = tonumber(blows)
        if x and blows and blows <= 5000000 then lifetime(p, id, hk, bg, won, d, x, blows) end
    elseif GC.OfficerRank(m.rank, m.ri) then
        local w, list = rest:match("^(%d+);(.*)$")
        w = tonumber(w)
        if w == 0 then
            for item in list:gmatch("[^;]+") do
                local who, hk, kb, bg, won, d, x = strsplit("~", item)
                kb = tonumber(kb)
                if g.roster[who] and d then lifetime(p, who, hk, bg, won, d, x, kb and kb <= 5000000 and kb) end
            end
            refresh()
            return
        end
        if not w or w ~= now and w ~= now - 1 then return end
        local me = myId(g)
        for item in list:gmatch("[^;]+") do
            local who, hk, kb, bg, won, d, x = strsplit("~", item)
            if g.roster[who] then
                if who ~= me then take(p, w, who, hk, kb) end      -- my own count is better than what others heard of it
                if d then fromArmoury(p, w, who, hk, bg, won, d, x) end
            end
        end
    end
    refresh()
end

---------------------------------------------------------------- the leaderboard
-- What one row says. blows = nil: not known, because they don't have the addon and the Armoury hasn't said.
local function numbers(r)
    local n, x = kills(r), r.x
    local v = { hk = n, kb = r.kb or 0, bg = r.bg, won = r.won, d = r.d }
    if x then
        v.world, v.bgk, v.x = x[1] or 0, bgSum(x, 2), x
        v.kb = v.kb + bgSum(x, 3)
    end
    v.known = x ~= nil or v.kb > 0
    return v
end

function GC.Ratio(e) if e.d then return e.hk / math.max(1, e.d) end end      -- never killed: as if once
function GC.WinRate(e) if (e.bg or 0) > 0 then return e.won / e.bg end end

local SUMS = { "hk", "kb", "bg", "won", "d", "world", "bgk" }
local function add(e, v)
    for _, k in ipairs(SUMS) do if v[k] then e[k] = (e[k] or 0) + v[k] end end
    e.known = e.known or v.known
    if v.x then
        e.x = e.x or {}
        for i, n in pairs(v.x) do e.x[i] = (e.x[i] or 0) + n end
    end
end

-- One row per person, best first, and the guild's totals. back = 1 for last week, "all" for all time.
function GC.KillBoard(g, back)
    local list, by, total = {}, {}, { hk = 0, kb = 0 }
    GC.ImportKills(g)
    GC.ReadStats()
    local rows = {}
    if g and g.roster and back == "all" then
        local p = store(g)
        for id, r in pairs(p.all) do rows[id] = r end
        local mine = {}
        for id in pairs(p.life) do mine[id] = true end
        for id in pairs(p.own) do mine[id] = true end
        for id in pairs(mine) do      -- my own from the game, which is ahead of the Armoury
            local r, l = rows[id] or {}, p.life[id]
            rows[id] = { hk = math.max(l and l.n or 0, r.hk or 0), kb = math.max(p.own[id] or 0, r.kb or 0), bg = r.bg, won = r.won, d = r.d, x = r.x }
        end
    elseif g and g.roster then rows = store(g).weeks[GC.PvpWeek() - (back or 0)] or {} end
    local me = g and g.roster and myId(g)
    me = me and GC.MainOf(g, me)
    for id, r in pairs(rows) do
        local v = numbers(r)
        if g.roster[id] and v.hk + v.kb > 0 then
            local main = GC.MainOf(g, id)
            local e = by[main]
            if not e then
                local m = g.roster[main] or g.roster[id]
                e = { id = main, name = m.name, class = m.class, hk = 0, kb = 0, me = main == me, chars = {} }
                by[main] = e
                list[#list + 1] = e
            end
            add(e, v)
            add(total, v)
            v.name, v.class = g.roster[id].name, g.roster[id].class
            e.chars[#e.chars + 1] = v
        end
    end
    for _, e in ipairs(list) do table.sort(e.chars, function(a, b) if a.hk ~= b.hk then return a.hk > b.hk end return a.name < b.name end) end
    GC.SortBoard(list, "hk", back)
    return list, total.hk, total.kb, total
end

-- Sorts by one of the numbers, "kd" or "win", and gives everyone their place. A ratio from next to nothing says nothing,
-- so for all time K/D needs 10 kills and win % 5 battlegrounds: people below that come last, without a place.
function GC.SortBoard(list, key, back, up)
    local score = {}
    for _, e in ipairs(list) do
        local v = e[key]
        if key == "kd" then v = (back ~= "all" or e.hk >= 10) and GC.Ratio(e) or nil
        elseif key == "win" then v = (back ~= "all" or (e.bg or 0) >= 5) and GC.WinRate(e) or nil
        elseif key == "kb" and not e.known then v = nil end
        score[e] = v or -1
    end
    if key == "name" then
        table.sort(list, function(a, b) if up then return a.name < b.name end return a.name > b.name end)
        for _, e in ipairs(list) do e.place = nil end
        return list
    end
    local second = key == "hk" and "kb" or key == "win" and "bg" or "hk"
    local function before(a, b)
        if score[a] ~= score[b] then return score[a] > score[b] end
        if (a[second] or 0) ~= (b[second] or 0) then return (a[second] or 0) > (b[second] or 0) end
        return a.name < b.name
    end
    table.sort(list, before)
    for i, e in ipairs(list) do
        local prev = list[i - 1]
        e.place = score[e] >= 0 and (prev and score[prev] == score[e] and (prev[second] or 0) == (e[second] or 0) and prev.place or i) or nil
    end
    if up then
        local n = #list
        for i = 1, math.floor(n / 2) do list[i], list[n + 1 - i] = list[n + 1 - i], list[i] end
    end
    return list
end

-- One person's kills and deaths for each of the weeks kept, oldest first.
function GC.KillHistory(g, main)
    local out, p, now = {}, store(g), GC.PvpWeek()
    for w = now - HISTORY + 1, now do
        local b = { back = now - w, hk = 0, d = 0 }
        for id, r in pairs(p.weeks[w] or {}) do
            if g.roster[id] and (not main or GC.MainOf(g, id) == main) then b.hk = b.hk + kills(r); b.d = b.d + (r.d or 0) end
        end
        out[#out + 1] = b
    end
    return out
end

-- My killing blows, newest first.
function GC.MyKills(g)
    local out, mine = {}, g and store(g).mine or {}
    local times = {}
    local function who(k) return k.name and GC.Key(k.name) or k.id end      -- ones from Spy's log have no id
    for _, k in ipairs(mine) do times[who(k)] = (times[who(k)] or 0) + 1 end
    for i = #mine, 1, -1 do out[#out + 1] = { k = mine[i], times = times[who(mine[i])] } end
    return out
end

-- The top five in guild chat. Only ever from a click.
function GC.PostKills(back)
    local list = GC.KillBoard(GC.Guild(), back)
    if #list == 0 then GC.Print("There are no kills to post yet.") return end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        GC.Print("The game doesn't let addons write in chat right now. Try again in a moment.")
        return
    end
    local t = {}
    for i = 1, math.min(5, #list) do t[i] = list[i].place .. ". " .. list[i].name .. " " .. list[i].hk end
    SendChatMessage("Honorable kills " .. (back == "all" and "of all time" or back == 1 and "last week" or "this week") .. ": " .. table.concat(t, ", "), "GUILD")
end

---------------------------------------------------------------- events
local f = CreateFrame("Frame")
GC.pvpEvents = f
f:SetScript("OnEvent", function(_, event, a, b)
    if event == "PARTY_KILL" then GC.OnPartyKill(a, b)
    elseif event == "UNIT_DIED" then GC.OnUnitDied(a)
    elseif event == "UNIT_TARGET" or event == "UNIT_PET" then GC.OnPetTarget()
    elseif event == "PLAYER_LOGIN" then
        -- the counter and the guild list arrive a little after logging in
        C_Timer.After(12, function() ready = true; GC.ReadKills(); GC.ReadStats() end)
    else GC.ReadKills() end
end)
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_PVP_KILLS_CHANGED", "PARTY_KILL", "UNIT_DIED" }) do f:RegisterEvent(e) end
if f.RegisterUnitEvent then f:RegisterUnitEvent("UNIT_TARGET", "pet"); f:RegisterUnitEvent("UNIT_PET", "player") end

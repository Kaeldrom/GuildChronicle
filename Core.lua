-- Guild Chronicle: guild history, member activity and a raid points (SP) ledger.
local GC = {}
GuildChronicle = GC
GC.version = "3.1.0-beta1"

GC.DEFAULTS = {
    pageDash = true, pageActivity = true, pageLoot = true, pagePvp = true, pageHunt = true,      -- the pages behind our tab in the guild window
    shareProfs = true,       -- send my professions to guildmates' addons
    sharePvp = true,         -- send my kills to guildmates' addons
    shareHunt = true,        -- swap the wanted list, and sightings of and scores against the players on it, with guildmates' addons
    huntAlerts = true,       -- warn me when a wanted player is nearby
    huntKillers = false,     -- and when anyone who has killed me is
    huntSound = true,        -- with a sound
    huntGuild = true,        -- tell me when guildmates see or kill them
    huntTooltip = true,      -- our history with an enemy on their tooltip
    groupAlts = true,        -- one roster row per person instead of per character
    playStyles = false,      -- show Blizzard's Preferred Play Styles tab
    showOffline = true,      -- offline members in our roster
    chatList = true,         -- the names beside the guild chat: who's on, and whose alt it is
    chatMains = true,        -- show the main's name after an alt's in chat
    levels = "milestones",   -- "milestones" (every 10 + max level) or "all"
    minQuality = 4,          -- 4 = epic; lowest loot quality recorded in raids
    label = "SP",            -- name of the raid points currency
    announceCount = 10,
    announceCharges = true,  -- tell the raid when a drop is charged
    loginSummary = true,
    maxLog = 3000,
    range = "7d",            -- time range shown on the Dashboard
}

local SRC_RANK = { chat = 3, log = 2, roster = 1 }
local GROUP = { leave = "out", kick = "out", promote = "rank", demote = "rank",
                join = "join", invite = "invite", leader = "leader" }

GC.KINDS = {
    join    = { cat = "members", color = "55ee55" },
    invite  = { cat = "members", color = "99ccff" },
    decline = { cat = "members", color = "aaaaaa" },
    leave   = { cat = "members", color = "ff7755" },
    kick    = { cat = "members", color = "ff4444" },
    rename  = { cat = "members", color = "ffcc66" },
    promote = { cat = "ranks",   color = "ffd100" },
    demote  = { cat = "ranks",   color = "ff9933" },
    leader  = { cat = "ranks",   color = "ff66ff" },
    level   = { cat = "levels",  color = "66ddff" },
    note    = { cat = "notes",   color = "cccccc" },
    onote   = { cat = "notes",   color = "bbaaff" },
    motd    = { cat = "notes",   color = "88ff88" },
}

---------------------------------------------------------------- helpers
local function now() return time() end
GC.Now = now

local function safe(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end
GC.Safe = safe

-- nil is fine, a secret value is not
local function plain(v)
    return not (issecretvalue and issecretvalue(v))
end
GC.Plain = plain

function GC.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ddffGuild Chronicle|r: " .. tostring(msg))
end

function GC.Short(name)
    if type(name) ~= "string" then return nil end
    return (name:gsub("%-[^%s%-]+$", ""))
end

function GC.Key(name)
    local s = GC.Short(name)
    return s and s:lower()
end

-- Turn a GlobalStrings format ("%s has promoted %s to %s.") into a Lua pattern.
function GC.Pattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local p = fmt:gsub("%%%d%$", "%%")
    p = p:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    p = p:gsub("%%s", "(.+)")
    p = p:gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end

function GC.AgoSeconds(y, m, d, h)
    return ((((tonumber(y) or 0) * 365 + (tonumber(m) or 0) * 30 + (tonumber(d) or 0)) * 24)
            + (tonumber(h) or 0)) * 3600
end

function GC.Ago(t)
    if not t then return "?" end
    local s = now() - t
    if s < 60 then return "just now" end
    if s < 3600 then return math.floor(s / 60) .. "m ago" end
    if s < 86400 then return math.floor(s / 3600) .. "h ago" end
    if s < 86400 * 45 then return math.floor(s / 86400) .. "d ago" end
    return date("%d %b %Y", t)
end

function GC.Stamp(t)
    if not t then return "?" end
    return date("%d %b %Y %H:%M", t)
end

function GC.Num(v)
    v = tonumber(v) or 0
    v = math.floor(v * 10 + 0.5) / 10
    if v == math.floor(v) then return tostring(math.floor(v)) end
    return string.format("%.1f", v)
end

function GC.ClassColor(file)
    local c
    if file and C_ClassColor and C_ClassColor.GetClassColor then c = C_ClassColor.GetClassColor(file) end
    if not c and file and RAID_CLASS_COLORS then c = RAID_CLASS_COLORS[file] end
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

---------------------------------------------------------------- data
function GC.Init()
    GuildChronicleDB = GuildChronicleDB or {}
    local db = GuildChronicleDB
    db.settings = db.settings or {}
    for k, v in pairs(GC.DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    db.settings.minimap = type(db.settings.minimap) == "table" and db.settings.minimap or { hide = false }      -- LibDBIcon's format
    db.guilds = db.guilds or {}
    GC.db = db
    return db
end

function GC.S() return (GC.db or GC.Init()).settings end

function GC.GuildName()
    if not IsInGuild or not IsInGuild() then return nil end
    local name = GetGuildInfo("player")
    if not safe(name) or name == "" then return nil end
    return name
end

function GC.Guild(name)
    name = name or GC.GuildName()
    if not name then return nil end
    local db = GC.db or GC.Init()
    local g = db.guilds[name]
    if not g then
        g = { log = {}, since = now() }
        db.guilds[name] = g
    end
    g.loot = g.loot or { points = {}, hist = {}, drops = {}, nextId = 1, class = {} }
    g.loot.class = g.loot.class or {}
    return g, name
end

---------------------------------------------------------------- activity log
local function merge(o, e)
    if (SRC_RANK[e.src] or 0) > (SRC_RANK[o.src] or 0) then
        o.t, o.lo, o.hi, o.src = e.t, e.lo, e.hi, e.src
        if GROUP[e.k] == "rank" then o.k = e.k end
        if e.to then o.to = e.to end
    end
    if e.k == "kick" then o.k = "kick" end
    o.by = o.by or e.by
    o.to = o.to or e.to
    o.from = o.from or e.from
end

-- Add an event; merges with an earlier record of the same event from another
-- source (chat / guild event log / roster scan). Returns entry, isNew.
function GC.Add(e, g)
    g = g or GC.Guild()
    if not g or not e or not e.k then return nil, false end
    e.t = e.t or now()
    e.src = e.src or "chat"
    e.lo = e.lo or (e.t - 120)
    e.hi = e.hi or (e.t + 120)
    local grp = GROUP[e.k]
    if grp and e.who then
        local key = GC.Key(e.who)
        local log = g.log
        for i = #log, math.max(1, #log - 400), -1 do
            local o = log[i]
            if GROUP[o.k] == grp and o.who and GC.Key(o.who) == key
               and (o.lo or o.t) <= e.hi and e.lo <= (o.hi or o.t) then
                merge(o, e)
                return o, false
            end
        end
    end
    if e.k == "motd" then
        for i = #g.log, math.max(1, #g.log - 50), -1 do
            local o = g.log[i]
            if o.k == "motd" then
                if o.to == e.to then return o, false end
                break
            end
        end
    end
    local log = g.log
    log[#log + 1] = e
    local max = GC.S().maxLog or 3000
    while #log > max do table.remove(log, 1) end
    if GC.OnNew then GC.OnNew(e) end
    return e, true
end

function GC.Describe(e)
    local who, by, k = e.who or "Someone", e.by, e.k
    local function byText() return by and (" by " .. by) or "" end
    if k == "join" then
        return who .. " joined the guild" .. (by and (" (invited by " .. by .. ")") or "")
    elseif k == "invite" then
        return (by or "Someone") .. " invited " .. who
    elseif k == "decline" then
        return who .. " declined a guild invite"
    elseif k == "leave" then
        return who .. " left the guild"
    elseif k == "kick" then
        return who .. " was removed from the guild" .. byText()
    elseif k == "rename" then
        return (e.from or "?") .. " is now called " .. who
    elseif k == "promote" or k == "demote" then
        local s = who .. " was " .. (k == "promote" and "promoted" or "demoted")
        if e.from and e.to then s = s .. " from " .. e.from .. " to " .. e.to
        elseif e.to then s = s .. " to " .. e.to end
        return s .. byText()
    elseif k == "leader" then
        return who .. " is now Guild Master" .. (by and (" (handed over by " .. by .. ")") or "")
    elseif k == "level" then
        return who .. " reached level " .. tostring(e.lvl)
    elseif k == "note" then
        return who .. "'s public note: \"" .. (e.to or "") .. "\""
    elseif k == "onote" then
        return who .. "'s officer note: \"" .. (e.to or "") .. "\""
    elseif k == "craft" then
        return who .. " was named " .. (e.to or "guild crafter") .. byText()
    elseif k == "craftoff" then
        return who .. " is no longer " .. (e.to or "guild crafter") .. byText()
    elseif k == "motd" then
        return "Message of the day: \"" .. (e.to or "") .. "\""
    end
    return who .. " " .. tostring(k)
end

---------------------------------------------------------------- chat
GC.SYS = {
    { "ERR_GUILD_JOIN_S",            function(a) return { k = "join", who = a } end },
    { "ERR_GUILD_LEAVE_S",           function(a) return { k = "leave", who = a } end },
    { "ERR_GUILD_REMOVE_SS",         function(a, b) return { k = "kick", who = a, by = b } end },
    { "ERR_GUILD_PROMOTE_SSS",       function(a, b, c) return { k = "promote", by = a, who = b, to = c } end },
    { "ERR_GUILD_DEMOTE_SSS",        function(a, b, c) return { k = "demote", by = a, who = b, to = c } end },
    { "ERR_GUILD_LEADER_CHANGED_SS", function(a, b) return { k = "leader", by = a, who = b } end },
    { "ERR_GUILD_INVITE_S",          function(a) return { k = "invite", who = a, by = GC.Me() } end },
    { "ERR_GUILD_DECLINE_S",         function(a) return { k = "decline", who = a } end },
}

-- Forever has no realms: names are "First Surname", and the unit APIs return the two halves separately.
function GC.UnitFull(unit)
    local get = UnitNameUnmodified or UnitName
    if not get then return nil end
    local first, surname = get(unit)
    if not safe(first) or type(first) ~= "string" or first == "" then return nil end
    if safe(surname) and type(surname) == "string" and surname ~= "" and not first:find(" ", 1, true) then
        return first .. " " .. surname
    end
    return first
end

function GC.Me()
    return GC.UnitFull("player")
end

function GC.ParseSystem(msg)
    if not safe(msg) or type(msg) ~= "string" then return nil end
    for _, rule in ipairs(GC.SYS) do
        local fmt = _G[rule[1]]
        local pat = GC.Pattern(fmt)
        if pat then
            local a, b, c = msg:match(pat)
            if a then
                local e = rule[2](a, b, c)
                e.who = GC.Short(e.who)
                e.by = GC.Short(e.by)
                return e
            end
        end
    end
end

function GC.OnSystem(msg)
    local e = GC.ParseSystem(msg)
    if e then
        e.src = "chat"
        GC.Add(e)
        if e.k ~= "invite" and e.k ~= "decline" then GC.RequestRoster() end
        if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    end
end

function GC.OnMOTD(motd)
    local g = GC.Guild()
    if not g or not safe(motd) or type(motd) ~= "string" then return end
    if g.motd ~= nil and motd ~= g.motd and motd ~= "" then
        GC.Add({ k = "motd", to = motd, src = "chat" }, g)
    end
    g.motd = motd
end

---------------------------------------------------------------- roster
function GC.RequestRoster()
    local req = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
    if req then pcall(req) end
end

function GC.MaxLevel()
    local m = GetMaxPlayerLevel and GetMaxPlayerLevel()
    return (safe(m) and tonumber(m)) or 60
end

-- The level worth logging when someone goes from old to new, or nil.
function GC.LevelWorth(old, new)
    old, new = tonumber(old), tonumber(new)
    if not old or not new or new <= old then return nil end
    if GC.S().levels == "all" then return new end
    local max = GC.MaxLevel()
    for l = new, old + 1, -1 do
        if l % 10 == 0 or l == max then return l end
    end
end

function GC.ReadRoster()
    if not GetNumGuildMembers or not GetGuildRosterInfo then return nil end
    local ok, total = pcall(GetNumGuildMembers)
    if not ok or not safe(total) or type(total) ~= "number" or total <= 0 then return nil end
    local t, cur, n = now(), {}, 0
    for i = 1, total do
        local r = { pcall(GetGuildRosterInfo, i) }
        local name = r[2]
        if r[1] and safe(name) and type(name) == "string" and name ~= "" then
            local guid = r[18]
            local id = (safe(guid) and type(guid) == "string" and guid ~= "" and guid) or GC.Key(name)
            local online = safe(r[10]) and r[10] and true or false
            local seen
            if online then
                seen = t
            elseif GetGuildRosterLastOnline then
                local ok2, y, mo, d, h = pcall(GetGuildRosterLastOnline, i)
                if ok2 and plain(y) and plain(mo) and plain(d) and plain(h) and (y or mo or d or h) then
                    seen = t - GC.AgoSeconds(y, mo, d, h)
                end
            end
            local function s(v) if safe(v) then return v end end
            cur[id] = { name = GC.Short(name), rank = s(r[3]), ri = s(r[4]), lvl = s(r[5]),
                        class = s(r[12]), zone = s(r[7]), note = s(r[8]), onote = s(r[9]),
                        online = online, seen = seen }
            n = n + 1
        end
    end
    if n == 0 then return nil end
    return cur, n
end

function GC.Diff(g, prev, cur, lo, t)
    local joins, outs = {}, {}
    local officer = CanViewOfficerNote and CanViewOfficerNote()
    for id, m in pairs(cur) do
        local p = prev[id]
        if not p then
            joins[#joins + 1] = m
        else
            if p.name and m.name and p.name ~= m.name then
                GC.Add({ k = "rename", who = m.name, from = p.name, src = "roster", t = t, lo = lo, hi = t }, g)
            end
            if p.ri and m.ri and p.ri ~= m.ri then
                GC.Add({ k = (m.ri < p.ri) and "promote" or "demote", who = m.name,
                         from = p.rank, to = m.rank, src = "roster", t = t, lo = lo, hi = t }, g)
            end
            local lvl = GC.LevelWorth(p.lvl, m.lvl)
            if lvl then GC.Add({ k = "level", who = m.name, lvl = lvl, src = "roster", t = t }, g) end
            if p.note ~= nil and m.note ~= nil and p.note ~= m.note then
                GC.Add({ k = "note", who = m.name, from = p.note, to = m.note, src = "roster", t = t }, g)
            end
            if officer and p.onote ~= nil and m.onote ~= nil and p.onote ~= m.onote then
                GC.Add({ k = "onote", who = m.name, from = p.onote, to = m.onote, src = "roster", t = t }, g)
            end
        end
    end
    for id, p in pairs(prev) do
        if not cur[id] then outs[#outs + 1] = p end
    end
    -- A half-loaded roster looks like mass joins/leaves: ignore those.
    local base = 0
    for _ in pairs(prev) do base = base + 1 end
    local limit = math.max(5, math.floor(base * 0.25))
    if #joins <= limit then
        for _, m in ipairs(joins) do
            GC.Add({ k = "join", who = m.name, src = "roster", t = t, lo = lo, hi = t }, g)
        end
    end
    if #outs <= limit then
        for _, p in ipairs(outs) do
            GC.Add({ k = "leave", who = p.name, src = "roster", t = t, lo = lo, hi = t }, g)
        end
    end
end

function GC.ScanRoster()
    local g = GC.Guild()
    if not g then return end
    local cur, n = GC.ReadRoster()
    if not cur then return end
    local t = now()
    local prev = g.roster
    local prevCount = 0
    if prev then for _ in pairs(prev) do prevCount = prevCount + 1 end end
    if prevCount > 0 and n < prevCount * 0.75 then
        -- Partial roster: only refresh what we can see.
        for id, m in pairs(cur) do
            local p = prev[id]
            if p then
                p.online, p.zone = m.online, m.zone
                if m.seen and (not p.seen or m.seen > p.seen) then p.seen = m.seen end
            end
        end
        return
    end
    if prevCount > 0 then GC.Diff(g, prev, cur, g.lastScan or t, t) end
    if GC.ForgetLinks then GC.ForgetLinks() end
    if GC.OnScan then GC.OnScan(g, prevCount > 0 and prev or nil, cur, t) end
    for id, m in pairs(cur) do
        local p = prev and prev[id]
        if p then
            m.first = p.first
            if p.seen and (not m.seen or p.seen > m.seen) then m.seen = p.seen end
        elseif prevCount > 0 then
            m.first = t
        end
    end
    g.roster = cur
    g.lastScan = t
    if GetGuildRosterMOTD then
        local ok, motd = pcall(GetGuildRosterMOTD)
        if ok then GC.OnMOTD(motd) end
    end
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
end

-- First join date we know of for a member.
function GC.JoinedAt(g, name)
    local key = GC.Key(name)
    for i = #g.log, 1, -1 do
        local e = g.log[i]
        if e.k == "join" and GC.Key(e.who) == key then return e.t end
    end
end

---------------------------------------------------------------- guild event log
local LOGKIND = { invite = "invite", join = "join", promote = "promote", demote = "demote",
                  remove = "kick", quit = "leave" }

function GC.ReadEventLog()
    if not GetNumGuildEvents or not GetGuildEventInfo then return 0 end
    local g = GC.Guild()
    if not g then return 0 end
    local ok, count = pcall(GetNumGuildEvents)
    if not ok or not safe(count) or type(count) ~= "number" then return 0 end
    local t, added = now(), 0
    for i = 1, math.min(count, 200) do
        local good, kind, p1, p2, rank, y, mo, d, h = pcall(GetGuildEventInfo, i)
        if good and safe(kind) and LOGKIND[kind] and plain(p1) and plain(p2) and plain(rank)
           and plain(y) and plain(mo) and plain(d) and plain(h) then
            local when, slack
            if type(y) == "number" and y >= 1900 then
                when = time({ year = y, month = mo or 1, day = d or 1, hour = h or 0 })
                slack = 3 * 3600
            else
                local ago = GC.AgoSeconds(y, mo, d, h)
                when = t - ago
                slack = (ago < 86400) and (2 * 3600) or (36 * 3600)
            end
            local e = { k = LOGKIND[kind], t = when, lo = when - slack, hi = when + slack, src = "log" }
            if kind == "join" or kind == "quit" then
                e.who = GC.Short(p1)
            else
                e.by, e.who = GC.Short(p1), GC.Short(p2)
            end
            if (kind == "promote" or kind == "demote") then
                if type(rank) == "string" and rank ~= "" then
                    e.to = rank
                elseif type(rank) == "number" and GuildControlGetRankName then
                    local ok3, rn = pcall(GuildControlGetRankName, rank + 1)
                    if ok3 and safe(rn) and rn ~= "" then e.to = rn end
                end
            end
            if e.who then
                local _, new = GC.Add(e, g)
                if new then added = added + 1 end
            end
        end
    end
    if added > 0 and GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    return added
end

function GC.RequestEventLog()
    if QueryGuildEventLog then pcall(QueryGuildEventLog) end
    if C_Timer then C_Timer.After(2, GC.ReadEventLog) end
end

---------------------------------------------------------------- login summary
GC.pending = nil
function GC.OnNew(e)
    if GC.pending and e.src ~= "chat" then
        GC.pending[#GC.pending + 1] = e
    end
end

function GC.Summary(list)
    local counts, names = {}, {}
    for _, e in ipairs(list) do
        counts[e.k] = (counts[e.k] or 0) + 1
        if e.k ~= "level" and e.k ~= "note" and e.k ~= "onote" and #names < 4 then
            names[#names + 1] = GC.Describe(e)
        end
    end
    if #list == 0 then return nil end
    local parts = {}
    local order = { "join", "leave", "kick", "promote", "demote", "leader", "rename", "level", "note", "onote", "motd" }
    local words = { join = "joined", leave = "left", kick = "removed", promote = "promoted", demote = "demoted",
                    leader = "new Guild Master", rename = "renamed", level = "level-ups", note = "note changes",
                    onote = "officer note changes", motd = "new MOTD" }
    for _, k in ipairs(order) do
        if counts[k] then parts[#parts + 1] = counts[k] .. " " .. words[k] end
    end
    if #parts == 0 then return nil end
    return "While you were away: " .. table.concat(parts, ", ") .. ".", names
end

function GC.FlushSummary()
    local list = GC.pending
    GC.pending = nil
    if not list or not GC.S().loginSummary then return end
    local line, names = GC.Summary(list)
    if not line then return end
    GC.Print(line .. " |cffaaaaaa(/gch to see it all)|r")
    for _, n in ipairs(names) do GC.Print("  " .. n) end
end

---------------------------------------------------------------- raid points / loot
function GC.Loot()
    local g = GC.Guild()
    return g and g.loot
end

local QUALITY_HEX = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3,
                      ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }

function GC.Quality(link)
    if type(link) ~= "string" then return nil end
    local q = link:match("|cnIQ(%d):")
    if q then return tonumber(q) end
    local hex = link:match("|c%x%x(%x%x%x%x%x%x)")
    if hex and QUALITY_HEX[hex:lower()] then return QUALITY_HEX[hex:lower()] end
    if C_Item and C_Item.GetItemQualityByID then
        local ok, qq = pcall(C_Item.GetItemQualityByID, link)
        if ok and safe(qq) and qq then return qq end
    end
    if GetItemInfo then
        local ok, _, _, qq = pcall(GetItemInfo, link)
        if ok and safe(qq) then return qq end
    end
end

GC.LOOT = {
    { "LOOT_ITEM_SELF_MULTIPLE", true },
    { "LOOT_ITEM_SELF", true },
    { "LOOT_ITEM_MULTIPLE", false },
    { "LOOT_ITEM", false },
}

function GC.ParseLoot(msg)
    if not safe(msg) or type(msg) ~= "string" then return nil end
    for _, rule in ipairs(GC.LOOT) do
        local pat = GC.Pattern(_G[rule[1]])
        if pat then
            local a, b = msg:match(pat)
            if a then
                if rule[2] then return GC.Me(), a end
                return GC.Short(a), b
            end
        end
    end
end

function GC.OnLoot(msg)
    if not GC.S().pageLoot or not (IsInRaid and IsInRaid()) then return end
    local who, link = GC.ParseLoot(msg)
    if not who or not link then return end
    local q = GC.Quality(link)
    if not q or q < (GC.S().minQuality or 4) then return end
    local L = GC.Loot()
    if not L then return end
    local zone = GetRealZoneText and GetRealZoneText()
    L.drops[#L.drops + 1] = { id = L.nextId, t = now(), who = who, link = link, zone = safe(zone) and zone or nil }
    L.nextId = L.nextId + 1
    while #L.drops > 500 do table.remove(L.drops, 1) end
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
end

function GC.GroupNames()
    local names = {}
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local L = GC.Loot()
    if IsInRaid and IsInRaid() then
        for i = 1, n do
            local name, _, _, _, _, classFile = GetRaidRosterInfo(i)
            if safe(name) and name then
                names[#names + 1] = GC.Short(name)
                if L and safe(classFile) then L.class[GC.Short(name)] = classFile end
            end
        end
    else
        local me = GC.Me()
        if me then names[#names + 1] = me end
        for i = 1, math.max(0, n - 1) do
            local name = GC.UnitFull("party" .. i)
            if name then names[#names + 1] = GC.Short(name) end
        end
    end
    return names
end

local function addHist(L, h)
    h.t = now()
    L.hist[#L.hist + 1] = h
    while #L.hist > 1000 do table.remove(L.hist, 1) end
    return h
end

function GC.Award(names, amount, reason, kind)
    local L = GC.Loot()
    amount = tonumber(amount)
    if not L or not amount or amount == 0 or not names or #names == 0 then return nil end
    local deltas, count = {}, 0
    for _, n in ipairs(names) do
        n = GC.Short(n)
        if n and not deltas[n] then
            L.points[n] = (L.points[n] or 0) + amount
            deltas[n] = amount
            count = count + 1
        end
    end
    local h = addHist(L, { kind = kind or (amount > 0 and "award" or "deduct"), deltas = deltas,
                           amount = amount, count = count, reason = reason ~= "" and reason or nil })
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    return h
end

function GC.FindDrop(id)
    local L = GC.Loot()
    if not L then return nil end
    for _, d in ipairs(L.drops) do if d.id == id then return d end end
end

function GC.Charge(id, cost)
    local d = GC.FindDrop(id)
    cost = tonumber(cost)
    if not d or not cost or cost < 0 or d.cost then return nil end
    local h = GC.Award({ d.who }, -cost, d.link, "charge")
    if not h and cost == 0 then h = addHist(GC.Loot(), { kind = "charge", deltas = {}, amount = 0, count = 1, reason = d.link }) end
    if not h then return nil end
    h.drop = id
    d.cost = cost
    if GC.S().announceCharges and IsInRaid and IsInRaid() then
        local L = GC.Loot()
        GC.Say(string.format("%s gets %s for %s %s (%s left)", d.who, d.link, GC.Num(cost),
            GC.S().label, GC.Num(L.points[d.who] or 0)))
    end
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    return h
end

function GC.Decay(pct)
    local L = GC.Loot()
    pct = tonumber(pct)
    if not L or not pct or pct <= 0 or pct > 100 then return nil end
    local deltas = {}
    for n, p in pairs(L.points) do
        if p > 0 then
            local cut = math.floor(p * pct / 100 * 10 + 0.5) / 10
            if cut > 0 then
                L.points[n] = p - cut
                deltas[n] = -cut
            end
        end
    end
    local h = addHist(L, { kind = "decay", deltas = deltas, amount = pct, reason = pct .. "% decay" })
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    return h
end

function GC.Undo()
    local L = GC.Loot()
    if not L or #L.hist == 0 then return nil end
    local h = table.remove(L.hist)
    for n, delta in pairs(h.deltas or {}) do
        L.points[n] = (L.points[n] or 0) - delta
        if math.abs(L.points[n]) < 0.05 then L.points[n] = 0 end
    end
    if h.drop then
        local d = GC.FindDrop(h.drop)
        if d then d.cost = nil end
    end
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    return h
end

function GC.Standings()
    local L = GC.Loot()
    local list = {}
    if not L then return list end
    for n, p in pairs(L.points) do list[#list + 1] = { name = n, pts = p } end
    table.sort(list, function(a, b)
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.name < b.name
    end)
    return list
end

function GC.DescribeHist(h)
    local label = GC.S().label
    if h.kind == "decay" then return "Decay " .. GC.Num(h.amount) .. "% applied" end
    if h.kind == "charge" then
        local who = next(h.deltas or {}) or "?"
        return who .. " paid " .. GC.Num(-(h.amount or 0)) .. " " .. label .. " for " .. (h.reason or "an item")
    end
    local who
    if h.count == 1 then who = next(h.deltas) else who = h.count .. " players" end
    local verb = (h.amount or 0) >= 0 and ("+" .. GC.Num(h.amount)) or GC.Num(h.amount)
    return verb .. " " .. label .. " to " .. tostring(who) .. (h.reason and (" (" .. h.reason .. ")") or "")
end

function GC.Channel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

function GC.Say(text)
    local ch = GC.Channel()
    local locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
    if ch and not locked and SendChatMessage then
        SendChatMessage(text, ch)
    else
        GC.Print(text)
    end
end

function GC.AnnounceLines()
    local list = GC.Standings()
    local label = GC.S().label
    local lines, cur = {}, label .. " standings:"
    for i = 1, math.min(#list, GC.S().announceCount or 10) do
        local part = " " .. i .. ". " .. list[i].name .. " " .. GC.Num(list[i].pts)
        if #cur + #part > 240 then
            lines[#lines + 1] = cur
            cur = label .. " (cont):"
        end
        cur = cur .. part .. (i < math.min(#list, GC.S().announceCount or 10) and "," or "")
    end
    if #list == 0 then cur = cur .. " nobody has any yet." end
    lines[#lines + 1] = cur
    return lines
end

function GC.Announce()
    for _, l in ipairs(GC.AnnounceLines()) do GC.Say(l) end
end

function GC.ExportText()
    local out = {}
    for _, s in ipairs(GC.Standings()) do out[#out + 1] = s.name .. "," .. GC.Num(s.pts) end
    return table.concat(out, "\n")
end

---------------------------------------------------------------- events
local f = CreateFrame("Frame")
GC.events = f
local scanQueued = false
local function queueScan()
    if scanQueued then return end
    scanQueued = true
    C_Timer.After(1, function() scanQueued = false; GC.ScanRoster() end)
end
GC.QueueScan = queueScan

local function heartbeat()
    if GC.GuildName() then GC.RequestRoster() end
    C_Timer.After(300, heartbeat)
end

f:SetScript("OnEvent", function(_, event, a1)
    if event == "PLAYER_LOGIN" then
        GC.Init()
        GC.pending = {}
        C_Timer.After(4, function() GC.RequestRoster(); GC.RequestEventLog() end)
        C_Timer.After(40, GC.FlushSummary)
        C_Timer.After(300, heartbeat)
    elseif event == "GUILD_ROSTER_UPDATE" then
        queueScan()
    elseif event == "GUILD_EVENT_LOG_UPDATE" then
        GC.ReadEventLog()
    elseif event == "CHAT_MSG_SYSTEM" then
        GC.OnSystem(a1)
    elseif event == "GUILD_MOTD" then
        GC.OnMOTD(a1)
    elseif event == "CHAT_MSG_LOOT" then
        GC.OnLoot(a1)
    elseif event == "PLAYER_GUILD_UPDATE" then
        GC.RequestRoster()
        if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    end
end)
for _, e in ipairs({ "PLAYER_LOGIN", "GUILD_ROSTER_UPDATE", "GUILD_EVENT_LOG_UPDATE",
                     "CHAT_MSG_SYSTEM", "GUILD_MOTD", "CHAT_MSG_LOOT", "PLAYER_GUILD_UPDATE" }) do
    f:RegisterEvent(e)
end

---------------------------------------------------------------- slash
SLASH_GUILDCHRONICLE1 = "/gch"
SLASH_GUILDCHRONICLE2 = "/chronicle"
SlashCmdList.GUILDCHRONICLE = function(msg)
    msg = msg or ""
    local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    local S = GC.S()
    if cmd == "" or cmd == "show" then
        if GC.UI then GC.UI.Open() end
    elseif cmd == "roster" or cmd == "members" then
        if GC.UI then GC.UI.Open("members") end
    elseif cmd == "label" and rest ~= "" then
        if GC.SetLabel then GC.SetLabel(rest) end
    elseif cmd == "quality" and tonumber(rest) then
        S.minQuality = math.max(0, math.min(5, tonumber(rest)))
        GC.Print("Recording raid loot of quality " .. S.minQuality .. " and up (3 = rare, 4 = epic).")
    elseif cmd == "levels" and (rest == "all" or rest == "milestones") then
        S.levels = rest; GC.Print("Level-ups logged: " .. rest .. ".")
    elseif cmd == "summary" and (rest == "on" or rest == "off") then
        S.loginSummary = (rest == "on"); GC.Print("Login summary " .. rest .. ".")
    elseif cmd == "charges" and (rest == "on" or rest == "off") then
        S.announceCharges = (rest == "on"); GC.Print("Announcing charged loot to the raid: " .. rest .. ".")
    elseif cmd == "names" and (rest == "on" or rest == "off") then
        S.chatMains = (rest == "on"); GC.Print("Main's name after alts in chat: " .. rest .. ".")
    elseif cmd == "playstyles" and (rest == "on" or rest == "off") then
        S.playStyles = (rest == "on"); GC.Print("Preferred Play Styles tab in the guild window: " .. rest .. ".")
        if CommunitiesFrame and CommunitiesFrame:IsShown() then GC.Print("Reopen the guild window to see the change.") end
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        if GC.OpenSettings then GC.OpenSettings() else GC.Print("Please close the game completely and start it again to get the settings page.") end
    elseif cmd == "minimap" and (rest == "on" or rest == "off") then
        if GC.SetSetting then GC.SetSetting("minimap", rest == "on") end
    elseif cmd == "want" or cmd == "unwant" then
        if GC.Want then GC.Want(rest ~= "" and rest or GC.UnitFull("target"), cmd == "want") end
    elseif cmd == "bounties" or cmd == "enemies" or cmd == "hunt" then
        if GC.UI then GC.UI.Open("hunt") end
    elseif cmd == "scan" then
        GC.RequestRoster(); GC.RequestEventLog(); GC.Print("Checking the roster and guild log...")
    else
        GC.Print("/gch - open | /gch settings | /gch bounties | /gch want <name> | /gch unwant <name> | /gch roster | /gch minimap on|off | /gch label <name> | /gch quality <0-5> | /gch levels all|milestones | "
            .. "/gch summary on|off | /gch charges on|off | /gch names on|off | /gch playstyles on|off | /gch scan")
    end
end

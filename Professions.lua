-- Who knows which profession, and who the guild's chosen crafters are.
-- Three sources, newest first: guildmates running this addon, the game's own guild list, and the Armoury
-- (GuildChronicle_Armoury\Data.lua, written by tools/armoury.py because addons can't reach the internet).
-- The Armoury also arrives through the guild's shared database, for officers who use Guild Recruiter's Connect
-- (GuildSync_Data\Data.lua). One officer with either is enough: it is passed on to every guildmate with the addon.
local GC = GuildChronicle
local PREFIX = "GuildChron1"

GC.PROFS = {
    { id = 171, name = "Alchemy",        title = "Guild Alchemist",     icon = "Trade_Alchemy" },
    { id = 164, name = "Blacksmithing",  title = "Guild Blacksmith",    icon = "Trade_BlackSmithing" },
    { id = 333, name = "Enchanting",     title = "Guild Enchanter",     icon = "Trade_Engraving" },
    { id = 202, name = "Engineering",    title = "Guild Engineer",      icon = "Trade_Engineering" },
    { id = 182, name = "Herbalism",      title = "Guild Herbalist",     icon = "Spell_Nature_NatureTouchGrow" },
    { id = 165, name = "Leatherworking", title = "Guild Leatherworker", icon = "INV_Misc_ArmorKit_17" },
    { id = 186, name = "Mining",         title = "Guild Miner",         icon = "Trade_Mining" },
    { id = 393, name = "Skinning",       title = "Guild Skinner",       icon = "INV_Misc_Pelt_Wolf_01" },
    { id = 197, name = "Tailoring",      title = "Guild Tailor",        icon = "Trade_Tailoring" },
    { id = 185, name = "Cooking",        title = "Guild Cook",          icon = "INV_Misc_Food_15", second = true },
    { id = 356, name = "Fishing",        title = "Guild Fisher",        icon = "Trade_Fishing", second = true },
    { id = 129, name = "First Aid",      title = "Guild Medic",         icon = "Spell_Holy_SealOfSacrifice", second = true },
}
local BY_ID, BY_NAME = {}, {}
for _, p in ipairs(GC.PROFS) do BY_ID[p.id] = p; BY_NAME[p.name:lower()] = p end
function GC.Prof(id) return BY_ID[id] end

GC.KINDS.craft    = { cat = "ranks", color = "ffd100" }
GC.KINDS.craftoff = { cat = "ranks", color = "ff9933" }

local function num(v) return GC.Safe(v) and tonumber(v) or nil end
local function str(v) return GC.Safe(v) and type(v) == "string" and v ~= "" and v or nil end
local function refresh() if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end end

-- One known profession: { id, r = rank, m = max rank, s = specialization }. Unknown professions are skipped.
local function entry(id, name, r, m, s)
    local p = BY_ID[num(id) or 0] or BY_NAME[(str(name) or ""):lower()]
    return p and { id = p.id, r = num(r), m = num(m), s = str(s) } or nil
end

local function store(g)
    g.profs = g.profs or {}      -- [member id] = { game = {...}, addon = {...}, relay = {...} }
    g.crafters = g.crafters or {}  -- [profession id] = { id = member id or nil, name =, t =, by = }
    return g.profs, g.crafters
end

---------------------------------------------------------------- source 1: the game's guild list
local lastRead = 0
function GC.ReadGuildProfs(g, roster, t)
    local C = C_Club
    if not C or not C.GetGuildClubId or not C.GetClubMembers or not C.GetMemberInfo then return end
    if t - lastRead < 60 and t >= lastRead then return end
    local ok, club = pcall(C.GetGuildClubId)
    if not ok or not GC.Safe(club) then return end
    local ok2, ids = pcall(C.GetClubMembers, club)
    if not ok2 or not GC.Safe(ids) or type(ids) ~= "table" then return end
    lastRead = t
    local profs = store(g)
    for _, mid in ipairs(ids) do
        local ok3, i = pcall(C.GetMemberInfo, club, mid)
        local guid = ok3 and GC.Safe(i) and type(i) == "table" and str(i.guid)
        local m = guid and roster[guid]
        if m then
            local list = {}
            list[#list + 1] = entry(i.profession1ID, i.profession1Name, i.profession1Rank)
            list[#list + 1] = entry(i.profession2ID, i.profession2Name, i.profession2Rank)
            if #list > 0 then
                profs[guid] = profs[guid] or {}
                profs[guid].game = { t = m.online and t or m.seen or t, list = list }
            end
        end
    end
end

-- Runs with every full roster scan. People who left are forgotten.
local before = GC.OnScan
function GC.OnScan(g, prev, cur, t)
    if before then before(g, prev, cur, t) end
    local profs = store(g)
    for id in pairs(profs) do if not cur[id] then profs[id] = nil end end
    GC.ReadGuildProfs(g, cur, t)
end

---------------------------------------------------------------- source 2: yourself, and guildmates with the addon
function GC.MyProfs()
    if not GetProfessions or not GetProfessionInfo then return nil end
    local p1, p2, _, fish, cook, aid = GetProfessions()
    local function read(list, index)
        if not GC.Safe(index) or not index then return end
        local name, _, r, m, _, _, line = GetProfessionInfo(index)
        list[#list + 1] = entry(line, name, r, m)
    end
    local list, sec = {}, {}
    read(list, p1); read(list, p2)
    read(sec, fish); read(sec, cook); read(sec, aid)
    return list, sec
end

function GC.FindMember(g, name)
    local key = GC.Key(name)
    for id, m in pairs(g.roster or {}) do if GC.Key(m.name) == key then return id, m end end
end

local function setAddon(g, id, list, sec)
    local profs = store(g)
    profs[id] = profs[id] or {}
    profs[id].addon = { t = GC.Now(), list = list, sec = sec }
end

---------------------------------------------------------------- source 3: the Armoury file
local readList
-- The shared database's rows for this guild: fn(app, kind, key, time, data)
local function eachShared(fn)
    local d = GuildSyncData
    if type(d) ~= "table" or type(d.rows) ~= "table" or not d.guild or d.guild ~= GC.GuildName() then return end
    for _, row in ipairs(d.rows) do
        local app, kind, key, t, rest = tostring(row):match("^(%a+);(%a+);([^;]*);(%d+);(.*)$")
        if app then fn(app, kind, key, tonumber(t), rest) end
    end
end

GC.EachShared = eachShared

local arm, armFor, armOf, armShared
local function fromFile(name)
    local data, shared = GuildChronicleArmoury, GuildSyncData
    local guild = GC.GuildName()
    if not guild then return nil end
    if not arm or armOf ~= data or armFor ~= guild or armShared ~= shared then
        arm, armOf, armFor, armShared = {}, data, guild, shared
        eachShared(function(app, _, key, at, rest)
            if app ~= "prof" then return end
            local _, seen, list, sec, ilvl, spec, stats = strsplit("~", rest)
            if not stats then return end
            local lines = {}
            for l in stats:gmatch("[^;]+") do lines[#lines + 1] = l end
            arm[GC.Key(key)] = { t = tonumber(seen) or at, at = at, list = readList(list), sec = readList(sec),
                                 ilvl = tonumber(ilvl), spec = spec ~= "" and spec or nil, stats = lines }
        end)
        for n, c in pairs(type(data) == "table" and type(data.guilds) == "table" and data.guilds[guild] or {}) do
            c.at = c.at or data.t or 0      -- when this row last changed
            local k = GC.Key(n)
            if not arm[k] or c.at > arm[k].at then arm[k] = c end
        end
    end
    return arm[GC.Key(name)]
end

-- Your own file or what an officer passed on, whichever is newer.
function GC.Armoury(g, id, name)
    local own = fromFile(name)
    local r = g and g.profs and g.profs[id] and g.profs[id].relay
    if own and r then return r.at > own.at and r or own end
    return own or r
end

-- The newest change we have: others only need to send what came after it.
local function newest(g)
    local at = 0
    for id, m in pairs(g.roster or {}) do
        local a = GC.Armoury(g, id, m.name)
        if a and a.at > at then at = a.at end
    end
    return at
end

function GC.ArmouryTime(g)
    local d, s = GuildChronicleArmoury, GuildSyncData
    local t = math.max(type(d) == "table" and tonumber(d.t) or 0, g and newest(g) or 0,
        type(s) == "table" and s.guild == GC.GuildName() and tonumber(s.t) or 0)
    return t > 0 and t or nil
end

---------------------------------------------------------------- the best of all three
local SRC = { addon = "their own copy of Guild Chronicle", game = "the guild list", armoury = "the Armoury" }
GC.PROF_SRC = SRC

-- Returns { list = primaries, sec = secondaries, t =, src = }, or nil when nothing is known.
function GC.ProfsOf(g, id, name)
    local p = g and g.profs and g.profs[id] or {}
    local a = GC.Armoury(g, id, name)
    local c = {}
    if p.addon then c[#c + 1] = { t = p.addon.t, list = p.addon.list, sec = p.addon.sec, src = "addon" } end
    -- The game's list is right about which professions someone has, but Forever gives every rank as 1.
    if p.game then c[#c + 1] = { t = p.game.t, list = p.game.list, src = "game" } end
    if a and a.list then c[#c + 1] = { t = a.t, list = a.list, sec = a.sec, src = "armoury" } end
    if #c == 0 then return nil end
    for i, x in ipairs(c) do x.o = i end
    table.sort(c, function(x, y)
        if (x.t or 0) ~= (y.t or 0) then return (x.t or 0) > (y.t or 0) end
        return x.o < y.o
    end)
    local out = { t = c[1].t, src = c[1].src, list = {} }
    for _, e in ipairs(c[1].list) do
        local n = { id = e.id, r = e.r, m = e.m, s = e.s }
        if c[1].src == "game" and (n.r or 0) <= 1 then n.r = nil end
        -- what the guild list lacks (rank, maximum, specialization) comes from the next newest source
        for i = 2, #c do
            for _, o in ipairs(c[i].list) do
                if o.id == n.id then
                    if not n.r and not (c[i].src == "game" and (o.r or 0) <= 1) then
                        n.r = o.r
                        if o.r then out.t, out.src = c[i].t, c[i].src end      -- the tooltip names where the level is from
                    end
                    if not n.m and o.m and (not n.r or o.m >= n.r) then n.m = o.m end
                    n.s = n.s or o.s
                end
            end
        end
        out.list[#out.list + 1] = n
    end
    for _, x in ipairs(c) do if x.sec then out.sec = x.sec break end end
    return out
end

---------------------------------------------------------------- the guild's crafters
-- Guild Master, anyone in a rank called officer, or any rank that can use officer chat.
function GC.OfficerRank(rank, index)
    if not GC.Safe(index) then return false end
    if index == 0 then return true end
    if (str(rank) or ""):lower():find("officer", 1, true) then return true end
    if type(index) == "number" and C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags then
        local ok, f = pcall(C_GuildInfo.GuildControlGetRankFlags, index + 1)
        if ok and type(f) == "table" and GC.Safe(f[3]) and GC.Safe(f[4]) and f[3] and f[4] then return true end
    end
    return false
end

function GC.CanDesignate()
    if not GC.GuildName() then return false end
    local _, rank, index = GetGuildInfo("player")
    return GC.OfficerRank(rank, index)
end

-- Who holds a title right now: member id and roster row. Nobody if they have left.
function GC.Crafter(g, prof)
    local c = g and g.crafters and g.crafters[prof]
    local m = c and c.id and g.roster and g.roster[c.id]
    if m then return c.id, m, c end
end

function GC.TitlesOf(g, id)
    local out = {}
    for _, p in ipairs(GC.PROFS) do if (GC.Crafter(g, p.id)) == id then out[#out + 1] = p end end
    return out
end

-- The newest decision wins on everybody's copy. Returns true if it changed anything.
local function apply(g, prof, id, name, t, by)
    local _, crafters = store(g)
    local old = crafters[prof]
    if old then
        if old.t > t then return false end
        if old.t == t and (old.id or "") >= (id or "") then return false end
    end
    crafters[prof] = { id = id, name = name, t = t, by = by }
    if id and (not old or old.id ~= id) then
        GC.Add({ k = "craft", who = name, to = BY_ID[prof].title, by = by, t = t, src = "sync" }, g)
    elseif not id and old and old.id then
        GC.Add({ k = "craftoff", who = old.name, to = BY_ID[prof].title, by = by, t = t, src = "sync" }, g)
    end
    return true
end

local push, designText

-- id = nil takes the title away.
function GC.Designate(prof, id)
    local g = GC.Guild()
    if not g or not BY_ID[prof] then return false end
    if not GC.CanDesignate() then GC.Print("Only officers can choose the guild's crafters.") return false end
    local m = id and g.roster and g.roster[id]
    if id and not m then return false end
    local _, crafters = store(g)
    -- never older than the decision it replaces, even if someone's clock runs ahead
    local t = math.max(GC.Now(), crafters[prof] and crafters[prof].t + 1 or 0)
    if not apply(g, prof, id, m and m.name, t, GC.Me()) then return false end
    push(designText(prof, crafters[prof]), "GUILD")
    refresh()
    return true
end

---------------------------------------------------------------- talking to other copies
-- K;... L;... and T;...                   kills: see Pvp.lua
-- V;... R;... W;... and S;...             enemies: see Hunt.lua
-- H;time                                 hello, tell me what you know (and Armoury news since then)
-- P;id:rank:max:spec,...;id:rank:max,... my professions; my secondary skills
-- D;prof~member id~name~time~by;...      the guild's crafters (only believed from officers)
-- A;member id~seen~changed~professions~secondary~item level~talents    one Armoury row (only believed from officers)
local out, running = {}, false
GC.outbox = out

local function pump()
    local m = table.remove(out, 1)
    if not m then running = false return end
    local r = C_ChatInfo.SendAddonMessage(PREFIX, m.text, m.chan, m.target)
    local wait = 1
    if r == 0 and m.sent then m.sent() end
    -- 3 and 8 are throttles, 11 is the chat lockdown during encounters
    if (r == 3 or r == 8 or r == 11) and (m.tries or 0) < 60 then
        m.tries = (m.tries or 0) + 1
        table.insert(out, 1, m)
        wait = 10
    end
    C_Timer.After(wait, pump)
end

function push(text, chan, target, sent)
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
    out[#out + 1] = { text = text, chan = chan, target = target, sent = sent }
    if not running then running = true; C_Timer.After(0, pump) end
end

GC.Push = push

local function clean(s) return (tostring(s or ""):gsub("[;~:,|]", "")) end

local function profText(list)
    local t = {}
    for _, e in ipairs(list or {}) do
        t[#t + 1] = table.concat({ e.id, e.r or 0, e.m or 0, clean(e.s) }, ":")
    end
    return table.concat(t, ",")
end

local function designRow(prof, c)
    return table.concat({ prof, c.id or "", clean(c.name), string.format("%d", c.t), clean(c.by) }, "~")
end
function designText(prof, c) return "D;" .. designRow(prof, c) end

local lastSent
function GC.SendProfs(chan, target, onlyIfChanged)
    local g = GC.Guild()
    local list, sec = GC.MyProfs()
    if not g or not list then return end
    local id = GC.FindMember(g, GC.Me())
    if id then setAddon(g, id, list, sec) end
    if not GC.S().shareProfs then return end
    local text = "P;" .. profText(list) .. ";" .. profText(sec)
    if onlyIfChanged and text == lastSent then return end
    if chan == "GUILD" then lastSent = text end
    push(text, chan, target)
end

function GC.SendCrafters(chan, target)
    local g = GC.Guild()
    if not g or not g.crafters or not GC.CanDesignate() then return end
    local line = "D"
    for _, p in ipairs(GC.PROFS) do
        local c = g.crafters[p.id]
        if c then
            local r = ";" .. designRow(p.id, c)
            if #line + #r > 250 then push(line, chan, target); line = "D" end
            line = line .. r
        end
    end
    if line ~= "D" then push(line, chan, target) end
end

local function armText(id, a)
    local t = { "A;" .. id, string.format("%d", a.t or 0), string.format("%d", a.at), profText(a.list), profText(a.sec),
                a.ilvl or "" }
    local s = table.concat(t, "~")
    local spec = (a.spec or ""):gsub("[;~|]", "")
    return #s + #spec < 250 and s .. "~" .. spec or s .. "~"
end

-- Oldest first, so someone who logs off halfway can carry on from the last row they got.
function GC.SendArmoury(chan, target, since, ownOnly)
    local g = GC.Guild()
    if not g or not GC.CanDesignate() then return end
    local rows = {}
    for id, m in pairs(g.roster or {}) do
        local a
        if ownOnly then a = fromFile(m.name) else a = GC.Armoury(g, id, m.name) end
        if a and a.list and a.at >= since then rows[#rows + 1] = { id = id, a = a } end
    end
    table.sort(rows, function(x, y)
        if x.a.at ~= y.a.at then return x.a.at < y.a.at end
        return x.id < y.id
    end)
    for i, x in ipairs(rows) do
        local text = armText(x.id, x.a)
        if #text <= 255 then
            push(text, chan, target, ownOnly and function() g.armSent = x.a.at + (i == #rows and 1 or 0) end)
        end
    end
end

function readList(s)
    local list = {}
    for item in (s or ""):gmatch("[^,]+") do
        local id, r, m, spec = item:match("^(%d+):(%d+):(%d+):?(.*)$")
        r, m = tonumber(r), tonumber(m)
        if id and #list < 6 and r <= 999 and m <= 999 and #spec <= 40 then
            list[#list + 1] = entry(id, nil, r, m > 0 and m or nil, spec)
        end
    end
    return list
end

local answered = {}
function GC.OnAddonMessage(prefix, text, chan, sender)
    if prefix ~= PREFIX or not str(text) or not str(sender) then return end
    if chan ~= "GUILD" and chan ~= "WHISPER" then return end
    local g = GC.Guild()
    if not g or GC.Key(sender) == GC.Key(GC.Me()) then return end
    local id, m = GC.FindMember(g, sender)
    if not m then return end
    local now = GC.Now()
    local kind, rest = text:match("^(%a);?(.*)$")
    if kind == "H" then
        if answered[id] and now - answered[id] < 60 then return end
        answered[id] = now
        -- spread the answers out so one login doesn't get them all at once
        C_Timer.After(math.random(1, 6), function()
            GC.SendProfs("WHISPER", sender)
            GC.SendCrafters("WHISPER", sender)
            GC.SendArmoury("WHISPER", sender, tonumber(rest) or 0)
            if GC.SendKills then GC.SendKills("WHISPER", sender); GC.RelayKills(sender) end
            if GC.SendHunt then GC.SendHunt("WHISPER", sender); GC.RelayHunt("WHISPER", sender) end
        end)
    elseif kind == "K" or kind == "L" or kind == "T" then
        if GC.OnKillMessage then GC.OnKillMessage(g, id, m, kind, rest) end
    elseif kind == "V" or kind == "R" or kind == "W" or kind == "S" then
        if GC.OnHuntMessage then GC.OnHuntMessage(g, id, m, kind, rest) end
    elseif kind == "A" then
        if not GC.OfficerRank(m.rank, m.ri) then return end
        local who, t, at, list, sec, ilvl, spec = rest:match("^([^~]+)~(%d+)~(%d+)~([^~]*)~([^~]*)~(%d*)~(.*)$")
        t, at = tonumber(t), tonumber(at)
        if not who or not g.roster[who] or t > now + 600 or at > now + 600 then return end
        local profs = store(g)
        profs[who] = profs[who] or {}
        local old = profs[who].relay
        if old and old.at >= at then return end
        profs[who].relay = { t = t, at = at, list = readList(list), sec = readList(sec), ilvl = tonumber(ilvl),
                             spec = spec ~= "" and #spec <= 100 and spec or nil }
        refresh()
    elseif kind == "P" then
        local a, b = rest:match("^([^;]*);?(.*)$")
        setAddon(g, id, readList(a), readList(b))
        refresh()
    elseif kind == "D" then
        if not GC.OfficerRank(m.rank, m.ri) then return end
        for item in rest:gmatch("[^;]+") do
            local prof, who, name, t, by = item:match("^(%d+)~([^~]*)~([^~]*)~(%d+)~(.*)$")
            prof, t = tonumber(prof), tonumber(t)
            if prof and BY_ID[prof] and #who <= 60 and #name <= 60 and #by <= 60 and t <= now + 600 then
                apply(g, prof, who ~= "" and who or nil, name ~= "" and name or nil, t, by ~= "" and by or GC.Short(sender))
            end
        end
        refresh()
    end
end

---------------------------------------------------------------- the shared database: guild crafters
function GC.ImportCrafters(g)
    eachShared(function(app, _, key, t, rest)
        local prof = tonumber(key)
        if app ~= "title" or not prof or not BY_ID[prof] or t > GC.Now() + 600 then return end
        local who, name, by = strsplit("~", rest)
        if by then apply(g, prof, who ~= "" and who or nil, name ~= "" and name or nil, t, by) end
    end)
end

-- What the database doesn't have yet, saved at logout for Connect to pick up.
function GC.ExportCrafters()
    GuildChronicleOut = nil
    local guild = GC.officerOf
    local g = guild and GC.db and GC.db.guilds[guild]
    if not g or not g.crafters or type(GuildSyncData) ~= "table" then return end
    local have, out = {}, {}
    eachShared(function(app, _, key, t) if app == "title" then have[tonumber(key)] = t end end)
    for prof, c in pairs(g.crafters) do
        if c.t > (have[prof] or -1) then
            out[#out + 1] = string.format("GS1;%s;title;T;%d;%d;%s~%s~%s", guild, prof, c.t, clean(c.id), clean(c.name), clean(c.by))
        end
    end
    GuildChronicleOut = out
end

---------------------------------------------------------------- events
local greeted, tries = nil, 0
-- Needs the guild name and roster, which arrive a little after logging in.
local function hello()
    local g, name = GC.Guild()
    if not g or not g.roster or not GC.FindMember(g, GC.Me()) then
        tries = tries + 1
        if tries < 10 then C_Timer.After(15, hello) end
        return
    end
    if greeted == name then return end
    greeted = name
    GC.ImportCrafters(g)
    if GC.CanDesignate() then GC.officerOf = name end      -- the guild name is already gone when the game saves
    push("H;" .. string.format("%d", newest(g)), "GUILD")
    GC.SendProfs("GUILD")
    GC.SendCrafters("GUILD")
    if GC.SendKills then GC.SendKills("GUILD") end
    if GC.SendHunt then GC.SendHunt("GUILD"); GC.RelayHunt("GUILD") end
    GC.SendArmoury("GUILD", nil, g.armSent or 0, true)      -- whatever the helper fetched since last time
    if GC.SendArmouryKills then GC.SendArmouryKills(g) end
    refresh()
end

local queued = false
local f = CreateFrame("Frame")
GC.profEvents = f
f:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
        GC.OnAddonMessage(...)
    elseif event == "SKILL_LINES_CHANGED" then
        -- fires a lot while crafting: send the result once things have settled
        if greeted and not queued then
            queued = true
            C_Timer.After(60, function() queued = false; GC.SendProfs("GUILD", nil, true); refresh() end)
        end
    elseif event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
        C_Timer.After(15, hello)
    elseif event == "PLAYER_LOGOUT" then
        GC.ExportCrafters()
    elseif event == "PLAYER_GUILD_UPDATE" then
        if greeted and GC.GuildName() and GC.GuildName() ~= greeted then tries = 0; C_Timer.After(15, hello) end
    end
end)
for _, e in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_ADDON", "SKILL_LINES_CHANGED", "PLAYER_GUILD_UPDATE", "PLAYER_LOGOUT" }) do f:RegisterEvent(e) end

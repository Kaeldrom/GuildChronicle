-- Guild Chronicle: level-gain records and the numbers behind the Dashboard.
local GC = GuildChronicle

local DAY = 86400
local KEEP = 120 * DAY        -- how long level gains and online peaks are kept
local AWAY_GAP = 3600         -- a gap this long since the last scan counts as having been away

GC.RANGES = {
    { key = "login", label = "Since I was last on" },
    { key = "24h",   label = "Last 24 hours", span = DAY,      buckets = 12 },
    { key = "7d",    label = "Last 7 days",   span = 7 * DAY,  buckets = 7 },
    { key = "30d",   label = "Last 30 days",  span = 30 * DAY, buckets = 30 },
}

---------------------------------------------------------------- recording
-- Every level gained, not just the milestones that go in the activity log.
function GC.RecordGains(g, prev, cur, t)
    g.gains = g.gains or {}
    for id, m in pairs(cur) do
        local p = prev[id]
        local a, b = p and tonumber(p.lvl), tonumber(m.lvl)
        if a and b and a > 0 and b > a then
            g.gains[#g.gains + 1] = { t = t, id = id, who = m.name, class = m.class, from = a, to = b }
        end
    end
    while g.gains[1] and (t - g.gains[1].t > KEEP or #g.gains > 5000) do table.remove(g.gains, 1) end
end

function GC.RecordOnline(g, cur, t)
    local n = 0
    for _, m in pairs(cur) do if m.online then n = n + 1 end end
    g.peaks = g.peaks or {}
    local hour = math.floor(t / 3600)
    if n > (g.peaks[hour] or 0) then g.peaks[hour] = n end
    for h in pairs(g.peaks) do if (hour - h) * 3600 > KEEP then g.peaks[h] = nil end end
end

-- Called once per full roster scan, before the new roster replaces the old one.
function GC.OnScan(g, prev, cur, t)
    if g.lastScan and t - g.lastScan >= AWAY_GAP then g.awaySince = g.lastScan end
    if not g.gainsSince then g.gainsSince = g.lastScan or t end
    if prev then GC.RecordGains(g, prev, cur, t) end
    GC.RecordOnline(g, cur, t)
end

---------------------------------------------------------------- ranges
function GC.RangeKey()
    local k = GC.S().range
    for _, r in ipairs(GC.RANGES) do if r.key == k then return k end end
    return "7d"
end

function GC.Window(g, key)
    local t = GC.Now()
    for _, r in ipairs(GC.RANGES) do
        if r.key == key then
            if r.span then return t - r.span, t, r.buckets, r.label end
            local start = (g and (g.awaySince or g.gainsSince or g.since)) or t
            return math.min(start, t - 3600), t, 12, r.label
        end
    end
    return GC.Window(g, "7d")
end

---------------------------------------------------------------- numbers
local BRACKETS = { { 1, 9 }, { 10, 19 }, { 20, 29 }, { 30, 39 }, { 40, 49 }, { 50, 59 } }

function GC.Stats(g, key)
    local from, to, n, label = GC.Window(g, key)
    local width = (to - from) / n
    local s = { from = from, to = to, label = label, joined = 0, left = 0, kicked = 0, ranks = 0, levels = 0,
                members = 0, online = 0, active = 0, peak = 0, maxed = 0, avg = 0,
                buckets = {}, levellers = {}, brackets = {}, classes = {} }
    for i = 1, n do
        s.buckets[i] = { from = from + (i - 1) * width, to = from + i * width, levels = 0, joined = 0, left = 0 }
    end
    local function bucket(t)
        if t < from or t > to then return nil end
        return s.buckets[math.min(n, math.floor((t - from) / width) + 1)]
    end

    for _, e in ipairs(g.log) do
        local b = bucket(e.t)
        if b then
            if e.k == "join" then s.joined = s.joined + 1; b.joined = b.joined + 1
            elseif e.k == "leave" or e.k == "kick" then
                s.left = s.left + 1; b.left = b.left + 1
                if e.k == "kick" then s.kicked = s.kicked + 1 end
            elseif e.k == "promote" or e.k == "demote" or e.k == "leader" then s.ranks = s.ranks + 1 end
        end
    end

    local roster, by = g.roster or {}, {}
    for _, x in ipairs(g.gains or {}) do
        local b = bucket(x.t)
        if b then
            local d = x.to - x.from
            s.levels = s.levels + d
            b.levels = b.levels + d
            local p = by[x.id]
            if not p then
                p = { id = x.id, from = x.from, to = x.to, gained = 0 }
                by[x.id] = p
                s.levellers[#s.levellers + 1] = p
            end
            local m = roster[x.id]
            p.name, p.class = (m and m.name) or x.who, (m and m.class) or x.class
            p.online, p.inGuild = m and m.online or false, m ~= nil
            p.gained, p.last = p.gained + d, x.t
            p.from, p.to = math.min(p.from, x.from), math.max(p.to, x.to)
        end
    end
    local gz = g.gz or {}
    for _, p in ipairs(s.levellers) do p.done = (gz[p.id] or 0) >= p.to end
    -- People still waiting for a gz come first, then the biggest climbers.
    table.sort(s.levellers, function(a, b)
        if a.done ~= b.done then return not a.done end
        if a.gained ~= b.gained then return a.gained > b.gained end
        if a.to ~= b.to then return a.to > b.to end
        return (a.name or "") < (b.name or "")
    end)

    local max, sum, known, classes = GC.MaxLevel(), 0, 0, {}
    for _, r in ipairs(BRACKETS) do
        if r[1] < max then
            local hi = math.min(r[2], max - 1)
            s.brackets[#s.brackets + 1] = { label = r[1] == 1 and "1+" or (r[1] .. "+"), range = r[1] .. "-" .. hi, lo = r[1], hi = hi, n = 0 }
        end
    end
    s.brackets[#s.brackets + 1] = { label = tostring(max), range = tostring(max), lo = max, hi = 999, n = 0 }
    for _, m in pairs(roster) do
        s.members = s.members + 1
        if m.online then s.online = s.online + 1 end
        if m.online or (m.seen and m.seen >= from) then s.active = s.active + 1 end
        local l = tonumber(m.lvl)
        if l then
            known, sum = known + 1, sum + l
            if l >= max then s.maxed = s.maxed + 1 end
            for _, b in ipairs(s.brackets) do if l >= b.lo and l <= b.hi then b.n = b.n + 1 break end end
        end
        if m.class then
            local c = classes[m.class]
            if not c then c = { class = m.class, n = 0, sum = 0 }; classes[m.class] = c; s.classes[#s.classes + 1] = c end
            c.n, c.sum = c.n + 1, c.sum + (l or 0)
        end
    end
    if known > 0 then s.avg = sum / known end
    table.sort(s.classes, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.class < b.class
    end)
    for h, c in pairs(g.peaks or {}) do
        if (h + 1) * 3600 > from and c > s.peak then s.peak = c end
    end
    s.peak = math.max(s.peak, s.online)
    s.partial = (g.gainsSince or to) > from and g.gainsSince or nil
    return s
end

function GC.ClassName(file)
    local n = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[file]
    return n or (file and (file:sub(1, 1) .. file:sub(2):lower())) or "?"
end

---------------------------------------------------------------- gz
local function first(name) return (name or "?"):match("^(%S+)") or name end

-- Congratulate the given levellers in guild chat, in as few messages as fit. Returns how many people.
function GC.Gratz(list)
    local g = GC.Guild()
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not g or not send then return 0 end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        GC.Print("Chat is locked right now. Try again in a moment.")
        return 0
    end
    local me, todo = GC.Key(GC.Me()), {}
    for _, p in ipairs(list) do
        if not p.done and p.inGuild and GC.Key(p.name) ~= me then todo[#todo + 1] = p end
    end
    if #todo == 0 then return 0 end
    local lines, cur = {}, nil
    if #todo == 1 then
        lines[1] = "Gz " .. first(todo[1].name) .. " on level " .. todo[1].to .. "!"
    else
        for _, p in ipairs(todo) do
            local part = first(p.name) .. " (" .. p.to .. ")"
            if cur and #cur + #part + 3 <= 240 then cur = cur .. ", " .. part
            else
                if cur then lines[#lines + 1] = cur .. "!" end
                cur = "Gz " .. part
            end
        end
        lines[#lines + 1] = cur .. "!"
    end
    for _, l in ipairs(lines) do send(l, "GUILD") end
    g.gz = g.gz or {}
    for _, p in ipairs(todo) do g.gz[p.id] = p.to end
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
    return #todo
end

---------------------------------------------------------------- mains and alts
-- The guild notes say who belongs to whom: "Sylas' Alt", "alt of Sylas", "main: Sylas", or just "Sylas" on an alt rank.
-- Everyone sees the same notes, so there is nothing to share or set up. Change the note and the link follows.
local function altRank(m) return (m.rank or ""):lower():find("%f[%a]alt%f[%A]") ~= nil end

-- The member a note means: by full name, then first name, then the start of a first name ("Grom"). Only if it's clear.
local function whoIs(roster, word, me)
    word = word:gsub("^[%s%p]+", ""):gsub("[%s%p]+$", "")
    for _, w in ipairs({ word, (word:gsub("'s$", "")), (word:gsub("s$", "")) }) do
        for pass = 1, 3 do
            local hit, many
            for id, m in pairs(roster) do
                local full = GC.Key(m.name)
                local first = full:match("^%S+") or full
                if id ~= me and #w > 1 and ((pass == 1 and full == w) or (pass == 2 and first == w)
                    or (pass == 3 and #w >= 4 and first:sub(1, #w) == w)) then
                    many, hit = hit ~= nil, id
                end
            end
            if hit then return not many and hit or nil end
        end
    end
end

local function fromNote(roster, id, m)
    local note = (m.note or ""):lower():gsub("\226\128\153", "'")
    if note == "" then return nil end
    local after = note:match("%f[%a]alt of%s+(.+)") or note:match("%f[%a]main%s*[:=]%s*(.+)")
    if after then return whoIs(roster, after, id) or whoIs(roster, after:match("^%S+"), id) end
    local before = note:match("^(.-)%s*%f[%a]alts?%f[%A]")
    if before and before ~= "" then
        return whoIs(roster, before, id) or whoIs(roster, before:match("(%S+)%s*$") or "", id)
    end
    if altRank(m) then return whoIs(roster, note, id) end
end

-- Two notes pointing at each other: the one without an alt rank is the main, then the higher rank, then the level.
local function better(x, y, a, b)
    if altRank(x) ~= altRank(y) then return altRank(y) end
    if (x.ri or 99) ~= (y.ri or 99) then return (x.ri or 99) < (y.ri or 99) end
    if (x.lvl or 0) ~= (y.lvl or 0) then return (x.lvl or 0) > (y.lvl or 0) end
    return a < b
end

local linked, linkedFor
local function links(roster)
    if linkedFor == roster then return linked end
    local to, out = {}, {}
    for id, m in pairs(roster) do to[id] = fromNote(roster, id, m) end
    for id in pairs(roster) do
        local seen, at = {}, id
        while to[at] and not seen[at] do seen[at] = true; at = to[at] end
        if to[at] then      -- went round in a circle: pick the main among those in it
            local best, x = at, to[at]
            while x ~= at do
                if better(roster[x], roster[best], x, best) then best = x end
                x = to[x]
            end
            at = best
        end
        out[id] = at
    end
    linked, linkedFor = out, roster
    return out
end
local ids, idsFor
function GC.ForgetLinks() linkedFor, idsFor = nil, nil end      -- after every roster scan, as notes may have changed

function GC.MainOf(g, id)
    if not GC.S().groupAlts then return id end
    return links(g.roster)[id] or id
end

-- { [main id] = { ids of every character of that person, the main first, then by level } }, and how many people.
function GC.People(g)
    local out, n = {}, 0
    local on = GC.S().groupAlts
    for id, main in pairs(links(g.roster)) do
        if not on then main = id end
        if not out[main] then out[main] = {}; n = n + 1 end
        table.insert(out[main], id)
    end
    for main, ids in pairs(out) do
        table.sort(ids, function(a, b)
            if (a == main) ~= (b == main) then return a == main end
            local x, y = g.roster[a], g.roster[b]
            if (x.lvl or 0) ~= (y.lvl or 0) then return (x.lvl or 0) > (y.lvl or 0) end
            return a < b
        end)
    end
    return out, n
end

-- Which of someone's characters was on last.
function GC.LastOn(g, ids)
    local best
    for _, id in ipairs(ids) do
        local m = g.roster[id]
        if not best or (m.online and not best.online) or (not best.online and not m.online and (m.seen or 0) > (best.seen or 0)) then best = m end
    end
    return best
end

---------------------------------------------------------------- the main's name in chat: [Arlen Shadowsmith (Kreptor)]
function GC.Short1(name) return name:match("^%S+") or name end

-- " (Kreptor)" for an alt, nothing for anyone else.
function GC.MainTag(guid)
    if not GC.Safe(guid) or type(guid) ~= "string" then return nil end
    local g = GC.Guild()
    if not g or not g.roster or not g.roster[guid] then return nil end
    local main = links(g.roster)[guid] or guid      -- whether or not the roster groups them
    if main == guid then return nil end
    return " |cffaaaaaa(" .. GC.Short1(g.roster[main].name) .. ")|r"
end

-- The same in a line of the guild window's Chat tab, where the sender is a link with their name in it, or for a
-- message from Discord one that says which message it is.
function GC.ChatLine(line)
    local g = GC.Guild()
    if not g or not g.roster then return line end
    if idsFor ~= g.roster then
        ids, idsFor = {}, g.roster
        for id, m in pairs(g.roster) do if m.name then ids[m.name] = id end end
    end
    line = line:gsub("(|HplayerCommunity:([^:|]+):[^|]*|h.-)(|h)", function(link, name, close)
        local tag = GC.MainTag(ids[name])
        return tag and link .. tag .. close or nil
    end, 1)
    if not (C_Club and C_Club.GetMessageInfo) then return line end
    return (line:gsub("(|HdiscorduserCommunity:[^:|]*:[^:|]*:([^:|]+):([^:|]+):(%d+):(%d+)|h.-)(|h)", function(link, club, stream, epoch, pos, close)
        local ok, msg = pcall(C_Club.GetMessageInfo, club, stream, { epoch = tonumber(epoch), position = tonumber(pos) })
        local d = ok and msg and msg.author and msg.author.discordInfo
        local tag = d and GC.Safe(d.lastOnlineGUID) and GC.MainTag(d.lastOnlineGUID)
        return tag and link .. tag .. close or nil
    end, 1))
end

function GC.ChatName(event, name, ...)
    if not GC.S().chatMains then return nil end
    local guid, discord = select(12, ...), select(15, ...)
    if type(discord) == "table" and GC.Safe(discord.lastOnlineGUID) and (discord.userID or 0) ~= 0 then guid = discord.lastOnlineGUID end
    local tag = GC.MainTag(guid)
    return tag and name .. tag or nil
end
if ChatFrameUtil and ChatFrameUtil.AddSenderNameFilter then ChatFrameUtil.AddSenderNameFilter(GC.ChatName) end

"""Runs Guild Chronicle against a mock WoW API in real Lua 5.1.  pip install lupa  then:  python tests/test_guildchronicle.py"""
import os, sys
try:
    from lupa import lua51 as L
except ImportError:
    import lupa as L

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

MOCK = r'''
NOW = 1800000000
function time(t) if t then return os.time(t) end return NOW end
date = os.date
timers = {}
C_Timer = { After = function(_, f) timers[#timers+1] = f end }
function run_timers() local t = timers; timers = {}; for _, f in ipairs(t) do f() end end
tinsert = table.insert; UISpecialFrames = {}
Widget = {}
Widget.__index = function(t, k)
  local v = rawget(Widget, k); if v ~= nil then return v end
  if type(k) == "string" and k:find("^%u") then return function() end end
end
function Widget:SetScript(k, fn) self.scripts[k] = fn end
function Widget:HookScript(k, fn) self.hooks[k] = fn end
function Widget:GetScript(k) return self.scripts[k] end
function Widget:SetAttribute(k, v) self.attr = self.attr or {}; self.attr[k] = v end
function Widget:GetRect() return 100, 200, 400, 20 end
function Widget:GetHeight() return self.h or 0 end
function Widget:GetFrameStrata() return "MEDIUM" end
function Widget:SetScale(v) self.scale = v end
COMBAT = false
function InCombatLockdown() return COMBAT end
ChatFrameUtil = { AddSenderNameFilter = function(fn) NAMEFILTER = fn end }
function Widget:CreateFontString(a, b, c) return NewRegion(self, "FontString", a, b, c) end
function Widget:CreateTexture(a, b, c) return NewRegion(self, "Texture", a, b, c) end
function Widget:SetText(t) self.text = t end
function Widget:GetText() return self.text or "" end
function Widget:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Widget:Hide() self.shown = false end
function Widget:IsShown() return self.shown == true end
function Widget:SetShown(v) if v then self:Show() else self:Hide() end end
function Widget:GetChecked() return self.checked == true end
function Widget:SetChecked(v) self.checked = v and true or false end
function Widget:SetEnabled(v) self.enabled = v end
function Widget:SetSize(w, h) self.w, self.h = w, h end
function Widget:SetWidth(w) self.w = w end
function Widget:SetHeight(h) self.h = h end
function Widget:SetPoint(...) self.points = self.points or {}; table.insert(self.points, { ... }) end
function Widget:SetAllPoints(o) self.points = { { "TOPLEFT", o or self.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", o or self.parent, "BOTTOMRIGHT", 0, 0 } } end
function Widget:ClearAllPoints() self.points = {} end
function Widget:SetTexture(t) self.tex = t end
function Widget:SetVertexColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
function Widget:SetTextColor(r, g, b) self.color = { r, g, b, 1 } end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:SetJustifyH(j) self.justify = j end
function Widget:RegisterEvent(e) self.events[e] = true end
function Widget:LockHighlight() self.locked = true end
function Widget:UnlockHighlight() self.locked = false end
function Widget:Click() self.scripts.OnClick(self) end
function Widget:GetParent() return self.parent end
function Widget:GetFrameLevel() return 1 end
function Widget:GetEffectiveScale() return 0.5 end
function Widget:GetTextWidth() return #(self.text or "") * 6 end
function Widget:GetUnboundedStringWidth() return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "xx")) * 6 end
CURSOR = 0
function GetCursorPosition() return CURSOR, 0 end
function CreateFrame(kind, name, parent, template)
  local f = setmetatable({ scripts = {}, hooks = {}, events = {}, kind = kind, name = name, parent = parent, template = template, shown = true }, Widget)
  if template == "RightSideTabTemplate" then f.Icon = CreateFrame("Texture", nil, f) end
  if parent and type(parent) == "table" then parent.kids = parent.kids or {}; table.insert(parent.kids, f) end
  if name then _G[name] = f end
  return f
end
function NewRegion(parent, kind, name, layer, template)
  local f = CreateFrame(kind, nil, parent, template); f.layer = layer; return f
end
function hooksecurefunc(t, k, fn) local o = t[k]; t[k] = function(...) o(...); fn(...) end end
function ShowUIPanel(f) f:Show() end
UIParent = CreateFrame("Frame")
function NewCommunitiesFrame()
  local c = CreateFrame("Frame", "CommunitiesFrame", UIParent); c.shown = false; c.w, c.h = 814, 426
  for _, k in ipairs({"ChatTab","RosterTab","GuildBenefitsTab","GuildInfoTab","GuildPreferredPlaySettingsTab"}) do
    c[k] = CreateFrame("CheckButton", nil, c, "blizzard"); c[k].displayMode = k; c[k].w, c[k].h = 32, 32
    c[k].scripts.OnClick = function(b) b:SetChecked(true); c:SetDisplayMode(b.displayMode) end
  end
  c.ChatEditBox = CreateFrame("EditBox", nil, c, "blizzard"); c.GuildMemberDetailFrame = CreateFrame("Frame", nil, c, "blizzard")
  c.isGuild = true
  c.MemberList = CreateFrame("Frame", nil, c, "blizzard"); c.MemberList.h = 340
  c.MemberList.ShowOfflineButton = CreateFrame("CheckButton", nil, c.MemberList, "blizzard")
  local sb = CreateFrame("Frame", nil, c.MemberList, "blizzard"); c.MemberList.ScrollBox = sb; sb.rows = {}
  function sb:GetFrames() return self.rows end
  function c:GetFrameStrata() return "MEDIUM" end
  c.Chat = CreateFrame("Frame", nil, c, "blizzard"); c.Chat.ScrollBar = CreateFrame("Frame", nil, c.Chat, "blizzard"); c.Chat.ScrollBar.strata = "HIGH"
  function c.Chat.ScrollBar:SetFrameStrata(s) self.strata = s end
  function c:IsShowingApplicantList() return false end
  function c:UpdateCommunitiesTabs()
    for _, k in ipairs({"ChatTab","RosterTab"}) do self[k].shown = true end
    self.GuildInfoTab.shown = self.isGuild; self.GuildBenefitsTab.shown = false; self.GuildPreferredPlaySettingsTab.shown = false
    for _, k in ipairs({"ChatTab","RosterTab","GuildInfoTab"}) do self[k]:SetChecked(self[k].displayMode == self.displayMode) end
  end
  function c:SetDisplayMode(m) if self.displayMode == m then return end self.displayMode = m; self:UpdateCommunitiesTabs() end
  c:SetDisplayMode("ChatTab")
end
PRINTED = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(self, m) PRINTED[#PRINTED+1] = m end }
GameTooltip = CreateFrame("Frame")
SlashCmdList = {}
function issecretvalue(v) return false end
function strsplit(d, s) local t = {}; for x in (s .. d):gmatch("(.-)" .. d) do t[#t+1] = x end return unpack(t) end

ERR_GUILD_JOIN_S = "%s has joined the guild."
ERR_GUILD_LEAVE_S = "%s has left the guild."
ERR_GUILD_REMOVE_SS = "%s has been kicked out of the guild by %s."
ERR_GUILD_PROMOTE_SSS = "%s has promoted %s to %s."
ERR_GUILD_DEMOTE_SSS = "%s has demoted %s to %s."
ERR_GUILD_LEADER_CHANGED_SS = "%s has made %s the new Guild Master."
ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
ERR_GUILD_DECLINE_S = "%s declines your guild invitation."
LOOT_ITEM = "%s receives loot: %s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."

IN_GUILD = true
function IsInGuild() return IN_GUILD end
function GetGuildInfo() return "Thunder Hooves", "Member", 3 end
function UnitName(u) if u == "player" then return "Kael" end return UNITS and UNITS[u] end
function UnitIsPlayer() return true end
function GetMaxPlayerLevel() return 60 end
function CanViewOfficerNote() return true end
ROSTER = {}
function GetNumGuildMembers() return #ROSTER, 0 end
function GetGuildRosterInfo(i)
  local m = ROSTER[i]
  return m.name, m.rank, m.ri, m.lvl, "Warrior", m.zone, m.note or "", m.onote or "", m.online, 0, m.class or "WARRIOR",
         0, 0, false, false, 0, m.guid
end
function GetGuildRosterLastOnline(i) local m = ROSTER[i]; if m.online then return nil end return 0, 0, m.days or 1, 0 end
MOTD = ""
function GetGuildRosterMOTD() return MOTD end
ROSTER_REQ = 0
C_GuildInfo = { GuildRoster = function() ROSTER_REQ = ROSTER_REQ + 1 end }
EVENTS = {}
function QueryGuildEventLog() end
function GetNumGuildEvents() return #EVENTS end
function GetGuildEventInfo(i) local e = EVENTS[i]; return e[1], e[2], e[3], e[4], 0, 0, e[5] or 0, e[6] or 0 end
RAID = false; GROUP = {}
function IsInRaid() return RAID end
function IsInGroup() return RAID or #GROUP > 0 end
function GetNumGroupMembers() return #GROUP end
function GetRaidRosterInfo(i) return GROUP[i][1], 0, 1, 60, "Mage", GROUP[i][2] end
function GetRealZoneText() return "Molten Core" end
SENT = {}
function SendChatMessage(m, ch) SENT[#SENT+1] = ch .. ":" .. m end
'''

passed = failed = 0
def check(name, cond):
    global passed, failed
    if cond: passed += 1; print("ok  ", name)
    else: failed += 1; print("FAIL:", name)

lua = L.LuaRuntime(unpack_returned_tuples=True)
lua.execute(MOCK)
for fn in ("GuildTabs.lua", "Core.lua", "Stats.lua", "Professions.lua", "Window.lua"):
    with open(os.path.join(ROOT, fn), encoding="utf-8") as fh:
        lua.execute(fh.read(), )
G = lua.globals()
def ev(s):
    try:
        return lua.eval(s)
    except L.LuaSyntaxError:
        return lua.execute(s)

def fire(event, *args):
    lua.execute("_ARGS = {...}", *args) if False else None
    f = G.GuildChronicle.events
    f.scripts["OnEvent"](f, event, *args)

def roster(rows):
    ev("ROSTER = {}")
    for r in rows:
        ev("table.insert(ROSTER, %s)" % r)

def log_len(): return ev("#GuildChronicle.Guild().log")
def last(field): return ev("(function() local l = GuildChronicle.Guild().log; return l[#l].%s end)()" % field)

fire("PLAYER_LOGIN")
check("db created", ev("GuildChronicleDB ~= nil and GuildChronicleDB.settings.label == 'SP'"))
check("slash registered", ev("SlashCmdList.GUILDCHRONICLE ~= nil"))

# patterns
check("pattern promote", ev("('Bob has promoted Ann to Officer.'):match(GuildChronicle.Pattern(ERR_GUILD_PROMOTE_SSS)) == 'Bob'"))
check("pattern escapes dots", ev("('Ann has left the guildX'):match(GuildChronicle.Pattern(ERR_GUILD_LEAVE_S)) == nil"))
check("pattern positional", ev("('B a'):match(GuildChronicle.Pattern('%2$s %1$s')) == 'B'"))

# baseline roster: no events
roster(['{name="Ann", rank="Member", ri=3, lvl=28, guid="G1", online=true}',
        '{name="Bob", rank="Officer", ri=1, lvl=60, guid="G2", days=3}',
        '{name="Cid", rank="Member", ri=3, lvl=39, guid="G3", note="tank", days=20}',
        '{name="Dee", rank="Initiate", ri=4, lvl=12, guid="G4", days=40}'])
ev("GuildChronicle.ScanRoster()")
check("baseline logs nothing", log_len() == 0)
check("baseline stores roster", ev("GuildChronicle.Guild().roster.G3.name == 'Cid'"))
check("last seen from days", ev("GuildChronicle.Guild().roster.G4.seen == NOW - 40*86400"))
check("online seen now", ev("GuildChronicle.Guild().roster.G1.seen == NOW"))

# chat events
fire("CHAT_MSG_SYSTEM", "Bob has promoted Ann to Veteran.")
check("chat promote", last("k") == "promote" and last("who") == "Ann" and last("by") == "Bob" and last("to") == "Veteran")
fire("CHAT_MSG_SYSTEM", "Eve has joined the guild.")
check("chat join", last("k") == "join" and last("who") == "Eve")
fire("CHAT_MSG_SYSTEM", "Hello there")
check("unrelated system ignored", log_len() == 2)

# roster after: Ann rank changed (merges with chat), Eve joined (merges), Cid levelled to 41, note changed, Dee gone
ev("NOW = NOW + 600")
roster(['{name="Ann", rank="Veteran", ri=2, lvl=28, guid="G1", online=true}',
        '{name="Bob", rank="Officer", ri=1, lvl=60, guid="G2", days=3}',
        '{name="Cid", rank="Member", ri=3, lvl=41, guid="G3", note="main tank", days=0}',
        '{name="Eve", rank="Initiate", ri=4, lvl=5, guid="G5", online=true}'])
ev("GuildChronicle.ScanRoster()")
kinds = ev("(function() local t = {} for _, e in ipairs(GuildChronicle.Guild().log) do t[#t+1] = e.k end return table.concat(t, ',') end)()")
print("   log:", kinds)
check("promote merged, not duplicated", kinds.count("promote") == 1)
check("join merged, not duplicated", kinds.count("join") == 1)
check("merged promote keeps from-rank", ev("GuildChronicle.Guild().log[1].from == 'Member' and GuildChronicle.Guild().log[1].src == 'chat'"))
check("level milestone 40", "level" in kinds and ev("(function() for _, e in ipairs(GuildChronicle.Guild().log) do if e.k=='level' then return e.lvl end end end)()") == 40)
check("note change", "note" in kinds)
check("departure from roster", "leave" in kinds)
check("new member first seen", ev("GuildChronicle.Guild().roster.G5.first == NOW"))
check("old member unknown join", ev("GuildChronicle.Guild().roster.G2.first == nil"))

# guild event log says Dee was actually kicked by Bob 0h ago -> upgrades roster 'leave'
ev("EVENTS = { {'remove', 'Bob', 'Dee', nil, 0, 0} }")
added = ev("GuildChronicle.ReadEventLog()")
check("log kick merged into roster leave", added == 0 and ev("(function() for _, e in ipairs(GuildChronicle.Guild().log) do if e.who=='Dee' then return e.k == 'kick' and e.by == 'Bob' and e.src == 'log' end end end)()"))
# re-reading the same log adds nothing
check("re-read log no duplicates", ev("GuildChronicle.ReadEventLog()") == 0)
# old history backfilled
ev("EVENTS = { {'remove', 'Bob', 'Dee', nil, 0, 0}, {'join', 'Zed', nil, nil, 5, 2}, {'promote', 'Bob', 'Cid', 'Member', 9, 0} }")
check("log backfills older events", ev("GuildChronicle.ReadEventLog()") == 2)
check("backfill time in past", ev("(function() for _, e in ipairs(GuildChronicle.Guild().log) do if e.who=='Zed' then return e.t == NOW - (5*24+2)*3600 end end end)()"))

# partial roster guard
roster(['{name="Ann", rank="Veteran", ri=2, lvl=28, guid="G1", online=true}'])
n_before = log_len()
ev("GuildChronicle.ScanRoster()")
check("partial roster ignored", log_len() == n_before and ev("GuildChronicle.Guild().roster.G2 ~= nil"))

# rename by guid + demote
roster(['{name="Annie", rank="Member", ri=3, lvl=28, guid="G1", online=true}',
        '{name="Bob", rank="Officer", ri=1, lvl=60, guid="G2", days=3}',
        '{name="Cid", rank="Member", ri=3, lvl=41, guid="G3", note="main tank", days=0}',
        '{name="Eve", rank="Initiate", ri=4, lvl=5, guid="G5", online=true}'])
ev("NOW = NOW + 86400*3")
ev("GuildChronicle.ScanRoster()")
check("rename detected", ev("(function() for _, e in ipairs(GuildChronicle.Guild().log) do if e.k=='rename' then return e.from=='Ann' and e.who=='Annie' end end end)()"))
check("demote detected", last("k") == "demote" or "demote" in ev("(function() local t = {} for _, e in ipairs(GuildChronicle.Guild().log) do t[#t+1] = e.k end return table.concat(t, ',') end)()"))

# MOTD
fire("GUILD_MOTD", "Raid Friday 8pm")
check("motd change logged", last("k") == "motd" and last("to") == "Raid Friday 8pm")
fire("GUILD_MOTD", "Raid Friday 8pm")
check("same motd not repeated", ev("(function() local c=0 for _, e in ipairs(GuildChronicle.Guild().log) do if e.k=='motd' then c=c+1 end end return c end)()") == 1)

# describe
check("describe kick", ev("GuildChronicle.Describe({k='kick', who='Dee', by='Bob'})") == "Dee was removed from the guild by Bob")
check("describe promote", ev("GuildChronicle.Describe({k='promote', who='A', from='Member', to='Officer'})") == "A was promoted from Member to Officer")

# level settings
check("milestone none", ev("GuildChronicle.LevelWorth(41, 45)") is None)
check("milestone max", ev("GuildChronicle.LevelWorth(58, 60)") == 60)
ev("GuildChronicle.S().levels = 'all'")
check("all levels", ev("GuildChronicle.LevelWorth(41, 43)") == 43)
ev("GuildChronicle.S().levels = 'milestones'")

# login summary
ev("GuildChronicle.pending = {}")
ev("GuildChronicle.Add({k='join', who='Newb', src='roster'})")
ev("GuildChronicle.Add({k='level', who='Cid', lvl=50, src='roster'})")
ev("PRINTED = {}")
ev("GuildChronicle.FlushSummary()")
check("summary printed", ev("PRINTED[1]") and "1 joined" in ev("PRINTED[1]") and "1 level-ups" in ev("PRINTED[1]"))

# ---------- loot
EPIC = "|cffa335ee|Hitem:16800::::::::60:::::|h[Arcanist Boots]|h|r"
BLUE = "|cff0070dd|Hitem:1::::::::60:::::|h[Blue Thing]|h|r"
fire("CHAT_MSG_LOOT", "Bob receives loot: " + EPIC + ".")
check("no loot outside raid", ev("#GuildChronicle.Loot().drops") == 0)
ev("RAID = true; GROUP = { {'Kael','MAGE'}, {'Bob','WARRIOR'}, {'Cid','PRIEST'} }")
fire("CHAT_MSG_LOOT", "Bob receives loot: " + EPIC + ".")
fire("CHAT_MSG_LOOT", "Cid receives loot: " + BLUE + ".")
fire("CHAT_MSG_LOOT", "You receive loot: " + EPIC + "x2.")
check("epic recorded, blue skipped", ev("#GuildChronicle.Loot().drops") == 2)
check("self loot name", ev("GuildChronicle.Loot().drops[2].who") == "Kael")
check("multiple strips count", ev("GuildChronicle.Loot().drops[2].link") == EPIC)
check("modern quality link", ev("GuildChronicle.Quality('|cnIQ4:|Hitem:1|h[x]|h|r')") == 4)

ev("GuildChronicle.Award(GuildChronicle.GroupNames(), 10, 'Ragnaros')")
check("group award", ev("GuildChronicle.Loot().points.Bob == 10 and GuildChronicle.Loot().points.Kael == 10"))
check("class remembered", ev("GuildChronicle.Loot().class.Cid") == "PRIEST")
ev("SENT = {}")
ev("GuildChronicle.Charge(1, 4)")
check("charge deducts", ev("GuildChronicle.Loot().points.Bob") == 6 and ev("GuildChronicle.Loot().drops[1].cost") == 4)
check("charge announced", ev("SENT[1]") and ev("SENT[1]").startswith("RAID:Bob gets"))
check("cannot double charge", ev("GuildChronicle.Charge(1, 4)") is None)
ev("GuildChronicle.Decay(50)")
check("decay", ev("GuildChronicle.Loot().points.Bob") == 3 and ev("GuildChronicle.Loot().points.Kael") == 5)
ev("GuildChronicle.Undo()")
check("undo decay", ev("GuildChronicle.Loot().points.Bob") == 6)
ev("GuildChronicle.Undo()")
check("undo charge clears cost", ev("GuildChronicle.Loot().points.Bob") == 10 and ev("GuildChronicle.Loot().drops[1].cost") is None)
check("standings sorted", ev("GuildChronicle.Standings()[1].pts") == 10)
for i in range(30):
    ev("GuildChronicle.Award({'Player%d'}, %d)" % (i, i + 1))
lines = ev("GuildChronicle.AnnounceLines()")
check("announce top 10", ev("#GuildChronicle.AnnounceLines()") >= 1 and "1. Player29 30" in lines[1])
check("announce under 255", all(len(lines[i]) <= 255 for i in range(1, ev("#GuildChronicle.AnnounceLines()") + 1)))
check("export csv", "Player29,30" in ev("GuildChronicle.ExportText()"))
ev("SlashCmdList.GUILDCHRONICLE('label DKP')")
check("rename label", ev("GuildChronicle.S().label") == "DKP" and ev("GuildChronicle.AnnounceLines()[1]").startswith("DKP standings"))

# ---------- level gains and dashboard stats
UIX = "GuildChronicle.UI."
def stat(expr, key): return ev("GuildChronicle.Stats(GuildChronicle.Guild(), '%s').%s" % (key, expr))
def scan(*rows):
    roster(rows); ev("GuildChronicle.ScanRoster()")
R = ['{name="Annie Oak", rank="Member", ri=3, lvl=%d, guid="G1", online=true}',
     '{name="Bob", rank="Officer", ri=1, lvl=60, guid="G2", days=3}',
     '{name="Cid", rank="Member", ri=3, lvl=%d, guid="G3", note="main tank", days=0, class="PRIEST"}',
     '{name="Eve", rank="Initiate", ri=4, lvl=5, guid="G5", online=true}']
scan(R[0] % 28, R[1], R[2] % 41, R[3])
ev("GuildChronicle.Guild().gains = {}; GuildChronicle.Guild().gz = nil; NOW = NOW + 40*86400")
scan(R[0] % 28, R[1], R[2] % 41, R[3])
left_at = ev("NOW")
ev("NOW = NOW + 2*86400")
scan(R[0] % 31, R[1], R[2] % 42, R[3])
check("away marker set after a real gap", ev("GuildChronicle.Guild().awaySince") == left_at)
ev("NOW = NOW + 300")
scan(R[0] % 32, R[1], R[2] % 42, R[3])
check("short relog keeps away marker", ev("GuildChronicle.Guild().awaySince") == left_at)
check("levels summed across members", stat("levels", "7d") == 5)
check("login range sees them", stat("levels", "login") == 5)
check("same player merged", stat("levellers[1].from", "7d") == 28 and stat("levellers[1].to", "7d") == 32 and stat("levellers[1].gained", "7d") == 4)
check("bucket totals match", ev("(function() local n=0 for _, b in ipairs(GuildChronicle.Stats(GuildChronicle.Guild(),'24h').buckets) do n=n+b.levels end return n end)()") == 5)
ev("NOW = NOW + 2*86400")
check("range filter excludes old gains", stat("levels", "24h") == 0 and stat("levels", "7d") == 5)
ev("GuildChronicle.Add({k='join', who='Fay', src='chat'}); GuildChronicle.Add({k='kick', who='Gus', src='chat'}); GuildChronicle.Add({k='leave', who='Hal', src='chat'})")
check("joined and left counted", stat("joined", "24h") == 1 and stat("left", "24h") == 2 and stat("kicked", "24h") == 1)
check("brackets cover everyone", ev("(function() local n=0 for _, b in ipairs(GuildChronicle.Stats(GuildChronicle.Guild(),'7d').brackets) do n=n+b.n end return n end)()") == stat("members", "7d") == 4)
check("max level bracket", stat("maxed", "7d") == 1 and ev("(function() local b=GuildChronicle.Stats(GuildChronicle.Guild(),'7d').brackets return b[#b].label end)()") == "60")
ev("SENT = {}")
check("gz everyone", ev("GuildChronicle.Gratz(GuildChronicle.Stats(GuildChronicle.Guild(),'7d').levellers)") == 2 and ev("SENT[1]") == "GUILD:Gz Annie (32), Cid (42)!")
check("gz not repeated", ev("GuildChronicle.Gratz(GuildChronicle.Stats(GuildChronicle.Guild(),'7d').levellers)") == 0 and ev("#SENT") == 1)
scan(R[0] % 33, R[1], R[2] % 42, R[3])
check("gz again after a new level", ev("GuildChronicle.Gratz(GuildChronicle.Stats(GuildChronicle.Guild(),'7d').levellers)") == 1 and ev("SENT[2]") == "GUILD:Gz Annie on level 33!")

ev("OLD_UNITNAME = UnitName; function UnitNameUnmodified(u) if u == 'player' then return 'Annie', 'Oak' end end")
scan(R[0] % 34, R[1], R[2] % 42, R[3])
check("own full name", ev("GuildChronicle.Me()") == "Annie Oak")
check("no gz to yourself", ev("GuildChronicle.Gratz(GuildChronicle.Stats(GuildChronicle.Guild(),'7d').levellers)") == 0)
ev("UnitNameUnmodified = nil")

# ---------- UI
ev("NewCommunitiesFrame()")
G.GuildTabs.watcher.scripts.OnEvent(None, "ADDON_LOADED", "Blizzard_Communities")
C = "CommunitiesFrame."
check("side tab added below guild info", ev(UIX+"page.sideTab:IsShown() and "+UIX+"page.sideTab.points[1][2] == CommunitiesFrame.GuildInfoTab"))
check("side tab named", ev(UIX+"page.sideTab.tooltip") == "Guild Chronicle")
ev("SlashCmdList.GUILDCHRONICLE('')")
check("/gch opens the guild window on our page", ev("CommunitiesFrame:IsShown() and GuildChronicleFrame:IsShown()"))
check("dashboard is first", ev(UIX+"pages.dash:IsShown() and not "+UIX+"pages.activity:IsShown()"))
check("only our tab is lit", ev(UIX+"page.sideTab:GetChecked() and not CommunitiesFrame.ChatTab:GetChecked()"))
ev("CommunitiesFrame:UpdateCommunitiesTabs()")
check("stays lit when Blizzard refreshes", ev(UIX+"page.sideTab:GetChecked() and not CommunitiesFrame.ChatTab:GetChecked()"))
check("chat scroll bar lowered while open", ev("CommunitiesFrame.Chat.ScrollBar.strata") == "MEDIUM")
ev("CommunitiesFrame.ChatTab:Click()")
check("chat scroll bar restored on close", ev("CommunitiesFrame.Chat.ScrollBar.strata") == "HIGH")
check("same-mode Blizzard tab closes our page", ev("not GuildChronicleFrame:IsShown() and CommunitiesFrame.ChatTab:GetChecked() and not "+UIX+"page.sideTab:GetChecked()"))
ev(UIX+"page.sideTab:Click()"); ev("CommunitiesFrame.RosterTab:Click()")
check("other Blizzard tab closes our page", ev("not GuildChronicleFrame:IsShown() and CommunitiesFrame.RosterTab:GetChecked() and not CommunitiesFrame.ChatTab:GetChecked()"))
RF = "GuildChronicleRosterFrame:IsShown()"
check("Roster shows our member list", ev(RF) and ev(UIX+"roster.pages.members:IsShown()") and not ev("GuildChronicle.UI.page.sideTab:GetChecked()"))
check("no side tab of its own", ev(UIX+"roster.sideTab") is None)
ev("CommunitiesFrame:UpdateCommunitiesTabs()"); check("stays when Blizzard refreshes", ev(RF+" and CommunitiesFrame.RosterTab:GetChecked()"))
ev("CommunitiesFrame.ChatTab:Click()"); check("Chat closes it", not ev(RF) and ev("CommunitiesFrame.ChatTab:GetChecked()"))
ev(UIX+"page.sideTab:Click(); "+UIX+"tiles.members.scripts.OnClick()")
check("dashboard opens it, over any Blizzard tab", ev(RF+" and not GuildChronicleFrame:IsShown() and CommunitiesFrame.RosterTab:GetChecked() and not CommunitiesFrame.ChatTab:GetChecked()"))
ev("CommunitiesFrame.ChatTab:Click()"); check("and Chat still comes back", not ev(RF) and ev("CommunitiesFrame.ChatTab:GetChecked()"))
ev("CommunitiesFrame.RosterTab:Click(); "+UIX+"BlizzardRoster()")
check("Blizzard's own roster on request, remembered", not ev(RF) and ev(UIX+"roster.back:IsShown() and GuildChronicle.S().blizzardRoster and CommunitiesFrame.RosterTab:GetChecked()"))
ev("CommunitiesFrame.ChatTab:Click()"); check("the way back only shows on Roster", not ev(UIX+"roster.back:IsShown()"))
ev("CommunitiesFrame.RosterTab:Click()"); check("still Blizzard's", not ev(RF) and ev(UIX+"roster.back:IsShown()"))
ev(UIX+"roster.back:Click()"); check("and back to ours", ev(RF) and not ev(UIX+"roster.back:IsShown()"))
ev("CommunitiesFrame.isGuild = false; CommunitiesFrame:UpdateCommunitiesTabs()"); check("a community keeps Blizzard's roster", not ev(RF))
ev("CommunitiesFrame.isGuild = true; CommunitiesFrame:UpdateCommunitiesTabs(); SlashCmdList.GUILDCHRONICLE('roster')"); check("/gch roster", ev(RF))
ev(UIX+"page.sideTab:Click(); CommunitiesFrame.isGuild = false; CommunitiesFrame:UpdateCommunitiesTabs()")
check("hidden for a community", ev("not GuildChronicleFrame:IsShown() and not "+UIX+"page.sideTab:IsShown()"))
ev("CommunitiesFrame.isGuild = true; CommunitiesFrame:UpdateCommunitiesTabs(); "+UIX+"page.sideTab:Click()")
for k in ("24h", "7d", "30d", "login"):
    ev("GuildChronicle.S().range = '%s'; %sRefresh()" % (k, UIX))
    check("dashboard renders " + k, ev(UIX+"tiles.levels.value:GetText()") == str(int(stat("levels", k))))
for tab in ("activity", "loot"):
    ev(UIX+"ShowTab('%s')" % tab)
    check("tab %s renders" % tab, ev(UIX+"pages.%s:IsShown()" % tab))
check("loot tab label", ev(UIX+"tabs.loot:GetText()") == "Raid DKP")
ev(UIX+"ShowTab('activity')")
check("activity grouped by day", ev(UIX+"activityList.rows[1].head:GetText()") == "Today" and ev(UIX+"activityList.rows[2].what:GetText()") != "")
ev(UIX+"filter = 'ranks'")
check("filter ranks", ev("(function() for _, e in ipairs("+UIX+"ActivityData(GuildChronicle.Guild())) do if GuildChronicle.KINDS[e.k].cat ~= 'ranks' then return false end end return true end)()"))
ev(UIX+"filter = 'all'; "+UIX+"search = 'dee'")
check("search", "Dee" in ev("GuildChronicle.Describe("+UIX+"ActivityData(GuildChronicle.Guild())[1])"))
ev(UIX+"search = ''; "+UIX+"roster:Open()")
stats = lambda: [(s.num.text, s.label.text) for s in ev(UIX+"statsBar.parts").values()]
check("members summary", stats()[-1] == ("4", "Members") and sum(int(n) for n, _ in stats()[:2]) == 4)
ev("GuildChronicle.Guild().roster.G2.seen = NOW - 20*86400; "+UIX+"memberFilter = 'away'; "+UIX+"Refresh()")
check("inactive filter", ev("#"+UIX+"memberList.data") == 1 and ev(UIX+"memberList.data[1].name") == "Bob")
ev(UIX+"memberFilter = 'all'; "+UIX+"page:Open('loot')")
check("standings shown", ev(UIX+"standList.rows[1].name:GetText()") == "Player29")
ev(UIX+"standList.rows[1]:Click()")
check("select name", ev(UIX+"pickedName") == "Player29")
check("list scrolls", ev("(function() local l = "+UIX+"standList; l:Scroll(5); return l.offset end)()") == 5)
# ---------- professions
W = "GuildChronicle."
def drain(n=6):
    for _ in range(n): ev("run_timers()")
def msg(text, sender, chan="GUILD"): G.GuildChronicle.OnAddonMessage("GuildChron1", text, chan, sender)
def crafter(p): return ev("(function() local _, m = GuildChronicle.Crafter(GuildChronicle.Guild(), %d) return m and m.name end)()" % p)
def profs(i, n): return ev("GuildChronicle.ProfsOf(GuildChronicle.Guild(), '%s', '%s')" % (i, n))
ev("""OLD_INFO = GetGuildInfo; MYRANK = {"Member", 3}; function GetGuildInfo() return "Thunder Hooves", MYRANK[1], MYRANK[2] end
WIRE = {}; WIRERESULT = 0
C_ChatInfo = { SendAddonMessage = function(p, t, c, to) WIRE[#WIRE+1] = { t, c, to }; return WIRERESULT end, RegisterAddonMessagePrefix = function() end }
CLUB = { { guid="G2", profession1ID=202, profession1Name="Engineering", profession1Rank=290 },
         { guid="G3", profession1ID=171, profession1Name="Alchemy", profession1Rank=210, profession2ID=182, profession2Name="Herbalism", profession2Rank=225 }, { guid="G1" } }
C_Club = { GetGuildClubId = function() return 7 end, GetClubMembers = function() return {1,2,3} end, GetMemberInfo = function(_, i) return CLUB[i] end }
MYPROFS = { { "Mining", 1, 120, 150, 0, 0, 186 } }
function GetProfessions() return MYPROFS[1] and 1, nil, nil, nil, nil, nil end
function GetProfessionInfo(i) return unpack(MYPROFS[i]) end
UnitNameUnmodified = function() return "Annie", "Oak" end""")
ev("NOW = NOW + 120"); scan(R[0] % 34, R[1], R[2] % 42, R[3])
check("game's guild list read", profs("G3", "Cid").list[1].id == 171 and profs("G3", "Cid").list[2].r == 225 and profs("G3", "Cid").src == "game")
check("no professions means unknown, not none", profs("G5", "Eve") is None)
ev("GuildChronicleArmoury = { t = NOW, guilds = { ['Thunder Hooves'] = { ['Bob'] = { t = 5, ilvl = 61, spec = 'Fury 31', list = { { id=202, r=280, m=300, s='Gnomish Engineer' } }, sec = { { id=185, r=300, m=300 } } }, ['Eve'] = { t = NOW, list = {} } } } }")
b = profs("G2", "Bob")
check("newest rank, with the armoury's extras", b.list[1].r == 290 and b.list[1].m == 300 and b.list[1].s == "Gnomish Engineer" and b.sec[1].id == 185)
check("known to have none", len(list(profs("G5", "Eve").list)) == 0)
ev("GuildChronicleArmoury.guilds['Thunder Hooves'].Bob.t = NOW + 5")
check("fresher armoury wins", profs("G2", "Bob").list[1].r == 280 and profs("G2", "Bob").src == "armoury")

ev("timers = {}"); G.GuildChronicle.profEvents.scripts.OnEvent(None, "PLAYER_LOGIN"); drain()
wire = lambda: [(w[1], w[2], w[3]) for w in ev("WIRE").values()]
check("says hello and shares own skills", wire()[0][0].startswith("H;") and wire()[0][1] == "GUILD" and wire()[1][0] == "P;186:120:150:;")
check("own skills stored", profs("G1", "Annie Oak").src == "addon")
ev("WIRE = {}"); G.GuildChronicle.profEvents.scripts.OnEvent(None, "SKILL_LINES_CHANGED"); drain()
check("unchanged skills not resent", len(wire()) == 0)
ev("MYPROFS[1][3] = 121"); G.GuildChronicle.profEvents.scripts.OnEvent(None, "SKILL_LINES_CHANGED"); drain()
check("skill-up shared", wire()[-1][0] == "P;186:121:150:;")
msg("P;197:300:300:Shadoweave Tailoring;185:40:75:", "Eve-Realm")
check("guildmate's skills received", profs("G5", "Eve").list[1].s == "Shadoweave Tailoring" and profs("G5", "Eve").sec[1].r == 40)
msg("P;9999:300:300:;junk;;~~", "Eve"); msg("P", "Eve"); msg("", "Eve")
check("junk survives", len(list(profs("G5", "Eve").list)) == 0)
n0 = ev("(function() local n=0 for _ in pairs(GuildChronicle.Guild().profs) do n=n+1 end return n end)()")
msg("P;197:300:300:;", "Stranger Danger")
check("strangers ignored", ev("(function() local n=0 for _ in pairs(GuildChronicle.Guild().profs) do n=n+1 end return n end)()") == n0)

# guild crafters
check("members can't choose", ev(W+"Designate(202, 'G2')") is False and crafter(202) is None)
ev("MYRANK = {'Officer', 1}; WIRE = {}")
check("officers can", ev(W+"Designate(202, 'G2')") is True and crafter(202) == "Bob"); drain()
check("choice sent to the guild", wire()[0][0].startswith("D;202~G2~Bob~") and wire()[0][1] == "GUILD")
check("choice logged", last("k") == "craft" and ev(W+"Describe(GuildChronicle.Guild().log[#GuildChronicle.Guild().log])") == "Bob was named Guild Engineer by Annie Oak")
now = ev("NOW")
msg("D;202~G5~Eve~%d~Eve" % (now + 50), "Eve")
check("not believed from a member", crafter(202) == "Bob")
msg("D;202~G3~Cid~%d~Bob" % (now - 50), "Bob")
check("older decision loses", crafter(202) == "Bob")
msg("D;202~G3~Cid~%d~Bob;171~G3~Cid~%d~Bob" % (now + 50, now + 50), "Bob")
check("newer decision wins, several at once", crafter(202) == "Cid" and crafter(171) == "Cid")
msg("D;202~G2~Bob~%d~Bob" % (now + 9999999), "Bob")
check("far-future date refused", crafter(202) == "Cid")
check("replacing a decision from a fast clock", ev(W+"Designate(202, 'G2')") is True and crafter(202) == "Bob")
check("take a title away", ev(W+"Designate(171, nil)") is True and crafter(171) is None and last("k") == "craftoff")
msg("D;171~G3~Cid~%d~Bob" % (now + 50), "Bob")
check("removal isn't undone by old news", crafter(171) is None)
drain(20); ev("WIRE = {}"); msg("H", "Eve"); msg("H", "Eve"); drain(10)
check("newcomer answered once, privately", [w[0][0] for w in wire()] == ["P", "D"] + ["A"] * 2 and all(w[1:] == ("WHISPER", "Eve") for w in wire()))
ev("for _, p in ipairs(GuildChronicle.PROFS) do GuildChronicle.Guild().crafters[p.id] = { id = 'Player-1234-0ABCDEF0', name = 'Averylongfirst Averylongsurname', t = NOW, by = 'Averylongfirst Averylongsurname' } end; GuildChronicle.outbox[1] = nil; WIRE = {}; KEEP = GuildChronicle.Guild().crafters")
ev(W+"SendCrafters('GUILD')"); drain(20)
check("messages fit the 255 limit", len(wire()) > 1 and all(len(w[0]) <= 255 for w in wire()) and sum(w[0].count(";") for w in wire()) == 12)
ev("GuildChronicle.Guild().crafters = {}; WIRE = {}; WIRERESULT = 3; "+W+"Designate(202, 'G2')"); drain(3); ev("WIRERESULT = 0"); drain(3)
check("throttled message retried", wire()[-1][0].startswith("D;202~G2") and ev("#"+W+"outbox") == 0)

ev(UIX+"roster:Open()")
row = lambda i: ev(UIX+"memberList.rows[%d]" % i)
ev(UIX+"memberFilter = 202; "+UIX+"memberSort = 'prof'; "+UIX+"Refresh()")
check("filter by profession", ev("#"+UIX+"memberList.data") == 1 and "Guild Engineer" in row(1).prof.text and "280" in row(1).prof.text)
ev(UIX+"memberFilter = 'all'; "+UIX+"Refresh()")
check("sort puts guild crafters first", row(1).member.name == "Bob" and row(2).member.name == "Cid")
ev(UIX+"search = 'alchemy'; "+UIX+"Refresh()")
check("search by profession", ev("#"+UIX+"memberList.data") == 1 and row(1).member.name == "Cid")
ev(UIX+"search = ''; "+UIX+"Refresh()")
ev("""TIP = {}; GameTooltip.AddLine = function(_, t) TIP[#TIP+1] = t end
function MenuNode() local n = { kids = {} }
  function n:CreateTitle(t) self.kids[#self.kids+1] = { t = t } end
  function n:CreateButton(t) local b = MenuNode(); b.t = t; self.kids[#self.kids+1] = b; return b end
  function n:CreateCheckbox(t, get, set) self.kids[#self.kids+1] = { t = t, get = get, set = set } end
  return n end
MenuUtil = { CreateContextMenu = function(o, fn) MENU = MenuNode(); fn(o, MENU) end }""")
ev(UIX+"memberList.rows[1].scripts.OnEnter("+UIX+"memberList.rows[1])")
tip = "\n".join(ev("TIP").values())
check("tooltip has skills, spec and stats", all(x in tip for x in ("Guild Engineer", "Engineering 280/300 - Gnomish Engineer", "Cooking 300/300", "Item level 61", "Fury 31")))
rclick = lambda n: ev("(function() local r = %smemberList.rows[%d]; r.scripts.OnClick(r, 'RightButton') end)()" % (UIX, n))
rclick(2)
kids = lambda: [k.t for k in ev("MENU.kids").values()]
check("right click has one entry for professions", kids() == ["Cid", "Guild professions"])
prof = [k.t for k in ev("MENU.kids[2].kids").values()]
check("with every profession under it", len(prof) == ev("#GuildChronicle.PROFS") and "Guild Alchemist" in prof[0:12] and any(x.startswith("Guild Engineer") and "now Bob" in x for x in prof))
al = prof.index("Guild Alchemist") + 1
ev("MENU.kids[2].kids[%d].set()" % al)
check("menu gives the title", crafter(171) == "Cid" and ev("MENU.kids[2].kids[%d].get()" % al) is True)
ev("MENU.kids[2].kids[%d].set()" % al)
check("menu takes it back", crafter(171) is None)
ev("MYRANK = {'Member', 3}"); rclick(2)
check("members don't get the professions entry", kids() == ["Cid"])

# left click: passed on to the same member in Blizzard's list
ev("CARD = "+UIX+"card; ROW2 = "+UIX+"memberList.rows[2]; SB = CommunitiesFrame.MemberList.ScrollBox; "+UIX+"PlaceCard(ROW2)")
check("button lies over the row", ev("CARD:IsShown() and CARD.row == ROW2 and CARD.w == 400 and CARD.attr.type1") == "click")
ev("SB.rows = { { memberInfo = { guid = 'G1' }, id = 1 }, { memberInfo = { guid = ROW2.member.id }, professionId = 5 }, { memberInfo = { guid = ROW2.member.id }, id = 3 }, {} }; CARD.scripts.PreClick(CARD, 'LeftButton')")
check("left click goes to that member's own row", ev("CARD.attr.clickbutton1.id") == 3)
ev("SB.rows = {}; CARD.scripts.PreClick(CARD, 'LeftButton')")
check("offline members hidden: turns them on", ev("CARD.attr.clickbutton1 == CommunitiesFrame.MemberList.ShowOfflineButton"))
ev("CommunitiesFrame.MemberList.ShowOfflineButton.checked = true; CARD.scripts.PreClick(CARD, 'LeftButton'); CARD.scripts.PostClick(CARD, 'LeftButton')")
check("nothing to click: says so, never clicks the last one", ev("CARD.attr.clickbutton1") is None and "Couldn't open" in ev("PRINTED[#PRINTED]"))
ev("GetNumGuildMembers = function() return 64 end; "+UIX+"FitTheirList(true)")
check("their list shrinks so everybody has a row", 340 / ev("SB.scale") >= 64 * 20)
ev(UIX+"FitTheirList(false)"); check("and goes back", ev("SB.scale") == 1)
ev("MENU = nil; CARD.scripts.PostClick(CARD, 'RightButton')"); check("right click on the button opens the menu", ev("MENU ~= nil"))
ev("CARD:Hide(); COMBAT = true; "+UIX+"PlaceCard(ROW2)"); check("never touched in combat", not ev("CARD:IsShown()")); ev("COMBAT = false")
check("roster not polluted", ev("GuildChronicle.Guild().roster.G2.profs == nil and rawget(GuildChronicle.Guild().roster.G2, 'titles') == nil"))
ev("NOW = NOW + 120"); scan(R[0] % 34, R[2] % 42, R[3], '{name="Fay", rank="Member", ri=3, lvl=9, guid="G9", online=true}')
check("crafter who left no longer shown", crafter(202) is None and ev("GuildChronicle.Guild().profs.G2 == nil"))

# Forever's guild list says rank 1 for everyone
ev("GuildChronicleArmoury = { t = NOW, guilds = { ['Thunder Hooves'] = { ['Cid'] = { t = 9, list = { { id=171, r=211, m=225 } } } } } }")
ev("SAVED = GuildChronicle.Guild().profs.G3; GuildChronicle.Guild().profs.G3 = { game = { t = NOW, list = { { id=171, r=1 }, { id=182, r=1 } } } }")
c = profs("G3", "Cid")
check("rank 1 from the game doesn't hide the real level", c.list[1].r == 211 and c.list[1].m == 225 and c.src == "armoury" and c.t == 9)
check("a profession only the game knows has no made-up level", c.list[2].id == 182 and c.list[2].r is None)
ptext = lambda lvl, arm=True: ev("(function() local keep = GuildChronicleArmoury; if not %s then GuildChronicleArmoury = nil end local t = %sProfText({ lvl = %d, profs = { list = { { id=171 }, { id=182 } } } }); GuildChronicleArmoury = keep; return t end)()" % (str(arm).lower(), UIX, lvl))
check("missing levels say why, once", ptext(6).count("Below level 10") == 1 and "Not in Armoury yet" in ptext(15) and "Level not known" in ptext(15, False) and "?" not in ptext(6))
check("nobody gets a question mark", ev(UIX+"ProfText({ lvl = 5 })") == "|cff888888None known|r")
ev("TIP = {}; T_ADD = GameTooltip.AddLine; GameTooltip.AddLine = function(_, t) TIP[#TIP+1] = t end; "+UIX+"FillMember("+UIX+"memberList.rows[1], { id='G3', name='Cid', lvl=6, class='PRIEST', profs = { t = NOW, src = 'game', list = { { id=171 } } } }); "+UIX+"memberList.rows[1].scripts.OnEnter("+UIX+"memberList.rows[1])")
check("tooltip explains it", any("from level 10" in t for t in ev("TIP").values()) and not any("?" in t for t in ev("TIP").values()))
ev("GuildChronicle.Guild().profs.G3 = SAVED")

# passing the Armoury on
ev("NOW = NOW + 120; MYRANK = {'Officer', 1}"); scan(R[0] % 34, R[1], R[2] % 42, R[3])
ev("""FILE = { t = NOW, guilds = { ['Thunder Hooves'] = {
  ['Bob'] = { t = NOW - 500, at = NOW - 90, ilvl = 61, spec = 'Fury 31, Arms 20', list = { { id=202, r=300, m=300, s='Gnomish Engineer' } }, sec = { { id=185, r=299, m=300 } } },
  ['Cid'] = { t = NOW - 400, at = NOW - 80, list = { { id=171, r=211, m=225 } }, sec = {} } } } }
GuildChronicleArmoury = FILE; GuildChronicle.Guild().armSent = nil; GuildChronicle.Guild().crafters = {}; WIRE = {}""")
ev(W+"SendArmoury('GUILD', nil, 0, true)"); drain(6)
rows = [w[0] for w in wire() if w[0].startswith("A;")]
check("officer's file goes to the guild, oldest first", len(rows) == 2 and "~202:300:300:Gnomish Engineer~185:299:300:~61~Fury 31, Arms 20" in rows[0] and rows[1].startswith("A;G3~"))
ev("WIRE = {}; "+W+"SendArmoury('GUILD', nil, GuildChronicle.Guild().armSent, true)"); drain()
check("same news isn't sent twice", len(wire()) == 0)
ev("MYRANK = {'Member', 3}; "+W+"SendArmoury('GUILD', nil, 0, true)"); drain()
check("members don't send it", len(wire()) == 0)
# now a guildmate with no file and no key
ev("GuildChronicleArmoury = nil; GuildChronicle.Guild().profs = {}")
msg(rows[0], "Eve"); check("not believed from a member", profs("G2", "Bob") is None)
for x in rows: msg(x, "Bob")
b = profs("G2", "Bob")
check("guildmate without a key sees the levels", b.list[1].r == 300 and b.list[1].s == "Gnomish Engineer" and b.sec[1].r == 299 and b.src == "armoury" and profs("G3", "Cid").list[1].r == 211)
a = ev(W+"Armoury(GuildChronicle.Guild(), 'G2', 'Bob')")
check("and item level and talents", a.ilvl == 61 and a.spec == "Fury 31, Arms 20")
check("footer time from the relay", ev(W+"ArmouryTime(GuildChronicle.Guild()) == NOW - 80"))
msg(rows[0].replace("~202:300", "~202:1").replace("~%d~" % ev("NOW - 90"), "~%d~" % ev("NOW - 95")), "Bob")
check("older row ignored", profs("G2", "Bob").list[1].r == 300)
msg("A;G2~1~%d~202:9:9:~~~" % ev("NOW + 99999"), "Bob"); msg("A;G2~x", "Bob"); msg("A;NOBODY~1~2~~~~", "Bob")
check("bad rows ignored", profs("G2", "Bob").list[1].r == 300 and ev("GuildChronicle.Guild().profs.NOBODY == nil"))
ev("MYRANK = {'Officer', 1}; NOW = NOW + 100; WIRE = {}"); msg("H;%d" % ev("NOW - 185"), "Cid"); drain(12)
check("newcomer gets only what they missed", [w[0][:5] for w in wire() if w[0][0] == "A"] == ["A;G3~"] and all(w[2] == "Cid" for w in wire()))

# the shared database
now = ev("NOW"); ev("KEEP = GuildChronicleArmoury; GuildChronicleArmoury = nil; GuildChronicle.Guild().crafters = {}; MYRANK = {'Officer', 1}; GuildChronicle.Guild().profs = {}")
ev("GuildSyncData = { t = %d, guild = 'Thunder Hooves', rows = { 'prof;A;bob;%d;Bob~%d~202:222:225:Gnomish Engineer~185:9:75:~55~Fury 31, Arms 3~Health 1, Rage 2;Str 3', 'title;T;202;%d;G2~Bob~Korix', 'recruit;C;x;1;X~y', 'junk' } }" % (now, now - 60, now - 500, now - 100))
b = profs("G2", "Bob")
check("professions from the database", b.list[1].r == 222 and b.list[1].s == "Gnomish Engineer" and b.src == "armoury" and ev(W+"Armoury(GuildChronicle.Guild(), 'G2', 'Bob').stats[2]") == "Str 3")
ev(W+"ImportCrafters(GuildChronicle.Guild())"); check("titles from the database", crafter(202) == "Bob")
ev("GuildChronicle.officerOf = 'Thunder Hooves'; "+W+"Designate(171, 'G3')"); G.GuildChronicle.profEvents.scripts.OnEvent(None, "PLAYER_LOGOUT")
check("only new titles go out", ev("#GuildChronicleOut") == 1 and ev("GuildChronicleOut[1]").startswith("GS1;Thunder Hooves;title;T;171;") and ev("GuildChronicleOut[1]").endswith("G3~Cid~Annie Oak"))
ev("GuildSyncData = { t = 1, guild = 'Other Guild', rows = GuildSyncData.rows }"); check("another guild's data is ignored", profs("G2", "Bob") is None)
ev("GuildSyncData = nil"); G.GuildChronicle.profEvents.scripts.OnEvent(None, "PLAYER_LOGOUT"); check("nothing saved without Connect", ev("GuildChronicleOut") is None)
ev("GuildChronicleArmoury = KEEP; GuildChronicle.Guild().crafters = {}; drainx = nil"); drain(10)

# resizing columns
widths = lambda: [int(v) for v in ev(UIX+"ColWidths()").values()]
shown = lambda: [int(ev(UIX+"colHeads[%d].w" % i)) for i in range(1, 8)]
def drag(i, dx):      # in page units; the cursor is in screen pixels, here at half scale
    ev("CURSOR = 100; E = "+UIX+"colEdges[%d]; E.scripts.OnMouseDown(E, 'LeftButton')" % i)
    ev("CURSOR = 100 + %f; E.scripts.OnUpdate(E)" % (dx * 0.5)); ev("E.scripts.OnMouseUp(E)")
START = [42, 42, 122, 96, 74, 66, 146]
check("same order as Blizzard's roster", [ev(UIX+"colHeads[%d].text" % i) for i in range(1, 8)] == ["Level", "Class", "Name", "Zone", "Rank", "Note", "Professions"])
check("normal widths", widths() == START == shown())
drag(3, 20)
check("widening pushes the others along", widths() == [42, 42, 142, 96, 74, 66, 126] == shown())
check("text moves with its column", ev(UIX+"memberList.rows[1].seen.points[1][4]") == 234 and ev(UIX+"memberList.rows[1].name.w") == 132 and ev("#"+UIX+"memberList.rows[1].seen.points") == 1)
drag(3, -30)
check("narrowing gives the room back", widths() == [42, 42, 112, 96, 74, 66, 156])
drag(4, 9999)
check("stops at the page edge", widths() == [42, 42, 112, 302, 30, 30, 30])
drag(3, -9999)
check("never narrower than the minimum", widths()[2] == 30 and sum(widths()) == 588)
ev("E = "+UIX+"colEdges[1]; E.scripts.OnClick(E, 'RightButton')")
check("right-click resets", widths() == START == shown() and ev("GuildChronicle.S().cols == nil"))
drag(2, 0.5)
check("a plain click changes nothing", ev("GuildChronicle.S().cols == nil"))
ev("E = "+UIX+"colEdges[3]; E.scripts.OnDoubleClick(E, 'LeftButton')")
check("double-click fits the longest name", widths()[2] == len("Annie Oak") * 6 + 12 and sum(widths()) == 588)
ev("E.scripts.OnMouseDown(E, 'LeftButton'); CURSOR = CURSOR + 20; E.scripts.OnUpdate(E); function IsMouseButtonDown() return false end; E.scripts.OnUpdate(E); IsMouseButtonDown = nil")
check("letting go off the edge still ends the drag", ev("E.start == nil and E.scripts.OnUpdate == nil") and widths()[2] == 106)
ev("GuildChronicle.S().cols = { 5, 'x' }")
check("broken saved widths ignored", widths() == START)
ev("GuildChronicle.S().cols = { 126, 46, 84, 188, 74, 70 }")
check("widths from the old column order ignored", widths() == START)
ev("GuildChronicle.S().cols = nil; "+UIX+"LayoutCols()")

# the Armoury helper, against a pretend API
sys.path.insert(0, os.path.join(ROOT, "tools")); import armoury, tempfile
SV = 'GuildChronicleDB = {\n["settings"] = {\n["label"] = "SP",\n},\n["guilds"] = {\n["Thunder \\"X\\" Hooves"] = {\n["log"] = {\n{\n["to"] = "a } { brace",\n},\n},\n["roster"] = {\n["G"] = {\n},\n},\n},\n["Second"] = {\n},\n},\n["other"] = {\n},\n}\n'
check("guild names from saved data", armoury.guild_names(SV) == ['Thunder "X" Hooves', "Second"])
CH = "/profile/wow/character/bob-tëst"
calls = []
PAGES = {"/data/wow/guild/thunder-hooves/roster": {"members": [
            {"character": {"name": "Bob", "surname": "Tëst", "id": 1, "slug": "bob-tëst", "level": 60}},
            {"character": {"name": "Low", "surname": "Level", "id": 2, "slug": "low-level", "level": 5}},
            {"character": {"name": "Private", "surname": "Person", "id": 3, "slug": "private-person", "level": 60}}]},
    CH: {"level": 60, "last_login_timestamp": 1799990000000, "equipped_item_level": 63},
    CH + "/professions": {"primaries": [{"profession": {"id": 202, "name": "Engineering"}, "skill_points": 300, "max_skill_points": 300, "specialization": {"name": "Gnomish Engineer"}},
            {"profession": {"id": 186}, "tiers": [{"skill_points": 275, "max_skill_points": 300, "tier": {"id": 1}}]}]},
    CH + "/specializations": {"specialization_groups": [{"is_active": False}, {"is_active": True, "specializations": [{"specialization_name": "Arms", "spent_points": 20}, {"specialization_name": "Fury", "spent_points": 31}]}]},
    CH + "/statistics": {"health": 4200, "power": 100, "power_type": {"name": "Rage"}, "armor": {"base": 1, "effective": 5100}, "strength": {"base": 100, "effective": 210}}}
get = lambda p: (calls.append(p), PAGES.get(p))[1]
data, cache = armoury.fetch(get, ["Thunder Hooves", "Gone"], {}, 1800000000, lambda s: None)
check("helper picks out one member", list(data["Thunder Hooves"]) == ["Bob Tëst"] and "Gone" not in data and not any("low-level" in c for c in calls))
calls.clear(); armoury.fetch(get, ["Thunder Hooves"], cache, 1800000100, lambda s: None)
check("unchanged characters not fetched again", len(calls) == 3)
_, c2 = armoury.fetch(get, ["Thunder Hooves"], cache, 1800099999, lambda s: None, lambda: 5)
check("a second look that finds nothing new isn't news", c2["1"]["row"]["at"] == cache["1"]["row"]["at"])
PAGES[CH + "/professions"]["primaries"][0]["skill_points"] = 299
_, c3 = armoury.fetch(get, ["Thunder Hooves"], cache, 1800099999, lambda s: None, lambda: 5)
check("a changed skill is", c3["1"]["row"]["at"] == 5)
with tempfile.TemporaryDirectory() as d:
    os.makedirs(os.path.join(d, "Interface", "AddOns")); armoury.save(d, data, 1800000000)
    src = open(os.path.join(d, "Interface", "AddOns", "GuildChronicle_Armoury", "Data.lua"), encoding="utf-8").read()
lua.execute(src)
a = ev("GuildChronicle.Armoury(nil, nil, 'Bob Tëst')")
check("file loads in the game's Lua", a.ilvl == 63 and a.spec == "Fury 31, Arms 20" and a.list[2].r == 275 and a.sec[1] is None and a.stats[1] == "Health 4,200, Rage 100, Armor 5,100" and a.stats[2] == "Str 210")
check("names can't break out of the file", ev('(%s)' % armoury.lua('x"] = os |cff\n\\')) == 'x"] = os |cff\n\\')

n = ev("#CommunitiesFrame.kids"); G.GuildTabs.watcher.scripts.OnEvent(None, "ADDON_LOADED", "Blizzard_Communities")
check("attaches once", ev("#CommunitiesFrame.kids") == n)
ev("IN_GUILD = false; PRINTED = {}; "+UIX+"Open()")
check("no guild message", "not in a guild" in ev("PRINTED[1]"))

# ---------- Blizzard's Preferred Play Styles tab
ev("IN_GUILD = true; CF = CommunitiesFrame; CF.isGuild = true; OLDTABS = CF.UpdateCommunitiesTabs; PT = CF.GuildPreferredPlaySettingsTab")
ev("PLACE = function() CF:UpdateCommunitiesTabs(); PT.shown = true; GuildTabs.Place() end; PLACE()")
under = lambda k: ev("rawequal("+UIX+"page.sideTab.points[1][2], CF.%s)" % k)
check("play styles tab hidden, ours moves up", not ev("PT:IsShown()") and under("GuildInfoTab"))
ev("SlashCmdList.GUILDCHRONICLE('playstyles on'); PLACE()")
check("and back on request", ev("PT:IsShown()") and under("GuildPreferredPlaySettingsTab"))
ev("SlashCmdList.GUILDCHRONICLE('playstyles off'); PLACE()"); check("and off again", not ev("PT:IsShown()"))

# ---------- mains and alts, from the guild notes
eq = lambda name, a, b: check(name + ("" if a == b else ": %r" % (a,)), a == b)
def people(*rows):      # name, note, rank, rank index, level, days since seen (0 = online)
    ev("LINKG = { log = {}, roster = { %s } }; GuildChronicle.ForgetLinks()" % ",".join(
        "['%s']={name='%s',note=[[%s]],rank='%s',ri=%d,lvl=%d,class='MAGE',online=%s,seen=NOW-%d*86400}" % (r[0].replace('Hanthoril Bark', 'Han2').split()[0].upper(), r[0], r[1], r[2], r[3], r[4], "true" if r[5] == 0 else "false", r[5]) for r in rows))
main = lambda k: ev("LINKG.roster[GuildChronicle.MainOf(LINKG, '%s')].name" % k)
O, OA, I = ("Officer", 1), ("Officer Alt", 2), ("Initiate", 6)
people(("Sylas Rotmaw", "2nd guild member to hit 60.", *O, 60, 1), ("Varzul Storm", "Sylas' Alt.", *OA, 30, 0), ("Raku Horn", "alt of Sylas", *I, 25, 5), ("Zul Tusk", "main: Sylas Rotmaw", *OA, 14, 3),
       ("Radik Lord", "", *O, 36, 0), ("Gromir Cryp", "Radik’s alt", *OA, 34, 7), ("Aldric Light", "Groms alt", *OA, 20, 9),
       ("Kreptor Kush", "Arlen alt", *O, 60, 2), ("Arlen Smith", "Kreptor's Alt.", *OA, 40, 1), ("Skar Mast", "Arlen's alt.", "Veteran", 3, 30, 4),
       ("Not Mymane", "Sazriel", *OA, 20, 1), ("Sazriel Hex", "Warchief's Consort.", *O, 60, 1), ("Hanthoril Grim", "", *O, 60, 1), ("Hanthoril Bark", "", *O, 50, 1),
       ("Bob Twin", "Hanthoril's alt", *I, 9, 1), ("Al Gone", "Nobody's alt", *I, 9, 1), ("Walt Halt", "Altogether nice", *I, 9, 1), ("Plain Name", "Sazriel", *I, 9, 1))
check("notes written different ways", [main(k) for k in ("VARZUL", "RAKU", "ZUL", "NOT")] == ["Sylas Rotmaw"] * 3 + ["Sazriel Hex"])
eq("curly apostrophe", main("GROMIR"), "Radik Lord"); eq("short name, and an alt of an alt", main("ALDRIC"), "Radik Lord")
check("two notes pointing at each other", [main(k) for k in ("KREPTOR", "ARLEN", "SKAR")] == ["Kreptor Kush"] * 3)
check("unclear or unrelated notes link nobody", [main(k) for k in ("BOB", "AL", "WALT", "PLAIN", "SYLAS")] == ["Bob Twin", "Al Gone", "Walt Halt", "Plain Name", "Sylas Rotmaw"])
eq("people counted", ev("select(2, GuildChronicle.People(LINKG))"), 10)
check("last on is any of their characters", ev("GuildChronicle.LastOn(LINKG, GuildChronicle.People(LINKG).SYLAS).name") == "Varzul Storm")
ev(UIX+"memberFilter = 'all'; "+UIX+"search = ''; "+UIX+"memberSort = 'name'; "+UIX+"open = {}")
rows = lambda: [m.name for m in ev(UIX+"MemberData(LINKG)").values()]
check("one row per person", len(rows()) == 10 and "Varzul Storm" not in rows() and "Sylas Rotmaw" in rows())
ev(UIX+"open = { SYLAS = true }"); x = rows(); i = x.index("Sylas Rotmaw")
check("opens to show the alts, highest level first", x[i+1:i+4] == ["Varzul Storm", "Raku Horn", "Zul Tusk"])
ev("for _, m in ipairs("+UIX+"MemberData(LINKG)) do if m.id == 'SYLAS' then ROWM = m end end; "+UIX+"FillMember("+UIX+"fitRow, ROWM)")
check("row says which one is on", "On Varzul" in ev(UIX+"fitRow.seen:GetText()") and "+3" in ev(UIX+"fitRow.name:GetText()") and ev(UIX+"fitRow.fold:IsShown()"))
cell = lambda k: ev("table.concat("+UIX+"fitRow.%s.color, ',')" % k)
check("someone on an alt counts as online", cell("lvl") == "1,1,1,1")
ev("ROWM = setmetatable({ last = { name = 'Sylas Rotmaw', online = false, seen = NOW - 40*86400 }, titles = { GuildChronicle.PROFS[1] } }, { __index = ROWM }); "+UIX+"FillMember("+UIX+"fitRow, ROWM)")
check("offline is grey all the way across", all(cell(k) == "0.5,0.5,0.5,1" and "|c" not in ev(UIX+"fitRow.%s.text" % k) for k in ("lvl", "name", "seen", "rank", "note", "prof")))
ev("ROWM = { id = 'Z', name = 'Zed', online = true, zone = 'Durotar', class = 'MAGE' }; "+UIX+"FillMember("+UIX+"fitRow, ROWM)")
check("online shows the zone", ev(UIX+"fitRow.seen.text") == "Durotar" and cell("seen") == "1,1,1,1")
ev(UIX+"fitRow.member = { id = 'SYLAS' }"); ev(UIX+"fitRow.fold:Click()"); check("the + closes it again", ev(UIX+"open.SYLAS") is None)
ev(UIX+"memberFilter = 'away'"); 
people(("Ann Away", "", *I, 9, 40), ("Bea Busy", "Ann's alt", *I, 9, 0), ("Cat Gone", "", *I, 9, 40), ("Dee Gone", "Cat's alt", *I, 9, 20))
eq("away means the whole person", rows(), ["Cat Gone"])
ev(UIX+"memberFilter = 'chars'"); eq("every character on request", len(rows()), 4)
ev(UIX+"memberFilter = 'all'; "+UIX+"search = 'ann away'"); eq("searching a main finds the alts too", rows(), ["Ann Away", "Bea Busy"])
ev(UIX+"search = ''; "+UIX+"memberSort = 'seen'; GuildChronicle.ForgetLinks()")

# ---------- the main's name in chat
people(("Kreptor Kush", "", *O, 60, 2), ("Arlen Smith", "Kreptor's Alt.", *OA, 40, 1))
ev("OLDGUILD = GuildChronicle.Guild; GuildChronicle.Guild = function() return LINKG end")
said = lambda guid, extra="nil": ev("NAMEFILTER('CHAT_MSG_PARTY', 'Arlen Smith', 'hi', 'Arlen Smith', '', '', '', '', 0, 0, '', 0, 1, %s, nil, false, %s)" % (guid, extra))
eq("alt's main shown", said("'ARLEN'"), "Arlen Smith |cffaaaaaa(Kreptor)|r")
check("mains, strangers and system lines left alone", said("'KREPTOR'") is None and said("'X'") is None and said("nil") is None)
eq("from Discord", said("''", "{ userID = 7, lastOnlineGUID = 'ARLEN' }"), "Arlen Smith |cffaaaaaa(Kreptor)|r")
ev("SlashCmdList.GUILDCHRONICLE('names off')"); check("can be turned off", said("'ARLEN'") is None); ev("SlashCmdList.GUILDCHRONICLE('names on'); GuildChronicle.Guild = OLDGUILD")

print("\n%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)

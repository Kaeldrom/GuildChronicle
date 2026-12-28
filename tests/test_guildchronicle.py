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
function Widget:CreateFontString(a, b, c) return NewRegion(self, "FontString", a, b, c) end
function Widget:CreateTexture(a, b, c) return NewRegion(self, "Texture", a, b, c) end
function Widget:SetText(t) self.text = t end
function Widget:GetText() return self.text or "" end
function Widget:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Widget:Hide() self.shown = false end
function Widget:IsShown() return self.shown == true end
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
for fn in ("GuildTabs.lua", "Core.lua", "Stats.lua", "Window.lua"):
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
ev(UIX+"page.sideTab:Click(); CommunitiesFrame.isGuild = false; CommunitiesFrame:UpdateCommunitiesTabs()")
check("hidden for a community", ev("not GuildChronicleFrame:IsShown() and not "+UIX+"page.sideTab:IsShown()"))
ev("CommunitiesFrame.isGuild = true; CommunitiesFrame:UpdateCommunitiesTabs(); "+UIX+"page.sideTab:Click()")
for k in ("24h", "7d", "30d", "login"):
    ev("GuildChronicle.S().range = '%s'; %sRefresh()" % (k, UIX))
    check("dashboard renders " + k, ev(UIX+"tiles.levels.value:GetText()") == str(int(stat("levels", k))))
for tab in ("activity", "members", "loot"):
    ev(UIX+"ShowTab('%s')" % tab)
    check("tab %s renders" % tab, ev(UIX+"pages.%s:IsShown()" % tab))
check("loot tab label", ev(UIX+"tabs.loot:GetText()") == "Raid DKP")
ev(UIX+"ShowTab('activity')")
check("activity grouped by day", ev(UIX+"activityList.rows[1].head:GetText()") == "Today" and ev(UIX+"activityList.rows[2].what:GetText()") != "")
ev(UIX+"filter = 'ranks'")
check("filter ranks", ev("(function() for _, e in ipairs("+UIX+"ActivityData(GuildChronicle.Guild())) do if GuildChronicle.KINDS[e.k].cat ~= 'ranks' then return false end end return true end)()"))
ev(UIX+"filter = 'all'; "+UIX+"search = 'dee'")
check("search", "Dee" in ev("GuildChronicle.Describe("+UIX+"ActivityData(GuildChronicle.Guild())[1])"))
ev(UIX+"search = ''; "+UIX+"ShowTab('members')")
check("members summary", "4 members" in ev(UIX+"foot:GetText()"))
ev("GuildChronicle.Guild().roster.G2.seen = NOW - 20*86400; "+UIX+"inactiveOnly = true; "+UIX+"Refresh()")
check("inactive filter", ev("#"+UIX+"memberList.data") == 1 and ev(UIX+"memberList.data[1].name") == "Bob")
ev(UIX+"inactiveOnly = false; "+UIX+"ShowTab('loot')")
check("standings shown", ev(UIX+"standList.rows[1].name:GetText()") == "Player29")
ev(UIX+"standList.rows[1]:Click()")
check("select name", ev(UIX+"pickedName") == "Player29")
check("list scrolls", ev("(function() local l = "+UIX+"standList; l:Scroll(5); return l.offset end)()") == 5)
n = ev("#CommunitiesFrame.kids"); G.GuildTabs.watcher.scripts.OnEvent(None, "ADDON_LOADED", "Blizzard_Communities")
check("attaches once", ev("#CommunitiesFrame.kids") == n)
ev("IN_GUILD = false; PRINTED = {}; "+UIX+"Open()")
check("no guild message", "not in a guild" in ev("PRINTED[1]"))

print("\n%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)

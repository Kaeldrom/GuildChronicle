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
function Widget:IsVisible() return self.shown == true and (not self.parent or self.parent:IsVisible()) end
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
  if template == "InsetFrameTemplate" then f.Bg = CreateFrame("Texture", nil, f) end
  if template == "UICheckButtonTemplate" then f.Text = CreateFrame("FontString", nil, f); f.Text.points = { { "LEFT", f, "RIGHT", -2, 0 } } end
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
  local mf = CreateFrame("Frame", nil, c.Chat, "blizzard"); c.Chat.MessageFrame = mf; mf.visibleLines = {}
  function mf:AddOnDisplayRefreshedCallback(fn) CHATDRAWN = fn end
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
lua.execute(MOCK); lua.execute("EventRegistry = { RegisterCallback = function(_, e, fn) if e == 'SetItemRef' then LINKED = fn end end }")
for fn in ("GuildTabs.lua", "Core.lua", "Stats.lua", "Professions.lua", "Pvp.lua", "Hunt.lua", "Window.lua", "Settings.lua"):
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
ATOP = lambda: ev("(function() local b, c = "+UIX+"page.sideTab, CommunitiesFrame.ChatTab; return b.points[1][2] == CommunitiesFrame and b.points[1][3] == 'TOPRIGHT' and #c.points == 1 and rawequal(c.points[1][2], b) end)()")
CHATHOME = lambda: ev("(function() local p = CommunitiesFrame.ChatTab.points; return #p == 1 and p[1][2] == CommunitiesFrame and p[1][3] == 'TOPRIGHT' and p[1][5] == -36 end)()")
check("side tab at the top, Blizzard's below it", ev(UIX+"page.sideTab:IsShown()") and ATOP())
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
check("hidden for a community", ev("not GuildChronicleFrame:IsShown() and not "+UIX+"page.sideTab:IsShown()")); check("with the Chat tab back in its place", CHATHOME())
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
check("nobody gets a question mark", ev(UIX+"ProfText({ lvl = 5 })") == "None known")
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
shown = lambda: [int(ev(UIX+"colHeads[%d].w" % i)) - (2 if i < 7 else 0) for i in range(1, 8)]      # headings overlap by 2
def drag(i, dx):      # in page units; the cursor is in screen pixels, here at half scale
    ev("CURSOR = 100; E = "+UIX+"colEdges[%d]; E.scripts.OnMouseDown(E, 'LeftButton')" % i)
    ev("CURSOR = 100 + %f; E.scripts.OnUpdate(E)" % (dx * 0.5)); ev("E.scripts.OnMouseUp(E)")
START = [38, 43, 98, 98, 83, 112, 115]
check("same order as Blizzard's roster", [ev(UIX+"colHeads[%d].text" % i) for i in range(1, 8)] == ["Level", "Class", "Name", "Zone", "Rank", "Note", "Professions"])
check("normal widths", widths() == START == shown())
X = lambda f: ev(UIX+"memberList.rows[1].%s.points[1][4]" % f)
check("text and icons exactly where Blizzard's are", [X(f) for f in ("lvl", "cls", "name", "seen", "rank", "note", "prof")] == [4, 52, 86, 189, 286, 369, 482] and [int(ev(UIX+"memberList.rows[1].%s.w" % f)) for f in ("cls", "name", "seen", "rank", "note")] == [16, 95, 90, 75, 93])
drag(3, 20)
check("widening pushes the others along", widths() == [38, 43, 118, 98, 83, 112, 95] == shown())
check("text moves with its column", ev(UIX+"memberList.rows[1].seen.points[1][4]") == 209 and ev(UIX+"memberList.rows[1].name.w") == 115 and ev("#"+UIX+"memberList.rows[1].seen.points") == 1)
drag(3, -30)
check("narrowing gives the room back", widths() == [38, 43, 88, 98, 83, 112, 125])
drag(4, 9999)
check("stops at the page edge", widths() == [38, 43, 88, 328, 30, 30, 30])
drag(3, -9999)
check("never narrower than the minimum", widths()[2] == 30 and sum(widths()) == 587)
ev("E = "+UIX+"colEdges[1]; E.scripts.OnClick(E, 'RightButton')")
check("right-click resets", widths() == START == shown() and ev("GuildChronicle.S().cols == nil"))
drag(2, 0.5)
check("a plain click changes nothing", ev("GuildChronicle.S().cols == nil"))
ev("E = "+UIX+"colEdges[3]; E.scripts.OnDoubleClick(E, 'LeftButton')")
check("double-click fits the longest name", widths()[2] == len("Annie Oak") * 6 + 5 and sum(widths()) == 587)
ev("E.scripts.OnMouseDown(E, 'LeftButton'); CURSOR = CURSOR + 20; E.scripts.OnUpdate(E); function IsMouseButtonDown() return false end; E.scripts.OnUpdate(E); IsMouseButtonDown = nil")
check("letting go off the edge still ends the drag", ev("E.start == nil and E.scripts.OnUpdate == nil") and widths()[2] == 99)
ev("GuildChronicle.S().cols = { 5, 'x' }")
check("broken saved widths ignored", widths() == START)
ev("GuildChronicle.S().cols = { 126, 46, 84, 188, 74, 70 }")
check("widths from the old column order ignored", widths() == START)
ev("GuildChronicle.S().cols = nil; "+UIX+"LayoutCols()")

# ---------- Blizzard's look
r1 = lambda: row(1)
ev(UIX+"FillMember("+UIX+"memberList.rows[1], { id='G1', name='Annie Oak', lvl=60, class='MAGE', online=true, zone='Durotar', rank='Officer', profs = { list = {} } })")
check("online: white", list(r1().seen.color.values())[:3] == [1, 1, 1] and r1().seen.text == "Durotar")
ev("TimeUtil = { GetRecentTimeDate = function(y, m, d, h) return y .. '/' .. m .. '/' .. d .. '/' .. h end }")
ev(UIX+"FillMember("+UIX+"memberList.rows[1], { id='G1', name='Annie Oak', lvl=60, class='MAGE', seen = NOW - 86400 * (365 + 65) - 7300, rank='Officer' })")
check("offline: grey all over, in Blizzard's words", all(list(getattr(r1(), f).color.values())[:3] == [0.5] * 3 for f in ("name", "lvl", "seen", "rank", "note", "prof")) and r1().seen.text == "1/2/5/2")
ev("TimeUtil = nil")
ev('''Enum = { ClubRoleIdentifier = { Owner = 1, Leader = 2, Moderator = 3 }, ClubMemberPresence = { Away = 4, Busy = 5 } }
C_Club = { GetGuildClubId = function() return 'C' end, GetClubMembers = function() return { 1, 2 } end,
  GetMemberInfo = function(_, i) return i == 1 and { guid = 'G1', role = 1, presence = 4 } or { guid = 'G2', role = 3 } end }; NOW = NOW + 11''')
ev(UIX+"FillMember("+UIX+"memberList.rows[1], { id='G1', name='Annie Oak', online=true })")
check("leader's crown and away icon", "LeaderIcon" in r1().lead.tex and r1().status.shown and X("name") == 102 and X("lead") == 102 + 54 and r1().name.w == 55)
ev(UIX+"FillMember("+UIX+"memberList.rows[1], { id='G3', name='Cid', online=true })")
check("nobody else has one", not r1().lead.shown and not r1().status.shown and X("name") == 86)
ev("NOW = NOW + 11; C_Club = nil; Enum = nil; "+UIX+"roster:Open(); "+UIX+"Refresh()")
n = ev("#"+UIX+"memberList.data")
ev("OC = "+UIX+"offlineCheck; OC.checked = false; OC:Click()")
on = [m.name for m in ev(UIX+"memberList.data").values()]
check("Show Offline off leaves who's on", 0 < len(on) < n and all((m.last or m).online for m in ev(UIX+"memberList.data").values()))
ev("OC.checked = true; OC:Click()"); check("and back", ev("#"+UIX+"memberList.data") == n)

def tex(o): return [(k.tex, k.points) for k in o.kids.values() if k.kind == "Texture" and k.tex]
check("Blizzard's dark marble behind both lists", all(any("Marble" in t for t, _ in tex(ev(UIX+f))) for f in ("roster.frame", "chatFrame")) and not any("Rock" in t for t, _ in tex(ev(UIX+"chatFrame"))))
check("the roster button starts after the words Show Offline", ev("(function() for _, k in ipairs("+UIX+"roster.frame.kids) do if k.text == \"Blizzard's roster\" then return k.points[1][2] == OC.Text and k.points[1][3] == 'RIGHT' and k.points[1][4] > 0 end end end)()") is True)

# ---------- the Chat tab
ev("KEEPG = GuildChronicle.Guild().roster; GuildChronicle.Guild().roster = { A = { name = 'Big Main', class = 'MAGE', lvl = 60, ri = 1, rank = 'x', seen = NOW - 900 }, B = { name = 'Small Alt', class = 'ROGUE', lvl = 20, ri = 3, rank = 'x', note = 'alt of Big Main', online = true }, C = { name = 'Zed Away', class = 'ROGUE', lvl = 9, ri = 3, rank = 'x', seen = 5 }, D = { name = 'Amy Off', class = 'ROGUE', lvl = 9, ri = 3, rank = 'x', seen = NOW } }; GuildChronicle.ForgetLinks()")
LINK = "[|HplayerCommunity:Small Alt:12:1:99:3|h|cfffff468Small Alt|r|h]: hello [Big Main]"
line = lambda t: ev("(function(t) return GuildChronicle.ChatLine(t) end)")(t)
check("main's name after an alt's in the Chat tab", line(LINK) == "[|HplayerCommunity:Small Alt:12:1:99:3|h|cfffff468Small Alt|r |cffaaaaaa(Big)|r|h]: hello [Big Main]")
check("mains, strangers and plain lines untouched", all(line(t) == t for t in (LINK.replace("Small Alt", "Big Main"), LINK.replace("Small Alt", "Some One"), "Today", "")))
ev("C_Club = { GetMessageInfo = function(c, s, m) assert(c == '12' and s == '1' and m.epoch == 99 and m.position == 3); return { author = { discordInfo = { lastOnlineGUID = 'B' } } } end }")
check("Discord names too", line("[|HdiscorduserCommunity:7:8:12:1:99:3|hNick|h]: hi") == "[|HdiscorduserCommunity:7:8:12:1:99:3|hNick |cffaaaaaa(Big)|r|h]: hi")
ev("C_Club = nil; CommunitiesFrame.RosterTab:Click(); CommunitiesFrame.ChatTab:Click()")
ev("local l = CreateFrame('FontString'); l:SetText(%r); CommunitiesFrame.Chat.MessageFrame.visibleLines = { l }; LINE = l; CHATDRAWN(CommunitiesFrame.Chat.MessageFrame)" % LINK)
check("drawn lines get it", "(Big)" in ev("LINE.text"))
ev("GuildChronicle.S().chatMains = false; LINE:SetText(%r); CHATDRAWN(CommunitiesFrame.Chat.MessageFrame); GuildChronicle.S().chatMains = true" % LINK)
check("unless it's switched off", ev("LINE.text") == LINK)
names = lambda: [m.name for m in ev(UIX+"chatList.data").values()]
check("list beside the chat: the character they're on, online first", ev(UIX+"chatFrame:IsShown()") and names() == ["Small Alt", "Amy Off", "Zed Away"])
c1 = lambda i: ev(UIX+"chatList.rows[%d]" % i)
check("with their main in grey, and nothing to open", c1(1).name.text == "Small Alt" and c1(1).who.text == "Big" and not c1(1).fold.shown and list(c1(1).name.color.values())[:3] != [0.5] * 3)
check("nothing beside a main, and its name gets the room", c1(2).who.text == "" and c1(2).name.w == 130 and c1(1).name.w + c1(1).who.w <= 130)
ev("GuildChronicle.Guild().roster.B.name = 'Big Alt'; "+UIX+"Refresh()"); check("just 'alt' if the first names match", c1(1).who.text == "alt"); ev("GuildChronicle.Guild().roster.B.name = 'Small Alt'")
ev("GuildChronicle.Guild().roster.A.online = true; "+UIX+"Refresh()"); check("both, when two of theirs are on", names() == ["Big Main", "Small Alt", "Amy Off", "Zed Away"])
ev("GuildChronicle.Guild().roster.A.online = nil; GuildChronicle.Guild().roster.B.online = nil; GuildChronicle.Guild().roster.B.seen = NOW - 5; "+UIX+"Refresh()"); check("offline: the one they were last on", names() == ["Amy Off", "Small Alt", "Zed Away"]); ev("GuildChronicle.Guild().roster.B.online = true; "+UIX+"Refresh()")
ev(UIX+"search = 'zzz'; "+UIX+"Refresh()"); check("the Roster's search doesn't empty it", len(names()) == 3); ev(UIX+"search = ''")
check("Blizzard's rows underneath stay reachable", ev("(function() local b = "+UIX+"chatList.box; b.hooks.OnShow(b); return CommunitiesFrame.MemberList.ScrollBox.scale end)()") < 1)
ev("CommunitiesFrame.RosterTab:Click()"); check("gone on the other tabs", not ev(UIX+"chatFrame:IsShown()"))
ev("CommunitiesFrame.ChatTab:Click(); CommunitiesFrame.isGuild = false; CommunitiesFrame:UpdateCommunitiesTabs()"); check("and for communities", not ev(UIX+"chatFrame:IsShown()"))
ev("CommunitiesFrame.isGuild = true; CommunitiesFrame:UpdateCommunitiesTabs()"); check("back for the guild", ev(UIX+"chatFrame:IsShown()"))
ev("GuildChronicle.SetSetting('chatList', false)"); check("can be switched off", not ev(UIX+"chatFrame:IsShown()"))
ev("GuildChronicle.SetSetting('chatList', true); GuildChronicle.Guild().roster = KEEPG; GuildChronicle.ForgetLinks(); "+UIX+"roster:Open()")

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

# ---------- settings
SM = "GuildChronicle.S().minimap"
ev("""ROWS = {}; OPENED = nil; ACT = {}
local function row(kind) return function(_, s, a, b) ROWS[#ROWS+1] = { kind = kind, s = s, a = a, tip = b or a } end end
Settings = { VarType = { Boolean = "boolean", Number = "number", String = "string" }, RegisterVerticalLayoutCategory = function(n) return { GetID = function() return 77 end }, { AddInitializer = function(_, i) ROWS[#ROWS+1] = i end } end,
  RegisterProxySetting = function(_, var, kind, name, def, get, set) assert(type(def) == kind and type(get()) == kind, var); return { var = var, def = def, get = get, set = set } end,
  CreateCheckbox = row("check"), CreateDropdown = row("drop"), CreateSlider = row("slider"), CreateSliderOptions = function() return { SetLabelFormatter = function() end } end,
  CreateControlTextContainer = function() local d = {}; return { Add = function(_, v) d[#d+1] = v end, GetData = function() return d end } end,
  RegisterAddOnCategory = function() DONE = true end, OpenToCategory = function(id) OPENED = id end }
MinimalSliderWithSteppersMixin = { Label = {} }
function CreateSettingsListSectionHeaderInitializer(n) return { kind = "head" } end
function CreateSettingsButtonInitializer(n, t, f) assert(f); return { kind = "button" } end
Minimap = CreateFrame("Frame"); function Minimap:GetWidth() return 140 end
IN_GUILD = true""")
ev("GuildChronicle.settingsEvents.scripts.OnEvent()")
check("settings page registered with every row", ev("DONE") and ev("#ROWS == #GuildChronicle.SETTINGS_PAGE"))
check("every setting is at its default", ev("(function() for _, r in ipairs(ROWS) do if r.s and r.s.get() ~= r.s.def and not r.s.var:find('LEVELS') and not r.s.var:find('ROSTER') and not r.s.var:find('QUALITY') and not r.s.var:find('SUMMARY') and not r.s.var:find('CHARGES') then return r.s.var end end return true end)()") is True)
check("own minimap button without the library", ev("GuildChronicle.mapButton:IsShown()"))
ev("GuildChronicle.mapButton.scripts.OnClick(nil, 'RightButton')"); check("right click opens the settings", ev("OPENED") == 77)
ev("OPENED = nil; COMBAT = true; GuildChronicle.OpenSettings(); COMBAT = false"); check("not in combat", ev("OPENED") is None)
SET = lambda k, v: ev("GuildChronicle.SetSetting('%s', %s)" % (k, v))
SET("minimap", "false"); check("minimap button hides", not ev("GuildChronicle.mapButton:IsShown()") and ev(SM+".hide") is True); SET("minimap", "true")
SET("roster", "true"); ev("CommunitiesFrame:Show(); "+UIX+"page:Open('activity')"); SET("pageActivity", "false")
check("switching off the open page moves to one that's on", ev(UIX+"page.tab") == "dash" and not ev(UIX+"tabs.activity:IsShown()") and ev("rawequal("+UIX+"tabs.pvp.points[1][2], "+UIX+"tabs.dash)"))
ev(UIX+"page:ShowTab('activity')"); check("and it can't be reached by a link", ev(UIX+"page.tab") == "dash")
SET("pageLoot", "false"); ev("OLDDROPS = #GuildChronicle.Loot().drops; RAID = true; GuildChronicle.OnLoot('x'); RAID = false")
SET("pagePvp", "false"); SET("pageHunt", "false"); SET("pageDash", "false"); check("all off: no side tab", not ev(UIX+"page.sideTab:IsShown()") and not ev(UIX+"page:IsOpen()") and CHATHOME())
ev("PRINTED = {}; "+UIX+"Open()"); check("and /gch says why", "switched off" in ev("PRINTED[1]"))
for k in ("pageDash", "pageActivity", "pageLoot", "pagePvp", "pageHunt"): SET(k, "true")
check("all back on", ATOP() and ev(UIX+"page.sideTab:IsShown()") and ev(UIX+"tabs.activity:IsShown()"))
ev(UIX+"roster:Open()"); SET("roster", "false"); check("roster off gives Blizzard's", not ev(UIX+"roster:IsOpen()")); SET("roster", "true")
ev("WIRE = {}"); SET("shareProfs", "false"); ev("GuildChronicle.SendProfs('GUILD')"); drain(5); check("professions not shared when off", len(wire()) == 0); SET("shareProfs", "true")
ev("GuildChronicle.SetLabel('  E|PGP  ')"); check("points renamed", ev("GuildChronicle.S().label") == "EPGP")
ev("""REG = {}; LIBS = { ["LibDataBroker-1.1"] = { NewDataObject = function(_, n, o) return o end }, ["LibDBIcon-1.0"] = { Register = function(_, n, o, db) REG[1] = o; REG[2] = db end, Refresh = function(_, n, db) REG[3] = db.hide end } }
LibStub = { GetLibrary = function(_, n) return LIBS[n] end }; GuildChronicle.broker = nil; GuildChronicle.mapButton = nil""")
SET("minimap", "false"); check("uses LibDBIcon and LibDataBroker when there", ev("REG[1].type") == "launcher" and ev("rawequal(REG[2], "+SM+")") and ev("REG[3]") is True and ev("GuildChronicle.mapButton") is None)
SET("minimap", "true"); ev("Minimap = nil; LibStub = nil")

n = ev("#CommunitiesFrame.kids"); G.GuildTabs.watcher.scripts.OnEvent(None, "ADDON_LOADED", "Blizzard_Communities")
check("attaches once", ev("#CommunitiesFrame.kids") == n)
ev("IN_GUILD = false; PRINTED = {}; "+UIX+"Open()")
check("no guild message", "not in a guild" in ev("PRINTED[1]"))

# ---------- Blizzard's Preferred Play Styles tab
ev("IN_GUILD = true; CF = CommunitiesFrame; CF.isGuild = true; OLDTABS = CF.UpdateCommunitiesTabs; PT = CF.GuildPreferredPlaySettingsTab")
ev("PLACE = function() CF:UpdateCommunitiesTabs(); PT.shown = true; GuildTabs.Place() end; PLACE()")
check("play styles tab hidden, ours stays on top", not ev("PT:IsShown()") and ATOP())
ev("SlashCmdList.GUILDCHRONICLE('playstyles on'); PLACE()")
check("and back on request", ev("PT:IsShown()") and ATOP())
ev("SlashCmdList.GUILDCHRONICLE('playstyles off'); PLACE()"); check("and off again", not ev("PT:IsShown()"))

# ---------- mains and alts, from the guild notes
eq = lambda name, a, b: check(name + ("" if a == b else ": %r" % (a,)), a == b)
def people(*rows):      # name, note, rank, rank index, level, days since seen (0 = online)
    ev("LINKG = { log = {}, roster = { %s } }; GuildChronicle.ForgetLinks()" % ",".join(
        "['%s']={name='%s',note=[[%s]],rank='%s',ri=%d,lvl=%d,class='MAGE',online=%s,seen=NOW-%d*86400}" % (r[0].replace('Hanthoril Bark', 'Han2').split()[0].upper(), r[0], r[1], r[2], r[3], r[4], "true" if r[5] == 0 else "false", r[5]) for r in rows))
main = lambda k: ev("LINKG.roster[GuildChronicle.MainOf(LINKG, '%s')].name" % k)
O, OA, I = ("Officer", 1), ("Officer Alt", 2), ("Initiate", 6)
people(("Sylas Rotmaw", "2nd guild member to hit 60.", *O, 60, 1), ("Varzul Storm", "Sylas' Alt.", *OA, 30, 0), ("Raku Horn", "alt of Sylas", *I, 25, 5), ("Zul Tusk", "main: Sylas Rotmaw", *OA, 14, 3),
       ("Borin Lord", "", *O, 36, 0), ("Gordak Cryp", "Borin’s alt", *OA, 34, 7), ("Edwin Light", "Gords alt", *OA, 20, 9),
       ("Kreptor Kush", "Arlen alt", *O, 60, 2), ("Arlen Smith", "Kreptor's Alt.", *OA, 40, 1), ("Skar Mast", "Arlen's alt.", "Veteran", 3, 30, 4),
       ("Not Mymane", "Sazriel", *OA, 20, 1), ("Sazriel Hex", "Warchief's Consort.", *O, 60, 1), ("Hanthoril Grim", "", *O, 60, 1), ("Hanthoril Bark", "", *O, 50, 1),
       ("Bob Twin", "Hanthoril's alt", *I, 9, 1), ("Al Gone", "Nobody's alt", *I, 9, 1), ("Walt Halt", "Altogether nice", *I, 9, 1), ("Plain Name", "Sazriel", *I, 9, 1))
check("notes written different ways", [main(k) for k in ("VARZUL", "RAKU", "ZUL", "NOT")] == ["Sylas Rotmaw"] * 3 + ["Sazriel Hex"])
eq("curly apostrophe", main("GORDAK"), "Borin Lord"); eq("short name, and an alt of an alt", main("EDWIN"), "Borin Lord")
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
check("row says which one is on", ev(UIX+"fitRow.seen:GetText()").startswith("On |T") and ev(UIX+"fitRow.seen:GetText()").endswith("|tVarzul") and ev(UIX+"fitRow.name:GetText()") == "Sylas Rotmaw" and ev(UIX+"fitRow.fold:IsShown()"))
cell = lambda k: ev("table.concat("+UIX+"fitRow.%s.color, ',')" % k)
check("someone on an alt counts as online", cell("lvl") == "1,1,1,1")
ev("ROWM = setmetatable({ last = { name = 'Sylas Rotmaw', online = false, seen = NOW - 40*86400 }, titles = { GuildChronicle.PROFS[1] } }, { __index = ROWM }); "+UIX+"FillMember("+UIX+"fitRow, ROWM)")
check("offline is grey all the way across", all(cell(k) == "0.5,0.5,0.5,1" and "|c" not in ev(UIX+"fitRow.%s.text" % k) for k in ("lvl", "name", "seen", "rank", "note", "prof")))
ev("ROWM = { id = 'Z', name = 'Zed', online = true, zone = 'Durotar', class = 'MAGE' }; "+UIX+"FillMember("+UIX+"fitRow, ROWM)")
check("online shows the zone", ev(UIX+"fitRow.seen.text") == "Durotar" and cell("seen") == "1,1,1,1")
ev(UIX+"fitRow.member = { id = 'SYLAS' }"); ev(UIX+"fitRow.fold:Click()"); check("the + closes it again", ev(UIX+"open.SYLAS") is None)
ev(UIX+"memberFilter = 'away'"); 
people(("Ann Away", "", *I, 9, 40), ("Bea Busy", "Ann's alt", *I, 9, 0), ("Cat Gone", "", *I, 9, 40), ("Dee Gone", "Cat's alt", *I, 9, 20))
ev(UIX+"memberFilter = 'all'; GuildChronicle.S().groupAlts = false"); eq("one row per character when grouping is off", len(rows()), 4); ev(UIX+"memberFilter = 'away'; GuildChronicle.S().groupAlts = true")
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

# ---------- PvP
ev("""ROSTERBACK = GuildChronicle.Guild; PG = { log = {}, loot = { points = {}, hist = {}, drops = {}, class = {} }, roster = {
  ['Player-1-A'] = { name = 'Kael', class = 'HUNTER', rank = 'Member', ri = 3, online = true, lvl = 40 },
  ['Player-1-B'] = { name = 'Bob', class = 'MAGE', rank = 'Officer', ri = 1, online = true, lvl = 60 },
  ['Player-1-C'] = { name = 'Cid', class = 'ROGUE', rank = 'Member', ri = 3, online = false, lvl = 50 },
  ['Player-1-D'] = { name = 'Dot', class = 'ROGUE', rank = 'Member', ri = 3, online = false, lvl = 20, note = "Cid's alt" } } }
GuildChronicle.Guild = function() return PG, 'Thunder Hooves' end; GuildChronicle.ForgetLinks()
LIFE = 0; function GetPVPLifetimeStats() return LIFE, 0 end
function UnitGUID(u) return u == 'player' and 'Player-1-A' or u == 'pet' and 'Pet-9' or nil end
function UnitFactionGroup() return 'Horde' end
RESET = 3 * 86400; C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return RESET end }
INFO = { ['Player-9-X'] = { 'Mage', 'MAGE', 'Human', 'Human', 2, 'Foe' }, ['Player-9-H'] = { 'Mage', 'MAGE', 'Orc', 'Orc', 2, 'Pal' } }
function GetPlayerInfoByGUID(id) if INFO[id] then return unpack(INFO[id]) end end
KSAID = {}; SendChatMessage = function(m, c) KSAID[#KSAID+1] = c .. ':' .. m end; timers = {}
PF = GuildChronicle.pvpEvents; PE = function(...) PF.scripts.OnEvent(PF, ...) end""")
W = ev("GuildChronicle.PvpWeek()")
mykb = lambda f: ev("(((PG.pvp or {}).weeks or {})[GuildChronicle.PvpWeek()] or {})['Player-1-A'] and PG.pvp.weeks[GuildChronicle.PvpWeek()]['Player-1-A'].%s or 0" % f)
ev("LIFE = 7; PE('PLAYER_PVP_KILLS_CHANGED')"); check("nothing counted until the game's counter has loaded", mykb("hk") == 0 and ev("PG.pvp") is None)
ev("LIFE = 500; PE('PLAYER_LOGIN'); run_timers()"); check("old kills aren't counted as this week's", mykb("hk") == 0)
ev("LIFE = 503; PE('PLAYER_PVP_KILLS_CHANGED')"); eq("new kills count", mykb("hk"), 3)
ev("PE('PLAYER_PVP_KILLS_CHANGED')"); eq("but only once", mykb("hk"), 3)
ev("LIFE = 0; PE('PLAYER_PVP_KILLS_CHANGED'); LIFE = 504; PE('PLAYER_PVP_KILLS_CHANGED')"); eq("a counter that briefly says 0 does no harm", mykb("hk"), 4)
ev("PE('PARTY_KILL', 'Player-1-A', 'Player-9-X'); PE('PARTY_KILL', 'Pet-9', 'Player-9-X')"); eq("my killing blows and my pet's", mykb("kb"), 2)
ev("PE('PARTY_KILL', 'Player-1-B', 'Player-9-X'); PE('PARTY_KILL', 'Player-1-A', 'Creature-1'); PE('PARTY_KILL', 'Player-1-A', 'Player-9-H')")
eq("not a groupmate's, a beast or our own side", mykb("kb"), 2)
ev("OLDSECRET = issecretvalue; issecretvalue = function(v) return v == 'Player-9-X' end; PE('PARTY_KILL', 'Player-1-A', 'Player-9-X'); issecretvalue = OLDSECRET")
eq("hidden names are skipped without an error", mykb("kb"), 2)
check("my latest, with how many times", ev("GuildChronicle.MyKills(PG)[1].k.name == 'Foe' and GuildChronicle.MyKills(PG)[1].times == 2"))
ev("GuildChronicle.outbox[1] = nil; WIRE = {}; OLDPUSH = GuildChronicle.Push; PUSHED = {}; GuildChronicle.Push = function(t, c, to) PUSHED[#PUSHED+1] = c .. '|' .. (to or '') .. '|' .. t end; run_timers()")
x = list(ev("PUSHED").values()); check("shared once, after a pause", x[:2] == ["GUILD||K;%d~4~2" % W, "GUILD||T;504~2~0~0~0~"] and len(x) == 2)
ev("PUSHED = {}; GuildChronicle.S().sharePvp = false; GuildChronicle.SendKills('GUILD')"); check("not shared when off", ev("#PUSHED") == 0); ev("GuildChronicle.S().sharePvp = true")
msg = lambda who, t: ev("GuildChronicle.OnAddonMessage('GuildChron1', '%s', 'GUILD', '%s')" % (t, who))
msg("Bob", "K;%d~9~1;%d~30~5;%d~99~9" % (W, W-1, W-5)); msg("Bob", "K;%d~8~1" % W); msg("Stranger", "K;%d~99~9" % W); msg("Bob", "K;%d~999999~1" % W)
B = lambda back=0: [(e.place, e.name, e.hk, e.kb) for e in ev("(GuildChronicle.KillBoard(PG, %d))" % back).values()]
eq("guildmates' kills, never going down, strangers and silly numbers ignored", B(), [(1, "Bob", 9, 1), (2, "Kael", 4, 2)])
eq("last week", B(1), [(1, "Bob", 30, 5)])
msg("Bob", "L;%d;Player-1-C~5~1;Player-1-D~4~0;Player-1-A~50~50;Nobody~9~9" % W)
eq("an officer passes on who's offline, alts added to their main, my own left alone", B(), [(1, "Bob", 9, 1), (1, "Cid", 9, 1), (3, "Kael", 4, 2)])
ev("PG.roster['Player-1-B'].rank = 'Member'; PG.roster['Player-1-B'].ri = 3"); msg("Bob", "L;%d;Player-1-C~500~1" % W); eq("but nobody else can", B()[1][2], 9)
ev("PUSHED = {}; GuildChronicle.CanDesignate = (function(old) OLDCAN = old; return function() return true end end)(GuildChronicle.CanDesignate); GuildChronicle.RelayKills('Bob')")
x = ev("PUSHED[1]"); check("what I pass on is only offline people", x.startswith("WHISPER|Bob|L;%d;" % W) and "1-C~5~1" in x and "1-D~4~0" in x and "1-B" not in x and "1-A" not in x)
ev("GuildChronicle.CanDesignate = OLDCAN; GuildChronicle.PostKills(0)"); eq("posting to the guild", ev("KSAID[1]"), "GUILD:Honorable kills this week: 1. Bob 9, 1. Cid 9, 3. Kael 4")
check("opens on all time", ev(UIX+"pvpBack") == "all"); ev("CF.isGuild = true; "+UIX+"pvpBack = 0; "+UIX+"page:Open('pvp'); "+UIX+"RefreshPvp(PG)")
check("page fills in", ev(UIX+"pvpCards[1].big.text") == 22 and ev(UIX+"pvpCards[4].big.text") == 4 and ev(UIX+"pvpCards[4].sub.text").startswith("Number 3 of 3") and ev(UIX+"pvpList.rows[1].name.text") == "Bob" and ev(UIX+"pvpList.rows[1].kb.text") == 1)
ev(UIX+"pvpList.rows[1].scripts.OnEnter("+UIX+"pvpList.rows[1])")
# guildmates without the addon: the Armoury, through the shared database
ev("""ARMBACK = GuildSyncData; ARMROW = function(n, w, a, b) return 'pvp;A;' .. n:lower() .. ';900;' .. n .. '~800~' .. w .. '~' .. a .. '~' .. b end
GuildSyncData = { guild = 'Thunder Hooves', t = 900, rows = { ARMROW('Dot', %d, '20~4~3~2', '7~1~0~5'), ARMROW('Bob', %d, '3~1~1~0', '0~0~0~0'), ARMROW('Kael', %d, '6~2~1~1', '0~0~0~0'),
  ARMROW('Gone', %d, '50~0~0~0', '0~0~0~0'), ARMROW('Cid', %d, '99~0~0~0', '0~0~0~0') } }""" % (W, W, W, W, W-3))
eq("the Armoury counts people without the addon; the higher number wins and they're never added up", B(), [(1, "Cid", 25, 1), (2, "Bob", 9, 1), (3, "Kael", 6, 2)])
eq("its last week too", B(1), [(1, "Bob", 30, 5), (2, "Cid", 7, 0)])
check("battlegrounds and deaths", ev("(function() local e = GuildChronicle.KillBoard(PG, 0)[1]; return e.bg == 4 and e.won == 3 and e.d == 2 end)()"))
ev("LIFE = 505; PE('PLAYER_PVP_KILLS_CHANGED')"); eq("my own live count carries on underneath", (mykb("hk"), B()[2][2]), (5, 6))
ev(UIX+"RefreshPvp(PG); "+UIX+"pvpList.rows[1].scripts.OnEnter("+UIX+"pvpList.rows[1])"); check("shown in the list", ev(UIX+"pvpList.rows[1].bg.text") == 4 and ev(UIX+"pvpList.rows[1].won.text") == 3 and ev(UIX+"pvpList.rows[1].d.text") == 2 and ev(UIX+"pvpList.rows[1].win.text") == "75%" and ev(UIX+"pvpList.rows[1].kd.text") == "12.5")
ev("GuildChronicle.CanDesignate = function() return false end; PUSHED = {}; GuildChronicle.SendArmouryKills(PG)"); eq("only officers pass it on", ev("#PUSHED"), 0)
ev("GuildChronicle.CanDesignate = function() return true end; DONE = nil; GuildChronicle.Push = function(t, c, to, s) PUSHED[#PUSHED+1] = c .. '|' .. t; if s then DONE = s end end; GuildChronicle.SendArmouryKills(PG)")
P = list(ev("PUSHED").values()); check("news goes to the guild, both weeks", len(P) == 2 and P[0].startswith("GUILD|L;%d;" % (W-1)) and ";Player-1-D~7~0~1~0~5" in P[0] and ";Player-1-D~20~0~4~3~2" in P[1] and ";Player-1-B~9~1~1~1~0" in P[1])
ev("DONE(); PUSHED = {}; GuildChronicle.SendArmouryKills(PG)"); eq("once", ev("#PUSHED"), 0)
ev("PUSHED = {}; GuildChronicle.RelayKills('Bob')"); check("newcomers hear about people who are online without the addon", any("1-A~6~2~2~1~1" in x for x in ev("PUSHED").values()))
# all time
ev("KEEPSYNC = GuildSyncData; KEEPALL = PG.pvp.all; PG.pvp.all = {}; KEEPLIFE = PG.pvp.life; PG.pvp.life = { ['Player-1-A'] = { n = 359, w = 1 } }; GuildSyncData = { t = 1, guild = GuildChronicle.GuildName(), rows = { 'pvp;A;bob;900;' .. PG.roster['Player-1-B'].name .. '~800~5~0~0~0~0~0~0~0~0~2825~60~41~202' } }; GuildSyncData.rows[1] = GuildSyncData.rows[1]:gsub('A;bob', 'A;' .. PG.roster['Player-1-B'].name:lower())")
check("all time fills in at once, even with nothing this week", [(e.name, e.hk) for e in ev("(GuildChronicle.KillBoard(PG, 'all'))").values()][:1] == [("Bob", 2825)] and ev("(function() for _, e in ipairs((GuildChronicle.KillBoard(PG, 'all'))) do if e.me then return e.hk end end end)()") == 359)
ev(UIX+"pvpBack = 'all'; "+UIX+"RefreshPvp(PG)"); check("and is shown", ev(UIX+"pvpList.rows[1].win.text") == "68%" and ev(UIX+"pvpList.rows[1].d.text") == 202 and ev(UIX+"pvpList.rows[1].kb.text") == "-")
ev(UIX+"pvpBack = 0; PG.pvp.all = KEEPALL; PG.pvp.life = KEEPLIFE; GuildSyncData = KEEPSYNC")

ev("SAVED = PG.pvp; PG.pvp = nil; GuildSyncData = nil; PG.roster['Player-1-B'].ri = 1; PG.roster['Player-1-B'].rank = 'Officer'")
for m in P: msg("Bob", m[6:])
check("a guildmate without Connect gets everyone too", {x[1]: x[2] for x in B()}["Cid"] >= 20 and {x[1]: x[2] for x in B(1)}["Cid"] == 7 and mykb("hk") == 0)
msg("Bob", "L;%d;Player-1-C~5~1~x~1~1;Player-1-C~1~1~999999~1~1;;~~~~~" % W); msg("Bob", "L;0;Player-1-C~50~0~3~1~7;NOBODY~9~0~1~1~1"); check("an officer passes lifetime totals on", ev("PG.pvp.all['Player-1-C'].hk") == 50 and ev("PG.pvp.all.NOBODY == nil"))
check("rubbish is ignored", ev("PG.pvp.weeks[%d]['Player-1-C'].bg" % W) is None)
ev("PG.pvp = SAVED; GuildSyncData = ARMBACK; GuildChronicle.CanDesignate = OLDCAN; GuildChronicle.Push = function() end")
ev("NOW = NOW + 7 * 86400; LIFE = 600; PE('PLAYER_PVP_KILLS_CHANGED')"); eq("a new week starts empty", B(), []); eq("and last week's is kept", len(B(1)), 3)
ev("LIFE = 601; PE('PLAYER_PVP_KILLS_CHANGED')"); eq("counting carries on", B(), [(1, "Kael", 1, 0)])
ev("SET = GuildChronicle.S(); SET.pagePvp = false; LIFE = 610; PE('PLAYER_PVP_KILLS_CHANGED'); PE('PARTY_KILL', 'Player-1-A', 'Player-9-X'); SET.pagePvp = true"); eq("switched off, nothing is counted", B(), [(1, "Kael", 1, 0)])
# extras: blows for everybody, world and battleground kills, K/D, win %
X = "570,1,,28,12,1291,268,86,,,,,,,,,,,8,6,356,22,54"
ev("""NOW = NOW - 7 * 86400; KEEPSYNC = GuildSyncData; KEEPPVP = PG.pvp; PG.pvp = nil
GuildSyncData = { t = 2, guild = GuildChronicle.GuildName(), rows = { 'pvp;A;bob;900;Bob~800~%d~20~4~3~2~0~0~0~0~2217~36~18~140~5,,,4,3,15,6~~%s', 'pvp;A;cid;900;Cid~800~%d~0~0~0~0~0~0~0~0~5~1~1~0~~~5' } }""" % (W, X, W))
E = lambda back, i=1: ev("(GuildChronicle.KillBoard(PG, %s))[%d]" % (back, i))
b = E("'all'"); check("blows for people without the addon, from battlegrounds", b.name == "Bob" and b.kb == 290 and b.known and b.world == 570 and b.bgk == 1647)
check("K/D and win %", abs(ev("GuildChronicle.Ratio((GuildChronicle.KillBoard(PG, 'all'))[1])") - 2217/140) < .001 and ev("GuildChronicle.WinRate((GuildChronicle.KillBoard(PG, 'all'))[1])") == .5)
b = E("0"); check("and this week's", b.kb == 6 and b.world == 5 and b.bgk == 15)
order = lambda key, back="'all'", up="false": [(e.place, e.name) for e in ev("(function() local l = GuildChronicle.KillBoard(PG, %s); return GuildChronicle.SortBoard(l, '%s', %s, %s) end)()" % (back, key, back, up)).values()]
ev("PG.pvp.all['Player-1-D'] = { hk = 40, kb = 7, bg = 10, won = 9, d = 80, x = {} }; PG.pvp.all['Player-1-A'] = { hk = 4, kb = 0, bg = 1, won = 1, d = 0 }")
eq("by win %, too few battlegrounds last and without a place", order("win"), [(1, "Cid"), (2, "Bob"), (None, "Kael")])
eq("by K/D", order("kd"), [(1, "Bob"), (2, "Cid"), (None, "Kael")]); eq("upside down", order("kd", up="true"), [(None, "Kael"), (2, "Cid"), (1, "Bob")]); eq("by name", [n for _, n in order("name", up="true")], ["Bob", "Cid", "Kael"])
ev(UIX+"pvpBack = 'all'; "+UIX+"RefreshPvp(PG)")
ev(UIX+"pvpHeads[7].scripts.OnClick()"); check("a heading sorts", ev(UIX+"pvpSort") == "kd" and ev(UIX+"pvpList.rows[1].name.text") == "Bob"); ev(UIX+"pvpHeads[7].scripts.OnEnter("+UIX+"pvpHeads[7])")
ev(UIX+"pvpList.rows[1]:Click(); "+UIX+"RefreshPvp(PG)"); cellv = lambda i, j: ev(UIX+"pvpPlayer.rows[%d].v[%d].text" % (i, j))
check("click for one player's page", ev(UIX+"pvpPlayer.shown") is True and ev(UIX+"pvpBoard.shown") is False and (cellv(1,1), cellv(1,2), cellv(1,3)) == (2217, 20, "-") and cellv(4,1) == 290 and cellv(9,1) == "50%" and cellv(10,1) == 1)
check("with each battleground", [ev(UIX+"pvpPlayer.bgs[1].v[%d].text" % j) for j in range(1,6)] == [28,12,1291,268,86] and ev(UIX+"pvpPlayer.bgs[4].v[4].text") == 22)
ev(UIX+"pvpPlayer.back:Click(); "+UIX+"RefreshPvp(PG)"); check("and back", ev(UIX+"pvpBoard.shown") is True); ev(UIX+"pvpSort = 'hk'")
ev("PUSHED = {}; GuildChronicle.Push = function(t, c, to, s) PUSHED[#PUSHED+1] = t end; GuildChronicle.CanDesignate = function() return true end; GuildChronicle.SendArmouryKills(PG); GuildChronicle.CanDesignate = OLDCAN")
relay = [x for x in ev("PUSHED").values()]; check("officers pass the extras on", any(x.startswith("L;0;") and "Player-1-B~2217~0~36~18~140~" + X in x for x in relay) and all(len(x) <= 255 for x in relay))
ev("GuildSyncData = nil; PG.pvp = nil")
for x in relay: msg("Bob", x)
b = E("'all'"); check("and they arrive", b.name == "Bob" and b.kb == 290 and b.world == 570)
msg("Cid", "T;900~33~4~1~9~100,,,4,1,50,8,3"); b = E("'all'", 2); check("a guildmate's own totals", b.name == "Cid" and b.hk == 900 and b.kb == 41 and b.d == 9)
msg("Cid", "T;1~2"); msg("Cid", "T;x~y~z~1~2~3"); msg("Cid", "T;99999999~1~1~1~1~1"); check("nonsense totals are ignored", E("'all'", 2).hk == 900)
# my own, live from the game
ev("STAT = { [588] = '1,359', [839] = '6', [840] = '3', [1501] = '40', [381] = '86', [1496] = '30', [64181] = '2', [319] = '--' }; function GetStatistic(id) return STAT[id] or '--' end; PG.pvp.own['Player-1-A'] = 62")
me = ev("(function() for _, e in ipairs((GuildChronicle.KillBoard(PG, 'all'))) do if e.me then return e end end end)()")
check("mine come from the game: blows are open world plus battlegrounds", me.hk == 1359 and me.kb == 94 and me.d == 40 and me.won == 3 and me.world == 86)
ev("PUSHED = {}; GuildChronicle.SendKills('GUILD')"); check("and are shared", any(x.startswith("T;1359~62~6~3~40~86,,") for x in ev("PUSHED").values()))
h = [(x.back, x.hk) for x in ev("GuildChronicle.KillHistory(PG)").values()]; check("twelve weeks for the chart", len(h) == 12 and h[-1][0] == 0 and h[-1][1] == 20)

ev("SET = GuildChronicle.S()")
# pet kills
ev("""GetStatistic = nil; PG.pvp = nil; GTIME = 100; GuildChronicle.pvpEvents = PF; timers = {}; PETT = nil
UNITG = { player = 'Player-1-A', pet = 'Pet-9' }; function UnitGUID(u) if u == 'pettarget' then return PETT end return UNITG[u] end
INFO['Player-9-Y'] = { 'Rogue', 'ROGUE', 'Gnome', 'Gnome', 2, 'Scott Test' }""")
CT = "function(n) NOW = NOW + n end"
ev("STEP = %s" % CT)
kb = lambda: mykb("kb")
ev("PETT = 'Player-9-Y'; PE('UNIT_TARGET', 'pet'); PE('UNIT_DIED', 'Player-9-Y'); run_timers()"); eq("my pet's killing blow", kb(), 1); check("marked as the pet's", ev("PG.pvp.mine[1].pet") is True)
ev("STEP(60); PE('UNIT_TARGET', 'pet'); PE('UNIT_DIED', 'Player-9-Y'); PE('PARTY_KILL', 'Player-1-A', 'Player-9-Y'); run_timers()"); eq("mine isn't counted twice", kb(), 2)
ev("STEP(60); PETT = 'Player-9-Y'; PE('UNIT_TARGET', 'pet'); PE('UNIT_DIED', 'Player-9-Y'); PE('PARTY_KILL', 'Player-1-B', 'Player-9-Y'); run_timers()"); eq("a groupmate's isn't mine", kb(), 2)
ev("STEP(60); PE('UNIT_TARGET', 'pet'); PETT = nil; PE('UNIT_TARGET', 'pet'); STEP(2); PE('UNIT_DIED', 'Player-9-Y'); run_timers()"); eq("the pet had just let go", kb(), 3)
ev("STEP(60); PE('UNIT_DIED', 'Player-9-Y'); run_timers()"); eq("somebody else's fight", kb(), 3)
ev("STEP(60); PETT = 'Player-9-Y'; PE('UNIT_TARGET', 'pet'); function UnitIsFeignDeath(u) return u == 'pettarget' end; PE('UNIT_DIED', 'Player-9-Y'); run_timers(); UnitIsFeignDeath = nil; PETT = nil; PE('UNIT_TARGET', 'pet')"); eq("feign death doesn't count", kb(), 3)
ev("STEP(60); function IsInInstance() return true, 'pvp' end; PE('PARTY_KILL', 'Player-1-A', 'Player-9-Y'); IsInInstance = nil"); eq("battlegrounds are left to the game's own count", kb(), 3)

# the hunt
ev("""NAMEBACK = UnitNameUnmodified; UnitNameUnmodified = nil; PG.pvp = nil; HF = GuildChronicle.huntEvents; HE = function(...) HF.scripts.OnEvent(HF, ...) end; DEADNOW = false; function UnitIsDeadOrGhost() return DEADNOW end
RECAP, LINK = {}, 'recap:1'; C_DeathRecap = { GetRecapLink = function() return LINK end, GetRecapEvents = function() return RECAP end }
C_Map = { GetBestMapForUnit = function() return 2548 end, GetPlayerMapPosition = function() return { GetXY = function() return .5242, .4117 end } end, GetMapInfo = function(m) return { name = 'Riverglades' } end }
GetRealZoneText = function() return 'Riverglades' end; PRINTED = {}; timers = {}; HE('PLAYER_LOGIN'); timers = {}""")
die = lambda link, evs: ev("LINK = '%s'; RECAP = %s; DEADNOW = true; HE('PLAYER_DEAD'); HE('PLAYER_DEAD'); run_timers(); run_timers(); run_timers(); DEADNOW = false; HE('PLAYER_ALIVE')" % (link, evs))
foe = lambda f, n="Scott Test": ev("GuildChronicle.Foe(PG, '%s') and GuildChronicle.Foe(PG, '%s').%s" % (n, n, f))
S9 = "{ { sourceGUID = 'Player-9-Y', spellName = 'Eviscerate', timestamp = NOW } }"
die("recap:2", S9); eq("who killed me, once although the game says it twice", (foe("d"), foe("k")), (1, 0)); check("with the spell and the place", ev("PG.pvp.deaths[1].spell") == "Eviscerate" and ev("PG.pvp.deaths[1].x") == .524 and foe("seen.zone") == "Riverglades")
ev("STEP(200)"); die("recap:2", S9); eq("an old recap isn't blamed again", foe("d"), 1)
ev("STEP(200)"); die("recap:3", "{ { sourceGUID = 'Creature-1', timestamp = NOW } }"); eq("a beast's kill is nobody's", foe("d"), 1)
ev("STEP(200)"); die("recap:4", "{ { sourceGUID = 'Creature-1', timestamp = NOW }, { sourceGUID = 'Player-9-Y', timestamp = NOW } }"); eq("a player who had a part in it", foe("d"), 2)
ev("STEP(200)"); die("recap:5", "{ { sourceGUID = 'Player-9-H', timestamp = NOW } }"); check("not our own side", foe("d", "Pal") is None)
ev("STEP(200)"); ev("OLDSECRET = issecretvalue; issecretvalue = function(v) return v == 'Player-9-Y' end"); die("recap:6", S9); ev("issecretvalue = OLDSECRET"); eq("hidden names do no harm", foe("d"), 2)
check("I owe them", ev("GuildChronicle.Owed(GuildChronicle.Foe(PG, 'Scott Test'))") is True)
# warnings
ev("""SOUNDS = 0; SOUNDKIT = SOUNDKIT or {}; SOUNDKIT.RAID_WARNING = 1; PlaySound = function(s) if s == 1 then SOUNDS = SOUNDS + 1 end end
UNITS = { nameplate1 = 'Scott Test', nameplate2 = 'Al Friend', nameplate3 = 'New Face' }; FACT = { player = 'Horde', nameplate1 = 'Alliance', nameplate2 = 'Horde', nameplate3 = 'Alliance' }
function UnitFactionGroup(u) return FACT[u] end; function UnitClass() return 'Rogue', 'ROGUE' end; function UnitRace() return 'Gnome', 'Gnome' end; LVL = 60; function UnitLevel() return LVL end
GUILDINFO = GetGuildInfo; GetGuildInfo = function(u) if u and u ~= 'player' then return 'Bad Guys' end return GUILDINFO(u) end; PRINTED = {}; PUSHED = {}""")
ev("HE('NAME_PLATE_UNIT_ADDED', 'nameplate1')"); check("no warning for everyone who ever killed me", ev("#PRINTED") == 0)
ev("SET.huntKillers = true; HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); HE('NAME_PLATE_UNIT_ADDED', 'nameplate2'); HE('NAME_PLATE_UNIT_ADDED', 'nameplate3'); HE('NAME_PLATE_UNIT_ADDED', 'nameplate1')")
said = lambda: [x for x in ev("PRINTED").values()]
check("warned once, only about someone I know", len(said()) == 1 and "Scott Test (level 60 " in said()[0] and "killed you twice" in said()[0] and ev("SOUNDS") == 1 and ev("GuildChronicle.huntToast.shown") is True)
check("nearby now", sorted(x.name for x in ev("GuildChronicle.NearFoes()").values()) == ["New Face", "Scott Test"] and foe("guild") == "Bad Guys")
check("where they are isn't told unless they're wanted", ev("#PUSHED") == 0)
ev("STEP(301); HE('NAME_PLATE_UNIT_ADDED', 'nameplate1')"); eq("again after five minutes", len(said()), 2)
ev("STEP(301); SET.huntKillers = false; HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); SET.huntKillers = true"); eq("not when switched off", len(said()), 2)
ev("STEP(301); function IsInInstance() return true, 'pvp' end; HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); IsInInstance = nil"); eq("nor in a battleground", len(said()), 2); eq("they drop off the list", ev("#GuildChronicle.NearFoes()"), 0)
# revenge
ev("PRINTED = {}; HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); PRINTED = {}; PE('PARTY_KILL', 'Player-1-A', 'Player-9-Y')"); check("revenge", "Revenge" in said()[0] and foe("k") == 1 and ev("PG.pvp.mine[1].lvl") == 60 and ev("PG.pvp.mine[1].guild") == "Bad Guys")
# the wanted list
ev("PUSHED = {}; GuildChronicle.Want('Scott Test', true)"); w = ev("PUSHED[#PUSHED]"); check("wanted, and the guild hears", w.startswith("W;Scott Test~ROGUE~60~") and "~1~~~" in w and foe("want.by") == "Kael")
ev("run_timers()"); check("with my score against them", ev("PUSHED[#PUSHED]").startswith("V;Scott Test~ROGUE~60~1~2~"))
ev("SET.huntKillers = false; PRINTED = {}; STEP(400); PUSHED = {}; HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); HE('NAME_PLATE_UNIT_ADDED', 'nameplate1')"); eq("sightings of wanted players are shared, once", list(ev("PUSHED").values()), ["S;Scott Test~ROGUE~60~2548~0.524~0.412"])
ev("GuildChronicle.S().shareHunt = false; STEP(400); PUSHED = {}; HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); GuildChronicle.SendHunt('GUILD'); GuildChronicle.S().shareHunt = true"); eq("not when sharing is off", ev("#PUSHED"), 0)
ev("PUSHED = {}; GuildChronicle.SendHunt('GUILD')"); hello = list(ev("PUSHED").values()); check("when logging in: my list and my scores", len(hello) == 2 and hello[0].startswith("W;") and hello[1].startswith("V;Scott Test~ROGUE~60~1~2~"))
ev("GuildChronicle.Want('Scott Test', false)"); check("off again, and no longer shared", ev("(function() PUSHED = {}; GuildChronicle.SendHunt('GUILD'); return #PUSHED end)()") == 1 and ev("GuildChronicle.Wanted(GuildChronicle.Foe(PG, 'Scott Test'))") is None); ev("PRINTED = {}; GuildChronicle.Want('', true)"); check("needs a name", "full name" in said()[0])
# from guildmates
N = int(ev("NOW")); msg("Bob", "W;Evil One~MAGE~55~%d~1" % N); check("a guildmate's wanted", foe("want.by", "Evil One") == "Bob" and "wanted list" in said()[-1])
msg("Cid", "W;Evil One~MAGE~55~%d~0" % (N+1)); check("only they can take it off", foe("want.off", "Evil One") is None)
ev("PRINTED = {}"); msg("Cid", "S;Evil One~MAGE~56~2548~0.1~0.2"); msg("Cid", "S;Evil One~MAGE~56~2548~0.1~0.2"); check("a guildmate sees them, said once", len(said()) == 1 and "Cid can see Evil One (level 56" in said()[0] and "Riverglades" in said()[0] and foe("seen.by", "Evil One") == "Cid")
msg("Cid", "S;Nobody Known~MAGE~56~1~0.1~0.2"); check("not about people who aren't wanted", foe("name", "Nobody Known") is None)
msg("Bob", "W;Evil One~MAGE~55~%d~0" % (N+2)); check("taken off by who added them", foe("want.off", "Evil One") is True)
msg("Cid", "V;Scott Test~ROGUE~60~3~5~%d;Loner~MAGE~5~1~1~%d" % (N, N)); check("scores against people who aren't wanted go nowhere", foe("name", "Loner") is None and ev("(GuildChronicle.FoeTotals(GuildChronicle.Foe(PG, 'Scott Test')))") == 1)
ev("STEP(3); GuildChronicle.Want('Scott Test', true)"); check("until they are", ev("(GuildChronicle.FoeTotals(GuildChronicle.Foe(PG, 'Scott Test')))") == 4)
ev("PRINTED = {}"); msg("Cid", "V;Scott Test~ROGUE~60~3~5~%d;Evil One~MAGE~55~0~2~%d" % (N, N)); msg("Cid", "V;Scott Test~ROGUE~60~4~5~%d" % N); tot = ev("{ GuildChronicle.FoeTotals(GuildChronicle.Foe(PG, 'Scott Test')) }")
check("the guild's totals, the newest count", (tot[1], tot[2]) == (5, 7)); check("told when someone gets them for me", len(said()) == 1 and "Cid just killed Scott Test" in said()[0])
msg("Cid", "V;|cffBad~ROGUE~60~3~5~%d;X~Y~Z;Too Many~MAGE~1~99999~1~%d;;Late One~MAGE~1~1~1~%d" % (N, N, N + 99999)); msg("Cid", "W;~~~~"); msg("Cid", "W;Bad;Name"); msg("Cid", "S;"); msg("Stranger", "W;Good Guy~MAGE~1~%d~1" % N)
check("rubbish is ignored", all(foe("name", n) is None for n in ("Too Many", "Late One", "Good Guy", "X")))
for i in range(15): msg("Cid", "W;Spam %s~MAGE~1~%d~1" % (chr(97+i), N))
eq("ten names each at most", ev("(function() local n = 0; for _, r in ipairs(GuildChronicle.Foes(PG, 'guild')) do if r.want then n = n + 1 end end return n end)()"), 11)      # and mine
for i in range(15): msg("Cid", "W;Spam %s~MAGE~1~%d~0" % (chr(97+i), N+5))
eq("tooltip", list(ev("GuildChronicle.HuntLines('Scott Test')").values()), ["Wanted by Kael", "Killed you twice, you got them once", "Guild: lost to them 7 times, got them 5 times"])
# Spy's log
ev("""T0 = NOW - 86400 * 20; PRINTED = {}; SpyPerCharDB = { Encounters = { { t = T0, n = 'Old-Enemy', r = 'W', k = 'pet', c = 'MAGE', l = 30, m = 1420, x = .1, y = .2 }, { t = T0 + 100, n = 'Old-Enemy', r = 'L', k = 'recap', c = 'MAGE', l = 30 },
 { t = T0 + 102, n = 'By-Stander', r = 'L', k = 'targeting', c = 'MAGE' }, { t = T0 + 200, n = 'Old-Enemy', r = 'W', k = 'group', c = 'MAGE' }, { t = PG.pvp.mine[1].t + 1, n = 'Scott-Test', r = 'W', k = 'kill', c = 'ROGUE' } } }
OWN0 = PG.pvp.own['Player-1-A']; WK0 = PG.pvp.weeks[GuildChronicle.PvpWeek()]['Player-1-A'].kb; GuildChronicle.ImportSpy(); GuildChronicle.ImportSpy()""")
check("Spy's log fills in what was missed, once", (foe("k", "Old Enemy"), foe("d", "Old Enemy")) == (1, 1) and foe("name", "By Stander") is None and foe("k") == 1 and ev("PG.pvp.own['Player-1-A'] - OWN0") == 1 and len(said()) == 1)
check("and doesn't count for this week", ev("PG.pvp.weeks[GuildChronicle.PvpWeek()]['Player-1-A'].kb == WK0")); check("in the right order", ev("PG.pvp.mine[1].name == 'Old Enemy' and PG.pvp.mine[1].pet"))
# the page
check("opens on the guild's enemies", ev(UIX+"huntView") == "guild"); ev("STEP(400); HE('NAME_PLATE_UNIT_ADDED', 'nameplate3'); "+UIX+"huntView = 'mine'; "+UIX+"page:Open('hunt'); "+UIX+"RefreshHunt(PG)")
for c in ("bounties", "enemies"): ev(UIX+"page:Open('dash'); SlashCmdList.GUILDCHRONICLE('%s')" % c); check("/gch %s opens Bounties" % c, ev(UIX+"page.tab") == "hunt" and ev(UIX+"tabs.hunt.text") == "Bounties")
ev(UIX+"huntView = 'mine'; "+UIX+"RefreshHunt(PG)")
check("hunt page", ev(UIX+"huntCards[1].big.text") == 2 and ev(UIX+"huntCards[2].big.text") == 3 and ev(UIX+"huntFoes.rows[1].name.text").endswith("t Scott Test") and "2" in ev(UIX+"huntFoes.rows[1].d.text"))
ev(UIX+"huntFoes.rows[1].scripts.OnEnter("+UIX+"huntFoes.rows[1]); "+UIX+"huntHeads[1].scripts.OnClick(); "+UIX+"RefreshHunt(PG)"); eq("sorted by name, wanted on top", ev(UIX+"huntFoes.rows[2].name.text"), "Old Enemy")
for v in ("guild", "near", "log", "stats"):
    ev(UIX+"huntView = '%s'; " % v+UIX+"RefreshHunt(PG)")
    if v == "near": check("nearby view", ev(UIX+"huntFoes.rows[1].name.text") == "New Face"); ev(UIX+"huntFoes.rows[1].scripts.OnEnter("+UIX+"huntFoes.rows[1])")
    if v == "log": check("log view", len(ev(UIX+"huntLog.data")) == 5 and ev(UIX+"huntLog.rows[5].zone.text") == "Riverglades"); ev(UIX+"huntLog.rows[5].scripts.OnEnter("+UIX+"huntLog.rows[5])")
    if v == "stats": check("charts", ev(UIX+"huntStatsPage.shown") is True and ev(UIX+"huntFoesPage.shown") is False and ev(UIX+"huntZones.rows[1].name.text") == "Riverglades")
ev("MENU = {}; MenuUtil = { CreateContextMenu = function(o, fn) fn(o, { CreateTitle = function() end, CreateButton = function(_, t, f) MENU[t] = f end }) end }; "+UIX+"FoeMenu(nil, GuildChronicle.Foes(PG, 'mine', 'scott')[1])")
ev("KSAID = {}; MENU['Tell the guild'](); GuildChronicle.CallForHelp()"); said2 = list(ev("KSAID").values())
check("telling the guild, only from a click", said2[0].startswith("GUILD:Wanted: Scott Test (level 60 ") and "has killed us 7 times, we got them 5 times" in said2[0] and said2[1].startswith("GUILD:Help! Alliance in Riverglades (52, 41): New Face (60 "))
ev("PINNED = nil; UiMapPoint = { CreateFromCoordinates = function(m, x, y) return m .. ':' .. x end }; C_Map.SetUserWaypoint = function(p) PINNED = p end; MENU['Map pin where last seen']()"); eq("map pin", ev("PINNED"), "2548:0.524")
ev("MENU['Take off the wanted list']()"); check("off from the menu", foe("want.off") is True); ev("STEP(5); GuildChronicle.Want('Scott Test', true)")
# members without the addon, through guild chat
say = lambda who, t: ev("HE('CHAT_MSG_GUILD', '%s', '%s')" % (t, who))
ev("PRINTED = {}; KSAID = {}; PUSHED = {}"); say("Bob", "!wanted grim reaper"); check("anyone can type !wanted", foe("want.by", "Grim Reaper") == "Bob" and foe("name", "Grim Reaper") == "Grim Reaper" and len(said()) == 1)
say("Cid", "!seen Grim Reaper in Arathi Highlands!"); check("and !seen", foe("seen.zone", "Grim Reaper") == "Arathi Highlands" and foe("seen.by", "Grim Reaper") == "Cid" and "Cid can see Grim Reaper" in said()[-1])
check("nothing is answered in chat", ev("#KSAID") == 0 and ev("#PUSHED") == 0)
say("Cid", "!unwanted Grim Reaper"); check("only their own", foe("want.off", "Grim Reaper") is None); say("Bob", "!unwanted Grim Reaper"); check("off again from chat", foe("want.off", "Grim Reaper") is True)
for t in ("!wanted dead or alive please", "!wanted", "wanted Some One", "!wanted 50 gold", "!gz Bob Smith"): say("Bob", t)
say("Stranger", "!wanted Good Guy"); check("ordinary talk and strangers are ignored", all(foe("name", n) is None for n in ("Dead Or Alive Please", "Some One", "50 Gold", "Good Guy")))
ev("SET.shareHunt = false"); say("Bob", "!wanted Quiet Man"); ev("SET.shareHunt = true"); check("not when sharing is off", foe("name", "Quiet Man") is None)
# officers pass it on for members who are never on together
ev("STEP(1000)"); say("Bob", "!wanted Grim Reaper"); ev("CANBACK = GuildChronicle.CanDesignate; GuildChronicle.CanDesignate = function() return false end; PUSHED = {}; GuildChronicle.RelayHunt('WHISPER', 'Bob')"); check("ordinary members don't relay", ev("#PUSHED") == 0)
ev("PUSHED = {}; GuildChronicle.CanDesignate = function() return true end; GuildChronicle.RelayHunt('GUILD')"); w = list(ev("PUSHED").values()); check("officers' copies pass on the wanted list", any(x.startswith("W;Grim Reaper~") and "~1~Player-1-B~Bob~" in x for x in w) and not any(x.startswith("R") for x in w))
ev("PUSHED = {}; GuildChronicle.RelayHunt('WHISPER', 'Bob'); GuildChronicle.CanDesignate = CANBACK"); rel = list(ev("PUSHED").values()); check("and everyone's scores to a newcomer", any(x.startswith("R;Player-1-C;Scott Test~ROGUE~60~4~5~") for x in rel) and all(len(x) <= 255 for x in rel) and not any("Grim Reaper" in x for x in rel))
ev("KEEPFOES = PG.pvp.foes; PG.pvp.foes = {}; RI = PG.roster['Player-1-B'].ri; RK = PG.roster['Player-1-B'].rank; PG.roster['Player-1-B'].ri = 3; PG.roster['Player-1-B'].rank = 'Member'")
for x in w + rel: msg("Bob", x)
check("only believed from officers", ev("next(PG.pvp.foes) == nil")); ev("PG.roster['Player-1-B'].rank = 'Officer'")
W2 = ["W;Grim Reaper~~0~%d~1~Player-1-C~x~0" % int(ev("NOW")), "W;Scott Test~ROGUE~60~5~1~Player-1-C~x~%d" % int(ev("NOW"))] + rel
for x in W2: msg("Bob", x)
check("and arrive under the right names", foe("want.by", "Grim Reaper") == "Cid" and ev("PG.pvp.foes['scott test'].g['Player-1-C'].d") == 5)
msg("Bob", "R;Player-1-A;Scott Test~ROGUE~60~99~99~1"); msg("Bob", "R;NOBODY;Scott Test~ROGUE~60~99~99~1"); msg("Bob", "R;"); check("nobody tells me my own", ev("(GuildChronicle.FoeTotals(PG.pvp.foes['scott test']))") == 4)
ev("PG.roster['Player-1-B'].ri = RI; PG.roster['Player-1-B'].rank = RK; PG.pvp.foes = KEEPFOES")
ev(UIX+"huntView = 'guild'; "+UIX+"huntSort, "+UIX+"huntUp = nil, false; "+UIX+"RefreshHunt(PG)"); check("the guild's numbers", ev(UIX+"guildCards[1].shown") is True and ev(UIX+"huntCards[1].shown") is False and ev(UIX+"guildCards[1].big.text") == 5 and ev(UIX+"guildCards[4].big.text") == 2 and ev(UIX+"huntFoes.rows[1].name.text").endswith("Scott Test") and ev(UIX+"guildCards[5].big.text") == 2 and ev(UIX+"huntPost.shown") is True)
ev("STEP(13 * 86400); HE('NAME_PLATE_UNIT_ADDED', 'nameplate1'); STEP(2 * 86400)"); check("off the list after two weeks without a sign of them", ev("GuildChronicle.Wanted(GuildChronicle.Foe(PG, 'Grim Reaper'))") is None and foe("want.by") == "Kael" and ev("GuildChronicle.Wanted(GuildChronicle.Foe(PG, 'Scott Test')) ~= nil"))
say("Cid", "!wanted Grim Reaper"); check("and can be put back", foe("want.by", "Grim Reaper") == "Cid"); ev("STEP(-15 * 86400)")
# being asked, and the link
ev("INFO['Player-9-Z'] = { 'Mage', 'MAGE', 'Gnome', 'Gnome', 2, 'Twice Shy' }; PRINTED = {}; PUSHED = {}")
for n in (21, 22, 23): die("recap:%d" % n, "{ { sourceGUID = 'Player-9-Z', timestamp = NOW } }"); ev("STEP(200)")
check("asked after the second death, once, and only me", len(said()) == 1 and "killed you twice" in said()[0] and "|Haddon:GuildChronicle:want:Twice Shy|h" in said()[0] and not any("Twice" in x for x in ev("PUSHED").values()) and foe("want", "Twice Shy") is None)
ev("LINKED(nil, 'addon:GuildChronicle:want:Twice Shy')"); check("the link puts them on", foe("want.by", "Twice Shy") == "Kael")
ev("KSAID = {}; GuildChronicle.PostWanted()"); x = ev("KSAID[1]"); check("the wanted list for the rest", x.startswith("GUILD:Wanted: ") and "Grim Reaper" in x and "!seen" in x and len(x) <= 261)
ev("SET.pageHunt = false; D0 = #PG.pvp.deaths; STEP(500)"); die("recap:9", S9); ev("HE('NAME_PLATE_UNIT_ADDED', 'nameplate1')"); check("switched off, nothing is kept", ev("#PG.pvp.deaths == D0") and ev("SET.pagePvp") is True); ev("SET.pageHunt = true")
ev("UnitNameUnmodified = NAMEBACK; SpyPerCharDB = nil; MenuUtil = nil; GetGuildInfo = GUILDINFO; UnitGUID = function(u) return u == 'player' and 'Player-1-A' or nil end; GuildSyncData = KEEPSYNC; NOW = NOW + 7 * 86400")
ev("NOW = NOW - 7 * 86400; GuildChronicle.Push = OLDPUSH; GuildChronicle.Guild = ROSTERBACK; GuildChronicle.ForgetLinks()")

print("\n%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)

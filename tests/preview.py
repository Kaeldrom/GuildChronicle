"""Draws the Guild Chronicle pages to PNG using the real layout code and a mock WoW API (Blizzard art is approximated).
python tests/preview.py <SavedVariables/GuildChronicle.lua> <output folder>.  Level gains and points are simulated."""
import os, re, sys
from lupa import lua51 as L
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rd = lambda p: open(p, encoding="utf-8").read()
MOCK = re.search(r"MOCK = r'''(.*?)'''", rd(os.path.join(ROOT, "tests", "test_guildchronicle.py")), re.S).group(1)
lua = L.LuaRuntime(unpack_returned_tuples=True)
lua.execute(MOCK); lua.execute(rd(sys.argv[1]))
lua.execute(r'''
NOW = 0; for n, g in pairs(GuildChronicleDB.guilds) do if (g.lastScan or 0) > NOW then NOW = g.lastScan; GN = n end end
NOW = NOW + 60
function GetGuildInfo() return GN end
CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, .25, 0, .25 } end })
RAID_CLASS_COLORS = {}
for k, v in pairs({WARRIOR={.78,.61,.43},PALADIN={.96,.55,.73},HUNTER={.67,.83,.45},ROGUE={1,.96,.41},PRIEST={1,1,1},SHAMAN={0,.44,.87},MAGE={.25,.78,.92},WARLOCK={.53,.53,.93},DRUID={1,.49,.04}}) do RAID_CLASS_COLORS[k]={r=v[1],g=v[2],b=v[3]} end
function PanelTemplates_TabResize(t) t.w = #t:GetText() * 5.6 + 24; t.h = 32 end
function PanelTemplates_SelectTab(t) t.on = true end
function PanelTemplates_DeselectTab(t) t.on = false end''')
for f in ("GuildTabs.lua", "Core.lua", "Stats.lua", "Professions.lua", "Window.lua"): lua.execute(rd(os.path.join(ROOT, f)))
lua.execute(r'''
GuildChronicle.Init(); GuildChronicle.S().blizzardRoster = nil; local g = GuildChronicle.Guild(); local k = 0; for id, m in pairs(g.roster) do k = k + 1; if k % 12 == 0 then m.online = true end end; g.gains = {}; g.gainsSince = NOW - 40*86400; g.awaySince = NOW - 14*3600
math.randomseed(4); local ids = {}; for id in pairs(g.roster) do ids[#ids+1] = id end; table.sort(ids)
for i = 1, 60 do local id = ids[math.random(#ids)]; local m = g.roster[id]
  if (m.lvl or 0) > 8 and m.lvl < 60 then table.insert(g.gains, {t = NOW - math.random(30*86400), id = id, who = m.name, class = m.class, from = m.lvl-1, to = m.lvl}) end end
for i = 1, 20 do g.loot.points[g.roster[ids[i]].name] = math.random(90) end
g.profs = {}; g.crafters = {}
for i, id in ipairs(ids) do local a, b = GuildChronicle.PROFS[math.random(9)], GuildChronicle.PROFS[math.random(9)]
  if i % 7 ~= 0 then g.profs[id] = { game = { t = NOW, list = { { id = a.id, r = math.random(300) }, a ~= b and { id = b.id, r = math.random(300) } or nil } } } end
  if i % 9 == 0 then g.crafters[a.id] = { id = id, t = NOW, name = "x" }; if i % 2 == 0 then g.crafters[b.id] = { id = id, t = NOW, name = "x" } end end end
 GuildChronicle.UI.memberSort = "seen"
NewCommunitiesFrame(); GuildTabs.Attach(); CommunitiesFrame:Show(); GuildChronicle.UI.Open()''')
G = lua.globals(); S = 2; W, H = 870, 440; OX, OY = 6, 8
PATHS = ["C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/segoeuib.ttf"]
def font(n):
    n = n or ""; size = 16 if "Large" in n else 12 if n in ("GameFontNormal", "GameFontDisable") else 10.5
    return ImageFont.truetype(PATHS[0], int(size * S)), (255, 209, 0) if "Normal" in n else (128, 128, 128) if "Disable" in n else (255, 255, 255)
icons = lambda t: re.sub(r"\|T.*?\|t", "\u25a0\u25a0", t)      # about as wide as the 14px icon
strip = lambda t: re.sub(r"\|c[0-9a-f]{8}|\|r", "", icons(t or ""))
same = lua.eval("function(a,b) return rawequal(a,b) end")
raw = lambda o, k: lua.eval("function(o,k) return rawget(o,k) end")(o, k)
AX = {"LEFT": (0, .5), "RIGHT": (1, .5), "TOP": (.5, 0), "BOTTOM": (.5, 1), "CENTER": (.5, .5), "TOPLEFT": (0, 0), "TOPRIGHT": (1, 0), "BOTTOMLEFT": (0, 1), "BOTTOMRIGHT": (1, 1)}
def rect(o, depth=0):
    if same(o, G.CommunitiesFrame): return (OX, OY, OX + 814, OY + 426)
    pts = raw(o, "points"); w, h = raw(o, "w"), raw(o, "h")
    if raw(o, "kind") == "FontString":
        f, _ = font(raw(o, "template"))
        if not w: w = f.getlength(strip(raw(o, "text"))) / S
        h = h or f.size / S * 1.25
    if raw(o, "template") == "MinimalScrollBar": w = 8
    if raw(o, "template") == "RightSideTabTemplate": w = h = 32
    w, h = w or 0, h or 0
    if raw(o, "template") == "blizzard" and not pts:
        n = [i for i, k in enumerate(("ChatTab", "RosterTab", "GuildInfoTab")) if same(G.CommunitiesFrame[k], o)]
        if not n: return None
        y = OY + 36 + n[0] * 52; return (OX + 814, y, OX + 846, y + 32)
    if not pts or depth > 40: return None
    xs, ys = {}, {}
    for p in pts.values():
        a = list(p.values()); rel = raw(o, "parent"); rp = a[0]; x = y = 0
        if len(a) >= 3: rel, rp = a[1], a[2]
        if len(a) >= 5: x, y = a[3], a[4]
        r = rect(rel, depth + 1)
        if not r: return None
        fx, fy = AX[rp]; ax, ay = AX[a[0]]
        xs[ax] = r[0] + (r[2] - r[0]) * fx + x; ys[ay] = r[1] + (r[3] - r[1]) * fy - y
    if 0 in xs and 1 in xs: x0, x1 = xs[0], xs[1]
    else: a, v = next(iter(xs.items())); x0 = v - w * a; x1 = x0 + w
    c = [k for k in ys if k != .5] or [.5]
    if 0 in ys and 1 in ys: y0, y1 = ys[0], ys[1]
    else: v = ys[c[0]]; y0 = v - h * c[0]; y1 = y0 + h
    return (x0, y0, x1, y1)
ORDER = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3}
def draw(name):
    img = Image.new("RGB", (W * S, H * S), (30, 30, 30)); warn = []
    def box(r, fill, outline=None):
        if r[2] - r[0] < 1 or r[3] - r[1] < .5: return
        ov = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
        d.rectangle([r[0] * S, r[1] * S, r[2] * S - 1, r[3] * S - 1], fill=fill, outline=outline); img.paste(ov, (0, 0), ov)
    def label(o, r, t, f, col, j, a=255):
        x = {"LEFT": r[0] * S, "RIGHT": r[2] * S, "CENTER": (r[0] + r[2]) * S / 2}[j]
        t = icons(t or ""); full = strip(t); wide = r[2] - r[0]; clip = False
        while f.getlength(full) / S > wide + 1.5 and len(full) > 2: full = full[:-1]; clip = True
        if clip: full = full[:-2] + ".."; t = full; warn.append(strip(t))
        x -= {"LEFT": 0, "RIGHT": f.getlength(full), "CENTER": f.getlength(full) / 2}[j]
        ov = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov); cur = col
        for part in re.split(r"(\|c[0-9a-f]{8}|\|r)", t):
            if part.startswith("|c"): cur = tuple(int(part[i:i + 2], 16) for i in (4, 6, 8)); continue
            if part == "|r": cur = col; continue
            d.text((x, (r[1] + r[3]) * S / 2), part, font=f, fill=cur + (a,), anchor="lm"); x += f.getlength(part)
        img.paste(ov, (0, 0), ov)
    box((OX, OY, OX + 814, OY + 426), (48, 42, 36, 255), (150, 120, 60)); box((OX, OY, OX + 814, OY + 21), (25, 22, 20, 255), (150, 120, 60))
    box((OX + 2, OY + 23, OX + 170, OY + 397), (20, 32, 52, 255))
    def walk(o):
        if raw(o, "shown") is False: return
        k, t = raw(o, "kind"), raw(o, "template"); r = rect(o)
        if r and k == "Texture" and raw(o, "layer") != "HIGHLIGHT":
            c = raw(o, "color"); tex = str(raw(o, "tex") or "")
            if "WHITE8X8" in tex: c = list(c.values()); box(r, tuple(int(v * 255) for v in c[:3]) + (int(c[3] * 255),))
            elif "Icons" in tex: box(r, (110, 85, 50, 255), (200, 170, 90))
            elif "Rock" in tex: box(r, (52, 46, 40, 255))
        if r and k == "FontString" and raw(o, "text"):
            f, col = font(t); c = raw(o, "color")
            if c: col = tuple(int(v * 255) for v in list(c.values())[:3])
            label(o, r, raw(o, "text"), f, col, raw(o, "justify") or "LEFT", int((raw(o, "alpha") or 1) * 255))
        f = font("")[0]
        if r and t == "InsetFrameTemplate": box(r, (24, 21, 19, 255), (90, 75, 50))
        if r and t == "UIPanelButtonTemplate": box(r, (110, 22, 16, 255) if raw(o, "enabled") is not False else (60, 55, 50, 255), (190, 150, 70)); label(o, r, raw(o, "text"), f, (255, 209, 0), "CENTER")
        if r and t == "ColumnDisplayButtonShortTemplate": box(r, (62, 54, 44, 255), (110, 95, 65)); label(o, (r[0] + 8, r[1], r[2], r[3]), raw(o, "text"), f, (255, 255, 255), "LEFT")
        if r and t == "PanelTopTabButtonTemplate":
            q = (r[0], r[3] - (28 if raw(o, "on") else 24), r[2], r[3]); box(q, (95, 75, 40, 255) if raw(o, "on") else (45, 38, 30, 255), (150, 120, 60)); label(o, q, raw(o, "text"), f, (255, 255, 255) if raw(o, "on") else (255, 209, 0), "CENTER")
        if t in ("WowStyle1DropdownTemplate", "SearchBoxTemplate", "InputBoxTemplate"):
            if t[0] == "W": lua.eval("function(o) o.h = 25 end")(o); r = rect(o)
            box(r, (15, 14, 13, 255), (120, 105, 75)); label(o, (r[0] + 8, r[1], r[2], r[3]), raw(o, "text") or {"W": {"dash": "Last 7 days  v", "members": "Everyone  v"}.get(name, "All activity  v"), "S": "Search", "I": ""}[t[0]], f, (200, 200, 200), "LEFT")
        if r and t == "UICheckButtonTemplate": box((r[0] + 5, r[1] + 5, r[2] - 5, r[3] - 5), (15, 14, 13, 255), (180, 150, 80))
        if r and t == "MinimalScrollBar": box(r, (90, 80, 60, 160))
        if r and t in ("RightSideTabTemplate", "blizzard"): box(r, (90, 70, 40, 255), (255, 220, 100) if raw(o, "checked") else (90, 80, 60))
        kids = list((raw(o, "kids") or {}).values()) if raw(o, "kids") else []
        for q in sorted((q for q in kids if raw(q, "kind") in ("Texture", "FontString")), key=lambda q: ORDER.get(raw(q, "layer"), 2)): walk(q)
        for q in kids:
            if raw(q, "kind") not in ("Texture", "FontString"): walk(q)
    walk(G.CommunitiesFrame)
    img.save(os.path.join(sys.argv[2], "gc_%s.png" % name)); print(name, "clipped:", sorted(set(warn))[:25])
for tab in sys.argv[3:] or ("dash", "activity", "members", "loot"):
    lua.execute("CommunitiesFrame.RosterTab:Click()" if tab == "members" else "GuildChronicle.UI.page:Open('%s')" % tab); draw(tab)

"""Fetches your guild's professions, talents and stats from Blizzard's official WoW API for Guild Chronicle.

    python tools/armoury.py setup     once: save your API key, fetch, and repeat twice a day
    python tools/armoury.py           fetch now
    python tools/armoury.py stop      stop the repeating fetch

Addons can't reach the internet, so this writes AddOns/GuildChronicle_Armoury/Data.lua, which the game reads when you
log in or /reload. The API key is free (https://develop.battle.net/access/clients) and stays on this computer, in
~/.config/guild-chronicle/battlenet.json. Characters appear in the API from level 10, after they have logged out.
"""
import base64, getpass, glob, json, os, re, subprocess, sys, time
import urllib.error, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
KEY_FILE = os.path.expanduser("~/.config/guild-chronicle/battlenet.json")
CACHE_FILE = os.path.expanduser("~/.config/guild-chronicle/cache.json")
TASK = "Guild Chronicle Armoury"
TIMES = ("08:00", "18:00")
REFRESH = 6 * 3600          # look at everything again this often, even if the last login hasn't changed


class Stop(Exception):
    """A problem worth telling the person about, without a traceback."""


def ascii_lower(s):         # the same as string.lower in the game
    return "".join(chr(ord(c) + 32) if "A" <= c <= "Z" else c for c in s)


# ------------------------------------------------------------- the game folder
def game_dir():
    d = os.environ.get("WOW_FOREVER_DIR") or os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
    if not os.path.isdir(os.path.join(d, "Interface", "AddOns")):
        raise Stop("Can't find the game. Set WOW_FOREVER_DIR to your _forever_ folder.")
    return d


def region(game):
    try:
        text = open(os.path.join(game, "WTF", "Config.wtf"), encoding="utf-8", errors="replace").read()
    except OSError:
        text = ""
    m = re.search(r'SET portal "(\w+)"', text)
    r = m.group(1).lower() if m else "eu"
    return r if r in ("us", "eu", "kr", "tw") else "eu"


def guild_names(text):
    """The guilds in GuildChronicle.lua: the keys directly inside ["guilds"]."""
    names, depth, inside = [], 0, None
    token = re.compile(r'\[("(?:[^"\\]|\\.)*")\]\s*=\s*(\{?)|"(?:[^"\\]|\\.)*"|[{}]')
    for m in token.finditer(text):
        t = m.group(0)
        if m.group(1):
            key = re.sub(r"\\(.)", r"\1", m.group(1)[1:-1])
            if m.group(2):
                if inside is not None and depth == inside: names.append(key)
                depth += 1
                if key == "guilds" and inside is None: inside = depth
        elif t == "{": depth += 1
        elif t == "}":
            depth -= 1
            if inside is not None and depth < inside: break
    return names


def my_guilds(game):
    names = []
    for f in glob.glob(os.path.join(game, "WTF", "Account", "*", "SavedVariables", "GuildChronicle.lua")):
        with open(f, encoding="utf-8", errors="replace") as fh:
            names += [n for n in guild_names(fh.read()) if n not in names]
    if not names:
        raise Stop("No guild found yet. Log in once with Guild Chronicle switched on, then log out.")
    return names


# ------------------------------------------------------------- the API
def http(req):
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            if e.code == 404: return None
            if e.code in (429, 500, 502, 503, 504) and attempt < 4:
                time.sleep(2 ** attempt)
                continue
            if e.code in (400, 401, 403): raise Stop("Blizzard refused the request (%d). Check the API key: run setup again." % e.code)
            raise Stop("Blizzard's API answered with error %d. Try again later." % e.code)
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            if attempt == 4: raise Stop("Can't reach Blizzard's API: %s" % e)
            time.sleep(2 ** attempt)


def make_api(reg, key):
    auth = base64.b64encode(("%s:%s" % (key["id"], key["secret"])).encode()).decode()
    tok = http(urllib.request.Request("https://oauth.battle.net/token", data=b"grant_type=client_credentials",
                                      headers={"Authorization": "Basic " + auth}))
    if not tok or "access_token" not in tok: raise Stop("Blizzard didn't accept the API key. Run setup again.")

    def get(path):
        url = "https://%s.api.blizzard.com%s?namespace=profile-forever-%s&locale=en_US" % (reg, urllib.parse.quote(path), reg)
        return http(urllib.request.Request(url, headers={"Authorization": "Bearer " + tok["access_token"]}))
    return get


# ------------------------------------------------------------- picking out what the addon shows
def text_of(v):
    if isinstance(v, dict): v = v.get("en_US") or v.get("name")
    return v if isinstance(v, str) else None


def professions(rows):
    out = []
    for p in rows or []:
        r, m = p.get("skill_points"), p.get("max_skill_points")
        for t in p.get("tiers") or []:
            if (t.get("skill_points") or 0) > (r or 0): r, m = t.get("skill_points"), t.get("max_skill_points")
        out.append({"id": p["profession"]["id"], "r": r, "m": m, "s": text_of((p.get("specialization") or {}).get("name"))})
    return out


def talents(d):
    for g in (d or {}).get("specialization_groups") or []:
        if g.get("is_active"):
            rows = [(s.get("spent_points") or 0, s.get("specialization_name") or "?") for s in g.get("specializations") or []]
            rows = sorted((r for r in rows if r[0] > 0), key=lambda r: -r[0])
            return ", ".join("%s %d" % (n, p) for p, n in rows) or None


def stats(d):
    if not d: return []
    def eff(k):
        v = d.get(k)
        return v.get("effective") if isinstance(v, dict) else v
    lines = []
    first = []
    if d.get("health"): first.append("Health {:,}".format(int(d["health"])))
    if d.get("power") and text_of(d.get("power_type")): first.append("{} {:,}".format(text_of(d["power_type"]), int(d["power"])))
    if eff("armor"): first.append("Armor {:,}".format(int(eff("armor"))))
    if first: lines.append(", ".join(first))
    names = (("strength", "Str"), ("agility", "Agi"), ("stamina", "Sta"), ("intellect", "Int"), ("spirit", "Spi"))
    main = ["%s %d" % (n, eff(k)) for k, n in names if eff(k) is not None]
    if main: lines.append(", ".join(main))
    return lines


def fetch(get, guilds, cache, now, say=print, clock=time.time):
    data, fresh = {}, {}
    for guild in guilds:
        slug = re.sub(r"\s+", "-", guild.strip().lower())
        roster = get("/data/wow/guild/%s/roster" % slug)
        if not roster:
            say("%s: not in the API (yet)." % guild)
            continue
        found, people, looked = {}, roster.get("members") or [], 0
        for m in people:
            c = m["character"]
            name = " ".join(x for x in (c.get("name"), c.get("surname")) if x)
            if not c.get("surname") or (c.get("level") or 0) < 10: continue
            base = "/profile/wow/character/" + (c.get("slug") or ("%s-%s" % (c["name"], c["surname"])).lower())
            prof = get(base)
            if not prof: continue           # not logged out at 10+ yet, or the player keeps their profile private
            t = int((prof.get("last_login_timestamp") or 0) / 1000)
            old = cache.get(str(c["id"]))
            if old and old["login"] == t and old["level"] == prof.get("level") and now - old["at"] < REFRESH:
                fresh[str(c["id"])] = old
                found[name] = old["row"]
                continue
            looked += 1
            p = get(base + "/professions")
            row = {"t": t or now, "ilvl": prof.get("equipped_item_level"),
                   "spec": talents(get(base + "/specializations")), "stats": stats(get(base + "/statistics"))}
            if p is not None:
                row["list"], row["sec"] = professions(p.get("primaries")), professions(p.get("secondaries"))
            # "at" is when the row last changed: the addon passes on only what's new
            same = old and {k: v for k, v in old["row"].items() if k != "at"} == row
            row["at"] = old["row"]["at"] if same and "at" in old["row"] else int(clock())
            fresh[str(c["id"])] = {"login": t, "level": prof.get("level"), "at": now, "row": row}
            found[name] = row
        data[guild] = found
        say("%s: %d of %d members are in the Armoury, %d had news." % (guild, len(found), len(people), looked))
    return data, fresh


# ------------------------------------------------------------- the file the game reads
def lua(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, str):
        return '"%s"' % re.sub(r'[\x00-\x1f"\\|]', lambda m: "\\%03d" % ord(m.group(0)), v)
    if isinstance(v, list): return "{%s}" % ",".join(lua(x) for x in v)
    return "{%s}" % ",".join("[%s]=%s" % (lua(k), lua(x)) for k, x in v.items() if x is not None)


TOC = """## Interface: %s
## Title: |cff66ddffGuild Chronicle|r: Armoury data
## Notes: Professions and stats fetched from Blizzard's API by GuildChronicle/tools/armoury.py. Nothing to set up in game.

Data.lua
"""


def save(game, data, now):
    addons = os.path.join(game, "Interface", "AddOns")
    folder = os.path.join(addons, "GuildChronicle_Armoury")
    os.makedirs(folder, exist_ok=True)
    interface = "16001"
    try:
        m = re.search(r"## Interface: (\d+)", open(os.path.join(addons, "GuildChronicle", "GuildChronicle.toc"), encoding="utf-8").read())
        if m: interface = m.group(1)
    except OSError: pass
    body = "GuildChronicleArmoury = {t=%d,guilds={\n" % now
    for guild, people in data.items():
        body += "[%s]={\n" % lua(guild) + "".join("[%s]=%s,\n" % (lua(n), lua(r)) for n, r in sorted(people.items())) + "},\n"
    for name, content in (("GuildChronicle_Armoury.toc", TOC % interface), ("Data.lua", body + "}}\n")):
        path = os.path.join(folder, name)
        with open(path + ".tmp", "w", encoding="utf-8", newline="\n") as fh: fh.write(content)
        os.replace(path + ".tmp", path)


# ------------------------------------------------------------- commands
def load(path, default=None):
    try:
        with open(path, encoding="utf-8") as fh: return json.load(fh)
    except (OSError, ValueError): return default


def store(path, value):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as fh: json.dump(value, fh)


def run(key=None):
    game = game_dir()
    key = key or load(KEY_FILE)
    if not key: raise Stop("No API key yet. Run:  python tools/armoury.py setup")
    now = int(time.time())
    data, cache = fetch(make_api(region(game), key), my_guilds(game), load(CACHE_FILE, {}), now)
    if not data: raise Stop("Blizzard's API doesn't list your guild yet, so nothing was changed.")
    save(game, data, now)
    store(CACHE_FILE, cache)
    print("Saved. Type /reload in game to see it.")


def schedule():
    if os.name != "nt":
        print("To repeat it, add this script to cron.")
        return
    exe = os.path.join(os.path.dirname(sys.executable), "pythonw.exe")
    exe = exe if os.path.exists(exe) else sys.executable
    q = lambda v: "'" + v.replace("'", "''") + "'"
    # PowerShell rather than schtasks, which can't catch up on a run missed while the PC was off
    ps = ("$ErrorActionPreference='Stop'; Register-ScheduledTask -Force -TaskName %s"
          " -Action (New-ScheduledTaskAction -Execute %s -Argument %s)"
          " -Trigger %s"
          " -Settings (New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries)"
          " | Out-Null") % (q(TASK), q(exe), q('"%s"' % os.path.abspath(__file__)),
                            ",".join("(New-ScheduledTaskTrigger -Daily -At %s)" % t for t in TIMES))
    r = subprocess.run(["powershell", "-NoProfile", "-Command", ps], capture_output=True, text=True)
    print("It will now repeat every day at %s, or as soon as it can if the PC was off." % " and ".join(TIMES) if r.returncode == 0
          else "Couldn't schedule it: " + r.stderr.strip())


def setup():
    print("1. Open https://develop.battle.net/access/clients and sign in.\n"
          "2. Create Client: any name, tick 'I do not have a service URL', leave the rest, Save.\n"
          "3. Paste the two codes here.\n")
    reg = region(game_dir())
    client = sys.argv[2] if len(sys.argv) > 2 else input("Client ID: ").strip()
    print("Client ID: " + client)
    while True:
        # Ctrl+V doesn't reach a hidden prompt in every console, but right-click does
        secret = getpass.getpass("Client secret (right-click to paste, it stays hidden, then Enter): ")
        secret = re.sub(r"[^A-Za-z0-9]", "", secret)
        if len(secret) < 20:
            print("  That didn't paste properly. Copy the secret again, then right-click in this window.")
            continue
        key = {"id": client, "secret": secret}
        try:
            make_api(reg, key)
            break
        except Stop as e:
            print("  %s\n  Check that you copied the secret and not the ID." % e)
    store(KEY_FILE, key)
    print("The key works. Fetching your guild, which can take a few minutes the first time...")
    run(key)
    schedule()


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "run"
    if sys.stdout is None: sys.stdout = sys.stderr = open(os.devnull, "w")      # pythonw has no console
    else: sys.stdout.reconfigure(errors="replace")
    try:
        if what == "setup": setup()
        elif what == "stop": subprocess.run(["schtasks", "/Delete", "/F", "/TN", TASK])
        elif what == "run": run()
        else: print(__doc__)
    except Stop as e:
        print(e)
        sys.exit(1)

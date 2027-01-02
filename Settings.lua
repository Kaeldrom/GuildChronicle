-- Guild Chronicle's settings: a page under Options > AddOns, opened from the cog in the guild window, the minimap
-- button, the game's add-on menu by the minimap, or /gch settings.
local GC = GuildChronicle
local ICON = "Interface\\AddOns\\GuildChronicle\\Icon"

-- Settings changed: bring everything on screen up to date.
function GC.ApplySettings()
    GC.ApplyMinimap()
    if GC.ForgetLinks then GC.ForgetLinks() end
    if GC.UI and GC.UI.ApplySettings then GC.UI.ApplySettings() end
end

---------------------------------------------------------------- the page
-- { "check", key, label, tooltip }, { "drop", key, label, tooltip, options }, { "slider", key, label, tooltip, min, max, step },
-- { "button", label, button text, click, tooltip }, { "head", text }
local PAGE = {
    { "head", "Features" },
    { "check", "pageDash", "Dashboard", "The page with the guild's numbers, charts and who levelled up." },
    { "check", "pageActivity", "Activity", "The page with joins, departures, rank changes and level-ups. History is still kept while it's off, so there's no gap if you turn it back on." },
    { "check", "pageLoot", "Raid points", "The raid points page. While it's off, raid loot isn't recorded. Points you already have are kept." },
    { "check", "pagePvp", "PvP", "The page with everyone's kills, deaths and battlegrounds. While it's off, your kills aren't counted for the leaderboard." },
    { "check", "pageHunt", "Bounties", "The page with the enemy players you've killed and who killed you, and the guild's wanted list. While it's off, none of that is recorded." },
    { "check", "roster", "Guild Chronicle roster", "Show our member list in the Roster tab. Turn off for Blizzard's own." },
    { "check", "shareProfs", "Share my professions", "Tell guildmates who use Guild Chronicle what your profession skills are. Turning it off doesn't take back what they already have." },
    { "check", "sharePvp", "Share my kills", "Put your kills on the leaderboard of guildmates who use Guild Chronicle. Turning it off doesn't take back what they already have, and your totals on Blizzard's public Armoury can still be counted." },
    { "head", "Bounties" },
    { "check", "huntAlerts", "Warn me about wanted players", "A message on your screen when someone on the wanted list is nearby. At most once every five minutes for each of them. Never in battlegrounds." },
    { "check", "huntKillers", "Warn me about anyone who has killed me", "The same for every player who has ever killed you, wanted or not. That can be a lot of people." },
    { "check", "huntSound", "With a sound", "Play the raid warning sound with those messages." },
    { "check", "huntGuild", "News from guildmates", "Tell you when a guildmate sees someone on the wanted list, adds someone to it, or kills one of them who has killed you. Only you see it." },
    { "check", "huntTooltip", "History on tooltips", "When you point at an enemy player: how often they killed you and you killed them, and whether they're wanted." },
    { "check", "shareHunt", "Share bounties with the guild", "Swap the wanted list with guildmates who use Guild Chronicle, with sightings of the players on it and your score against them, and take in what anyone types in guild chat with !wanted, !unwanted and !seen. Only wanted players' whereabouts are sent, which shows where you are at that moment." },
    { "head", "Roster" },
    { "check", "groupAlts", "One row per person", "Keep alts under their main, going by the guild notes. Turn off for one row per character." },
    { "check", "playStyles", "Blizzard's Preferred Play Styles tab", "Show Blizzard's tab on the side of the guild window. Reopen the guild window to see the change." },
    { "head", "Chat" },
    { "check", "chatMains", "Main's name after alts", "In chat, an alt's name is followed by their main's: Small Alt (Bigmain). Also in the guild window's Chat tab." },
    { "check", "chatList", "Whose alt it is in the Chat tab's list", "In the guild window's Chat tab, the list on the right shows the character each person is on, with their main's name in grey beside an alt. Turn off for Blizzard's own list. Needs One row per person." },
    { "check", "loginSummary", "Summary when I log in", "A line in your chat about what happened in the guild while you were away. Only you see it." },
    { "drop", "levels", "Level-ups to log", "Which level-ups go in the Activity page.", { { "milestones", "Every 10 levels" }, { "all", "All of them" } } },
    { "head", "Raid points" },
    { "button", "Name of the points", "Rename", function() StaticPopup_Show("GUILDCHRONICLE_LABEL") end, "SP, DKP or whatever your guild calls them." },
    { "drop", "minQuality", "Loot to record", "The lowest quality of raid loot that's recorded.",
        { { 2, "Uncommon and better" }, { 3, "Rare and better" }, { 4, "Epic and better" }, { 5, "Legendary only" } } },
    { "check", "announceCharges", "Announce charged loot", "Tell the raid when you charge a drop to someone." },
    { "slider", "announceCount", "Names when announcing standings", "How many players are listed.", 5, 40, 5 },
    { "head", "Buttons" },
    { "check", "minimap", "Minimap button", "It's also in the game's add-on menu by the minimap, whichever you choose here." },
}
GC.SETTINGS_PAGE = PAGE

-- Two settings are stored the other way round, or not at all until changed.
local function get(key)
    if key == "roster" then return not GC.S().blizzardRoster end
    if key == "minimap" then return not GC.S().minimap.hide end
    local v = GC.S()[key]
    if type(GC.DEFAULTS[key]) == "boolean" then return v and true or false end
    return v
end
local function set(key, v)
    if key == "roster" then GC.S().blizzardRoster = not v or nil
    elseif key == "minimap" then GC.S().minimap.hide = not v
    else GC.S()[key] = v end
    GC.ApplySettings()
end
GC.GetSetting, GC.SetSetting = get, set

local function default(key)
    if key == "roster" or key == "minimap" then return true end
    return GC.DEFAULTS[key]
end

function GC.RegisterSettings()
    if GC.category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    local category, layout = Settings.RegisterVerticalLayoutCategory("Guild Chronicle")
    local function setting(row, kind)
        return Settings.RegisterProxySetting(category, "GUILDCHRONICLE_" .. row[2]:upper(), kind, row[3], default(row[2]),
            function() return get(row[2]) end, function(v) set(row[2], v) end)
    end
    for _, row in ipairs(PAGE) do
        local kind = row[1]
        if kind == "head" then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(row[2]))
        elseif kind == "check" then
            Settings.CreateCheckbox(category, setting(row, Settings.VarType.Boolean), row[4])
        elseif kind == "drop" then
            local number = type(row[5][1][1]) == "number"
            Settings.CreateDropdown(category, setting(row, number and Settings.VarType.Number or Settings.VarType.String), function()
                local c = Settings.CreateControlTextContainer()
                for _, o in ipairs(row[5]) do c:Add(o[1], o[2]) end
                return c:GetData()
            end, row[4])
        elseif kind == "slider" then
            local o = Settings.CreateSliderOptions(row[5], row[6], row[7])
            o:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
            Settings.CreateSlider(category, setting(row, Settings.VarType.Number), o, row[4])
        elseif kind == "button" then
            layout:AddInitializer(CreateSettingsButtonInitializer(row[2], row[3], row[4], row[5], true))
        end
    end
    Settings.RegisterAddOnCategory(category)
    GC.category = category
end

function GC.OpenSettings()
    if not GC.category then return end
    if InCombatLockdown and InCombatLockdown() then GC.Print("The settings can't be opened in combat.") return end
    Settings.OpenToCategory(GC.category:GetID())
end

function GC.SetLabel(name)
    name = (name or ""):gsub("|", ""):match("^%s*(.-)%s*$"):sub(1, 12)
    if name == "" then return end
    GC.S().label = name
    GC.Print("Points are now called " .. name .. ".")
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
end

if StaticPopupDialogs then
    local function box(d) return d.GetEditBox and d:GetEditBox() or d.editBox end
    StaticPopupDialogs.GUILDCHRONICLE_LABEL = {
        text = "What are the raid points called?",
        button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel",
        hasEditBox = true, maxLetters = 12, timeout = 0, whileDead = true, hideOnEscape = true,
        OnShow = function(d) box(d):SetText(GC.S().label); box(d):HighlightText() end,
        OnAccept = function(d) GC.SetLabel(box(d):GetText()) end,
        EditBoxOnEnterPressed = function(e) GC.SetLabel(e:GetText()); e:GetParent():Hide() end,
        EditBoxOnEscapePressed = function(e) e:GetParent():Hide() end,
    }
end

---------------------------------------------------------------- the ways in
local function click(_, key)
    if key == "RightButton" then GC.OpenSettings() elseif GC.UI and GC.UI.Open then GC.UI.Open() end
end
local function tip(tt)
    tt:AddLine("Guild Chronicle")
    tt:AddLine("Left click: open", 1, 1, 1)
    tt:AddLine("Right click: settings", 1, 1, 1)
end

-- The game's add-on menu calls these by name (see the .toc).
function GuildChronicle_MenuClick(_, key) click(nil, key) end
function GuildChronicle_MenuEnter(_, owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    tip(GameTooltip)
    GameTooltip:Show()
end
function GuildChronicle_MenuLeave() GameTooltip:Hide() end

-- LibDataBroker is how bars like Titan Panel find add-ons, and LibDBIcon how minimap button managers do. Nearly everyone
-- has them through some other add-on, so they aren't bundled: without LibDBIcon we draw a plain button of our own.
local function lib(name) return LibStub and LibStub.GetLibrary and LibStub:GetLibrary(name, true) end

local function place(b)
    local a = math.rad(GC.S().minimap.minimapPos or 200)
    local r = (Minimap:GetWidth() / 2) + 5
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function ownButton()
    local b = CreateFrame("Button", "LibDBIcon10_GuildChronicle", Minimap)      -- a name button managers look for
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    back:SetSize(24, 24)
    back:SetPoint("CENTER", b, "CENTER", 0, 0)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(50, 50)
    ring:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); tip(GameTooltip); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local s = Minimap:GetEffectiveScale()
            local x, y = GetCursorPosition()
            GC.S().minimap.minimapPos = math.deg(math.atan2(y / s - my, x / s - mx)) % 360
            place(self)
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    place(b)
    return b
end

function GC.ApplyMinimap()
    if not Minimap then return end
    local db, icons = GC.S().minimap, lib("LibDBIcon-1.0")
    if GC.broker == nil then
        local broker = lib("LibDataBroker-1.1")
        GC.broker = broker and broker:NewDataObject("GuildChronicle", { type = "launcher", label = "Guild Chronicle",
            icon = ICON, OnClick = click, OnTooltipShow = tip }) or false
        if GC.broker and icons then icons:Register("GuildChronicle", GC.broker, db); GC.usesLib = true end
    end
    if GC.usesLib then icons:Refresh("GuildChronicle", db) return end
    if not GC.mapButton and not db.hide then GC.mapButton = ownButton() end
    if GC.mapButton then GC.mapButton:SetShown(not db.hide) end
end

local f = CreateFrame("Frame")
GC.settingsEvents = f
f:RegisterEvent("PLAYER_LOGIN")      -- every add-on's libraries are in by now
f:SetScript("OnEvent", function() GC.RegisterSettings(); GC.ApplyMinimap() end)

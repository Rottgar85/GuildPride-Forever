-- GuildPride: Chatverlauf zum Kopieren und Nachlesen (/gp chat, kleiner Knopf am Chatfenster)
-- Liest nur mit; der normale Chat wird nie verändert (Umschreiben hat früher Nachrichten verschluckt).
-- * chatLog:        Nachrichten merken und den Knopf am Chat zeigen
-- * chatLogKeep:    Verlauf über /reload und Ausloggen behalten (GuildPrideDB.chatHistory, je Charakter)
-- * chatLogWhisper: auch Flüsternachrichten behalten (ab Werk aus)
-- Der Verlauf verlässt den Rechner nicht und kommt nicht in die Datensicherung (Cleanup.RELEARN).
local ADDON, ns = ...
local L = ns.L

local C = {}
ns.ChatLog = C

local MAX_LIVE, MAX_KEEP, MAX_DAYS, MAX_SHOW = 1000, 300, 7, 500
local Secret = ns.IsSecret
local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
local function On(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] == true end

-- Ereignis → { Art, Kennung vor dem Namen, Farbe aus ChatTypeInfo, gesendet }
local EVENTS = {
    CHAT_MSG_GUILD = { "guild", L["Gilde"], "GUILD" }, CHAT_MSG_OFFICER = { "guild", L["Offiziere"], "OFFICER" },
    CHAT_MSG_WHISPER = { "whisper", nil, "WHISPER" }, CHAT_MSG_WHISPER_INFORM = { "whisper", nil, "WHISPER_INFORM", true },
    CHAT_MSG_BN_WHISPER = { "whisper", nil, "BN_WHISPER" }, CHAT_MSG_BN_WHISPER_INFORM = { "whisper", nil, "BN_WHISPER_INFORM", true },
    CHAT_MSG_PARTY = { "group", L["Gruppe"], "PARTY" }, CHAT_MSG_PARTY_LEADER = { "group", L["Gruppe"], "PARTY_LEADER" },
    CHAT_MSG_RAID = { "group", L["Raid"], "RAID" }, CHAT_MSG_RAID_LEADER = { "group", L["Raid"], "RAID_LEADER" },
    CHAT_MSG_RAID_WARNING = { "group", L["Raid"], "RAID_WARNING" }, CHAT_MSG_INSTANCE_CHAT = { "group", L["Instanz"], "INSTANCE_CHAT" },
    CHAT_MSG_INSTANCE_CHAT_LEADER = { "group", L["Instanz"], "INSTANCE_CHAT_LEADER" },
    CHAT_MSG_CHANNEL = { "channel", nil, "CHANNEL" },
    CHAT_MSG_SAY = { "say", nil, "SAY" }, CHAT_MSG_YELL = { "say", nil, "YELL" },
    CHAT_MSG_SYSTEM = { "system", nil, "SYSTEM" }, CHAT_MSG_LOOT = { "system", nil, "LOOT" },
}
local KINDS = { { "all", L["Alle"] }, { "guild", L["Gilde"] }, { "whisper", L["Flüstern"] }, { "group", L["Gruppe"] },
    { "channel", L["Kanäle"] }, { "say", L["Sagen"] }, { "system", L["System"] } }

local log, nextId = {}, 0
function C.List() return log end
function C.Clear() wipe(log) end

---------------------------------------------------------------------
-- Text
---------------------------------------------------------------------
-- Webadressen außerhalb vorhandener Links anklickbar machen
local function LinkWords(text)
    return (text:gsub("%S+", function(word)
        if word:find("|", 1, true) then return end
        local url = ns.QoL.FindURLs(word)[1]
        if not url then return end
        local s, e = word:find(url, 1, true)
        return word:sub(1, s - 1) .. "|cff66bbff|Haddon:GuildPride:url:" .. url .. "|h" .. url .. "|h|r" .. word:sub(e + 1)
    end))
end
function C.Linkify(text)
    local out, pos = {}, 1
    while true do
        local s, e = text:find("|H.-|h.-|h", pos)
        if not s then break end
        out[#out + 1] = LinkWords(text:sub(pos, s - 1))
        out[#out + 1] = text:sub(s, e)
        pos = e + 1
    end
    out[#out + 1] = LinkWords(text:sub(pos))
    return table.concat(out)
end

local function Who(e) return Ambiguate(e.who, "none") end
-- Zeile als reiner Text zum Kopieren
function C.Plain(e)
    local s = date("[%H:%M] ", e.t)
    if e.tag then s = s .. "[" .. e.tag .. "] " end
    if e.who then s = s .. (e.out and (L["An %s"]):format(Who(e)) or Who(e)) .. ": " end
    return (ns.PlainText((s .. e.text):gsub("|K.-|k", "?")))
end

local function Colour(e)
    local c = ChatTypeInfo and e.c and ChatTypeInfo[e.c]
    if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
    return 0.92, 0.90, 0.88
end
local function Line(e)
    local s = "|cff9a8f78|Haddon:GuildPride:line:" .. e.id .. "|h" .. date("%H:%M", e.t) .. "|h|r "
    if e.tag then s = s .. "[" .. e.tag .. "] " end
    if e.who then
        local name = Who(e)
        local c = e.cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.cls]
        if type(c) == "table" and type(c.colorStr) == "string" then name = "|c" .. c.colorStr .. name .. "|r" end
        if not e.bn then name = "|Hplayer:" .. e.who .. "|h" .. name .. "|h" end
        s = s .. (e.out and (L["An %s"]):format(name) or name) .. ": "
    end
    return s .. C.Linkify(e.text)
end

function C.Filter(kind, search)
    local out = {}
    search = strtrim(search or ""):lower()
    for _, e in ipairs(log) do
        if (kind == "all" or e.k == kind) and (search == "" or C.Plain(e):lower():find(search, 1, true)) then out[#out + 1] = e end
    end
    return out
end

---------------------------------------------------------------------
-- Mitlesen
---------------------------------------------------------------------
-- Datenkanäle von GuildPride sind kein Chat
local function OwnChannel(name)
    local low = name:lower()
    for _, own in ipairs({ ns.AH and ns.AH.CHANNEL or "", ns.Rares and ns.Rares.CHANNEL or "",
        ns.PublicChannelName and ns.PublicChannelName() or "", ns.DataChannelName and ns.DataChannelName() or "" }) do
        if type(own) == "string" and own ~= "" and own:lower() == low then return true end
    end
    return false
end

local function Add(event, text, sender, base, guid)
    local def = EVENTS[event]
    if not Opt("chatLog") or not def then return end
    if Secret(text) or Secret(sender) or Secret(base) or type(text) ~= "string" or text == "" then return end
    -- Absagen auf Hintergrund-Flüstern von Addons: Diese blenden sie im normalen Chat aus, hier kämen sie alle an
    if event == "CHAT_MSG_SYSTEM" and ns.NotFoundName and ns.NotFoundName(text) then return end
    local e = { t = GetServerTime(), k = def[1], tag = def[2], c = def[3], out = def[4], text = text }
    if def[1] == "channel" then
        if type(base) == "string" and base ~= "" then
            if OwnChannel(base) then return end
            e.tag = base
        end
    end
    if def[1] ~= "system" and type(sender) == "string" and sender ~= "" then
        e.who = sender
        e.bn = event:find("_BN_", 1, true) and true or nil
        if not e.bn and not Secret(guid) and type(guid) == "string" and guid ~= "" and GetPlayerInfoByGUID then
            local ok, _, cls = pcall(GetPlayerInfoByGUID, guid)
            if ok and not Secret(cls) and type(cls) == "string" then e.cls = cls end
        end
    end
    nextId = nextId + 1
    e.id = nextId
    log[#log + 1] = e
    -- in Blöcken kürzen, nicht bei jeder Nachricht
    if #log > MAX_LIVE then
        local keep = {}
        for i = #log - MAX_LIVE + 100, #log do keep[#keep + 1] = log[i] end
        wipe(log)
        for i, v in ipairs(keep) do log[i] = v end
    end
    if C.Live then C.Live(e) end
end

---------------------------------------------------------------------
-- Behalten
---------------------------------------------------------------------
local function Keepable(e)
    if type(e) ~= "table" or type(e.t) ~= "number" or type(e.k) ~= "string" or type(e.text) ~= "string" then return false end
    if e.k == "system" or e.bn or (e.k == "whisper" and not On("chatLogWhisper")) then return false end
    return e.t > GetServerTime() - MAX_DAYS * 86400
end
local function Trim(list)
    local ok = {}
    for _, e in ipairs(type(list) == "table" and list or {}) do if Keepable(e) then ok[#ok + 1] = e end end
    local out = {}
    for i = math.max(1, #ok - MAX_KEEP + 1), #ok do out[#out + 1] = ok[i] end
    return out
end
function C.Save()
    if type(GuildPrideDB) ~= "table" then return end
    if not Opt("chatLog") or not Opt("chatLogKeep") then GuildPrideDB.chatHistory = nil; return end
    if type(GuildPrideDB.chatHistory) ~= "table" then GuildPrideDB.chatHistory = {} end
    GuildPrideDB.chatHistory[ns.Me()] = Trim(log)
end
-- Beim Einloggen: Gespeichertes vor das stellen, was schon angekommen ist; Altes aller Charaktere weg
function C.Load()
    if type(GuildPrideDB) ~= "table" then return end
    if not Opt("chatLog") or not Opt("chatLogKeep") then GuildPrideDB.chatHistory = nil; return end
    local all = type(GuildPrideDB.chatHistory) == "table" and GuildPrideDB.chatHistory or {}
    local names = {}
    for name in pairs(all) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        local list = Trim(all[name])
        all[name] = #list > 0 and list or nil
    end
    GuildPrideDB.chatHistory = all
    local merged = {}
    for _, e in ipairs(all[ns.Me()] or {}) do
        nextId = nextId + 1
        e.id = nextId
        merged[#merged + 1] = e
    end
    for _, e in ipairs(log) do merged[#merged + 1] = e end
    wipe(log)
    for i, e in ipairs(merged) do log[i] = e end
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win, msgs, search, buttons
local kind, lastDay = "all", nil

-- Klick im Fenster: Uhrzeit → Zeile kopieren, Adresse → Adresse kopieren, sonst wie im normalen Chat
function C.Click(link, text, button)
    if Secret(link) or type(link) ~= "string" then return end
    local url = link:match("^addon:GuildPride:url:(.+)$")
    if url then ns.ShowCopy(L["Webadresse kopieren (Strg+C) und im Browser einfügen"], url); return end
    local id = tonumber(link:match("^addon:GuildPride:line:(%d+)$"))
    if id then
        for _, e in ipairs(log) do if e.id == id then ns.ShowCopy(L["Nachricht kopieren"], C.Plain(e)); return end end
        return
    end
    if SetItemRef then pcall(SetItemRef, link, text, button) end
end

local TIPS = { item = true, spell = true, quest = true, enchant = true }
local function Hover(self, link)
    if type(link) ~= "string" then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if link:find("^addon:GuildPride:") then
        GameTooltip:SetText(link:find(":url:", 1, true) and L["Klick: Adresse kopieren"] or L["Klick: Zeile kopieren"])
    elseif not TIPS[link:match("^(%a+):") or ""] or not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then
        GameTooltip:Hide(); return
    end
    GameTooltip:Show()
end

local function DayText(t)
    local day, now = date("%Y%m%d", t), GetServerTime()
    return day == date("%Y%m%d", now) and L["Heute"] or day == date("%Y%m%d", now - 86400) and L["Gestern"] or ns.FormatDay(t)
end
local function Show(e)
    local day = date("%Y%m%d", e.t)
    if day ~= lastDay then
        lastDay = day
        msgs:AddMessage(("|cffb8a06a––––  %s  ––––|r"):format(DayText(e.t)))
    end
    msgs:AddMessage(Line(e), Colour(e))
end
local function Found() return C.Filter(kind, search:GetText()) end
function C.Refresh()
    if not win or not win:IsShown() then return end
    for _, b in ipairs(buttons) do ns.Kit.SetActive(b, b.kind == kind) end
    msgs:Clear()
    lastDay = nil
    local list = Found()
    for i = math.max(1, #list - MAX_SHOW + 1), #list do Show(list[i]) end
    win.empty:SetShown(#list == 0)
    msgs:ScrollToBottom()
end
-- Neue Nachricht: nur anhängen, damit der Leser beim Hochblättern seine Stelle behält
function C.Live(e)
    if not win or not win:IsShown() or not (kind == "all" or kind == e.k) then return end
    local s = strtrim(search:GetText() or ""):lower()
    if s ~= "" and not C.Plain(e):lower():find(s, 1, true) then return end
    win.empty:Hide()
    Show(e)
end
function C.CopyAll()
    if not win then return end
    local lines, day = {}, nil
    for _, e in ipairs(Found()) do
        local d = date("%Y%m%d", e.t)
        if d ~= day then day = d; lines[#lines + 1] = "---- " .. DayText(e.t) .. " ----" end
        lines[#lines + 1] = C.Plain(e)
    end
    ns.ShowCopy(L["Chatverlauf kopieren"], table.concat(lines, "\n"))
end

local function Build()
    win = ns.Kit.Window({ name = "GuildPrideChatLogFrame", title = L["Chatverlauf"], width = 720, height = 470, strata = "HIGH",
        sub = L["Klick auf die Uhrzeit kopiert die Zeile, Klick auf eine Webadresse kopiert die Adresse."] })
    buttons = {}
    local last
    for _, k in ipairs(KINDS) do
        local b = ns.Kit.Button(win, k[2], 74, function() kind = k[1]; C.Refresh() end)
        b.kind = k[1]
        if last then b:SetPoint("LEFT", last, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 14, -58) end
        last, buttons[#buttons + 1] = b, b
    end
    search = ns.Kit.Search(win, 130, L["Suchen …"], function() ns.Debounce("chatlog", 0.2, C.Refresh) end)
    search:SetPoint("TOPRIGHT", -16, -59)
    local box = CreateFrame("Frame", nil, win)
    box:SetPoint("TOPLEFT", 14, -90); box:SetPoint("BOTTOMRIGHT", -14, 46)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); ns.Paint(bg, "field", 0.6)
    ns.Edge(box, "edge", 0.6)
    msgs = CreateFrame("ScrollingMessageFrame", nil, box)
    msgs:SetPoint("TOPLEFT", 10, -8); msgs:SetPoint("BOTTOMRIGHT", -24, 8)
    msgs:SetFontObject(GPFont_Chat)
    msgs:SetJustifyH("LEFT"); msgs:SetFading(false); msgs:SetSpacing(3)
    msgs:SetMaxLines(MAX_SHOW + 500)
    msgs:SetHyperlinksEnabled(true)
    msgs:SetScript("OnHyperlinkClick", function(_, link, text, button) ns.Try(C.Click, link, text, button) end)
    msgs:SetScript("OnHyperlinkEnter", function(self, link) ns.Try(Hover, self, link) end)
    msgs:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    msgs:EnableMouseWheel(true)
    msgs:SetScript("OnMouseWheel", function(self, delta)
        for _ = 1, 3 do if delta > 0 then self:ScrollUp() else self:ScrollDown() end end
    end)
    if ScrollUtil and ScrollUtil.InitScrollingMessageFrameWithScrollBar then
        local bar = CreateFrame("EventFrame", nil, box, "MinimalScrollBar")
        bar:SetPoint("TOPRIGHT", -6, -8); bar:SetPoint("BOTTOMRIGHT", -6, 8)
        ScrollUtil.InitScrollingMessageFrameWithScrollBar(msgs, bar)
    end
    win.empty = box:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
    win.empty:SetPoint("CENTER"); win.empty:SetText(L["Keine Nachrichten gefunden."])
    local copy = ns.Kit.Button(win, L["Alles kopieren"], 140, function() C.CopyAll() end)
    copy:SetPoint("BOTTOMRIGHT", -14, 14)
    local down = ns.Kit.Button(win, L["Zum Ende"], 100, function() msgs:ScrollToBottom() end)
    down:SetPoint("RIGHT", copy, "LEFT", -6, 0)
    win:SetScript("OnShow", function() C.Refresh() end)
end

function C.Toggle()
    if type(GuildPrideDB) ~= "table" then return end
    if not Opt("chatLog") then ns.Print(L["Der Chatverlauf ist aus. Einschalten: Einstellungen › Komfort."]); return end
    if not win then Build() end
    win:SetShown(not win:IsShown())
end
ns.Command({ "chat", "chatlog", "verlauf" }, function() C.Toggle() end)

-- Knopf oben rechts am Chatfenster: blass, bis die Maus darüber ist. Er hängt am normalen Chat
-- und verschwindet mit ihm, wenn ein anderes Chat-Addon ihn ersetzt.
local knob
function C.UpdateButton()
    if not ChatFrame1 then return end
    if not knob then
        if not Opt("chatLog") then return end
        knob = CreateFrame("Button", nil, ChatFrame1)
        knob:SetSize(18, 18)
        knob:SetPoint("TOPRIGHT", ChatFrame1, "TOPRIGHT", -2, -2)
        knob:SetNormalTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
        knob:SetAlpha(0.35)
        knob:SetScript("OnEnter", function(self)
            self:SetAlpha(1)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(L["Chatverlauf"])
            GameTooltip:AddLine(L["Nachrichten kopieren, suchen und nachlesen (/gp chat)"], 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        knob:SetScript("OnLeave", function(self) self:SetAlpha(0.35); GameTooltip:Hide() end)
        knob:SetScript("OnClick", function() ns.Try(C.Toggle) end)
    end
    knob:SetShown(Opt("chatLog"))
end
-- Schalter geändert: Abgeschaltetes gleich löschen, nicht erst beim Ausloggen
function C.Changed()
    if not Opt("chatLog") then C.Clear(); if win then win:Hide() end end
    C.Save()
    C.UpdateButton()
end

local names = {}
for e in pairs(EVENTS) do names[#names + 1] = e end
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "PLAYER_LOGOUT", unpack(names))
ev:SetScript("OnEvent", function(_, event, text, sender, _, _, _, _, _, _, base, _, _, guid)
    if event == "PLAYER_LOGIN" then ns.Try(C.Load); ns.Try(C.UpdateButton)
    elseif event == "PLAYER_LOGOUT" then ns.Try(C.Save)
    else ns.Try(Add, event, text, sender, base, guid) end
end)

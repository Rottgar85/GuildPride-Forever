-- GuildPride: Gildenallianz – Seite „Gildenallianz“ im Gildenfenster, Event-Fenster und Eingaben
-- Zeigt nur an und ruft auf: was erlaubt ist, entscheiden GuildPrideAllianceGuilds/-Chat/-Events.
-- Der Eintrag in der Seitenleiste ist nur da, wenn A.Enabled() (Feld „show“, siehe GuildPrideUI.lua).
-- Muss nach GuildPrideUI.lua und den anderen Allianz-Dateien geladen sein.
local ADDON, ns = ...
local L = ns.L
local A = ns.Alliance
local R, N, G, C, E = A.Rules, A.Net, A.Guilds, A.Chat, A.Events

local U = {}
A.UI = U
local WIDTH, LEFT, GAP = 662, 404, 10
local CHAT_LINES = 10

local function Short(name) return Ambiguate(name or "?", "none") end
local function Say(ok, why)
    if not ok and why then ns.Print(why) end
    if ns.RefreshUI then ns.RefreshUI() end
    return ok
end
-- Eingabefeld einer Rückfrage (eigene oder Blizzards)
local function Text(dialog)
    local eb = dialog.editBox or dialog.EditBox
    return strtrim(eb and eb:GetText() or "")
end

local STATUS_TEXT = { yes = L["Zugesagt"], maybe = L["Vielleicht"], no = L["Abgesagt"] }
local STATUS_PILL = { yes = "good", maybe = "gold", no = "bad" }
local ROLE_TEXT = { TANK = "Tank", HEALER = L["Heiler"], DAMAGER = L["DD"] }
local ROLES, ANSWERS = { "TANK", "HEALER", "DAMAGER" }, { "yes", "maybe", "no" }

---------------------------------------------------------------------
-- Eingaben und Rückfragen
---------------------------------------------------------------------
local function Ask(which, text, button, letters, fn)
    StaticPopupDialogs["GUILDPRIDE_ALLIANCE_" .. which] = {
        text = text, button1 = button, button2 = CANCEL, hasEditBox = letters and true or nil, maxLetters = letters,
        OnAccept = function(self, data) fn(letters and Text(self) or data) end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end
local function Show(which, text1, data) ns.Popup("GUILDPRIDE_ALLIANCE_" .. which, text1, nil, data) end

Ask("CREATE", L["Wie soll die Allianz heißen?"], L["Gründen"], 40, function(text) Say(G.Create(text)) end)
Ask("ASK", L["Welchen Offizier der anderen Gilde möchtest du einladen? Er muss online sein und GuildPride haben."], L["Einladen"], 60,
    function(text) Say(G.Invite(text)) end)
Ask("ADDRELAY", L["Welcher Charakter deiner Gilde soll Relay werden? Über Relays läuft die Verbindung; trage am besten mehrere ein, die oft online sind."],
    L["Hinzufügen"], 60, function(text) Say(G.AddRelay(text)) end)
Ask("DELRELAY", L["%s als Relay entfernen?"], L["Entfernen"], nil, function(name) Say(G.RemoveRelay(name)) end)
Ask("DISCONNECT", L["Verbindung zur Gilde „%s“ trennen?"], L["Trennen"], nil, function(name) Say(G.Disconnect(name)) end)
Ask("DELEVENT", L["Allianz-Event „%s“ löschen? Es verschwindet bei allen Gilden."], L["Löschen"], nil, function(id) Say(E.Delete(id)) end)

---------------------------------------------------------------------
-- Inhalt der Karten
---------------------------------------------------------------------
function U.EventRows()
    local db, out = A.DB(), {}
    for i, x in ipairs(E.List()) do
        local s = db.signups[x.id] and db.signups[x.id][ns.Me()]
        out[i] = { text = x.e.title, sub = ("%s · %s · %s"):format(ns.FormatDate(x.e.t, "short"), G.NameOf(x.e.owner), E.Counts(x.id)),
            pill = s and { STATUS_TEXT[s.s], STATUS_PILL[s.s] } or { L["offen"] },
            click = function() U.ShowEvent(x.id) end }
    end
    return out
end

function U.ChatText()
    local db, out = A.DB(), {}
    local list = db and db.chat or {}
    for i = #list, 1, -1 do
        local e = list[i]
        if not (ns.Block and ns.Block.IsBlocked(e.by)) then
            table.insert(out, 1, ("|cff92969d%s|r |cff66ccff<%s> %s:|r %s"):format(date("%H:%M", e.t), G.NameOf(e.owner), Short(e.by), e.text))
        end
        if #out >= CHAT_LINES then break end
    end
    return table.concat(out, "\n")
end

function U.GuildRows()
    local out, officer = {}, R.IsManager()
    for i, x in ipairs(G.List()) do
        local on = N.IsOnline(x.gid)
        out[i] = { text = x.g.name or "?", pill = { on and L["verbunden"] or L["nicht erreichbar"], on and "good" or "bad" },
            sub = not on and x.g.seen and (L["zuletzt %s"]):format(ns.FormatDate(x.g.seen, "short")) or nil,
            click = officer and function() Show("DISCONNECT", x.g.name, x.g.name) end or nil }
    end
    return out
end

local SHARE_TEXT = { events = L["Events"], signups = L["Anmeldungen"], chat = L["Chat"] }
function U.ShareRows()
    local db, out, officer = A.DB(), {}, R.IsManager()
    for i, key in ipairs(A.SHARES) do
        local on = db.me.shares[key]
        out[i] = { text = SHARE_TEXT[key], pill = { on and L["an"] or L["aus"], on and "good" or nil },
            click = officer and function() Say(G.SetShare(key, not on)) end or nil }
    end
    return out
end

function U.RelayRows()
    local db, out, online, officer = A.DB(), {}, {}, R.IsManager()
    for _, m in ipairs(ns.RosterList()) do if m.online then online[ns.Normalize(m.full)] = true end end
    for i, name in ipairs(db.me.relays) do
        local on = online[ns.Normalize(name)] or R.SameName(name, ns.Me())
        out[i] = { text = Short(name), pill = { on and L["online"] or L["offline"], on and "good" or nil },
            click = officer and function() Show("DELRELAY", Short(name), name) end or nil }
    end
    return out
end

-- Offene Einladungen (nur für Offiziere); wartend = wie viele brauchen eine Antwort von hier
function U.InviteRows()
    local db, out, waiting = A.DB(), {}, 0
    if not db or not R.IsManager() then return out, 0 end
    for id, i in pairs(db.invites) do
        local row = { t = i.t, text = Short(i.who) }
        if i.dir == "in" and (i.state == "asked" or i.state == "accepted") then
            row.text = ("%s <%s>"):format(Short(i.who), i.guild or "?")
            row.sub = (L["lädt euch ein: %s"]):format(i.name or "?")
            row.pill = i.state == "asked" and { L["annehmen?"], "gold" } or { L["wartet"] }
            row.click = function() ns.Popup("GUILDPRIDE_ALLIANCE_INVITE", row.text, i.name, id) end
            if i.state == "asked" then waiting = waiting + 1 end
        elseif i.dir == "out" and i.state == "accepted" then
            row.sub = (L["sagt für „%s“ zu"]):format(i.guild or "?")
            row.pill = { L["bestätigen?"], "gold" }
            row.click = function() ns.Popup("GUILDPRIDE_ALLIANCE_CONFIRM", Short(i.who), i.guild, id) end
            waiting = waiting + 1
        elseif i.dir == "out" and (i.state == "sent" or i.state == "confirming") then
            row.sub, row.pill = L["von euch eingeladen"], { L["wartet"] }
        else
            row = nil
        end
        if row then out[#out + 1] = row end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out, waiting
end

---------------------------------------------------------------------
-- Fenster: ein Event
---------------------------------------------------------------------
local win, shownId, role
local function Error(text) win.err:SetText(text or "") end

function U.EventText(id)
    local e, out, signs = A.DB().events[id], {}, E.Signups(id)
    if e.desc and e.desc ~= "" then out[1] = e.desc .. "\n" end
    out[#out + 1] = (L["Erstellt von %s"]):format(Short(e.by))
    for _, key in ipairs(ANSWERS) do
        local list = signs[key]
        out[#out + 1] = ("\n|cffffd100%s (%d)|r"):format(STATUS_TEXT[key], #list)
        for _, x in ipairs(list) do
            out[#out + 1] = ("%s |cff92969d<%s>|r%s"):format(Short(x.name), x.guild, x.r and (" · " .. ROLE_TEXT[x.r]) or "")
        end
    end
    return table.concat(out, "\n")
end

local function Paint()
    if not (win and win:IsShown()) then return end
    local db = A.Enabled() and A.DB()
    local e = db and db.events[shownId]
    if not e or e.deleted or not e.title then win:Hide(); return end
    win.title:SetText(e.title)
    win.sub:SetText(("%s · %s"):format(ns.FormatDate(e.t, "long"), G.NameOf(e.owner)))
    win.body:SetText(U.EventText(shownId))
    win.child:SetHeight(math.max(10, (tonumber(win.body:GetStringHeight()) or 10) + 10))
    local s = db.signups[shownId] and db.signups[shownId][ns.Me()]
    for _, key in ipairs(ANSWERS) do ns.Kit.SetActive(win.answer[key], s ~= nil and s.s == key) end
    for _, key in ipairs(ROLES) do ns.Kit.SetActive(win.role[key], role == key) end
    local own = R.IsManager() and e.owner == db.me.gid
    win.edit:SetShown(own); win.delete:SetShown(own)
end

local function SignUp(status)
    local ok, why = E.SignUp(shownId, status, role)
    Error(not ok and why or nil)
    Paint()
end

local function BuildEvent()
    win = ns.Kit.Window({ name = "GuildPrideAllianceEvent", width = 440, height = 460 })
    local scroll = ns.NewScroll(win)
    scroll:SetPoint("TOPLEFT", 18, -58)
    scroll:SetPoint("BOTTOMRIGHT", -34, 120)
    win.child = CreateFrame("Frame", nil, scroll)
    win.child:SetSize(380, 10)
    scroll:SetScrollChild(win.child)
    win.body = win.child:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    win.body:SetPoint("TOPLEFT", 2, -2); win.body:SetWidth(374)
    win.body:SetJustifyH("LEFT"); win.body:SetSpacing(3)
    win.err = win:CreateFontString(nil, "OVERLAY", "GPFont_Red")
    win.err:SetPoint("BOTTOMLEFT", 18, 100); win.err:SetPoint("BOTTOMRIGHT", -18, 100)
    win.role, win.answer = {}, {}
    for i, key in ipairs(ROLES) do
        win.role[key] = ns.Kit.Button(win, ROLE_TEXT[key], 128, function()
            role = key
            -- schon angemeldet: die neue Rolle gilt gleich
            local db = A.DB()
            local s = db and db.signups[shownId] and db.signups[shownId][ns.Me()]
            if s and s.s ~= "no" then SignUp(s.s) else Paint() end
        end)
        win.role[key]:SetPoint("BOTTOMLEFT", 18 + (i - 1) * 136, 72)
    end
    local LABEL = { yes = L["Zusagen"], maybe = L["Vielleicht"], no = L["Absagen"] }
    for i, key in ipairs(ANSWERS) do
        win.answer[key] = ns.Kit.Button(win, LABEL[key], 128, function() SignUp(key) end)
        win.answer[key]:SetPoint("BOTTOMLEFT", 18 + (i - 1) * 136, 44)
    end
    win.edit = ns.Kit.Button(win, L["Bearbeiten"], 128, function() U.EditEvent(shownId) end)
    win.edit:SetPoint("BOTTOMLEFT", 18, 14)
    win.delete = ns.Kit.Button(win, L["Löschen"], 128, function()
        local e = A.DB() and A.DB().events[shownId]
        if e then Show("DELEVENT", e.title, shownId) end
    end)
    win.delete:SetPoint("BOTTOMLEFT", 154, 14)
end

function U.ShowEvent(id)
    local db = A.Enabled() and A.DB()
    if not db or not db.events[id] then return end
    if not win then BuildEvent() end
    local s = db.signups[id] and db.signups[id][ns.Me()]
    shownId, role = id, s and s.r or ROLE_TEXT[GuildPrideDB.role or ""] and GuildPrideDB.role or "DAMAGER"
    Error(nil)
    win:Show()
    Paint()
end
E.OnChange = Paint

---------------------------------------------------------------------
-- Fenster: Event anlegen oder ändern
---------------------------------------------------------------------
local form, editing

local function Save()
    local t, bad = ns.EventsX.ParseDate(strtrim(form.day:GetText()), strtrim(form.clock:GetText()))
    if bad == "date" then form.err:SetText(L["Datum bitte als TT.MM.JJJJ eingeben (z. B. 24.12.2026)."]); return end
    if bad == "time" then form.err:SetText(L["Uhrzeit bitte als HH:MM eingeben (z. B. 20:00)."]); return end
    local title, desc = strtrim(form.name:GetText()), strtrim(form.desc:GetText())
    local ok, why
    if editing then ok, why = E.Edit(editing, t, title, desc) else ok, why = E.Create(t, title, desc) end
    if not ok then form.err:SetText(why or ""); return end
    form:Hide()
    Say(true)
end

local function BuildForm()
    form = ns.Kit.Window({ name = "GuildPrideAllianceEventEdit", width = 360, height = 270 })
    local order = {}
    local function Field(label, x, y, width, letters)
        local fs = form:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
        fs:SetPoint("TOPLEFT", x, y); fs:SetText(label)
        local eb = CreateFrame("EditBox", nil, form, "InputBoxTemplate")
        eb:SetSize(width, 22); eb:SetPoint("TOPLEFT", x + 4, y - 14)
        eb:SetAutoFocus(false); eb:SetMaxLetters(letters)
        ns.SkinEditBox(eb)
        order[#order + 1] = eb
        local i = #order
        eb:SetScript("OnTabPressed", function() order[i % #order + 1]:SetFocus() end)
        eb:SetScript("OnEnterPressed", Save)
        eb:SetScript("OnEscapePressed", function() form:Hide() end)
        return eb
    end
    form.name = Field(L["Titel"], 24, -60, 300, 40)
    form.day = Field(L["Datum (TT.MM.JJJJ)"], 24, -104, 130, 10)
    form.clock = Field(L["Uhrzeit (HH:MM)"], 190, -104, 80, 8)
    form.desc = Field(L["Beschreibung (optional)"], 24, -148, 300, 120)
    form.err = form:CreateFontString(nil, "OVERLAY", "GPFont_Red")
    form.err:SetPoint("BOTTOMLEFT", 20, 48); form.err:SetPoint("BOTTOMRIGHT", -20, 48)
    form.ok = ns.Kit.Button(form, L["Speichern"], 130, Save)
    form.ok:SetPoint("BOTTOMRIGHT", form, "BOTTOM", -6, 16)
    local cancel = ns.Kit.Button(form, CANCEL, 130, function() form:Hide() end)
    cancel:SetPoint("BOTTOMLEFT", form, "BOTTOM", 6, 16)
end

-- id nil: neues Event
function U.EditEvent(id)
    local db = A.Enabled() and A.DB()
    if not db or not R.IsManager() then return end
    local e = id and db.events[id]
    if id and (not e or e.deleted) then return end
    if not form then BuildForm() end
    editing = id
    local t = e and e.t or time() + (tonumber(date("%H")) >= 20 and 86400 or 0)
    form.title:SetText(e and L["Event bearbeiten"] or L["Neues Allianz-Event"])
    form.name:SetText(e and e.title or ""); form.desc:SetText(e and e.desc or "")
    form.day:SetText(date("%d.%m.%Y", t)); form.clock:SetText(e and date("%H:%M", t) or "20:00")
    form.err:SetText("")
    form:Show()
    form.name:SetFocus()
end

---------------------------------------------------------------------
-- Seite
---------------------------------------------------------------------
if not (ns.AddTab and ns.CardColumns) then return end
local KEY = "24"
local page = ns.AddTab(L["Gildenallianz"], tonumber(KEY))
U.page = page
ns.Nav.ByKey(KEY).show = A.Enabled

local scroll = ns.NewScroll(page)
scroll:SetPoint("TOPLEFT", 0, 0)
scroll:SetPoint("BOTTOMRIGHT", -22, 0)
local child = CreateFrame("Frame", nil, scroll)
child:SetSize(WIDTH, 10)
scroll:SetScrollChild(child)

local grid = ns.CardColumns(child, { { x = 0, w = LEFT }, { x = LEFT + GAP, w = WIDTH - LEFT - GAP } }, 0)
local cards = {
    start = grid:Card(1, L["Gildenallianz"], { L["Allianz gründen"], function() Show("CREATE") end }),
    events = grid:Card(1, L["Allianz-Events"], { L["Neues Event"], function() U.EditEvent() end }),
    chat = grid:Card(1, L["Allianz-Chat"], { "", function() C.ToggleMute(); Say(true) end }),
    invites = grid:Card(2, L["Offene Einladungen"]),
    guilds = grid:Card(2, L["Gilden"], { L["Einladen"], function() Show("ASK") end }),
    shares = grid:Card(2, L["Wir teilen"]),
    relays = grid:Card(2, L["Unsere Relays"], { L["Hinzufügen"], function() Show("ADDRELAY") end }),
    leave = grid:Card(2, L["Allianz"], { L["Verlassen"], function()
        local db = A.DB()
        if db and db.alliance then ns.Popup("GUILDPRIDE_ALLIANCE_LEAVE", db.alliance.name) end
    end }),
}
U.cards = cards

local input = CreateFrame("EditBox", nil, cards.chat, "InputBoxTemplate")
input:SetSize(LEFT - 32, 22)
input:SetPoint("BOTTOMLEFT", 18, 10)
input:SetAutoFocus(false); input:SetMaxLetters(200)
ns.SkinEditBox(input)
input:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
input:SetScript("OnEnterPressed", function(self)
    local text = strtrim(self:GetText() or "")
    if text == "" then self:ClearFocus(); return end
    -- erst leeren, wenn es geklappt hat: sonst wäre der Text weg
    if Say(C.Say(text)) then self:SetText("") end
end)
U.input = input

function page:Refresh()
    local db, why = A.DB()
    local officer, joined = R.IsManager(), A.Enabled() and db and db.alliance
    for _, c in pairs(cards) do c:SetShown(false) end
    local rows, waiting = U.InviteRows()
    ns.SetTabBadge(page, waiting > 0 and ("(" .. waiting .. ")") or nil)
    cards.invites:SetShown(#rows > 0)
    if #rows > 0 then cards.invites:SetRows(rows, "") end
    if not joined then
        cards.start:Show()
        cards.start.more:SetShown(officer and db ~= nil)
        cards.start:SetBody(not db and (why == "neuer" and L["Die Allianz-Daten stammen von einer neueren GuildPride-Version."] or L["Dafür musst du in einer Gilde sein."])
            or L["Verbündet euch mit anderen Gilden: gemeinsame Events mit Anmeldung und ein gemeinsamer Chat. Jede Gilde bleibt eigenständig; Mitglieder, Ränge und DKP werden nie geteilt."]
            .. "\n\n" .. (officer and L["Gründe eine Allianz, oder lass dich vom Offizier einer anderen Gilde einladen."] or L["Deine Gilde ist in keiner Allianz."]))
        grid:Layout()
        return
    end
    for _, key in ipairs({ "events", "chat", "guilds", "shares", "relays", "leave" }) do cards[key]:Show() end
    cards.events.more:SetShown(officer)
    cards.events:SetRows(U.EventRows(), L["Keine kommenden Allianz-Events."])
    cards.chat.more.text:SetText(GuildPrideDB.allianceChatMuted and L["Im Chat einblenden"] or L["Im Chat stumm schalten"])
    local chat, shared = U.ChatText(), R.Shared("chat")
    cards.chat:SetBody(chat ~= "" and chat or ("|cff888888" .. (shared and L["Noch keine Allianz-Nachrichten."] or L["Der Allianz-Chat ist für deine Gilde aus."]) .. "|r"))
    input:SetShown(shared)
    if shared then cards.chat:SetHeight(cards.chat:GetHeight() + 34) end
    cards.guilds.more:SetShown(officer)
    cards.guilds:SetRows(U.GuildRows(), L["Noch mit keiner Gilde verbunden."])
    cards.shares:SetRows(U.ShareRows(), "")
    cards.relays.more:SetShown(officer)
    cards.relays:SetRows(U.RelayRows(), "")
    cards.leave.more:SetShown(officer)
    cards.leave:SetBody(db.alliance.name)
    grid:Layout()
end

-- Offene Antwort auch dann am Eintrag zeigen, wenn die Seite nicht offen ist
ns.Every(15, function()
    if not A.Enabled() then return end
    local _, waiting = U.InviteRows()
    ns.SetTabBadge(page, waiting > 0 and ("(" .. waiting .. ")") or nil)
end)

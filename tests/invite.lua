-- Tests: Gildeneinladung auf WoW Forever per sicherem Klick (Guild/GuildPrideInvite.lua)
return function(test, eq, W, ns)
    -- Modul als Forever-Client laden; CreateFrame merkt sich benannte Frames und Attribute
    local named = {}
    local origCreate = CreateFrame
    CreateFrame = function(_, name)
        local f = origCreate()
        f.attr = {}
        function f:SetAttribute(k, v) self.attr[k] = v end
        if name then named[name] = f end
        return f
    end
    local wasForever = ns.IS_FOREVER
    ns.IS_FOREVER = true
    W.Load("GuildPrideInvite.lua")

    local printed = {}
    local origPrint = ns.Print
    ns.Print = function(text) printed[#printed + 1] = text end

    UIParent = { GetEffectiveScale = function() return 1 end }
    local guildClub = 7
    C_Club = { GetGuildClubId = function() return guildClub end }

    -- Blizzards Einladedialog: Blizzards Knopf zeigt ihn, der Spieler tippt den Namen
    local popupShown = false
    local function BlizzardFrame(selected)
        local invite = { IsEnabled = function() return true end }
        invite.Click = function() popupShown = true end
        return { InviteButton = invite, IsShown = function() return false end,
                 GetSelectedClubId = function() return selected end }
    end

    -- unser Einladen-Knopf
    local function OurButton()
        local b = origCreate()
        b.IsVisible = function() return true end
        b.IsEnabled = function() return true end
        b.IsMouseOver = function() return false end
        b.GetLeft = function() return 100 end
        b.GetBottom = function() return 50 end
        b.GetWidth = function() return 120 end
        b.GetHeight = function() return 24 end
        b.GetEffectiveScale = function() return 1 end
        return b
    end

    -- Ein Klick wie im Spiel: PreClick, Blizzards Knopf (sicherer Klick), PostClick
    local function Click(overlay)
        if overlay.scripts.PreClick then overlay.scripts.PreClick(overlay) end
        overlay.attr.clickbutton.Click()
        overlay.scripts.PostClick(overlay)
    end

    test("Einladen: ein Klick öffnet Blizzards Einladedialog", function()
        CommunitiesFrame = BlizzardFrame(guildClub)
        popupShown = false
        local done = false
        local b = OurButton()
        ns.AttachGuildInvite(b, nil, function() done = true end)
        b.scripts.OnEnter(b)
        local o = named.GuildPrideInviteOverlay
        eq(o.attr.type, "click")
        eq(o.attr.clickbutton, CommunitiesFrame.InviteButton, "klickt Blizzards Knopf")
        eq(o.attr.useOnKeyDown, false)
        Click(o)
        eq(popupShown, true)
        eq(done, true)
    end)

    test("Einladen: Blizzards Dialog steht rechts neben GuildPride", function()
        CommunitiesFrame = BlizzardFrame(guildClub)
        local popup = { shown = false, IsShown = function(self) return self.shown end, GetWidth = function() return 320 end,
            ClearAllPoints = function() end, SetPoint = function(self, ...) self.point = { ... } end }
        CommunitiesFrame.InviteButton.Click = function() popup.shown = true end
        local win = { IsShown = function() return true end, GetEffectiveScale = function() return 1 end,
            GetLeft = function() return 100 end, GetRight = function() return 500 end, GetTop = function() return 700 end }
        local origWin = ns.GuildFrame
        ns.GuildFrame, StaticPopup1 = win, popup
        UIParent.GetWidth = function() return 1600 end
        local b = OurButton()
        ns.AttachGuildInvite(b)
        b.scripts.OnEnter(b)
        Click(named.GuildPrideInviteOverlay)
        eq(popup.point[2], win); eq(popup.point[3], "TOPRIGHT")
        ns.GuildFrame, StaticPopup1 = origWin, nil
    end)

    test("Einladen: Gilde ohne Namensfeld, Community mit", function()
        local function Widget(point)
            -- einfache Tabelle: Test-Frames liefern für unbekannte Felder kein nil
            local w = { point = point, scripts = {} }
            function w:Show() self.shown = true end
            function w:Hide() self.shown = false end
            function w:SetShown(v) self.shown = v and true or false end
            function w:IsShown() return self.shown and true or false end
            function w:HookScript(k, fn) self.scripts[k] = fn end
            w.GetPoint = function(self) return unpack(self.point) end
            w.ClearAllPoints = function(self) self.point = nil end
            w.SetPoint = function(self, ...) self.point = { ... } end
            return w
        end
        local box = Widget({ "BOTTOMLEFT", 8, 6 })
        local btn = Widget({ "LEFT", box, "RIGHT", 8, 0 })
        box:Show(); btn:Show()
        ns.ArrangeInvite(box, btn, true)
        eq(box:IsShown(), false, "Gilde: kein Namensfeld")
        eq(btn.point[1], "BOTTOMLEFT"); eq(btn.point[2], 8)
        box.scripts.OnShow(box)   -- anderer Code zeigt das Feld wieder: bleibt weg
        eq(box:IsShown(), false)
        ns.ArrangeInvite(box, btn, false)
        eq(box:IsShown(), true, "Community: Namensfeld")
        eq(btn.point[1], "LEFT"); eq(btn.point[2], box)
    end)

    test("Blizzards Gildenfenster: parken statt schließen, zurückholen stellt es wieder her", function()
        local f = { alpha = 1, clamped = true, points = { { "TOPLEFT", "UIParent", "TOPLEFT", 16, -116 } }, hides = 0 }
        function f:GetAlpha() return self.alpha end
        function f:SetAlpha(a) self.alpha = a end
        function f:IsClampedToScreen() return self.clamped end
        function f:SetClampedToScreen(c) self.clamped = c end
        function f:GetNumPoints() return #self.points end
        function f:GetPoint(i) return unpack(self.points[i]) end
        function f:ClearAllPoints() self.points = {} end
        function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function f:Hide() self.hides = self.hides + 1 end
        f.scripts = {}
        function f:HookScript(k, fn) self.scripts[k] = fn end
        CommunitiesFrame = f
        ns.ParkBlizzardGuild()
        eq(ns.BlizzardGuildParked(), true)
        eq(f.alpha, 0, "unsichtbar")
        eq(f.points[1][4], -4000, "aus dem Bild")
        eq(f.hides, 0, "nie per Addon geschlossen")
        ns.ParkBlizzardGuild()   -- zweimal parken merkt sich nicht die Parkposition
        ns.UnparkBlizzardGuild()
        eq(ns.BlizzardGuildParked(), false)
        eq(f.alpha, 1)
        eq(f.clamped, true)
        eq(f.points[1][1], "TOPLEFT"); eq(f.points[1][4], 16); eq(f.points[1][5], -116)

        -- Einstellung „Blizzards Gildenfenster behalten“: geparktes Fenster kommt sofort zurück
        local oldDB = GuildPrideDB
        GuildPrideDB = { replaceGuildFrame = true }
        ns.ParkBlizzardGuild()
        ns.GuildWindowChoiceChanged()
        eq(ns.BlizzardGuildParked(), true, "GuildPride-Fenster an: bleibt geparkt")
        GuildPrideDB.replaceGuildFrame = false
        ns.GuildWindowChoiceChanged()
        eq(ns.BlizzardGuildParked(), false, "Blizzard-Fenster gewählt: wieder sichtbar")
        eq(f.alpha, 1)

        -- Erstes J nach dem Einloggen: Blizzard zeigt sein Fenster erst nach unserem Haken
        GuildPrideDB.replaceGuildFrame = true
        f.scripts.OnShow(f)
        eq(ns.BlizzardGuildParked(), true, "erscheint von selbst: sofort geparkt")
        eq(f.alpha, 0)
        -- „Blizzard-Gildenfenster öffnen“: bleibt sichtbar, bis es zugeht
        ns.UnparkBlizzardGuild()
        f.scripts.OnShow(f)
        eq(ns.BlizzardGuildParked(), false, "selbst gewählt: sichtbar")
        f.scripts.OnHide(f)
        f.scripts.OnShow(f)
        eq(ns.BlizzardGuildParked(), true, "nach dem Schließen wieder geparkt")
        ns.UnparkBlizzardGuild()
        -- Blizzard-Fenster als Einstellung: nie parken
        GuildPrideDB.replaceGuildFrame = false
        f.scripts.OnHide(f)
        f.scripts.OnShow(f)
        eq(ns.BlizzardGuildParked(), false)
        GuildPrideDB = oldDB
    end)

    test("Geparktes Fenster ist winzig: auch auf dem Bildschirm nicht anklickbar", function()
        local f = { alpha = 1, scale = 0.9, shown = true, points = { { "TOPLEFT", "UIParent", "TOPLEFT", 16, -116 } }, scripts = {} }
        function f:GetAlpha() return self.alpha end
        function f:SetAlpha(a) self.alpha = a end
        function f:GetScale() return self.scale end
        function f:SetScale(v) self.scale = v end
        function f:IsShown() return self.shown end
        function f:GetNumPoints() return #self.points end
        function f:GetPoint(i) return unpack(self.points[i]) end
        function f:ClearAllPoints() self.points = {} end
        function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function f:HookScript(k, fn) self.scripts[k] = fn end
        local origHook, origTimer = hooksecurefunc, C_Timer
        hooksecurefunc = function(obj, name, fn)
            local old = obj[name]
            obj[name] = function(...) old(...); fn(...) end
        end
        C_Timer = { After = function(_, fn) fn() end }
        W.Load("GuildPrideInvite.lua")   -- frisch: Haken hängen am neuen Fenster
        CommunitiesFrame = f
        ns.ParkBlizzardGuild()
        eq(f.scale, 0.001, "winzig")
        f:SetScale(0.8)   -- Blizzards Fenster-Verwaltung passt die Größe an
        eq(f.scale, 0.001, "bleibt winzig")
        f:SetAlpha(1)
        eq(f.alpha, 0, "bleibt unsichtbar")
        ns.UnparkBlizzardGuild()
        eq(f.scale, 0.8, "Blizzards Größe kommt zurück")
        eq(f.alpha, 1)

        -- unser Schließen-X: ein sicherer Klick schließt Blizzards verstecktes Fenster mit
        f.CloseButton = { Click = function() f.shown = false end }
        ns.ParkBlizzardGuild()
        local closed = false
        local x = OurButton()
        ns.AttachGuildClose(x, function() closed = true end)
        x.scripts.OnEnter(x)
        local o = named.GuildPrideInviteOverlay
        eq(o.attr.clickbutton, f.CloseButton, "klickt Blizzards X")
        Click(o)
        eq(f.shown, false)
        eq(closed, true, "unser Fenster geht mit zu")
        o.attr.clickbutton = nil
        x.scripts.OnEnter(x)
        eq(o.attr.clickbutton, nil, "Blizzard-Fenster zu: normales X")
        ns.UnparkBlizzardGuild()
        hooksecurefunc, C_Timer, CommunitiesFrame = origHook, origTimer, nil
    end)

    test("Notiz und Rang: Blizzards Fenster zu -> sicherer Klick auf den Gildenknopf, dann sichtbar", function()
        local shown, opened, done = false, 0, 0
        CommunitiesFrame = { IsShown = function() return shown end }
        GuildMicroButton = { Click = function() shown = true end }
        local origOpen = ns.OpenBlizzardGuild
        ns.OpenBlizzardGuild = function() opened = opened + 1; return shown end
        local b = OurButton()
        ns.AttachBlizzardGuild(b, function() done = done + 1 end)
        local o = named.GuildPrideInviteOverlay
        o.attr.clickbutton = nil
        b.scripts.OnEnter(b)
        eq(o.attr.clickbutton, GuildMicroButton, "Blizzard öffnet selbst")
        Click(o)
        eq(opened, 1, "unser Fenster weicht, Blizzards kommt hervor")
        eq(done, 1)
        -- schon offen (geparkt): kein sicherer Klick nötig, er würde es wieder schließen
        o.attr.clickbutton = nil
        b.scripts.OnEnter(b)
        eq(o.attr.clickbutton, nil)
        ns.OpenBlizzardGuild, GuildMicroButton = origOpen, nil
    end)

    test("Rang und Notiz: nur Blizzards Mitglieds-Fenster, sicher über seine Listenzeile", function()
        local function Part()
            local p = { alpha = false, scale = 1, points = {} }
            function p:SetIgnoreParentAlpha(v) self.alpha = v end
            function p:SetIgnoreParentScale(v) self.ignoreScale = v end
            function p:GetScale() return self.scale end
            function p:SetScale(v) self.scale = v end
            function p:GetFrameStrata() return "HIGH" end
            function p:SetFrameStrata(v) self.strata = v end
            function p:GetNumPoints() return #self.points end
            function p:GetPoint(i) return unpack(self.points[i]) end
            function p:ClearAllPoints() self.points = {} end
            function p:SetPoint(...) self.points[#self.points + 1] = { ... } end
            function p:HookScript() end
            return p
        end
        local opened
        local row = { memberInfo = { name = "Anna" }, IsShown = function() return true end }
        row.Click = function() opened = row.memberInfo.name end
        local detail, list = Part(), Part()
        -- Blizzard hat die Höhe im geparkten (winzigen) Fenster gemessen: viel zu hoch
        detail.height = 9300
        function detail:SetHeight(h) self.height = h end
        detail.Name = { GetHeight = function() return 9125 end }
        detail.RankLabel = { GetHeight = function() return 0 end }
        detail.OfficerNoteBackground = { IsShown = function() return false end }
        list.IsShown = function() return true end
        list.ScrollBox = { ForEachFrame = function(_, fn) fn(row) end }
        CommunitiesFrame = { IsShown = function() return true end, GetSelectedClubId = function() return guildClub end,
            GuildMemberDetailFrame = detail, MemberList = list,
            GetAlpha = function() return 1 end, SetAlpha = function() end, GetNumPoints = function() return 0 end,
            ClearAllPoints = function() end, SetPoint = function() end, HookScript = function() end }
        W.Load("GuildPrideInvite.lua")
        ns.ParkBlizzardGuild()
        local origFull = ns.FullName
        ns.FullName = function(n) return n end
        local done = 0
        -- unser Fenster steht am rechten Rand: es muss Platz machen
        local win = { point = nil, GetEffectiveScale = function() return 1 end, GetLeft = function() return 400 end,
            GetRight = function() return 1000 end, GetTop = function() return 700 end,
            ClearAllPoints = function() end, SetPoint = function(self, ...) self.point = { ... } end }
        local origWin, origWidth = ns.GuildFrame, UIParent
        ns.GuildFrame = win
        UIParent = { GetEffectiveScale = function() return 1 end, GetWidth = function() return 1100 end }
        detail.GetWidth = function() return 212 end
        list.GetWidth = function() return 200 end
        local b = OurButton()
        ns.AttachBlizzardMember(b, function() return "Anna" end, function() done = done + 1 end)
        b.scripts.OnEnter(b)
        local o = named.GuildPrideInviteOverlay
        eq(o.attr.clickbutton, row, "Blizzards eigene Zeile")
        Click(o)
        eq(opened, "Anna"); eq(done, 1)
        eq(detail.alpha, true, "nur das Mitglieds-Fenster sichtbar")
        eq(list.alpha, false, "Liste bleibt versteckt")
        eq(ns.BlizzardGuildParked(), true, "Gildenfenster bleibt versteckt")
        eq(detail.points[1][2], win, "an unserem Fenster")
        eq(detail.points[1][3], "TOPRIGHT", "rechts daneben")
        eq(win.point[4], 280, "unser Fenster rückt nach links")
        eq(detail.height, 175 + 40, "Mitglieds-Fenster wieder normal hoch, nicht bis zum Bildschirmrand")
        eq(list.height, nil, "die Liste behält ihre Höhe")
        ns.ReleaseBlizzardParts()
        eq(detail.alpha, false); eq(detail.scale, 1)
        -- Mitglied gerade nicht in Blizzards Liste: nur die Liste dazu, dort scrollen
        row.memberInfo = { name = "Berta" }
        o.attr.clickbutton = nil
        b.scripts.OnEnter(b)
        eq(o.attr.clickbutton, nil)
        b.scripts.OnClick(b)
        eq(list.alpha, true); eq(detail.alpha, true)
        eq(ns.BlizzardGuildParked(), true)
        eq(list.points[1][2], win); eq(detail.points[1][2], list, "Mitglieds-Fenster rechts neben der Liste")
        ns.ReleaseBlizzardParts(); ns.UnparkBlizzardGuild()
        ns.FullName, ns.GuildFrame, UIParent = origFull, origWin, origWidth
    end)

    test("Eigene öffentliche Notiz: immer erlaubt, fremde nur mit Rangrecht (wie Blizzard)", function()
        local origCan, origInfo = CanEditPublicNote, C_GuildInfo
        C_GuildInfo = {}   -- Testgerüst: nil gäbe einen Ersatzwert
        CanEditPublicNote = function() return false end
        eq(ns.CanEditMemberNote(true), true, "eigene Notiz ohne Rangrecht")
        eq(ns.CanEditMemberNote(false), false, "fremde Notiz ohne Rangrecht")
        CanEditPublicNote = function() return true end
        eq(ns.CanEditMemberNote(false), true, "fremde Notiz mit Rangrecht")
        C_GuildInfo = { CanEditPublicNote = function() return false end }
        CanEditPublicNote = nil
        eq(ns.CanEditMemberNote(false), false)
        eq(ns.CanEditMemberNote(true), true)
        CanEditPublicNote, C_GuildInfo = origCan, origInfo
    end)

    test("Mitglieds-Fenster: Höhe wie bei Blizzard, Namens- und Rangzeile gedeckelt", function()
        eq(ns.MemberDetailHeight(false, 14, 0), 189)
        eq(ns.MemberDetailHeight(true, 14, 20), 262, "mit Offiziersnotiz")
        eq(ns.MemberDetailHeight(false, 9125, 900), 175 + 40 + 20, "riesig gemessen: gedeckelt")
        eq(ns.MemberDetailHeight(false, nil, nil), 175)
    end)

    test("Einladen: Community gewählt -> kein sicherer Knopf", function()
        CommunitiesFrame = BlizzardFrame(guildClub)
        local o = named.GuildPrideInviteOverlay
        o.attr.clickbutton = nil
        local b = OurButton()
        ns.AttachGuildInvite(b, function() return false end)
        b.scripts.OnEnter(b)
        eq(o.attr.clickbutton, nil)
    end)

    test("Einladen: Blizzard-Fenster zeigt nicht die Gilde -> erst vorbereiten, dann Dialog", function()
        CommunitiesFrame = BlizzardFrame(99)   -- eine Community ausgewählt
        local primedDuringClick
        GuildMicroButton = { Click = function()
            primedDuringClick = ns.InvitePriming()
            CommunitiesFrame = BlizzardFrame(guildClub)   -- Blizzard öffnet sein Fenster mit der Gilde
        end }
        popupShown = false
        for i = #printed, 1, -1 do printed[i] = nil end
        local b = OurButton()
        ns.AttachGuildInvite(b)
        b.scripts.OnEnter(b)
        local o = named.GuildPrideInviteOverlay
        eq(o.attr.clickbutton, GuildMicroButton, "erster Klick: Gildenknopf")
        Click(o)
        eq(primedDuringClick, true, "Hook öffnet unser Fenster nicht um")
        eq(ns.InvitePriming(), false)
        eq(printed[#printed], "Gildeneinladung ist bereit: bitte noch einmal klicken.")
        eq(popupShown, false)
        b.scripts.OnEnter(b)
        eq(o.attr.clickbutton, CommunitiesFrame.InviteButton, "zweiter Klick: Blizzards Dialog")
        Click(o)
        eq(popupShown, true)
        GuildMicroButton = nil
    end)

    test("Einladen: im Kampf kein sicherer Knopf, nur Hinweis", function()
        CommunitiesFrame = BlizzardFrame(guildClub)
        local o = named.GuildPrideInviteOverlay
        o.attr.clickbutton = nil
        local origCombat = InCombatLockdown
        InCombatLockdown = function() return true end
        local b = OurButton()
        ns.AttachGuildInvite(b)
        b.scripts.OnEnter(b)
        eq(o.attr.clickbutton, nil)
        ns.ShowInviteHint("Anna")
        eq(printed[#printed], "|cffff4040Gildeneinladung geht nicht im Kampf.|r")
        InCombatLockdown = origCombat
    end)

    -- aufräumen
    CommunitiesFrame, C_Club, UIParent = nil, nil, nil
    ns.Print, ns.IS_FOREVER, CreateFrame = origPrint, wasForever, origCreate
end

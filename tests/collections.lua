-- Tests: Sammelziele (Comfort/GuildPrideCollections.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Rep then W.Load("GuildPrideReputation.lua") end
    W.Load("GuildPrideCollections.lua")
    local Col, P = ns.Collections, ns.Planner

    local function coltest(name, fn)
        test(name, function()
            local old = { GuildPrideDB.collectionData, GuildPrideDB.collections, C_MountJournal, C_PetJournal, GetNumCompanions,
                C_Item, ns.Print, ns.Rep.Read }
            GuildPrideDB.collectionData, GuildPrideDB.collections = nil, true
            ns.StoreRecheck("collectionData")
            local mounts = { [1] = { "Schneller Wolf", true }, [2] = { "Grauer Widder", false }, [3] = { "Raptor", true } }
            C_MountJournal = {
                GetMountIDs = function() return { 1, 2, 3 } end,
                GetMountInfoByID = function(id)
                    local m = mounts[id]
                    if not m then return nil end
                    return m[1], 100 + id, 1, false, true, 0, false, false, nil, false, m[2], id
                end }
            local pets = { total = 10, owned = 4 }
            C_PetJournal = { GetNumPets = function() return pets.total, pets.owned end }
            GetNumCompanions = nil
            local bag = {}
            C_Item = W.Item({ GetItemCount = function(id) return bag[id] or 0 end })
            local factions = { { id = 59, name = "Thoriumbruderschaft", reaction = 5, cur = 3500, lo = 3000, hi = 9000 } }
            ns.Rep.Read = function() return factions, false end
            local said = {}
            ns.Print = function(m) said[#said + 1] = m end
            local ok, err = pcall(fn, { mounts = mounts, pets = pets, bag = bag, factions = factions, said = said })
            GuildPrideDB.collectionData, GuildPrideDB.collections, C_MountJournal, C_PetJournal, GetNumCompanions,
                C_Item, ns.Print, ns.Rep.Read = unpack(old, 1, 8)
            ns.StoreRecheck("collectionData")
            if Col.Window() then Col.Window():Hide() end
            Col.State.open = false
            if not ok then error(err, 0) end
        end)
    end

    coltest("Sammelziele: Eingaben aller Arten (Deutsch und Englisch), Fehler mit Hinweis", function()
        local g = Col.Parse("Reittiere: 50"); eq(g.kind, "mounts"); eq(g.target, 50)
        g = Col.Parse("pets: 30"); eq(g.kind, "pets"); eq(g.target, 30)
        g = Col.Parse("Reittier: grauer widder"); eq(g.kind, "mount"); eq(g.ref, 2); eq(g.name, "Grauer Widder")
        g = Col.Parse("Mount: 3"); eq(g.ref, 3)
        g = Col.Parse("Ruf: Thoriumbruderschaft; 8"); eq(g.kind, "rep"); eq(g.ref, 59); eq(g.target, 8)
        g = Col.Parse("Rep: 59"); eq(g.target, 8, "ohne Stufe: höchste")
        g = Col.Parse("Item: |cff|Hitem:12345::|h[X]|h|r; 10"); eq(g.kind, "item"); eq(g.ref, 12345); eq(g.target, 10)
        g = Col.Parse("Alle Klassenbücher; 7"); eq(g.kind, "manual"); eq(g.target, 7); eq(g.have, 0)
        g = Col.Parse("Ein Titel"); eq(g.target, 1)
        eq(Col.Parse(""), nil); eq(Col.Parse(nil), nil)
        local none, err = Col.Parse("Reittier: Gibtsnicht")
        eq(none, nil); eq(err:find("Text; 1", 1, true) ~= nil, true)
        eq(Col.Parse("Ruf: Unbekannt; 8"), nil)
        eq(Col.Parse("Ruf: Thoriumbruderschaft; 12"), nil)
        eq(Col.Parse("Reittiere: viele"), nil)
        eq(Col.Parse("Item: x; 3"), nil)
    end)

    coltest("Sammelziele: Fortschritt automatisch gelesen, erreichte gemeldet, Reihenfolge offen vor erreicht", function(s)
        eq(Col.MountCount(), 2); eq(Col.PetCount(), 4)
        Col.Add("Reittiere: 3"); Col.Add("Reittier: Raptor"); Col.Add("Haustiere: 4")
        Col.Add("Ruf: Thoriumbruderschaft; Wohlwollend"); Col.Add("Item: 12345; 10")
        s.bag[12345] = 6
        local list = Col.List()
        eq(#list, 5)
        local byKind = {}
        for _, e in ipairs(list) do byKind[e.goal.kind] = e end
        eq(byKind.mounts.status.have, 2); eq(byKind.mounts.status.done, false)
        eq(byKind.mount.status.done, true); eq(byKind.pets.status.done, true)
        eq(byKind.rep.status.have, 5); eq(byKind.rep.status.done, false)
        eq(byKind.item.status.have, 6)
        eq(list[1].status.done, false); eq(list[#list].status.done, true)
        -- Meldung nur einmal
        GuildPrideDB.collectionData.goals[1].doneAt = nil
        s.mounts[2][2] = true
        eq(Col.Check(), 1)
        eq(s.said[#s.said]:find("3 Reittiere", 1, true) ~= nil, true)
        eq(Col.Check(), 0)
        local lines = table.concat(Col.Lines(Col.List()), "\n")
        eq(lines:find("6/10", 1, true) ~= nil, true)
    end)

    coltest("Sammelziele: nicht lesbar ohne Journal, anderer Charakter zeigt gemerkten Stand", function()
        local g = Col.Add("Reittiere: 10")
        eq(Col.List()[1].status.have, 2)
        C_MountJournal = {}   -- Funktionen fehlen (nil liefert in den Tests ein Platzhalter-Objekt)
        local s = Col.List()[1].status
        eq(s.unreadable, false, "gemerkter Stand"); eq(s.have, 2); eq(type(s.stale), "number")
        GuildPrideDB.collectionData.goals[1].last = nil
        s = Col.List()[1].status
        eq(s.unreadable, true)
        eq(Col.ProgressText(g, s):find("nicht lesbar", 1, true) ~= nil, true)
        -- Ziel für einen Twink: nicht live gelesen
        local tw = Col.Add("Haustiere: 3", "Twink")
        eq(tw.char, "Twink")
        local st = Col.Status(tw)
        eq(st.unreadable, true, "für Twink nie mit den eigenen Haustieren gelesen")
        tw.last, tw.lastT = 5, 1000
        st = Col.Status(tw)
        eq(st.done, true); eq(st.stale, 1000)
        eq(#Col.List({ char = "Twink" }), 1)
    end)

    coltest("Sammelziele: eigene Ziele von Hand, kein Doppel, löschen, Grenze", function()
        local g = Col.Add("Klassenbücher; 5")
        eq(Col.SetManual(g.id, 3), true); eq(g.have, 3)
        eq(Col.SetManual(g.id, -1), false); eq(Col.SetManual(g.id, "x"), false)
        local m = Col.Add("Reittiere: 3")
        eq(Col.SetManual(m.id, 3), false, "automatische nicht überschreiben")
        local same, _, existed = Col.Add("Klassenbücher; 8")
        eq(existed, true); eq(same.id, g.id); eq(same.target, 8)
        eq(#Col.DB().goals, 2)
        eq(Col.Remove(g.id), true); eq(Col.Remove(g.id), false)
        for i = 1, 70 do Col.Add("Ziel " .. i .. "; 1") end
        eq(#Col.DB().goals, Col.MAX_GOALS)
        local none, err = Col.Add("Noch eins; 1")
        eq(none, nil); eq(type(err), "string")
    end)

    coltest("Sammelziele: Migration bereinigt, Nummern eindeutig, neuere Version bleibt", function()
        GuildPrideDB.collectionData = { goals = { { kind = "manual", name = "A", target = 2, id = 4 }, { kind = "manual", name = "B", target = 1, id = 4 },
            { kind = "quatsch", name = "C", target = 1 }, { kind = "mounts", name = "D", target = 0 }, "kaputt",
            { kind = "item", name = "E", target = 3, have = "viel", char = 5 } } }
        ns.StoreRecheck("collectionData")
        local db = Col.DB()
        eq(#db.goals, 3); eq(db.v, 1)
        eq(db.goals[1].id ~= db.goals[2].id, true)
        eq(db.goals[3].have, nil); eq(db.goals[3].char, nil)
        eq(db.seq, 4, "höchste vergebene Nummer")
        local g = Col.Add("Neu; 1")
        eq(g.id > 4, true)
        GuildPrideDB.collectionData = { v = 7, goals = "zukunft" }
        ns.StoreRecheck("collectionData")
        eq(Col.DB().goals, "zukunft")
    end)

    coltest("Sammelziele: Dashboard, Tagesplaner, Fenster, Schalter aus", function()
        local function widget()
            for _, r in ipairs(ns.Widgets.Rows(GetServerTime())) do if r.key == "collections" then return r end end
        end
        local function planned()
            local out = {}
            for _, e in ipairs(P.Collect({ now = GetServerTime(), me = { level = 60 } })) do
                if type(e.id) == "string" and e.id:find("^collect:") then out[#out + 1] = e end
            end
            return out
        end
        eq(widget(), nil)
        Col.Add("Reittiere: 5"); Col.Add("Reittier: Raptor"); Col.Add("Bücher; 4")
        eq(widget().text:find("1/3", 1, true) ~= nil, true)
        eq(#planned(), 2, "höchstens zwei offene")
        Col.Open(true)
        eq(Col.Window():IsShown(), true)
        Col.Window().filter:GetScript("OnClick")()
        eq(Col.State.open, true)
        GuildPrideDB.collections = false
        eq(widget(), nil); eq(#planned(), 0)
        eq(#Col.DB().goals, 3, "Schalter aus löscht nichts")
    end)
end

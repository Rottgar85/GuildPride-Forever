-- Tests: Mitgliederliste (UI/GuildPrideUI.lua): Sortierung nach Stufe und Twinks direkt unter dem Main
return function(test, eq, W, ns)
    -- Der Abschnitt von LastOnline bis ClassName hängt nur an der Gildenliste; er läuft hier mit eigenen Daten.
    local f = assert(io.open("UI/GuildPrideUI.lua", "rb"))
    local src = f:read("*a"):gsub("\r", "")
    f:close()
    local code = assert(src:match("(local function LastOnline%(i%).-)\nlocal function ClassName%(m%)"),
        "Abschnitt in UI/GuildPrideUI.lua nicht gefunden")
    local chunk = assert(loadstring(code .. "\nreturn MemberData"))

    -- rows: { Name, Stufe, online, Rangnummer }; twins: { [Twink] = Main }; flat: ohne Twink-Gruppen
    local function Members(rows, twins, flat)
        local groups = {}
        -- wie AltGroups: nur Mains haben einen Eintrag, Twinks hängen daran
        for _, r in ipairs(rows) do if not (twins and twins[r[1]]) then groups[ns.Normalize(r[1])] = {} end end
        for alt, main in pairs(twins or {}) do table.insert(groups[ns.Normalize(main)], ns.Normalize(alt)) end
        local env = setmetatable({
            ns = setmetatable({ AltGroups = function() return groups end }, { __index = ns }),
            L = ns.L, FullName = ns.Normalize, CLASS_COLORS = {}, issecretvalue = function() return false end,
            source = false,   -- keine Community: die Gilde
            GetGuildRosterLastOnline = function() return nil end,
            GetNumGuildMembers = function() return #rows end,
            GetGuildRosterInfo = function(i)
                local r = rows[i]
                return r[1], "Mitglied", r[4] or 3, r[2], nil, "Zone", "", "", r[3] and true or false, 0, "WARRIOR",
                    nil, nil, nil, nil, nil, 1000 + i
            end,
            GuildPrideDB = { groupAlts = not flat },
        }, { __index = _G })
        setfenv(chunk, env)
        return chunk()
    end

    -- Reihenfolge als Text: Twinks mit „-“ davor; jede Zeile zeigt den Charakter, der dort steht
    local function Rows(list)
        local out = {}
        for i, m in ipairs(list) do
            local who = ((m.playing or m).full):gsub("%-.*$", "")
            out[i] = (m.isAlt and "-" or "") .. who
        end
        return table.concat(out, ",")
    end

    test("Mitgliederliste: Stufe sortiert, unbekannte Stufe steht immer ganz unten", function()
        local MD = Members({ { "Anna", 12, true }, { "Bert", 60, false }, { "Carl", 35, true }, { "Dora", nil, true } }, nil, true)
        eq(Rows(MD({ offline = true, sort = "level" })), "Bert,Carl,Anna,Dora", "erster Klick: höchste Stufe zuerst")
        eq(Rows(MD({ offline = true, sort = "level", desc = true })), "Anna,Carl,Bert,Dora", "zweiter Klick: niedrigste zuerst")
    end)

    test("Mitgliederliste: Stufe der Zeile zählt, auch wenn der Twink dort steht", function()
        -- Anna ist offline, ihr Twink Annet ist online: die Zeile zeigt Annet mit Stufe 12, also hinter Bert (35)
        local MD = Members({ { "Anna", 60, false }, { "Annet", 12, true }, { "Bert", 35, true } }, { Annet = "Anna" })
        eq(Rows(MD({ offline = true, sort = "level" })), "Bert,Annet", "Zeile steht nach ihrer gezeigten Stufe")
    end)

    test("Mitgliederliste: Twinks stehen direkt unter dem Main, ohne Aufklappen", function()
        local MD = Members({ { "Carl", 60, true }, { "Cara", 12, false }, { "Cleo", 40, false }, { "Ben", 30, true } },
            { Cara = "Carl", Cleo = "Carl" })
        eq(Rows(MD({ offline = true, sort = "level" })), "Carl,-Cleo,-Cara,Ben", "Stufe: Twinks nach Stufe, höchste zuerst")
        eq(Rows(MD({ offline = true, sort = "name" })), "Ben,Carl,-Cara,-Cleo", "Name: Twinks nach Name")
        eq(Rows(MD({ offline = true, sort = "level", desc = true })), "Ben,Carl,-Cara,-Cleo", "niedrigste zuerst: Twinks ebenso")
    end)

    test("Mitgliederliste: kompakte Liste neben dem Chat zeigt nur die Mains", function()
        local MD = Members({ { "Carl", 60, true }, { "Cara", 12, false }, { "Ben", 30, true } }, { Cara = "Carl" })
        eq(Rows(MD({ offline = true, sort = "level", noExpand = true })), "Carl,Ben", "ohne Twinks")
    end)
end

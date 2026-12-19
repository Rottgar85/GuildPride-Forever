-- Tests: Rares – Sichtungen von anderen (Rares/GuildPrideRaresCore.lua)
return function(test, eq, W, ns)
    test("Rares: unbekannte Gegner von anderen nur begrenzt merken, bekannte immer", function()
        local oldRares, oldDB = ns.Rares, GuildPrideDB.rares
        ns.Rares = { WORLD_BOSSES = { [12397] = true }, RARE_SPAWNS = { [61] = { "Thuros", 1, 1, {} } } }
        W.Load("GuildPrideRaresCore.lua")
        local R = ns.Rares
        GuildPrideDB.rares = { seen = {}, killed = {}, fav = {}, spawns = {}, opts = {} }
        local db = R.DB()
        eq(R.AcceptSighting(900001), true, "neuer Gegner: noch Platz")
        for i = 1, R.MAX_UNKNOWN do db.spawns[800000 + i] = { pts = {} } end
        eq(R.AcceptSighting(900001), false, "voll")
        eq(R.AcceptSighting(800001), true, "schon gemerkt")
        eq(R.AcceptSighting(61), true, "aus der Liste")
        eq(R.AcceptSighting(12397), true, "Weltboss")
        ns.Rares, GuildPrideDB.rares = oldRares, oldDB
    end)
end

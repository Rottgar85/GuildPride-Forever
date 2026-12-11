-- GuildPride: dunkle Flächen hinter Listen und Eingabefeldern (Palette in GuildPrideTheme.lua)
local ADDON, ns = ...

-- Flächen in dunklem Stahl; kind = "field": Hintergrund eines Eingabefelds, fast schwarz
function ns.DarkBg(tex, alpha, kind)
    local c = kind == "field" and ns.Palette.field or ns.Palette.steel
    -- Stahl hebt sich weniger ab als früher das Braun: darum deckender
    tex:SetColorTexture(c[1], c[2], c[3], math.min(1, (alpha or 0.45) * 2))
    return tex
end

-- Hintergrund eines Backdrops (Mitglieds-Fenster, Detailbereiche)
function ns.DarkPanel(f, r, g, b, a)
    if f.SetBackdropColor then f:SetBackdropColor(r, g, b, a or 1) end
    return f
end

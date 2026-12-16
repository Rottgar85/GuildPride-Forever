-- GuildPride: gemeinsamer Unterbau
--   ns.Store(key, version, migrate)  versionierte Tabelle in GuildPrideDB; migrate(t) räumt auf und ergänzt,
--                                    läuft einmal je Sitzung und darf beliebig oft laufen (nichts doppelt)
--   ns.Bounded(v, lo, hi)            Zahl in Grenzen oder nil
--   ns.AskLine(frage, vorgabe, fn)   eine Zeile abfragen
--   ns.WinButton(...)                Knopf im GuildPride-Aussehen
local ADDON, ns = ...
local L = ns.L

---------------------------------------------------------------------
-- Versionierte Tabellen
---------------------------------------------------------------------
local checked = {}   -- [key] = true: in dieser Sitzung schon geprüft
function ns.Store(key, version, migrate)
    if type(GuildPrideDB) ~= "table" then return { v = version } end   -- vor dem Laden: Wegwerf-Tabelle
    local t = GuildPrideDB[key]
    if type(t) ~= "table" then
        t = { v = version }
        GuildPrideDB[key] = t
        checked[key] = nil
    end
    if not checked[key] then
        checked[key] = true
        local v = tonumber(t.v) or 0
        -- Neuere Version (Rückkehr zu einer älteren GuildPride-Version): Daten nicht anfassen
        if v <= version then
            if migrate then ns.Try(migrate, t, v) end
            t.v = version
        end
    end
    return t
end
-- Für Tests und /gp import: beim nächsten Zugriff erneut prüfen
function ns.StoreRecheck(key) if key then checked[key] = nil else wipe(checked) end end

-- Zahl in Grenzen oder nil
function ns.Bounded(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or (ns.IsSecret and ns.IsSecret(v)) then return nil end
    if lo and v < lo then return nil end
    if hi and v > hi then return nil end
    return v
end

---------------------------------------------------------------------
-- Eine Zeile abfragen: ns.AskLine(frage, vorgabe, function(text) … end)
---------------------------------------------------------------------
StaticPopupDialogs["GUILDPRIDE_ASK_LINE"] = {
    text = "%s",
    button1 = OKAY or "OK", button2 = CANCEL,
    hasEditBox = true, editBoxWidth = 320, maxLetters = 120,
    OnShow = function(self, data)
        local eb = self.editBox or self.EditBox
        eb:SetText(type(data) == "table" and data.default or ""); eb:SetFocus(); eb:HighlightText()
    end,
    OnAccept = function(self, data)
        local eb = self.editBox or self.EditBox
        if type(data) == "table" and data.fn then ns.Try(data.fn, eb:GetText() or "") end
    end,
    EditBoxOnEnterPressed = function(eb)
        local p = eb:GetParent()
        local data = p.data
        if type(data) == "table" and data.fn then ns.Try(data.fn, eb:GetText() or "") end
        p:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
function ns.AskLine(question, default, fn)
    if not ns.Popup then return end
    ns.Popup("GUILDPRIDE_ASK_LINE", question, nil, { default = default or "", fn = fn })
end

-- Knopf im GuildPride-Aussehen (für ListWindow-Fenster): parent, Text, Breite, links daneben (oder x, y)
function ns.WinButton(parent, label, w, anchor, x, y)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 100, 22); b:SetText(label)
    if anchor then b:SetPoint("LEFT", anchor, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", x or 14, y or parent.bottomY or -10) end
    if ns.SkinButton then ns.Try(ns.SkinButton, b) end
    return b
end

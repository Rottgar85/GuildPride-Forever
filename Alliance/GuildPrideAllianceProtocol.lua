-- GuildPride: Gildenallianz – Nachrichten verpacken, zerlegen und wieder zusammensetzen
-- Aufbau (höchstens 255 Byte, Trennzeichen ns.SEP):
--   Fassung · Art · Allianz · Nummer · Teil · Teile · Inhalt
-- Der Inhalt sind die Felder, wieder mit ns.SEP getrennt. Nicht über „MP“ aus Core/GuildPride.lua:
-- das gilt nur für Gildenmitglieder und gibt Fertiges an alle Empfänger weiter.
-- Diese Datei sendet nichts und merkt sich nichts außer in den Objekten, die sie ausgibt.
local ADDON, ns = ...
local A = ns.Alliance
local SEP = ns.SEP

local P = {}
A.Protocol = P

local MAX_LEN = 255
local PART_TTL = 60          -- s: so lange wartet ein halbfertiges Paket auf den Rest
local HEAD = ("^(%%d+)%s(%%u+)%s([%%w%%-]+)%s(%%w+)%s(%%d+)%s(%%d+)%s(.*)$"):format(SEP, SEP, SEP, SEP, SEP, SEP)

local function ValidNr(nr) return type(nr) == "string" and #nr <= 12 and nr:match("^%w+$") ~= nil end
local function ValidAlliance(id) return type(id) == "string" and #id <= 24 and id:match("^[%w%-]+$") ~= nil end

-- Nummer für eine eigene Nachricht (Zeit und Zähler: wiederholt sich auch nach /reload nicht)
local counter = 0
function P.NewNr()
    counter = (counter + 1) % 4096
    return ("%08x%03x"):format(GetServerTime(), counter)
end

-- Liste fertiger Nachrichten, oder nil, Grund ("art", "format", "lang")
function P.Encode(kind, alliance, nr, ...)
    if not A.Rules.KINDS[kind] then return nil, "art" end
    if not ValidAlliance(alliance) or not ValidNr(nr) then return nil, "format" end
    local fields = { ... }
    for i = 1, select("#", ...) do
        fields[i] = (tostring(fields[i] == nil and "" or fields[i]):gsub("%c", " "))
    end
    local body = table.concat(fields, SEP)
    local head = table.concat({ A.PROTO, kind, alliance, nr }, SEP) .. SEP
    local room = MAX_LEN - #head - 4   -- Teil, Teile (je eine Ziffer) und ihre Trennzeichen
    local n = math.max(1, math.ceil(#body / room))
    if n > A.LIMIT.parts then return nil, "lang" end
    local out = {}
    for i = 1, n do
        out[i] = head .. i .. SEP .. n .. SEP .. body:sub((i - 1) * room + 1, i * room)
    end
    return out
end

-- { kind, alliance, nr, i, n, body } oder nil, Grund ("format", "version", "art")
function P.Decode(msg)
    if ns.IsSecret(msg) or type(msg) ~= "string" or #msg > MAX_LEN then return nil, "format" end
    local proto, kind, alliance, nr, i, n, body = msg:match(HEAD)
    if not proto then return nil, "format" end
    if tonumber(proto) ~= A.PROTO then return nil, "version" end
    if not A.Rules.KINDS[kind] then return nil, "art" end
    i, n = tonumber(i), tonumber(n)
    if not ValidAlliance(alliance) or not ValidNr(nr) then return nil, "format" end
    if n < 1 or n > A.LIMIT.parts or i < 1 or i > n then return nil, "format" end
    return { kind = kind, alliance = alliance, nr = nr, i = i, n = n, body = body }
end

function P.Fields(body) return { strsplit(SEP, body or "") } end

---------------------------------------------------------------------
-- Zusammensetzen: asm:Add(sender, paket) → ganzer Inhalt, sobald alle Teile da sind, sonst nil
---------------------------------------------------------------------
local Asm = {}
Asm.__index = Asm
function P.NewAssembler() return setmetatable({ open = {} }, Asm) end

-- offene Pakete (eines Absenders); Abgelaufene fallen dabei weg
function Asm:Count(sender)
    local now, n = GetTime(), 0
    for k, b in pairs(self.open) do
        if now - b.t > PART_TTL then self.open[k] = nil
        elseif not sender or b.sender == sender then n = n + 1 end
    end
    return n
end

function Asm:Add(sender, p)
    if not p then return nil end
    if p.n == 1 then return p.body end
    local key = table.concat({ sender, p.kind, p.alliance, p.nr }, SEP)
    local mine = self:Count(sender)
    local b = self.open[key]
    if not b then
        if mine >= A.LIMIT.open or self:Count() >= A.LIMIT.openAll then return nil end
        b = { sender = sender, n = p.n, got = 0, parts = {}, t = GetTime() }
        self.open[key] = b
    end
    if p.n ~= b.n then return nil end
    if not b.parts[p.i] then b.parts[p.i] = p.body; b.got = b.got + 1 end
    if b.got < b.n then return nil end
    self.open[key] = nil
    return table.concat(b.parts)
end

---------------------------------------------------------------------
-- Doppelte erkennen: seen:New(sender, nr) ist beim ersten Mal true. Höchstens max Einträge,
-- die ältesten fallen heraus.
---------------------------------------------------------------------
local Seen = {}
Seen.__index = Seen
function P.NewSeen(max, ttl)
    return setmetatable({ max = max, ttl = ttl, at = {}, order = {}, first = 1, last = 0, live = 0 }, Seen)
end
function Seen:Count() return self.live end

function Seen:New(sender, nr)
    local now, key = GetTime(), sender .. SEP .. nr
    if self.at[key] and now - self.at[key] <= self.ttl then return false end
    if not self.at[key] then self.live = self.live + 1 end
    self.at[key] = now
    self.last = self.last + 1
    self.order[self.last] = { key = key, t = now }
    while self.first < self.last do
        local o = self.order[self.first]
        if self.live <= self.max and now - o.t <= self.ttl then break end
        self.order[self.first] = nil
        self.first = self.first + 1
        -- inzwischen erneut gesehen? Dann gehört der Eintrag zu einem späteren Platz
        if self.at[o.key] == o.t then self.at[o.key] = nil; self.live = self.live - 1 end
    end
    return true
end

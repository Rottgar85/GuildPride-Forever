-- GuildPride: Live-Position auf der Dungeonkarte (Schalter dungeonLivePos, Diagnose /gp dpos)
--
-- Forever verrät in Dungeons keine Koordinaten (UnitPosition liefert nil). Für ein verfolgtes Ziel
-- (Super-Track) zeichnet das Spiel aber einen Pfeil auf den Bildschirm, und der steht genau dort, wo
-- das Ziel von der Kamera aus gesehen liegt, auch durch Wände und über Kontinente hinweg.
-- GuildPride verfolgt darum kurz nacheinander Flugmeister mit bekannten Weltkoordinaten, liest die
-- Lage ihres Pfeils und rechnet daraus Ort und Blickrichtung der Kamera aus (Lochkamera,
-- Ausgleichsrechnung nach Levenberg-Marquardt). Der Spieler steht um den Kamera-Zoom vor der Kamera.
-- Das läuft nur, solange eine Dungeonkarte des Dungeons offen ist, in dem man steht; danach bekommt
-- das Spiel das vorher verfolgte Ziel zurück.
--
-- Daten (Blizzard-Spieldaten, über wago.tools gelesen):
--   Flugmeister: TaxiNodes (Classic Era 1.15.9)
--   Kartengrenzen je Ebene: UiMapAssignment (Wrath Classic 3.80); die Ebene über die Kartenbilder
--   (UiMapArtTile) den Bildern aus .github/dungeon-maps.json zugeordnet.
-- Neue Forever-Dungeons: Grenzen aus den Minikarten-Kacheln der WDT. Zul'Farrak und Obere
-- Schwarzfelsspitze haben keine Grenzen: dort kein Punkt.
local _, ns = ...
local L = ns.L

local P = {}
ns.DungeonPos = P

-- { TaxiNodes-ID, x (Norden), y (Westen), z }; beide Kontinente, das Spiel rechnet mit den Zahlen
-- auch im Dungeon. Nah am Nullpunkt liegende Flugmeister geben die genauesten Werte.
P.NODES = {
    { 2, -8840.6, 489.7, 109.6 }, { 4, -10628.9, 1036.7, 34.1 }, { 5, -9429.1, -2231.4, 68.7 },
    { 6, -4821.8, -1155.4, 502.2 }, { 7, -3792.3, -783.3, 9.1 }, { 8, -5421.9, -2930.0, 347.3 },
    { 10, 478.9, 1536.6, 131.3 }, { 11, 1568.6, 268.0, -43.1 }, { 12, -10515.5, -1261.7, 41.3 },
    { 13, -0.1, -859.9, 58.8 }, { 14, -711.5, -515.5, 26.1 }, { 16, -1240.5, -2515.1, 22.2 },
    { 17, -916.3, -3496.9, 70.4 }, { 18, -14444.3, 509.6, 26.2 }, { 20, -12414.2, 146.3, 3.3 },
    { 21, -6634.0, -2180.1, 244.1 }, { 22, -1197.2, 29.7, 176.9 }, { 23, 1677.6, -4315.7, 61.2 },
    { 25, -441.8, -2596.1, 96.1 }, { 26, 6341.4, 557.7, 16.3 }, { 27, 8643.6, 841.0, 23.3 },
    { 28, 2827.3, -289.2, 107.2 }, { 29, 966.6, 1040.3, 104.3 }, { 30, -5407.7, -2414.3, 90.3 },
    { 31, -4491.9, -775.9, -39.5 }, { 32, -3825.4, -4516.6, 10.4 }, { 33, 2681.1, 1461.7, 232.9 },
    { 37, 139.2, 1325.8, 193.5 }, { 38, -1767.6, 3263.9, 4.9 }, { 39, -7224.0, -3734.6, 8.4 },
    { 41, -4373.8, 3338.6, 12.3 }, { 42, -4419.9, 199.3, 25.1 }, { 43, 283.7, -2002.8, 194.7 },
    { 44, 3661.5, -4390.4, 113.1 }, { 45, -11112.3, -3435.7, 79.1 }, { 48, 5068.4, -337.2, 367.4 },
    { 49, 7458.5, -2487.2, 462.3 }, { 52, 6799.2, -4742.4, 701.5 }, { 55, -3147.4, -2842.2, 34.6 },
    { 56, -10457.0, -3279.3, 21.4 }, { 58, 3374.7, 997.0, 5.2 }, { 61, 2302.4, -2524.6, 104.4 },
    { 64, 2722.0, -3880.6, 100.9 }, { 65, 6205.9, -1949.6, 571.3 }, { 66, 931.3, -1430.1, 64.7 },
    { 67, 2271.1, -5340.8, 87.1 }, { 70, -7504.0, -2187.5, 165.5 }, { 71, -8364.6, -2738.4, 185.5 },
    { 72, -6811.4, 836.7, 49.8 }, { 74, -6552.6, -1168.3, 309.3 }, { 76, -635.3, -4720.5, 5.4 },
    { 77, -2380.7, -1882.7, 95.8 }, { 79, -6113.8, -1142.7, -187.6 }, { 80, -894.6, -3773.0, 11.5 },
}

-- Grenzen je Ebene { minX, minY, maxX, maxY } in Weltkoordinaten der Instanz, in der Reihenfolge
-- der Ebenen in GuildPrideDungeonData.lua. Die Karte geht von maxY (links) bis minY (rechts) und
-- von maxX (oben) bis minX (unten).
P.BOUNDS = {
    -- neue Forever-Dungeons: aus der Lage der Minikarten-Kacheln in der WDT (Chunk MAID, Forever 1.60.1),
    -- eine Kachel = 533,33 Meter, Ecke oben links = (32 - Zeile, 32 - Spalte) × 533,33
    thanes = { { -152.9, -592, 640, 597.3 } },
    lordaeron = { { 1278.2, -229.3, 1904, 709.3 } },
    excav = { { -4309.3, -2464, -3562.7, -1344 } },
    dalaran = { { -120.9, -181.3, 597.3, 896 } },
    rfc = { { -452.9, -286, 39.6, 452.9 } },
    wc = { { -410.1, -375.9, 214.2, 560.5 } },
    dm = { { -337.5, -796.6, 35.3, -237.4 }, { -267.5, -1016.6, 65.3, -517.4 } },
    sfk = { { -319.9, 2003.8, -84.9, 2356.2 }, { -303.2, 2147.6, -161.6, 2360 }, { -193.2, 2103.8, -91.6, 2256.2 },
        { -193.2, 2103.8, -91.6, 2256.2 }, { -193.2, 2103.8, -91.6, 2256.2 }, { -182.5, 2080.8, -50.3, 2279.2 },
        { -278.2, 2023.8, -96.6, 2296.2 } },
    bfd = { { -677.1, -381.3, -87.7, 502.9 }, { -927.1, -581.3, -337.7, 302.9 }, { -877.1, -281.3, -687.7, 2.9 } },
    rfk = { { 1858.7, 1322.5, 2349.6, 2058.9 } },
    stocks = { { -31.5, -188.3, 220.6, 189.8 } },
    gnomer = { { -694, -277.8, -180.9, 491.9 }, { -714, -77.8, -200.9, 691.9 }, { -967.3, -127.8, -387.5, 741.9 },
        { -937.3, 73, -357.5, 942.7 } },
    sm_gy = { { 1616.9, 948, 2030.2, 1568 } },
    sm_lib = { { 93.9, -482.5, 307.4, -162.3 } },
    sm_arm = { { 1600.6, -562.4, 2009.1, 50.3 } },
    sm_cath = { { 812.4, 1040.7, 1281.3, 1744 } },
    rfd = { { 2209.9, 570.9, 2682.6, 1279.9 } },
    ulda = { { -391.5, -248.5, 204.3, 645.1 }, { -57.8, 52.6, 270.6, 545.1 } },
    mara = { { 550, -827.5, 1200, 147.5 }, { -208.3, -1158.7, 883.3, 478.8 } },
    st = { { -718.5, -252.3, -255.2, 442.8 } },
    brd = { { 248.6, -884.7, 1186.7, 522.3 }, { 495.3, -934.7, 1500, 572.3 } },
    dme = { { -281.7, -900, 251.7, -100 }, { -200, -862.5, 450, 112.5 } },
    dmw = { { -150, 125, 200, 650 }, { -150, 231.3, 175, 718.8 }, { -250, 325, 250, 1075 } },
    dmn = { { 200, -387.5, 1050, 887.5 } },
    scholo = { { 104.3, -68.6, 317.7, 251.4 }, { 44.3, -128.6, 337.7, 311.4 }, { 34.3, -113.6, 307.7, 296.4 },
        { -66.3, -174.1, 287.7, 356.9 } },
    lbrs = { { -286.8, -876.2, 304.4, 10.6 }, { -286.8, -876.2, 304.4, 10.6 }, { -286.8, -876.2, 304.4, 10.6 },
        { -286.8, -876.2, 304.4, 10.6 }, { -286.8, -876.2, 304.4, 10.6 }, { -286.8, -876.2, 304.4, 10.6 } },
    strat = { { 3499, -3967.7, 4169.5, -2962 } },
    strat_live = { { 3339, -3617.7, 3809.5, -2912 } },
}

---------------------------------------------------------------------
-- Rechnen (ohne Spiel, getestet in tests/dungeonpos.lua)
---------------------------------------------------------------------
-- Kamera c = { x, y, z, Gier (0 = Norden, links herum), Neigung (+ = nach oben), Brennweite in UI-Einheiten }
local function Axes(c)
    local cy, sy, cp, sp = math.cos(c[4]), math.sin(c[4]), math.cos(c[5]), math.sin(c[5])
    -- vorwärts, rechts, oben
    return cy * cp, sy * cp, sp, sy, -cy, -cy * sp, -sy * sp, cp
end

-- Bildschirmpunkt (UI-Einheiten, Ursprung unten links) eines Weltpunkts; nil hinter der Kamera
function P.Project(c, x, y, z, w, h)
    local fx, fy, fz, rx, ry, ux, uy, uz = Axes(c)
    local dx, dy, dz = x - c[1], y - c[2], z - c[3]
    local depth = dx * fx + dy * fy + dz * fz
    if depth < 1 then return nil end
    return w / 2 + c[6] * (dx * rx + dy * ry) / depth, h / 2 + c[6] * (dx * ux + dy * uy + dz * uz) / depth, depth
end

-- Brennweite aus dem Sichtfeld: Forever zeigt senkrecht 0,6 × cameraFov (bei 90: 54°)
function P.Focal(h, fov)
    return (h / 2) / math.tan(math.rad((fov or 90) * 0.3))
end

-- Wie weit liegt ein Ziel vor der Kamera? cos des Winkels zur Blickrichtung (1 = genau vorn, < 0 = hinten)
function P.Ahead(c, x, y, z)
    local fx, fy, fz = Axes(c)
    local dx, dy, dz = x - c[1], y - c[2], z - c[3]
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len < 1e-9 then return 0 end
    return (dx * fx + dy * fy + dz * fz) / len
end

-- Seitlicher Winkel eines Ziels in der Kamera (0 = genau vorn, + = rechts, ± pi = hinten)
function P.SideAngle(c, x, y, z)
    local fx, fy, fz, rx, ry = Axes(c)
    local dx, dy, dz = x - c[1], y - c[2], z - c[3]
    return math.atan2(dx * rx + dy * ry, dx * fx + dy * fy + dz * fz)
end

-- Randpfeile am linken oder rechten Rand: Forever setzt sie nicht auf die Linie Bildmitte → Ziel,
-- sondern wie einen Kompass: je weiter das Ziel seitlich liegt, desto tiefer rutscht der Pfeil am Rand
-- (gemessen 2026-12-08: 45° oben, 75° Mitte). Modell: Höhe über der Mitte = K · (T − |Winkel|);
-- K und T lernt LearnEdges an guten Lösungen. Gibt nil für Pfeile oben/unten oder ohne Modell.
local EDGEW = 0.05  -- Randpfeile streuen mehr als Pfeile im Bild (gemessen ±28): schwächer gewichten
function P.EdgeSide(ex, w)
    if ex < 30 then return -1 elseif ex > w - 30 then return 1 end
end

function P.EdgeMiss(c, x, y, z, ex, ey, w, h, model)
    local side = P.EdgeSide(ex, w)
    if not side then return nil end
    local a = P.SideAngle(c, x, y, z)
    if (a < 0 and side > 0) or (a > 0 and side < 0) then return 60 end
    if not model then return nil end
    return ((ey - h / 2) - model[1] * (model[2] - math.abs(a))) * EDGEW
end

-- Gerade durch die Messungen { a = |Winkel|, y = Höhe über der Mitte }: Modell { K, T, kleinster, größter Winkel }
-- und die mittlere Abweichung
function P.FitSide(samples)
    local n = #samples
    if n < 2 then return nil end
    local sa, sy, saa, say = 0, 0, 0, 0
    local lo, hi = math.huge, -math.huge
    for _, v in ipairs(samples) do
        sa, sy, saa, say = sa + v.a, sy + v.y, saa + v.a * v.a, say + v.a * v.y
        lo, hi = math.min(lo, v.a), math.max(hi, v.a)
    end
    local den = n * saa - sa * sa
    if math.abs(den) < 1e-12 then return nil end
    local B = (n * say - sa * sy) / den
    local A = (sy - B * sa) / n
    if B >= 0 then return nil end
    local sq = 0
    for _, v in ipairs(samples) do sq = sq + (v.y - A - B * v.a) ^ 2 end
    return { -B, A / -B, lo, hi }, math.sqrt(sq / n)
end

-- list = { { x, y, z, sx, sy [, edge = true] }, … }: gemessene Pfeile; F0 = erwartete Brennweite
-- prior = { x, y, z, k }: Kamera soll nahe diesem Ort sein (k = UI-Einheiten je Meter), beim Laufen
local function Misses(c, list, w, h, F0, prior)
    local out = {}
    for _, r in ipairs(list) do
        local sx, sy = P.Project(c, r[1], r[2], r[3], w, h)
        if r.edge then
            out[#out + 1] = P.EdgeMiss(c, r[1], r[2], r[3], r[4], r[5], w, h, P.side) or 0
        elseif sx then
            out[#out + 1], out[#out + 2] = sx - r[4], sy - r[5]
        else
            out[#out + 1], out[#out + 2] = 2000, 2000
        end
    end
    -- Brennweite praktisch fest: frei geschätzt verwechselt sie sich mit dem Abstand der Kamera
    -- (alle Flugmeister liegen grob in Blickrichtung), und der Ort wackelt vor und zurück
    if prior then
        out[#out + 1] = (c[1] - prior[1]) * prior[4]
        out[#out + 1] = (c[2] - prior[2]) * prior[4]
        out[#out + 1] = (c[3] - prior[3]) * prior[4] * 0.5
    end
    out[#out + 1] = (c[6] - F0) / F0 * 20000
    return out
end

local function Sum(res)
    local s = 0
    for i = 1, #res do s = s + res[i] * res[i] end
    return s
end

-- A·d = b mit Pivotsuche; nil, wenn das System entartet ist
local function LinSolve(A, b, n)
    local M = {}
    for i = 1, n do
        M[i] = {}
        for j = 1, n do M[i][j] = A[i][j] end
        M[i][n + 1] = b[i]
    end
    for i = 1, n do
        local big = i
        for k = i + 1, n do if math.abs(M[k][i]) > math.abs(M[big][i]) then big = k end end
        M[i], M[big] = M[big], M[i]
        if math.abs(M[i][i]) < 1e-15 then return nil end
        for k = i + 1, n do
            local f = M[k][i] / M[i][i]
            for j = i, n + 1 do M[k][j] = M[k][j] - f * M[i][j] end
        end
    end
    local d = {}
    for i = n, 1, -1 do
        local s = M[i][n + 1]
        for j = i + 1, n do s = s - M[i][j] * d[j] end
        d[i] = s / M[i][i]
    end
    return d
end

local DELTA = { 0.25, 0.25, 0.25, 2e-5, 2e-5, 0.5 }

-- Kamera aus den Pfeilen schätzen, ausgehend von guess; gibt Kamera und mittleren Fehler in UI-Einheiten
function P.Solve(list, guess, w, h, F0, rounds, prior)
    local n = 6
    local c = {}
    for i = 1, n do c[i] = guess[i] end
    local res = Misses(c, list, w, h, F0, prior)
    local cost = Sum(res)
    local lambda = 1e-3
    for _ = 1, rounds or 40 do
        local J = {}
        for j = 1, n do
            local keep = c[j]
            c[j] = keep + DELTA[j]
            local r2 = Misses(c, list, w, h, F0, prior)
            c[j] = keep
            local col = {}
            for i = 1, #res do col[i] = (r2[i] - res[i]) / DELTA[j] end
            J[j] = col
        end
        local A, g = {}, {}
        for a = 1, n do
            A[a] = {}
            local s = 0
            for i = 1, #res do s = s - J[a][i] * res[i] end
            g[a] = s
            for b = 1, n do
                local t = 0
                for i = 1, #res do t = t + J[a][i] * J[b][i] end
                A[a][b] = t
            end
        end
        local moved = false
        while lambda < 1e9 do
            local M = {}
            for a = 1, n do
                M[a] = {}
                for b = 1, n do M[a][b] = A[a][b] end
                M[a][a] = A[a][a] * (1 + lambda) + 1e-9
            end
            local d = LinSolve(M, g, n)
            if d then
                local t = {}
                for a = 1, n do t[a] = c[a] + d[a] end
                local r2 = Misses(t, list, w, h, F0, prior)
                local c2 = Sum(r2)
                if c2 < cost then
                    moved = cost - c2 > 1e-7 * cost + 1e-9
                    c, res, cost = t, r2, c2
                    lambda = math.max(lambda / 5, 1e-9)
                    break
                end
            end
            lambda = lambda * 8
        end
        if not moved then break end
    end
    c[4] = math.atan2(math.sin(c[4]), math.cos(c[4]))
    return c, math.sqrt(math.max(0, cost - res[#res] ^ 2) / math.max(1, #res - 1))
end

-- Startwerte: von einem vermuteten Ort aus Gier und Neigung aus den Pfeilen ablesen
local function Aim(list, x, y, z, w, h, F)
    local sx, cx, pitch = 0, 0, 0
    for _, r in ipairs(list) do
        local dx, dy, dz = r[1] - x, r[2] - y, r[3] - z
        local yaw = math.atan2(dy, dx) + math.atan((r[4] - w / 2) / F)
        sx, cx = sx + math.sin(yaw), cx + math.cos(yaw)
        pitch = pitch + math.atan2(dz, math.sqrt(dx * dx + dy * dy)) - math.atan((r[5] - h / 2) / F)
    end
    return math.atan2(sx, cx), pitch / #list
end

-- Kamera finden: erst von der letzten Lösung aus, sonst von der Mitte des Dungeons mit mehreren Höhen
function P.Locate(list, last, center, w, h, F0)
    if #list < 3 then return nil end
    local best, bestMiss
    local function Try(guess)
        local c, miss = P.Solve(list, guess, w, h, F0)
        if not bestMiss or miss < bestMiss then best, bestMiss = c, miss end
    end
    if last then
        Try(last)
        if bestMiss < 2 then return best, bestMiss end
    end
    local x, y = center and center[1] or 0, center and center[2] or 0
    for _, z in ipairs({ 0, -150, 150 }) do
        local yaw, pitch = Aim(list, x, y, z, w, h, F0)
        Try({ x, y, z, yaw, pitch, F0 })
        if bestMiss < 2 then break end
    end
    return best, bestMiss
end

-- Spieler: um den Zoom vor der Kamera
function P.Player(c, zoom)
    local fx, fy, fz = Axes(c)
    zoom = zoom or 0
    return c[1] + zoom * fx, c[2] + zoom * fy, c[3] + zoom * fz
end

-- Messungen glätten, damit der Punkt nicht zittert: Median der letzten Orte (robust gegen einzelne
-- Fehlrechnungen, ohne Festhalten und Springen), im Stand über mehr Messungen als beim Laufen.
-- speed = Laufgeschwindigkeit (Meter/s, 0 = steht), st hält den Verlauf.
local function Median(list, i)
    local v = {}
    for k, p in ipairs(list) do v[k] = p[i] end
    table.sort(v)
    local n = #v
    return n % 2 == 1 and v[(n + 1) / 2] or (v[n / 2] + v[n / 2 + 1]) / 2
end

local PULL = 0.35   -- beim Laufen: so viel zieht eine Messung den vorausgerechneten Punkt zu sich

function P.Smooth(prev, new, speed, st)
    speed = speed or 0
    if not prev or new.at - prev.at > 2 then st.hist, st.vel, st.trail = {}, nil, nil end
    if speed > 0 and prev then
        -- Laufen: von der letzten Lage mit der gemessenen Richtung weiterrechnen, Messung nur anteilig
        local dt = new.at - prev.at
        local v = st.vel or { 0, 0 }
        local px, py = prev[1] + v[1] * dt, prev[2] + v[2] * dt
        local x, y = px + (new[1] - px) * PULL, py + (new[2] - py) * PULL
        -- Richtung aus der Strecke der letzten halben Sekunde (einzelne Schritte rauschen zu sehr),
        -- höchstens so schnell, wie man läuft
        local trail = st.trail or {}
        trail[#trail + 1] = { x, y, new.at }
        while #trail > 1 and new.at - trail[1][3] > 0.6 do table.remove(trail, 1) end
        st.trail = trail
        local first = trail[1]
        if new.at - first[3] >= 0.25 then
            local span = new.at - first[3]
            local nx, ny = (x - first[1]) / span, (y - first[2]) / span
            local mag = math.sqrt(nx * nx + ny * ny)
            if mag > speed then nx, ny = nx * speed / mag, ny * speed / mag end
            v = { nx, ny }
        end
        st.vel = v
        local out = { x, y, prev[3] + (new[3] - prev[3]) * PULL, yaw = new.yaw, at = new.at }
        st.hist = { out }
        return out
    end
    -- Stand: Median der letzten Orte (robust gegen einzelne Fehlrechnungen)
    st.vel, st.trail = nil, nil
    local hist = st.hist or {}
    hist[#hist + 1] = new
    while #hist > 9 do table.remove(hist, 1) end
    st.hist = hist
    local s, c = 0, 0
    for _, p in ipairs(hist) do s, c = s + math.sin(p.yaw), c + math.cos(p.yaw) end
    return { Median(hist, 1), Median(hist, 2), Median(hist, 3), yaw = math.atan2(s, c), at = new.at }
end

-- Ort zum Zeichnen: beim Laufen mit der gemessenen Richtung bis jetzt weitergerechnet (höchstens 1 s)
function P.Predict(pos, st, now)
    local v = st.vel
    if not (pos and v) then return pos end
    local dt = math.min(1, math.max(0, now - pos.at))
    return { pos[1] + v[1] * dt, pos[2] + v[2] * dt, pos[3], yaw = pos.yaw, at = pos.at }
end

-- Weltort → Kartenanteil (0..1, links oben 0/0) einer Ebene
function P.ToMap(key, floor, x, y)
    local b = P.BOUNDS[key or ""] and P.BOUNDS[key][floor or 1]
    if not b then return nil end
    return (b[4] - y) / (b[4] - b[2]), (b[3] - x) / (b[3] - b[1])
end

local function OnFloor(key, floor, x, y)
    local u, v = P.ToMap(key, floor, x, y)
    return u ~= nil and u >= 0 and u <= 1 and v >= 0 and v <= 1
end

-- Ebene für einen Ort: die gezeigte, solange der Ort darauf liegt; sonst die einzige andere, die passt
function P.FloorFor(key, current, x, y)
    local list = P.BOUNDS[key or ""]
    if not list or OnFloor(key, current, x, y) then return current end
    local found
    for i = 1, #list do
        if OnFloor(key, i, x, y) then
            if found then return current end
            found = i
        end
    end
    return found or current
end

-- Mitte aller Ebenen eines Dungeons (Startwert für die Suche)
function P.Center(key)
    local list = P.BOUNDS[key or ""]
    if not list then return nil end
    local x, y = 0, 0
    for _, b in ipairs(list) do x, y = x + (b[1] + b[3]) / 2, y + (b[2] + b[4]) / 2 end
    return { x / #list, y / #list }
end

function P.Supported(d)
    return d ~= nil and P.BOUNDS[d.key] ~= nil
end

---------------------------------------------------------------------
-- Messen im Spiel
---------------------------------------------------------------------
local WINDOW = 0.35     -- Sekunden: so alt dürfen Pfeile für eine Lösung sein
local MAXMISS = 2       -- UI-Einheiten: schlechtere Lösungen verwerfen (ruhig gemessen: unter 0,5)
local MOVING = 0.15     -- Sekunden: kürzeres Zeitfenster, solange sich die Kamera dreht
local STILL = 2         -- Sekunden: längstes Fenster, wenn Figur und Kamera ruhig sind (alle Pfeile zählen)
local FOREIGN = 5       -- Sekunden Pause, wenn jemand anderes das Ziel umstellt

local S = { reads = {}, seen = {}, vis = {}, scan = 0, turn = 0, views = {} }
P.state = S

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end

local function PinType()
    return Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode or 2
end

local function Able()
    return type(C_SuperTrack) == "table" and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
        and type(C_Navigation) == "table" and type(C_Navigation.GetFrame) == "function"
        and type(C_Navigation.HasValidScreenPosition) == "function" and type(C_Navigation.WasClampedToScreen) == "function"
end

local ours = {}
for _, n in ipairs(P.NODES) do ours[n[1]] = true end

-- vorher verfolgtes Ziel merken und den Pfeil ausblenden, solange gemessen wird
local kept
local function Keep()
    if kept then return end
    local ST = C_SuperTrack
    kept = {}
    local ok, kind, id = pcall(ST.GetSuperTrackedMapPin)
    if ok and kind ~= nil and not Secret(kind) and not Secret(id) and not (kind == PinType() and ours[id]) then
        kept.kind, kept.id = kind, id
    end
    if ST.GetSuperTrackedQuestID then
        local okQ, q = pcall(ST.GetSuperTrackedQuestID)
        if okQ and not Secret(q) then kept.quest = q end
    end
    if ST.IsSuperTrackingUserWaypoint then
        local okW, wp = pcall(ST.IsSuperTrackingUserWaypoint)
        kept.waypoint = okW and not Secret(wp) and wp == true
    end
    local arrow = _G.SuperTrackedFrame
    if arrow and arrow.GetAlpha then
        local okA, a = pcall(arrow.GetAlpha, arrow)
        if okA and type(a) == "number" then kept.alpha = a; pcall(arrow.SetAlpha, arrow, 0) end
    end
end

-- soft: ein anderes Addon hat das Ziel umgestellt – dessen Ziel lassen, nur den Pfeil zurückgeben
local function GiveBack(soft)
    if not kept then return end
    local ST = C_SuperTrack
    if not soft then
        if ST.ClearSuperTrackedMapPin then pcall(ST.ClearSuperTrackedMapPin) end
        if kept.waypoint and ST.SetSuperTrackedUserWaypoint then
            pcall(ST.SetSuperTrackedUserWaypoint, true)
        elseif kept.quest and kept.quest ~= 0 and ST.SetSuperTrackedQuestID then
            pcall(ST.SetSuperTrackedQuestID, kept.quest)
        elseif kept.kind and kept.id then
            pcall(ST.SetSuperTrackedMapPin, kept.kind, kept.id)
        end
    end
    local arrow = _G.SuperTrackedFrame
    if kept.alpha and arrow and arrow.SetAlpha then pcall(arrow.SetAlpha, arrow, kept.alpha) end
    kept = nil
end
P.Keep, P.GiveBack = Keep, GiveBack

local function Screen()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local fov = 90
    if C_CVar and C_CVar.GetCVar then
        local ok, v = pcall(C_CVar.GetCVar, "cameraFov")
        v = ok and tonumber(v)
        if v and v > 10 and v < 170 then fov = v end
    end
    return w, h, P.Focal(h, fov)
end

-- Pfeil des gerade verfolgten Flugmeisters lesen: "ok", "stale" (noch der alte) oder "off"
local function Read(i, now)
    local node = P.NODES[i]
    local okP, kind, id = pcall(C_SuperTrack.GetSuperTrackedMapPin)
    if okP and not Secret(kind) and not Secret(id) and (kind ~= PinType() or id ~= node[1]) then
        S.foreign = now
        return "off"
    end
    local okF, f = pcall(C_Navigation.GetFrame)
    if not okF or not f or not f.GetCenter then return "off" end
    local okV, valid = pcall(C_Navigation.HasValidScreenPosition)
    local okC, clamped = pcall(C_Navigation.WasClampedToScreen)
    if not okV or not okC or Secret(valid) or Secret(clamped) then return "off" end
    S.seen[i] = now
    if not valid then S.vis[i] = nil return "ok" end
    local okX, cx, cy = pcall(f.GetCenter, f)
    if not okX or not cx or not cy or Secret(cx) or Secret(cy) then return "off" end
    local okS, scale = pcall(f.GetEffectiveScale, f)
    local k = (okS and tonumber(scale) or 1) / (UIParent:GetEffectiveScale() or 1)
    cx, cy = cx * k, cy * k
    if S.lastX == cx and S.lastY == cy and S.lastI ~= i then return "stale" end
    S.lastX, S.lastY, S.lastI = cx, cy, i
    if clamped then
        S.vis[i] = nil
        S.reads[#S.reads + 1] = { i = i, x = cx, y = cy, t = now, edge = true }
        return "ok"
    end
    S.vis[i] = now
    -- derselbe Flugmeister steht woanders als eben: die Kamera dreht sich, alte Pfeile passen nicht mehr
    for k = #S.reads, 1, -1 do
        local r = S.reads[k]
        if r.i == i then
            if (cx - r.x) ^ 2 + (cy - r.y) ^ 2 > 4 then S.movedAt = now end
            break
        end
    end
    S.reads[#S.reads + 1] = { i = i, x = cx, y = cy, t = now }
    return "ok"
end

-- nächster Flugmeister: am längsten nicht gelesener unter den sichtbaren, jeder fünfte reihum
local function Pick(now, w, h)
    S.turn = S.turn + 1
    local cam = (S.cam and now - S.camAt < 2 and S.cam) or (S.rough and now - S.roughAt < 2 and S.rough) or nil
    local best, bestAt
    -- abwechselnd: Flugmeister im Bild und solche seitlich davor (Randpfeile)
    local side = S.turn % 2 == 0 and cam
    if S.turn % 5 ~= 0 then
        for i, n in ipairs(P.NODES) do
            local wanted
            if cam then
                local sx, sy = P.Project(cam, n[2], n[3], n[4], w, h)
                local inside = sx ~= nil and sx > 8 and sx < w - 8 and sy > 8 and sy < h - 8
                if side then wanted = not inside and P.Ahead(cam, n[2], n[3], n[4]) > 0.2
                else wanted = inside end
            else
                wanted = S.vis[i] ~= nil and now - S.vis[i] < 3
            end
            if wanted and (not bestAt or (S.seen[i] or 0) < bestAt) then best, bestAt = i, S.seen[i] or 0 end
        end
    end
    if best then return best end
    S.scan = S.scan % #P.NODES + 1
    return S.scan
end

local function Zoom()
    if not GetCameraZoom then return 0 end
    local ok, z = pcall(GetCameraZoom)
    if not ok or Secret(z) then return 0 end
    return tonumber(z) or 0
end

-- Kompass-Modell der Randpfeile an guten Lösungen (nur aus Pfeilen im Bild) lernen; genutzt wird es,
-- sobald 15 Messungen gut (unter 40 UI-Einheiten) auf einer fallenden Geraden liegen.
function P.LearnEdges(cam, edges, w, h)
    local list = S.edgeSamples or {}
    S.edgeSamples = list
    S.edgeLog = S.edgeLog or {}
    for _, e in ipairs(edges) do
        local side = P.EdgeSide(e[4], w)
        local a = P.SideAngle(cam, e[1], e[2], e[3])
        if side and (a < 0) == (side < 0) then
            list[#list + 1] = { a = math.abs(a), y = e[5] - h / 2 }
            table.insert(S.edgeLog, 1, { math.deg(a), e[5] - h / 2, e[4] })
            S.edgeLog[13] = nil
        end
    end
    while #list > 80 do table.remove(list, 1) end
    if #list < 15 then return end
    local model, sd = P.FitSide(list)
    S.edgeMed = sd
    S.edgeOK = model ~= nil and sd < 40 and model[1] > 100
    P.side = S.edgeOK and model or nil
    if type(GuildPrideDB) == "table" then
        GuildPrideDB.dungeonPosSide = P.side and { P.side[1], P.side[2], P.side[3], P.side[4], w = w, h = h } or nil
    end
end

-- Einzelne falsche Lesungen (Pfeil hing beim Umschalten noch, Kamera drehte sich) aussortieren:
-- die schlechteste fliegt raus, wenn sie mehr als 2,5 Einheiten danebenliegt, höchstens zweimal
function P.Prune(list, cam, miss, w, h, F0)
    for _ = 1, 2 do
        if #list <= 4 then break end
        local worst, at = 0, nil
        for k, r in ipairs(list) do
            local sx, sy = P.Project(cam, r[1], r[2], r[3], w, h)
            local e = sx and math.sqrt((sx - r[4]) ^ 2 + (sy - r[5]) ^ 2) or math.huge
            if e > worst then worst, at = e, k end
        end
        if worst <= 2.5 then break end
        table.remove(list, at)
        S.pruned = (S.pruned or 0) + 1
        cam, miss = P.Solve(list, cam, w, h, F0)
    end
    return cam, miss
end

local function Speed()
    if not GetUnitSpeed then return 0 end
    local ok, v = pcall(GetUnitSpeed, "player")
    if not ok or Secret(v) then return 0 end
    return tonumber(v) or 0
end

local function Fix(now)
    S.solvedAt = now
    local keep, newest = {}, {}
    local speed = Speed()
    -- beim Laufen oder Drehen passen ältere Pfeile nicht mehr zur Kamera
    if speed > 0 then S.movedAt = now end
    -- beim Laufen oder Drehen nur ganz frische Pfeile; seit einer halben Sekunde ruhig: alles bis STILL
    local still = now - (S.movedAt or 0)
    local window = still < 0.5 and MOVING or math.max(WINDOW, math.min(STILL, still))
    S.window = window
    for _, r in ipairs(S.reads) do
        if now - r.t <= STILL then
            keep[#keep + 1] = r
            if now - r.t <= window then newest[r.i] = r end
        end
    end
    S.reads = keep
    local w, h, F0 = Screen()
    local last = S.cam and now - S.camAt < 3 and S.cam or nil
    local list, raw = {}, {}
    for i, r in pairs(newest) do
        local n = P.NODES[i]
        local e = { n[2], n[3], n[4], r.x, r.y, edge = r.edge }
        if not r.edge then list[#list + 1] = e
        elseif P.EdgeSide(r.x, w) then raw[#raw + 1] = e end   -- nur linker und rechter Rand
    end
    S.used, S.edgeUsed = #list, 0
    local kept = type(GuildPrideDB) == "table" and GuildPrideDB.dungeonPosSide
    if not P.side and type(kept) == "table" and kept.w == w and kept.h == h then
        P.side, S.edgeOK = { kept[1], kept[2], kept[3], kept[4] }, true
    end
    local cam, miss
    if #list >= 3 then
        cam, miss = P.Locate(list, last, P.Center(S.key), w, h, F0)
        if cam then cam, miss = P.Prune(list, cam, miss, w, h, F0) end
        -- grobe Lage aus drei Pfeilen: nur Wegweiser (welche Randpfeile wohin gehören), nicht für den Punkt
        if cam and miss <= MAXMISS then S.rough, S.roughAt = cam, now end
    end
    local guide = cam or last or (S.rough and now - S.roughAt < 3 and S.rough) or nil
    -- nur im Stand lernen: dann ist die Kamera auf Bruchteile genau, beim Laufen nicht
    if cam and miss < 1 and #list >= 4 and window >= 1 then P.LearnEdges(cam, raw, w, h) end
    -- mit Randpfeilen: Flugmeister auch seitlich statt nur in Blickrichtung, das legt den Ort genauer fest;
    -- nur im gelernten Winkelbereich
    local edges = {}
    if guide and P.side then
        for _, e in ipairs(raw) do
            local a = math.abs(P.SideAngle(guide, e[1], e[2], e[3]))
            if a > P.side[3] - 0.1 and a < P.side[4] + 0.1 then edges[#edges + 1] = e end
        end
    end
    if guide and #edges > 0 and #list * 2 + #edges >= 8 then
        local all = {}
        for _, e in ipairs(list) do all[#all + 1] = e end
        for _, e in ipairs(edges) do all[#all + 1] = e end
        local c2, m2 = P.Solve(all, guide, w, h, F0)
        if m2 <= MAXMISS then cam, miss, S.edgeUsed = c2, m2, #edges
        else S.edgeMissLast = m2 end
    end
    -- drei Pfeile allein legen die Kamera nicht fest: viele Lagen passen fast gleich gut, der Ort springt.
    -- Beim Laufen hält der vorausgerechnete Ort die Rechnung fest (3 UI-Einheiten je 10 Meter).
    if S.edgeUsed == 0 and #list < 4 then
        if not (speed > 0 and last and #list >= 3) then return end
        local dt = now - S.camAt
        local v = S.vel or { 0, 0 }
        local prior = { last[1] + v[1] * dt, last[2] + v[2] * dt, last[3], 0.3 }
        cam, miss = P.Solve(list, { prior[1], prior[2], prior[3], last[4], last[5], last[6] }, w, h, F0, nil, prior)
        S.tracked = (S.tracked or 0) + 1
    end
    S.miss = miss
    if not cam or miss > MAXMISS then S.bad = (S.bad or 0) + 1 return end
    S.cam, S.camAt = cam, now
    local x, y, z = P.Player(cam, Zoom())
    S.pos = P.Smooth(S.pos, { x, y, z, yaw = cam[4], at = now }, speed, S)
    P.Refresh()
end

local function Track(i)
    pcall(C_SuperTrack.SetSuperTrackedMapPin, PinType(), P.NODES[i][1])
    -- erst im zweiten Bild lesen: der Pfeil springt manchmal ein Bild zu spät auf das neue Ziel
    S.pending, S.waits, S.settle = i, 0, 1
end

---------------------------------------------------------------------
-- Wann messen, Punkt auf den Karten
---------------------------------------------------------------------
local D = ns.Dungeons

local function Here()
    return D and D.Here and D.Here()
end

-- eine offene Karte zeigt den Dungeon, in dem man steht?
local function OpenView(d)
    for _, v in ipairs(S.views) do
        if v:IsVisible() and v.dungeon and v.dungeon.map == d.map then return true end
    end
    return false
end

local function Wanted(now)
    if type(GuildPrideDB) ~= "table" or not GuildPrideDB.dungeonLivePos then return false, "off" end
    if not Able() then return false, "api" end
    local d = Here()
    if not d then return false, "outside" end
    S.key, S.map = d.key, d.map
    if not OpenView(d) then return false, "closed" end
    for _, w in ipairs(D.Wings(d) or { d }) do
        if P.Supported(w) then
            if WorldMapFrame and WorldMapFrame:IsShown() then return false, "worldmap" end
            if S.foreign and now - S.foreign < FOREIGN then return false, "foreign" end
            return true
        end
    end
    return false, "nodata"
end

local driver = CreateFrame("Frame")
local checkedAt = 0

local function Stop(why)
    driver:SetScript("OnUpdate", nil)
    S.running, S.why = false, why
    S.pending = nil
    GiveBack()
    P.Refresh()
end

local function OnUpdate()
    local now = GetTime()
    if now - checkedAt > 0.25 then
        checkedAt = now
        local ok, why = Wanted(now)
        if not ok then
            -- bei fremdem Ziel weiter auf Karten-Änderungen achten, sonst schlafen
            GiveBack(why == "foreign")
            S.running, S.why, S.pending = false, why, nil
            P.Refresh()
            if why ~= "foreign" and why ~= "worldmap" then driver:SetScript("OnUpdate", nil) end
            return
        end
        if not S.running then S.running, S.why = true, nil; P.Refresh() end
    end
    if not S.running then return end
    if S.hold and now < S.hold then return end   -- /gp dpos test misst gerade
    if S.vel and S.pos and now - (S.drawnAt or 0) > 0.03 then
        S.drawnAt = now
        P.Refresh()
    end
    Keep()
    if S.pending and S.settle > 0 then
        S.settle = S.settle - 1
        return
    end
    if S.pending then
        local state = Read(S.pending, now)
        if state == "stale" and S.waits < 2 then S.waits = S.waits + 1 return end
        if S.foreign == now then return end
    end
    local w, h = Screen()
    Track(Pick(now, w, h))
    if now - (S.solvedAt or 0) >= 0.1 then Fix(now) end
end

function P.Wake()
    checkedAt = 0
    driver:SetScript("OnUpdate", OnUpdate)
end
P.Stop = Stop

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function ClassColor()
    local class = UnitClass and select(2, UnitClass("player"))
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 0.82, 0.2
end

-- Karte (MapView aus GuildPrideDungeonUI.lua) anmelden: view.holder, view.mapW/mapH, view.dungeon, view.floor
function P.Attach(view)
    S.views[#S.views + 1] = view
    -- runder Punkt in der Klassenfarbe mit dunklem Rand
    local dot = CreateFrame("Frame", nil, view.holder)
    dot:SetSize(14, 14)
    dot:SetFrameLevel(view.holder:GetFrameLevel() + 5)
    local ring = dot:CreateTexture(nil, "OVERLAY", nil, 1)
    ring:SetTexture(ROUND)
    ring:SetAllPoints()
    ring:SetVertexColor(0, 0, 0, 0.9)
    local fill = dot:CreateTexture(nil, "OVERLAY", nil, 2)
    fill:SetTexture(ROUND)
    fill:SetPoint("CENTER")
    fill:SetSize(10, 10)
    dot.fill = fill
    dot:Hide()
    view.posDot = dot
    local note = view.holder:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    note:SetPoint("BOTTOMLEFT", 6, 5)
    note:SetPoint("RIGHT", -6, 0)
    note:SetJustifyH("LEFT")
    view.posNote = note
    view:HookScript("OnShow", P.Wake)
end

local NOTES = {
    nodata = "Live-Position: für diesen Dungeon gibt es keine Kartengrenzen",
    foreign = "Live-Position pausiert: ein anderes Addon verfolgt gerade ein Ziel",
    worldmap = "Live-Position pausiert, solange die Weltkarte offen ist",
    api = "Live-Position: der Spiel-Client bietet keinen Zielpfeil an",
}

local function Paint(view)
    local d, dot = view.dungeon, view.posDot
    dot:Hide()
    view.posNote:SetText("")
    if not (d and S.map and d.map == S.map) or type(GuildPrideDB) ~= "table" or not GuildPrideDB.dungeonLivePos then return end
    if not S.running then
        if NOTES[S.why or ""] then view.posNote:SetText(L[NOTES[S.why]]) end
        return
    end
    local pos = P.Predict(S.pos, S, GetTime())
    if not pos or GetTime() - pos.at > 5 then
        view.posNote:SetText(L["Live-Position wird gesucht … (Kamera kurz ruhig halten)"])
        return
    end
    if not P.Supported(d) then return end
    local floor = P.FloorFor(d.key, view.floor, pos[1], pos[2])
    if floor ~= view.floor and view.Load then view:Load(d, floor) end
    local u, v = P.ToMap(d.key, view.floor, pos[1], pos[2])
    if not (u and u >= 0 and u <= 1 and v >= 0 and v <= 1) then
        view.posNote:SetText(L["Live-Position: du bist nicht auf dieser Ebene"])
        return
    end
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", view.holder, "TOPLEFT", u * view.mapW, -v * view.mapH)
    dot.fill:SetVertexColor(ClassColor())
    dot:Show()
end

function P.Paint(view)
    if view.posDot then pcall(Paint, view) end
end

function P.Refresh()
    for _, view in ipairs(S.views) do
        if view:IsVisible() then pcall(Paint, view) end
    end
end

-- nach dem Ladebildschirm und bei Kartenwechsel neu prüfen
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function()
    S.cam, S.pos, S.reads, S.vis = nil, nil, {}, {}
    P.Wake()
end)
ns.RegisterEvents(watcher, "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA")

---------------------------------------------------------------------
-- /gp dpos: Diagnose
---------------------------------------------------------------------
if ns.Command then
    -- Versuch: Zeigt Forever im Dungeon auch den Pfeil zu einem eigenen Wegpunkt nahe beim Spieler?
    -- Dann gäbe es Bezugspunkte in 40 m statt Flugmeister in 1000 m (viel genauer).
    local function WorldToMap(x, y)
        if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
        for _, m in ipairs({ { 1, 1414 }, { 0, 1415 } }) do
            local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, m[1], CreateVector2D(x, y), m[2])
            if ok and pos then
                local u, v = pos:GetXY()
                if u and u > 0 and u < 1 and v > 0 and v < 1 then return m[2], u, v end
            end
        end
    end

    local function WaypointTest(print)
        if not (S.pos and S.cam) then print(L["Live-Position: noch kein Ort – Karte offen lassen und Kamera ruhig halten"]) return end
        if not (C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates and C_SuperTrack.SetSuperTrackedUserWaypoint) then
            print(L["Live-Position: der Spiel-Client bietet keinen Zielpfeil an"])
            return
        end
        local okOld, old = pcall(C_Map.GetUserWaypoint)
        old = okOld and old or nil
        local base, cam = { S.pos[1], S.pos[2], S.pos[3] }, S.cam
        local targets = { { 40, 0 }, { 0, 40 }, { -40, 0 }, { 0, -40 } }
        local k, wait = 0, 0
        local f = CreateFrame("Frame")
        local function Next()
            k = k + 1
            local t = targets[k]
            if not t then
                f:SetScript("OnUpdate", nil)
                if old then pcall(C_Map.SetUserWaypoint, old) elseif C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
                S.hold = nil
                P.Wake()
                return
            end
            S.hold = GetTime() + 2
            local map, u, v = WorldToMap(base[1] + t[1], base[2] + t[2])
            if not map then print(("%d: %s"):format(k, L["keine Karte für diesen Ort"])) return Next() end
            pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, u, v))
            pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            wait = 6
        end
        f:SetScript("OnUpdate", function()
            wait = wait - 1
            if wait > 0 then return end
            local t = targets[k]
            local okF, nav = pcall(C_Navigation.GetFrame)
            local _, valid = pcall(C_Navigation.HasValidScreenPosition)
            local _, clamped = pcall(C_Navigation.WasClampedToScreen)
            if Secret(valid) then valid = "?" end
            if Secret(clamped) then clamped = "?" end
            local sx, sy
            if okF and nav and nav.GetCenter then
                local okX, cx, cy = pcall(nav.GetCenter, nav)
                if okX and cx and not Secret(cx) then
                    local k2 = (nav:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
                    sx, sy = cx * k2, cy * k2
                end
            end
            local w, h = Screen()
            local px, py = P.Project(cam, base[1] + t[1], base[2] + t[2], base[3], w, h)
            print((L["Wegpunkt %d (%+d/%+d m): gültig %s, am Rand %s, Bild %s, erwartet %s"]):format(k, t[1], t[2],
                tostring(valid), tostring(clamped), sx and ("%.0f/%.0f"):format(sx, sy) or "-",
                px and ("%.0f/%.0f"):format(px, py) or "-"))
            Next()
        end)
        print(L["Wegpunkt-Versuch läuft – Kamera und Figur bitte 2 Sekunden ruhig halten"])
        Next()
    end

    ns.Command({ "dpos", "livepos" }, function(rest)
        local print = ns.Print or print
        if rest == "test" then return WaypointTest(print) end
        if rest == "rand" then
            local w, h = Screen()
            print(("%s %.0f × %.0f"):format(L["Bildschirm"], w, h))
            for _, e in ipairs(S.edgeLog or {}) do
                print(("%.1f° → %.0f (x %.0f)"):format(e[1], e[2], e[3]))
            end
            if P.side then print(("K %.0f, T %.1f°, %.0f–%.0f°"):format(P.side[1], math.deg(P.side[2]), math.deg(P.side[3]), math.deg(P.side[4]))) end
            if not S.edgeLog then print(L["Live-Position: noch kein Ort – Karte offen lassen und Kamera ruhig halten"]) end
            return
        end
        local now = GetTime()
        local vis = 0
        for _, t in pairs(S.vis) do if now - t < 3 then vis = vis + 1 end end
        print(("%s: %s (%s)"):format(L["Live-Position"], L[S.running and "an" or "aus"], S.why or "-"))
        print((L["Pfeile im Bild %d, letzte Lösung mit %d, Fehler %s, Brennweite %s"]):format(vis, S.used or 0,
            S.miss and ("%.2f"):format(S.miss) or "-", S.cam and ("%.0f"):format(S.cam[6]) or "-"))
        print((L["Randpfeile: %d genutzt, Abweichung %s, nutzbar %s"]):format(S.edgeUsed or 0,
            S.edgeMed and ("%.1f"):format(S.edgeMed) or "-", (S.edgeOK == nil and "?" or L[S.edgeOK and "an" or "aus"])
            .. (S.edgeMissLast and (" (%.1f)"):format(S.edgeMissLast) or "")))
        if S.pos then
            print((L["Ort %.1f / %.1f / %.1f vor %.1f s, Zoom %.1f"]):format(S.pos[1], S.pos[2], S.pos[3], now - S.pos.at, Zoom()))
            local far = 0
            for _, p in ipairs(S.hist or {}) do
                far = math.max(far, math.sqrt((p[1] - S.pos[1]) ^ 2 + (p[2] - S.pos[2]) ^ 2))
            end
            print((L["Streuung %.1f m über %d Messungen"]):format(far, #(S.hist or {})))
            print(("%s: %d · %s %.2f s"):format(L["Falsche Lesungen aussortiert"], S.pruned or 0, L["Zeitfenster"], S.window or 0))
        end
    end)
end

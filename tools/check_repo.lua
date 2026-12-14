-- Repo-Pruefung ohne WoW: TOC-Ladeliste und Versionen. Aufruf: lua5.1 tools/check_repo.lua
-- Prueft: jede Datei der TOC existiert, steht nur einmal drin, jede Lua-Datei des Addons steht in
-- der TOC (ausser tests/, tools/), die Versionen in TOC, CHANGELOG und Spiel-News stimmen ueberein.
local fails = 0
local function fail(msg) fails = fails + 1; print("FEHLER: " .. msg) end

local function read(path)
    local f = io.open(path, "rb"); if not f then return nil end
    local s = f:read("*a"); f:close(); return s
end

local toc = read("GuildPrideForever.toc") or error("GuildPrideForever.toc fehlt")
local listed, order = {}, {}
for line in toc:gmatch("[^\r\n]+") do
    if not line:find("^%s*#") and line:find("%S") then
        local p = line:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")
        if listed[p] then fail("TOC: doppelt eingetragen: " .. p) end
        listed[p] = #order + 1
        order[#order + 1] = p
        if not read(p) then fail("TOC: Datei fehlt: " .. p) end
    end
end

-- alle Lua-Dateien im Repo (git ls-files, sonst find)
local h = io.popen("git ls-files '*.lua' 2>/dev/null || find . -name '*.lua'")
for p in h:lines() do
    p = p:gsub("^%./", "")
    if not p:find("^tests/") and not p:find("^tools/") and not p:find("^.github/") and not listed[p] then
        fail("Lua-Datei nicht in der TOC: " .. p)
    end
end
h:close()

-- Locale muss zuerst laden, Core/GuildPride.lua vor den Modulen, die ns benutzen
local function pos(p) return listed[p] or math.huge end
if pos("Locale/GuildPrideLocale.lua") > pos("Core/GuildPride.lua") then
    fail("TOC: Locale/GuildPrideLocale.lua muss vor Core/GuildPride.lua stehen")
end

-- Versionen
local tocv = toc:match("## Version:%s*([%d%.]+)")
local log = read("CHANGELOG.md") or ""
local logv = log:match("\n## ([%d%.]+)") or log:match("^## ([%d%.]+)")
local news = read("UI/GuildPrideNewsData.lua") or ""
local newsv = news:match('version = "([^"]+)"')
local ver = read("Core/GuildPrideVersion.lua") or ""
if not tocv then fail("TOC: keine Version") end
if tocv ~= logv then fail(("Version: TOC %s, CHANGELOG %s"):format(tostring(tocv), tostring(logv))) end
if tocv ~= newsv then fail(("Version: TOC %s, News %s"):format(tostring(tocv), tostring(newsv))) end

-- GitHub verweigert Release-Texte ueber 125000 Zeichen (Release-Seite scheitert dann, CurseForge nicht)
if #log > 125000 then
    print(("WARNUNG: CHANGELOG.md hat %d Zeichen (GitHub-Limit 125000), alte Eintraege nach docs/CHANGELOG-ALT.md auslagern"):format(#log))
end

print(("TOC: %d Dateien, Version %s"):format(#order, tostring(tocv)))
if fails > 0 then print(fails .. " Fehler"); os.exit(1) end
print("Repo-Pruefung ok")

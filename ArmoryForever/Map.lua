------------------------------------------------------------
-- ArmoryForever – Kartennadel zum Fundort (Alt-Klick auf ein Teil im Fenster)
-- Instanz-Eingang, Rezept-Haendler oder Gebiet. Nutzt TomTom, wenn es geladen ist,
-- sonst die Kartenmarkierung des Spiels; geht beides nicht, steht der Ort im Chat.
------------------------------------------------------------
local _, ns = ...
local L = ns.L

-- Karten-IDs der Gebiete
local ZONE = {
  ["Durotar"] = 1411, ["Mulgore"] = 1412, ["The Barrens"] = 1413, ["Alterac Mountains"] = 1416,
  ["Arathi Highlands"] = 1417, ["Badlands"] = 1418, ["Blasted Lands"] = 1419, ["Tirisfal Glades"] = 1420,
  ["Silverpine Forest"] = 1421, ["Western Plaguelands"] = 1422, ["Eastern Plaguelands"] = 1423,
  ["Hillsbrad Foothills"] = 1424, ["The Hinterlands"] = 1425, ["Dun Morogh"] = 1426, ["Searing Gorge"] = 1427,
  ["Burning Steppes"] = 1428, ["Elwynn Forest"] = 1429, ["Deadwind Pass"] = 1430, ["Duskwood"] = 1431,
  ["Loch Modan"] = 1432, ["Redridge Mountains"] = 1433, ["Stranglethorn Vale"] = 1434, ["Swamp of Sorrows"] = 1435,
  ["Westfall"] = 1436, ["Wetlands"] = 1437, ["Teldrassil"] = 1438, ["Darkshore"] = 1439, ["Ashenvale"] = 1440,
  ["Thousand Needles"] = 1441, ["Stonetalon Mountains"] = 1442, ["Desolace"] = 1443, ["Feralas"] = 1444,
  ["Dustwallow Marsh"] = 1445, ["Tanaris"] = 1446, ["Azshara"] = 1447, ["Felwood"] = 1448,
  ["Un'Goro Crater"] = 1449, ["Moonglade"] = 1450, ["Silithus"] = 1451, ["Winterspring"] = 1452,
  ["Stormwind City"] = 1453, ["Orgrimmar"] = 1454, ["Ironforge"] = 1455, ["Thunder Bluff"] = 1456,
  ["Darnassus"] = 1457, ["Undercity"] = 1458, ["Alterac Valley"] = 1459,
}
-- deutsche Gebietsnamen (fuer Chat und Suche nach neuen Gebieten)
local ZONE_DE = {
  ["The Barrens"] = "Brachland", ["Alterac Mountains"] = "Alteracgebirge", ["Arathi Highlands"] = "Arathihochland",
  ["Badlands"] = "Ödland", ["Blasted Lands"] = "Verwüstete Lande", ["Tirisfal Glades"] = "Tirisfal",
  ["Silverpine Forest"] = "Silberwald", ["Western Plaguelands"] = "Westliche Pestländer",
  ["Eastern Plaguelands"] = "Östliche Pestländer", ["Hillsbrad Foothills"] = "Vorgebirge des Hügellands",
  ["The Hinterlands"] = "Hinterland", ["Dun Morogh"] = "Dun Morogh", ["Searing Gorge"] = "Sengende Schlucht",
  ["Burning Steppes"] = "Brennende Steppe", ["Elwynn Forest"] = "Wald von Elwynn", ["Deadwind Pass"] = "Gebirgspass der Totenwinde",
  ["Duskwood"] = "Dämmerwald", ["Loch Modan"] = "Loch Modan", ["Redridge Mountains"] = "Rotkammgebirge",
  ["Stranglethorn Vale"] = "Schlingendorntal", ["Swamp of Sorrows"] = "Sümpfe des Elends", ["Westfall"] = "Westfall",
  ["Wetlands"] = "Sumpfland", ["Darkshore"] = "Dunkelküste", ["Ashenvale"] = "Eschental",
  ["Thousand Needles"] = "Tausend Nadeln", ["Stonetalon Mountains"] = "Steinkrallengebirge", ["Desolace"] = "Desolace",
  ["Feralas"] = "Feralas", ["Dustwallow Marsh"] = "Marschen von Dustwallow", ["Tanaris"] = "Tanaris",
  ["Azshara"] = "Azshara", ["Felwood"] = "Teufelswald", ["Un'Goro Crater"] = "Un'Goro-Krater", ["Moonglade"] = "Mondlichtung",
  ["Silithus"] = "Silithus", ["Winterspring"] = "Winterquell", ["Stormwind City"] = "Sturmwind",
  ["Orgrimmar"] = "Orgrimmar", ["Ironforge"] = "Eisenschmiede", ["Alterac Valley"] = "Alteractal", ["Mount Hyjal"] = "Hyjal", ["Riverglades"] = "Flusslande",
}

-- Instanz-Eingaenge: { Gebiet, x, y } – erster Eintrag = Hauptzugang
local INST = {
  ["Blackrock Depths"] = { { "Searing Gorge", 34.8, 85.3 }, { "Burning Steppes", 29.4, 38.3 } },
  ["Blackrock Spire"] = { { "Searing Gorge", 34.8, 85.3 }, { "Burning Steppes", 29.4, 38.3 } },
  ["Molten Core"] = { { "Searing Gorge", 34.8, 85.3 }, { "Burning Steppes", 29.4, 38.3 } },
  ["Stratholme"] = { { "Eastern Plaguelands", 31.3, 15.7 }, { "Eastern Plaguelands", 47.9, 24.0 } },
  ["Scholomance"] = { { "Western Plaguelands", 69.7, 73.2 } },
  ["Dire Maul"] = { { "Feralas", 59.2, 45.1 }, { "Feralas", 62.5, 24.9 }, { "Feralas", 60.3, 31.3 }, { "Feralas", 64.8, 30.2 } },
  ["Maraudon"] = { { "Desolace", 29.1, 62.5 } },
  ["Sunken Temple"] = { { "Swamp of Sorrows", 69.9, 53.5 } },
  ["Razorfen Downs"] = { { "The Barrens", 49.0, 93.9 } },
  ["Zul'Farrak"] = { { "Tanaris", 38.7, 20.1 } },
  ["Uldaman"] = { { "Badlands", 44.4, 12.2 }, { "Badlands", 65.2, 43.5 } },
  ["Onyxia"] = { { "Dustwallow Marsh", 52.6, 76.8 } },
  ["Hyjal Summit"] = { { "Mount Hyjal", 85.0, 33.0 } },
  ["The Barrow Deeps"] = { { "Mount Hyjal", 70.0, 62.0 }, { "Winterspring", 49.8, 47.2 } },
  ["Blackmaw Hold"] = { { "Azshara", 42.4, 20.2 } },
  ["Alcaz Prison"] = { { "Dustwallow Marsh", 73.0, 17.0 } },
  ["The Deadmines"] = { { "Westfall", 42.6, 71.8 } },
  ["Shadowfang Keep"] = { { "Silverpine Forest", 44.8, 67.8 } },
  ["Blackfathom Deeps"] = { { "Ashenvale", 14.5, 14.2 } },
  ["Gnomeregan"] = { { "Dun Morogh", 24.3, 39.8 } },
  ["Wailing Caverns"] = { { "The Barrens", 46.0, 36.4 } },
  ["Razorfen Kraul"] = { { "The Barrens", 42.3, 89.9 } },
}
-- Instanzen, fuer die nur das Gebiet bekannt ist
local INST_ZONE = {
  ["The Shaper's Terrace"] = "Un'Goro Crater", ["Krol'dok Stronghold"] = "Riverglades",
  ["The Drowned City"] = "Stranglethorn Vale", ["Scarlet Monastery"] = "Tirisfal Glades",
  ["The Stockade"] = "Stormwind City", ["Ragefire Chasm"] = "Orgrimmar", ["City of Dalaran"] = "Alterac Mountains",
  ["Ruins of Lordaeron"] = "Tirisfal Glades", ["Hall of Thanes"] = "Ironforge", ["Excavation Site"] = "Wetlands",
}
-- deutsche Namen der Leveling-Instanzen
ns.INSTANCE_DE = ns.INSTANCE_DE or {}
for en, de in pairs({ ["The Deadmines"] = "Die Todesminen", ["Scarlet Monastery"] = "Scharlachrotes Kloster",
  ["Shadowfang Keep"] = "Burg Schattenfang", ["Blackfathom Deeps"] = "Tiefschwarze Grotte", ["Gnomeregan"] = "Gnomeregan",
  ["Wailing Caverns"] = "Die Höhlen des Wehklagens", ["The Stockade"] = "Das Verlies", ["Razorfen Kraul"] = "Kral der Klingenhauer",
  ["Ragefire Chasm"] = "Der Flammenschlund", ["Ruins of Lordaeron"] = "Ruinen von Lordaeron", ["Stratholme"] = "Stratholme",
  ["Scholomance"] = "Scholomance", ["Uldaman"] = "Uldaman", ["Zul'Farrak"] = "Zul'Farrak", ["Maraudon"] = "Maraudon" }) do
  if not ns.INSTANCE_DE[en] then ns.INSTANCE_DE[en] = de end
end
ns.PIN_INST, ns.PIN_INST_ZONE = INST, INST_ZONE

local function ZoneName(z) return ns.IS_DE and ZONE_DE[z] or z end

-- Karten-ID: feste Tabelle, sonst im Spiel nach dem Namen suchen (neue Gebiete)
local mapCache = {}
local function MapID(z)
  if ZONE[z] then return ZONE[z] end
  if mapCache[z] ~= nil then return mapCache[z] or nil end
  mapCache[z] = false
  if not (C_Map and C_Map.GetMapChildrenInfo) then return nil end
  local want = { [z:lower()] = true }
  if ZONE_DE[z] then want[ZONE_DE[z]:lower()] = true end
  for _, root in ipairs({ 1414, 1415, 947 }) do
    local ok, kids = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
    if ok and kids then
      for _, m in ipairs(kids) do
        if m.name and want[m.name:lower()] then mapCache[z] = m.mapID; return m.mapID end
      end
    end
  end
  return nil
end

local function SetPin(mapID, x, y, title)
  if TomTom and TomTom.AddWaypoint then
    local ok = pcall(TomTom.AddWaypoint, TomTom, mapID, x / 100, y / 100, { title = title, persistent = false })
    if ok then return "tomtom" end
  end
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    local ok = pcall(function()
      local p = UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100)
      C_Map.SetUserWaypoint(p)
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
    if ok then return "map" end
  end
end

local function OpenMap(mapID)
  if not mapID then return end
  if WorldMapFrame and not WorldMapFrame:IsShown() and ToggleWorldMap then pcall(ToggleWorldMap) end
  if WorldMapFrame and WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, mapID) end
end

local function FactionOK(f) return not f or f == ns.player.faction end

-- Fundort eines Listeneintrags: Liste von Punkten { Gebiet, x, y } und eine Beschreibung
local PIN_WHAT = {
  e = { "Eingang", "entrance" }, f = { "Farmgebiet", "farming spot" }, q = { "Queststart", "quest start" },
  v = { "Händler", "vendor" }, r = { "Rare", "rare spawn" }, rv = { "Rezept-Händler", "recipe vendor" },
  t = { "Lehrer", "trainer" }, rd = { "Rezept-Drop", "recipe drop" }, b = { "Boss", "boss" },
}
function ns.PinSpots(it)
  if not it then return nil end
  local p = ns.PINS and ns.PINS[it.id]
  if p then
    local spots = {}
    for i = 2, #p do
      local sp = p[i]
      if sp[4] == "" or sp[4] == ns.player.faction then spots[#spots + 1] = sp end
    end
    if #spots > 0 then
      local w = PIN_WHAT[p[1]] or PIN_WHAT.f
      local what = L(w[1], w[2])
      if spots[1][5] and spots[1][5] ~= "" then what = what .. ": " .. spots[1][5] end
      return spots, what
    end
  end
  local rp = ns.RECIPE_PINS and ns.RECIPE_PINS[it.id]
  if it.k == "craft" and rp then
    local spots = {}
    for i = 2, #rp do if FactionOK(rp[i][4]) then spots[#spots + 1] = rp[i] end end
    if #spots > 0 then
      return spots, rp[1] == "v" and L("Rezept-Händler", "recipe vendor") or L("Rezept: Instanz-Eingang", "recipe: instance entrance")
    end
  end
  local inst = it.i
  if not inst then
    -- Instanz im Fundort-Text suchen
    local src = (it.en or "") .. " " .. (it.n or "")
    for name in pairs(INST) do if src:find(name, 1, true) then inst = name break end end
    if not inst then for name in pairs(INST_ZONE) do if src:find(name, 1, true) then inst = name break end end end
  end
  if inst and INST[inst] then return INST[inst], L("Eingang", "entrance") .. " " .. (ns.InstName and ns.InstName(inst) or inst) end
  if inst and INST_ZONE[inst] then return { { INST_ZONE[inst] } }, ns.InstName and ns.InstName(inst) or inst end
  -- Gebiet im Fundort-Text
  local src = it.en or ""
  if it.k == "craft" and ns.RecipeSource then src = src .. " " .. (ns.RecipeSource(it.id) or "") end
  for z in pairs(ZONE_DE) do
    if src:find(z, 1, true) then return { { z } }, ZoneName(z) end
  end
  return nil
end

function ns.CanPin(it) return ns.PinSpots(it) ~= nil end

-- Alt-Klick: Nadel setzen
function ns.PinItem(it, name)
  local spots, what = ns.PinSpots(it)
  if not spots then
    ns.Print(L("Für dieses Teil kenne ich keinen Ort auf der Karte.", "I don't know a map location for this item."))
    return
  end
  local first = spots[1]
  local mapID = MapID(first[1])
  local title = (name or it.n or "") .. " – " .. what
  local where = ZoneName(first[1]) .. (first[2] and (" " .. first[2] .. ", " .. first[3]) or "")
  if first[2] and mapID then
    local how = SetPin(mapID, first[2], first[3], title)
    if how then
      OpenMap(mapID)
      ns.Print(L("Kartennadel gesetzt: ", "Map pin set: ") .. title .. " · " .. where)
    else
      OpenMap(mapID)
      ns.Print(title .. " · " .. where)
    end
  else
    OpenMap(mapID)
    ns.Print(title .. " · " .. where .. (first[2] and "" or L(" (genaue Stelle unbekannt)", " (exact spot unknown)")))
  end
  if #spots > 1 then
    local t = {}
    for i = 2, math.min(#spots, 5) do
      local s = spots[i]
      t[#t + 1] = ZoneName(s[1]) .. (s[2] and (" " .. s[2] .. ", " .. s[3]) or "")
    end
    ns.Print(L("Weitere Orte: ", "Other spots: ") .. table.concat(t, " · "))
  end
end

-- Kartennadel zu einem Händler oder Gegner (Rezepte-Reiter: Klick auf den Namen)
function ns.NPCZone(id)
  local n = ns.NPC and ns.NPC[id]
  if not n then return "" end
  if ns.IS_DE and n[4] ~= "" then return n[4] end
  if ns.IS_DE and ns.INSTANCE_DE and ns.INSTANCE_DE[n[3]] then return ns.INSTANCE_DE[n[3]] end
  return ZoneName(n[3])
end
function ns.PinNPC(id, what)
  local n = ns.NPC and ns.NPC[id]
  if not n then return end
  local name = (ns.IS_DE and n[2] ~= "" and n[2]) or n[1]
  local title = name .. (what and (" – " .. what) or "")
  local zone, x, y = n[3], n[5], n[6]
  local where = ns.NPCZone(id)
  if INST[zone] then
    local e = INST[zone][1]
    zone, x, y = e[1], e[2], e[3]
    where = where .. L(" (Eingang)", " (entrance)")
  elseif INST_ZONE[zone] then
    zone, x, y = INST_ZONE[zone], nil, nil
  end
  local mapID = zone ~= "" and MapID(zone) or nil
  if x and x > 0 and mapID then
    if SetPin(mapID, x, y, title) then
      OpenMap(mapID)
      ns.Print(L("Kartennadel gesetzt: ", "Map pin set: ") .. title .. " · " .. where .. " " .. x .. ", " .. y)
    else
      OpenMap(mapID)
      ns.Print(title .. " · " .. where .. " " .. x .. ", " .. y)
    end
  elseif mapID then
    OpenMap(mapID)
    ns.Print(title .. " · " .. where .. L(" (genaue Stelle unbekannt)", " (exact spot unknown)"))
  else
    ns.Print(title .. (where ~= "" and (" · " .. where) or "") .. L(" – Ort auf der Karte unbekannt", " – map location unknown"))
  end
end

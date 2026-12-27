------------------------------------------------------------
-- ArmoryForever – Leveln: beste Teile pro Platz fuer eine Stufe, nach Werten.
-- Die Gewichte sind Armorys eigene Einschaetzung je Skillung.
------------------------------------------------------------
local _, ns = ...
local L = ns.L
local InstantF = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetItemStatsF = (C_Item and C_Item.GetItemStats) or GetItemStats

-- Gewichte: Wert eines Punktes (1 % bei crit/hit/dodge/parry/blockPct, dps = Waffen-DPS)
local PHYS  = { str = 1, agi = 0.7, sta = 0.3, ap = 0.5, crit = 14, hit = 14, dps = 7, armor = 0.004 }
local W = {
  WARRIOR = {
    arms = PHYS, fury = PHYS,
    protection = { sta = 1, str = 0.5, agi = 0.6, defense = 1.2, dodge = 12, parry = 12, blockPct = 8, blockValue = 0.3, armor = 0.06, hit = 5, ap = 0.2, dps = 2 },
  },
  PALADIN = {
    holy = { int = 1, heal = 0.55, damageDone = 0.5, mp5 = 1.5, spi = 0.3, sta = 0.15, spellCrit = 10, sp = 0.5 },
    protection = { sta = 1, int = 0.4, sp = 0.7, damageDone = 0.7, defense = 1, armor = 0.05, str = 0.4, agi = 0.4, blockValue = 0.3, blockPct = 6, dodge = 10, dps = 2 },
    retribution = { str = 1, agi = 0.55, crit = 13, hit = 13, int = 0.25, sta = 0.2, ap = 0.45, dps = 7, sp = 0.2, damageDone = 0.2 },
  },
  HUNTER = {
    beastmastery = { agi = 1, ap = 0.4, rap = 0.5, int = 0.3, sta = 0.25, crit = 14, hit = 15, str = 0.05, dps = 1 },
  },
  ROGUE = {
    assassination = { agi = 1, str = 0.55, ap = 0.5, crit = 14, hit = 16, sta = 0.25, dps = 7 },
  },
  PRIEST = {
    discipline = { int = 0.8, spi = 0.6, heal = 0.55, damageDone = 0.5, mp5 = 1.2, sta = 0.15, sp = 0.5 },
    shadow = { damageDone = 1, sp = 1, spShadow = 1, int = 0.4, spi = 0.3, sta = 0.2, spellHit = 10, hit = 4, spellCrit = 6 },
  },
  SHAMAN = {
    elemental = { damageDone = 1, sp = 1, spNature = 1, int = 0.45, spellCrit = 9, spellHit = 10, mp5 = 1, sta = 0.2 },
    enhancement = { str = 1, agi = 0.7, ap = 0.5, crit = 13, hit = 13, int = 0.15, sta = 0.2, dps = 7 },
    restoration = { int = 1, heal = 0.55, damageDone = 0.5, mp5 = 1.6, spi = 0.2, sta = 0.15, sp = 0.5 },
  },
  MAGE = {
    arcane = { damageDone = 1, sp = 1, spArcane = 1, int = 0.5, spi = 0.3, spellCrit = 8, spellHit = 11, sta = 0.2 },
    fire   = { damageDone = 1, sp = 1, spFire = 1, int = 0.45, spi = 0.15, spellCrit = 9, spellHit = 11, sta = 0.2 },
    frost  = { damageDone = 1, sp = 1, spFrost = 1, int = 0.45, spi = 0.15, spellCrit = 7, spellHit = 11, sta = 0.25 },
  },
  WARLOCK = {
    affliction  = { damageDone = 1, sp = 1, spShadow = 1, int = 0.35, sta = 0.45, spi = 0.15, spellHit = 11, spellCrit = 4 },
    demonology  = { damageDone = 1, sp = 1, spShadow = 1, int = 0.35, sta = 0.5, spellHit = 11, spellCrit = 5 },
    destruction = { damageDone = 1, sp = 1, spShadow = 1, spFire = 0.6, int = 0.35, sta = 0.4, spellHit = 11, spellCrit = 9 },
  },
  DRUID = {
    balance = { damageDone = 1, sp = 1, spArcane = 1, spNature = 1, int = 0.5, spi = 0.3, spellCrit = 8, spellHit = 10, sta = 0.2 },
    feral = { agi = 1, str = 1.2, ap = 0.5, sta = 0.6, armor = 0.02, crit = 12, hit = 12, defense = 0.3, dodge = 8 },
    restoration = { int = 0.9, spi = 0.6, heal = 0.55, damageDone = 0.5, mp5 = 1.3, sta = 0.15, sp = 0.5 },
  },
}
W.HUNTER.marksmanship, W.HUNTER.survival = W.HUNTER.beastmastery, W.HUNTER.beastmastery
W.ROGUE.combat, W.ROGUE.subtlety = W.ROGUE.assassination, W.ROGUE.assassination
W.PRIEST.holy = W.PRIEST.discipline

-- beste Ruestungsart je Klasse und ab welcher Stufe
local ARMOR_BEST = {
  WARRIOR = { { 40, 4 }, { 1, 3 } }, PALADIN = { { 40, 4 }, { 1, 3 } },
  HUNTER = { { 40, 3 }, { 1, 2 } }, SHAMAN = { { 40, 3 }, { 1, 2 } },
  ROGUE = { { 1, 2 } }, DRUID = { { 1, 2 } },
}

local SLOTKEY = {
  INVTYPE_HEAD = "HEAD", INVTYPE_NECK = "NECK", INVTYPE_SHOULDER = "SHOULDER", INVTYPE_CLOAK = "BACK",
  INVTYPE_CHEST = "CHEST", INVTYPE_ROBE = "CHEST", INVTYPE_WRIST = "WRIST", INVTYPE_HAND = "HANDS",
  INVTYPE_WAIST = "WAIST", INVTYPE_LEGS = "LEGS", INVTYPE_FEET = "FEET", INVTYPE_FINGER = "FINGER",
  INVTYPE_TRINKET = "TRINKET", INVTYPE_WEAPON = "MAINHAND", INVTYPE_WEAPONMAINHAND = "MAINHAND",
  INVTYPE_2HWEAPON = "TWOHAND", INVTYPE_WEAPONOFFHAND = "OFFHAND", INVTYPE_SHIELD = "OFFHAND",
  INVTYPE_HOLDABLE = "OFFHAND", INVTYPE_RANGED = "RANGED", INVTYPE_RANGEDRIGHT = "RANGED",
  INVTYPE_THROWN = "RANGED", INVTYPE_RELIC = "RELIC",
}
ns.LV_SLOTKEY = SLOTKEY

-- Gegenstands-Infos aus dem Spiel (sofort verfuegbar): Platz, Klasse, Unterklasse
local inst = {}
local function Instant(id)
  local c = inst[id]
  if c == nil then
    local _, _, _, equipLoc, _, classID, subID = InstantF(id)
    c = equipLoc and { loc = equipLoc, cls = classID, sub = subID, key = SLOTKEY[equipLoc] } or false
    inst[id] = c
  end
  return c or nil
end

local function Weights(cls, spec)
  return W[cls] and (W[cls][spec] or select(2, next(W[cls]))) or PHYS
end

--- Wertung eines Werte-Satzes fuer Klasse/Skillung (slotKey fuer Waffen-DPS)
function ns.LevelScore(stats, cls, spec, slotKey, level, info)
  if not stats then return 0 end
  local w = Weights(cls, spec)
  local s = 0
  for k, v in pairs(stats) do
    local wk = w[k]
    if wk and type(v) == "number" then
      if k == "dps" then
        if slotKey == "RANGED" and cls == "HUNTER" then wk = 9
        elseif slotKey == "RANGED" then wk = 0.5
        elseif slotKey == "OFFHAND" and not (cls == "WARRIOR" or cls == "ROGUE" or (cls == "SHAMAN" and spec == "enhancement")) then wk = 0.2 end
      end
      s = s + wk * v
    end
  end
  -- leichtere Ruestung als moeglich: Abzug (ausser Umhang)
  local ab = ARMOR_BEST[cls]
  if ab and info and info.cls == 4 and info.sub and info.sub >= 1 and info.sub <= 4 and slotKey ~= "BACK" then
    local best = 1
    for _, e in ipairs(ab) do if (level or 60) >= e[1] then best = e[2] break end end
    if info.sub < best then s = s * 0.85 end
  end
  return s
end

-- Werte aus dem Spiel (fuer Teile, die nicht in den Leveling-Daten stehen)
local MAP = {
  ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
  ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi", ITEM_MOD_ATTACK_POWER_SHORT = "ap",
  ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap", ITEM_MOD_SPELL_POWER_SHORT = "damageDone",
  ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "damageDone", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal",
  ITEM_MOD_CRIT_RATING_SHORT = "crit", ITEM_MOD_HIT_RATING_SHORT = "hit", ITEM_MOD_SPELL_CRIT_RATING_SHORT = "spellCrit",
  ITEM_MOD_SPELL_HIT_RATING_SHORT = "spellHit", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "defense",
  ITEM_MOD_DODGE_RATING_SHORT = "dodge", ITEM_MOD_PARRY_RATING_SHORT = "parry", ITEM_MOD_BLOCK_RATING_SHORT = "blockPct",
  ITEM_MOD_BLOCK_VALUE_SHORT = "blockValue", ITEM_MOD_POWER_REGEN0_SHORT = "mp5", ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
  RESISTANCE0_NAME = "armor", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
}
local function StatsOf(item)
  local id = ns.ItemID(item)
  if id and ns.LV and ns.LV[id] and next(ns.LV[id][6]) then return ns.LV[id][6], id end
  if not GetItemStatsF or type(item) ~= "string" then return nil, id end
  local ok, raw = pcall(GetItemStatsF, item)
  if not ok or not raw then return nil, id end
  local s = {}
  for k, v in pairs(raw) do local m = MAP[k]; if m then s[m] = (s[m] or 0) + v end end
  -- Wertungen in Prozent umrechnen (10 Trefferwertung = 1 %, 14 kritische Trefferwertung = 1 %);
  -- kleine Werte sind schon Prozent (alte Teile: "+1 % Trefferchance")
  for _, k in ipairs({ "hit", "spellHit" }) do if s[k] and s[k] >= 4 then s[k] = s[k] / 10 end end
  for _, k in ipairs({ "crit", "spellCrit" }) do if s[k] and s[k] >= 4 then s[k] = s[k] / 14 end end
  return s, id
end
ns.LevelStatsOf = StatsOf

--- Wertung eines beliebigen Teils (ID oder Link)
function ns.ItemLevelScore(item, cls, spec, level)
  local stats, id = StatsOf(item)
  if not (stats and id) then return nil end
  local info = Instant(id)
  return ns.LevelScore(stats, cls, spec, info and info.key, level, info)
end

--- Filter-Einstellungen (pro Charakter): Stufe von/bis, Ruestungsarten, Rest
function ns.LevelFilter()
  local db = ns.db
  db.lv = db.lv or {}
  local f = db.lv
  if f.armor == nil then f.armor = { true, true, true, true } end
  if f.other == nil then f.other = true end
  return f
end
function ns.LevelRange()
  local f = ns.LevelFilter()
  local mx = f.max or (UnitLevel("player") or 60)
  local mn = f.min or 1
  if mn > mx then mn = mx end
  return mn, mx
end

local function Lower(s) return s and s:lower() or "" end

--- Teile suchen: keys = Platz-Schluessel (nil = alle Plaetze), query = Suchtext (klein) oder nil.
-- Rueckgabe: Liste { id, score, req, row, key } – beste zuerst, hoechstens limit
function ns.LevelQuery(cls, spec, keys, query, limit)
  local f = ns.LevelFilter()
  local mn, mx = ns.LevelRange()
  local want
  if keys then want = {}; for _, k in ipairs(keys) do want[k] = true end end
  local GII0 = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local IsCached = C_Item and C_Item.IsItemDataCachedByID
  -- nur bereits geladene Teile abfragen (sonst schickt das Spiel tausende Anfragen)
  local function GII(id)
    if IsCached and IsCached(id) then return GII0(id) end
  end
  local out = {}
  for id, r in pairs(ns.LV or {}) do
    local req = r[2]
    local nm, link, q, _, rreq
    if req == 0 then
      nm, link, q, _, rreq = GII(id)
      if rreq then req = math.max(rreq, 1) end
    end
    -- Stufe unbekannt (noch nicht geladen): nur zeigen, wenn der Bereich bei 1 beginnt
    local inRange = (req == 0 and mn <= 1) or (req >= mn and req <= mx)
    if inRange and (query or r[8] == "" or r[8] == ns.player.faction) then
      local info = Instant(id)
      if info and info.key and (not want or want[info.key]) then
        local isArmor = info.cls == 4 and info.sub and info.sub >= 1 and info.sub <= 4 and info.key ~= "BACK"
        local shown = (isArmor and f.armor[info.sub]) or (not isArmor and f.other)
        if shown then
          if query then
            -- Suche: unabhaengig von Klasse und Skillung
            local hay = Lower(r[9]) .. "\n" .. Lower(r[10]) .. "\n" .. Lower(r[4]) .. "\n" .. Lower(r[5]) .. "\n" .. Lower(r[7]) .. "\n" ..
                        Lower(ns.InstName and ns.InstName(r[7]) or "")
            if not nm then nm, link, q = GII(id) end
            if nm then hay = hay .. "\n" .. nm:lower() end
            if r[3] == "craft" and ns.RecipeSource then
              local en, de = ns.RecipeSource(id)
              if en then hay = hay .. "\n" .. Lower(en) .. "\n" .. Lower(de) end
            end
            if hay:find(query, 1, true) then
              out[#out + 1] = { id = id, score = 0, req = req, row = r, key = info.key, q = q or r[1], free = true }
            end
          else
            local ok = ns.CanWear(cls, info.cls, info.sub, info.loc)
            local wearAt = (type(ok) == "number") and ok or 1
            if ok and wearAt <= mx then
              local stats = r[6]
              if not next(stats) then
                if not link then nm, link, q = GII(id) end
                stats = link and ns.LevelStatsOf(link) or stats
              end
              local sc = ns.LevelScore(stats, cls, spec, info.key, mx, info)
              out[#out + 1] = { id = id, score = sc, req = math.max(req, wearAt), row = r, key = info.key }
            end
          end
        end
      end
    end
  end
  if query then
    table.sort(out, function(a, b)
      if a.req ~= b.req then return a.req > b.req end
      if (a.q or 0) ~= (b.q or 0) then return (a.q or 0) > (b.q or 0) end
      return a.id < b.id
    end)
  else
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.id < b.id end)
  end
  local total = #out
  if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
  return out, total
end

--- Tooltip-Zeile beim Leveln: Wertung gegen das angelegte Teil
function ns.LevelTooltip(tt, link)
  if not ns.db or ns.db.tipLevel == false then return end
  local lvl = UnitLevel("player") or 60
  if lvl >= 60 then return end
  local id = ns.ItemID(link)
  local info = id and Instant(id)
  if not (info and info.key) then return end
  local cls, spec = ns.player.class, ns.CurrentSpec()
  local ok = ns.CanWear(cls, info.cls, info.sub, info.loc)
  if not ok then return end
  local sc = ns.ItemLevelScore(link, cls, spec, lvl)
  if not sc or sc <= 0 then return end
  local invs = ns.SLOT_INV[info.key] or {}
  if info.key == "TWOHAND" then invs = { 16 } end
  local eqScore, eqLink
  for _, inv in ipairs(invs) do
    local l = GetInventoryItemLink("player", inv)
    if l then
      local s = ns.ItemLevelScore(l, cls, spec, lvl) or 0
      if not eqScore or s < eqScore then eqScore, eqLink = s, l end
    else
      eqScore = 0
    end
  end
  local txt = L("Leveln: Wertung ", "Leveling: score ") .. math.floor(sc + 0.5)
  if eqScore and eqLink and ns.ItemID(eqLink) == id then
    tt:AddLine(txt .. L(" · angelegt", " · equipped"), 0.6, 0.8, 1)
  elseif eqScore and eqScore > 0 then
    local d = (sc - eqScore) / eqScore * 100
    local c = d > 1 and "|cff7fa87f+" or (d < -1 and "|cffff6060" or "|cfff2f2f2")
    tt:AddLine(txt .. L(" · dein Teil ", " · yours ") .. math.floor(eqScore + 0.5) .. " (" .. c .. math.floor(d + 0.5) .. " %|r)", 0.6, 0.8, 1)
  elseif eqScore == 0 then
    tt:AddLine(txt .. L(" · Platz ist leer", " · slot is empty"), 0.6, 0.8, 1)
  end
end

--- Leveln: bestes Teil fuer Stufe lvl (count Stueck) und das naechste Upgrade in den naechsten 10 Stufen
function ns.LevelPick(cls, spec, keys, lvl, count)
  local f = ns.LevelFilter()
  local want = {}
  for _, k in ipairs(keys) do want[k] = true end
  local now, nxt = {}, {}
  for id, r in pairs(ns.LV or {}) do
    local req = r[2]
    if req > 0 and req <= lvl + 10 and (r[8] == "" or r[8] == ns.player.faction) and next(r[6]) then
      local info = Instant(id)
      if info and info.key and want[info.key] then
        local isArmor = info.cls == 4 and info.sub and info.sub >= 1 and info.sub <= 4 and info.key ~= "BACK"
        -- nur die beste Ruestungsart der Klasse fuer die Stufe des Teils
        local bestHere = 1
        local ab = ARMOR_BEST[cls]
        if ab then for _, e in ipairs(ab) do if math.max(req, 1) >= e[1] then bestHere = e[2] break end end end
        if (isArmor and info.sub == bestHere) or (not isArmor and not (ns.SLAYER and ns.SLAYER[id])) then
          local ok = ns.CanWear(cls, info.cls, info.sub, info.loc)
          local wearAt = (type(ok) == "number") and ok or 1
          local eff = math.max(req, wearAt)
          if ok and eff <= lvl + 10 then
            local sc = ns.LevelScore(r[6], cls, spec, info.key, math.max(eff, lvl), info)
            local e = { id = id, score = sc, req = eff, row = r, key = info.key }
            if eff <= lvl then now[#now + 1] = e else nxt[#nxt + 1] = e end
          end
        end
      end
    end
  end
  table.sort(now, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.id < b.id end)
  for i = #now, (count or 1) + 1, -1 do now[i] = nil end
  local base = now[#now] and now[#now].score or 0
  local best
  for _, e in ipairs(nxt) do
    if e.score > base * 1.08 and (not best or e.req < best.req or (e.req == best.req and e.score > best.score)) then best = e end
  end
  return now, best
end

--- Weitere Teile fuer einen Platz (Reiter Ausruestung): nur die beste Ruestungsart der Klasse,
-- Stufe minLvl bis maxLvl, nach Wertung der Skillung, ohne Teile gegen bestimmte Gegnerarten.
function ns.SlotMore(cls, spec, keys, minLvl, maxLvl, exclude, onlyInst, limit)
  maxLvl = maxLvl or 60
  local want = {}
  for _, k in ipairs(keys) do want[k] = true end
  local GII0 = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local IsCached = C_Item and C_Item.IsItemDataCachedByID
  local best = 1
  local ab = ARMOR_BEST[cls]
  if ab then for _, e in ipairs(ab) do if maxLvl >= e[1] then best = e[2] break end end end
  local out = {}
  for id, r in pairs(ns.LV or {}) do
    if not (exclude and exclude[id]) and not (ns.SLAYER and ns.SLAYER[id]) and (r[8] == "" or r[8] == ns.player.faction)
       and (not onlyInst or r[3] == "raid" or r[3] == "dungeon") then
      local req = r[2]
      local link
      if req == 0 and IsCached and IsCached(id) then
        local _, l, _, _, rreq = GII0(id); link = l
        if rreq then req = rreq end
      end
      if req >= minLvl and req <= maxLvl then
        local info = Instant(id)
        if info and info.key and want[info.key] then
          local isArmor = info.cls == 4 and info.sub and info.sub >= 1 and info.sub <= 4 and info.key ~= "BACK"
          -- beste Ruestungsart fuer die Stufe des Teils (z. B. Paladin: Schwer bis 39, ab 40 Platte)
          local bestHere = best
          if ab then for _, e in ipairs(ab) do if math.max(req, 1) >= e[1] then bestHere = e[2] break end end end
          if (not isArmor or info.sub == bestHere) and ns.CanWear(cls, info.cls, info.sub, info.loc) then
            local stats = r[6]
            if not next(stats) and link then stats = ns.LevelStatsOf(link) or stats end
            if not next(stats) and not link and r[2] >= minLvl and ns.RequestItem then ns.RequestItem(id) end
            local sc = ns.LevelScore(stats, cls, spec, info.key, maxLvl, info)
            if sc > 0 then out[#out + 1] = { id = id, score = sc, req = req, row = r, key = info.key } end
          end
        end
      end
    end
  end
  table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.id < b.id end)
  local total = #out
  if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
  return out, total
end

--- Beste Teile je Platz-Schluessel bis zu einer Stufe, in einem Durchgang (Ausruestung-Reiter).
-- Rueckgabe: { [key] = { { id, score, req, row, key }, ... } } – je Schluessel beste zuerst, hoechstens n
function ns.TopByKey(cls, spec, maxLvl, onlyInst, n)
  maxLvl = maxLvl or 60
  n = n or 8
  local GII0 = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local IsCached = C_Item and C_Item.IsItemDataCachedByID
  local ab = ARMOR_BEST[cls]
  local out = {}
  for id, r in pairs(ns.LV or {}) do
    if not (ns.SLAYER and ns.SLAYER[id]) and (r[8] == "" or r[8] == ns.player.faction)
       and (not onlyInst or r[3] == "raid" or r[3] == "dungeon") then
      local req = r[2]
      local link
      if req == 0 and IsCached and IsCached(id) then
        local _, l, _, _, rreq = GII0(id); link = l
        if rreq then req = rreq end
      end
      if req <= maxLvl then
        local info = Instant(id)
        if info and info.key then
          local isArmor = info.cls == 4 and info.sub and info.sub >= 1 and info.sub <= 4 and info.key ~= "BACK"
          local bestHere = 1
          if ab then for _, e in ipairs(ab) do if math.max(req, 1) >= e[1] then bestHere = e[2] break end end end
          if (not isArmor or info.sub == bestHere) and ns.CanWear(cls, info.cls, info.sub, info.loc) then
            local stats = r[6]
            if not next(stats) and link then stats = ns.LevelStatsOf(link) or stats end
            if not next(stats) and not link and ns.RequestItem then ns.RequestItem(id) end
            local sc = ns.LevelScore(stats, cls, spec, info.key, maxLvl, info)
            if sc > 0 then
              local t = out[info.key]
              if not t then t = {}; out[info.key] = t end
              if #t < n or sc > t[#t].score or (sc == t[#t].score and id < t[#t].id) then
                local e = { id = id, score = sc, req = req, row = r, key = info.key }
                local pos = #t + 1
                while pos > 1 and (t[pos - 1].score < sc or (t[pos - 1].score == sc and t[pos - 1].id > id)) do pos = pos - 1 end
                table.insert(t, pos, e)
                if #t > n then t[#t] = nil end
              end
            end
          end
        end
      end
    end
  end
  return out
end

--- Verzauberungen: Punkte fuer eine Skillung (Waffenschaden wird in Waffen-DPS umgerechnet)
function ns.EnchantScore(stats, cls, spec, key)
  local s2 = {}
  for k, v in pairs(stats) do
    if k == "wdmg" then
      local speed = (key == "TWOHAND") and 3.3 or ((key == "RANGED") and 2.8 or 2.6)
      s2.dps = (s2.dps or 0) + v / speed
    elseif k == "spHoly" then
      local w = Weights(cls, spec)
      if cls == "PALADIN" then s2.sp = (s2.sp or 0) + v * ((w.sp or 0) > 0 and 1 or 0) end
    else
      s2[k] = (s2[k] or 0) + v
    end
  end
  return ns.LevelScore(s2, cls, spec, key, 60, nil)
end

--- beste Verzauberungen fuer Platz-Schluessel (Liste), die man bis zu einer Stufe etwa bekommen kann
-- (Rezept-Skill hoechstens Stufe x 5). Rueckgabe: { { row, score }, ... } beste zuerst
function ns.BestEnchants(cls, spec, keys, lvl, n)
  local want = {}
  for _, k in ipairs(keys) do want[k] = true end
  local maxSkill = math.max(1, (lvl or 60) * 5)
  local best = {}
  for _, r in ipairs(ns.ENCH or {}) do
    if want[r[1]] and r[5] <= maxSkill then
      local sc = ns.EnchantScore(r[7], cls, spec, r[1])
      if sc > 0 and (not best[r[2]] or best[r[2]].score < sc) then best[r[2]] = { row = r, score = sc } end
    end
  end
  local out = {}
  for _, e in pairs(best) do out[#out + 1] = e end
  table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.row[2] < b.row[2] end)
  for i = #out, (n or 3) + 1, -1 do out[i] = nil end
  return out
end

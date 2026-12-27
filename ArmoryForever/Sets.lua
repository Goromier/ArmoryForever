------------------------------------------------------------
-- ArmoryForever – Sets: welche Set-Teile auf den Listen einer Klasse stehen,
-- welche du schon hast und welche Boni das Set gibt. Name, Teile und Boni liest
-- das Addon aus dem Tooltip des Spiels (damit stimmen sie auch auf Deutsch).
------------------------------------------------------------
local _, ns = ...
local L = ns.L
local GetItemInfoF = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function Pattern(fmt)
  if not fmt then return nil end
  fmt = fmt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  fmt = fmt:gsub("([%(%)%.%[%]%+%-%*%?%^%$])", "%%%1")
  fmt = fmt:gsub("%%%d%$s", "(.+)"):gsub("%%%d%$d", "(%%d+)")
  fmt = fmt:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. fmt .. "$"
end
local P_NAME = Pattern(ITEM_SET_NAME or "%s (%d/%d)")
local P_BONUS = Pattern(ITEM_SET_BONUS or "Set: %s")
local P_BONUS_GRAY = Pattern(ITEM_SET_BONUS_GRAY or "(%d) Set: %s")

-- Tooltip-Zeilen eines Gegenstands
local scan
local function TipLines(id)
  local out = {}
  if C_TooltipInfo and C_TooltipInfo.GetItemByID then
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if ok and data and data.lines then
      for _, l in ipairs(data.lines) do out[#out + 1] = l.leftText or "" end
      return out
    end
  end
  if not scan then
    scan = CreateFrame("GameTooltip", "ArmoryForeverScanTip", nil, "GameTooltipTemplate")
  end
  scan:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
  scan:ClearLines()
  scan:SetItemByID(id)
  for i = 1, (scan:NumLines() or 0) do
    local fs = _G["ArmoryForeverScanTipTextLeft" .. i]
    out[#out + 1] = fs and fs:GetText() or ""
  end
  scan:Hide()
  return out
end

-- Set-Infos aus dem Tooltip: name, have, total, pieces{name}, bonuses{ {n, text} }
local cache, tries = {}, {}
local function SetInfo(id)
  if cache[id] then return cache[id] end
  if (tries[id] or 0) >= 6 then return nil end
  local lines = TipLines(id)
  if #lines == 0 then return nil end      -- noch nicht geladen
  -- "Frage Gegenstandsinformationen ab": Spiel laedt noch, spaeter nochmal (zaehlt nicht als Versuch)
  local first = (lines[1] or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  if #lines <= 2 or (RETRIEVING_ITEM_INFO and first == RETRIEVING_ITEM_INFO) then
    if ns.RequestItem then ns.RequestItem(id) end
    return nil, true
  end
  tries[id] = (tries[id] or 0) + 1
  local info
  for i, t in ipairs(lines) do
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if not info then
      local name, have, total = t:match(P_NAME)
      if not name then name, have, total = t:match("^(.-)%s*%((%d+)/(%d+)%)$") end
      if name and tonumber(total) and tonumber(total) > 1 then
        info = { name = strtrim and strtrim(name) or name, have = tonumber(have), total = tonumber(total), pieces = {}, bonuses = {} }
      end
    else
      local n, txt = t:match(P_BONUS_GRAY)
      if not n then n, txt = t:match("^%((%d+)%)%s*[^:]*:%s*(.+)$") end
      if n then
        info.bonuses[#info.bonuses + 1] = { n = tonumber(n), text = txt }
      else
        local b = t:match(P_BONUS)
        if b then
          info.bonuses[#info.bonuses + 1] = { n = nil, text = b }
        elseif #info.bonuses == 0 and t:match("%S") then
          info.pieces[#info.pieces + 1] = (t:gsub("^%s+", ""))
        elseif #info.bonuses > 0 then
          break
        end
      end
    end
  end
  -- aktive Boni stehen ohne Zahl im Tooltip
  if info then
    for _, b in ipairs(info.bonuses) do b.active = (b.n == nil) end
  end
  if info then cache[id] = info end
  return info
end

-- Set-Namen des Spiels je Set-ID (Beutejournal, wenn der Client es hat)
local setNames
local function GameSetName(sid)
  if not sid then return nil end
  if not setNames then
    setNames = {}
    local LJ = C_LootJournal
    if LJ and LJ.GetItemSets then
      local function add(list)
        if type(list) ~= "table" then return end
        for _, e in ipairs(list) do
          if type(e) == "table" and e.setID and e.name then setNames[e.setID] = e.name end
        end
      end
      pcall(function() add(LJ.GetItemSets()) end)
      for c = 1, 11 do pcall(function() add(LJ.GetItemSets(c)) end) end
    end
  end
  return setNames[sid]
end

-- Set-ID des Spiels (wenn das Spiel sie liefert)
local function SetID(id)
  local ok, r = pcall(function() return { GetItemInfoF(id) } end)
  if not ok or not r or #r == 0 then return nil end
  local sid = tonumber(r[16])
  if sid and sid > 0 then return sid end
  return nil
end

-- Zauberbeschreibung eines Set-Bonus in der Sprache des Spiels
local spTries = {}
local function SpellDesc(sp)
  local SpellDescF = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
  if SpellDescF then
    local ok, d = pcall(SpellDescF, sp)
    if ok and type(d) == "string" and d:match("%S") then
      d = d:gsub("\r?\n+", " "):gsub("%s+", " ")
      return strtrim and strtrim(d) or d, false
    end
  end
  spTries[sp] = (spTries[sp] or 0) + 1
  if spTries[sp] > 8 then return nil, false end
  if C_Spell and C_Spell.RequestLoadSpellData then
    pcall(C_Spell.RequestLoadSpellData, sp)
  elseif Spell and Spell.CreateFromSpellID then
    pcall(function() local o = Spell:CreateFromSpellID(sp); if o and o.ContinueOnSpellLoad then o:ContinueOnSpellLoad(function() end) end end)
  end
  return nil, true
end
ns.SetSpellDesc = SpellDesc

--- Alle Sets einer Klasse (feste Set-Daten), Teile von den Listen bevorzugt.
-- Rueckgabe: Liste { name, total, bonuses = { {n, text} }, items = { { it, specs } }, onList }, pending
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
-- Kennzeichnungen (BiS, Pre-Raid, Alternative) gelten nur fuer die gezeigte Skillung. Steht ein Teil nur
-- auf der Liste einer anderen Skillung, bleibt der Fundort, die Kennzeichnung faellt weg.
local function ListEntries(cls, spec)
  local byId = {}
  local B = ns.BIS[cls]
  if not B then return byId end
  for _, s in ipairs(ns.SPECS[cls] or {}) do
    local sl = B[s[1]]
    if sl then
      for _, it in ipairs(sl.items) do
        local e = byId[it.id]
        if not e then
          e = { it = { s = it.s, id = it.id, n = it.n, k = it.k, en = it.en, de = it.de, i = it.i, f = it.f }, specs = {} }
          byId[it.id] = e
        end
        e.specs[s[1]] = true
        if s[1] == spec and not e.mine and ns.FactionOK(it.f) then e.it = it; e.mine = true end
      end
    end
  end
  return byId
end
local function LooseIt(id, slot)
  local r = ns.LV and ns.LV[id]
  local it = { s = slot, id = id, n = r and r[9] or ("#" .. id), k = "drop", en = "Source not known yet", de = "Fundort noch unbekannt" }
  if r then
    it.k = r[3]; it.en = r[4]; it.de = r[5]; it.i = (r[7] ~= "" and r[7]) or nil
  end
  return it
end
local InstantF = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local CachedF = C_Item and C_Item.IsItemDataCachedByID
local function Exists(id)
  if not InstantF then return true end
  local ok, r = pcall(InstantF, id)
  return ok and r ~= nil
end
local function Cached(id)
  if CachedF then
    local ok, c = pcall(CachedF, id)
    if ok then return c end
  end
  return GetItemInfoF(id) ~= nil
end
-- Kurzform der festen Boni auf Deutsch (nur wenn das Spiel den Tooltip noch nicht geliefert hat)
local STAT_DE = {
  { "ArcaneRes", "Arkanwiderstand" }, { "FireRes", "Feuerwiderstand" }, { "FrostRes", "Frostwiderstand" },
  { "NatureRes", "Naturwiderstand" }, { "ShadowRes", "Schattenwiderstand" }, { "BlockVal", "Blockwert" },
  { "SpellDmg", "Zauberschaden" }, { "Healing", "Heilung" }, { "Mp5", "Mana alle 5 Sek." }, { "Hp5", "Leben alle 5 Sek." },
  { "SP", "Zaubermacht" }, { "AP", "Angriffskraft" }, { "RAP", "Distanzangriffskraft" }, { "Spi", "Willenskraft" },
  { "Sta", "Ausdauer" }, { "Str", "Stärke" }, { "Agi", "Beweglichkeit" }, { "Int", "Intelligenz" }, { "Def", "Verteidigung" },
  { "Armor", "Rüstung" }, { "Crit", "kritische Treffer" }, { "Hit", "Trefferchance" }, { "Block", "Blocken" },
  { "Dodge", "Ausweichen" }, { "Parry", "Parieren" }, { "Hp", "Leben" }, { "Mana", "Mana" },
}
local STAT_EN = {
  ArcaneRes = "Arcane Resistance", FireRes = "Fire Resistance", FrostRes = "Frost Resistance", NatureRes = "Nature Resistance",
  ShadowRes = "Shadow Resistance", BlockVal = "Block Value", SpellDmg = "Spell Damage", Healing = "Healing", Mp5 = "Mana per 5 sec",
  Hp5 = "Health per 5 sec", SP = "Spell Power", AP = "Attack Power", RAP = "Ranged Attack Power", Spi = "Spirit", Sta = "Stamina",
  Str = "Strength", Agi = "Agility", Int = "Intellect", Def = "Defense", Armor = "Armor", Crit = "Crit", Hit = "Hit", Block = "Block",
  Dodge = "Dodge", Parry = "Parry", Hp = "Health", Mana = "Mana",
}
local DE_OF = {}
for _, p in ipairs(STAT_DE) do DE_OF[p[1]] = p[2] end
local function BonusText(t)
  local out = {}
  for num, key in t:gmatch("([%+%-]?[%d%.]+%%?)%s+(%a+)") do
    local nm = ns.IS_DE and DE_OF[key] or STAT_EN[key] or key
    out[#out + 1] = num .. " " .. nm
  end
  if #out == 0 then return t end
  return table.concat(out, ", ")
end

-- beste Ruestungsart einer Klasse fuer die Stufe des Sets (Platte/Schwer ab Stufe 40)
local ARMOR_HI = { WARRIOR = { 3, 4 }, PALADIN = { 3, 4 }, HUNTER = { 2, 3 }, SHAMAN = { 2, 3 },
  ROGUE = { 2, 2 }, DRUID = { 2, 2 }, PRIEST = { 1, 1 }, MAGE = { 1, 1 }, WARLOCK = { 1, 1 } }
local ROLE_P = { WARRIOR = true, ROGUE = true, HUNTER = true }   -- keine Zauber-Sets
local ROLE_C = { MAGE = true, WARLOCK = true, PRIEST = true }     -- keine Nahkampf-Sets
local function ArmorFor(cls, ilvl)
  local a = ARMOR_HI[cls]
  if not a then return 0 end
  return (ilvl or 60) >= 45 and a[2] or a[1]
end

function ns.ClassSets(cls, spec)
  local list, pending = {}, false
  local bit = CLASS_BIT[cls] or 0
  local onList = ListEntries(cls, spec)
  for _, st in ipairs(ns.SETS or {}) do
    local mask = st[2]
    local arm = st[6] or 0
    local fits = (arm == 0) or (arm == ArmorFor(cls, st[3] or 60))
    local role = st[7] or ""
    if arm == 0 and mask == 0 or arm == 0 and role ~= "" then
      if role == "p" and ROLE_C[cls] then fits = false end
      if role == "c" and ROLE_P[cls] then fits = false end
    end
    if fits and (mask == 0 or (bit > 0 and (mask % (bit * 2)) >= bit)) then
      local set = { name = st[1], level = st[3], items = {}, bonuses = {}, onList = 0, bis = 0, own = (mask ~= 0) }
      local parts = st[4]
      local info, sid
      for j = 1, #parts, 2 do
        local id, slot = parts[j], parts[j + 1]
        if Exists(id) then
          local e = onList[id]
          if not e then e = { it = LooseIt(id, slot), specs = {} } end
          if e.mine then
            set.onList = set.onList + 1
            if e.it.bis and not e.it.alt then set.bis = set.bis + 1 end
          end
          set.items[#set.items + 1] = e
          if not info or not sid then
            if Cached(id) then
              sid = sid or SetID(id)
              if not info then
                local ok, r, loading = pcall(SetInfo, id)
                if ok and r then info = r elseif ok and loading then pending = true end
              end
            else
              pending = true; ns.RequestItem(id)
            end
          end
        end
      end
      set.total = #set.items
      sid = sid or (ns.SET_ID and ns.SET_ID[st[1]])
      if info and info.name and info.name ~= "" then set.name = info.name
      else
        local gn = GameSetName(sid)
        if gn then set.name = gn end
      end
      local spells = sid and ns.SET_SPELLS and ns.SET_SPELLS[sid]
      -- feste Kurzform je Teile-Zahl (nur Werte-Boni)
      local fixed = {}
      local bo = st[5]
      for j = 1, #bo, 2 do fixed[bo[j]] = BonusText(bo[j + 1]) end
      if spells and #spells > 0 then
        -- Tooltip-Boni den Schwellen zuordnen (aktive Boni stehen dort ohne Zahl)
        local tipBy = {}
        if info then
          local nums = {}
          for j = 1, #spells, 2 do nums[#nums + 1] = spells[j] end
          local exact = (#info.bonuses == #nums)
          for k, b in ipairs(info.bonuses) do
            local n = b.n or (exact and nums[k]) or nil
            if n then tipBy[n] = tipBy[n] or {}; table.insert(tipBy[n], b.text) end
          end
        end
        local used, per = {}, {}
        for j = 1, #spells, 2 do per[spells[j]] = (per[spells[j]] or 0) + 1 end
        for j = 1, #spells, 2 do
          local n, sp = spells[j], spells[j + 1]
          local text, wait = SpellDesc(sp)
          if not text then
            used[n] = (used[n] or 0) + 1
            local tb = tipBy[n]
            text = tb and tb[used[n]]
          end
          if not text and ns.IS_DE and per[n] == 1 then text = fixed[n] end
          if not text then text = ns.SET_SPELL_EN and ns.SET_SPELL_EN[sp] end
          if not text and per[n] == 1 then text = fixed[n] end
          if wait and not (tipBy[n]) then pending = true end
          if text then set.bonuses[#set.bonuses + 1] = { n = n, text = text } end
        end
      elseif info then
        for _, b in ipairs(info.bonuses) do set.bonuses[#set.bonuses + 1] = { n = b.n, text = b.text } end
      end
      if #set.bonuses == 0 then
        for j = 1, #bo, 2 do set.bonuses[#set.bonuses + 1] = { n = bo[j], text = BonusText(bo[j + 1]) } end
      end
      if set.total >= 2 then list[#list + 1] = set end
    end
  end
  -- Klassen-Sets zuerst, darin die mit den meisten absoluten BiS-Teilen der Skillung,
  -- dann Sets von ihrer BiS-Liste, dann nach Gegenstandsstufe
  table.sort(list, function(a, b)
    if a.own ~= b.own then return a.own end
    if a.bis ~= b.bis then return a.bis > b.bis end
    if (a.onList > 0) ~= (b.onList > 0) then return a.onList > 0 end
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
  end)
  return list, pending
end

function ns.ClearSetCache() wipe(cache); wipe(tries); wipe(spTries) end

-- Hilfe bei Problemen: /afset <Gegenstands-ID> zeigt, was der Tooltip zum Set liefert
SLASH_ARMORYFORESET1 = "/afset"
function ns.SetTest(msg)
  local id = tonumber((msg or ""):match("(%d+)"))
  if not id then print("/armory settest <ID>") return end
  local lines = TipLines(id)
  print("ArmoryForever Set-Test " .. id .. ": " .. #lines .. " Zeilen, Set-ID " .. tostring(SetID(id)))
  for i, t in ipairs(lines) do print(i .. ": " .. t) end
  wipe(cache); wipe(tries)
  local info, loading = SetInfo(id)
  print("Erkannt: " .. (info and (info.name .. ", " .. #info.bonuses .. " Boni") or (loading and "Spiel lädt den Gegenstand noch – Befehl in ein paar Sekunden nochmal eingeben" or "nichts")))
  if info then ns.UpdateWindow(true) end
end
SlashCmdList.ARMORYFORESET = function(msg) ns.SetTest(msg) end

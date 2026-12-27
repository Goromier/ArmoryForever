------------------------------------------------------------
-- ArmoryForever 1.1.1 – Goromier (Addon Schmiede Forever)
-- Bewertet Ausruestung fuer deine Klasse und Skillung:
--  * Tooltip: BiS-Hinweis (deine Skillung, andere Skillungen, auf Wunsch alle Klassen)
--    und ein Urteil: Behalten / Upgrade / Spaeter / Weg damit – mit Grund
--  * Taschen: kleine Markierungen (Stern = BiS, Pfeil = Upgrade, ! = Quest, Haken = behalten, Uhr = spaeter, Muenze = weg)
--  * Fenster: BiS-Listen aller Klassen und Skillungen mit Haken, Taschen-Check
-- Befehl: /armory (auch /bis)
------------------------------------------------------------
local ADDON, ns = ...
ns.VERSION = "1.1.1"

local CLIENT_DE = (GetLocale() == "deDE")
ns.IS_DE = CLIENT_DE
local function L(de, en) return ns.IS_DE and de or en end
ns.L = L
function ns.AddonName() return "ArmoryForever" end
function ns.Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. ns.AddonName() .. ":|r " .. msg) end

local DEFAULTS = {
  lang = "auto",
  tooltip = true,          -- Urteil + BiS im Tooltip
  tipOtherSpecs = true,    -- BiS fuer andere Skillungen der eigenen Klasse
  tipAllClasses = false,   -- BiS fuer andere Klassen
  bagMarks = true,         -- Markierungen in den Taschen
  bagToss = true,          -- auch "weg damit" markieren
  minimap = true,
  wishTracker = true,      -- Wunschliste am Bildschirm
  tipTwinks = true,        -- im Tooltip: BiS fuer deine anderen Charaktere
  tipLevel = true,         -- im Tooltip beim Leveln: Wertung gegen dein Teil
  spec = {},               -- [Klasse] = Skillung (pro Charakter gespeichert)
}

------------------------------------------------------------
-- Klassen und Skillungen
------------------------------------------------------------
-- role: phys = Nahkampf/Fernkampf, caster, heal, tank, hybrid (alles erlaubt)
ns.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
ns.CLASS_NAME = {
  WARRIOR = { "Krieger", "Warrior" }, PALADIN = { "Paladin", "Paladin" }, HUNTER = { "Jäger", "Hunter" },
  ROGUE = { "Schurke", "Rogue" }, PRIEST = { "Priester", "Priest" }, SHAMAN = { "Schamane", "Shaman" },
  MAGE = { "Magier", "Mage" }, WARLOCK = { "Hexenmeister", "Warlock" }, DRUID = { "Druide", "Druid" },
}
ns.SPECS = {
  WARRIOR = { { "arms", "Waffen", "Arms", "phys" }, { "fury", "Furor", "Fury", "phys" }, { "protection", "Schutz", "Protection", "tank" } },
  PALADIN = { { "holy", "Heilig", "Holy", "heal" }, { "protection", "Schutz", "Protection", "hybrid" }, { "retribution", "Vergeltung", "Retribution", "hybrid" } },
  HUNTER  = { { "beastmastery", "Tierherrschaft", "Beast Mastery", "hunter" }, { "marksmanship", "Treffsicherheit", "Marksmanship", "hunter" }, { "survival", "Überleben", "Survival", "hunter" } },
  ROGUE   = { { "assassination", "Meucheln", "Assassination", "phys" }, { "combat", "Kampf", "Combat", "phys" }, { "subtlety", "Täuschung", "Subtlety", "phys" } },
  PRIEST  = { { "discipline", "Disziplin", "Discipline", "heal" }, { "holy", "Heilig", "Holy", "heal" }, { "shadow", "Schatten", "Shadow", "caster" } },
  SHAMAN  = { { "elemental", "Elementar", "Elemental", "caster" }, { "enhancement", "Verstärkung", "Enhancement", "phys" }, { "restoration", "Wiederherstellung", "Restoration", "heal" } },
  MAGE    = { { "arcane", "Arkan", "Arcane", "caster" }, { "fire", "Feuer", "Fire", "caster" }, { "frost", "Frost", "Frost", "caster" } },
  WARLOCK = { { "affliction", "Gebrechen", "Affliction", "caster" }, { "demonology", "Dämonologie", "Demonology", "caster" }, { "destruction", "Zerstörung", "Destruction", "caster" } },
  DRUID   = { { "balance", "Gleichgewicht", "Balance", "caster" }, { "feral", "Wilder Kampf", "Feral", "phys" }, { "restoration", "Wiederherstellung", "Restoration", "heal" } },
}
function ns.ClassName(cls) local n = ns.CLASS_NAME[cls]; return n and L(n[1], n[2]) or cls end
function ns.SpecInfo(cls, key)
  for _, s in ipairs(ns.SPECS[cls] or {}) do if s[1] == key then return s end end
end
function ns.SpecName(cls, key) local s = ns.SpecInfo(cls, key); return s and L(s[2], s[3]) or key end
function ns.ClassColor(cls)
  local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[cls]
  if c then return c.colorStr or string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
  return "ffffffff"
end
function ns.ClassSpecText(cls, key)
  return "|c" .. ns.ClassColor(cls) .. ns.SpecName(cls, key) .. "-" .. ns.ClassName(cls) .. "|r"
end

ns.SLOT_NAME = {
  HEAD = { "Kopf", "Head" }, NECK = { "Hals", "Neck" }, SHOULDER = { "Schulter", "Shoulder" }, BACK = { "Rücken", "Back" },
  CHEST = { "Brust", "Chest" }, WRIST = { "Handgelenk", "Wrist" }, HANDS = { "Hände", "Hands" }, WAIST = { "Taille", "Waist" },
  LEGS = { "Beine", "Legs" }, FEET = { "Füße", "Feet" }, FINGER = { "Ring", "Ring" }, TRINKET = { "Schmuck", "Trinket" },
  MAINHAND = { "Waffenhand", "Main hand" }, TWOHAND = { "Zweihand", "Two-hand" }, OFFHAND = { "Schildhand", "Off hand" },
  RANGED = { "Distanz", "Ranged" }, RELIC = { "Relikt", "Relic" },
}
function ns.SlotName(s) local n = ns.SLOT_NAME[s]; return n and L(n[1], n[2]) or s end
-- BiS-Platz -> Ausruestungsplaetze des Charakters
ns.SLOT_INV = {
  HEAD = { 1 }, NECK = { 2 }, SHOULDER = { 3 }, BACK = { 15 }, CHEST = { 5 }, WRIST = { 9 }, HANDS = { 10 },
  WAIST = { 6 }, LEGS = { 7 }, FEET = { 8 }, FINGER = { 11, 12 }, TRINKET = { 13, 14 },
  MAINHAND = { 16 }, TWOHAND = { 16 }, OFFHAND = { 17 }, RANGED = { 18 }, RELIC = { 18 },
}
-- equipLoc des Spiels -> Ausruestungsplaetze
local EQUIPLOC_INV = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 }, INVTYPE_WEAPON = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
  INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
  INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
ns.EQUIPLOC_INV = EQUIPLOC_INV

------------------------------------------------------------
-- Wer darf was tragen (Klassen-Faehigkeiten wie im Original-Classic)
------------------------------------------------------------
local ALL = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1, DRUID = 1 }
local function Set(...) local t = {}; for i = 1, select("#", ...) do t[select(i, ...)] = 1 end; return t end
-- Ruestung: Unterklasse -> Klassen (Wert = ab Stufe)
local ARMOR = {
  [0] = ALL, [1] = ALL,
  [2] = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "SHAMAN", "DRUID"),
  [3] = { WARRIOR = 1, PALADIN = 1, HUNTER = 40, SHAMAN = 40 },
  [4] = { WARRIOR = 40, PALADIN = 40 },
  [6] = Set("WARRIOR", "PALADIN", "SHAMAN"),
  [7] = Set("PALADIN"), [8] = Set("DRUID"), [9] = Set("SHAMAN"),
}
local WEAPON = {
  [0] = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "SHAMAN"),
  [1] = Set("WARRIOR", "PALADIN", "HUNTER", "SHAMAN"),
  [2] = Set("WARRIOR", "HUNTER", "ROGUE"), [3] = Set("WARRIOR", "HUNTER", "ROGUE"),
  [4] = Set("WARRIOR", "PALADIN", "ROGUE", "PRIEST", "SHAMAN", "DRUID"),
  [5] = Set("WARRIOR", "PALADIN", "SHAMAN", "DRUID"),
  [6] = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, DRUID = 20 },
  [7] = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "MAGE", "WARLOCK"),
  [8] = Set("WARRIOR", "PALADIN", "HUNTER"),
  [10] = Set("WARRIOR", "HUNTER", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"),
  [13] = Set("WARRIOR", "HUNTER", "ROGUE", "SHAMAN", "DRUID"),
  [14] = ALL, [20] = ALL,
  [15] = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"),
  [16] = Set("WARRIOR", "HUNTER", "ROGUE"), [18] = Set("WARRIOR", "HUNTER", "ROGUE"),
  [19] = Set("PRIEST", "MAGE", "WARLOCK"),
}
--- Darf die Klasse den Gegenstand tragen? -> true | false | Stufe (ab wann)
function ns.CanWear(cls, classID, subID, equipLoc)
  if equipLoc == "INVTYPE_CLOAK" then return true end
  local t = (classID == 4 and ARMOR[subID]) or (classID == 2 and WEAPON[subID])
  if not t then return true end
  local lvl = t[cls]
  if not lvl then return false end
  return lvl
end

------------------------------------------------------------
-- Daten-Index: Item-ID -> Liste { cls, spec, slot, alt, fill, f }
------------------------------------------------------------
ns.INDEX = {}
local function BuildIndex()
  wipe(ns.INDEX)
  for cls, specs in pairs(ns.BIS) do
    for spec, list in pairs(specs) do
      local rank = {}
      for _, it in ipairs(list.items) do
        -- Waffenhand und Zweihand teilen sich einen Platz: eine gemeinsame Rangfolge
        local g = (it.s == "TWOHAND") and "MAINHAND" or it.s
        if not it.f or it.f == ns.player.faction then rank[g] = (rank[g] or 0) + 1 end
        local t = ns.INDEX[it.id]
        if not t then t = {}; ns.INDEX[it.id] = t end
        t[#t + 1] = { cls = cls, spec = spec, slot = it.s, bis = it.bis, pre = it.pre, alt = it.alt, fill = it.fill, f = it.f, rank = rank[(it.s == "TWOHAND") and "MAINHAND" or it.s] or 0 }
      end
    end
  end
end

------------------------------------------------------------
-- Spieler, Skillung
------------------------------------------------------------
ns.player = {}
local function FactionOK(f) return not f or f == ns.player.faction end
ns.FactionOK = FactionOK

-- Skillung aus den Talentpunkten (falls das Spiel sie liefert), sonst gespeicherte Wahl
local function DetectSpec()
  local cls = ns.player.class
  local specs = ns.SPECS[cls]
  if not specs or not GetNumTalentTabs then return nil end
  local ok, n = pcall(GetNumTalentTabs)
  if not ok or not n or n < 1 then return nil end
  local best, bestPts = nil, 0
  for i = 1, math.min(n, 3) do
    local r = { pcall(GetTalentTabInfo, i) }
    if r[1] then
      -- Classic: name, icon, pointsSpent, file  |  spaeter: id, name, desc, icon, pointsSpent
      local pts = (type(r[4]) == "number" and r[4]) or (type(r[6]) == "number" and r[6]) or 0
      if pts > bestPts then best, bestPts = specs[i] and specs[i][1], pts end
    end
  end
  return best
end

function ns.CurrentSpec()
  local cls = ns.player.class
  local db = ns.db
  if db and db.spec[cls] and ns.SpecInfo(cls, db.spec[cls]) then return db.spec[cls], false end
  local auto = DetectSpec()
  if auto then return auto, true end
  local first = ns.SPECS[cls] and ns.SPECS[cls][1]
  return first and first[1], true
end
function ns.SetSpec(key)
  if key == "auto" then ns.db.spec[ns.player.class] = nil
  elseif ns.SpecInfo(ns.player.class, key) then ns.db.spec[ns.player.class] = key end
  if ns.TwinkSave then ns.TwinkSave() end
  ns.Refresh()
end
function ns.SpecIsAuto() return not (ns.db and ns.db.spec[ns.player.class]) end

------------------------------------------------------------
-- Gegenstands-Infos
------------------------------------------------------------
local GetItemInfoF = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstantF = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
function ns.ItemInfo(item) return GetItemInfoF(item) end
function ns.RequestItem(id)
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
function ns.ItemID(link)
  if type(link) == "number" then return link end
  if not link then return nil end
  local id = link:match("item:(%d+)")
  return id and tonumber(id)
end
function ns.ItemLevel(link)
  if not link then return 0 end
  if C_Item and C_Item.GetDetailedItemLevelInfo then
    local ok, lvl = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if ok and lvl and lvl > 0 then return lvl end
  elseif GetDetailedItemLevelInfo then
    local ok, lvl = pcall(GetDetailedItemLevelInfo, link)
    if ok and lvl and lvl > 0 then return lvl end
  end
  local _, _, _, lvl = GetItemInfoF(link)
  return lvl or 0
end
local function IsEquippedID(id)
  for inv = 1, 19 do
    if GetInventoryItemID("player", inv) == id then return inv end
  end
end
ns.IsEquippedID = IsEquippedID
-- Neue Clients (auch WoW Forever) haben GetItemCount nur noch unter C_Item
local ItemCountF = (C_Item and C_Item.GetItemCount) or GetItemCount
function ns.CountOwned(id)
  if not ItemCountF then return 0, 0 end
  local ok, bags = pcall(ItemCountF, id)
  bags = ok and bags or 0
  local ok2, all = pcall(ItemCountF, id, true)
  all = ok2 and all or bags
  return bags, all
end

-- Fehler einmal im Chat melden, statt die ganze Liste abbrechen zu lassen
local reported = {}
function ns.ReportError(where, err)
  local key = where .. tostring(err)
  if reported[key] then return end
  reported[key] = true
  ns.Print("|cffff5050" .. L("Fehler", "Error") .. " (" .. where .. "):|r " .. tostring(err))
end

-- Hauptwerte des Gegenstands (fuer "passt zur Rolle")
local StatsF = (C_Item and C_Item.GetItemStats) or GetItemStats
local function PrimaryStats(link)
  if not StatsF then return nil end
  local ok, st = pcall(StatsF, link)
  if not ok or type(st) ~= "table" then return nil end
  local s = {
    str = st.ITEM_MOD_STRENGTH_SHORT or 0, agi = st.ITEM_MOD_AGILITY_SHORT or 0,
    int = st.ITEM_MOD_INTELLECT_SHORT or 0, spi = st.ITEM_MOD_SPIRIT_SHORT or 0,
    ap = (st.ITEM_MOD_ATTACK_POWER_SHORT or 0) + (st.ITEM_MOD_RANGED_ATTACK_POWER_SHORT or 0),
    sp = (st.ITEM_MOD_SPELL_POWER_SHORT or 0) + (st.ITEM_MOD_SPELL_HEALING_DONE_SHORT or 0),
  }
  return s
end
local ROLE_NAME = {
  phys = { "Nahkampf", "melee" }, hunter = { "Jäger", "hunter" }, caster = { "Zauberer", "caster" },
  heal = { "Heiler", "healer" }, tank = { "Tank", "tank" },
}
-- true = Werte passen nicht zur Rolle (nur wenn eindeutig)
local function WrongStats(role, link)
  if role == "hybrid" then return false end
  local s = PrimaryStats(link)
  if not s then return false end
  local phys = s.str + s.agi + s.ap
  local magic = s.int + s.spi + s.sp
  if role == "phys" or role == "tank" then return magic > 0 and phys == 0 end
  if role == "hunter" then return (s.spi + s.sp) > 0 and phys == 0 and s.int == 0 end
  if role == "caster" or role == "heal" then return phys > 0 and magic == 0 end
  return false
end

------------------------------------------------------------
-- Bewertung
------------------------------------------------------------
ns.V_BIS, ns.V_KEEP, ns.V_UP, ns.V_LATER, ns.V_SIDE, ns.V_TOSS, ns.V_OTHER, ns.V_QUEST =
  "bis", "keep", "up", "later", "side", "toss", "other", "quest"
ns.V_COLOR = {
  bis = { 1, 0.82, 0 }, keep = { 0.5, 0.66, 0.5 }, up = { 0.5, 0.66, 0.5 }, later = { 0.5, 0.75, 1 },
  quest = { 1, 0.95, 0.3 }, side = { 0.85, 0.85, 0.85 }, toss = { 1, 0.45, 0.2 }, other = { 0.75, 0.6, 1 },
}

--- BiS-Treffer fuer ein Item.
--- mine = absolute BiS deiner Skillung, list = steht auf der Liste deiner Skillung (Zwischenstufe),
--- own = BiS anderer Skillungen deiner Klasse, others = BiS anderer Klassen
function ns.BiSHits(id)
  local hits = ns.INDEX[id]
  if not hits then return nil end
  local cls, spec = ns.player.class, ns.CurrentSpec()
  local mine, list, own, others = nil, nil, {}, {}
  for _, h in ipairs(hits) do
    if FactionOK(h.f) then
      if h.cls == cls and h.spec == spec then
        if h.bis then
          if not mine or (mine.alt and not h.alt) then mine = h end
        elseif not list or h.rank < list.rank then
          list = h
        end
      elseif h.bis and not h.alt and h.cls == cls then
        own[#own + 1] = h
      elseif h.bis and not h.alt then
        others[#others + 1] = h
      end
    end
  end
  return mine, own, others, list
end

--- Platz eines Gegenstands auf der BiS-Liste deiner Skillung -> rank, slot (oder nil)
function ns.MyRank(id)
  local hits = id and ns.INDEX[id]
  if not hits then return nil end
  local cls, spec = ns.player.class, ns.CurrentSpec()
  local best
  for _, h in ipairs(hits) do
    if h.cls == cls and h.spec == spec and FactionOK(h.f) and h.rank and h.rank > 0 then
      if not best or h.rank < best.rank then best = h end
    end
  end
  if best then return best.rank, best.slot end
end

-- Rang eines Teils auf der Liste einer beliebigen Klasse/Skillung (Inspizieren)
function ns.RankIn(cls, spec, id)
  local hits = id and ns.INDEX[id]
  if not hits then return nil end
  local best
  for _, h in ipairs(hits) do
    if h.cls == cls and h.spec == spec and FactionOK(h.f) and h.rank and h.rank > 0 then
      if not best or h.rank < best.rank then best = h end
    end
  end
  if best then return best.rank, best.slot, best.bis and not best.alt end
end

--- Kennzeichnung eines Teils auf der BiS-Liste einer Klasse/Skillung -> bis, pre, alt
-- Nur fuer den gefragten Platz: eine Waffe kann in der Schildhand BiS sein und in der Waffenhand nicht.
function ns.BisMarks(cls, spec, id, slot)
  for _, h in ipairs(ns.INDEX[id] or {}) do
    if h.cls == cls and h.spec == spec and h.slot == slot and FactionOK(h.f) then return h.bis, h.pre, h.alt end
  end
end

-- Ist der Gegenstand im Platz inv BiS fuer die aktuelle Skillung?
local function EquippedIsBiS(inv)
  local id = GetInventoryItemID("player", inv)
  if not id then return false end
  local mine = ns.BiSHits(id)
  return mine and not mine.alt
end

--- Urteil fuer einen Gegenstand (Link oder ID).
--- @return table|nil { v = Urteil, text = Grund }
--- Quest-Infos eines Taschenplatzes (startet Quest / gehoert zu aktiver Quest)
local GetQuestInfo = (C_Container and C_Container.GetContainerItemQuestInfo) or GetContainerItemQuestInfo
function ns.BagQuestInfo(bag, slot)
  if not GetQuestInfo then return nil end
  local ok, a, b, c = pcall(GetQuestInfo, bag, slot)
  if not ok then return nil end
  if type(a) == "table" then return a.isQuestItem, a.questID, a.isActive end
  return a, b, c
end

--- Bewertung fuer einen Gegenstand in der Tasche (inkl. Quest-Start und Quest-Gegenstaende)
function ns.EvaluateBag(link, bag, slot)
  local isQuest, questID, isActive = ns.BagQuestInfo(bag, slot)
  if questID and not isActive then ns.RememberQuestStart(ns.ItemID(link), questID) end
  if questID and not isActive then
    local title = ns.QuestStartTitle(questID)
    return { v = ns.V_QUEST, text = L("Behalten: startet die Quest ", "Keep: starts the quest ") ..
             (title and ("\"" .. title .. "\"") or ("#" .. questID)) }
  end
  local ev = ns.Evaluate(link)
  if ev then return ev end
  if isQuest or questID then
    return { v = ns.V_QUEST, text = L("Behalten: wird für eine Quest gebraucht", "Keep: needed for a quest") }
  end
end

function ns.Evaluate(item)
  local id = ns.ItemID(item)
  if not id then return nil end
  local _, link, quality, _, reqLevel, _, _, _, equipLoc, _, _, classID, subID = GetItemInfoF(item)
  if not link then
    local _, _, _, eLoc, _, cID, sID = GetItemInfoInstantF(id)
    equipLoc, classID, subID = eLoc, cID, sID
    link = type(item) == "string" and item or nil
  end
  -- Quest-Gegenstaende: steht im Questlog oder Klasse 12 – immer behalten
  if not equipLoc or equipLoc == "" or classID == 12 then
    local quests, startTitle = ns.QuestsForItem(id, (GetItemInfoF(item)))
    if quests then
      return { v = ns.V_QUEST, text = L("Behalten: für Quest ", "Keep: for quest ") .. ns.QuestText(quests) }
    end
    if startTitle then
      return { v = ns.V_QUEST, text = L("Behalten: startet die Quest ", "Keep: starts the quest ") .. "\"" .. startTitle .. "\"" }
    end
    if classID == 12 then
      return { v = ns.V_QUEST, text = L("Behalten: Quest-Gegenstand (keine passende Quest im Questlog gefunden)", "Keep: quest item (quest not in your log)") }
    end
  end
  if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_BODY" or equipLoc == "INVTYPE_TABARD"
     or equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_QUIVER" or equipLoc == "INVTYPE_AMMO" then
    return nil
  end
  local cls = ns.player.class
  local spec = ns.CurrentSpec()
  local specInfo = ns.SpecInfo(cls, spec)
  local mine, own, others, listed = ns.BiSHits(id)

  -- 1) Kann ich das tragen?
  local wear = ns.CanWear(cls, classID, subID, equipLoc)
  if wear == false then
    if others and #others > 0 then
      return { v = ns.V_OTHER, text = L("Nicht für dich – aber BiS für andere Klassen (Twink, Gilde, Auktionshaus)",
                                         "Not for you – but BiS for other classes (alt, guild, auction house)") }
    end
    return { v = ns.V_TOSS, text = L("Weg damit: ", "Toss: ") .. ns.ClassName(cls) ..
             L(" kann das nicht tragen", " can't use this") }
  end

  -- 2) BiS fuer meine Skillung
  local inv = IsEquippedID(id)
  if mine then
    local t = L("BiS für deine Skillung", "BiS for your spec") .. " (" .. ns.SpecName(cls, spec) .. ")"
    if mine.alt then t = L("Alternative zur BiS deiner Skillung", "Alternative BiS for your spec") end
    if inv then t = t .. L(" · angelegt", " · equipped") end
    return { v = ns.V_BIS, text = t }
  end
  if inv then return { v = ns.V_KEEP, text = L("Angelegt", "Equipped") } end

  -- 3) Plunder
  if quality == 0 then return { v = ns.V_TOSS, text = L("Weg damit: grauer Plunder – verkaufen", "Toss: grey junk – sell it") } end

  -- 4) BiS fuer eine andere Skillung meiner Klasse
  if own and #own > 0 then
    return { v = ns.V_KEEP, text = L("Behalten: BiS für ", "Keep: BiS for ") .. ns.SpecName(cls, own[1].spec) ..
             L(" (andere Skillung)", " (other spec)") }
  end

  -- 5) Noch zu niedrig?
  local level = UnitLevel("player") or 1
  if type(wear) == "number" and wear > level then
    return { v = ns.V_LATER, text = L("Später: diese Rüstungsart ab Stufe ", "Later: this armor type at level ") .. wear }
  end
  if reqLevel and reqLevel > level then
    return { v = ns.V_LATER, text = L("Später: ab Stufe ", "Later: from level ") .. reqLevel }
  end

  -- 6) Vergleich mit dem, was angelegt ist (Gegenstandsstufe)
  local slots = EQUIPLOC_INV[equipLoc]
  if not slots then return nil end
  -- Einhandwaffen: Klassen mit Beidhaendigkeit vergleichen auch mit der Schildhand
  if equipLoc == "INVTYPE_WEAPON" and (cls == "WARRIOR" or cls == "ROGUE" or cls == "HUNTER") then slots = { 16, 17 } end
  -- Schildhand: wer eine Zweihandwaffe traegt, hat dort keinen "leeren Platz"
  local mainLink = GetInventoryItemLink("player", 16)
  local mainLoc = mainLink and select(4, GetItemInfoInstantF(mainLink))
  local twoHander = mainLoc == "INVTYPE_2HWEAPON"
  if twoHander and slots[1] == 17 and #slots == 1 then
    if listed then
      return { v = ns.V_SIDE, text = L("Auf deiner Liste – aber du trägst eine Zweihandwaffe", "On your list – but you wield a two-hander") }
    end
    return { v = ns.V_SIDE, text = L("Du trägst eine Zweihandwaffe – Schildhand wird nicht genutzt", "You wield a two-hander – off hand not used") }
  end
  local weakInv, weakLvl, empty
  local allBiS = true
  local myRank, mySlot = ns.MyRank(id)
  local eqRanks = {}   -- Platz auf der Liste je angelegtem Teil (false = nicht auf der Liste)
  for _, s in ipairs(slots) do
    local eq = GetInventoryItemLink("player", s)
    if not eq and s == 17 and twoHander then
      -- Zweihaender belegt beide Haende: nicht als leer zaehlen
    elseif not eq then
      empty = true
      allBiS = false
    else
      if not EquippedIsBiS(s) then allBiS = false end
      local r, rs = ns.MyRank(GetInventoryItemID("player", s))
      eqRanks[#eqRanks + 1] = (r and rs == mySlot) and r or false
      local l = ns.ItemLevel(eq)
      if not weakLvl or l < weakLvl then weakLvl, weakInv = l, s end
    end
  end
  local role = specInfo and specInfo[4]
  local wrong = link and WrongStats(role, link)
  local roleTxt = role and ROLE_NAME[role] and L(ROLE_NAME[role][1], ROLE_NAME[role][2])
  if empty and listed then
    return { v = ns.V_UP, text = L("Upgrade: steht auf deiner Liste, der Platz ist leer", "Upgrade: on your list and the slot is empty") }
  end
  if empty then
    if wrong then
      return { v = ns.V_SIDE, text = L("Platz ist leer – aber die Werte passen nicht zu ", "Slot is empty – but the stats don't suit a ") .. (roleTxt or "") }
    end
    return { v = ns.V_UP, text = L("Upgrade: der Platz ist leer", "Upgrade: the slot is empty") }
  end
  if allBiS then
    return { v = ns.V_TOSS, text = L("Weg damit: du trägst hier schon BiS", "Toss: you already wear BiS here") }
  end
  local myLvl = link and ns.ItemLevel(link) or 0
  local diff = myLvl - (weakLvl or 0)
  if wrong and not myRank then
    return { v = ns.V_TOSS, text = L("Weg damit: Werte passen nicht zu ", "Toss: stats don't suit a ") .. (roleTxt or "") ..
             (ns.IS_DE and "-Skillung" or " spec") }
  end
  -- 7) Vergleich ueber die BiS-Liste (wichtiger als die Gegenstandsstufe)
  if myRank then
    local worst          -- schlechtester angelegter Platz (nil = mindestens ein Teil steht nicht auf der Liste)
    local offList = false
    for _, r in ipairs(eqRanks) do
      if r == false then offList = true elseif not worst or r > worst then worst = r end
    end
    if offList or not worst then
      return { v = ns.V_UP, text = L("Upgrade: steht auf deiner BiS-Liste (#", "Upgrade: on your BiS list (#") .. myRank ..
               L("), dein angelegtes Teil nicht", "), what you wear is not") }
    end
    if myRank < worst then
      return { v = ns.V_UP, text = L("Upgrade laut BiS-Liste: #", "Upgrade by BiS list: #") .. myRank ..
               L(" statt deinem #", " instead of your #") .. worst }
    end
    return { v = ns.V_TOSS, text = L("Weg damit: dein angelegtes Teil steht auf der BiS-Liste weiter oben (#", "Toss: what you wear ranks higher on your BiS list (#") ..
             worst .. L(" statt #", " vs #") .. myRank .. ")" }
  end

  -- 8) Nicht auf der Liste: nur Gegenstandsstufe als grober Hinweis
  if myLvl == 0 then return nil end
  if diff > 0 then
    return { v = ns.V_UP, text = L("Vielleicht besser: höhere Gegenstandsstufe als dein Teil (+", "Maybe better: higher item level than yours (+") .. diff ..
             L(") – steht nicht auf der BiS-Liste, Werte vergleichen", ") – not on the BiS list, compare the stats") }
  elseif diff == 0 then
    return { v = ns.V_SIDE, text = L("Gleiche Gegenstandsstufe wie dein Teil, nicht auf der BiS-Liste", "Same item level as yours, not on the BiS list") }
  end
  return { v = ns.V_TOSS, text = L("Weg damit: niedrigere Gegenstandsstufe als dein Teil und nicht auf der BiS-Liste", "Toss: lower item level than yours and not on the BiS list") }
end

------------------------------------------------------------
-- Tooltip
------------------------------------------------------------
local ICON_STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t "

-- Rezept-Infos fuer herstellbare Teile (Recipes.lua)
local PROF_DE = { Leatherworking = "Lederverarbeitung", Tailoring = "Schneiderei", Blacksmithing = "Schmiedekunst",
  Enchanting = "Verzauberkunst", Engineering = "Ingenieurskunst", Alchemy = "Alchemie", Jewelcrafting = "Juwelierskunst" }
-- Fundort des Rezepts (EN, DE): erst Recipes.lua, dann Boss/Instanz aus Leveling_Data, dann Crafting_Data
function ns.RecipeSource(itemID)
  local r = ns.RECIPES and ns.RECIPES[itemID]
  if r and r[5] and r[5] ~= "" then return r[5], (r[6] and r[6] ~= "") and r[6] or r[5] end
  local lv = ns.LV and ns.LV[itemID]
  if lv and lv[11] then return lv[11], lv[12] or lv[11] end
  local c = ns.CRAFT and ns.CRAFT[itemID]
  if c and c[6] ~= "" then return c[6], c[7] ~= "" and c[7] or c[6] end
  return nil
end
-- Zusatz fuer die Fundort-Zeile, z. B. "Rezept: Drop in Düsterbruch" (Lehrer stehen ohne "Rezept: ")
function ns.RecipeNote(itemID)
  local en, de = ns.RecipeSource(itemID)
  if not en then return nil end
  local txt = ns.IS_DE and de or en
  if en:find("^Trainer") then return txt end
  -- "Recipe drop ..." und "Recipe vendor ..." nennen das Rezept schon selbst
  if en:find("^Recipe") then return txt end
  return ns.L("Rezept: ", "Recipe: ") .. txt
end
function ns.RecipeLines(itemID)
  local r = ns.RECIPES and itemID and ns.RECIPES[itemID]
  if not r then
    local c = ns.CRAFT and itemID and ns.CRAFT[itemID]
    if not c then return nil end
    r = { c[3], (ns.IS_DE and c[5] ~= "") and c[5] or c[4], c[1], c[2], "", "" }
  end
  local L = ns.L
  local out = {}
  local prof = r[3] ~= "" and (ns.IS_DE and PROF_DE[r[3]] or r[3]) or nil
  if prof then
    out[#out + 1] = L("Beruf: ", "Profession: ") .. prof .. (r[4] > 0 and (" (" .. r[4] .. ")") or "")
  end
  if r[1] and r[1] > 0 then
    local GI = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name = GI and GI(r[1])
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, r[1]) end
    out[#out + 1] = L("Rezept: ", "Recipe: ") .. (name or r[2])
  end
  local en, de = ns.RecipeSource(itemID)
  local where = ns.IS_DE and de or en
  if where and where ~= "" then
    out[#out + 1] = L("Rezept-Fundort: ", "Recipe source: ") .. where
  elseif r[1] and r[1] > 0 then
    out[#out + 1] = L("Rezept-Fundort: unbekannt", "Recipe source: unknown")
  end
  return out
end

local function AddTooltipLines(tt, link)
  if not ns.db or not ns.db.tooltip or not link then return end
  local id = ns.ItemID(link)
  if not id then return end
  local mine, own, others, listed = ns.BiSHits(id)
  local ev = ns.Evaluate(link)
  local twinks = ns.TwinkHits and ns.TwinkHits(id)
  if not ev and not mine and not listed and not twinks and not (own and #own > 0) and not (others and #others > 0) then return end
  tt:AddLine(" ")
  tt:AddLine("|cffffd100" .. ns.AddonName() .. "|r")
  if ev then
    local c = ns.V_COLOR[ev.v] or ns.V_COLOR.side
    tt:AddLine((ev.v == ns.V_BIS and ICON_STAR or "") .. ev.text, c[1], c[2], c[3], true)
  end
  if mine then
    local list = ns.BIS[mine.cls] and ns.BIS[mine.cls][mine.spec]
    local phase = list and list.phase == "pre" and L(" · Pre-Raid", " · pre-raid") or ""
    tt:AddLine(L("Platz: ", "Slot: ") .. ns.SlotName(mine.slot) .. phase, 0.7, 0.7, 0.7)
  end
  if listed and not mine then
    tt:AddLine(L("Auf deiner Ausrüstungsliste: ", "On your gear list: ") .. ns.SlotName(listed.slot) .. " #" .. listed.rank, 0.7, 0.7, 0.7)
  end
  local rl = ns.RecipeLines(id)
  if rl and (mine or listed) then
    for _, line in ipairs(rl) do tt:AddLine(line, 0.55, 0.8, 1, true) end
  end
  if ns.db.tipOtherSpecs and own and #own > 0 then
    local seen, t = {}, {}
    for _, h in ipairs(own) do
      if not seen[h.spec] then seen[h.spec] = true; t[#t + 1] = ns.SpecName(h.cls, h.spec) end
    end
    if not (ev and ev.v == ns.V_KEEP and #t == 1) then
      tt:AddLine(L("Auch BiS für: ", "Also BiS for: ") .. table.concat(t, ", "), 0.85, 0.75, 0.4, true)
    end
  end
  if ns.db.tipAllClasses and others and #others > 0 then
    local seen, t = {}, {}
    for _, h in ipairs(others) do
      local k = h.cls .. h.spec
      if not seen[k] then seen[k] = true; t[#t + 1] = ns.ClassSpecText(h.cls, h.spec) end
    end
    local shown = {}
    for i = 1, math.min(#t, 6) do shown[i] = t[i] end
    local more = #t > 6 and (" +" .. (#t - 6)) or ""
    tt:AddLine(L("BiS für andere: ", "BiS for others: ") .. table.concat(shown, ", ") .. more, 0.7, 0.7, 0.7, true)
  end
  if twinks and ns.TwinkTooltip then ns.TwinkTooltip(tt, twinks) end
  if ns.LevelTooltip then pcall(ns.LevelTooltip, tt, link) end
  tt:Show()
end

local hooked = {}
local function HookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
      if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
      local ok, _, link = pcall(tt.GetItem, tt)
      if ok and link then AddTooltipLines(tt, link) end
    end)
    return
  end
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt and not hooked[tt] and tt:HasScript("OnTooltipSetItem") then
      hooked[tt] = true
      tt:HookScript("OnTooltipSetItem", function(self)
        local _, link = self:GetItem()
        AddTooltipLines(self, link)
      end)
    end
  end
end

------------------------------------------------------------
-- Daten pruefen: /armory check
------------------------------------------------------------
function ns.CheckData()
  local ids, n = {}, 0
  for id in pairs(ns.INDEX) do ids[#ids + 1] = id; n = n + 1; ns.RequestItem(id) end
  ns.Print(L("Prüfe ", "Checking ") .. n .. L(" Gegenstände … (3 Sek.)", " items … (3 sec)"))
  C_Timer.After(3, function()
    local missing, wrongName, en = {}, {}, (GetLocale() == "enUS" or GetLocale() == "enGB")
    local names = {}
    for cls, specs in pairs(ns.BIS) do
      for _, list in pairs(specs) do
        for _, it in ipairs(list.items) do names[it.id] = it.n end
      end
    end
    local SLOT_OK = {
      HEAD = { INVTYPE_HEAD = 1 }, NECK = { INVTYPE_NECK = 1 }, SHOULDER = { INVTYPE_SHOULDER = 1 }, BACK = { INVTYPE_CLOAK = 1 },
      CHEST = { INVTYPE_CHEST = 1, INVTYPE_ROBE = 1 }, WRIST = { INVTYPE_WRIST = 1 }, HANDS = { INVTYPE_HAND = 1 },
      WAIST = { INVTYPE_WAIST = 1 }, LEGS = { INVTYPE_LEGS = 1 }, FEET = { INVTYPE_FEET = 1 }, FINGER = { INVTYPE_FINGER = 1 },
      TRINKET = { INVTYPE_TRINKET = 1 }, MAINHAND = { INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_2HWEAPON = 1 },
      TWOHAND = { INVTYPE_2HWEAPON = 1 }, OFFHAND = { INVTYPE_WEAPON = 1, INVTYPE_WEAPONOFFHAND = 1, INVTYPE_SHIELD = 1, INVTYPE_HOLDABLE = 1 },
      RANGED = { INVTYPE_RANGED = 1, INVTYPE_RANGEDRIGHT = 1, INVTYPE_THROWN = 1, INVTYPE_RELIC = 1 }, RELIC = { INVTYPE_RELIC = 1 },
    }
    local wrongSlot, seenSlot = {}, {}
    for cls, specs in pairs(ns.BIS) do
      for _, list in pairs(specs) do
        for _, it in ipairs(list.items) do
          local _, _, _, loc = GetItemInfoInstantF(it.id)
          local ok = SLOT_OK[it.s]
          if loc and loc ~= "" and ok and not ok[loc] and not seenSlot[it.id] then
            seenSlot[it.id] = true
            wrongSlot[#wrongSlot + 1] = it.id .. " (" .. it.s .. " ≠ " .. loc:gsub("INVTYPE_", "") .. ")"
          end
        end
      end
    end
    for _, id in ipairs(ids) do
      local name = GetItemInfoF(id)
      if not name then
        missing[#missing + 1] = id
      elseif en and names[id] and name ~= names[id] then
        wrongName[#wrongName + 1] = id .. " (" .. name .. " ≠ " .. names[id] .. ")"
      end
    end
    ns.Print(L("Geladen: ", "Loaded: ") .. (n - #missing) .. " / " .. n)
    if #missing > 0 then
      ns.Print(L("Noch nicht geladen oder unbekannt (nochmal /armory check): ", "Not loaded yet or unknown (run /armory check again): ") ..
               table.concat(missing, ", ", 1, math.min(#missing, 30)))
    end
    if #wrongSlot > 0 then
      ns.Print(L("Falscher Platz: ", "Wrong slot: ") .. table.concat(wrongSlot, "; ", 1, math.min(#wrongSlot, 15)))
    else
      ns.Print(L("Alle Plätze passen.", "All slots match."))
    end
    if #wrongName > 0 then
      ns.Print(L("Name passt nicht: ", "Name mismatch: ") .. table.concat(wrongName, "; ", 1, math.min(#wrongName, 15)))
    elseif en then
      ns.Print(L("Alle geladenen Namen passen.", "All loaded names match."))
    end
  end)
end

------------------------------------------------------------
-- Auffrischen (Fenster, Taschen)
------------------------------------------------------------
local refreshPending
function ns.Refresh()
  if refreshPending then return end
  refreshPending = true
  C_Timer.After(0.2, function()
    refreshPending = nil
    if ns.UpdateWindow then ns.UpdateWindow(true) end
    if ns.UpdateBags then ns.UpdateBags() end
    if ns.WishCheck then ns.WishCheck() end
  end)
end

function ns.ApplyLang()
  local l = ns.db and ns.db.lang or "auto"
  ns.IS_DE = (l == "de") or (l == "auto" and CLIENT_DE)
end

------------------------------------------------------------
-- Ereignisse
------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, arg1)
  if event == "PLAYER_LOGIN" then
    ArmoryForeverDB = ArmoryForeverDB or {}
    for k, v in pairs(DEFAULTS) do
      if ArmoryForeverDB[k] == nil then ArmoryForeverDB[k] = type(v) == "table" and {} or v end
    end
    ns.db = ArmoryForeverDB
    ns.ApplyLang()
    local _, cls = UnitClass("player")
    ns.player.class = cls
    ns.player.faction = UnitFactionGroup("player")
    BuildIndex()
    HookTooltips()
    if ns.InitUI then ns.InitUI() end
    if ns.InitBags then ns.InitBags() end
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    self:RegisterEvent("BAG_UPDATE_DELAYED")
    self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    self:RegisterEvent("PLAYER_LEVEL_UP")
    self:RegisterEvent("CHARACTER_POINTS_CHANGED")
    local spec, guessed = ns.CurrentSpec()
    if guessed and not ns.db.hintShown then
      ns.db.hintShown = true
      ns.Print(L("Deine Skillung: ", "Your spec: ") .. ns.ClassSpecText(cls, spec) ..
               L(" – ändern mit /armory skillung <Name> oder im Fenster (/armory).", " – change it with /armory spec <name> or in the window (/armory)."))
    end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if ns.WindowShown and ns.WindowShown() then ns.Refresh() end
  else
    ns.Refresh()
  end
end)

function ArmoryForever_OnCompartmentClick() if ns.Toggle then ns.Toggle() end end

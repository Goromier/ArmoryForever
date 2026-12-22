-- ArmoryForever – Rezept-Fundorte im Spiel selbst lernen
-- Wenn du einen Händler öffnest oder etwas lootest, merkt sich Armory, wo es ein Rezept gibt.
-- Das füllt Fundorte, die noch niemand kennt, und gilt für alle deine Charaktere.
local _, ns = ...

local L = function(de, en) return ns.IS_DE and de or en end
local byItem

local function Index()
  if byItem then return byItem end
  byItem = {}
  for _, r in pairs(ns.CRAFT or {}) do
    if r[3] and r[3] > 0 then byItem[r[3]] = true end
  end
  return byItem
end

local function Store()
  ArmoryForeverAccount = ArmoryForeverAccount or {}
  ArmoryForeverAccount.recFound = ArmoryForeverAccount.recFound or {}
  return ArmoryForeverAccount.recFound
end

local function IdFromLink(link)
  local id = link and link:match("item:(%d+)")
  return id and tonumber(id)
end

local function Where()
  local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
  local m, x, y
  if C_Map and C_Map.GetBestMapForUnit then
    m = C_Map.GetBestMapForUnit("player")
    if m and C_Map.GetPlayerMapPosition then
      local pos = C_Map.GetPlayerMapPosition(m, "player")
      if pos and pos.GetXY then x, y = pos:GetXY() end
    end
  end
  return zone, m, x, y
end

local function Remember(id, kind, who)
  if not Index()[id] then return end
  local zone, m, x, y = Where()
  local list = Store()
  local e = list[id] or {}
  -- ein Händler ist die bessere Angabe als ein Drop
  if e.kind == "v" and kind ~= "v" then return end
  e.kind, e.who, e.zone, e.m = kind, who or e.who, zone, m
  e.x = x and math.floor(x * 1000 + 0.5) / 10 or nil
  e.y = y and math.floor(y * 1000 + 0.5) / 10 or nil
  e.t = time and time() or 0
  list[id] = e
end

local function ScanMerchant()
  if not GetMerchantNumItems then return end
  local who = UnitName and UnitName("npc")
  for i = 1, GetMerchantNumItems() do
    local id = (GetMerchantItemID and GetMerchantItemID(i)) or IdFromLink(GetMerchantItemLink and GetMerchantItemLink(i))
    if id then Remember(id, "v", who) end
  end
end

local function ScanLoot()
  if not GetNumLootItems then return end
  local who
  if UnitExists and UnitExists("target") and UnitIsDead and UnitIsDead("target") then who = UnitName("target") end
  for i = 1, GetNumLootItems() do
    local id = IdFromLink(GetLootSlotLink and GetLootSlotLink(i))
    if id then Remember(id, "d", who) end
  end
end

-- Text für den Rezepte-Reiter, wenn du den Fundort selbst gesehen hast
function ns.RecipeFoundText(id)
  local e = id and ArmoryForeverAccount and ArmoryForeverAccount.recFound and ArmoryForeverAccount.recFound[id]
  if not e then return nil end
  local what = e.kind == "v" and L("Rezept-Händler", "Recipe vendor") or L("Drop", "Drop")
  local t = L("Selbst gesehen – ", "Seen by you – ") .. what .. ": " .. (e.who and (e.who .. ", ") or "") .. (e.zone or "")
  if e.x and e.y then t = t .. string.format(" (%.1f, %.1f)", e.x, e.y) end
  return t
end

local f = CreateFrame("Frame")
f:RegisterEvent("MERCHANT_SHOW")
f:RegisterEvent("LOOT_OPENED")
f:SetScript("OnEvent", function(_, ev)
  if ev == "MERCHANT_SHOW" then pcall(ScanMerchant) else pcall(ScanLoot) end
end)

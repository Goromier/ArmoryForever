-- ArmoryForever – Inspizieren: die Ausruestung anderer Spieler gegen ihre BiS-Liste
local _, ns = ...
local L = ns.L
local INVS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local pending   -- { unit, guid, open }

-- Skillung: erst Talente (falls das Spiel sie fuer Inspizierte liefert), sonst nach Ausruestung
local function GuessSpec(cls, ids)
  local specs = ns.SPECS[cls]
  if not specs then return nil, true end
  if GetTalentTabInfo then
    local best, bestPts = nil, 0
    for i = 1, 3 do
      local r = { pcall(GetTalentTabInfo, i, true) }
      if r[1] then
        local pts = (type(r[4]) == "number" and r[4]) or (type(r[6]) == "number" and r[6]) or 0
        if pts > bestPts then best, bestPts = specs[i] and specs[i][1], pts end
      end
    end
    if best and bestPts > 0 then return best, false end
  end
  local best, bestScore = specs[1][1], -1
  for _, s in ipairs(specs) do
    local score = 0
    for _, id in pairs(ids) do
      local r, _, bis = ns.RankIn(cls, s[1], id)
      if r then score = score + (bis and 3 or 1) + 1 / (r + 1) end
    end
    if score > bestScore then best, bestScore = s[1], score end
  end
  return best, true
end

local function Read(unit, guid)
  local _, cls = UnitClass(unit)
  if not cls or not ns.SPECS[cls] then return nil end
  local data = { unit = unit, guid = guid, name = UnitName(unit) or "?", cls = cls, ids = {}, links = {} }
  for _, inv in ipairs(INVS) do
    local id = GetInventoryItemID(unit, inv)
    if id then
      data.ids[inv] = id
      data.links[inv] = GetInventoryItemLink(unit, inv) or ("item:" .. id)
    end
  end
  data.spec, data.guessed = GuessSpec(cls, data.ids)
  return data
end

-- Spieler inspizieren und im Fenster zeigen
function ns.InspectUnit(unit)
  unit = unit or "target"
  if not UnitExists(unit) or not UnitIsPlayer(unit) then
    ns.Print(L("Bitte zuerst einen Spieler als Ziel nehmen.", "Target a player first."))
    return
  end
  if UnitIsUnit(unit, "player") then ns.ShowInspect(nil) return end
  if CanInspect and not CanInspect(unit) then
    ns.Print(L("Dieser Spieler kann gerade nicht inspiziert werden (zu weit weg?).", "This player can't be inspected right now (too far away?)."))
    return
  end
  pending = { unit = unit, guid = UnitGUID(unit), open = true }
  if NotifyInspect then NotifyInspect(unit) end
end

local function AddInspectButton()
  if not InspectFrame or InspectFrame.ArmoryForeverBtn then return end
  local b = CreateFrame("Button", nil, InspectFrame, "UIPanelButtonTemplate")
  b:SetSize(90, 22)
  b:SetText("Armory")
  b:SetPoint("TOPRIGHT", InspectFrame, "TOPRIGHT", -40, -30)
  b:SetFrameLevel(InspectFrame:GetFrameLevel() + 10)
  b:SetScript("OnClick", function()
    local unit = InspectFrame.unit or "target"
    local d = Read(unit, UnitGUID(unit))
    if d then ns.ShowInspect(d) end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("ArmoryForever")
    GameTooltip:AddLine(L("Ausrüstung dieses Spielers mit seiner BiS-Liste vergleichen", "Compare this player's gear with their BiS list"), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  InspectFrame.ArmoryForeverBtn = b
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("INSPECT_READY")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == "Blizzard_InspectUI" then AddInspectButton() end
    return
  end
  AddInspectButton()
  if not pending or not ns.db then return end
  if arg1 and pending.guid and arg1 ~= pending.guid then return end
  local p = pending
  pending = nil
  -- Links kommen manchmal einen Moment spaeter
  C_Timer.After(0.3, function()
    local d = Read(p.unit, p.guid)
    if d and p.open then ns.ShowInspect(d) end
  end)
end)

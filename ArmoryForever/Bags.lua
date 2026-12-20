------------------------------------------------------------
-- ArmoryForever – Markierungen an den Taschen-Plaetzen
-- Stern = BiS, Pfeil = Upgrade, ! = Quest, Haken = behalten, Uhr = spaeter, Muenze = weg damit
------------------------------------------------------------
local ADDON, ns = ...

local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local GetLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink

local MARK = {
  bis  = { tex = "Interface\\Common\\ReputationStar", coords = { 0, 0.5, 0, 0.5 }, color = { 1, 0.82, 0 } },
  up   = { tex = "Interface\\Buttons\\UI-MicroStream-Green", color = { 0.2, 1, 0.2 } },
  quest = { tex = "Interface\\GossipFrame\\AvailableQuestIcon", color = { 1, 1, 1 } },
  keep  = { tex = "Interface\\RaidFrame\\ReadyCheck-Ready", color = { 1, 1, 1 } },
  other = { tex = "Interface\\RaidFrame\\ReadyCheck-Ready", color = { 0.75, 0.6, 1 } },
  later = { tex = "Interface\\RaidFrame\\ReadyCheck-Waiting", color = { 1, 1, 1 } },
  toss = { tex = "Interface\\MoneyFrame\\UI-GoldIcon", color = { 1, 1, 1 } },
}

local function GetMark(button)
  if button.ArmoryForeverMark then return button.ArmoryForeverMark end
  local t = button:CreateTexture(nil, "OVERLAY", nil, 7)
  t:SetSize(14, 14)
  t:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  t:Hide()
  button.ArmoryForeverMark = t
  return t
end

local function Mark(button, bag, slot)
  if not button then return end
  local db = ns.db
  local t = GetMark(button)
  if not (db and db.bagMarks) then t:Hide(); return end
  local link = GetLink(bag, slot)
  if not link then t:Hide(); return end
  local ok, ev = pcall(ns.EvaluateBag, link, bag, slot)
  local m = ok and ev and MARK[ev.v]
  if m and ev.v == "toss" and not db.bagToss then m = nil end
  if not m then t:Hide(); return end
  t:SetTexture(m.tex)
  if m.coords then t:SetTexCoord(unpack(m.coords)) else t:SetTexCoord(0, 1, 0, 1) end
  t:SetVertexColor(unpack(m.color))
  t:Show()
end

-- Bag-ID eines Buttons ermitteln (neuer und alter Container-Rahmen)
local function ButtonBagSlot(frame, button)
  local bag = (button.GetBagID and button:GetBagID()) or (frame.GetID and frame:GetID())
  local slot = button.GetID and button:GetID()
  return bag, slot
end

local function UpdateFrame(frame)
  if not (frame and frame:IsShown()) then return end
  if frame.EnumerateValidItems then
    for _, button in frame:EnumerateValidItems() do
      local bag, slot = ButtonBagSlot(frame, button)
      if bag and slot then Mark(button, bag, slot) end
    end
    return
  end
  local name = frame:GetName()
  local bag = frame:GetID()
  local size = frame.size or (GetNumSlots and GetNumSlots(bag)) or 0
  for i = 1, size do
    local button = _G[name .. "Item" .. i]
    if button then Mark(button, bag, button:GetID()) end
  end
end

local pending = false
function ns.UpdateBags()
  if pending then return end
  pending = true
  C_Timer.After(0.1, function()
    pending = false
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
      UpdateFrame(_G["ContainerFrame" .. i])
    end
    if ContainerFrameCombinedBags then UpdateFrame(ContainerFrameCombinedBags) end
  end)
end

function ns.InitBags()
  if ContainerFrame_Update then
    hooksecurefunc("ContainerFrame_Update", function() ns.UpdateBags() end)
  end
  if ContainerFrame_GenerateFrame then
    hooksecurefunc("ContainerFrame_GenerateFrame", function() ns.UpdateBags() end)
  end
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do
    local f = _G["ContainerFrame" .. i]
    if f then f:HookScript("OnShow", function() ns.UpdateBags() end) end
  end
  if ContainerFrameCombinedBags then
    ContainerFrameCombinedBags:HookScript("OnShow", function() ns.UpdateBags() end)
  end
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("BAG_UPDATE_DELAYED")
  pcall(ev.RegisterEvent, ev, "ITEM_LOCK_CHANGED")
  ev:SetScript("OnEvent", function() ns.UpdateBags() end)
end

-- fuer die Tastenbelegung
function ArmoryForever_Toggle() if ns.Toggle then ns.Toggle() end end

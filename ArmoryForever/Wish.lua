-- ArmoryForever – Wunschliste: Stern in der Liste, Tracker am Bildschirm, "Hab ich!"-Meldung
local _, ns = ...
local L = ns.L
local GetItemInfoF = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local MAX_LINES = 12

local function List()
  ns.db.wish = ns.db.wish or {}
  return ns.db.wish
end
local function Find(id)
  for i, w in ipairs(List()) do if w.id == id then return i, w end end
end
function ns.WishHas(id) return id and Find(id) ~= nil end
function ns.WishCount() return ns.db and #List() or 0 end

local function Owned(id)
  if ns.IsEquippedID and ns.IsEquippedID(id) then return true end
  local _, all = ns.CountOwned(id)
  return (all or 0) > 0
end

-- info: { cls, spec, inv, en, de }
function ns.WishToggle(id, info)
  if not id or not ns.db then return end
  local i = Find(id)
  local name = GetItemInfoF(id) or ("item " .. id)
  if i then
    table.remove(List(), i)
    ns.Print(L("Von der Wunschliste genommen: ", "Removed from wish list: ") .. name)
  else
    if Owned(id) then
      ns.Print(L("Hast du schon: ", "You already have: ") .. name)
      return
    end
    info = info or {}
    List()[#List() + 1] = { id = id, cls = info.cls, spec = info.spec, inv = info.inv, en = info.en, de = info.de }
    ns.Print(L("Auf die Wunschliste: ", "Added to wish list: ") .. name)
  end
  ns.UpdateWishTracker()
  if ns.Refresh then ns.Refresh() end
end

------------------------------------------------------------
-- Tracker
------------------------------------------------------------
local tr
local function QualityHex(q)
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
  return c and c.hex and c.hex:gsub("|c", "") or "ffffffff"
end
local function BuildTracker()
  tr = CreateFrame("Frame", "ArmoryForeverWishTracker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  tr:SetSize(250, 40)
  tr:SetFrameStrata("MEDIUM")
  tr:SetMovable(true); tr:EnableMouse(true); tr:SetClampedToScreen(true)
  tr:RegisterForDrag("LeftButton")
  tr:SetScript("OnDragStart", tr.StartMoving)
  tr:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.wishPoint = { p, rp, x, y }
  end)
  local bg = tr:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.55)
  local line = tr:CreateTexture(nil, "ARTWORK")
  line:SetPoint("TOPLEFT", 0, -20); line:SetPoint("TOPRIGHT", 0, -20); line:SetHeight(1)
  line:SetColorTexture(1, 0.82, 0, 0.6)
  tr.logo = tr:CreateTexture(nil, "ARTWORK")
  tr.logo:SetSize(16, 16); tr.logo:SetPoint("TOPLEFT", 4, -2)
  tr.logo:SetTexture("Interface\\AddOns\\ArmoryForever\\Logo")
  tr.title = tr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  tr.title:SetPoint("LEFT", tr.logo, "RIGHT", 5, 0)
  tr.fold = CreateFrame("Button", nil, tr)
  tr.fold:SetSize(16, 16); tr.fold:SetPoint("TOPRIGHT", -4, -2)
  tr.fold.t = tr.fold:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  tr.fold.t:SetPoint("CENTER")
  tr.fold:SetScript("OnClick", function()
    ns.db.wishFolded = not ns.db.wishFolded
    ns.UpdateWishTracker()
  end)
  tr.lines = {}
  local p = ns.db.wishPoint
  if p then tr:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else tr:SetPoint("RIGHT", UIParent, "RIGHT", -60, 80) end
end
local function GetLine(i)
  local b = tr.lines[i]
  if b then return b end
  b = CreateFrame("Button", nil, tr)
  b:SetSize(242, 30)
  b:SetPoint("TOPLEFT", 4, -24 - (i - 1) * 31)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(26, 26); b.icon:SetPoint("LEFT", 0, 0)
  b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 5, -1); b.name:SetWidth(208)
  b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
  b.src = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  b.src:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2); b.src:SetWidth(208)
  b.src:SetJustifyH("LEFT"); b.src:SetWordWrap(false)
  b:SetScript("OnClick", function(self, button)
    local w = self.w
    if not w then return end
    if button == "RightButton" then ns.WishToggle(w.id) return end
    local link = select(2, GetItemInfoF(w.id))
    if IsModifiedClick and IsModifiedClick("CHATLINK") and link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) return end
    if ns.OpenAt then ns.OpenAt(w.cls, w.spec, w.inv) end
  end)
  b:SetScript("OnEnter", function(self)
    if not self.w then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetItemByID(self.w.id)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L("Klick: im Fenster zeigen · Rechtsklick: entfernen", "Click: show in window · Right-click: remove"), 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tr.lines[i] = b
  return b
end
function ns.UpdateWishTracker()
  if not ns.db then return end
  local list = List()
  if #list == 0 or ns.db.wishTracker == false then
    if tr then tr:Hide() end
    return
  end
  if not tr then BuildTracker() end
  tr:Show()
  tr.title:SetText(L("Wunschliste", "Wish list") .. " |cffffffff(" .. #list .. ")|r")
  tr.fold.t:SetText(ns.db.wishFolded and "+" or "–")
  local n = ns.db.wishFolded and 0 or math.min(#list, MAX_LINES)
  for i = 1, n do
    local w, b = list[i], GetLine(i)
    b.w = w
    local name, _, q, _, _, _, _, _, _, tex = GetItemInfoF(w.id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, w.id) end
    b.icon:SetTexture(tex or (GetItemIconByID and GetItemIconByID(w.id)) or 134400)
    b.name:SetText("|c" .. QualityHex(q) .. (name or ("item " .. w.id)) .. "|r")
    b.src:SetText((ns.IS_DE and w.de or w.en) or "")
    b:Show()
  end
  for i = n + 1, #tr.lines do tr.lines[i]:Hide() end
  local more = (not ns.db.wishFolded and #list > MAX_LINES) and 14 or 0
  tr:SetHeight(24 + n * 31 + more + 4)
end

------------------------------------------------------------
-- "Hab ich!"-Meldung
------------------------------------------------------------
local toast
local function BuildToast()
  toast = CreateFrame("Frame", "ArmoryForeverWishToast", UIParent)
  toast:SetSize(360, 70)
  toast:SetPoint("TOP", UIParent, "TOP", 0, -140)
  toast:SetFrameStrata("HIGH")
  local bg = toast:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.75)
  local top = toast:CreateTexture(nil, "ARTWORK")
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(2); top:SetColorTexture(1, 0.82, 0, 0.9)
  local bot = toast:CreateTexture(nil, "ARTWORK")
  bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(2); bot:SetColorTexture(1, 0.82, 0, 0.9)
  toast.icon = toast:CreateTexture(nil, "ARTWORK")
  toast.icon:SetSize(48, 48); toast.icon:SetPoint("LEFT", 12, 0)
  toast.head = toast:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  toast.head:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, -2)
  toast.name = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  toast.name:SetPoint("TOPLEFT", toast.head, "BOTTOMLEFT", 0, -6)
  toast.name:SetWidth(270); toast.name:SetJustifyH("LEFT"); toast.name:SetWordWrap(false)
  toast:Hide()
end
local queue, showing = {}, false
local function ShowNext()
  local id = table.remove(queue, 1)
  if not id then showing = false return end
  showing = true
  if not toast then BuildToast() end
  local name, _, q, _, _, _, _, _, _, tex = GetItemInfoF(id)
  toast.icon:SetTexture(tex or 134400)
  toast.head:SetText("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:16:16|t " .. L("Hab ich!", "Got it!") .. "  |cffa0a0a0" .. L("Wunschliste", "wish list") .. "|r")
  toast.name:SetText("|c" .. QualityHex(q) .. (name or ("item " .. id)) .. "|r")
  toast:SetAlpha(1)
  toast:Show()
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.READY_CHECK or 8960) end
  C_Timer.After(4, function()
    local t = 0
    toast:SetScript("OnUpdate", function(self, e)
      t = t + e
      self:SetAlpha(math.max(0, 1 - t / 0.6))
      if t >= 0.6 then self:SetScript("OnUpdate", nil); self:Hide(); ShowNext() end
    end)
  end)
end

-- Nach Taschen-/Ausruestungs-Aenderung: gewuenschte Teile, die man jetzt hat
function ns.WishCheck()
  if not ns.db or not ns.db.wish then return end
  local list, changed = List(), false
  for i = #list, 1, -1 do
    local id = list[i].id
    if Owned(id) then
      table.remove(list, i)
      changed = true
      queue[#queue + 1] = id
      local link = select(2, GetItemInfoF(id))
      ns.Print(L("Hab ich! ", "Got it! ") .. (link or id) .. L(" – von der Wunschliste genommen.", " – removed from your wish list."))
    end
  end
  if changed then
    ns.UpdateWishTracker()
    if not showing then ShowNext() end
  end
end

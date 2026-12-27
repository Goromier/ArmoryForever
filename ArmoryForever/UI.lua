------------------------------------------------------------
-- ArmoryForever – Fenster
--  * Ausruestung: dein Charakter mit allen Plaetzen. Klick auf einen Platz zeigt rechts, was es
--    dafuer gibt – von blau (Dungeons, Quests, Berufe) bis episch (Schlachtzuege), beste zuerst,
--    mit Fundort und Haken fuer Teile, die du schon hast.
--  * Taschen-Check: jede Ausruestung in deinen Taschen mit Urteil (BiS, Upgrade, spaeter, weg damit)
--  * Einstellungen (auch unter Optionen > AddOns) und Minimap-Knopf
------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local W, H = 960, 600
local LEFT_W = 330
local LIST_W = W - LEFT_W - 52
local win

local GetItemInfoF = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstantF = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function ItemIcon(id)
  local _, _, _, _, icon = GetItemInfoInstantF(id)
  return icon or 134400
end
local function QualityHex(q)
  -- Gruen (gewoehnlich) gedaempft, damit es nicht grell wirkt
  if q == 2 then return "ff6fa86f" end
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c and c.hex then return (c.hex:gsub("^|c", "")) end
  if c and c.r then return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
  return "ffffffff"
end
local function QualityName(q)
  return _G["ITEM_QUALITY" .. tostring(q) .. "_DESC"] or tostring(q)
end

-- Herkunft
local KIND = {
  raid    = { "Schlachtzug", "Raid", "ffa335ee", 7 },
  pvp     = { "PvP", "PvP", "ffff5050", 6 },
  dungeon = { "Dungeon", "Dungeon", "ff3c9cff", 5 },
  vendor  = { "Händler", "Vendor", "ffffd100", 4 },
  rep     = { "Ruf", "Reputation", "ff40ff40", 3 },
  quest   = { "Quest", "Quest", "ffffff80", 2 },
  craft   = { "Beruf", "Crafted", "ffff9933", 2 },
  world   = { "Weltdrop", "World drop", "ffb0b0b0", 1 },
  drop    = { "Drop", "Drop", "ffb0b0b0", 1 },
}
local GUESS_Q = { raid = 4, pvp = 4 }
local function InstName(i)
  if not i then return nil end
  return ns.IS_DE and ns.INSTANCE_DE and ns.INSTANCE_DE[i] or i
end
ns.InstName = InstName

------------------------------------------------------------
-- Rahmen-Helfer (Stil wie Paladin-Guide)
------------------------------------------------------------
-- Farben: dunkel, leicht durchsichtig, schmale Kanten in gedaempftem Gold
local EDGE = { 0.42, 0.34, 0.19 }
local function Edge(f, r, g, b)
  local function line(p1, p2, w, h)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(r, g, b, 1)
    t:SetPoint(p1); t:SetPoint(p2)
    -- mindestens ein Bildpunkt, sonst verschwinden Linien bei kleiner UI-Skalierung
    if PixelUtil and PixelUtil.SetWidth and PixelUtil.SetHeight then
      if w then PixelUtil.SetWidth(t, w, 1) else PixelUtil.SetHeight(t, h, 1) end
    elseif w then t:SetWidth(w) else t:SetHeight(h) end
  end
  line("TOPLEFT", "TOPRIGHT", nil, 1)
  line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
  line("TOPLEFT", "BOTTOMLEFT", 1, nil)
  line("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end
local function Panel(parent)
  local t = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
  t:SetAllPoints()
  -- etwas heller als das Fenster, damit sich die Felder abheben
  t:SetColorTexture(0.17, 0.14, 0.09, 0.45)
  Edge(parent, EDGE[1], EDGE[2], EDGE[3])
  return t
end
local function Button(parent, w, text)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  b:SetText(text or "")
  return b
end

------------------------------------------------------------
-- Ansichts-Zustand
------------------------------------------------------------
local view = { cls = nil, spec = nil, inv = 1, tab = "gear" }
local RenderSearch, RenderSets, RenderLevel, RenderPlan, RenderBisTab
ns.view = view
local function ViewClass() return view.cls or ns.player.class end
local function ViewSpec()
  local cls = ViewClass()
  if view.spec and ns.SpecInfo(cls, view.spec) then return view.spec end
  if cls == ns.player.class then return (ns.CurrentSpec()) end
  return ns.SPECS[cls][1][1]
end
local function InspView() return view.insp and ViewClass() == view.insp.cls and true or false end
local function OwnView() return not InspView() and ViewClass() == ns.player.class end
-- Ausruestung der Ansicht: eigene oder die des inspizierten Spielers
local function GearID(inv)
  if InspView() then return view.insp.ids[inv] end
  if OwnView() then return GetInventoryItemID("player", inv) end
end
local function GearLink(inv)
  if InspView() then return view.insp.links[inv] end
  if OwnView() then return GetInventoryItemLink("player", inv) end
end

-- Ausruestungsplaetze des Charakterfensters
local SLOTS = {
  { inv = 1,  name = "HeadSlot",          keys = { "HEAD" },     side = "L", row = 1 },
  { inv = 2,  name = "NeckSlot",          keys = { "NECK" },     side = "L", row = 2 },
  { inv = 3,  name = "ShoulderSlot",      keys = { "SHOULDER" }, side = "L", row = 3 },
  { inv = 15, name = "BackSlot",          keys = { "BACK" },     side = "L", row = 4 },
  { inv = 5,  name = "ChestSlot",         keys = { "CHEST" },    side = "L", row = 5 },
  { inv = 9,  name = "WristSlot",         keys = { "WRIST" },    side = "L", row = 6 },
  { inv = 10, name = "HandsSlot",         keys = { "HANDS" },    side = "R", row = 1 },
  { inv = 6,  name = "WaistSlot",         keys = { "WAIST" },    side = "R", row = 2 },
  { inv = 7,  name = "LegsSlot",          keys = { "LEGS" },     side = "R", row = 3 },
  { inv = 8,  name = "FeetSlot",          keys = { "FEET" },     side = "R", row = 4 },
  { inv = 11, name = "Finger0Slot",       keys = { "FINGER" },   side = "R", row = 5 },
  { inv = 12, name = "Finger1Slot",       keys = { "FINGER" },   side = "R", row = 6 },
  { inv = 13, name = "Trinket0Slot",      keys = { "TRINKET" },  side = "R", row = 7 },
  { inv = 14, name = "Trinket1Slot",      keys = { "TRINKET" },  side = "R", row = 8 },
  { inv = 16, name = "MainHandSlot",      keys = { "MAINHAND", "TWOHAND" }, side = "B", row = 1 },
  { inv = 17, name = "SecondaryHandSlot", keys = { "OFFHAND" },  side = "B", row = 2 },
  { inv = 18, name = "RangedSlot",        keys = { "RANGED", "RELIC" }, side = "B", row = 3 },
}
local SLOT_BY_INV = {}
for _, s in ipairs(SLOTS) do SLOT_BY_INV[s.inv] = s end
local SLOT_TITLE = {
  [1] = { "Kopf", "Head" }, [2] = { "Hals", "Neck" }, [3] = { "Schulter", "Shoulder" }, [15] = { "Rücken", "Back" },
  [5] = { "Brust", "Chest" }, [9] = { "Handgelenke", "Wrist" }, [10] = { "Hände", "Hands" }, [6] = { "Taille", "Waist" },
  [7] = { "Beine", "Legs" }, [8] = { "Füße", "Feet" }, [11] = { "Ring", "Ring" }, [12] = { "Ring", "Ring" },
  [13] = { "Schmuck", "Trinket" }, [14] = { "Schmuck", "Trinket" }, [16] = { "Waffe", "Weapon" },
  [17] = { "Schildhand", "Off hand" }, [18] = { "Distanz / Relikt", "Ranged / relic" },
}

--- Gegenstaende fuer einen Platz der angezeigten Skillung, gruppiert nach Qualitaet.
local function SlotItems(slot)
  local list = ns.BIS[ViewClass()] and ns.BIS[ViewClass()][ViewSpec()]
  if not list then return {}, false end
  local want = {}
  for _, k in ipairs(slot.keys) do want[k] = true end
  local out, pending, rank = {}, false, {}
  for _, it in ipairs(list.items) do
    if want[it.s] and ns.FactionOK(it.f) then
      local g = (it.s == "TWOHAND") and "MAINHAND" or it.s
      rank[g] = (rank[g] or 0) + 1
      local kind = KIND[it.k] or KIND.drop
      if ns.db.filter ~= "instances" or it.k == "raid" or it.k == "dungeon" or it.bis then
        local _, _, q, ilvl, req = GetItemInfoF(it.id)
        if not q then pending = true; ns.RequestItem(it.id); q = GUESS_Q[it.k] or 3 end
        out[#out + 1] = { it = it, q = q, ilvl = ilvl, req = req, rank = rank[(it.s == "TWOHAND") and "MAINHAND" or it.s], kord = kind[4] }
      end
    end
  end
  table.sort(out, function(a, b)
    if a.q ~= b.q then return a.q < b.q end
    if (a.it.bis and true or false) ~= (b.it.bis and true or false) then return a.it.bis and true or false end
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.it.id < b.it.id
  end)
  return out, pending
end

------------------------------------------------------------
-- Fenster bauen
------------------------------------------------------------
local function ShowItemTip(self)
  if not self.itemID and not self.spellID then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if self.spellID and GameTooltip.SetSpellByID then
    GameTooltip:SetSpellByID(self.spellID)
  else
    GameTooltip:SetItemByID(self.itemID)
  end
  if self.extra then
    GameTooltip:AddLine(" ")
    for _, l in ipairs(self.extra) do GameTooltip:AddLine(l, 0.5, 0.75, 1, true) end
  end
  GameTooltip:AddLine(L("Umschalt-Klick: in den Chat · Strg-Klick: anprobieren", "Shift-click: link in chat · Ctrl-click: try on"), 0.6, 0.6, 0.6, true)
  if self.src and ns.CanPin and ns.CanPin(self.src) then
    GameTooltip:AddLine(L("Alt-Klick: Kartennadel zum Fundort", "Alt-click: map pin to the source"), 0.6, 0.6, 0.6, true)
  end
  if self.wish then
    GameTooltip:AddLine(ns.WishHas and ns.WishHas(self.itemID) and L("Rechtsklick: von der Wunschliste nehmen", "Right-click: remove from wish list")
      or L("Rechtsklick: auf die Wunschliste", "Right-click: add to wish list"), 1, 0.82, 0, true)
  end
  GameTooltip:Show()
end
local function ClickItem(self, button)
  local id = self.itemID
  if not id and self.spellID then
    if IsAltKeyDown and IsAltKeyDown() and self.src and ns.PinItem then ns.PinItem(self.src, self.src.n); return end
    if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
      local link = (C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(self.spellID)) or (GetSpellLink and GetSpellLink(self.spellID))
      if link then ChatEdit_InsertLink(link) end
    end
    return
  end
  if not id then return end
  if button ~= "RightButton" and self.openDetail and ns.OpenDetail and not (IsModifiedClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")))
     and not (IsAltKeyDown and IsAltKeyDown()) then
    ns.OpenDetail(self.openDetail)
    return
  end
  if button == "RightButton" then
    if self.wish and ns.WishToggle then
      ns.WishToggle(id, self.wish)
      if self.star then self.star:SetShown(ns.WishHas(id)) end
      if GameTooltip:IsOwned(self) then ShowItemTip(self) end
    end
    return
  end
  if IsAltKeyDown and IsAltKeyDown() and self.src and ns.PinItem then
    ns.PinItem(self.src, (GetItemInfoF(id)))
    return
  end
  local link = select(2, GetItemInfoF(id))
  if not link then return end
  if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
    ChatEdit_InsertLink(link)
  elseif IsModifiedClick and IsModifiedClick("DRESSUP") then
    if win and win.model and win.model.TryOn then pcall(win.model.TryOn, win.model, link)
    elseif DressUpItemLink then DressUpItemLink(link) end
  end
end

local function MakeSlotButton(parent, slot)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(38, 38)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(0.12, 0.08, 0.04, 0.7)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.border = b:CreateTexture(nil, "OVERLAY")
  b.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.border:SetBlendMode("ADD")
  b.border:SetPoint("CENTER")
  b.border:SetSize(68, 68)
  b.star = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.star:SetSize(16, 16)
  b.star:SetPoint("TOPRIGHT", 4, 4)
  b.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  b.sel = b:CreateTexture(nil, "OVERLAY", nil, 1)
  b.sel:SetPoint("TOPLEFT", -3, 3)
  b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
  b.sel:SetColorTexture(1, 0.82, 0, 0.35)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  -- Ring: gruen = bestes Teil der Liste angelegt, gold = Upgrade moeglich
  b.ring = {}
  for i, p in ipairs({ { "TOPLEFT", -2, 2, "TOPRIGHT", 2, 2, "h" }, { "BOTTOMLEFT", -2, -2, "BOTTOMRIGHT", 2, -2, "h" },
                       { "TOPLEFT", -2, 2, "BOTTOMLEFT", -2, -2, "w" }, { "TOPRIGHT", 2, 2, "BOTTOMRIGHT", 2, -2, "w" } }) do
    local t = b:CreateTexture(nil, "OVERLAY", nil, 3)
    t:SetPoint(p[1], p[2], p[3]); t:SetPoint(p[4], p[5], p[6])
    if p[7] == "h" then t:SetHeight(2) else t:SetWidth(2) end
    t:Hide()
    b.ring[i] = t
  end
  b.slot = slot
  local _, empty = GetInventorySlotInfo(slot.name)
  b.emptyTex = empty
  b:SetScript("OnClick", function(self, button)
    if IsModifiedClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then return ClickItem(self) end
    view.inv = self.slot.inv
    view.detail = nil
    if view.tab ~= "gear" then view.tab = "gear" end
    if view.search and view.search ~= "" then view.search = ""; win.gear.search:SetText(""); win.gear.search:ClearFocus() end
    ns.UpdateWindow(false)
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if OwnView() and GetInventoryItemLink("player", self.slot.inv) then
      GameTooltip:SetInventoryItem("player", self.slot.inv)
    elseif InspView() and GearLink(self.slot.inv) then
      GameTooltip:SetHyperlink(GearLink(self.slot.inv))
    else
      GameTooltip:SetText(L(SLOT_TITLE[self.slot.inv][1], SLOT_TITLE[self.slot.inv][2]))
    end
    if self.ringText then GameTooltip:AddLine(self.ringText, 1, 1, 1, true) end
    GameTooltip:AddLine(L("Klick: die besten Teile für diesen Platz", "Click: the best items for this slot"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function BuildGearView(parent)
  local g = CreateFrame("Frame", nil, parent)
  g:SetAllPoints()
  -- linke Seite: Charakter
  local left = CreateFrame("Frame", nil, g)
  left:SetPoint("TOPLEFT", 10, -84)
  left:SetSize(LEFT_W, H - 84 - 46)
  Panel(left)
  g.left = left
  local model = CreateFrame("DressUpModel", nil, left)
  model:SetPoint("TOPLEFT", 54, -8)
  model:SetPoint("BOTTOMRIGHT", -54, 56)
  model:EnableMouse(true)
  model:SetScript("OnMouseDown", function(self, button) self.rotating = button == "LeftButton" and GetCursorPosition() end)
  model:SetScript("OnMouseUp", function(self) self.rotating = nil end)
  model:SetScript("OnUpdate", function(self)
    if self.rotating then
      local x = GetCursorPosition()
      self.facing = (self.facing or 0) + (x - self.rotating) / 80
      self.rotating = x
      self:SetFacing(self.facing)
    end
  end)
  g.model = model
  win.model = model
  local reset = Button(left, 90, L("Zurücksetzen", "Reset"))
  reset:SetPoint("BOTTOM", 0, 62)
  reset:SetScript("OnClick", function()
    if ns.ViewModel then ns.ViewModel() else model:SetUnit("player") end
    model.facing = 0; model:SetFacing(0)
  end)
  reset:SetScale(0.85)
  g.reset = reset
  -- Uebersicht: bestes Teil pro Platz fuer eine Stufe (frueher Reiter "Leveln")
  local overview = Button(left, 120, L("Alle Plätze", "All slots"))
  overview:SetPoint("BOTTOM", -66, 88)
  overview:SetScale(0.85)
  overview:SetScript("OnClick", function()
    view.tab = (view.tab == "plan") and "gear" or "plan"
    view.detail = nil
    if view.search and view.search ~= "" then view.search = ""; win.gear.search:SetText(""); win.gear.search:ClearFocus() end
    ns.UpdateWindow(false)
  end)
  overview:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L("Alle Plätze auf einen Blick", "All slots at a glance"))
    GameTooltip:AddLine(L("Das beste Teil für jeden Platz in der gewählten Liste. Klick auf einen Platz zeigt wieder die besten 8 dafür.",
      "The best item for every slot in the chosen list. Click a slot to see the best 8 for it again."), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  overview:SetScript("OnLeave", function() GameTooltip:Hide() end)
  g.overview = overview
  local dung = Button(left, 120, L("Beste Dungeons", "Best dungeons"))
  dung:SetPoint("BOTTOM", 66, 88)
  dung:SetScale(0.85)
  dung:SetScript("OnClick", function()
    view.tab = (view.tab == "dungeons") and "gear" or "dungeons"
    view.detail = nil
    if view.search and view.search ~= "" then view.search = ""; win.gear.search:SetText(""); win.gear.search:ClearFocus() end
    ns.UpdateWindow(false)
  end)
  dung:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L("Beste Dungeons", "Best dungeons"))
    GameTooltip:AddLine(L("Welche Dungeons dir in der gewählten Liste die meisten Upgrades bringen. Bei der Liste Raid: die besten Schlachtzüge.",
      "Which dungeons give you the most upgrades in the chosen list. With the raid list: the best raids."), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  dung:SetScript("OnLeave", function() GameTooltip:Hide() end)
  g.dung = dung
  -- Knoepfe ueber das 3D-Modell legen, sonst faengt das Modell die Klicks ab
  local lvl = (model:GetFrameLevel() or 1) + 5
  reset:SetFrameLevel(lvl); overview:SetFrameLevel(lvl); dung:SetFrameLevel(lvl)
  g.slots = {}
  for _, s in ipairs(SLOTS) do
    local b = MakeSlotButton(left, s)
    if s.side == "L" then
      b:SetPoint("TOPLEFT", 8, -8 - (s.row - 1) * 46)
    elseif s.side == "R" then
      b:SetPoint("TOPRIGHT", -8, -8 - (s.row - 1) * 46)
    else
      b:SetPoint("BOTTOM", (s.row - 2) * 48, 10)
    end
    g.slots[#g.slots + 1] = b
  end
  g.spec = left:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  g.spec:SetPoint("TOP", 0, -50)
  -- Name, Stufe und Fraktion
  g.who = left:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  g.who:SetPoint("TOP", 0, -32)
  -- Reiter im Charakter-Feld: Ausruestung (Modell) · Verzaub. · Werte
  g.ltabs = {}
  for i, t in ipairs({ { "gear", "Ausrüstung", "Gear" }, { "ench", "Verzaub.", "Enchants" }, { "stats", "Werte", "Stats" } }) do
    local b = Button(left, 72, "")
    b:SetPoint("TOP", (i - 2) * 74, -6)
    b.key, b.de, b.en = t[1], t[2], t[3]
    b:SetScript("OnClick", function(self) view.lmode = self.key; ns.UpdateWindow(true) end)
    g.ltabs[i] = b
  end
  -- Feld fuer Verzaub. und Werte (deckt Modell und Plaetze ab)
  local lp = CreateFrame("Frame", nil, left)
  lp:SetPoint("TOPLEFT", 4, -32); lp:SetPoint("BOTTOMRIGHT", -4, 4)
  lp.bg = lp:CreateTexture(nil, "BACKGROUND")
  lp.bg:SetAllPoints(); lp.bg:SetColorTexture(0.09, 0.075, 0.05, 0.97)
  lp.title = lp:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lp.title:SetPoint("TOPLEFT", 8, -6); lp.title:SetWidth(LEFT_W - 24); lp.title:SetJustifyH("LEFT")
  lp.sub = lp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  lp.sub:SetPoint("TOPLEFT", lp.title, "BOTTOMLEFT", 0, -3); lp.sub:SetWidth(LEFT_W - 24); lp.sub:SetJustifyH("LEFT")
  local lsf = CreateFrame("ScrollFrame", "ArmoryForeverCharScroll", lp, "UIPanelScrollFrameTemplate")
  lsf:SetPoint("TOPLEFT", 4, -46); lsf:SetPoint("BOTTOMRIGHT", -26, 4)
  local lch = CreateFrame("Frame", nil, lsf)
  lch:SetSize(LEFT_W - 40, 10)
  lsf:SetScrollChild(lch)
  lp.scroll, lp.child, lp.rows = lsf, lch, {}
  lp:SetFrameLevel((model:GetFrameLevel() or 1) + 8)
  lp:Hide()
  g.lpane = lp
  -- Schild unter dem Modell: welche Liste gerade gilt
  local plate = CreateFrame("Frame", nil, left)
  plate:SetSize(170, 20)
  plate:SetPoint("BOTTOM", 0, 114)
  plate.bg = plate:CreateTexture(nil, "BACKGROUND")
  plate.bg:SetAllPoints()
  plate.bg:SetColorTexture(0.12, 0.10, 0.06, 0.85)
  Edge(plate, EDGE[1], EDGE[2], EDGE[3])
  plate.text = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  plate.text:SetPoint("CENTER", 0, 0)
  plate:SetFrameLevel((model:GetFrameLevel() or 1) + 5)
  for _, b in ipairs(g.ltabs) do b:SetFrameLevel((model:GetFrameLevel() or 1) + 9) end
  g.plate = plate

  -- rechte Seite: Liste
  local right = CreateFrame("Frame", nil, g)
  right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
  right:SetPoint("BOTTOMRIGHT", -10, 46)
  Panel(right)
  g.right = right
  -- Band hinter Titel und Leiste
  local band = right:CreateTexture(nil, "BACKGROUND", nil, 2)
  band:SetPoint("TOPLEFT", 0, 0); band:SetPoint("TOPRIGHT", 0, 0); band:SetHeight(58)
  band:SetColorTexture(0.24, 0.18, 0.08, 0.25)
  g.head = right:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  g.head:SetPoint("TOPLEFT", 10, -8)
  g.sub = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  g.sub:SetPoint("TOPLEFT", g.head, "BOTTOMLEFT", 0, -3)
  g.sub:SetWidth(LIST_W - 260)
  g.sub:SetJustifyH("LEFT")
  g.sub:SetTextColor(0.93, 0.9, 0.82)
  g.fAll = Button(right, 70, L("Alle", "All"))
  g.fAll:SetPoint("TOPRIGHT", -170, -8)
  g.fAll:SetScript("OnClick", function() ns.db.filter = "all"; ns.UpdateWindow(false) end)
  g.fInst = Button(right, 160, L("Dungeons & Raids", "Dungeons & raids"))
  g.fInst:SetPoint("LEFT", g.fAll, "RIGHT", 4, 0)
  g.fInst:SetScript("OnClick", function() ns.db.filter = "instances"; ns.UpdateWindow(false) end)
  -- Suchfeld
  local sb = CreateFrame("EditBox", "ArmoryForeverSearchBox", right, "InputBoxTemplate")
  sb:SetSize(100, 20)
  sb:SetPoint("TOPRIGHT", -14, -34)
  sb:SetAutoFocus(false)
  sb:SetMaxLetters(40)
  sb.ph = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sb.ph:SetPoint("LEFT", 2, 0)
  sb.clear = CreateFrame("Button", nil, sb)
  sb.clear:SetSize(14, 14)
  sb.clear:SetPoint("RIGHT", -2, 0)
  sb.clear.t = sb.clear:CreateTexture(nil, "ARTWORK")
  sb.clear.t:SetAllPoints()
  sb.clear.t:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
  sb.clear:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus() end)
  local function SearchHint()
    local t = sb:GetText() or ""
    sb.ph:SetShown(t == "" and not sb:HasFocus())
    sb.clear:SetShown(t ~= "")
  end
  sb:SetScript("OnTextChanged", function(self)
    local t = strtrim and strtrim(self:GetText() or "") or (self:GetText() or "")
    SearchHint()
    if t ~= (view.search or "") then
      view.search = t
      ns.UpdateWindow(false)
    end
  end)
  sb:SetScript("OnEditFocusGained", SearchHint)
  sb:SetScript("OnEditFocusLost", SearchHint)
  sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L("Suchen", "Search"))
    GameTooltip:AddLine(L("Name, Boss, Instanz oder Ort – sucht in allen Plätzen der gezeigten Skillung.", "Name, boss, instance or place – searches every slot of the shown spec."), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  sb.SearchHint = SearchHint
  g.search = sb

  -- Listen-Leiste: Stufe < > · Meine · 20 30 40 50 · Pre-Raid · Raid · Absolute BiS
  local bar = CreateFrame("Frame", nil, right)
  bar:SetPoint("TOPLEFT", 8, -32)
  bar:SetSize(464, 22)
  local function Tip(b, de, en)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      -- SetText: nach der Farbe kommt die Deckkraft, erst danach der Umbruch (anders als bei AddLine)
      GameTooltip:SetText(L(de, en), 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  local function SetList(kind, lvl, own)
    local f = ns.LevelFilter()
    f.glist = kind
    if kind == "lvl" then f.glvl = (not own) and lvl or nil end
    view.detail = nil
    ns.UpdateWindow(false)
  end
  local function StepLvl(d)
    if IsShiftKeyDown and IsShiftKeyDown() then d = d * 5 end
    local _, lvl = ns.GearList()
    SetList("lvl", math.max(1, math.min(60, lvl + d)))
  end
  bar.down = Button(bar, 22, "<"); bar.down:SetPoint("LEFT", 0, 0)
  bar.down:SetScript("OnClick", function() StepLvl(-1) end)
  Tip(bar.down, "Eine Stufe weniger (Umschalt: 5)", "One level less (shift: 5)")
  bar.num = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  bar.num:SetWidth(26); bar.num:SetPoint("LEFT", bar.down, "RIGHT", 1, 0)
  bar.up = Button(bar, 22, ">"); bar.up:SetPoint("LEFT", bar.num, "RIGHT", 1, 0)
  bar.up:SetScript("OnClick", function() StepLvl(1) end)
  Tip(bar.up, "Eine Stufe mehr (Umschalt: 5)", "One level more (shift: 5)")
  bar.mine = Button(bar, 50, ""); bar.mine:SetPoint("LEFT", bar.up, "RIGHT", 4, 0)
  bar.mine:SetScript("OnClick", function() SetList("lvl", nil, true) end)
  Tip(bar.mine, "Beste Teile bis zu deiner Stufe", "Best items up to your level")
  bar.lists = {}
  local prev = bar.mine
  for _, t in ipairs({ { "lvl", 20, 30 }, { "lvl", 30, 30 }, { "lvl", 40, 30 }, { "lvl", 50, 30 }, { "pre", nil, 62 }, { "raid", nil, 44 }, { "abs", nil, 92 } }) do
    local b = Button(bar, t[3], t[2] and tostring(t[2]) or "")
    b:SetPoint("LEFT", prev, "RIGHT", (prev == bar.mine) and 8 or 2, 0)
    b.kind, b.lvl = t[1], t[2]
    b:SetScript("OnClick", function(self) SetList(self.kind, self.lvl) end)
    if t[2] then Tip(b, "Beste Teile bis Stufe " .. t[2], "Best items up to level " .. t[2])
    elseif t[1] == "pre" then Tip(b, "Pre-Raid-BiS: das Beste aus Dungeons, Quests, Berufen und Ruf auf Stufe 60, ohne Absolute BiS", "Pre-raid BiS: the best from dungeons, quests, crafting and reputation at level 60, without absolute BiS")
    elseif t[1] == "abs" then Tip(b, "Absolute BiS: nur die besten Teile des Spiels für deine Skillung, egal woher", "Absolute BiS: only the best items in the game for your spec, from any source")
    else Tip(b, "Raid-BiS: das Beste aus Schlachtzügen", "Raid BiS: the best from raids") end
    bar.lists[#bar.lists + 1] = b
    prev = b
  end
  g.bar = bar

  -- Gegenstaende-Reiter: Stufe von/bis und Ruestungsarten
  local lv = CreateFrame("Frame", nil, right)
  lv:SetPoint("TOPLEFT", 10, -32)
  lv:SetSize(300, 22)
  lv.label = lv:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lv.label:SetPoint("LEFT", 0, 0)
  local function Step(which, d)
    local f = ns.LevelFilter()
    local mn, mx = ns.LevelRange()
    if IsShiftKeyDown and IsShiftKeyDown() then d = d * 5 end
    if view.tab == "plan" then
      f.plan = math.max(1, math.min(60, (f.plan or (UnitLevel("player") or 60)) + d))
    elseif view.tab == "preraid" then
      f.pre = math.max(1, math.min(60, (f.pre or 55) + d))
    elseif which == "min" then f.min = math.max(1, math.min(mx, mn + d))
    else f.max = math.max(mn, math.min(60, mx + d)); f.min = mn end
    ns.UpdateWindow(false)
  end
  local function Small(txt, which, d)
    local b = Button(lv, 22, txt)
    b:SetScript("OnClick", function() Step(which, d) end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(L("Umschalt-Klick: 5 Stufen", "Shift-click: 5 levels"), 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  lv.minDown = Small("-", "min", -1); lv.minDown:SetPoint("LEFT", lv.label, "RIGHT", 6, 0)
  lv.minText = lv:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  lv.minText:SetWidth(26); lv.minText:SetPoint("LEFT", lv.minDown, "RIGHT", 2, 0)
  lv.minUp = Small("+", "min", 1); lv.minUp:SetPoint("LEFT", lv.minText, "RIGHT", 2, 0)
  lv.to = lv:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lv.to:SetPoint("LEFT", lv.minUp, "RIGHT", 8, 0)
  lv.maxDown = Small("-", "max", -1); lv.maxDown:SetPoint("LEFT", lv.to, "RIGHT", 8, 0)
  lv.maxText = lv:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  lv.maxText:SetWidth(26); lv.maxText:SetPoint("LEFT", lv.maxDown, "RIGHT", 2, 0)
  lv.maxUp = Small("+", "max", 1); lv.maxUp:SetPoint("LEFT", lv.maxText, "RIGHT", 2, 0)
  lv:Hide()
  g.lv = lv
  g.tog = {}
  local TOG = { { "other", "Rest", "Other", "Schmuck, Umhänge, Waffen, Schilde", "Jewelry, cloaks, weapons, shields" },
    { 4, "Platte", "Plate", "Plattenrüstung", "Plate armor" }, { 3, "Schwer", "Mail", "Schwere Rüstung", "Mail armor" },
    { 2, "Leder", "Leather", "Lederrüstung", "Leather armor" }, { 1, "Stoff", "Cloth", "Stoffrüstung", "Cloth armor" } }
  for i, t in ipairs(TOG) do
    local b = Button(right, 62, "")
    b:SetPoint("TOPRIGHT", -10 - (i - 1) * 64, -8)
    b.key, b.de, b.en, b.tde, b.ten = t[1], t[2], t[3], t[4], t[5]
    b:SetScript("OnClick", function(self)
      local f = ns.LevelFilter()
      if self.key == "other" then f.other = not f.other else f.armor[self.key] = not f.armor[self.key] end
      ns.UpdateWindow(false)
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(L(self.tde, self.ten))
      GameTooltip:AddLine(L("Klick: ein- oder ausblenden", "Click: show or hide"), 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    g.tog[i] = b
  end

  local sf = CreateFrame("ScrollFrame", "ArmoryForeverGearScroll", right, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 6, -58)
  sf:SetPoint("BOTTOMRIGHT", -28, 6)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(LIST_W - 40, 10)
  sf:SetScrollChild(child)
  g.scroll, g.child = sf, child
  g.rows, g.heads, g.dbtn = {}, {}, {}
  return g
end

local function GetRow(g, i)
  local row = g.rows[i]
  if row then return row end
  local w = LIST_W - 44
  row = CreateFrame("Frame", nil, g.child)
  row:SetSize(w, 46)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  local b = CreateFrame("Button", nil, row)
  b:SetSize(36, 36)
  b:SetPoint("LEFT", 4, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.check = b:CreateTexture(nil, "OVERLAY")
  b.check:SetSize(18, 18)
  b.check:SetPoint("BOTTOMRIGHT", 6, -6)
  b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  b.star = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.star:SetSize(16, 16)
  b.star:SetPoint("TOPLEFT", -5, 5)
  b.star:SetTexture("Interface\\Common\\ReputationStar")
  b.star:SetTexCoord(0, 0.5, 0, 0.5)
  b.star:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", ShowItemTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", ClickItem)
  row.btn = b
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.name:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, 1)
  row.name:SetWidth(w - 210)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.src = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.src:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
  row.src:SetWidth(w - 190)
  row.src:SetJustifyH("LEFT")
  row.src:SetWordWrap(false)
  row.state = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.state:SetPoint("TOPRIGHT", -6, -6)
  row.state:SetJustifyH("RIGHT")
  row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.badge:SetPoint("TOPRIGHT", row.state, "BOTTOMRIGHT", 0, -3)
  row.badge:SetJustifyH("RIGHT")
  g.rows[i] = row
  return row
end
local function GetHead(g, i)
  local h = g.heads[i]
  if h then return h end
  h = g.child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h:SetJustifyH("LEFT")
  g.heads[i] = h
  return h
end

-- Kennzeichnung aus den BiS-Listen als Text (nil = keine)
local function BisLabel(it)
  if it.bis and not it.alt then
    return "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t |cffffd100" .. L("Absolute BiS", "Absolute BiS") .. "|r"
  elseif it.alt then return "|cffe8c878" .. L("Alternative", "Alternative") .. "|r"
  elseif it.pre then return "|cff70b0ff" .. L("Pre-Raid-BiS", "Pre-raid BiS") .. "|r" end
end

-- Eine Zeile der Liste fuellen (Platz-Liste, Suche, Sets)
local function FillRow(row, e, ri, eqRank, eqSlot)
  local wornBiS = false
  local it = e.it
  local name = GetItemInfoF(it.id) or it.n
  local kind = KIND[it.k] or KIND.drop
  row.btn.itemID = it.id
  row.btn.src = it
  row.btn.openDetail = e.detail
  row.btn.icon:SetTexture(ItemIcon(it.id))
  local where = InstName(it.i)
  local src = (ns.IS_DE and it.de or it.en) or ""
  local srcTxt = "|c" .. kind[3] .. L(kind[1], kind[2]) .. "|r"
  if where and not src:find(it.i, 1, true) and not src:find(where, 1, true) then srcTxt = srcTxt .. " · " .. where end
  srcTxt = srcTxt .. " · |cfff2f2f2" .. src .. "|r"
  local note = it.k == "craft" and ns.RecipeNote and ns.RecipeNote(it.id)
  if note then srcTxt = srcTxt .. " · |cfff2f2f2" .. note .. "|r" end
  row.src:SetText(srcTxt)
  row.btn.extra = { L("Fundort: ", "Source: ") .. src }
  row.btn.wish = { cls = ViewClass(), spec = ViewSpec(), inv = (e.search and ns.SLOT_INV[it.s] and ns.SLOT_INV[it.s][1]) or (e.detail and e.detail.inv) or view.inv, en = it.en, de = it.de }
  row.btn.star:SetShown(ns.WishHas and ns.WishHas(it.id) or false)
  local rl = ns.RecipeLines and ns.RecipeLines(it.id)
  if rl then for _, line in ipairs(rl) do row.btn.extra[#row.btn.extra + 1] = line end end
  local nameTxt = "|c" .. QualityHex(e.q) .. name .. "|r"
  if e.ilvl and e.ilvl > 0 then nameTxt = nameTxt .. " |cffe2d9c4(" .. e.ilvl .. ")|r" end
  row.name:SetText(nameTxt)
  -- Status: angelegt / Taschen / Bank
  local state = ""
  local inv, bags, all
  if InspView() then
    for _, i2 in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }) do if view.insp.ids[i2] == it.id then inv = i2 end end
    bags, all = 0, 0
  else
    inv = ns.IsEquippedID(it.id)
    bags, all = ns.CountOwned(it.id)
  end
  local who = InspView() and view.insp.name or nil
  if inv and who then state = "|cff7fa87f" .. L("trägt ", "worn by ") .. who .. "|r"
  elseif inv then state = "|cff7fa87f" .. L("angelegt", "equipped") .. "|r"
  elseif bags > 0 then state = "|cffffd100" .. L("in den Taschen", "in your bags") .. "|r"
  elseif all > bags then state = "|cffffd100" .. L("auf der Bank", "in the bank") .. "|r"
  elseif eqRank ~= nil then
    if eqRank == false then
      state = "|cff7fa87f" .. (who and L("besser als sein Teil", "better than theirs") or L("besser als dein Teil", "better than yours")) .. "|r"
      row.btn.extra[#row.btn.extra + 1] = who and L("Sein angelegtes Teil steht nicht auf der BiS-Liste.", "What they wear is not on the BiS list.") or L("Dein angelegtes Teil steht nicht auf der BiS-Liste.", "What you wear is not on the BiS list.")
    elseif it.s ~= eqSlot then
      -- anderer Listenplatz (z. B. Zweihand statt Einhand): kein direkter Vergleich
    elseif e.rank < eqRank then
      state = "|cff7fa87f" .. (who and L("besser als sein Teil", "better than theirs") or L("besser als dein Teil", "better than yours")) .. "|r"
      row.btn.extra[#row.btn.extra + 1] = L("Platz #" .. e.rank .. " auf der BiS-Liste, dein Teil hat #" .. eqRank .. ".", "#" .. e.rank .. " on the BiS list, yours is #" .. eqRank .. ".")
    elseif e.rank > eqRank then
      state = "|cffe2d9c4" .. (who and L("schwächer als sein Teil", "weaker than theirs") or L("schwächer als dein Teil", "weaker than yours")) .. "|r"
      row.btn.extra[#row.btn.extra + 1] = L("Platz #" .. e.rank .. " auf der BiS-Liste, dein Teil hat #" .. eqRank .. ".", "#" .. e.rank .. " on the BiS list, yours is #" .. eqRank .. ".")
    end
  end
  if state == "" and e.note then state = e.note end
  row.state:SetText(state)
  row.btn.check:SetShown((inv or bags > 0 or all > 0) and true or false)
  if it.bis and not it.alt and inv and OwnView() then wornBiS = true end
  local badge = BisLabel(it) or ""
  if badge == "" and e.rank and e.rank > 0 then badge = "|cffd8cfb8#" .. e.rank .. "|r" end
  if e.search then badge = badge .. " |cffd8cfb8" .. ns.SlotName(it.s) .. "|r" end
  if it.fill then badge = badge .. " |cffd8cfb8" .. L("(ergänzt)", "(filled in)") .. "|r" end
  if e.badge then badge = e.badge end
  row.badge:SetText(badge)
  -- der Fundort steht in derselben Zeile: nur so breit, dass er nicht in die Kennzeichnung laeuft
  local w = LIST_W - 44
  row.src:SetWidth(math.max(60, math.min(w - 190, w - 62 - (row.badge:GetStringWidth() or 0))))
  -- jede zweite Zeile etwas heller, BiS-Teile mit goldenem Schimmer
  if it.bis and not it.alt then row.bg:SetColorTexture(1, 0.82, 0, 0.12)
  else row.bg:SetColorTexture(1, 0.92, 0.75, (ri % 2 == 0) and 0.06 or 0.025) end
  return wornBiS
end

-- Kopfzeile mit Umbruch in der Liste (gibt die Hoehe zurueck)
local function PutHead(g, hi, text, y, small)
  local h = GetHead(g, hi)
  h:SetFontObject(small and "GameFontHighlightSmall" or "GameFontNormal")
  h:SetWidth(LIST_W - 56)
  h:SetWordWrap(true)
  h:SetText(text)
  h:ClearAllPoints()
  h:SetPoint("TOPLEFT", 6, y - 4)
  h:Show()
  local hh = (h:GetStringHeight() or 12)
  return math.max(small and 16 or 24, hh + 8)
end

local function FinishList(g, ri, hi, y)
  for i = ri + 1, #g.rows do g.rows[i]:Hide() end
  for i = hi + 1, #g.heads do
    g.heads[i]:Hide()
    g.heads[i]:SetFontObject("GameFontNormal"); g.heads[i]:SetWidth(0)
  end
  g.child:SetHeight(-y + 8)
end

local function PlaceRow(g, ri, e, y)
  local row = GetRow(g, ri)
  local ok, err = pcall(FillRow, row, e, ri, nil, nil)
  if not ok then ns.ReportError(L("Liste", "list"), err) end
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", 2, y)
  row:Show()
  return row
end

-- Suche: alle Plaetze der gezeigten Skillung
function RenderSearch(g, q)
  local cls, spec = ViewClass(), ViewSpec()
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  g.head:SetText(L("Suche: ", "Search: ") .. "\"" .. q .. "\" – " .. ns.ClassSpecText(cls, spec))
  g.sub:SetText(L("Treffer in allen Plätzen dieser Skillung (Name, Boss, Instanz, Ort). Feld leeren = zurück zur Platz-Liste.",
                  "Matches in every slot of this spec (name, boss, instance, place). Clear the field to go back to the slot list."))
  local pending, rank, bySlot, n = false, {}, {}, 0
  if list then
    for _, it in ipairs(list.items) do
      if ns.FactionOK(it.f) then
        local grp = (it.s == "TWOHAND") and "MAINHAND" or it.s
        rank[grp] = (rank[grp] or 0) + 1
        local name, _, quality, ilvl = GetItemInfoF(it.id)
        if not name then pending = true; ns.RequestItem(it.id) end
        local hay = ((name or "") .. "\n" .. (it.n or "") .. "\n" .. (it.en or "") .. "\n" .. (it.de or "") .. "\n" ..
                     (it.i or "") .. "\n" .. (InstName(it.i) or "")):lower()
        if it.k == "craft" and ns.RecipeSource then
          local en, de = ns.RecipeSource(it.id)
          if en then hay = hay .. "\n" .. (en .. "\n" .. de):lower() end
        end
        if hay:find(q, 1, true) and n < 200 then
          n = n + 1
          bySlot[it.s] = bySlot[it.s] or {}
          local t = bySlot[it.s]
          t[#t + 1] = { it = it, q = quality or GUESS_Q[it.k] or 3, ilvl = ilvl, rank = rank[grp], search = true }
        end
      end
    end
  end
  local y, ri, hi = -4, 0, 0
  local order = { "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET", "MAINHAND", "TWOHAND", "OFFHAND", "RANGED", "RELIC" }
  for _, sk in ipairs(order) do
    local t = bySlot[sk]
    if t then
      hi = hi + 1
      y = y - PutHead(g, hi, "|cffffd100" .. ns.SlotName(sk) .. "|r |cffe2d9c4(" .. #t .. ")|r", y)
      for _, e in ipairs(t) do
        ri = ri + 1
        PlaceRow(g, ri, e, y)
        y = y - 48
      end
    end
  end
  if n == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (pending and L("Suche läuft – Gegenstände werden noch geladen …", "Searching – items are still loading …")
      or L("Nichts gefunden. Tipp: Teil des Namens, Boss oder Instanz eingeben (z. B. „Thaurissan“ oder „Düsterbruch“).",
           "Nothing found. Tip: type part of a name, a boss or an instance (e.g. \"Thaurissan\" or \"Dire Maul\").")) .. "|r", y)
  end
  FinishList(g, ri, hi, y)
  return pending
end

-- Sets der gezeigten Klasse
function RenderSets(g)
  local cls, spec = ViewClass(), ViewSpec()
  g.head:SetText(L("Sets", "Sets") .. " – " .. "|c" .. ns.ClassColor(cls) .. ns.ClassName(cls) .. "|r · " .. ns.SpecName(cls, spec))
  g.sub:SetText(L("Alle Sets dieser Klasse mit ihren Set-Boni. BiS gilt für die gewählte Skillung, ihre Sets stehen oben. Haken = hast du. Grün = Bonus aktiv.",
                  "Every set of this class with its set bonuses. BiS is for the chosen spec, its sets come first. Check = you have it. Green = bonus active."))
  local sets, pending = ns.ClassSets(cls, spec)
  local y, ri, hi = -4, 0, 0
  local own = OwnView()
  for _, set in ipairs(sets) do
    -- Fortschritt: Teile, die du hast (angelegt, Taschen, Bank)
    local have = 0
    local names = {}
    for _, e in ipairs(set.items) do
      local nm = GetItemInfoF(e.it.id) or e.it.n or ""
      names[nm] = true; names[e.it.n or ""] = true
      if own then
        local _, all = ns.CountOwned(e.it.id)
        if ns.IsEquippedID(e.it.id) or (all or 0) > 0 then have = have + 1 end
      end
    end
    hi = hi + 1
    local prog = own and (" |cff7fa87f" .. have .. "/" .. set.total .. "|r" .. L(" gesammelt", " collected")) or (" |cffe2d9c4" .. set.total .. L(" Teile", " pieces") .. "|r")
    y = y - PutHead(g, hi, "|cffffd100" .. set.name .. "|r" .. prog .. ((set.onList or 0) > 0 and ("  |cffe2d9c4· " .. set.onList .. L(" auf der BiS-Liste", " on the BiS list") .. "|r") or ""), y)
    for _, b in ipairs(set.bonuses) do
      hi = hi + 1
      local active = own and ((b.n == nil) or have >= b.n)
      local col = active and "|cff7fa87f" or "|cffeee6d2"
      y = y - PutHead(g, hi, col .. (b.n and ("(" .. b.n .. ") ") or "") .. L("Set: ", "Set: ") .. b.text .. "|r", y, true)
    end
    table.sort(set.items, function(a, b) return (ns.SLOT_INV[a.it.s] and ns.SLOT_INV[a.it.s][1] or 99) < (ns.SLOT_INV[b.it.s] and ns.SLOT_INV[b.it.s][1] or 99) end)
    for _, e in ipairs(set.items) do
      local r = ns.RankIn(cls, spec, e.it.id)
      local _, _, quality, ilvl = GetItemInfoF(e.it.id)
      ri = ri + 1
      local row = PlaceRow(g, ri, { it = e.it, q = quality or 3, ilvl = ilvl, rank = r or 0, search = true }, y)
      local sp = {}
      for _, s in ipairs(ns.SPECS[cls]) do if e.specs[s[1]] then sp[#sp + 1] = L(s[2], s[3]) end end
      if #sp > 0 and type(row.btn.extra) == "table" then
        row.btn.extra[#row.btn.extra + 1] = L("Auf der BiS-Liste für: ", "On the BiS list for: ") .. table.concat(sp, ", ")
      end
      y = y - 48
    end
    local missing = {}
    for _, pn in ipairs(set.pieces or {}) do if not names[pn] then missing[#missing + 1] = pn end end
    if #missing > 0 then
      hi = hi + 1
      y = y - PutHead(g, hi, "|cffe2d9c4" .. L("Weitere Teile (nicht auf den Listen): ", "Other pieces (not on the lists): ") .. table.concat(missing, ", ") .. "|r", y, true)
    end
    y = y - 8
  end
  if #sets == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (pending and L("Sets werden geladen …", "Loading sets …") or L("Auf den Listen dieser Klasse stehen keine Set-Teile.", "No set pieces on this class's lists.")) .. "|r", y)
  end
  FinishList(g, ri, hi, y)
  return pending
end

-- Gegenstaende (Leveln): beste Teile im gewaehlten Stufenbereich, nach Werten
local ARMOR_DE = { "Stoff", "Leder", "Schwere Rüstung", "Platte" }
local ARMOR_EN = { "Cloth", "Leather", "Mail", "Plate" }
function RenderLevel(g, query)
  local cls, spec = ViewClass(), ViewSpec()
  local slot = SLOT_BY_INV[view.inv] or SLOTS[1]
  local f = ns.LevelFilter()
  local mn, mx = ns.LevelRange()
  local lv = g.lv
  lv.label:SetText(L("Stufe", "Level"))
  lv.to:SetText(L("bis", "to"))
  lv.minText:SetText(mn); lv.maxText:SetText(mx)
  for _, b in ipairs(g.tog) do
    b:SetText(L(b.de, b.en))
    local on = (b.key == "other") and f.other or f.armor[b.key]
    if on then b:LockHighlight(); b:SetAlpha(1) else b:UnlockHighlight(); b:SetAlpha(0.45) end
  end
  if query then
    g.head:SetText(L("Suche: ", "Search: ") .. "\"" .. query .. "\"")
  else
    g.head:SetText(L(SLOT_TITLE[slot.inv][1], SLOT_TITLE[slot.inv][2]))
  end
  local onTypes = {}
  for i = 1, 4 do if f.armor[i] then onTypes[#onTypes + 1] = L(ARMOR_DE[i], ARMOR_EN[i]) end end
  if f.other then onTypes[#onTypes + 1] = L("Rest", "other") end
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffffd100" .. L("Freie Suche: alle Gegenstände mit eigenem Stufenbereich und Rüstungsarten zum An- und Abschalten. Die Empfehlung für deine Stufe steht im Reiter Ausrüstung, den Plan für alle Plätze unter Leveln.",
    "Free search: every item with your own level range and armor types to switch on and off. The recommendation for your level is on the Gear tab, the plan for all slots under Leveling.") .. "|r", y, true)
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffeee6d2" .. (query and "" or (ns.ClassSpecText(cls, spec) .. " · ")) .. L("Stufe ", "level ") .. mn .. "–" .. mx .. " · " ..
    (#onTypes > 0 and table.concat(onTypes, ", ") or L("nichts gewählt", "nothing selected")) .. ". " ..
    L("Wertung = Armorys eigene Berechnung nach den Werten für diese Skillung. ", "Score = Armory's own calculation from the stats for this spec. ") ..
    (query and L("Suche: alle Gegenstände aller Klassen, unabhängig von deiner Klasse und Skillung.", "Search: every item of every class, regardless of your class and spec.") or L("Suchfeld: alle Gegenstände aller Klassen durchsuchen.", "Search box: search every item of every class.")) .. "|r", y, true)

  local list, total = ns.LevelQuery(cls, spec, (not query) and slot.keys or nil, query, query and 300 or 15)
  -- Wertung deines angelegten Teils je Platz
  local eqCache = {}
  local function EqScore(key)
    if not OwnView() then return nil end
    if eqCache[key] ~= nil then return eqCache[key] or nil end
    local invs = key == "TWOHAND" and { 16 } or (ns.SLOT_INV[key] or {})
    local best
    for _, inv in ipairs(invs) do
      local l = GearLink(inv)
      local s = l and ns.ItemLevelScore(l, cls, spec, mx) or 0
      if not best or s < best then best = s end
    end
    eqCache[key] = best or false
    return best
  end
  local pending = false
  local function Entry(e, i)
    local r = e.row
    local name, _, quality, ilvl = GetItemInfoF(e.id)
    if not name then pending = true; ns.RequestItem(e.id) end
    local nm = name or (ns.IS_DE and r[10] ~= "" and r[10]) or r[9]
    if nm == "" then nm = "#" .. e.id end
    local it = { id = e.id, n = nm, k = r[3], en = r[4], de = r[5], i = (r[7] ~= "" and r[7]) or nil, s = e.key, lv = true }
    local note
    if e.free then
      local info = { C_Item and C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(e.id) or GetItemInfoInstant(e.id) }
      local wear = ns.CanWear(ns.player.class, info[6], info[7], info[4])
      if not wear then note = "|cffe2d9c4" .. L("nicht für ", "not for ") .. ns.ClassName(ns.player.class) .. "|r"
      elseif type(wear) == "number" and wear > (UnitLevel("player") or 60) then note = "|cffffd100" .. L("ab Stufe ", "from level ") .. wear .. "|r" end
      if r[8] ~= "" then note = (note and (note .. " ") or "") .. "|cffe2d9c4" .. (r[8] == "Alliance" and L("Allianz", "Alliance") or "Horde") .. "|r" end
      return { it = it, q = quality or e.q or r[1], ilvl = ilvl, rank = i, search = true, note = note,
               badge = "|cffd8cfb8" .. L("Stufe ", "lvl ") .. (e.req > 0 and e.req or "?") .. "|r" }
    end
    local eq = EqScore(e.key)
    if e.req > (UnitLevel("player") or 60) and OwnView() then
      note = "|cffffd100" .. L("ab Stufe ", "from level ") .. e.req .. "|r"
    elseif eq and eq > 0 then
      local d = (e.score - eq) / eq * 100
      if d > 1 then note = "|cff7fa87f+" .. math.floor(d + 0.5) .. " %|r"
      elseif d < -1 then note = "|cffe2d9c4" .. math.floor(d + 0.5) .. " %|r" end
    elseif eq == 0 then
      note = "|cff7fa87f" .. L("Platz leer", "slot empty") .. "|r"
    end
    return { it = it, q = quality or r[1], ilvl = ilvl, rank = i, search = query and true or false, note = note,
             badge = "|cffd8cfb8" .. L("Stufe ", "lvl ") .. e.req .. " · " .. L("Wertung ", "score ") .. math.floor(e.score + 0.5) .. "|r" }
  end
  if query and total and total > #list then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffffd100" .. total .. L(" Treffer – die ersten ", " matches – showing the first ") .. #list .. L(". Suche genauer eingeben, um alle zu sehen.", ". Type a more exact search to see them all.") .. "|r", y, true)
  elseif query and total then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffeee6d2" .. total .. L(" Treffer", " matches") .. "|r", y, true)
  end
  if query then
    local bySlot, order = {}, { "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET", "MAINHAND", "TWOHAND", "OFFHAND", "RANGED", "RELIC" }
    for _, e in ipairs(list) do bySlot[e.key] = bySlot[e.key] or {}; table.insert(bySlot[e.key], e) end
    for _, sk in ipairs(order) do
      local t = bySlot[sk]
      if t then
        hi = hi + 1
        y = y - PutHead(g, hi, "|cffffd100" .. ns.SlotName(sk) .. "|r |cffe2d9c4(" .. #t .. ")|r", y)
        for i, e in ipairs(t) do ri = ri + 1; PlaceRow(g, ri, Entry(e, i), y); y = y - 48 end
      end
    end
  else
    for i, e in ipairs(list) do ri = ri + 1; PlaceRow(g, ri, Entry(e, i), y); y = y - 48 end
  end
  if #list == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. L("Keine Gegenstände für diese Auswahl. Stufenbereich (Stufe von–bis) oder Rüstungsarten oben ändern – die Suche gilt auch nur für diesen Bereich.",
      "No items for this selection. Change the level range or armor types above – search also only covers this range.") .. "|r", y)
  end
  FinishList(g, ri, hi, y)
  return pending
end

-- Leveln: pro Platz das beste Teil fuer die gewaehlte Stufe und das naechste Upgrade
local PLAN_SLOTS = {
  { "HEAD", { "HEAD" }, 1 }, { "NECK", { "NECK" }, 1 }, { "SHOULDER", { "SHOULDER" }, 1 }, { "BACK", { "BACK" }, 1 },
  { "CHEST", { "CHEST" }, 1 }, { "WRIST", { "WRIST" }, 1 }, { "HANDS", { "HANDS" }, 1 }, { "WAIST", { "WAIST" }, 1 },
  { "LEGS", { "LEGS" }, 1 }, { "FEET", { "FEET" }, 1 }, { "FINGER", { "FINGER" }, 2 }, { "TRINKET", { "TRINKET" }, 2 },
  { "MAINHAND", { "MAINHAND", "TWOHAND" }, 1 }, { "OFFHAND", { "OFFHAND" }, 1 }, { "RANGED", { "RANGED", "RELIC" }, 1 },
}
function RenderPlan(g)
  local cls, spec = ViewClass(), ViewSpec()
  local f = ns.LevelFilter()
  local lvl = f.plan or (OwnView() and UnitLevel("player")) or 60
  local lv = g.lv
  lv.label:SetText(L("Für Stufe", "For level"))
  lv.minDown:Hide(); lv.minText:Hide(); lv.minUp:Hide(); lv.to:Hide()
  lv.maxText:SetText(lvl)
  for _, b in ipairs(g.tog) do
    b:SetText(L(b.de, b.en))
    local on = (b.key == "other") and f.other or f.armor[b.key]
    if on then b:LockHighlight(); b:SetAlpha(1) else b:UnlockHighlight(); b:SetAlpha(0.45) end
  end
  g.head:SetText(L("Leveln", "Leveling") .. " – " .. ns.ClassSpecText(cls, spec))
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffeee6d2" .. L("Bestes Teil pro Platz bis Stufe ", "Best item per slot up to level ") .. lvl ..
    L(" nach Werten für diese Skillung (eigene Berechnung). Im Tooltip steht das nächste Upgrade der folgenden 10 Stufen.",
      " by stats for this spec (own calculation). The tooltip shows the next upgrade within the following 10 levels.") .. "|r", y, true)
  local pending = false
  local function EqScore(key, which)
    if not OwnView() then return nil end
    local invs = key == "TWOHAND" and { 16 } or (ns.SLOT_INV[key] or {})
    local scores = {}
    for _, inv in ipairs(invs) do
      local l = GearLink(inv)
      scores[#scores + 1] = l and (ns.ItemLevelScore(l, cls, spec, lvl) or 0) or 0
    end
    table.sort(scores, function(a, b) return a > b end)
    return scores[which] or scores[#scores]
  end
  for _, ps in ipairs(PLAN_SLOTS) do
    local now, nxt = ns.LevelPick(cls, spec, ps[2], lvl, ps[3])
    for which = 1, ps[3] do
      local e = now[which]
      if e then
        local r = e.row
        local name, _, quality, ilvl = GetItemInfoF(e.id)
        if not name then pending = true; ns.RequestItem(e.id) end
        local nm = name or (ns.IS_DE and r[10] ~= "" and r[10]) or (r[9] ~= "" and r[9]) or ("#" .. e.id)
        local it = { id = e.id, n = nm, k = r[3], en = r[4], de = r[5], i = (r[7] ~= "" and r[7]) or nil, s = e.key, lv = true }
        local note
        local eq = EqScore(e.key, which)
        local inv = ns.IsEquippedID and ns.IsEquippedID(e.id)
        if eq and eq > 0 and not inv then
          local d = (e.score - eq) / eq * 100
          if d > 1 then note = "|cff7fa87f+" .. math.floor(d + 0.5) .. " %|r" elseif d < -1 then note = "|cffe2d9c4" .. math.floor(d + 0.5) .. " %|r" end
        elseif eq == 0 then note = "|cff7fa87f" .. L("Platz leer", "slot empty") .. "|r" end
        ri = ri + 1
        local row = PlaceRow(g, ri, { it = it, q = quality or r[1], ilvl = ilvl, rank = which, search = true, note = note,
          badge = "|cffd8cfb8" .. ns.SlotName(ps[1]) .. " · " .. L("Stufe ", "lvl ") .. e.req .. "|r" }, y)
        if nxt and which == 1 then
          local nn = GetItemInfoF(nxt.id) or (ns.IS_DE and nxt.row[10] ~= "" and nxt.row[10]) or nxt.row[9]
          row.btn.extra[#row.btn.extra + 1] = L("Nächstes Upgrade: ", "Next upgrade: ") .. (nn or ("#" .. nxt.id)) ..
            L(" ab Stufe ", " from level ") .. nxt.req .. " (" .. (ns.IS_DE and nxt.row[5] or nxt.row[4]) .. ")"
        end
        y = y - 48
      end
    end
  end
  if ri == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. L("Keine Gegenstände für diese Auswahl – Rüstungsarten oben prüfen.", "No items for this selection – check the armor types above.") .. "|r", y)
  end
  FinishList(g, ri, hi, y)
  return pending
end

-- Pre-Raid-BiS (Dungeons, Quests, Berufe, Ruf ab Stufe X) und Raid-BiS (alle Schlachtzug-Teile, absolute BiS zuerst)
local BIS_ORDER = { "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET", "MAINHAND", "TWOHAND", "OFFHAND", "RANGED", "RELIC" }
-- Absolute BiS stehen in ihrer eigenen Liste (Alternativen zaehlen nicht dazu)
local function IsAbsolute(it)
  return (it.bis and not it.alt) and true or false
end
-- Liste Pre-Raid: nichts aus Schlachtzuegen und PvP, und keine absoluten BiS-Teile
local function IsPreRaid(it)
  return it.k ~= "raid" and it.k ~= "pvp" and not IsAbsolute(it)
end
local function ReqLevel(id)
  local r = ns.LV and ns.LV[id]
  if r and r[2] and r[2] > 0 then return r[2] end
  local _, _, _, _, req = GetItemInfoF(id)
  return req
end
function RenderBisTab(g, raid)
  local cls, spec = ViewClass(), ViewSpec()
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  local f = ns.LevelFilter()
  local minL = f.pre or 55
  local lv = g.lv
  if raid then
    lv:Hide()
  else
    lv:Show()
    lv.label:SetText(L("Ab Stufe", "From level"))
    lv.minDown:Hide(); lv.minText:Hide(); lv.minUp:Hide(); lv.to:Hide()
    lv.maxText:SetText(minL)
  end
  g.head:SetText((raid and L("Raid-BiS", "Raid BiS") or L("Pre-Raid-BiS", "Pre-raid BiS")) .. " – " .. ns.ClassSpecText(cls, spec))
  local pending, bySlot, rank, n = false, {}, {}, 0
  if list then
    for _, it in ipairs(list.items) do
      if ns.FactionOK(it.f) then
        local grp = (it.s == "TWOHAND") and "MAINHAND" or it.s
        rank[grp] = (rank[grp] or 0) + 1
        local ok
        if raid then ok = it.k == "raid" else ok = IsPreRaid(it) end
        if ok then
          local name, _, quality, ilvl = GetItemInfoF(it.id)
          if not name then pending = true; ns.RequestItem(it.id) end
          if not raid then
            local req = ReqLevel(it.id)
            if req and req > 0 and req < minL then ok = false end
          end
          if ok then
            bySlot[it.s] = bySlot[it.s] or {}
            local t = bySlot[it.s]
            t[#t + 1] = { it = it, q = quality or GUESS_Q[it.k] or 3, ilvl = ilvl, rank = rank[grp] }
            n = n + 1
          end
        end
      end
    end
  end
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  if raid then
    y = y - PutHead(g, hi, "|cffeee6d2" .. L("Die besten Teile aus Schlachtzügen für diese Skillung: nur die beste Rüstungsart deiner Klasse, ohne Teile, die nur gegen bestimmte Gegnerarten wirken. Pro Platz nach Werten geordnet, beste zuerst. |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t gold hinterlegt = absolute BiS. Alt-Klick: Kartennadel zum Eingang.",
      "The best raid items for this spec: only your class's best armor type, without items that only work against certain enemy types. Ordered by stats per slot, best first. |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t gold = absolute BiS. Alt-click: map pin to the entrance.") .. "|r", y, true)
  else
    y = y - PutHead(g, hi, "|cffeee6d2" .. L("Die besten Teile aus Dungeons, Quests, Berufen und Ruf bis zu den Schlachtzügen, ab Stufe ", "The best items from dungeons, quests, crafting and reputation until raids, from level ") .. minL ..
      L(" (mit − und + oben ändern). Pro Platz: absolute BiS ganz oben, dann Pre-Raid-BiS (blau), dann der Rest. Alt-Klick: Kartennadel zum Fundort.", " (change with − and + above). Per slot: absolute BiS on top, then pre-raid BiS (blue), then the rest. Alt-click: map pin to the source.") .. "|r", y, true)
  end
  -- absolute BiS ganz oben, dann Pre-Raid-BiS, dann der Rest; Rang in diesem Reiter neu ab 1
  local function Prio(e)
    if e.it.bis and not e.it.alt then return 0 end
    if e.it.pre then return 1 end
    return 2
  end
  for _, sk in ipairs(BIS_ORDER) do
    local t = bySlot[sk]
    if t then
      table.sort(t, function(a, b)
        local fa, fb = Prio(a), Prio(b)
        if fa ~= fb then return fa < fb end
        return a.rank < b.rank
      end)
      for i, e in ipairs(t) do e.rank = i end
      hi = hi + 1
      y = y - PutHead(g, hi, "|cffffd100" .. ns.SlotName(sk) .. "|r |cffe2d9c4(" .. #t .. ")|r", y)
      for _, e in ipairs(t) do
        ri = ri + 1
        PlaceRow(g, ri, e, y)
        y = y - 48
      end
    end
  end
  if n == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (pending and L("Teile werden geladen …", "Loading items …") or (raid and
      L("Für diese Skillung stehen keine Schlachtzug-Teile auf der Liste.", "No raid items on this spec's list.") or
      L("Keine Teile ab dieser Stufe – Stufe oben mit − verringern.", "No items from this level – lower the level with − above."))) .. "|r", y)
  end
  FinishList(g, ri, hi, y)
  return pending
end

------------------------------------------------------------
-- Ausruestung: Listen (Stufe 1-60, Pre-Raid, Raid, Absolute BiS)
--  Aufbau: Platz waehlen -> die besten 8 Teile der Liste -> eigene Seite pro Teil
------------------------------------------------------------
function ns.GearList()
  local f = ns.LevelFilter()
  local kind = f.glist or "lvl"
  if kind ~= "lvl" and kind ~= "pre" and kind ~= "raid" and kind ~= "abs" then kind = "lvl" end
  local own = f.glvl == nil
  local lvl = f.glvl or UnitLevel("player") or 60
  if kind ~= "lvl" then lvl = 60 end
  return kind, lvl, own
end
local function ListName(kind, lvl, own)
  if kind == "pre" then return L("Pre-Raid-BiS", "Pre-raid BiS") end
  if kind == "raid" then return L("Raid-BiS", "Raid BiS") end
  if kind == "abs" then return "Absolute BiS" end
  return L("Stufe ", "Level ") .. lvl .. (own and L(" (deine)", " (yours)") or "")
end
local function SlotTitle(inv)
  local t = SLOT_TITLE[inv] or { "?", "?" }
  return L(t[1], t[2])
end

local function BuildPicks(cls, spec, kind, lvl)
  local picks, pending = {}, false
  if kind == "lvl" then
    local top = ns.TopByKey and ns.TopByKey(cls, spec, lvl, ns.db.filter == "instances", 8) or {}
    for key, t in pairs(top) do
      local arr = {}
      for _, m in ipairs(t) do
        local r = m.row
        local name, _, quality, ilvl = GetItemInfoF(m.id)
        if not name then pending = true; ns.RequestItem(m.id) end
        local nm = name or (ns.IS_DE and r[10] ~= "" and r[10]) or (r[9] ~= "" and r[9]) or ("#" .. m.id)
        local bis, pre, alt = ns.BisMarks(cls, spec, m.id, m.key)
        arr[#arr + 1] = { it = { id = m.id, n = nm, k = r[3], en = r[4], de = r[5], i = (r[7] ~= "" and r[7]) or nil, s = m.key, lv = true, bis = bis, pre = pre, alt = alt },
          q = quality or r[1], ilvl = ilvl, score = m.score, req = m.req, ord = #arr + 1, prio = 0 }
      end
      picks[key] = arr
    end
    return picks, pending
  end
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  local raid, abs = kind == "raid", kind == "abs"
  local minL = ns.LevelFilter().pre or 55
  local cnt = {}
  if list then
    for _, it in ipairs(list.items) do
      if ns.FactionOK(it.f) then
        local ok
        if abs then ok = IsAbsolute(it) elseif raid then ok = it.k == "raid" else ok = IsPreRaid(it) end
        local req = ReqLevel(it.id)
        if ok and kind == "pre" and req and req > 0 and req < minL then ok = false end
        if ok then
          local name, link, quality, ilvl = GetItemInfoF(it.id)
          if not name then pending = true; ns.RequestItem(it.id) end
          local t = picks[it.s]
          if not t then t = {}; picks[it.s] = t end
          cnt[it.s] = (cnt[it.s] or 0) + 1
          t[#t + 1] = { it = it, q = quality or GUESS_Q[it.k] or 3, ilvl = ilvl, req = req, ord = cnt[it.s], prio = 0,
            score = ns.ItemLevelScore(link or it.id, cls, spec, 60) }
        end
      end
    end
  end
  -- nach Punkten fuer die Skillung, hoechste zuerst (noch nicht geladene Teile ans Ende)
  for _, t in pairs(picks) do
    table.sort(t, function(a, b)
      local sa, sb = a.score or -1, b.score or -1
      if sa ~= sb then return sa > sb end
      return a.ord < b.ord
    end)
  end
  return picks, pending
end

-- beste Teile fuer einen Platz (mehrere Schluessel zusammen, z. B. Einhand + Zweihand), hoechstens 8
local function SlotPicks(picks, slot, kind)
  if #slot.keys == 1 then
    local t = picks[slot.keys[1]] or {}
    local out = {}
    for i = 1, math.min(8, #t) do out[i] = t[i] end
    return out
  end
  local all = {}
  for _, k in ipairs(slot.keys) do for _, e in ipairs(picks[k] or {}) do all[#all + 1] = e end end
  table.sort(all, function(a, b)
    if a.prio ~= b.prio then return a.prio < b.prio end
    local sa, sb = a.score or -1, b.score or -1
    if sa ~= sb then return sa > sb end
    if a.ord ~= b.ord then return a.ord < b.ord end
    return a.it.id < b.it.id
  end)
  for i = #all, 9, -1 do all[i] = nil end
  return all
end

local function Points(e)
  return e.score and (math.floor(e.score + 0.5) .. L(" Punkte", " points")) or L("lädt …", "loading …")
end
local function Badge(e, i, kind, extra)
  -- BiS-Teile tragen ihre Kennzeichnung als Text, alle anderen ihren Platz in der Liste
  return "|cffd8cfb8" .. (extra and (extra .. " · ") or "") .. "|r" .. (BisLabel(e.it) or ("|cffd8cfb8#" .. i .. "|r")) .. "|cffd8cfb8 · |r|cffffd100" .. Points(e) .. "|r" ..
    ((kind == "lvl" and e.req) and ("|cffd8cfb8 · " .. L("Stufe ", "lvl ") .. e.req .. "|r") or "")
end

local function Copy(e)
  local c = {}
  for k, v in pairs(e) do c[k] = v end
  return c
end

-- Unterschied zu deinem angelegten Teil in Prozent (nach Werten fuer die Skillung)
local function DiffNote(e, inv, cls, spec, lvl)
  if not (OwnView() or InspView()) then return nil end
  local link = GearLink(inv)
  if not link then
    if OwnView() then return "|cff7fa87f" .. L("Platz leer", "slot empty") .. "|r" end
    return nil
  end
  if GearID(inv) == e.it.id then return nil end
  local eq = ns.ItemLevelScore(link, cls, spec, lvl)
  if not (eq and eq > 0 and e.score) then return nil end
  local d = (e.score - eq) / eq * 100
  local who = InspView() and L(" zu seinem", " vs theirs") or L(" zu deinem", " vs yours")
  if d > 1 then return "|cff7fa87f+" .. math.floor(d + 0.5) .. " %|r|cffeee6d2" .. who .. "|r" end
  if d < -1 then return "|cffff7070" .. math.floor(d + 0.5) .. " %|r|cffeee6d2" .. who .. "|r" end
  return "|cfff2f2f2± 0 %|r|cffeee6d2" .. who .. "|r"
end

local function TwoHandWorn()
  local l = GearLink(16)
  if not l then return false end
  local _, _, _, loc = GetItemInfoInstantF(l)
  return loc == "INVTYPE_2HWEAPON"
end

-- Ringe an den Plaetzen: gruen = bestes Teil der Liste angelegt, gold = Upgrade moeglich
local function UpdateRings(g, picks, kind, lvl, cls, spec)
  local show = picks and (view.tab == "gear" or view.tab == "plan" or view.tab == "dungeons") and (OwnView() or InspView())
  for _, b in ipairs(g.slots) do
    local col, txt
    if show then
      local s = b.slot
      local arr = SlotPicks(picks, s, kind)
      local need = (s.keys[1] == "FINGER" or s.keys[1] == "TRINKET") and 2 or 1
      local id = GearID(s.inv)
      if #arr > 0 and not (s.inv == 17 and not id and TwoHandWorn()) then
        local inTop = false
        for i = 1, math.min(need, #arr) do if id and arr[i].it.id == id then inTop = true end end
        local eq = id and ns.ItemLevelScore(GearLink(s.inv), cls, spec, lvl)
        local ref = arr[math.min(need, #arr)].score
        if inTop or (eq and ref and eq >= ref * 0.99) then
          col = { 0.42, 0.62, 0.42 }
          txt = "|cff7fa87f" .. L("Bestes Teil dieser Liste angelegt", "Wearing the best item of this list") .. "|r"
        else
          col = { 1, 0.82, 0 }
          local best = arr[1]
          local nm = GetItemInfoF(best.it.id) or best.it.n or ("#" .. best.it.id)
          txt = "|cffffd100" .. L("Upgrade möglich: ", "Upgrade available: ") .. "|r" .. nm
        end
      end
    end
    for _, t in ipairs(b.ring) do
      if col then t:SetColorTexture(col[1], col[2], col[3], 1); t:Show() else t:Hide() end
    end
    b.ringText = txt
  end
end


-- Verzauberungen: Name im Spiel (deutsch/englisch), Beruf und Fundort
local function EnchantName(r)
  local sp = r[3]
  local n = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sp)) or (GetSpellInfo and GetSpellInfo(sp))
  if type(n) ~= "string" or n == "" then
    local c = ns.CRAFT and ns.CRAFT[r[4]]
    n = c and ((ns.IS_DE and c[10] ~= "" and c[10]) or c[9]) or r[6]
  end
  return n
end
local PROF_NAME = { Enchanting = { "Verzauberkunst", "Enchanting" }, Leatherworking = { "Lederverarbeitung", "Leatherworking" },
  Engineering = { "Ingenieurskunst", "Engineering" }, Blacksmithing = { "Schmiedekunst", "Blacksmithing" }, Tailoring = { "Schneiderei", "Tailoring" } }
local function EnchantKeys(slot)
  if slot.inv == 16 then
    if (OwnView() or InspView()) and TwoHandWorn() then return { "TWOHAND" } end
    return { "MAINHAND" }
  end
  return slot.keys
end
local function PutEnchants(g, hi, y, slot, cls, spec, lvl, n, compact)
  if not ns.BestEnchants then return hi, y end
  local list = ns.BestEnchants(cls, spec, EnchantKeys(slot), lvl, n or 3)
  if #list == 0 then return hi, y end
  if not compact then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffffd100" .. L("Beste Verzauberung für diesen Platz", "Best enchant for this slot") .. "|r", y - 6) - 6
  end
  for i, e in ipairs(list) do
    local r = e.row
    local c = ns.CRAFT and ns.CRAFT[r[4]]
    local prof = c and PROF_NAME[c[1]]
    local src = c and ((ns.IS_DE and c[7]) or c[6]) or ""
    local txt = (compact and ("|cffd8cfb8" .. SlotTitle(slot.inv) .. ":|r ") or ("|cffd8cfb8" .. i .. ".|r ")) ..
      "|cff80c0ff" .. EnchantName(r) .. "|r |cffffd100" .. math.floor(e.score + 0.5) .. L(" Punkte", " points") .. "|r" ..
      (r[8] and L(" (geschätzt)", " (estimated)") or "") ..
      "|cfff4eedc · " .. (prof and L(prof[1], prof[2]) or "") .. " " .. r[5] .. (src ~= "" and (" · " .. src) or "") .. "|r"
    hi = hi + 1
    y = y - PutHead(g, hi, txt, y, true)
  end
  return hi, y
end

-- Beste Dungeons (oder Schlachtzuege): wo du in dieser Liste die meisten Upgrades bekommst
local function RenderDungeons(g, picks, kind, lvl, own, cls, spec, loading)
  -- Absolute BiS kommen aus Dungeons und Schlachtzuegen
  local want = { raid = kind == "raid" or kind == "abs", dungeon = kind ~= "raid" }
  g.head:SetText((kind == "raid" and L("Beste Schlachtzüge", "Best raids") or kind == "abs" and L("Beste Instanzen", "Best instances") or L("Beste Dungeons", "Best dungeons")) .. " – " .. ListName(kind, lvl, own))
  local eqKnown = OwnView() or InspView()
  local function EqScore(key)
    local invs = (key == "TWOHAND" or key == "MAINHAND") and { 16 } or (ns.SLOT_INV[key] or {})
    local low
    for _, inv in ipairs(invs) do
      local l = GearLink(inv)
      local sc = l and ns.ItemLevelScore(l, cls, spec, lvl) or 0
      if not low or sc < low then low = sc end
    end
    return low or 0
  end
  local by = {}
  for key, arr in pairs(picks or {}) do
    local eq = eqKnown and EqScore(key) or nil
    local grp = (key == "TWOHAND") and "MAINHAND" or key
    for _, e in ipairs(arr) do
      if want[e.it.k] and e.it.i and e.score then
        local gain
        if eq == nil then gain = 0.0001
        elseif eq <= 0 then gain = 1
        elseif e.score > eq * 1.01 and not (ns.IsEquippedID and ns.IsEquippedID(e.it.id)) then gain = math.min(1, (e.score - eq) / eq) end
        if gain then
          local d = by[e.it.i]
          if not d then d = { name = InstName(e.it.i) or e.it.i, slots = {}, sum = 0, n = 0 }; by[e.it.i] = d end
          local cur = d.slots[grp]
          if not cur or gain > cur.gain then
            if cur then d.sum = d.sum - cur.gain else d.n = d.n + 1 end
            d.slots[grp] = { gain = gain, e = e, key = key }
            d.sum = d.sum + gain
          end
        end
      end
    end
  end
  local list = {}
  for _, d in pairs(by) do list[#list + 1] = d end
  table.sort(list, function(a, b) if a.sum ~= b.sum then return a.sum > b.sum end if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffeee6d2" .. (eqKnown and
    L("Wo du in dieser Liste die meisten Upgrades bekommst: pro Instanz die Teile, die besser sind als deine, mit Prozent. Beste Instanz zuerst.", "Where you get the most upgrades in this list: per instance the items that beat yours, with percent. Best instance first.") or
    L("Welche Instanzen die meisten Teile dieser Liste haben.", "Which instances have the most items of this list.")) .. "|r", y, true)
  for i = 1, math.min(8, #list) do
    local d = list[i]
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffffd100" .. i .. ". " .. d.name .. "|r |cfff4eedc– " .. d.n .. (d.n == 1 and L(" Upgrade", " upgrade") or L(" Upgrades", " upgrades")) ..
      (eqKnown and (L(" · zusammen +", " · together +") .. math.floor(d.sum * 100 + 0.5) .. " %") or "") .. "|r", y - 4) - 4
    local arr = {}
    for _, v in pairs(d.slots) do arr[#arr + 1] = v end
    table.sort(arr, function(a, b) return a.gain > b.gain end)
    for _, v in ipairs(arr) do
      local e = Copy(v.e)
      local inv = (ns.SLOT_INV[v.key] and ns.SLOT_INV[v.key][1]) or 16
      e.note = DiffNote(e, inv, cls, spec, lvl)
      e.badge = Badge(e, 1, kind, SlotTitle(inv)):gsub("|cffd8cfb8#1|r|cffd8cfb8 · |r", "")
      e.detail = { e = e, inv = inv, n = 1, i = 1, kind = kind, lvl = lvl, own = own, fromDung = true }
      ri = ri + 1
      PlaceRow(g, ri, e, y)
      y = y - 48
    end
  end
  if #list == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (loading and L("Teile werden geladen …", "Loading items …") or
      L("In dieser Liste gibt es keine Upgrades aus Instanzen für dich.", "No instance upgrades for you in this list.")) .. "|r", y)
  end
  FinishList(g, ri, hi, y)
end

-- rechts: die besten 8 Teile fuer den gewaehlten Platz
local function RenderSlotTop(g, slot, picks, kind, lvl, own, cls, spec, loading)
  local arr = SlotPicks(picks, slot, kind)
  g.head:SetText(SlotTitle(slot.inv) .. " – " .. ListName(kind, lvl, own))
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffeee6d2" .. L("Die besten Teile für diesen Platz, beste zuerst, nach Werten für ", "The best items for this slot, best first, by stats for ") ..
    ns.ClassSpecText(cls, spec) .. L(". % = besser oder schwächer als dein angelegtes Teil. Klick auf ein Teil: wo und wie du es bekommst.",
      ". % = better or weaker than what you wear. Click an item: where and how to get it.") .. "|r", y, true)
  for i, e0 in ipairs(arr) do
    local e = Copy(e0)
    e.rank = i
    e.note = DiffNote(e, slot.inv, cls, spec, lvl)
    e.badge = Badge(e, i, kind)
    e.detail = { e = e, inv = slot.inv, n = #arr, i = i, kind = kind, lvl = lvl, own = own }
    ri = ri + 1
    PlaceRow(g, ri, e, y)
    y = y - 48
  end
  if ri == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (loading and L("Teile werden geladen …", "Loading items …") or
      L("Für diesen Platz gibt es in dieser Liste nichts. Probier eine andere Liste oben.", "Nothing for this slot in this list. Try another list above.")) .. "|r", y)
  end
  hi, y = PutEnchants(g, hi, y, slot, cls, spec, lvl, 3)
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffd8cfb8" .. L("Alle Plätze dieser Liste auf einen Blick: Knopf „Alle Plätze“ links.", "All slots of this list at a glance: the “All slots” button on the left.") .. "|r", y - 6, true) - 6
  FinishList(g, ri, hi, y)
end

-- Alle Plaetze: bestes Teil (bei Ringen und Schmuck die besten zwei) je Platz
local function RenderOverview(g, picks, kind, lvl, own, cls, spec, loading)
  g.head:SetText(L("Alle Plätze", "All slots") .. " – " .. ListName(kind, lvl, own))
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffeee6d2" .. L("Das beste Teil für jeden Platz in dieser Liste. % = Unterschied zu deinem Teil. Klick auf ein Teil: wo und wie du es bekommst. Klick auf einen Platz links: die besten 8 dafür.",
    "The best item for every slot in this list. % = difference to yours. Click an item: where and how to get it. Click a slot on the left: the best 8 for it.") .. "|r", y, true)
  for _, s in ipairs(SLOTS) do
    if s.inv ~= 12 and s.inv ~= 14 then
      local arr = SlotPicks(picks, s, kind)
      local need = (s.keys[1] == "FINGER" or s.keys[1] == "TRINKET") and 2 or 1
      for which = 1, math.min(need, #arr) do
        local e = Copy(arr[which])
        local inv = s.inv + which - 1
        e.rank = which
        e.note = DiffNote(e, inv, cls, spec, lvl)
        e.badge = Badge(e, which, kind, SlotTitle(inv))
        e.detail = { e = e, inv = inv, n = #arr, i = which, kind = kind, lvl = lvl, own = own, fromAll = true }
        ri = ri + 1
        PlaceRow(g, ri, e, y)
        y = y - 48
      end
    end
  end
  if ri == 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (loading and L("Teile werden geladen …", "Loading items …") or L("Für diese Liste gibt es keine Teile.", "No items for this list.")) .. "|r", y)
  end
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffffd100" .. L("Verzauberungen", "Enchants") .. "|r", y - 6) - 6
  for _, s in ipairs(SLOTS) do
    if s.inv ~= 12 and s.inv ~= 14 then hi, y = PutEnchants(g, hi, y, s, cls, spec, lvl, 1, true) end
  end
  FinishList(g, ri, hi, y)
end

-- Absolute BiS: alle Teile aller Plaetze auf einmal, egal welcher Platz links gewaehlt ist
local function RenderAbsolute(g, picks, kind, lvl, own, cls, spec, loading)
  g.head:SetText(ListName(kind, lvl, own) .. " – " .. ns.ClassSpecText(cls, spec))
  local y, ri, hi = -4, 0, 0
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffeee6d2" .. L("Alle absoluten BiS-Teile für diese Skillung, nach Platz geordnet. % = Unterschied zu deinem Teil. Klick auf ein Teil: wo und wie du es bekommst.",
    "Every absolute BiS item for this spec, sorted by slot. % = difference to yours. Click an item: where and how to get it.") .. "|r", y, true)
  local missing = {}
  for _, s in ipairs(SLOTS) do
    if s.inv ~= 12 and s.inv ~= 14 then
      local arr = SlotPicks(picks, s, kind)
      local pair = s.keys[1] == "FINGER" or s.keys[1] == "TRINKET"
      for i, e0 in ipairs(arr) do
        local e = Copy(e0)
        local inv = (pair and i == 2) and s.inv + 1 or s.inv
        e.rank = i
        e.note = DiffNote(e, inv, cls, spec, lvl)
        e.badge = Badge(e, i, kind, SlotTitle(inv))
        e.detail = { e = e, inv = inv, n = #arr, i = i, kind = kind, lvl = lvl, own = own, fromAbs = true }
        ri = ri + 1
        PlaceRow(g, ri, e, y)
        y = y - 48
      end
      -- Schildhand und Distanz bleiben je nach Klasse und Waffe zu Recht leer
      if #arr == 0 and s.inv ~= 17 and s.inv ~= 18 then missing[#missing + 1] = SlotTitle(s.inv) end
    end
  end
  if #missing > 0 then
    hi = hi + 1
    y = y - PutHead(g, hi, "|cffe2d9c4" .. (loading and ri == 0 and L("Teile werden geladen …", "Loading items …") or
      (L("Noch kein Absolute BiS eingetragen: ", "No absolute BiS listed yet: ") .. table.concat(missing, ", ") ..
      L(". Schau dafür in die Listen Pre-Raid und Raid.", ". Check the pre-raid and raid lists for these."))) .. "|r", y - 6, true) - 6
  end
  FinishList(g, ri, hi, y)
end

local function DetailButton(g, key, w)
  if not g.dbtn[key] then g.dbtn[key] = Button(g.child, w, "") end
  return g.dbtn[key]
end

-- eigene Seite fuer ein Teil: wie bekommst du es, wo ist es, wie gut ist es
local function RenderDetail(g, d, cls, spec)
  local e, it = d.e, d.e.it
  local name, link = GetItemInfoF(it.id)
  name = name or it.n or ("#" .. it.id)
  g.head:SetText("|c" .. QualityHex(e.q) .. name .. "|r")
  local y, ri, hi = -4, 0, 0
  local back = DetailButton(g, "dBack", 250)
  back:SetText("< " .. (d.fromAbs and "Absolute BiS" or d.fromAll and L("Alle Plätze", "All slots") or (d.fromDung and L("Beste Dungeons", "Best dungeons")) or (SlotTitle(d.inv) .. " · " .. d.n .. L(" Teile", " items"))))
  back:SetScript("OnClick", function()
    view.detail = nil
    if d.fromAll then view.tab = "plan" elseif d.fromDung then view.tab = "dungeons" end
    ns.UpdateWindow(false)
  end)
  back:ClearAllPoints(); back:SetPoint("TOPLEFT", 6, y - 2); back:Show()
  y = y - 32
  local shown = Copy(e)
  shown.detail = nil
  ri = 1
  PlaceRow(g, ri, shown, y)
  y = y - 54
  local kind = KIND[it.k] or KIND.drop
  local src = (ns.IS_DE and it.de or it.en) or ""
  local where = InstName(it.i)
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffffd100" .. L("So bekommst du es", "How to get it") .. "|r", y)
  local lines = { L("Art: ", "Type: ") .. "|c" .. kind[3] .. L(kind[1], kind[2]) .. "|r" }
  if src ~= "" then lines[#lines + 1] = L("Fundort: ", "Source: ") .. "|cffffffff" .. src .. "|r" end
  if where and not src:find(where, 1, true) then lines[#lines + 1] = L("Ort: ", "Place: ") .. "|cffffffff" .. where .. "|r" end
  if e.req and e.req > 0 then lines[#lines + 1] = L("Benötigt Stufe ", "Requires level ") .. e.req end
  local rl = ns.RecipeLines and ns.RecipeLines(it.id)
  if rl then for _, l in ipairs(rl) do lines[#lines + 1] = l end end
  for _, l in ipairs(lines) do
    hi = hi + 1
    y = y - PutHead(g, hi, "|cfff4eedc" .. l .. "|r", y, true)
  end
  y = y - 6
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffffd100" .. L("Wie gut ist es?", "How good is it?") .. "|r", y)
  local good = { L("Platz ", "Rank ") .. d.i .. L(" von ", " of ") .. d.n .. L(" in der Liste ", " in the list ") .. ListName(d.kind, d.lvl, d.own) }
  if e.score then good[#good + 1] = L("Wertung für ", "Score for ") .. ns.ClassSpecText(cls, spec) .. ": " .. math.floor(e.score + 0.5) end
  local note = DiffNote(e, d.inv, cls, spec, d.lvl)
  if note then good[#good + 1] = L("Vergleich: ", "Compared: ") .. note end
  if it.bis and not it.alt then good[#good + 1] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t |cffffd100" .. L("Absolute BiS für diese Skillung", "Absolute BiS for this spec") .. "|r"
  elseif it.pre and not it.alt then good[#good + 1] = "|cff70b0ff" .. L("Pre-Raid-BiS für diese Skillung", "Pre-raid BiS for this spec") .. "|r" end
  for _, l in ipairs(good) do
    hi = hi + 1
    y = y - PutHead(g, hi, "|cfff4eedc" .. l .. "|r", y, true)
  end
  y = y - 8
  local pin = DetailButton(g, "dPin", 150)
  pin:SetText(L("Kartennadel setzen", "Set map pin"))
  pin:SetScript("OnClick", function() if ns.PinItem then ns.PinItem(it, name) end end)
  pin:ClearAllPoints(); pin:SetPoint("TOPLEFT", 6, y); pin:Show()
  if ns.CanPin and ns.CanPin(it) then pin:Enable() else pin:Disable() end
  local try = DetailButton(g, "dTry", 120)
  try:SetText(L("Anprobieren", "Try on"))
  try:SetScript("OnClick", function()
    local l2 = select(2, GetItemInfoF(it.id))
    if l2 and win and win.model and win.model.TryOn then pcall(win.model.TryOn, win.model, l2) end
  end)
  try:ClearAllPoints(); try:SetPoint("LEFT", pin, "RIGHT", 6, 0); try:Show()
  y = y - 30
  hi = hi + 1
  y = y - PutHead(g, hi, "|cffd8cfb8" .. L("Umschalt-Klick auf das Symbol: Link in den Chat · Rechtsklick: Wunschliste", "Shift-click the icon: link to chat · Right-click: wish list") .. "|r", y, true)
  FinishList(g, ri, hi, y)
end

function ns.OpenDetail(d)
  view.detail = d
  if view.tab == "plan" or view.tab == "dungeons" then view.tab = "gear" end
  ns.UpdateWindow(false)
end

------------------------------------------------------------
-- Charakter-Feld: Reiter Verzaub. und Werte
------------------------------------------------------------
local STAT_NAMES = {
  { "sta", "Ausdauer", "Stamina" }, { "str", "Stärke", "Strength" }, { "agi", "Beweglichkeit", "Agility" },
  { "int", "Intelligenz", "Intellect" }, { "spi", "Willenskraft", "Spirit" }, { "armor", "Rüstung", "Armor" },
  { "ap", "Angriffskraft", "Attack power" }, { "rap", "Distanz-Angriffskraft", "Ranged attack power" },
  { "sp", "Zaubermacht", "Spell power" }, { "damageDone", "Zauberschaden", "Spell damage" }, { "heal", "Heilung", "Healing" },
  { "hit", "Trefferchance", "Hit chance", "%" }, { "crit", "Kritische Treffer", "Critical strike", "%" },
  { "spellHit", "Zaubertreffer", "Spell hit", "%" }, { "spellCrit", "Kritische Zauber", "Spell crit", "%" },
  { "defense", "Verteidigung", "Defense" }, { "dodge", "Ausweichen", "Dodge", "%" }, { "parry", "Parieren", "Parry", "%" },
  { "blockPct", "Blocken", "Block", "%" }, { "blockValue", "Blockwert", "Block value" }, { "mp5", "Mana alle 5 Sek.", "Mana per 5 sec" },
  { "dps", "Waffen-DPS", "Weapon DPS" },
}
local STAT_LABEL = {}
for _, t in ipairs(STAT_NAMES) do STAT_LABEL[t[1]] = t end
local SCHOOL_DE = { spFire = "Feuerschaden", spFrost = "Frostschaden", spShadow = "Schattenschaden", spNature = "Naturschaden", spArcane = "Arkanschaden", spHoly = "Heiligschaden" }

local function StatText(stats)
  local t = {}
  for k, v in pairs(stats) do
    local lab = STAT_LABEL[k]
    local name
    if lab then name = L(lab[2], lab[3])
    elseif k == "wdmg" then name = L("Waffenschaden", "weapon damage")
    elseif SCHOOL_DE[k] then name = L(SCHOOL_DE[k], k:sub(3) .. " damage") end
    if name then t[#t + 1] = "+" .. v .. ((lab and lab[4]) or "") .. " " .. name end
  end
  table.sort(t)
  return table.concat(t, ", ")
end

local function PaneRow(lp, i)
  local r = lp.rows[i]
  if r then return r end
  local w = LEFT_W - 44
  r = CreateFrame("Frame", nil, lp.child)
  r:SetSize(w, 34)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.a = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); r.a:SetPoint("LEFT", 4, 0); r.a:SetWidth(64); r.a:SetJustifyH("LEFT"); r.a:SetWordWrap(false)
  r.b = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.b:SetPoint("TOPLEFT", 70, -3); r.b:SetWidth(w - 160); r.b:SetJustifyH("LEFT"); r.b:SetWordWrap(false)
  r.c = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.c:SetPoint("TOPLEFT", r.b, "BOTTOMLEFT", 0, -1); r.c:SetWidth(w - 160); r.c:SetJustifyH("LEFT"); r.c:SetWordWrap(false)
  r.d = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); r.d:SetPoint("TOPRIGHT", -4, -3); r.d:SetJustifyH("RIGHT"); r.d:SetWidth(86); r.d:SetWordWrap(false)
  r.e = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.e:SetPoint("TOPRIGHT", r.d, "BOTTOMRIGHT", 0, -1); r.e:SetJustifyH("RIGHT"); r.e:SetWidth(86); r.e:SetWordWrap(false)
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    for j, l in ipairs(self.tip) do if j == 1 then GameTooltip:SetText(l) else GameTooltip:AddLine(l, 1, 1, 1, true) end end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  lp.rows[i] = r
  return r
end
-- Zeile: kompakt (Werte-Tabelle) oder hoch (Verzauberungen)
local function PanePut(lp, i, y, h, a, b, c, d, e, tip)
  local r = PaneRow(lp, i)
  r:SetHeight(h)
  r.bg:SetColorTexture(1, 0.92, 0.75, (i % 2 == 0) and 0.06 or 0.025)
  r.a:SetText(a or ""); r.b:SetText(b or ""); r.c:SetText(c or ""); r.d:SetText(d or ""); r.e:SetText(e or "")
  r.b:ClearAllPoints(); r.b:SetWidth(LEFT_W - 44 - 160); r.b:SetJustifyH("LEFT")
  if c then r.b:SetPoint("TOPLEFT", 70, -3) else r.b:SetPoint("LEFT", 70, 0) end
  r.c:ClearAllPoints(); r.c:SetPoint("TOPLEFT", r.b, "BOTTOMLEFT", 0, -1); r.c:SetWidth(LEFT_W - 44 - 160); r.c:SetJustifyH("LEFT")
  r.d:ClearAllPoints(); r.d:SetWidth(86)
  if e then r.d:SetPoint("TOPRIGHT", -4, -3) else r.d:SetPoint("RIGHT", -4, 0) end
  r.e:ClearAllPoints(); r.e:SetPoint("TOPRIGHT", r.d, "BOTTOMRIGHT", 0, -1); r.e:SetWidth(86); r.e:SetJustifyH("RIGHT")
  r.tip = tip
  r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:Show()
  return y - h - 1
end

local ENCH_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 7, 8, 16, 17, 18 }
local function RenderEnchPane(g, lp, cls, spec, lvl, kind, own)
  lp.title:SetText(L("Beste Verzauberungen für deine Ausrüstung", "Best enchants for your gear"))
  lp.sub:SetText("|cffeee6d2" .. L("Die beste Verzauberung je Platz, die du bis ", "The best enchant per slot you can get up to ") .. ListName(kind, lvl, own) ..
    L(" bekommen kannst, in Punkten für deine Skillung. Zeig auf eine Zeile für den Fundort.", ", in points for your spec. Hover a row for the source.") .. "|r")
  local y, i = 0, 0
  local eqKnown = OwnView() or InspView()
  for _, inv in ipairs(ENCH_SLOTS) do
    local slot = SLOT_BY_INV[inv]
    if slot and not (inv == 17 and eqKnown and TwoHandWorn()) then
      local best = ns.BestEnchants and ns.BestEnchants(cls, spec, EnchantKeys(slot), lvl, 1) or {}
      local b = best[1]
      local d, e, nm, sub, tip = "", nil, nil, nil, nil
      if b then
        local r = b.row
        nm = "|cffc8a0ff" .. EnchantName(r) .. "|r"
        sub = "|cfff4eedc" .. StatText(r[7]) .. (r[8] and L(" (geschätzt)", " (estimated)") or "") .. "|r"
        d = "|cffffd100+" .. string.format("%.1f", b.score) .. "|r"
        local c = ns.CRAFT and ns.CRAFT[r[4]]
        local prof = c and PROF_NAME[c[1]]
        tip = { EnchantName(r), (prof and L(prof[1], prof[2]) or "") .. " " .. r[5], c and ((ns.IS_DE and c[7]) or c[6]) or nil }
        if eqKnown then
          local link = GearLink(inv)
          local cur = link and tonumber(link:match("item:%d+:(%d+)")) or 0
          if not link then e = "|cffe2d9c4" .. L("Platz leer", "slot empty") .. "|r"
          elseif cur == r[2] then e = "|cff7fa87f" .. L("verzaubert", "enchanted") .. "|r"
          elseif cur > 0 then
            local other
            for _, x in ipairs(ns.ENCH or {}) do if x[2] == cur then other = x break end end
            e = "|cffe8c878" .. L("andere Verzauberung", "other enchant") .. "|r"
            if other then tip[#tip + 1] = L("Jetzt drauf: ", "Current: ") .. EnchantName(other) .. " (" .. math.floor(ns.EnchantScore(other[7], cls, spec, other[1]) + 0.5) .. L(" Punkte)", " points)") end
          else e = "|cffd88a8a" .. L("nicht verzaubert", "not enchanted") .. "|r" end
        end
      else
        nm = "|cffe2d9c4" .. L("Noch keine mit Werten", "None with stats yet") .. "|r"
      end
      i = i + 1
      y = PanePut(lp, i, y, 28, "|cffd8cfb8" .. SlotTitle(inv):upper():gsub("ü", "Ü"):gsub("ö", "Ö"):gsub("ä", "Ä") .. "|r", nm, sub, d, e, tip)
    end
  end
  return i, y
end

-- Summe der Werte ueber alle Plaetze
local function AddStats(sum, stats)
  if not stats then return end
  for k, v in pairs(stats) do if type(v) == "number" and STAT_LABEL[k] then sum[k] = (sum[k] or 0) + v end end
end
local function PickStats(e)
  local r = ns.LV and ns.LV[e.it.id]
  if r and next(r[6]) then return r[6] end
  local link = select(2, GetItemInfoF(e.it.id))
  return link and ns.LevelStatsOf(link) or nil
end
local function RenderStatsPane(g, lp, cls, spec, lvl, kind, own, picks)
  lp.title:SetText(L("Deine Werte", "Your stats"))
  lp.sub:SetText("|cffeee6d2" .. L("Oben dein Charakter jetzt, darunter: angelegt gegen dein Bestes aus der Liste ", "Your character now on top, below: worn against your best from the list ") .. ListName(kind, lvl, own) .. ".|r")
  local y, i = 0, 0
  local function Head(txt)
    i = i + 1
    y = PanePut(lp, i, y - (i > 0 and 4 or 0), 16, nil, "|cffffd100" .. txt .. "|r")
    local r = lp.rows[i]; r.b:ClearAllPoints(); r.b:SetPoint("LEFT", 4, 0); r.b:SetWidth(LEFT_W - 60)
  end
  local function Line(a, b, c, d)
    i = i + 1
    local r = PaneRow(lp, i)
    r.b:SetWidth(LEFT_W - 150)
    y = PanePut(lp, i, y, 15, nil, a, nil, d)
    r.b:ClearAllPoints(); r.b:SetPoint("LEFT", 4, 0); r.b:SetWidth(112)
    r.c:ClearAllPoints(); r.c:SetPoint("LEFT", 116, 0); r.c:SetWidth(52); r.c:SetJustifyH("RIGHT"); r.c:SetText(b or "")
    r.e:ClearAllPoints(); r.e:SetPoint("LEFT", 170, 0); r.e:SetWidth(52); r.e:SetJustifyH("RIGHT"); r.e:SetText(c or "")
    r.d:ClearAllPoints(); r.d:SetPoint("RIGHT", -4, 0); r.d:SetWidth(58); r.d:SetJustifyH("RIGHT")
  end
  if OwnView() then
    Head(L("Dein Charakter jetzt", "Your character now"))
    local function Try(f, ...) local ok, a, b2, c2 = pcall(f, ...); if ok then return a, b2, c2 end end
    local names = { L("Stärke", "Strength"), L("Beweglichkeit", "Agility"), L("Ausdauer", "Stamina"), L("Intelligenz", "Intellect"), L("Willenskraft", "Spirit") }
    for s2 = 1, 5 do
      local _, eff = Try(UnitStat, "player", s2)
      if eff then Line(names[s2], "|cffffffff" .. math.floor(eff) .. "|r") end
    end
    local hp = Try(UnitHealthMax, "player"); if hp then Line(L("Gesundheit", "Health"), "|cffffffff" .. hp .. "|r") end
    local mp = Try(UnitPowerMax, "player", 0); if mp and mp > 0 then Line(L("Mana", "Mana"), "|cffffffff" .. mp .. "|r") end
    local _, arm = Try(UnitArmor, "player"); if arm then Line(L("Rüstung", "Armor"), "|cffffffff" .. math.floor(arm) .. "|r") end
    local base, pos, neg = Try(UnitAttackPower, "player"); if base then Line(L("Angriffskraft", "Attack power"), "|cffffffff" .. math.floor(base + (pos or 0) + (neg or 0)) .. "|r") end
    local cr = GetCritChance and Try(GetCritChance); if cr then Line(L("Kritische Treffer", "Critical strike"), "|cffffffff" .. string.format("%.1f%%", cr) .. "|r") end
    local sc = GetSpellCritChance and Try(GetSpellCritChance, 2); if sc and sc > 0 then Line(L("Kritische Zauber", "Spell crit"), "|cffffffff" .. string.format("%.1f%%", sc) .. "|r") end
    local sd = GetSpellBonusDamage and Try(GetSpellBonusDamage, 2); if sd and sd > 0 then Line(L("Zaubermacht", "Spell power"), "|cffffffff" .. sd .. "|r") end
    local hl = GetSpellBonusHealing and Try(GetSpellBonusHealing); if hl and hl > 0 then Line(L("Heilung", "Healing"), "|cffffffff" .. hl .. "|r") end
  end
  -- angelegt gegen das Beste der Liste
  local now, best, sNow, sBest = {}, {}, 0, 0
  local eqKnown = OwnView() or InspView()
  for _, s in ipairs(SLOTS) do
    if eqKnown then
      local l = GearLink(s.inv)
      if l then AddStats(now, ns.LevelStatsOf(l)); sNow = sNow + (ns.ItemLevelScore(l, cls, spec, lvl) or 0) end
    end
  end
  local twoBest = false
  for _, s in ipairs(SLOTS) do
    if picks and not (s.inv == 17 and twoBest) then
      local arr = SlotPicks(picks, s, kind)
      local which = (s.inv == 12 or s.inv == 14) and 2 or 1
      local e = arr[which]
      if e then
        if s.inv == 16 and e.it.s == "TWOHAND" then twoBest = true end
        AddStats(best, PickStats(e)); sBest = sBest + (e.score or 0)
      end
    end
  end
  Head(L("Angelegt gegen dein Bestes", "Worn against your best"))
  Line("|cffd8cfb8" .. L("WERT", "STAT") .. "|r", "|cffd8cfb8" .. (eqKnown and L("JETZT", "NOW") or "") .. "|r", "|cffd8cfb8" .. L("BESTES", "BEST") .. "|r", "|cffd8cfb8" .. L("ÄNDERUNG", "CHANGE") .. "|r")
  local function Fmt(v, pct) if not v then return "0" end if pct then return string.format("%.1f%%", v) end return tostring(math.floor(v + 0.5)) end
  for _, t in ipairs(STAT_NAMES) do
    local a, b = now[t[1]], best[t[1]]
    if (a and a ~= 0) or (b and b ~= 0) then
      local diff = (b or 0) - (a or 0)
      local dtxt = ""
      if eqKnown then
        if diff > 0.05 then dtxt = "|cff7fa87f+" .. Fmt(diff, t[4]) .. "|r" elseif diff < -0.05 then dtxt = "|cffd88a8a-" .. Fmt(-diff, t[4]) .. "|r" end
      end
      Line(L(t[2], t[3]), eqKnown and ("|cffffffff" .. Fmt(a, t[4]) .. "|r") or "", "|cffffffff" .. Fmt(b, t[4]) .. "|r", dtxt)
    end
  end
  local dScore = sBest - sNow
  Line("|cffffd100" .. L("Punkte", "Points") .. "|r", eqKnown and ("|cffffd100" .. math.floor(sNow + 0.5) .. "|r") or "", "|cffffd100" .. math.floor(sBest + 0.5) .. "|r",
    eqKnown and ((dScore >= 0 and "|cff7fa87f+" or "|cffd88a8a-") .. math.floor(math.abs(dScore) + 0.5) .. "|r") or "")
  return i, y
end

local function UpdateCharPane(g, cls, spec, kind, lvl, own, picks)
  local mode = view.lmode or "gear"
  for _, b in ipairs(g.ltabs) do
    b:SetText(L(b.de, b.en))
    if b.key == mode then b:LockHighlight() else b:UnlockHighlight() end
  end
  local lp = g.lpane
  -- Modell und Plaetze ausblenden, solange Verzaub. oder Werte offen ist
  local covered = mode ~= "gear"
  g.model:SetShown(not covered)
  for _, b in ipairs(g.slots) do b:SetShown(not covered) end
  for _, w in ipairs({ g.reset, g.overview, g.dung, g.spec, g.who }) do if w and covered then w:Hide() elseif w then w:Show() end end
  if covered then g.plate:Hide() end
  if not covered then lp:Hide(); return end
  lp:Show()
  local ok, n, y
  if mode == "ench" then ok, n, y = pcall(RenderEnchPane, g, lp, cls, spec, lvl, kind, own)
  else ok, n, y = pcall(RenderStatsPane, g, lp, cls, spec, lvl, kind, own, picks) end
  if not ok then ns.ReportError(L("Charakter", "character"), n); n, y = 0, 0 end
  for j = n + 1, #lp.rows do lp.rows[j]:Hide() end
  lp.child:SetHeight(-y + 8)
end

local function UpdateGearView(g)
  local cls, spec = ViewClass(), ViewSpec()
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  local slot = SLOT_BY_INV[view.inv] or SLOTS[1]
  -- Plaetze links
  for _, b in ipairs(g.slots) do
    local s = b.slot
    local id, link = GearID(s.inv), GearLink(s.inv)
    local isBiS = false
    if id and InspView() then
      local _, _, b = ns.RankIn(cls, spec, id)
      isBiS = b and true or false
    elseif id then
      local mine = ns.BiSHits(id)
      isBiS = mine and (cls == ns.player.class) and true or false
    end
    if id then
      b.icon:SetTexture(ItemIcon(id))
      b.icon:SetDesaturated(false)
      local _, _, q = GetItemInfoF(link or id)
      local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
      if c and q >= 2 then b.border:SetVertexColor(c.r, c.g, c.b); b.border:Show() else b.border:Hide() end
    else
      -- fremde Klasse oder leer: BiS-Teil als blasses Symbol
      local bisId
      if list then
        for _, it in ipairs(list.items) do
          if it.bis and not it.alt and ns.FactionOK(it.f) then
            for _, k in ipairs(s.keys) do if it.s == k then bisId = bisId or it.id end end
          end
        end
      end
      if bisId and not OwnView() and not InspView() then
        b.icon:SetTexture(ItemIcon(bisId)); b.icon:SetDesaturated(false)
      else
        b.icon:SetTexture(b.emptyTex); b.icon:SetDesaturated(true)
      end
      b.border:Hide()
    end
    b.itemID = id
    b.star:SetShown(isBiS)
    -- Absolute BiS zeigt alle Plaetze, dort ist keiner ausgewaehlt
    b.sel:SetShown(s.inv == view.inv and not (view.tab == "gear" and ns.GearList() == "abs"))
  end
  g.spec:SetText(ns.ClassSpecText(cls, spec))
  do
    local name, lvlW, fac
    if InspView() then
      name = view.insp.name
      local u = view.insp.unit
      if u and UnitExists(u) then lvlW = UnitLevel(u); fac = UnitFactionGroup(u) end
    elseif OwnView() then
      name = UnitName("player"); lvlW = UnitLevel("player"); fac = UnitFactionGroup("player")
    end
    if name then
      local facTxt = (fac == "Alliance" and "|cff6fa8ff" .. L("Allianz", "Alliance") .. "|r") or (fac == "Horde" and "|cffe06060" .. L("Horde", "Horde") .. "|r") or nil
      g.who:SetText("|c" .. ns.ClassColor(cls) .. name .. "|r" .. (lvlW and ("|cfff4eedc · " .. L("Stufe ", "Level ") .. lvlW .. "|r") or "") ..
        (facTxt and ("|cfff4eedc · |r" .. facTxt) or ""))
      g.who:Show()
    else
      g.who:SetText(""); g.who:Hide()
    end
  end
  g.search.ph:SetText(L("Suchen …", "Search …"))
  g.search.SearchHint()
  if ns.db.filter == "instances" then g.fInst:LockHighlight(); g.fAll:UnlockHighlight() else g.fAll:LockHighlight(); g.fInst:UnlockHighlight() end
  for _, b in pairs(g.dbtn) do b:Hide() end
  if view.tab == "preraid" or view.tab == "raidbis" then
    ns.LevelFilter().glist = (view.tab == "raidbis") and "raid" or "pre"
    view.tab = "gear"
  end
  local kind, lvl, own = ns.GearList()
  local gearish = view.tab == "gear" or view.tab == "plan" or view.tab == "dungeons"
  g.bar:SetShown(gearish)
  g.lv:SetShown(view.tab == "level")
  g.sub:Hide()
  g.fAll:SetShown(gearish and kind == "lvl"); g.fInst:SetShown(gearish and kind == "lvl")
  for _, b in ipairs(g.tog) do b:SetShown(view.tab == "level") end
  g.search:SetShown(view.tab ~= "plan" and view.tab ~= "dungeons")
  local bar = g.bar
  bar.num:SetText(lvl)
  bar.mine:SetText(L("Meine", "Mine"))
  if kind == "lvl" and own then bar.mine:LockHighlight() else bar.mine:UnlockHighlight() end
  for _, b in ipairs(bar.lists) do
    if b.kind == "pre" then b:SetText(L("Pre-Raid", "Pre-raid")) elseif b.kind == "raid" then b:SetText("Raid") elseif b.kind == "abs" then b:SetText("Absolute BiS") end
    if b.kind == kind and (kind ~= "lvl" or (not own and b.lvl == lvl)) then b:LockHighlight() else b:UnlockHighlight() end
  end
  g.plate:SetShown(gearish)
  g.plate.text:SetText(L("Liste: ", "List: ") .. ListName(kind, lvl, own))
  local picks, pending
  if gearish then picks, pending = BuildPicks(cls, spec, kind, lvl) end
  UpdateRings(g, picks, kind, lvl, cls, spec)
  if gearish then
    local okP, picksP = true, picks
    if not picksP then okP, picksP = pcall(BuildPicks, cls, spec, kind, lvl) end
    UpdateCharPane(g, cls, spec, kind, lvl, own, okP and picksP or nil)
  else
    UpdateCharPane(g, cls, spec, kind, lvl, own, picks)
  end
  if view.tab == "plan" then
    RenderOverview(g, picks, kind, lvl, own, cls, spec, pending)
    return pending
  end
  if view.tab == "dungeons" then
    local okD, errD = pcall(RenderDungeons, g, picks, kind, lvl, own, cls, spec, pending)
    if not okD then ns.ReportError(L("Dungeons", "dungeons"), errD) end
    return pending
  end
  if view.tab == "level" then
    g.lv.minDown:Show(); g.lv.minText:Show(); g.lv.minUp:Show(); g.lv.to:Show()
    return RenderLevel(g, view.search and #view.search >= 2 and view.search:lower() or nil)
  end
  if view.search and #view.search >= 2 then return RenderSearch(g, view.search:lower()) end
  if view.tab == "sets" then
    local ok, res = pcall(RenderSets, g)
    if ok then return res end
    ns.ReportError(L("Sets", "Sets"), res)
    local hi = 1
    local y = -4 - PutHead(g, hi, "|cffe2d9c4" .. L("Sets konnten nicht gelesen werden – bitte /reload.", "Could not read the sets – please /reload.") .. "|r", -4)
    FinishList(g, 0, hi, y)
    return true
  end
  if view.detail then
    local ok, err = pcall(RenderDetail, g, view.detail, cls, spec)
    if ok then return pending end
    ns.ReportError(L("Teil-Seite", "item page"), err)
    view.detail = nil
  end
  local render = (kind == "abs") and function(gg, _, ...) return RenderAbsolute(gg, ...) end or RenderSlotTop
  local ok, err = pcall(render, g, slot, picks, kind, lvl, own, cls, spec, pending)
  if not ok then ns.ReportError(L("Liste", "list"), err) end
  return pending
end

------------------------------------------------------------
-- Taschen-Check
------------------------------------------------------------
local ORDER = { bis = 1, up = 2, quest = 3, later = 4, keep = 5, other = 6, side = 7, toss = 8 }
local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local GetLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
function ns.ScanBags()
  local out = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local n = GetNumSlots and GetNumSlots(bag) or 0
    for slot = 1, n do
      local link = GetLink(bag, slot)
      if link then
        local ev = ns.EvaluateBag(link, bag, slot)
        if ev then out[#out + 1] = { link = link, ev = ev, bag = bag, slot = slot } end
      end
    end
  end
  table.sort(out, function(a, b)
    local oa, ob = ORDER[a.ev.v] or 9, ORDER[b.ev.v] or 9
    if oa ~= ob then return oa < ob end
    return a.link < b.link
  end)
  return out
end

local function BuildBagView(parent)
  local v = CreateFrame("Frame", nil, parent)
  v:SetPoint("TOPLEFT", 10, -84)
  v:SetPoint("BOTTOMRIGHT", -10, 46)
  Panel(v)
  v.head = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  v.head:SetPoint("TOPLEFT", 10, -8)
  v.sub = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  v.sub:SetPoint("TOPLEFT", v.head, "BOTTOMLEFT", 0, -3)
  v.sub:SetTextColor(0.7, 0.7, 0.7)
  local sf = CreateFrame("ScrollFrame", "ArmoryForeverBagScroll", v, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 6, -48)
  sf:SetPoint("BOTTOMRIGHT", -28, 6)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(W - 70, 10)
  sf:SetScrollChild(child)
  v.child = child
  v.rows = {}
  return v
end

local function UpdateBagView(v)
  local items = ns.ScanBags()
  v.head:SetText(L("Taschen-Check", "Bag check") .. " – " .. ns.ClassSpecText(ns.player.class, (ns.CurrentSpec())))
  local toss, money = 0, 0
  local y = -4
  for i, e in ipairs(items) do
    local row = v.rows[i]
    if not row then
      row = CreateFrame("Frame", nil, v.child)
      row:SetSize(W - 74, 30)
      row.bg = row:CreateTexture(nil, "BACKGROUND")
      row.bg:SetAllPoints()
      local b = CreateFrame("Button", nil, row)
      b:SetSize(26, 26)
      b:SetPoint("LEFT", 4, 0)
      b.icon = b:CreateTexture(nil, "ARTWORK")
      b.icon:SetAllPoints()
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      b:SetScript("OnClick", function(self)
        if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
      end)
      row.btn = b
      row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      row.name:SetPoint("LEFT", b, "RIGHT", 8, 0)
      row.name:SetWidth(300)
      row.name:SetJustifyH("LEFT")
      row.name:SetWordWrap(false)
      row.verdict = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.verdict:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
      row.verdict:SetWidth(W - 74 - 360)
      row.verdict:SetJustifyH("LEFT")
      row.verdict:SetWordWrap(false)
      v.rows[i] = row
    end
    row.btn.link = e.link
    row.btn.icon:SetTexture(ItemIcon(ns.ItemID(e.link)))
    row.name:SetText(e.link)
    local c = ns.V_COLOR[e.ev.v] or ns.V_COLOR.side
    row.verdict:SetText(e.ev.text)
    row.verdict:SetTextColor(c[1], c[2], c[3])
    row.bg:SetColorTexture(1, 0.92, 0.75, (i % 2 == 0) and 0.06 or 0.025)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 2, y)
    row:Show()
    y = y - 32
    if e.ev.v == ns.V_TOSS then
      toss = toss + 1
      local price = select(11, GetItemInfoF(e.link)) or 0
      money = money + price
    end
  end
  for i = #items + 1, #v.rows do v.rows[i]:Hide() end
  local coins = (GetCoinTextureString and GetCoinTextureString(money)) or tostring(money)
  if #items == 0 then
    v.sub:SetText(L("Nichts zu bewerten in den Taschen.", "Nothing to rate in your bags."))
  else
    v.sub:SetText(#items .. L(" Teile geprüft · weg damit: ", " items checked · toss: ") .. toss ..
                  L(" (Händlerwert ", " (vendor value ") .. coins .. ")")
  end
  v.child:SetHeight(-y + 8)
end

------------------------------------------------------------
-- Hauptfenster
------------------------------------------------------------
------------------------------------------------------------
-- Rezepte: alle herstellbaren Rüstungen, Waffen und Schmuckstücke je Beruf
------------------------------------------------------------
local PROFS = {
  { "Blacksmithing", "Schmiedekunst", "Blacksmithing" }, { "Leatherworking", "Lederverarbeitung", "Leatherworking" },
  { "Tailoring", "Schneiderei", "Tailoring" }, { "Engineering", "Ingenieurskunst", "Engineering" },
  { "Enchanting", "Verzauberkunst", "Enchanting" },
  { "Alchemy", "Alchemie", "Alchemy" }, { "Cooking", "Kochkunst", "Cooking" },
  { "First Aid", "Erste Hilfe", "First Aid" }, { "Mining", "Bergbau", "Mining" },
}
local PROF_DE = {}
for _, p in ipairs(PROFS) do PROF_DE[p[1]] = p[2] end
local PROF_ICON = {
  Blacksmithing = 136241, Leatherworking = 133611, Tailoring = 136249, Engineering = 136243, Enchanting = 136244,
  Alchemy = 136240, Cooking = 133971, ["First Aid"] = 135966, Mining = 136248,
}
local function SpellNameF(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and n then return n end
  end
  if GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, id)
    if ok and n then return n end
  end
end
local function SpellIconF(id)
  if C_Spell and C_Spell.GetSpellTexture then
    local ok, t = pcall(C_Spell.GetSpellTexture, id)
    if ok and t then return t end
  end
  if GetSpellTexture then
    local ok, t = pcall(GetSpellTexture, id)
    if ok and t then return t end
  end
end
local function MatName(id)
  local n = GetItemInfoF(id)
  if n then return n end
  local m = ns.CRAFT_MAT and ns.CRAFT_MAT[id]
  if m then return (ns.IS_DE and m[2] ~= "" and m[2]) or m[1] end
  return "#" .. id
end
local function BuildRecipeView(parent)
  local v = CreateFrame("Frame", nil, parent)
  v:SetPoint("TOPLEFT", 10, -84)
  v:SetPoint("BOTTOMRIGHT", -10, 46)
  Panel(v)
  v.head = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  v.head:SetPoint("TOPLEFT", 10, -8)
  v.sub = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  v.sub:SetPoint("TOPLEFT", v.head, "BOTTOMLEFT", 0, -3)
  v.sub:SetWidth(320); v.sub:SetJustifyH("LEFT"); v.sub:SetWordWrap(true)
  v.sub:SetTextColor(0.7, 0.7, 0.7)
  v.profBtns = {}
  for i = #PROFS, 1, -1 do
    local p = PROFS[i]
    local b = Button(v, 118, "")
    if i <= 5 then
      b:SetPoint("TOPRIGHT", -10 - (5 - i) * 121, -8)
    else
      b:SetPoint("TOPRIGHT", -10 - (9 - i) * 121, -32)
    end
    b.prof, b.de, b.en = p[1], p[2], p[3]
    b:SetScript("OnClick", function(self) ns.db.recProf = self.prof; v.scroll:SetVerticalScroll(0); ns.UpdateWindow(false) end)
    v.profBtns[#v.profBtns + 1] = b
  end
  local sb = CreateFrame("EditBox", "ArmoryForeverRecipeSearch", v, "InputBoxTemplate")
  sb:SetSize(180, 20)
  sb:SetPoint("TOPRIGHT", -14, -58)
  sb:SetAutoFocus(false)
  sb.ph = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sb.ph:SetPoint("LEFT", 2, 0)
  sb:SetScript("OnTextChanged", function(self)
    local t = (self:GetText() or ""):lower()
    self.ph:SetShown(t == "" and not self:HasFocus())
    if t ~= (v._query or "") then v._query = t; ns.UpdateWindow(false) end
  end)
  sb:SetScript("OnEditFocusGained", function(self) self.ph:Hide() end)
  sb:SetScript("OnEditFocusLost", function(self) self.ph:SetShown((self:GetText() or "") == "") end)
  sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  v.search = sb
  local sf = CreateFrame("ScrollFrame", "ArmoryForeverRecipeScroll", v, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 6, -84)
  sf:SetPoint("BOTTOMRIGHT", -28, 6)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(W - 70, 10)
  sf:SetScrollChild(child)
  v.scroll, v.child = sf, child
  v.rows = {}
  v._query = ""
  return v
end

local function NpcButton(row, j)
  row.npc = row.npc or {}
  local b = row.npc[j]
  if b then return b end
  b = CreateFrame("Button", nil, row)
  b:SetHeight(14)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("LEFT", 0, 0); b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  b:SetScript("OnClick", function(self) if ns.PinNPC then ns.PinNPC(self.npcID, self.what) end end)
  b:SetScript("OnEnter", function(self)
    local n = ns.NPC and ns.NPC[self.npcID]
    if not n then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText((ns.IS_DE and n[2] ~= "" and n[2]) or n[1], 1, 1, 1)
    GameTooltip:AddLine(self.what, 0.5, 0.75, 1)
    local z = ns.NPCZone and ns.NPCZone(self.npcID) or n[3]
    if z ~= "" then GameTooltip:AddLine(z .. ((n[5] or 0) > 0 and ("  " .. n[5] .. ", " .. n[6]) or ""), 0.8, 0.8, 0.8) end
    if self.chance and self.chance > 0 then GameTooltip:AddLine(L("Drop-Chance: ", "Drop chance: ") .. self.chance .. " %", 0.8, 0.8, 0.8) end
    if n[7] == "A" then GameTooltip:AddLine(L("Allianz", "Alliance"), 0.3, 0.6, 1)
    elseif n[7] == "H" then GameTooltip:AddLine(L("Horde", "Horde"), 1, 0.3, 0.3) end
    GameTooltip:AddLine(L("Klick: Kartennadel setzen", "Click: set a map pin"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.npc[j] = b
  return b
end

-- Händler / Gegner eines Rezepts: deine Fraktion zuerst, Gegenseite nur wenn sonst keiner da ist
local function RecipeNpcs(rid)
  local src = rid and rid > 0 and ns.RECIPE_SRC and ns.RECIPE_SRC[rid]
  if not src then return nil end
  local mine, other = {}, {}
  local fac = ns.player and ns.player.faction == "Horde" and "H" or "A"
  for j = 1, #src, 3 do
    local n = ns.NPC and ns.NPC[src[j + 1]]
    if n then
      local e = { kind = src[j], id = src[j + 1], chance = src[j + 2] }
      if n[7] == "" or n[7] == "AH" or n[7] == fac or src[j] == "d" then mine[#mine + 1] = e else other[#other + 1] = e end
    end
  end
  if #mine == 0 then mine = other end
  return #mine > 0 and mine or nil
end

local function LayoutNpcs(row, list, x0, w)
  local x, line, shown = 0, 0, 0
  local label = row.npcLabel
  for j, e in ipairs(list) do
    local b = NpcButton(row, j)
    local n = ns.NPC[e.id]
    local name = (ns.IS_DE and n[2] ~= "" and n[2]) or n[1]
    local z = ns.NPCZone and ns.NPCZone(e.id) or n[3]
    local col = e.kind == "v" and "|cff80ff80" or "|cffff9090"
    local txt = col .. name .. "|r" .. (z ~= "" and (" |cffe2d9c4(" .. z .. ")|r") or "")
    if e.kind == "d" and e.chance and e.chance > 0 then txt = txt .. " |cffe2d9c4" .. e.chance .. "%|r" end
    b.text:SetText(txt .. (j < #list and "|cffe2d9c4,|r" or ""))
    local bw = math.min(w, (b.text:GetStringWidth() or 100) + 6)
    b:SetWidth(bw); b.text:SetWidth(bw)
    if x > 0 and x + bw > w then x = 0; line = line + 1 end
    if line > 1 then b:Hide() else
      b.npcID, b.chance = e.id, e.chance
      b.what = e.kind == "v" and L("Rezept-Händler", "Recipe vendor") or L("droppt das Rezept", "drops the recipe")
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", row, "TOPLEFT", x0 + x, -4 - 14 * line)
      b:Show(); shown = shown + 1
      x = x + bw + 2
    end
  end
  for j = #list + 1, #(row.npc or {}) do row.npc[j]:Hide() end
  return shown
end

local function RecipeRow(v, i)
  local row = v.rows[i]
  if row then return row end
  local w = W - 74
  row = CreateFrame("Frame", nil, v.child)
  row:SetSize(w, 46)
  row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints()
  local b = CreateFrame("Button", nil, row)
  b:SetSize(36, 36); b:SetPoint("LEFT", 4, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.check = b:CreateTexture(nil, "OVERLAY"); b.check:SetSize(1, 1); b.check:Hide()
  b.star = b:CreateTexture(nil, "OVERLAY"); b.star:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", ShowItemTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", ClickItem)
  row.btn = b
  row.npc = {}
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.name:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, 2); row.name:SetWidth(340); row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
  row.mats = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.mats:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3); row.mats:SetWidth(340); row.mats:SetJustifyH("LEFT"); row.mats:SetWordWrap(false)
  row.src = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.src:SetPoint("TOPLEFT", row, "TOPLEFT", 390, -6); row.src:SetWidth(w - 400); row.src:SetJustifyH("LEFT")
  row.src:SetWordWrap(true); row.src:SetMaxLines(2)
  row.rec = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.rec:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 390, 6); row.rec:SetWidth(w - 400); row.rec:SetJustifyH("LEFT"); row.rec:SetWordWrap(false)
  v.rows[i] = row
  return row
end

local function MyProfession()
  if not (GetNumSkillLines and GetSkillLineInfo) then return nil end
  local names = {}
  for _, p in ipairs(PROFS) do names[p[2]:lower()] = p[1]; names[p[3]:lower()] = p[1] end
  for i = 1, GetNumSkillLines() do
    local n = GetSkillLineInfo(i)
    if n and names[n:lower()] then return names[n:lower()] end
  end
end
local function UpdateRecipeView(v)
  if not ns.db.recProf then ns.db.recProf = MyProfession() end
  local prof = ns.db.recProf or "Blacksmithing"
  local pName = prof
  for _, p in ipairs(PROFS) do
    if p[1] == prof then pName = L(p[2], p[3]) end
  end
  for _, b in ipairs(v.profBtns) do
    b:SetText(L(b.de, b.en))
    if b.prof == prof then b:LockHighlight() else b:UnlockHighlight() end
  end
  v.search.ph:SetText(L("Rezept suchen …", "Search recipes …"))
  v.search.ph:SetShown((v.search:GetText() or "") == "" and not v.search:HasFocus())
  local q = v._query and #v._query >= 2 and v._query or nil
  v.head:SetText(L("Rezepte", "Recipes") .. " – " .. (q and L("Suche in allen Berufen", "search in every profession") or pName))
  local list = {}
  for id, r in pairs(ns.CRAFT or {}) do
    if q or r[1] == prof then
      local ok = true
      if q then
        local nm = id > 0 and GetItemInfoF(id) or (r[11] and SpellNameF(r[11]))
        local hay = ((nm or "") .. "\n" .. r[9] .. "\n" .. r[10] .. "\n" .. r[4] .. "\n" .. r[5] .. "\n" .. r[6] .. "\n" .. r[7] .. "\n" .. r[1] .. "\n" .. (PROF_DE[r[1]] or "")):lower()
        ok = hay:find(q, 1, true) and true or false
      end
      if ok then list[#list + 1] = { id = id, r = r } end
    end
  end
  local function NA(e) return (e.r[15] == 1 and not (ns.RecipeFoundText and ns.RecipeFoundText(e.r[3]))) and 1 or 0 end
  table.sort(list, function(a, b)
    local na, nb = NA(a), NA(b)
    if na ~= nb then return na < nb end
    if a.r[2] ~= b.r[2] then return a.r[2] < b.r[2] end
    return a.id < b.id
  end)
  v.sub:SetText(#list .. L(" Rezepte · nach Skill sortiert · Zahlen: gelb/grün/grau ab · Klick auf einen Namen: Kartennadel",
    " recipes · sorted by skill · numbers: yellow/green/gray from · click a name: map pin"))
  local y, pending = -4, false
  for i, e in ipairs(list) do
    local r = e.r
    local row = RecipeRow(v, i)
    local isSpell = e.id < 0
    local name, quality
    if isSpell then
      name = SpellNameF(-e.id); quality = 1
    else
      name, _, quality = GetItemInfoF(e.id)
      if not name then pending = true; ns.RequestItem(e.id) end
    end
    name = name or (ns.IS_DE and r[10] ~= "" and r[10]) or (r[9] ~= "" and r[9]) or ("#" .. e.id)
    row.btn.itemID = (not isSpell and e.id) or (r[3] > 0 and r[3]) or nil
    row.btn.spellID = isSpell and -e.id or nil
    row.btn.icon:SetTexture(isSpell and (SpellIconF(-e.id) or PROF_ICON[r[1]]) or ItemIcon(e.id))
    row.btn.src = { id = row.btn.itemID or e.id, n = name, k = "craft", en = r[6], de = r[7] }
    row.btn.wish = nil
    local skillCol = "|cffffd100"
    local lo, hi = r[12] or 0, r[13] or 0
    local colors = ""
    if lo > 0 and hi > lo then
      colors = " |cffffff00" .. lo .. "|r|cffd8cfb8/|r|cff40c040" .. math.floor((lo + hi) / 2) .. "|r|cffd8cfb8/|r|cff9d9d9d" .. hi .. "|r"
    end
    row.name:SetText("|c" .. QualityHex(quality or 2) .. name .. "|r  " .. skillCol .. L("Skill ", "skill ") .. ((r[14] == 1) and "~" or "") .. r[2] .. "|r" .. colors ..
      (q and (" |cffe2d9c4· " .. L(PROF_DE[r[1]] or r[1], r[1]) .. "|r") or ""))
    local mats = {}
    for j = 1, #r[8], 2 do mats[#mats + 1] = r[8][j + 1] .. "× " .. MatName(r[8][j]) end
    row.mats:SetText("|cfff2f2f2" .. table.concat(mats, ", ") .. "|r")
    local cur = ns.RECIPES and ns.RECIPES[e.id]
    local found = ns.RecipeFoundText and r[3] > 0 and ns.RecipeFoundText(r[3])
    local srcTxt = found or (cur and ((ns.IS_DE and cur[6] ~= "" and cur[6]) or cur[5])) or (ns.IS_DE and r[7] or r[6])
    local srcCol = found and "|cff80ff80" or ((r[15] == 1) and "|cffd8cfb8" or "|cfff2f2f2")
    local npcs = (not found) and RecipeNpcs(r[3]) or nil
    if npcs then
      local hv, hd = false, false
      for _, e in ipairs(npcs) do if e.kind == "v" then hv = true else hd = true end end
      local lab = (hv and hd) and L("Händler/Drop: ", "Vendor/drop: ") or (hv and L("Händler: ", "Vendor: ") or L("Drop: ", "Drop: "))
      row.src:SetText("|cfff2f2f2" .. lab .. "|r")
      row.src:SetMaxLines(1)
      local lw = row.src:GetStringWidth() or 50
      LayoutNpcs(row, npcs, 390 + lw + 2, (W - 74) - 400 - lw - 4)
    else
      if row.npc then for _, b in ipairs(row.npc) do b:Hide() end end
      row.src:SetMaxLines(2)
      row.src:SetText(srcCol .. (srcTxt ~= "" and srcTxt or L("Fundort unbekannt", "source unknown")) .. "|r")
    end
    local recName = r[3] > 0 and (GetItemInfoF(r[3]) or (ns.IS_DE and r[5] ~= "" and r[5]) or r[4]) or nil
    row.rec:SetText(recName and ("|cff70b0ff" .. L("Rezept: ", "Recipe: ") .. recName .. "|r") or ("|cffe2d9c4" .. L("vom Lehrer", "from the trainer") .. "|r"))
    row.btn.extra = { L("Herstellung: ", "Crafting: ") .. table.concat(mats, ", "), L("Fundort: ", "Source: ") .. (srcTxt or "") }
    if lo > 0 and hi > lo then
      row.btn.extra[#row.btn.extra + 1] = L("Skill-Punkte: orange bis ", "Skill-ups: orange until ") .. lo .. L(", gelb bis ", ", yellow until ") ..
        math.floor((lo + hi) / 2) .. L(", grün bis ", ", green until ") .. hi .. L(", danach grau", ", then gray")
    end
    if r[14] == 1 then
      row.btn.extra[#row.btn.extra + 1] = L("Skill zum Erlernen geschätzt", "Skill to learn is an estimate")
    end
    row.bg:SetColorTexture(1, 0.92, 0.75, (i % 2 == 0) and 0.06 or 0.025)
    row:ClearAllPoints(); row:SetPoint("TOPLEFT", 2, y); row:Show()
    y = y - 48
  end
  for i = #list + 1, #v.rows do v.rows[i]:Hide() end
  v.child:SetHeight(-y + 8)
  return pending
end

local function ClassIcon(b, cls)
  local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
  b.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
  if tc then b.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
end

local function BuildWindow()
  win = CreateFrame("Frame", "ArmoryForeverFrame", UIParent)
  win:SetSize(W, H)
  -- etwa 18 % groesser als frueher
  win:SetScale(1.18)
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true)
  win:SetClampedToScreen(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.point = { p, rp, x, y }
  end)
  if ns.db.point then
    win:SetPoint(ns.db.point[1], UIParent, ns.db.point[2], ns.db.point[3], ns.db.point[4])
  else
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
  end
  tinsert(UISpecialFrames, "ArmoryForeverFrame")
  -- dunkler Hintergrund, das Spiel scheint leicht durch
  local bg = win:CreateTexture(nil, "BACKGROUND", nil, -4)
  bg:SetAllPoints()
  bg:SetColorTexture(0.06, 0.05, 0.035, 0.92)
  local top = win:CreateTexture(nil, "BACKGROUND", nil, 0)
  top:SetPoint("TOPLEFT", 1, -1); top:SetPoint("TOPRIGHT", -1, -1); top:SetHeight(75)
  top:SetColorTexture(0.24, 0.18, 0.08, 0.40)
  Edge(win, EDGE[1], EDGE[2], EDGE[3])

  local logo = win:CreateTexture(nil, "ARTWORK")
  logo:SetSize(40, 40)
  logo:SetPoint("TOPLEFT", 10, -8)
  logo:SetTexture("Interface\\AddOns\\ArmoryForever\\Logo")
  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  win.title:SetPoint("LEFT", logo, "RIGHT", 8, 8)
  win.hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.hint:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -3)
  win.hint:SetTextColor(0.7, 0.7, 0.7)
  win.inspBack = Button(win, 120, "")
  win.inspBack:SetPoint("LEFT", win.hint, "RIGHT", 10, 0)
  win.inspBack:SetScript("OnClick", function() ns.ShowInspect(nil) end)
  win.inspBack:Hide()
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)

  -- Klassen (oben rechts) und Skillungen (darunter)
  win.classBtns = {}
  for i, cls in ipairs(ns.CLASS_ORDER) do
    local b = CreateFrame("Button", nil, win)
    b:SetSize(26, 26)
    b:SetPoint("TOPRIGHT", -40 - (#ns.CLASS_ORDER - i) * 29, -8)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    ClassIcon(b, cls)
    b.sel = b:CreateTexture(nil, "OVERLAY")
    b.sel:SetPoint("TOPLEFT", -2, 2); b.sel:SetPoint("BOTTOMRIGHT", 2, -2)
    b.sel:SetColorTexture(1, 0.82, 0, 0.4)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b.cls = cls
    b:SetScript("OnClick", function(self)
      view.cls = self.cls; view.spec = nil
      ns.UpdateWindow(false)
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText("|c" .. ns.ClassColor(self.cls) .. ns.ClassName(self.cls) .. "|r")
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.classBtns[i] = b
  end
  win.specBtns = {}
  for i = 1, 3 do
    local b = Button(win, 120, "")
    b:SetPoint("TOPRIGHT", -40 - (3 - i) * 124, -42)
    b:SetScript("OnClick", function(self)
      view.spec = self.spec
      if OwnView() and ns.db.followView ~= false then ns.SetSpec(self.spec) end
      ns.UpdateWindow(false)
    end)
    win.specBtns[i] = b
  end

  win.gear = BuildGearView(win)
  win.bags = BuildBagView(win)
  win.recipes = BuildRecipeView(win)

  -- Reiter unten
  win.tabBtns = {}
  local tabs = { { "gear", "Ausrüstung", "Gear" }, { "recipes", "Rezepte", "Recipes" }, { "sets", "Sets", "Sets" }, { "bags", "Taschen", "Bags" } }
  for i, t in ipairs(tabs) do
    local b = Button(win, 80, "")
    b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 83, 12)
    b.key, b.de, b.en = t[1], t[2], t[3]
    b:SetScript("OnClick", function(self)
      view.tab = self.key
      view.detail = nil
      if view.search and view.search ~= "" then view.search = ""; win.gear.search:SetText(""); win.gear.search:ClearFocus() end
      ns.UpdateWindow(false)
    end)
    win.tabBtns[i] = b
  end
  win.optBtn = Button(win, 86, "")
  win.optBtn:SetPoint("BOTTOMLEFT", 10 + #tabs * 83, 12)
  win.optBtn:SetScript("OnClick", function() ns.OpenOptions() end)
  win.langBtns = {}
  for j, opt in ipairs({ { "auto", "Auto" }, { "de", "Deutsch" }, { "en", "English" } }) do
    local b = Button(win, 60, opt[2])
    b:SetPoint("BOTTOMRIGHT", -12 - (3 - j) * 62, 12)
    b.lang = opt[1]
    b:SetScript("OnClick", function(self) ns.db.lang = self.lang; ns.ApplyLang(); ns.UpdateWindow(false) end)
    win.langBtns[j] = b
  end
  win.foot = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  win.foot:SetPoint("LEFT", win.title, "RIGHT", 10, -1)
  win.foot:SetTextColor(0.9, 0.87, 0.78)

  win:SetScript("OnShow", function()
    ns.ViewModel()
    ns.UpdateWindow(false)
  end)
  win:Hide()
end

function ns.WindowShown() return win and win:IsShown() end

function ns.UpdateWindow(keepScroll)
  if not win or not win:IsShown() then return end
  local cls = ViewClass()
  win.title:SetText(ns.AddonName())
  if InspView() then
    local n = 0
    for inv, id in pairs(view.insp.ids) do
      local _, _, b = ns.RankIn(cls, ViewSpec(), id)
      if b then n = n + 1 end
    end
    win.hint:SetText(L("Inspiziert: ", "Inspecting: ") .. "|c" .. ns.ClassColor(cls) .. view.insp.name .. "|r · " ..
      (view.insp.guessed and L("Skillung nach Ausrüstung geschätzt", "spec guessed from gear") or L("Skillung nach Talenten", "spec from talents")) ..
      " · " .. n .. L(" BiS-Teile angelegt", " BiS items worn"))
    win.inspBack:SetText(L("Zurück zu mir", "Back to me"))
    win.inspBack:Show()
  else
    win.hint:SetText(L("Klick auf einen Platz: was es dafür gibt, von blau bis BiS", "Click a slot: what you can get for it, from blue to BiS"))
    win.inspBack:Hide()
  end
  for _, b in ipairs(win.classBtns) do b.sel:SetShown(b.cls == cls) end
  local spec = ViewSpec()
  for i, b in ipairs(win.specBtns) do
    local s = ns.SPECS[cls][i]
    b.spec = s[1]
    b:SetText(L(s[2], s[3]))
    if s[1] == spec then b:LockHighlight() else b:UnlockHighlight() end
  end
  for _, b in ipairs(win.tabBtns) do
    b:SetText(L(b.de, b.en))
    local cur = (view.tab == "plan" or view.tab == "level" or view.tab == "dungeons") and "gear" or view.tab
    if b.key == cur then b:LockHighlight() else b:UnlockHighlight() end
  end
  if win.gear.overview then
    win.gear.overview:SetText(L("Alle Plätze", "All slots"))
    if view.tab == "plan" then win.gear.overview:LockHighlight() else win.gear.overview:UnlockHighlight() end
    local kindNow = ns.GearList()
    win.gear.dung:SetText(kindNow == "raid" and L("Beste Raids", "Best raids") or kindNow == "abs" and L("Beste Instanzen", "Best instances") or L("Beste Dungeons", "Best dungeons"))
    if view.tab == "dungeons" then win.gear.dung:LockHighlight() else win.gear.dung:UnlockHighlight() end
  end
  win.optBtn:SetText(L("Einstellungen", "Settings"))
  for _, b in ipairs(win.langBtns) do
    if b.lang == ns.db.lang then b:LockHighlight() else b:UnlockHighlight() end
  end
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  win.foot:SetText(L("Stand ", "as of ") .. (list and list.updated or "") .. " · " .. ns.VERSION)
  local pending
  if view.tab == "bags" then
    win.gear:Hide(); win.recipes:Hide(); win.bags:Show()
    UpdateBagView(win.bags)
  elseif view.tab == "recipes" then
    win.gear:Hide(); win.bags:Hide(); win.recipes:Show()
    pending = UpdateRecipeView(win.recipes)
    if not keepScroll then win.recipes.scroll:SetVerticalScroll(0) end
  else
    win.bags:Hide(); win.recipes:Hide(); win.gear:Show()
    pending = UpdateGearView(win.gear)
    if not keepScroll then win.gear.scroll:SetVerticalScroll(0) end
  end
  if pending and not win.retry then
    win.retry = true
    C_Timer.After(1, function() win.retry = nil; ns.UpdateWindow(true) end)
  end
end

-- 3D-Modell: eigener Charakter oder inspizierter Spieler
function ns.ViewModel()
  if not win then return end
  local m = win.gear.model
  local ins = view.insp
  if ins and InspView() then
    if ins.unit and UnitExists(ins.unit) and UnitGUID(ins.unit) == ins.guid then
      pcall(m.SetUnit, m, ins.unit)
    else
      pcall(m.SetUnit, m, "player")
      if m.Undress then pcall(m.Undress, m) end
      for _, link in pairs(ins.links) do pcall(m.TryOn, m, link) end
    end
  else
    pcall(m.SetUnit, m, "player")
  end
end

-- Inspizierten Spieler zeigen (data = nil: zurueck zu mir)
function ns.ShowInspect(data)
  if not ns.db then return end
  if not win then BuildWindow() end
  view.insp = data
  if data then
    view.cls, view.spec = data.cls, data.spec
  else
    view.cls, view.spec = nil, nil
  end
  view.tab = "gear"
  ns.ViewModel()
  if win:IsShown() then ns.UpdateWindow(false) else win:Show() end
end

-- Fenster mit Suche oeffnen
function ns.Search(text)
  if not ns.db then return end
  if not win then BuildWindow() end
  view.tab = "gear"
  view.search = text or ""
  win.gear.search:SetText(view.search)
  if win:IsShown() then ns.UpdateWindow(false) else win:Show() end
end

-- Fenster auf Klasse/Skillung/Platz oeffnen (Wunschliste)
function ns.OpenAt(cls, spec, inv)
  if not ns.db then return end
  if not win then BuildWindow() end
  view.cls, view.spec = cls, spec
  if inv then view.inv = inv end
  view.tab = "gear"
  if win:IsShown() then ns.UpdateWindow(false) else win:Show() end
end

function ns.Toggle(tab)
  if not ns.db then return end
  if not win then BuildWindow() end
  if tab then
    view.tab = tab
    view.detail = nil
    if win:IsShown() then ns.UpdateWindow(false) else win:Show() end
    return
  end
  if win:IsShown() then win:Hide() else view.cls, view.spec = nil, nil; win:Show() end
end

BINDING_HEADER_ARMORYFOREVER = "ArmoryForever"
BINDING_NAME_ARMORYFOREVER_TOGGLE = L("Fenster öffnen/schließen", "Open/close window")

------------------------------------------------------------
-- Einstellungen (Optionen > AddOns)
------------------------------------------------------------
local optPanel, optCategory
local function BuildOptions()
  local p = CreateFrame("Frame")
  p.name = "ArmoryForever"
  local title = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  p.title = title
  local y = -50
  p.checks = {}
  local function Check(key, de, en)
    local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, y)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    cb.key, cb.de, cb.en = key, de, en
    cb:SetScript("OnClick", function(self)
      ns.db[self.key] = self:GetChecked() and true or false
      if self.key == "minimap" and ns.UpdateMinimap then ns.UpdateMinimap() end
      if self.key == "wishTracker" and ns.UpdateWishTracker then ns.UpdateWishTracker() end
      ns.Refresh()
    end)
    p.checks[#p.checks + 1] = cb
    y = y - 30
  end
  Check("tooltip", "Bewertung im Tooltip zeigen (Behalten / Upgrade / Weg damit)", "Show verdict in tooltips (keep / upgrade / toss)")
  Check("tipOtherSpecs", "Im Tooltip auch BiS für deine anderen Skillungen", "Also show BiS for your other specs in tooltips")
  Check("tipAllClasses", "Im Tooltip auch BiS für andere Klassen", "Also show BiS for other classes in tooltips")
  Check("tipLevel", "Beim Leveln im Tooltip: Wertung gegen dein angelegtes Teil", "While leveling, tooltip shows score vs. your equipped item")
  Check("tipTwinks", "Im Tooltip zeigen, wenn ein Teil BiS für einen deiner Twinks ist", "Show in tooltips when an item is BiS for one of your alts")
  Check("bagMarks", "Markierungen in den Taschen (Stern = BiS, Pfeil = Upgrade, ! = Quest, Haken = behalten, Uhr = später)", "Marks in your bags (star = BiS, arrow = upgrade, ! = quest, check = keep, clock = later)")
  Check("bagToss", "In den Taschen auch \"weg damit\" markieren (Münze)", "Also mark \"toss\" in your bags (coin)")
  Check("minimap", "Minimap-Knopf", "Minimap button")
  Check("wishTracker", "Wunschliste am Bildschirm zeigen (Rechtsklick auf ein Teil im Fenster setzt den Stern)", "Show the wish list on screen (right-click an item in the window to star it)")
  y = y - 10
  p.specLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  p.specLabel:SetPoint("TOPLEFT", 20, y)
  y = y - 24
  p.specBtns = {}
  for i = 1, 4 do
    local b = Button(p, 140, "")
    b:SetPoint("TOPLEFT", 20 + (i - 1) * 146, y)
    b:SetScript("OnClick", function(self) ns.SetSpec(self.spec); p.refresh() end)
    p.specBtns[i] = b
  end
  y = y - 40
  p.langLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  p.langLabel:SetPoint("TOPLEFT", 20, y)
  y = y - 24
  p.langBtns = {}
  for j, opt in ipairs({ { "auto", "Auto" }, { "de", "Deutsch" }, { "en", "English" } }) do
    local b = Button(p, 90, opt[2])
    b:SetPoint("TOPLEFT", 20 + (j - 1) * 96, y)
    b.lang = opt[1]
    b:SetScript("OnClick", function(self) ns.db.lang = self.lang; ns.ApplyLang(); p.refresh(); ns.Refresh() end)
    p.langBtns[j] = b
  end
  y = y - 40
  local open = Button(p, 200, "")
  open:SetPoint("TOPLEFT", 20, y)
  open:SetScript("OnClick", function() ns.Toggle("gear") end)
  p.open = open
  p.info = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.info:SetPoint("TOPLEFT", 20, y - 34)
  p.info:SetWidth(560)
  p.info:SetJustifyH("LEFT")
  p.info:SetTextColor(0.7, 0.7, 0.7)

  p.refresh = function()
    title:SetText(ns.AddonName() .. " " .. ns.VERSION)
    for _, cb in ipairs(p.checks) do
      cb:SetChecked(ns.db[cb.key] and true or false)
      cb.label:SetText(L(cb.de, cb.en))
    end
    p.specLabel:SetText(L("Deine Skillung (", "Your spec (") .. ns.ClassName(ns.player.class) .. ")")
    local cur = ns.CurrentSpec()
    local auto = ns.SpecIsAuto()
    for i, b in ipairs(p.specBtns) do
      local s = ns.SPECS[ns.player.class][i]
      if s then
        b.spec = s[1]
        b:SetText(L(s[2], s[3]))
        if s[1] == cur then b:LockHighlight() else b:UnlockHighlight() end
      else
        b.spec = "auto"
        b:SetText(L("Automatisch", "Automatic"))
        if auto then b:LockHighlight() else b:UnlockHighlight() end
      end
    end
    p.langLabel:SetText(L("Sprache", "Language"))
    for _, b in ipairs(p.langBtns) do
      if b.lang == ns.db.lang then b:LockHighlight() else b:UnlockHighlight() end
    end
    open:SetText(L("ArmoryForever öffnen (/armory)", "Open ArmoryForever (/armory)"))
    p.info:SetText(L("BiS-Listen für WoW Forever (Patch 1.60.1, Stand Dezember 2026). Die Bewertung vergleicht über den Platz auf der BiS-Liste deiner Skillung; bei Teilen, die auf keiner Liste stehen, über die Gegenstandsstufe. /armory check prüft, ob alle Gegenstände im Spiel gefunden werden.",
                     "BiS lists for WoW Forever (patch 1.60.1, as of December 2026). The verdict compares the rank on your spec's BiS list; for items on no list it uses item level. /armory check verifies that every item is found in the game."))
  end
  p:SetScript("OnShow", p.refresh)
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    optCategory = Settings.RegisterCanvasLayoutCategory(p, p.name)
    Settings.RegisterAddOnCategory(optCategory)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(p)
  end
  optPanel = p
end

function ns.OpenOptions()
  if optCategory and Settings and Settings.OpenToCategory then
    local id = optCategory.GetID and optCategory:GetID() or optCategory.ID
    Settings.OpenToCategory(id)
  elseif InterfaceOptionsFrame_OpenToCategory and optPanel then
    InterfaceOptionsFrame_OpenToCategory(optPanel)
    InterfaceOptionsFrame_OpenToCategory(optPanel)
  end
end

------------------------------------------------------------
-- Minimap-Knopf
------------------------------------------------------------
local mm
local function PlaceMinimap()
  if not mm then return end
  local a = math.rad(ns.db.minimapAngle or 225)
  local r = (Minimap:GetWidth() / 2) + 6
  mm:ClearAllPoints()
  mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
local function CreateMinimap()
  if mm or not Minimap then return end
  mm = CreateFrame("Button", "ArmoryForeverMinimapButton", Minimap)
  mm:SetSize(31, 31)
  mm:SetFrameStrata("HIGH")
  mm:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 10)
  mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mm:RegisterForDrag("LeftButton")
  mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bgt = mm:CreateTexture(nil, "BACKGROUND")
  bgt:SetSize(24, 24); bgt:SetPoint("TOPLEFT", 5, -3)
  bgt:SetColorTexture(0, 0, 0, 0.8)
  if bgt.SetMask then pcall(bgt.SetMask, bgt, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  local icon = mm:CreateTexture(nil, "ARTWORK")
  icon:SetSize(20, 20); icon:SetPoint("TOPLEFT", 7, -5)
  icon:SetTexture("Interface\\AddOns\\ArmoryForever\\Logo")
  local border = mm:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53); border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  mm:SetScript("OnClick", function(_, button)
    if button == "RightButton" then ns.Toggle("bags") else ns.Toggle() end
  end)
  mm:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local sc = Minimap:GetEffectiveScale()
      ns.db.minimapAngle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
      PlaceMinimap()
    end)
  end)
  mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mm:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(ns.AddonName())
    GameTooltip:AddLine(L("Linksklick: Ausrüstung & BiS", "Left-click: gear & BiS"), 1, 1, 1)
    GameTooltip:AddLine(L("Rechtsklick: Taschen-Check", "Right-click: bag check"), 1, 1, 1)
    GameTooltip:AddLine(L("Ziehen: Knopf verschieben", "Drag: move button"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  mm:SetScript("OnLeave", function() GameTooltip:Hide() end)
  PlaceMinimap()
end
function ns.UpdateMinimap()
  if ns.db.minimap then
    local ok = pcall(CreateMinimap)
    if mm then mm:Show(); PlaceMinimap() end
  elseif mm then
    mm:Hide()
  end
end

------------------------------------------------------------
-- Befehle
------------------------------------------------------------
local SPEC_ALIAS = {}
local function AddAlias()
  for cls, specs in pairs(ns.SPECS) do
    for _, s in ipairs(specs) do
      SPEC_ALIAS[cls] = SPEC_ALIAS[cls] or {}
      SPEC_ALIAS[cls][s[1]] = s[1]
      SPEC_ALIAS[cls][s[2]:lower()] = s[1]
      SPEC_ALIAS[cls][s[3]:lower()] = s[1]
    end
  end
  local extra = { prot = "protection", ret = "retribution", bm = "beastmastery", mm = "marksmanship", sv = "survival",
                  assa = "assassination", sub = "subtlety", disc = "discipline", ele = "elemental", enh = "enhancement",
                  resto = "restoration", aff = "affliction", demo = "demonology", destro = "destruction", feral = "feral",
                  eule = "balance", moonkin = "balance", katze = "feral", baer = "feral", ["bär"] = "feral", wildkampf = "feral",
                  wild = "feral", bear = "feral", cat = "feral", heal = "holy", vergelter = "retribution", tank = "protection",
                  beast = "beastmastery", tier = "beastmastery", meuchel = "assassination", schatten = "shadow" }
  for cls in pairs(ns.SPECS) do
    for k, v in pairs(extra) do
      if ns.SpecInfo(cls, v) then SPEC_ALIAS[cls][k] = v end
    end
  end
end

SLASH_ARMORYFOREVER1 = "/armory"
SLASH_ARMORYFOREVER2 = "/bis"
SlashCmdList.ARMORYFOREVER = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S*)%s*(.*)$")
  cmd = (cmd or ""):lower()
  rest = (rest or ""):lower()
  if cmd == "hilfe" or cmd == "help" or cmd == "?" then
    ns.Print("/armory  – " .. L("Fenster: Charakter, Plätze, BiS-Listen", "window: character, slots, BiS lists"))
    ns.Print(L("/armory taschen  – Taschen-Check", "/armory bags  – bag check"))
    ns.Print(L("/armory skillung <Name>  – deine Skillung setzen (z. B. furor, heilig, wildkampf) oder auto", "/armory spec <name>  – set your spec (e.g. fury, holy, feral) or auto"))
    ns.Print(L("/armory optionen  – Einstellungen", "/armory options  – settings"))
    ns.Print("/armory check  – " .. L("prüfen, ob alle Gegenstände im Spiel gefunden werden", "check that every item is found in the game"))
    ns.Print("/armory quests  – " .. L("zeigen, was aus dem Questlog gelesen wurde", "show what was read from the quest log"))
    ns.Print(L("/armory wunsch  – Wunschliste ein-/ausblenden (Rechtsklick auf ein Teil im Fenster setzt den Stern)", "/armory wish  – show/hide the wish list (right-click an item in the window to star it)"))
    ns.Print(L("/armory inspizieren  – Ausrüstung deines Ziels mit seiner BiS-Liste vergleichen (oder Knopf „Armory“ im Betrachten-Fenster)", "/armory inspect  – compare your target's gear with their BiS list (or the \"Armory\" button on the inspect window)"))
    ns.Print(L("/armory sets  – Set-Übersicht deiner Klasse · /armory suche <Text>  – Teile suchen (Name, Boss, Instanz)", "/armory sets  – set overview for your class · /armory search <text>  – find items (name, boss, instance)"))
    ns.Print(L("/armory leveln  – Ausrüstung: alle Plätze, bestes Teil für deine Stufe · /armory rezepte  – alle Rezepte nach Beruf", "/armory leveling  – gear: all slots, best item for your level · /armory recipes  – every recipe by profession"))
    ns.Print(L("/armory dungeons  – beste Dungeons für deine Liste (bei Raid: beste Schlachtzüge)", "/armory dungeons  – best dungeons for your list (with raid: best raids)"))
    ns.Print(L("/armory preraid  – Ausrüstung mit der Liste Pre-Raid · /armory raid  – Ausrüstung mit der Liste Raid · /armory absolut  – nur Absolute BiS", "/armory preraid  – gear with the pre-raid list · /armory raid  – gear with the raid list · /armory absolute  – absolute BiS only"))
    ns.Print(L("Ausrüstung: Platz anklicken = BiS-Liste und alle weiteren Teile im Stufenbereich oben · Knopf „Alle Plätze“ = Übersicht für eine Stufe", "Gear: click a slot = BiS list and every other item in the level range above · \"All slots\" button = overview for a level"))
    ns.Print(L("Alt-Klick auf ein Teil im Fenster setzt eine Kartennadel zum Fundort.", "Alt-click an item in the window to set a map pin to its source."))
    ns.Print(L("/armory twinks  – deine Charaktere; /armory twink <Name> blendet einen aus oder ein", "/armory alts  – your characters; /armory alt <name> hides or shows one"))
    ns.Print("/armory minimap · /armory reset")
  elseif cmd == "settest" then
    ns.SetTest(rest)
  elseif cmd == "taschen" or cmd == "bags" or cmd == "bag" then
    ns.Toggle("bags")
  elseif cmd == "skillung" or cmd == "spec" then
    local key = SPEC_ALIAS[ns.player.class] and SPEC_ALIAS[ns.player.class][rest]
    if rest == "auto" or rest == "automatisch" then
      ns.SetSpec("auto")
      ns.Print(L("Skillung automatisch (nach Talenten): ", "Spec automatic (from talents): ") .. ns.ClassSpecText(ns.player.class, (ns.CurrentSpec())))
    elseif key then
      ns.SetSpec(key)
      ns.Print(L("Skillung: ", "Spec: ") .. ns.ClassSpecText(ns.player.class, key))
    else
      local t = {}
      for _, s in ipairs(ns.SPECS[ns.player.class]) do t[#t + 1] = L(s[2], s[3]):lower() end
      ns.Print(L("Mögliche Skillungen: ", "Possible specs: ") .. table.concat(t, ", ") .. ", auto")
    end
  elseif cmd == "optionen" or cmd == "options" or cmd == "config" then
    ns.OpenOptions()
  elseif cmd == "check" then
    ns.CheckData()
  elseif cmd == "quests" or cmd == "quest" then
    local q, t, o = ns.QuestDebug()
    ns.Print(L("Questlog: ", "Quest log: ") .. q .. L(" Quests gelesen, Text bei ", " quests read, text for ") .. t .. L(", Ziele mit Zähler: ", ", objectives with counter: ") .. o)
  elseif cmd == "wunsch" or cmd == "wunschliste" or cmd == "wish" or cmd == "wishlist" then
    ns.db.wishTracker = (ns.db.wishTracker == false)
    ns.UpdateWishTracker()
    if ns.WishCount() == 0 then
      ns.Print(L("Deine Wunschliste ist leer. Rechtsklick auf ein Teil im Fenster setzt den Stern.", "Your wish list is empty. Right-click an item in the window to star it."))
    else
      ns.Print(L("Wunschliste ", "Wish list ") .. (ns.db.wishTracker ~= false and L("an", "on") or L("aus", "off")))
    end
  elseif cmd == "inspizieren" or cmd == "inspect" or cmd == "ziel" or cmd == "target" then
    ns.InspectUnit("target")
  elseif cmd == "gegenstände" or cmd == "gegenstaende" or cmd == "items" then
    ns.Toggle("gear")
  elseif cmd == "rezepte" or cmd == "rezept" or cmd == "recipes" or cmd == "recipe" then
    ns.Toggle("recipes")
  elseif cmd == "leveln" or cmd == "leveling" or cmd == "plan" then
    local f = ns.LevelFilter(); f.glist = "lvl"; f.glvl = nil
    ns.Toggle("plan")
  elseif cmd == "dungeons" or cmd == "dungeon" or cmd == "instanzen" then
    ns.Toggle("dungeons")
  elseif cmd == "preraid" or cmd == "pre-raid" or cmd == "pre" then
    ns.LevelFilter().glist = "pre"; if ns.view then ns.view.detail = nil end
    ns.Toggle("gear")
  elseif cmd == "raid" or cmd == "raidbis" or cmd == "raid-bis" then
    ns.LevelFilter().glist = "raid"; if ns.view then ns.view.detail = nil end
    ns.Toggle("gear")
  elseif cmd == "absolut" or cmd == "absolute" or cmd == "absolutebis" then
    ns.LevelFilter().glist = "abs"; if ns.view then ns.view.detail = nil end
    ns.Toggle("gear")
  elseif cmd == "sets" or cmd == "set" then
    ns.Toggle("sets")
  elseif cmd == "suche" or cmd == "suchen" or cmd == "search" or cmd == "find" then
    ns.Search(msg:match("^%S+%s+(.*)$") or "")
  elseif cmd == "twinks" or cmd == "alts" or ((cmd == "twink" or cmd == "alt") and rest == "") then
    ns.TwinkList()
  elseif cmd == "twink" or cmd == "alt" then
    ns.TwinkToggle(rest)
  elseif cmd == "minimap" then
    ns.db.minimap = not ns.db.minimap
    ns.UpdateMinimap()
    ns.Print(L("Minimap-Knopf ", "Minimap button ") .. (ns.db.minimap and L("an", "on") or L("aus", "off")))
  elseif cmd == "reset" then
    ns.db.point = nil
    if win then win:ClearAllPoints(); win:SetPoint("CENTER", UIParent, "CENTER", 0, 30) end
    ns.Print(L("Position zurückgesetzt.", "Position reset."))
  else
    ns.Toggle()
  end
end

function ns.InitUI()
  if ns.db.filter == nil then ns.db.filter = "all" end
  AddAlias()
  BuildOptions()
  ns.UpdateMinimap()
  if ns.UpdateWishTracker then ns.UpdateWishTracker() end
end

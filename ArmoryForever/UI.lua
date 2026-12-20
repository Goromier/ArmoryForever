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

------------------------------------------------------------
-- Rahmen-Helfer (Stil wie Paladin-Guide)
------------------------------------------------------------
local function Edge(f, r, g, b)
  local function line(p1, p2, w, h)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(r, g, b, 1)
    t:SetPoint(p1); t:SetPoint(p2)
    if w then t:SetWidth(w) else t:SetHeight(h) end
  end
  line("TOPLEFT", "TOPRIGHT", nil, 2)
  line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
  line("TOPLEFT", "BOTTOMLEFT", 2, nil)
  line("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
end
local function Panel(parent, a)
  local t = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
  t:SetAllPoints()
  t:SetColorTexture(0, 0, 0, a or 0.55)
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
ns.view = view
local function ViewClass() return view.cls or ns.player.class end
local function ViewSpec()
  local cls = ViewClass()
  if view.spec and ns.SpecInfo(cls, view.spec) then return view.spec end
  if cls == ns.player.class then return (ns.CurrentSpec()) end
  return ns.SPECS[cls][1][1]
end
local function OwnView() return ViewClass() == ns.player.class end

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
  if not self.itemID then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(self.itemID)
  if self.extra then
    GameTooltip:AddLine(" ")
    for _, l in ipairs(self.extra) do GameTooltip:AddLine(l, 0.5, 0.75, 1, true) end
  end
  GameTooltip:AddLine(L("Umschalt-Klick: in den Chat · Strg-Klick: anprobieren", "Shift-click: link in chat · Ctrl-click: try on"), 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end
local function ClickItem(self)
  local id = self.itemID
  if not id then return end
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
  b.bg:SetColorTexture(0, 0, 0, 0.6)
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
  b.slot = slot
  local _, empty = GetInventorySlotInfo(slot.name)
  b.emptyTex = empty
  b:SetScript("OnClick", function(self, button)
    if IsModifiedClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then return ClickItem(self) end
    view.inv = self.slot.inv
    ns.UpdateWindow(false)
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if OwnView() and GetInventoryItemLink("player", self.slot.inv) then
      GameTooltip:SetInventoryItem("player", self.slot.inv)
    else
      GameTooltip:SetText(L(SLOT_TITLE[self.slot.inv][1], SLOT_TITLE[self.slot.inv][2]))
    end
    GameTooltip:AddLine(L("Klick: Liste für diesen Platz", "Click: list for this slot"), 0.6, 0.6, 0.6)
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
  Panel(left, 0.5)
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
  reset:SetScript("OnClick", function() model:SetUnit("player"); model.facing = 0; model:SetFacing(0) end)
  reset:SetScale(0.85)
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
  g.spec:SetPoint("TOP", 0, -8)

  -- rechte Seite: Liste
  local right = CreateFrame("Frame", nil, g)
  right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
  right:SetPoint("BOTTOMRIGHT", -10, 46)
  Panel(right, 0.55)
  g.right = right
  g.head = right:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  g.head:SetPoint("TOPLEFT", 10, -8)
  g.sub = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  g.sub:SetPoint("TOPLEFT", g.head, "BOTTOMLEFT", 0, -3)
  g.sub:SetWidth(LIST_W - 260)
  g.sub:SetJustifyH("LEFT")
  g.sub:SetTextColor(0.7, 0.7, 0.7)
  g.fAll = Button(right, 70, L("Alle", "All"))
  g.fAll:SetPoint("TOPRIGHT", -170, -8)
  g.fAll:SetScript("OnClick", function() ns.db.filter = "all"; ns.UpdateWindow(false) end)
  g.fInst = Button(right, 160, L("Dungeons & Raids", "Dungeons & raids"))
  g.fInst:SetPoint("LEFT", g.fAll, "RIGHT", 4, 0)
  g.fInst:SetScript("OnClick", function() ns.db.filter = "instances"; ns.UpdateWindow(false) end)

  local sf = CreateFrame("ScrollFrame", "ArmoryForeverGearScroll", right, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 6, -58)
  sf:SetPoint("BOTTOMRIGHT", -28, 6)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(LIST_W - 40, 10)
  sf:SetScrollChild(child)
  g.scroll, g.child = sf, child
  g.rows, g.heads = {}, {}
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

local function UpdateGearView(g)
  local cls, spec = ViewClass(), ViewSpec()
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  local slot = SLOT_BY_INV[view.inv] or SLOTS[1]
  -- Plaetze links
  for _, b in ipairs(g.slots) do
    local s = b.slot
    local id, link
    if OwnView() then
      id = GetInventoryItemID("player", s.inv)
      link = GetInventoryItemLink("player", s.inv)
    end
    local isBiS = false
    if id then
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
      if bisId and not OwnView() then
        b.icon:SetTexture(ItemIcon(bisId)); b.icon:SetDesaturated(false)
      else
        b.icon:SetTexture(b.emptyTex); b.icon:SetDesaturated(true)
      end
      b.border:Hide()
    end
    b.itemID = id
    b.star:SetShown(isBiS)
    b.sel:SetShown(s.inv == view.inv)
  end
  g.spec:SetText(ns.ClassSpecText(cls, spec))

  -- Liste rechts
  g.head:SetText(L(SLOT_TITLE[slot.inv][1], SLOT_TITLE[slot.inv][2]) .. " – " .. ns.ClassSpecText(cls, spec))
  local phase = list and list.phase == "pre" and
    L("Stand: Pre-Raid (für diese Skillung gibt es noch keine Raid-Liste). |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t = absolute BiS.", "Pre-raid state (no raid list for this spec yet). |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t = absolute BiS.") or
    L("Von blau bis episch, je Farbe beste zuerst. |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t = absolute BiS.", "From blue to epic, best first per colour. |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t = absolute BiS.")
  g.sub:SetText(phase)
  if ns.db.filter == "instances" then g.fInst:LockHighlight(); g.fAll:UnlockHighlight() else g.fAll:LockHighlight(); g.fInst:UnlockHighlight() end

  local items, pending = SlotItems(slot)
  -- Platz deines angelegten Teils auf dieser Liste (false = nicht auf der Liste, nil = nichts angelegt / fremde Ansicht)
  local eqRank, eqSlot
  if OwnView() and spec == (ns.CurrentSpec()) then
    local invs = (slot.inv == 11 or slot.inv == 12) and { 11, 12 } or ((slot.inv == 13 or slot.inv == 14) and { 13, 14 } or { slot.inv })
    for _, inv in ipairs(invs) do
      local eqID = GetInventoryItemID("player", inv)
      if eqID then
        local r, rs = ns.MyRank(eqID)
        local fits = false
        for _, k in ipairs(slot.keys) do if k == rs then fits = true end end
        if not (r and fits) then eqRank = false; eqSlot = nil; break end
        if eqRank == nil or r > eqRank then eqRank, eqSlot = r, rs end
      end
    end
  end
  local y, ri, hi, lastQ = -4, 0, 0, nil
  local haveBiS = 0
  for _, e in ipairs(items) do
    if e.q ~= lastQ then
      lastQ = e.q
      hi = hi + 1
      local h = GetHead(g, hi)
      local label = e.q >= 4 and L(" – Schlachtzüge & PvP", " – raids & PvP") or (e.q == 3 and L(" – Dungeons, Quests, Berufe, Ruf", " – dungeons, quests, crafting, reputation") or "")
      h:SetText("|c" .. QualityHex(e.q) .. QualityName(e.q) .. "|r|cff909090" .. label .. "|r")
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", 6, y - 4)
      h:Show()
      y = y - 24
    end
    ri = ri + 1
    local row = GetRow(g, ri)
    local ok, err = pcall(function()
    local it = e.it
    local name = GetItemInfoF(it.id) or it.n
    local kind = KIND[it.k] or KIND.drop
    row.btn.itemID = it.id
    row.btn.icon:SetTexture(ItemIcon(it.id))
    local where = InstName(it.i)
    local src = ns.IS_DE and it.de or it.en
    local srcTxt = "|c" .. kind[3] .. L(kind[1], kind[2]) .. "|r"
    if where and not src:find(it.i, 1, true) then srcTxt = srcTxt .. " · " .. where end
    srcTxt = srcTxt .. " · |cffc0c0c0" .. src .. "|r"
    row.src:SetText(srcTxt)
    row.btn.extra = { L("Fundort: ", "Source: ") .. src }
    local nameTxt = "|c" .. QualityHex(e.q) .. name .. "|r"
    if e.ilvl and e.ilvl > 0 then nameTxt = nameTxt .. " |cff909090(" .. e.ilvl .. ")|r" end
    row.name:SetText(nameTxt)
    -- Status: angelegt / Taschen / Bank
    local state = ""
    local inv = ns.IsEquippedID(it.id)
    local bags, all = ns.CountOwned(it.id)
    if inv then state = "|cff40ff40" .. L("angelegt", "equipped") .. "|r"
    elseif bags > 0 then state = "|cffffd100" .. L("in den Taschen", "in your bags") .. "|r"
    elseif all > bags then state = "|cffffd100" .. L("auf der Bank", "in the bank") .. "|r"
    elseif eqRank ~= nil then
      if eqRank == false then
        state = "|cff40ff40" .. L("besser als dein Teil", "better than yours") .. "|r"
        row.btn.extra[#row.btn.extra + 1] = L("Dein angelegtes Teil steht nicht auf der BiS-Liste.", "What you wear is not on the BiS list.")
      elseif it.s ~= eqSlot then
        -- anderer Listenplatz (z. B. Zweihand statt Einhand): kein direkter Vergleich
      elseif e.rank < eqRank then
        state = "|cff40ff40" .. L("besser als dein Teil", "better than yours") .. "|r"
        row.btn.extra[#row.btn.extra + 1] = L("Platz #" .. e.rank .. " auf der BiS-Liste, dein Teil hat #" .. eqRank .. ".", "#" .. e.rank .. " on the BiS list, yours is #" .. eqRank .. ".")
      elseif e.rank > eqRank then
        state = "|cff909090" .. L("schwächer als dein Teil", "weaker than yours") .. "|r"
        row.btn.extra[#row.btn.extra + 1] = L("Platz #" .. e.rank .. " auf der BiS-Liste, dein Teil hat #" .. eqRank .. ".", "#" .. e.rank .. " on the BiS list, yours is #" .. eqRank .. ".")
      end
    end
    row.state:SetText(state)
    row.btn.check:SetShown((inv or bags > 0 or all > 0) and true or false)
    local badge = ""
    if it.bis and not it.alt then
      badge = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t |cffffd100" .. L("Absolute BiS", "Absolute BiS") .. "|r"
      if inv and OwnView() then haveBiS = haveBiS + 1 end
    elseif it.alt then badge = "|cffc0a060" .. L("Alternative", "Alternative") .. "|r"
    elseif it.pre then badge = "|cff70b0ff" .. L("Pre-Raid-BiS", "Pre-raid BiS") .. "|r"
    else badge = "|cff808080#" .. e.rank .. "|r" end
    if it.fill then badge = badge .. " |cff808080" .. L("(ergänzt)", "(filled in)") .. "|r" end
    row.badge:SetText(badge)
    if it.bis and not it.alt then row.bg:SetColorTexture(1, 0.82, 0, 0.10)
    else row.bg:SetColorTexture(1, 1, 1, (ri % 2 == 0) and 0.04 or 0) end
    end)
    if not ok then ns.ReportError(L("Liste", "list"), err) end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 2, y)
    row:Show()
    y = y - 48
  end
  for i = ri + 1, #g.rows do g.rows[i]:Hide() end
  for i = hi + 1, #g.heads do g.heads[i]:Hide() end
  if ri == 0 then
    hi = hi + 1
    local h = GetHead(g, hi)
    h:SetText("|cff909090" .. L("Für diesen Platz gibt es keine Empfehlung.", "No recommendation for this slot.") .. "|r")
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 6, y - 4); h:Show()
    y = y - 24
  end
  g.child:SetHeight(-y + 8)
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
  Panel(v, 0.55)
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
    row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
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
local function ClassIcon(b, cls)
  local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
  b.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
  if tc then b.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
end

local function BuildWindow()
  win = CreateFrame("Frame", "ArmoryForeverFrame", UIParent)
  win:SetSize(W, H)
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
  local bg = win:CreateTexture(nil, "BACKGROUND", nil, -2)
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.05, 0.12, 0.96)
  local top = win:CreateTexture(nil, "BACKGROUND", nil, 0)
  top:SetPoint("TOPLEFT", 4, -4); top:SetPoint("TOPRIGHT", -4, -4); top:SetHeight(72)
  top:SetColorTexture(0, 0, 0, 0.6)
  Edge(win, 0.8, 0.65, 0.1)

  local logo = win:CreateTexture(nil, "ARTWORK")
  logo:SetSize(40, 40)
  logo:SetPoint("TOPLEFT", 10, -8)
  logo:SetTexture("Interface\\AddOns\\ArmoryForever\\Logo")
  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  win.title:SetPoint("LEFT", logo, "RIGHT", 8, 8)
  win.hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.hint:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -3)
  win.hint:SetTextColor(0.7, 0.7, 0.7)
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

  -- Reiter unten
  win.tabBtns = {}
  local tabs = { { "gear", "Ausrüstung", "Gear" }, { "bags", "Taschen-Check", "Bag check" } }
  for i, t in ipairs(tabs) do
    local b = Button(win, 130, "")
    b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 134, 12)
    b.key, b.de, b.en = t[1], t[2], t[3]
    b:SetScript("OnClick", function(self) view.tab = self.key; ns.UpdateWindow(false) end)
    win.tabBtns[i] = b
  end
  win.optBtn = Button(win, 120, "")
  win.optBtn:SetPoint("BOTTOMLEFT", 10 + 2 * 134, 12)
  win.optBtn:SetScript("OnClick", function() ns.OpenOptions() end)
  win.langBtns = {}
  for j, opt in ipairs({ { "auto", "Auto" }, { "de", "Deutsch" }, { "en", "English" } }) do
    local b = Button(win, 74, opt[2])
    b:SetPoint("BOTTOMRIGHT", -12 - (3 - j) * 78, 12)
    b.lang = opt[1]
    b:SetScript("OnClick", function(self) ns.db.lang = self.lang; ns.ApplyLang(); ns.UpdateWindow(false) end)
    win.langBtns[j] = b
  end
  win.foot = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  win.foot:SetPoint("BOTTOMRIGHT", win.langBtns[1], "BOTTOMLEFT", -12, 5)
  win.foot:SetTextColor(0.6, 0.6, 0.6)

  win:SetScript("OnShow", function()
    win.gear.model:SetUnit("player")
    ns.UpdateWindow(false)
  end)
  win:Hide()
end

function ns.WindowShown() return win and win:IsShown() end

function ns.UpdateWindow(keepScroll)
  if not win or not win:IsShown() then return end
  local cls = ViewClass()
  win.title:SetText(ns.AddonName())
  win.hint:SetText(L("Klick auf einen Platz: was es dafür gibt, von blau bis BiS", "Click a slot: what you can get for it, from blue to BiS"))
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
    if b.key == view.tab then b:LockHighlight() else b:UnlockHighlight() end
  end
  win.optBtn:SetText(L("Einstellungen", "Settings"))
  for _, b in ipairs(win.langBtns) do
    if b.lang == ns.db.lang then b:LockHighlight() else b:UnlockHighlight() end
  end
  local list = ns.BIS[cls] and ns.BIS[cls][spec]
  win.foot:SetText("WoW Forever · " .. L("Stand ", "as of ") .. (list and list.updated or "") .. " · " .. ns.VERSION)
  local pending
  if view.tab == "bags" then
    win.gear:Hide(); win.bags:Show()
    UpdateBagView(win.bags)
  else
    win.bags:Hide(); win.gear:Show()
    pending = UpdateGearView(win.gear)
    if not keepScroll then win.gear.scroll:SetVerticalScroll(0) end
  end
  if pending and not win.retry then
    win.retry = true
    C_Timer.After(1, function() win.retry = nil; ns.UpdateWindow(true) end)
  end
end

function ns.Toggle(tab)
  if not ns.db then return end
  if not win then BuildWindow() end
  if tab then
    view.tab = tab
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
      ns.Refresh()
    end)
    p.checks[#p.checks + 1] = cb
    y = y - 30
  end
  Check("tooltip", "Bewertung im Tooltip zeigen (Behalten / Upgrade / Weg damit)", "Show verdict in tooltips (keep / upgrade / toss)")
  Check("tipOtherSpecs", "Im Tooltip auch BiS für deine anderen Skillungen", "Also show BiS for your other specs in tooltips")
  Check("tipAllClasses", "Im Tooltip auch BiS für andere Klassen", "Also show BiS for other classes in tooltips")
  Check("bagMarks", "Markierungen in den Taschen (Stern = BiS, Pfeil = Upgrade, ! = Quest, Haken = behalten, Uhr = später)", "Marks in your bags (star = BiS, arrow = upgrade, ! = quest, check = keep, clock = later)")
  Check("bagToss", "In den Taschen auch \"weg damit\" markieren (Münze)", "Also mark \"toss\" in your bags (coin)")
  Check("minimap", "Minimap-Knopf", "Minimap button")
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
    ns.Print("/armory minimap · /armory reset")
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
end

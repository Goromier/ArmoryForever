------------------------------------------------------------
-- ArmoryForever – Twinks: merkt sich alle Charaktere des Accounts (Klasse + Skillung)
-- und zeigt im Tooltip, wenn ein Teil BiS fuer einen anderen Charakter ist.
------------------------------------------------------------
local _, ns = ...
local L = ns.L

local function Realm() return (GetRealmName and GetRealmName()) or "?" end
local function Key(name, realm) return (name or "?") .. "-" .. (realm or Realm()) end
local function Acc()
  ArmoryForeverAccount = ArmoryForeverAccount or {}
  ArmoryForeverAccount.chars = ArmoryForeverAccount.chars or {}
  return ArmoryForeverAccount
end

-- eigenen Charakter speichern (beim Login und bei jeder Aenderung der Skillung)
function ns.TwinkSave()
  if not ns.db or not ns.player.class then return end
  local name = UnitName("player")
  if not name then return end
  local spec = ns.CurrentSpec()
  local c = Acc().chars
  local k = Key(name)
  c[k] = c[k] or {}
  local e = c[k]
  e.name, e.realm, e.cls, e.spec = name, Realm(), ns.player.class, spec
  e.faction, e.level = ns.player.faction, UnitLevel("player")
  e.seen = time and time() or 0
end

local function IsMe(e) return e.name == UnitName("player") and e.realm == Realm() end

-- alle anderen Charaktere auf diesem Realm, deren Liste das Teil enthaelt
function ns.TwinkHits(id)
  if not ns.db or ns.db.tipTwinks == false or not id then return nil end
  local acc = ArmoryForeverAccount
  if not (acc and acc.chars) then return nil end
  local realm, out = Realm(), nil
  for _, e in pairs(acc.chars) do
    if e.realm == realm and not IsMe(e) and e.cls and e.spec and not e.ignore then
      local r, slot, bis = ns.RankIn(e.cls, e.spec, id)
      if r then
        out = out or {}
        out[#out + 1] = { e = e, rank = r, slot = slot, bis = bis }
      end
    end
  end
  if out then table.sort(out, function(a, b) return a.rank < b.rank end) end
  return out
end

function ns.TwinkText(h)
  local e = h.e
  local cc = ns.ClassColor(e.cls)
  local who = (cc and ("|c" .. cc .. e.name .. "|r") or e.name) .. " (" .. ns.SpecName(e.cls, e.spec) .. ")"
  local what = h.bis and L("BiS", "BiS") or (L("Rang ", "rank ") .. h.rank)
  return who .. ": " .. what .. " · " .. ns.SlotName(h.slot)
end

-- Tooltip-Zeilen (von Core aufgerufen)
function ns.TwinkTooltip(tt, hits)
  if not hits then return end
  tt:AddLine(L("Für deine Twinks:", "For your alts:"), 0.75, 0.6, 1)
  for i = 1, math.min(#hits, 3) do tt:AddLine("  " .. ns.TwinkText(hits[i]), 1, 1, 1) end
  if #hits > 3 then tt:AddLine("  +" .. (#hits - 3), 0.7, 0.7, 0.7) end
end

-- "Weg damit" abfangen, wenn ein Twink das Teil braucht
local Evaluate = ns.Evaluate
function ns.Evaluate(item)
  local ev = Evaluate(item)
  if ev and (ev.v == ns.V_TOSS or ev.v == ns.V_OTHER or ev.v == ns.V_SIDE) then
    local id = ns.ItemID(item)
    local _, _, quality = (C_Item and C_Item.GetItemInfo or GetItemInfo)(item)
    if quality ~= 0 then
      local hits = ns.TwinkHits(id)
      if hits then
        local e = hits[1].e
        return { v = ns.V_OTHER, twink = true, text = L("Nicht wegwerfen: ", "Don't toss: ") .. e.name ..
                 L(" braucht das", " needs this") .. " (" .. (hits[1].bis and "BiS" or (L("Rang ", "rank ") .. hits[1].rank)) .. ")" }
      end
    end
  end
  return ev
end

-- Liste im Chat: /armory twinks
function ns.TwinkList()
  local acc = Acc()
  local realm, n = Realm(), 0
  ns.Print(L("Deine Charaktere auf ", "Your characters on ") .. realm .. ":")
  local list = {}
  for k, e in pairs(acc.chars) do if e.realm == realm then list[#list + 1] = e end end
  table.sort(list, function(a, b) return (a.level or 0) > (b.level or 0) end)
  for _, e in ipairs(list) do
    n = n + 1
    local cc = ns.ClassColor(e.cls)
    DEFAULT_CHAT_FRAME:AddMessage("   " .. (cc and ("|c" .. cc .. e.name .. "|r") or e.name) .. " – " ..
      L("Stufe ", "level ") .. (e.level or "?") .. ", " .. ns.ClassSpecText(e.cls, e.spec) ..
      (IsMe(e) and L(" (du)", " (you)") or "") .. (e.ignore and L(" – ausgeblendet", " – hidden") or ""))
  end
  if n <= 1 then
    ns.Print(L("Logge deine Twinks einmal ein, dann erscheinen sie hier und im Tooltip.", "Log in your alts once, then they show up here and in tooltips."))
  end
  ns.Print(L("Ausblenden/zeigen: /armory twink <Name>", "Hide/show: /armory twink <name>"))
end

function ns.TwinkToggle(name)
  local acc = Acc()
  name = name and name:lower()
  for _, e in pairs(acc.chars) do
    if e.realm == Realm() and e.name and e.name:lower() == name and not IsMe(e) then
      e.ignore = not e.ignore or nil
      ns.Print(e.name .. ": " .. (e.ignore and L("ausgeblendet", "hidden") or L("wird wieder gezeigt", "shown again")))
      ns.Refresh()
      return
    end
  end
  ns.Print(L("Kein Twink mit diesem Namen gefunden. Liste: /armory twinks", "No alt with that name. List: /armory twinks"))
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("CHARACTER_POINTS_CHANGED")
ev:SetScript("OnEvent", function()
  if C_Timer then C_Timer.After(1, ns.TwinkSave) else ns.TwinkSave() end
end)

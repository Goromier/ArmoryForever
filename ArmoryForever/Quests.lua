------------------------------------------------------------
-- ArmoryForever – Quest-Zuordnung fuer Gegenstaende
-- Sucht im Questlog, fuer welche Quest ein Gegenstand gebraucht wird
-- (Ziel-Text "Name: 3/10"), und merkt sich Gegenstaende, die eine Quest starten.
------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local byName = {}    -- Gegenstandsname (klein) -> { title, have, need, done }
local starts = {}    -- itemID -> questID (aus den Taschen)
local dirty = true

local function QuestTitleByID(qid)
  if not qid then return nil end
  local t
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then t = C_QuestLog.GetTitleForQuestID(qid) end
  if (not t or t == "") and C_QuestLog and C_QuestLog.GetQuestInfo then t = C_QuestLog.GetQuestInfo(qid) end
  if (not t or t == "") and C_QuestLog and C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, qid) end
  if t and t ~= "" then return t end
  return nil
end

local function NumEntries()
  if GetNumQuestLogEntries then return (GetNumQuestLogEntries()) end
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then return (C_QuestLog.GetNumQuestLogEntries()) end
  return 0
end

local function EntryInfo(i)
  if GetQuestLogTitle then
    local title, _, _, isHeader, _, isComplete, _, qid = GetQuestLogTitle(i)
    return title, isHeader, qid, isComplete
  end
  if C_QuestLog and C_QuestLog.GetInfo then
    local info = C_QuestLog.GetInfo(i)
    if info then return info.title, info.isHeader, info.questID, nil end
  end
end

local function Objectives(i, qid)
  local out = {}
  if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
    for j = 1, (GetNumQuestLeaderBoards(i) or 0) do
      local text, kind, finished = GetQuestLogLeaderBoard(j, i)
      if text then out[#out + 1] = { text = text, type = kind, finished = finished } end
    end
  elseif C_QuestLog and C_QuestLog.GetQuestObjectives and qid then
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(qid) or {}) do
      out[#out + 1] = { text = o.text, type = o.type, finished = o.finished }
    end
  end
  return out
end

-- Questtexte (Beschreibung + Ziele) fuer Gegenstaende ohne Zaehler: Briefe, Koepfe, Fackeln ...
local texts = {}     -- { title = "...", text = "kleingeschrieben" }
local byText = {}    -- Cache: Name -> Liste
local ignoreUntil = 0

-- Questtext lesen: alte API (SelectQuestLogEntry) oder neue (Index bzw. Quest-ID)
local textOK, textTried = 0, 0
local function QuestText(i, qid)
  if not GetQuestLogQuestText then return "" end
  textTried = textTried + 1
  local desc, obj
  local ok
  if SelectQuestLogEntry then
    ok = pcall(SelectQuestLogEntry, i)
    if ok then ok, desc, obj = pcall(GetQuestLogQuestText) end
  end
  if not desc or desc == "" then
    ok, desc, obj = pcall(GetQuestLogQuestText, i)
  end
  if (not desc or desc == "") and qid and C_QuestLog and C_QuestLog.SetSelectedQuest then
    if pcall(C_QuestLog.SetSelectedQuest, qid) then ok, desc, obj = pcall(GetQuestLogQuestText) end
  end
  if not ok then desc, obj = nil, nil end
  if desc and desc ~= "" then textOK = textOK + 1 end
  return ((desc or "") .. "\n" .. (obj or "")):lower()
end

-- Gegenstaende, die zu einer Quest gehoeren (benutzbares Quest-Item im Questlog)
local bySpecial = {}  -- itemID -> { title }
local function SpecialItem(i)
  local f = GetQuestLogSpecialItemInfo or (C_QuestLog and C_QuestLog.GetQuestLogSpecialItemInfo)
  if not f then return nil end
  local ok, link = pcall(f, i)
  if ok and type(link) == "string" then return tonumber(link:match("item:(%d+)")) end
end

local function Rebuild()
  wipe(byName); wipe(texts); wipe(byText); wipe(bySpecial); textOK, textTried = 0, 0
  -- eingeklappte Zonen kurz aufklappen, sonst sieht man deren Quests nicht
  local collapsed = {}
  if GetQuestLogTitle and ExpandQuestHeader and CollapseQuestHeader then
    for i = 1, NumEntries() do
      local title, _, _, isHeader, isCollapsed = GetQuestLogTitle(i)
      if isHeader and isCollapsed and title then collapsed[title] = true end
    end
    if next(collapsed) then
      ignoreUntil = GetTime() + 1
      pcall(ExpandQuestHeader, 0)
    end
  end
  local prevSel = GetQuestLogSelection and GetQuestLogSelection()
  local prevQ = C_QuestLog and C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
  for i = 1, NumEntries() do
    local title, isHeader, qid = EntryInfo(i)
    if title and not isHeader then
      for _, o in ipairs(Objectives(i, qid)) do
        if o.type == "item" or o.type == nil then
          local name, have, need = o.text:match("^(.-):%s*(%d+)%s*/%s*(%d+)")
          if not name then have, need, name = o.text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
          if name and name ~= "" then
            local key = name:lower()
            local e = byName[key] or {}
            e[#e + 1] = { title = title, have = tonumber(have), need = tonumber(need), done = o.finished }
            byName[key] = e
          end
        end
      end
      texts[#texts + 1] = { title = title, text = QuestText(i, qid) }
      local sid = SpecialItem(i)
      if sid then
        bySpecial[sid] = bySpecial[sid] or {}
        table.insert(bySpecial[sid], { title = title })
      end
    end
  end
  if prevSel and SelectQuestLogEntry then pcall(SelectQuestLogEntry, prevSel) end
  if prevQ and C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, prevQ) end
  if next(collapsed) then
    for i = NumEntries(), 1, -1 do
      local title, _, _, isHeader = GetQuestLogTitle(i)
      if isHeader and title and collapsed[title] then pcall(CollapseQuestHeader, i) end
    end
    ignoreUntil = GetTime() + 1
  end
  dirty = false
end

local function FindInTexts(name)
  local key = name:lower()
  if byText[key] ~= nil then return byText[key] or nil end
  local list
  if #key >= 4 then
    for _, q in ipairs(texts) do
      if q.text:find(key, 1, true) then
        list = list or {}
        list[#list + 1] = { title = q.title }
      end
    end
  end
  byText[key] = list or false
  return list
end

--- Quests fuer einen Gegenstand. Gibt eine Liste { title, have, need, done } und den Start-Quest-Titel zurueck.
function ns.QuestsForItem(id, name)
  if dirty then Rebuild() end
  if not name and id then name = (ns.ItemInfo(id)) end
  local list = name and byName[name:lower()]
  if not list and id then list = bySpecial[id] end
  if not list and name then list = FindInTexts(name) end
  local startTitle
  if id and starts[id] then startTitle = QuestTitleByID(starts[id]) or (L("Quest #", "Quest #") .. starts[id]) end
  return list, startTitle
end

--- Eine kurze Zeile: Quest "Titel" (3/10), Quest "Titel 2" (fertig)
function ns.QuestText(list)
  if not list then return nil end
  local t = {}
  for n, q in ipairs(list) do
    if n > 2 then t[#t + 1] = "+" .. (#list - 2); break end
    local s = "\"" .. q.title .. "\""
    if q.done then s = s .. L(" (erledigt)", " (done)")
    elseif q.have and q.need then s = s .. " (" .. q.have .. "/" .. q.need .. ")" end
    t[#t + 1] = s
  end
  return table.concat(t, ", ")
end

--- Fuer /armory quests: was wurde aus dem Questlog gelesen?
function ns.QuestDebug()
  Rebuild()
  local n = 0
  for _ in pairs(byName) do n = n + 1 end
  return #texts, textOK, n
end

function ns.RememberQuestStart(id, qid) if id and qid then starts[id] = qid end end
function ns.QuestStartTitle(qid) return QuestTitleByID(qid) end

local f = CreateFrame("Frame")
f:RegisterEvent("QUEST_LOG_UPDATE")
f:RegisterEvent("PLAYER_LOGIN")
pcall(f.RegisterEvent, f, "QUEST_ACCEPTED")
pcall(f.RegisterEvent, f, "QUEST_REMOVED")
pcall(f.RegisterEvent, f, "QUEST_TURNED_IN")
f:SetScript("OnEvent", function(_, event)
  -- unser eigenes Auf-/Zuklappen loest QUEST_LOG_UPDATE aus: nicht endlos neu lesen
  if event == "QUEST_LOG_UPDATE" and GetTime() < ignoreUntil then return end
  dirty = true
  if ns.Refresh then ns.Refresh() end
end)

-- Swift Leveler: guides made from real play. While you level, the order you pick up, finish and
-- hand in quests (and the zones you move to) is recorded; save it as a guide, share it, and
-- anyone of your race can follow it step by step. Guides recorded by the community ship in
-- RecordedGuides.lua. Also: Freedoom Arcade on flights, and the zone's own map art.

local ADDON, NS = ...
local X = NS.Plus
local GOLD, BLUE, GRAY, GREEN, RED = "|cffffd100", "|cff66ccff", "|cff8899aa", "|cff33ff66", "|cffff6655"
local floor = math.floor
local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end

---------------------------------------------------------------------------------------------
-- The journal: what this character does, in order. Steps use the Swift route format:
-- { kind, questID, level } and for a new zone { "go", 0, level, { mapID, x*1000, y*1000 } }.
---------------------------------------------------------------------------------------------

local MAX_STEPS = 4000

local function journal()
  local c = SwiftLevelerCharDB
  if not c.journal then
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    c.journal = { race = raceID, class = classID, faction = UnitFactionGroup("player"), from = UnitLevel("player"), steps = {}, dropped = {} }
  end
  return c.journal
end

local function record(kind, id, extra)
  if SwiftLevelerDB.recordJourney == false or not SwiftLevelerCharDB then return end
  local j = journal()
  if #j.steps >= MAX_STEPS then return end
  local last = j.steps[#j.steps]
  if last and last[1] == kind and last[2] == (id or 0) and kind ~= "go" then return end
  j.steps[#j.steps + 1] = { kind, id or 0, UnitLevel("player"), extra }
  j.to = UnitLevel("player")
end
X.Record = record

local lastZone
local function recordZone()
  local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local info = m and C_Map.GetMapInfo(m)
  if not info or info.mapType ~= 3 or m == lastZone then return end
  lastZone = m
  local p = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(m, "player")
  if not p then return end
  local x, y = p:GetXY()
  record("go", 0, { m, floor(x * 1000), floor(y * 1000) })
end

local completeSeen = {}
local function checkComplete()
  local st = NS.Core and NS.Core.state
  if not st or not st.log then return end
  for id, e in pairs(st.log) do
    if e.complete and not completeSeen[id] then
      completeSeen[id] = true
      record("do", id)
    end
  end
end

-- Steps worth keeping: quests abandoned without being handed in are left out.
local function cleaned(j)
  local turned = {}
  for _, s in ipairs(j.steps) do if s[1] == "turnin" then turned[s[2]] = true end end
  local out = {}
  for _, s in ipairs(j.steps) do
    if s[1] == "go" or turned[s[2]] or not j.dropped[s[2]] then
      out[#out + 1] = { s[1], s[2], s[3], s[4] }
    end
  end
  -- Don't keep two zone moves in a row.
  local final = {}
  for _, s in ipairs(out) do
    local prev = final[#final]
    if s[1] == "go" and prev and prev[1] == "go" then final[#final] = s else final[#final + 1] = s end
  end
  return final
end

local RACES = { [1] = "Human", [2] = "Orc", [3] = "Dwarf", [4] = "Night Elf", [5] = "Undead", [6] = "Tauren", [7] = "Gnome", [8] = "Troll" }

function X.SaveJourneyAsGuide(name)
  local j = journal()
  local steps = cleaned(j)
  if #steps < 10 then msg("Not enough recorded yet: play a while and try again.") return end
  local key = ("rec:%d:%s:%d"):format(j.race or 0, UnitName("player") or "?", time())
  local lo, hi = steps[1][3], steps[#steps][3]
  name = (name and name ~= "") and name or ("%s %d-%d (recorded by %s)"):format(RACES[j.race] or "Guide", lo, hi, UnitName("player") or "you")
  SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
  SwiftLevelerDB.routes[key] = { name = name, race = j.race, class = j.class, from = lo, to = hi, steps = steps, recorded = true, made = time(),
    hours = nil, author = UnitName("player") }
  msg(("Saved %s: %d steps. It's under Guides; %s to share it."):format(GOLD .. name .. "|r", #steps, GOLD .. "/sl share guide|r"))
  return key
end

-- Text form: SLG1:race:class:name:steps, steps "p840@5,d840@6,t840@6,g1413/520/380@10".
local KIND = { pickup = "p", ["do"] = "d", turnin = "t", go = "g" }
local KINDR = { p = "pickup", d = "do", t = "turnin", g = "go" }

function X.EncodeGuide(r)
  local parts = {}
  for _, s in ipairs(r.steps) do
    if s[1] == "go" and s[4] then parts[#parts + 1] = ("g%d/%d/%d@%d"):format(s[4][1], s[4][2], s[4][3], s[3] or 0)
    elseif KIND[s[1]] then parts[#parts + 1] = ("%s%d@%d"):format(KIND[s[1]], s[2], s[3] or 0) end
  end
  return ("SLG1:%d:%d:%s:%s"):format(r.race or 0, r.class or 0, ((r.name or "Guide"):gsub("[:%s]", "_")), table.concat(parts, ","))
end

function X.DecodeGuide(text)
  local race, class, name, body = (text or ""):match("SLG1:(%d+):(%d+):([^:]*):([%w@/,]+)")
  if not race then return nil end
  local steps = {}
  for tok in body:gmatch("[^,]+") do
    local k, rest = tok:sub(1, 1), tok:sub(2)
    if k == "g" then
      local m, x, y, l = rest:match("^(%d+)/(%d+)/(%d+)@(%d+)$")
      if m then steps[#steps + 1] = { "go", 0, tonumber(l), { tonumber(m), tonumber(x), tonumber(y) } } end
    elseif KINDR[k] then
      local id, l = rest:match("^(%d+)@(%d+)$")
      if id then steps[#steps + 1] = { KINDR[k], tonumber(id), tonumber(l) } end
    end
  end
  if #steps == 0 then return nil end
  name = name:gsub("_", " ")
  return { name = name, race = tonumber(race), class = tonumber(class), steps = steps, recorded = true,
    from = steps[1][3], to = steps[#steps][3], made = time() }
end

function X.ImportGuideText(text)
  local r = X.DecodeGuide(text)
  if not r then return nil end
  SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
  local key = ("rec:%d:%s"):format(r.race, r.name)
  SwiftLevelerDB.routes[key] = r
  return r
end

function X.ShareGuide()
  local list = {}
  for key, r in pairs(SwiftLevelerDB.routes or {}) do if r.recorded then list[#list + 1] = r end end
  if #list == 0 then
    local key = X.SaveJourneyAsGuide()
    if not key then return end
    list[1] = SwiftLevelerDB.routes[key]
  end
  table.sort(list, function(a, b) return (a.made or 0) > (b.made or 0) end)
  local texts = {}
  for _, r in ipairs(list) do texts[#texts + 1] = X.EncodeGuide(r) end
  X.TextDialog("share guides", ("%d recorded guide(s). Press Ctrl+C, then paste in a GitHub issue (Share a recorded guide) or send to a friend: they use /sl import."):format(#list), table.concat(texts, "\n\n"))
end

-- Guides recorded by the community ship in RecordedGuides.lua as text; they're added on login.
local function loadShipped()
  for _, text in ipairs(NS.RecordedGuides or {}) do
    local r = X.DecodeGuide(text)
    if r then
      r.shipped = true
      SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
      SwiftLevelerDB.routes[("ship:%d:%s"):format(r.race, r.name)] = r
    end
  end
end

-- The Guides page: recorded guides for your race, and saving your own.
function X.RecordedGuidesInto(items)
  local _, _, raceID = UnitRace("player")
  local list, seen = {}, {}
  for key, r in pairs(SwiftLevelerDB.routes or {}) do
    if r.recorded and r.race == raceID then
      local sig = (r.name or "") .. "#" .. #r.steps
      local prev = seen[sig]
      -- The same guide saved, imported or shipped shows once (the shipped one wins).
      if not prev then seen[sig] = #list + 1 list[#list + 1] = { key = key, r = r }
      elseif r.shipped and not list[prev].r.shipped then list[prev] = { key = key, r = r } end
    end
  end
  table.sort(list, function(a, b) return (a.r.from or 0) < (b.r.from or 0) end)
  items[#items + 1] = { header = "Guides from real play", right = GRAY .. "recorded by players of your race|r" }
  for _, e in ipairs(list) do
    items[#items + 1] = { text = e.r.name, right = ("%d steps  ·  %d-%d"):format(#e.r.steps, e.r.from or 0, e.r.to or 0),
      tip = "Recorded while someone leveled: the quests in the order they really did them. Follow it step by step." ..
        (e.r.shipped and "\nShips with Swift Leveler." or "\nShift-click to delete."),
      onClick = function()
        if IsShiftKeyDown() and not e.r.shipped then SwiftLevelerDB.routes[e.key] = nil NS.Hub.Refresh() return end
        NS.Core.SetRoute(e.key)
      end }
  end
  local j = SwiftLevelerCharDB and SwiftLevelerCharDB.journal
  local n = j and #cleaned(j) or 0
  items[#items + 1] = { text = GOLD .. "Save my leveling as a guide|r", right = n .. " steps recorded",
    tip = "Turns what you've done on this character into a guide: the quests in the order you picked them up, finished and handed them in.",
    onClick = function() X.SaveJourneyAsGuide() NS.Hub.Refresh() end }
  items[#items + 1] = { text = GOLD .. "Share my recorded guides|r", onClick = X.ShareGuide }
end

---------------------------------------------------------------------------------------------
-- Freedoom Arcade by petllama: when it's installed, Swift Leveler opens it (/sl doom, and the
-- flight message). Swift Leveler doesn't ship it; it's his addon.
---------------------------------------------------------------------------------------------

X.ARCADE_URL = "https://github.com/petllama/FreedoomArcade/releases/latest"

function X.OpenDoom()
  local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
  if not FreedoomArcade_OnAddonCompartmentClick and load then pcall(load, "FreedoomArcade") end
  if FreedoomArcade_OnAddonCompartmentClick then
    FreedoomArcade_OnAddonCompartmentClick()
  elseif SlashCmdList and SlashCmdList.FREEDOOMARCADE then
    SlashCmdList.FREEDOOMARCADE("")
  else
    msg("Freedoom Arcade (by petllama) isn't installed or turned on. Get it on CurseForge (search \"Freedoom Arcade\") or GitHub, tick it in the AddOns list at character select, then restart the game. " .. X.ARCADE_URL)
  end
end

function X.HasDoom()
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  return FreedoomArcade_OnAddonCompartmentClick ~= nil or (loaded and loaded("FreedoomArcade"))
end

---------------------------------------------------------------------------------------------
-- Zone art: the zone's own map painting from the game, as a strip behind the zone banner.
---------------------------------------------------------------------------------------------

local artOf = setmetatable({}, { __mode = "k" })
function X.ZoneArt(frame, mapID)
  local art = artOf[frame] or {}
  artOf[frame] = art
  for _, t in ipairs(art) do t:Hide() end
  if SwiftLevelerDB.zoneArt == false or not C_Map.GetMapArtLayerTextures then return false end
  local ok, tiles = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  if not ok or type(tiles) ~= "table" or #tiles < 12 then return false end
  -- The map is 4 x 3 tiles; show the middle row, cropped to a band.
  local w, h = frame:GetWidth(), frame:GetHeight()
  for i = 1, 4 do
    local t = art[i]
    if not t then
      t = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
      art[i] = t
    end
    t:SetTexture(tiles[4 + i])
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * w / 4, 0)
    t:SetSize(w / 4, h)
    t:SetTexCoord(0, 1, 0.25, 0.25 + (h / (w / 4)))
    t:SetAlpha(0.45)
    t:Show()
  end
  return true
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do
  pcall(ev.RegisterEvent, ev, e)
end
local turnedAt = {}
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if not SwiftLevelerDB or not SwiftLevelerCharDB then return end
  if event == "PLAYER_LOGIN" then
    pcall(loadShipped)
    local st = NS.Core and NS.Core.state
    if st and st.log then for id, e in pairs(st.log) do if e.complete then completeSeen[id] = true end end end
    C_Timer.After(3, function() pcall(recordZone) end)
  elseif event == "QUEST_ACCEPTED" then
    -- Classic gives (log index, quest ID); newer clients give just the quest ID.
    local id = (type(a2) == "number" and a2 > 0) and a2 or a1
    if id then record("pickup", id) journal().dropped[id] = nil end
  elseif event == "QUEST_TURNED_IN" then
    if a1 then turnedAt[a1] = GetTime() record("turnin", a1) end
  elseif event == "QUEST_REMOVED" then
    -- Removed without being handed in: abandoned.
    if a1 and not (turnedAt[a1] and GetTime() - turnedAt[a1] < 5) then
      C_Timer.After(1, function()
        if not (turnedAt[a1] and GetTime() - turnedAt[a1] < 6) then journal().dropped[a1] = true completeSeen[a1] = nil end
      end)
    end
  elseif event == "QUEST_LOG_UPDATE" then
    C_Timer.After(0.5, function() pcall(checkComplete) end)
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(2, function() pcall(recordZone) end)
  end
end)

---------------------------------------------------------------------------------------------
-- Dropping quests that aren't worth it any more: gray or low XP for your level now, not
-- finished, leading nowhere worth going, and not a class quest. Asked at login and on level up
-- (or done by itself with "Drop low-value quests by myself"). /sl cleanup lists them.
---------------------------------------------------------------------------------------------

local function lowValue()
  local st, P = NS.Core and NS.Core.state, NS.Planner
  if not st or not st.log or not P or not P.get then return {} end
  local QDB = LibQuestieDB and LibQuestieDB.Quest
  local cdb = SwiftLevelerCharDB
  cdb.keepQuests = cdb.keepQuests or {}
  local level = UnitLevel("player")
  local range = st.trivialRange or 8
  local xpMax = UnitXPMax("player") or 1
  local out = {}
  for id, e in pairs(st.log) do
    local keep = e.complete or cdb.keepQuests[id] or cdb.focus == id
    if not keep and QDB then
      local classes = P.get(QDB, id, "requiredClasses")
      if classes and classes ~= 0 then keep = true end
    end
    if not keep then
      local qLevel = (P.QuestLevel and P.QuestLevel(id)) or level
      local xp = P.QuestXP(id, level) or 0
      local gray = qLevel < level - range
      local why
      if e.failed then why = "failed"
      elseif gray then why = "gray for you"
      elseif xp < xpMax * 0.02 then why = ("only %d XP"):format(xp) end
      -- Leads to a quest that's still worth doing: keep it.
      if why and not e.failed and QDB then
        local nxt = P.get(QDB, id, "nextQuestInChain")
        if nxt and nxt ~= 0 then
          local nl = (P.QuestLevel and P.QuestLevel(nxt)) or qLevel
          if nl >= level - range and (P.QuestXP(nxt, level) or 0) >= xpMax * 0.02 then why = nil end
        end
      end
      if why then out[#out + 1] = { id = id, name = e.title or ("Quest " .. id), level = qLevel, xp = xp, why = why } end
    end
  end
  table.sort(out, function(a, b) return a.level < b.level end)
  return out
end
X.LowValueQuests = lowValue

-- Abandons quests in one go (inside the click that asked for it).
local function drop(list)
  local n = 0
  for _, q in ipairs(list) do
    local ok = pcall(function()
      if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
        C_QuestLog.SetSelectedQuest(q.id)
        C_QuestLog.SetAbandonQuest()
        C_QuestLog.AbandonQuest()
      else
        local idx = GetQuestLogIndexByID and GetQuestLogIndexByID(q.id)
        if not idx or idx == 0 then error("not in log") end
        SelectQuestLogEntry(idx)
        SetAbandonQuest()
        AbandonQuest()
      end
    end)
    if ok then n = n + 1 end
  end
  if n > 0 then msg(("Dropped %d quest%s that weren't worth it any more."):format(n, n == 1 and "" or "s")) end
  return n
end

local dropWin
local function showDrop(list)
  if not dropWin then
    local f = CreateFrame("Frame", "SwiftLevelerDrop", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetPoint("CENTER", 0, 60)
    f:SetWidth(420)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    NS.UI.setBackdrop(f, { 0.035, 0.045, 0.065, 0.97 }, { 0.2, 0.6, 0.9, 1 })
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.title:SetText("|cffffffffSwift|r |cff33ccffLeveler|r  quests to drop")
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hint:SetPoint("TOPLEFT", 14, -36)
    f.hint:SetWidth(392)
    f.hint:SetJustifyH("LEFT")
    f.hint:SetText("These aren't worth your time now: little or no XP and nothing worth it after them. Dropping frees room in your quest log.")
    f.rows = {}
    f.dropBtn = NS.UI.FlatButton(f, "Drop marked", 120, { 1, 0.5, 0.4 })
    f.keepBtn = NS.UI.FlatButton(f, "Not now", 90)
    f.keepBtn:SetScript("OnClick", function() f:Hide() end)
    dropWin = f
  end
  local f = dropWin
  for _, r in ipairs(f.rows) do r:Hide() end
  local y = -62
  for i, q in ipairs(list) do
    local r = f.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, f)
      r:SetSize(392, 22)
      r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.text:SetPoint("LEFT", 0, 0)
      r.text:SetWidth(300)
      r.text:SetJustifyH("LEFT")
      r.btn = NS.UI.FlatButton(r, "Drop", 80, { 1, 0.5, 0.4 })
      r.btn:SetPoint("RIGHT", 0, 0)
      f.rows[i] = r
    end
    r.q, r.marked = q, true
    r.text:SetText(("|cffaaaaaa[%d]|r %s  |cff8899aa(%s)|r"):format(q.level, q.name, q.why))
    r.btn.text:SetText("Drop")
    r.btn:SetScript("OnClick", function(b)
      r.marked = not r.marked
      b.text:SetText(r.marked and "Drop" or "Keep")
      b:SetAlpha(r.marked and 1 or 0.6)
    end)
    r.btn:SetAlpha(1)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 14, y)
    r:Show()
    y = y - 24
  end
  f.dropBtn:ClearAllPoints()
  f.dropBtn:SetPoint("BOTTOMLEFT", 14, 12)
  f.keepBtn:ClearAllPoints()
  f.keepBtn:SetPoint("BOTTOMRIGHT", -14, 12)
  f.dropBtn:SetScript("OnClick", function()
    local go = {}
    for _, r in ipairs(f.rows) do
      if r:IsShown() and r.q then
        if r.marked then go[#go + 1] = r.q else SwiftLevelerCharDB.keepQuests[r.q.id] = true end
      end
    end
    drop(go)
    f:Hide()
  end)
  f:SetHeight(-y + 44)
  if NS.FitToScreen then f.swiftCentered = false NS.FitToScreen(f) end
  f:Show()
end

function X.CheckDrops(fromCommand)
  local db = SwiftLevelerDB
  if not fromCommand and db.suggestDrop == false and not db.autoDrop then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local list = lowValue()
  if #list == 0 then
    if fromCommand then msg("Nothing to drop: every quest in your log is still worth it.") end
    return
  end
  if db.autoDrop and not fromCommand then
    drop(list)
    if NS.Core and NS.Core.Replan then C_Timer.After(1, function() NS.Core.Replan(true) end) end
    return
  end
  showDrop(list)
end

do
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_LOGIN")
  ev:RegisterEvent("PLAYER_LEVEL_UP")
  ev:SetScript("OnEvent", function(_, e)
    C_Timer.After(e == "PLAYER_LOGIN" and 20 or 4, function() pcall(X.CheckDrops, false) end)
  end)
end

-- For tests.
X._record = record
X._cleaned = cleaned
X._journal = journal
X._loadShipped = loadShipped

---------------------------------------------------------------------------------------------
-- The quest you're on, marked in the Questie Tracker: a gold band behind its title and
-- objectives and a bar down its left side, so you can find it at a glance. Questie draws its
-- tracker from a pool of line frames (linePool1, linePool2, ...) that each carry the quest they
-- show (line.Quest.Id); we only add a texture behind them and never change Questie's own frames.
---------------------------------------------------------------------------------------------
local function currentQuestId()
  local cur = NS.Core and NS.Core.current
  if not cur or not cur.id then return nil end
  if cur.kind == "do" or cur.kind == "turnin" or cur.kind == "pickup" then return cur.id end
end

local function markOf(line)
  local m = line.swiftMark
  if m then return m end
  m = {}
  m.band = line:CreateTexture(nil, "BACKGROUND", nil, -7)
  m.band:SetPoint("TOPLEFT", line, "TOPLEFT", -6, 1)
  m.band:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 4, -1)
  m.band:SetColorTexture(1, 0.82, 0.1, 0.16)
  m.bar = line:CreateTexture(nil, "BACKGROUND", nil, -6)
  m.bar:SetPoint("TOPLEFT", line, "TOPLEFT", -8, 1)
  m.bar:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", -8, -1)
  m.bar:SetWidth(3)
  m.bar:SetColorTexture(1, 0.82, 0.1, 0.95)
  line.swiftMark = m
  return m
end

local function setMark(line, on)
  local m = line.swiftMark
  if not on then
    if m then m.band:Hide() m.bar:Hide() end
    return
  end
  m = markOf(line)
  m.band:Show()
  m.bar:Show()
end

function X.MarkQuestieTracker()
  local want = SwiftLevelerDB and SwiftLevelerDB.markTracker ~= false and currentQuestId() or nil
  for i = 1, 250 do
    local line = _G["linePool" .. i]
    if not line then break end
    local id = line.Quest and line.Quest.Id
    local on = want ~= nil and id == want and line:IsShown()
      and (line.mode == "quest" or line.mode == "objective")
    if on or line.swiftMark then pcall(setMark, line, on) end
  end
end

do
  local t = 0
  local f = CreateFrame("Frame")
  f:SetScript("OnUpdate", NS.Guard("quest timers", function(_, elapsed)
    t = t + elapsed
    if t < 0.5 then return end
    t = 0
    if _G.linePool1 then pcall(X.MarkQuestieTracker) end
  end, 1))
end
X.LowValueCount = function() local ok, l = pcall(lowValue) return ok and type(l) == "table" and #l or 0 end

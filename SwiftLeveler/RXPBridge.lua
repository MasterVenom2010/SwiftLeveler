-- Swift Leveler: show your RestedXP guide in Swift Leveler (with RestedXP's permission).
-- When the RestedXP Guides addon is installed, running and has a guide loaded, Swift Leveler
-- reads RestedXP's current steps and where its arrow points, and shows them in its own window,
-- arrow, wisp and line. Nothing of RestedXP is copied or shipped: without RestedXP installed this
-- file does nothing. RestedXP keeps doing its own work (step completion, automation).

local ADDON, NS = ...
local R = {}
NS.RXP = R

local function rxp()
  local a = _G.RXP
  if type(a) == "table" and a.currentGuide and a.RXPFrame and a.RXPFrame.activeSteps then return a end
  return nil
end

function R.Available() return rxp() ~= nil end
-- On while RestedXP has a guide loaded, unless turned off in Settings (Follow my RestedXP guide).
function R.On() return rxp() ~= nil and not (SwiftLevelerDB and SwiftLevelerDB.followRXP == false) end

local KIND = {
  accept = "pickup", turnin = "turnin",
  complete = "do", collect = "do", buy = "repair", use = "do", mob = "do", unitscan = "do",
  ["goto"] = "goto", waypoint = "goto", home = "goto", zone = "goto",
  fly = "fly", fp = "fly", hs = "hearth", train = "train", trainer = "train", vendor = "repair", xp = "goto",
}

local function clean(s)
  if type(s) ~= "string" then return nil end
  s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%*", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return s ~= "" and s or nil
end

local function point(zone, x, y)
  local P = NS.Planner
  if not (P and P.makePoint and zone and x and y) then return nil end
  local ok, pt = pcall(P.makePoint, zone, x, y)
  return ok and pt or nil
end

local function questName(id)
  local P = NS.Planner
  return id and P and P.QuestName and P.QuestName(id) or nil
end

-- An element's line exactly as RestedXP's window shows it (its colours, icons and NPC names).
local function lineOf(a, el)
  if el.hideTooltip then return nil end
  local t = el.tooltipText
  if type(t) ~= "string" or t == "" then
    t = el.text
    if type(t) ~= "string" or t == "" or t == " " then return nil end
    local icon = el.icon or (type(a.icons) == "table" and a.icons[el.tag]) or ""
    if type(icon) ~= "string" then icon = "" end
    t = icon .. t
  end
  if a.ReplaceNpcIds then local ok, r = pcall(a.ReplaceNpcIds, t, el) if ok and type(r) == "string" then t = r end end
  if el.tag and not el.textOnly and el.completed then t = "|cff33ff66" .. t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r" end
  return t
end

local QUESTTAG = { accept = "pickup", turnin = "turnin", complete = "do", collect = "do" }

-- One card for a RestedXP step: its first line as the title, the rest of its lines under it,
-- word for word; the quest part (accept, turn in, do) sets the card's kind.
local function cardOf(a, step, st, arrowEl)
  local P = NS.Planner
  local lines, kind, qid, spot = {}, nil, nil, nil
  local anyKind, anyQid, openTag
  for _, el in ipairs(step.elements or {}) do
    local t = lineOf(a, el)
    if t then lines[#lines + 1] = t end
    if el.tag and QUESTTAG[el.tag] then
      local id = el.questId or (el.questIds and el.questIds[1])
      if not anyKind then anyKind, anyQid = QUESTTAG[el.tag], id end
      if not kind and not el.completed then kind, qid = QUESTTAG[el.tag], id end
    end
    if not openTag and el.tag and KIND[el.tag] and not el.completed and not el.textOnly then openTag = KIND[el.tag] end
    if el.zone and el.x and el.y then
      -- the first spot not yet reached; a reached one (RestedXP ticks those off) still counts
      -- when it's the only one, so the step can still be shown on the map
      if not el.skip and not (spot and not spot.skip) then spot = el
      elseif not spot then spot = el end
    end
  end
  kind, qid = kind or anyKind, qid or anyQid
  if #lines == 0 then return nil end
  local src = (arrowEl and arrowEl.step == step and arrowEl) or spot
  local pt = src and point(src.zone, src.x, src.y)
  -- no spot in the step: where the quest is done, picked up or handed in (nearest to you)
  if not pt and qid and P then
    local fn = (kind == "pickup" and P.starterPoints) or (kind == "turnin" and P.finisherPoints) or P.objectivePoints
    local ok, pts = pcall(fn, qid)
    if ok and type(pts) == "table" then
      local best, bd
      for _, e in ipairs(pts) do
        local q = e.pt or e
        local d = (st.pos and P.dist and P.dist(st.pos, q)) or 0
        if q and q.c and (not bd or d < bd) then best, bd = q, d end
      end
      pt = best
    end
  end
  local entry = qid and st.log and (P.LogEntry and P.LogEntry(st, qid) or st.log[qid]) or nil
  -- the card's title: the quest's name (short); under it every line of the step, word for word
  local plainFirst = lines[1]:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", "")
  local name = (qid and questName(qid)) or plainFirst
  return {
    kind = kind or openTag or (step.elements and step.elements[1] and KIND[step.elements[1].tag]) or "goto",
    id = qid, name = name, title = name,
    action = table.concat(lines, "\n"), keepColors = true,
    target = pt and { pt = pt, label = "" } or nil, noTarget = not pt or nil,
    dist = pt and st.pos and P.dist(st.pos, pt) or nil,
    open = entry and entry.open or nil,
    rxpStep = step.index, lines = lines,
  }
end

-- Enemies the active steps want killed or looted, for the markers over their heads:
-- .collect items (who drops them), .mob / .unitscan / .target names.
local function feedMarkers(a)
  local M, P = NS.Markers, NS.Planner
  if not (M and M.SetGuideTargets) then return end
  local byId, byName = {}, {}
  local IDB, get
  if P and P.Entities then local _, _, _, idb = P.Entities() IDB, get = idb, P.get end
  for _, step in ipairs(a.RXPFrame.activeSteps) do
    for _, el in ipairs(step.elements or {}) do
      if not el.completed and not el.skip then
        if el.tag == "collect" and el.id and IDB then
          local have = (NS.API and NS.API.GetItemCount(el.id)) or 0
          local need = el.qty or 1
          if have < need then
            local drops = get(IDB, el.id, "npcDrops")
            local label = el.itemName or get(IDB, el.id, "name")
            if type(drops) == "table" then
              for _, npc in pairs(drops) do
                if not byId[npc] then byId[npc] = { kind = "loot", label = label, progress = ("%d/%d"):format(have, need) } end
              end
            end
          end
        end
        for _, list in ipairs({ el.mobs, el.unitscan, el.targets }) do
          if type(list) == "table" then
            for _, nm in pairs(list) do
              if type(nm) == "string" and nm ~= "" then byName[nm] = byName[nm] or { kind = "kill", label = nm } end
            end
          end
        end
      end
    end
  end
  M.SetGuideTargets(byId, byName)
end
R.FeedMarkers = function() local a = rxp() if a then pcall(feedMarkers, a) elseif NS.Markers and NS.Markers.SetGuideTargets then NS.Markers.SetGuideTargets() end end

-- RestedXP's steps for Swift Leveler: the active steps (the one its arrow points into first),
-- then the next few, each as RestedXP words it.
function R.Steps(st)
  local a = rxp()
  if not a then return nil end
  pcall(feedMarkers, a)
  local out = {}
  local af = a.arrowFrame
  local arrowEl = af and af.element
  local active = {}
  for _, step in ipairs(a.RXPFrame.activeSteps) do active[#active + 1] = step end
  if arrowEl and arrowEl.step then
    table.sort(active, function(x, y)
      if (x == arrowEl.step) ~= (y == arrowEl.step) then return x == arrowEl.step end
      return (x.index or 0) < (y.index or 0)
    end)
  end
  local shown = {}
  for _, step in ipairs(active) do
    local c = cardOf(a, step, st, arrowEl)
    if c then out[#out + 1] = c shown[c.action] = true end
  end
  local steps = a.currentGuide.steps or {}
  local cur = tonumber(RXPCData and RXPCData.currentStep) or 1
  for i = cur + 1, math.min(#steps, cur + 8) do
    if #out >= 6 then break end
    local step = steps[i]
    if step and not step.active then
      local c = cardOf(a, step, st, nil)
      -- a later step that repeats one already shown (same words) isn't listed twice
      if c and not shown[c.action] then c.later = true shown[c.action] = true out[#out + 1] = c end
    end
  end
  -- the first card leads where RestedXP's arrow points now, also when the arrow's spot is a
  -- waypoint RestedXP made that belongs to no step (so the wisp and line agree with its arrow)
  local first = out[1]
  if first and arrowEl and arrowEl.zone and arrowEl.x and arrowEl.y
    and (not arrowEl.step or arrowEl.step.index == first.rxpStep) then
    local pt = point(arrowEl.zone, arrowEl.x, arrowEl.y)
    if pt then
      first.target, first.noTarget = { pt = pt, label = "" }, nil
      first.dist = st.pos and NS.Planner.dist(st.pos, pt) or first.dist
    end
  end
  -- a step with no spot of its own (travel somewhere, talk) points where the step after it is
  for i = #out - 1, 1, -1 do
    local c, nx = out[i], out[i + 1]
    if not c.target and nx.target then
      c.target, c.noTarget, c.dist = { pt = nx.target.pt, label = "" }, nil, nx.dist
    end
  end
  if #out == 0 then out[1] = { kind = "goto", name = "Follow your RestedXP guide", noTarget = true } end
  return out
end

-- Where RestedXP's arrow points right now: the heading (radians, counter-clockwise from north)
-- and the distance in yards, worked out the way RestedXP does it (HereBeDragons).
function R.ArrowVector()
  local a = rxp()
  local el = a and a.arrowFrame and a.arrowFrame.element
  if not (el and el.wx and el.wy) then return nil end
  local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
  if not HBD then return nil end
  local x, y, inst = HBD:GetPlayerWorldPosition()
  if not x then return nil end
  if el.instance and inst and el.instance ~= inst then return nil end
  return HBD:GetWorldVector(inst, x, y, el.wx, el.wy)
end

-- Skip: ticks every box of the step, as clicking them in RestedXP's window does,
-- so RestedXP moves on by itself.
function R.Skip(index)
  local a = rxp()
  if not a then return false end
  local step
  for _, s in ipairs(a.RXPFrame.activeSteps) do if s.index == index then step = s break end end
  step = step or (a.currentGuide.steps and a.currentGuide.steps[index])
  if not step then return false end
  for _, el in ipairs(step.elements or {}) do
    if not el.textOnly then
      if type(a.SetElementComplete) == "function" then pcall(a.SetElementComplete, el)
      else el.completed, el.skip = true, true end
    end
  end
  step.completed = true
  -- then move RestedXP on to the step after it, as RestedXP's own "go to step" does; the
  -- finished steps before it leave the list
  local nextIndex = (step.index or index) + 1
  if type(a.SetStep) == "function" then
    local ok = pcall(a.SetStep, nextIndex)
    if ok then return true end
  end
  a.updateSteps = true
  if type(a.UpdateStepCompletion) == "function" then pcall(a.UpdateStepCompletion) end
  return true
end

-- "RestedXP · Durotar 1-6": the guide's own name.
function R.Label()
  local a = rxp()
  local g = a and a.currentGuide
  if not g then return nil end
  return "RestedXP · " .. (g.displayName or g.name or "Guide")
end

-- Quests RestedXP takes in its active steps (Swift Leveler's auto-accept takes only these).
function R.Worthy()
  local a, w = rxp(), {}
  if not a then return w end
  for _, step in ipairs(a.RXPFrame.activeSteps) do
    for _, el in ipairs(step.elements or {}) do
      if el.tag == "accept" and el.questId then w[el.questId] = true end
    end
  end
  return w
end

-- Swift Leveler follows along when RestedXP changes step or its arrow moves on.
local hooked, pending, lastArrow = false, false, nil
local function replanSoon()
  if pending then return end
  pending = true
  C_Timer.After(0.2, function()
    pending = false
    if R.On() and NS.Core and NS.Core.Replan then NS.Core.Replan(true) end
  end)
end
function R.Hook()
  local a = _G.RXP
  if hooked or type(a) ~= "table" or not hooksecurefunc then return end
  hooked = true
  for _, fn in ipairs({ "SetStep", "UpdateStepCompletion", "LoadGuide", "ReloadGuide" }) do
    if type(a[fn]) == "function" then hooksecurefunc(a, fn, replanSoon) end
  end
  if type(a.UpdateGotoSteps) == "function" then
    hooksecurefunc(a, "UpdateGotoSteps", function()
      local el = a.arrowFrame and a.arrowFrame.element
      if el ~= lastArrow then lastArrow = el replanSoon() end
    end)
  end
end

-- RestedXP stops working out its steps while its window is hidden. When Swift Leveler shows the
-- guide instead, keep RestedXP running behind the scenes (its window stays hidden).
local loading = false -- during a loading screen RestedXP rests on purpose
local lw = CreateFrame("Frame")
lw:RegisterEvent("PLAYER_LEAVING_WORLD")
lw:RegisterEvent("PLAYER_ENTERING_WORLD")
lw:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LEAVING_WORLD" then loading = true
  else C_Timer.After(3, function() loading = false end) end
end)
local function keepAwake()
  if loading then return end
  local a = rxp()
  if not a or not a.isHidden then return end
  if SwiftLevelerDB and SwiftLevelerDB.followRXP == false then return end
  local prof = a.settings and a.settings.profile
  if prof and prof.standbyMode and not prof.showEnabled then return end -- RestedXP switched off
  if not (IsLoggedIn and IsLoggedIn()) then return end
  a.isHidden = false
end
R.KeepAwake = keepAwake
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5, function() pcall(keepAwake) end) end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, name)
  if event == "PLAYER_LOGIN" or name == "RXPGuides" then
    pcall(R.Hook)
    if R.On() then replanSoon() end
  end
end)

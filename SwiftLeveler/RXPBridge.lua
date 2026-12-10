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

-- RestedXP's steps for Swift Leveler: the element its arrow points to first, then the other
-- open elements of its active steps, then the next steps.
function R.Steps(st)
  local a = rxp()
  if not a then return nil end
  local P = NS.Planner
  local out, seen = {}, {}
  local af = a.arrowFrame
  local arrowEl = af and af.element
  local function add(el, step, isArrow)
    if #out >= 6 or seen[el] then return end
    seen[el] = true
    local kind = KIND[el.tag] or "goto"
    local qid = el.questId or (el.questIds and el.questIds[1])
    if kind == "do" and not qid then kind = "goto" end
    local text = clean(el.text) or clean(el.tooltipText) or clean(el.rawtext)
    local name = (qid and (kind == "pickup" or kind == "turnin" or kind == "do") and (questName(qid) or text)) or text
      or (step and clean(step.title)) or "Next step"
    local src = (isArrow and el) or el
    local pt = point(src.zone, src.x, src.y)
    if not pt and el.parent then pt = point(el.parent.zone, el.parent.x, el.parent.y) end
    local entry = qid and st.log and (P.LogEntry and P.LogEntry(st, qid) or st.log[qid]) or nil
    out[#out + 1] = {
      kind = kind, id = qid, name = name, instruction = text,
      target = pt and { pt = pt, label = clean(el.title) or name } or nil, noTarget = not pt or nil,
      dist = pt and st.pos and P.dist(st.pos, pt) or nil,
      open = entry and entry.open or nil,
      rxpStep = step and step.index, note = step and clean(step.tip or step.note) or nil,
    }
  end
  -- the arrow's target first: a "goto" with the step's main goal as its name
  if arrowEl and not arrowEl.skip and arrowEl.step and arrowEl.step.active then
    local step = arrowEl.step
    local main
    for _, el in ipairs(step.elements or {}) do
      if el.tag and el.tag ~= "goto" and not el.completed and not el.skip and (el.text or el.questId) then main = el break end
    end
    if main then
      seen[arrowEl] = true
      local before = #out
      add(main, step, false)
      local e = out[before + 1]
      local pt = point(arrowEl.zone, arrowEl.x, arrowEl.y)
      if e and pt then e.target = { pt = pt, label = e.target and e.target.label or e.name } e.noTarget = nil e.dist = st.pos and P.dist(st.pos, pt) or nil end
    else
      add(arrowEl, step, true)
    end
  end
  for _, step in ipairs(a.RXPFrame.activeSteps) do
    for _, el in ipairs(step.elements or {}) do
      if el.tag and not el.completed and not el.skip and not el.textOnly and (el.text or el.questId) then add(el, step) end
    end
  end
  -- the next few steps
  local steps = a.currentGuide.steps or {}
  local cur = tonumber(RXPCData and RXPCData.currentStep) or 1
  for i = cur + 1, math.min(#steps, cur + 6) do
    if #out >= 6 then break end
    local step = steps[i]
    if step and not step.active then
      for _, el in ipairs(step.elements or {}) do
        if el.tag and el.tag ~= "goto" and not el.completed and (el.text or el.questId) then add(el, step) out[#out].later = true break end
      end
    end
  end
  if #out == 0 then out[1] = { kind = "goto", name = "Follow your RestedXP guide", noTarget = true } end
  return out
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

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, name)
  if event == "PLAYER_LOGIN" or name == "RXPGuides" then
    pcall(R.Hook)
    if R.On() then replanSoon() end
  end
end)

-- Swift Leveler: the guide follows Polestar's own engine (Engine/, Polestar's files, GPL-3.0-only),
-- step for step as Polestar does. This file only reads that engine's current step and turns it
-- into Swift Leveler's steps (card, wisp, arrow, markers), and gives the guide menu its items.

local ADDON, NS = ...
local B = {}
NS.EngineBridge = B

local function ens() return SwiftLevelerEngineNS end
local function E() local ns = ens() return ns and ns.Engine end

-- On unless turned off (/sl engine off): the engine and its guides have to be there.
function B.On()
  return E() ~= nil and not (SwiftLevelerDB and SwiftLevelerDB.engine == false)
end

local KIND = {
  accept = "pickup", turnin = "turnin",
  kill = "do", collect = "do", complete = "do", use = "do", interact = "do", cast = "do",
  ["goto"] = "goto", enter = "goto", sethome = "goto", talk = "goto", level = "goto", die = "goto",
  abandon = "goto", equip = "goto", auction = "goto", task = "goto",
  fly = "fly", getfp = "goto", hearth = "hearth", train = "train", vendor = "repair", buy = "repair",
}

local function point(map, x, y)
  local P = NS.Planner
  if not (P and P.makePoint and map and x and y) then return nil end
  local ok, pt = pcall(P.makePoint, map, x, y)
  return ok and pt or nil
end

-- Notes as Swift Leveler shows them: without the lines about reporting to Polestar.
local function clean(text)
  if type(text) ~= "string" or not text:find("Polestar", 1, true) then return text end
  local out = {}
  for sentence in (text .. " "):gmatch("(.-[%.!?:]%s+)") do
    if not sentence:find("Polestar", 1, true) then out[#out + 1] = sentence end
  end
  local r = table.concat(out):gsub("%s+$", "")
  return r ~= "" and r or nil
end
B.Clean = clean

local function stepOf(view, goalIndex, g, st, wp, main)
  local P = NS.Planner
  local kind = KIND[g.t] or "goto"
  if kind == "do" and not g.quest then kind = "goto" end
  local pt = (main and wp and point(wp.map, wp.x, wp.y)) or point(g.map, g.x, g.y)
  local entry = g.quest and st.log and (P.LogEntry and P.LogEntry(st, g.quest) or st.log[g.quest]) or nil
  local name = (g.quest and (kind == "pickup" or kind == "turnin" or kind == "do") and g.subject) or g.text or g.subject or view.title
  local s = {
    kind = kind, id = g.quest, name = name,
    target = pt and { pt = pt, label = g.npcName or g.subject or view.title } or nil,
    noTarget = not pt or nil,
    dist = pt and st.pos and P.dist(st.pos, pt) or nil,
    open = entry and entry.open or nil,
    note = clean((main and (g.note or view.note)) or g.note or nil),
    instruction = g.text,
    action = B.Action(g),
    engineStep = view.index, engineGoal = goalIndex,
    xp = g.quest and P.QuestXP and P.QuestXP(g.quest, st.level) or nil,
  }
  return s
end

-- One plain sentence for the card: what to do there.
local W = "|cffffffff"
function B.Action(g)
  local who = g.npcName and (W .. g.npcName .. "|r")
  local t = g.t
  if t == "getfp" then return who and ("Talk to %s, the flight master, to learn this flight path."):format(who) or "Talk to the flight master to learn this flight path." end
  if t == "fly" then return (g.text or "Take the flight") .. (who and (": talk to " .. who .. ".") or ".") end
  if t == "train" then return who and ("Talk to %s to train."):format(who) or "Train at your trainer." end
  if t == "vendor" then return who and ("Talk to %s to sell and repair."):format(who) or "Sell and repair." end
  if t == "buy" then return (g.text or "Buy") .. (who and (" from " .. who) or "") .. "." end
  if t == "sethome" then return who and ("Talk to %s to make this inn your home."):format(who) or "Make this inn your home." end
  if t == "talk" then return who and ("Talk to %s."):format(who) or g.text end
  if t == "hearth" then return "Use your Hearthstone." end
  if t == "goto" or t == "enter" then return g.text and (g.text:gsub("%.$", "") .. ".") or nil end
  if t == "accept" or t == "turnin" or t == "kill" or t == "collect" or t == "complete" then return nil end
  return g.text
end

-- The steps for Swift Leveler, the engine's current step first (the goal its arrow points to
-- first), then the next few steps. -> list (empty while the engine has no step)
function B.Steps(st)
  local Eng = E()
  if not Eng then return nil end
  local i = Eng.GetStepIndex()
  if not i then return {} end
  local okV, view = pcall(Eng.GetStepView, i)
  if not okV or type(view) ~= "table" then return {} end
  local wp = Eng.GetWaypoint()
  if wp and wp.stepIndex ~= i then wp = nil end
  local goals = view.goals or {}
  local order = {}
  if wp and wp.goalIndex and goals[wp.goalIndex] then order[1] = wp.goalIndex end
  for gi in ipairs(goals) do if gi ~= order[1] then order[#order + 1] = gi end end
  local out = {}
  for n, gi in ipairs(order) do
    local g = goals[gi]
    if g and g.t ~= "note" and g.status ~= "done" and not g.ticked then
      out[#out + 1] = stepOf(view, gi, g, st, wp, #out == 0)
    end
  end
  if #out == 0 then
    -- a step with nothing to point at (a note): show it as it is
    out[1] = { kind = "goto", name = view.title or "Next step", note = clean(view.note), noTarget = true, engineStep = i }
  end
  -- up next: the following steps' first open goal
  local total = Eng.GetStepCount() or 0
  local j, added = i + 1, 0
  while j <= total and added < 4 do
    local okN, v = pcall(Eng.GetStepView, j)
    if okN and type(v) == "table" and not v.skipped then
      for gi, g in ipairs(v.goals or {}) do
        if g.t ~= "note" and g.status ~= "done" then
          local s = stepOf(v, gi, g, st, nil, false)
          s.later = true
          out[#out + 1] = s
          added = added + 1
          break
        end
      end
    end
    j = j + 1
  end
  return out
end

-- Quests the engine takes now or soon (Swift Leveler's auto-accept takes only these).
function B.Worthy()
  local Eng, w = E(), {}
  if not Eng then return w end
  local i = Eng.GetStepIndex()
  if not i then return w end
  for j = i, math.min(i + 3, Eng.GetStepCount() or i) do
    local ok, v = pcall(Eng.GetStepView, j)
    if ok and type(v) == "table" then
      for _, g in ipairs(v.goals or {}) do
        if g.t == "accept" and g.quest then w[g.quest] = true end
      end
    end
  end
  return w
end

local function levels(g)
  local lo, hi = g and g.minLevel, g and g.maxLevel
  if lo and hi then return ("%d-%d"):format(lo, hi) end
  return lo and tostring(lo) or nil
end

-- "The Barrens & Stonetalon Mountains (24-27)", as the guide menu names it.
function B.GuideLabel(g)
  if not g then return nil end
  local lv = levels(g)
  return (g.title or g.id) .. (lv and (" (" .. lv .. ")") or "")
end

function B.Label()
  local Eng = E()
  local g = Eng and Eng.GetGuide()
  if not g then return nil end
  local i, n = Eng.GetStepIndex(), Eng.GetStepCount()
  return "Leveling · " .. B.GuideLabel(g), i, n
end

-- Leveling guides for your faction, in level bands like the guide menu's folders.
local BANDS = { { 1, 30 }, { 30, 40 }, { 40, 50 }, { 50, 60 } }
function B.Folders()
  local ns = ens()
  if not (ns and ns.Guides and ns.Guides.List) then return {} end
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local folders = {}
  for _, b in ipairs(BANDS) do folders[#folders + 1] = { label = ("%s %d-%d"):format(faction or "", b[1], b[2]), lo = b[1], hi = b[2], guides = {} } end
  for _, h in ipairs(ns.Guides.List()) do
    if h.category == "Leveling" and (not h.faction or h.faction == faction or h.faction == "Both") then
      local lo = h.minLevel or 1
      for _, f in ipairs(folders) do
        if lo >= f.lo and (lo < f.hi or f.hi == 60) then f.guides[#f.guides + 1] = h break end
      end
    end
  end
  local out = {}
  for _, f in ipairs(folders) do
    table.sort(f.guides, function(a, b) return (a.minLevel or 0) < (b.minLevel or 0) end)
    if #f.guides > 0 then out[#out + 1] = f end
  end
  return out
end

local function replan() if NS.Core and NS.Core.Replan then NS.Core.Replan(true) end end

-- A guide you picked yourself stays, even below your level (until you pick "Guide for my level").
function B.SetGuide(id, auto)
  local Eng = E()
  if Eng and id then
    B.picked = not auto and id or nil
    Eng.SetGuide(id)
    replan()
  end
end

function B.MenuItems()
  local Eng = E()
  if not Eng then return { { text = "The guide isn't loaded", disabled = true } } end
  local cur = Eng.GetGuide()
  local items = {}
  items[#items + 1] = { text = "Guide for my level", icon = "sparkle", onClick = function()
    local ns = ens()
    local id = ns and ns.Guides and ns.Guides.Suggest and ns.Guides.Suggest() or Eng.StartingGuide()
    if id then B.SetGuide(id, true) end
  end }
  items[#items + 1] = { text = "Previous step", icon = "chevron-left", onClick = function() Eng.Prev() replan() end }
  items[#items + 1] = { text = "Next step", icon = "chevron-right", onClick = function() Eng.Next() replan() end }
  items[#items + 1] = { text = "Skip this step", icon = "skip", onClick = function() Eng.Skip() replan() end }
  items[#items + 1] = { divider = true }
  items[#items + 1] = { header = true, text = "Guides" }
  for _, folder in ipairs(B.Folders()) do
    items[#items + 1] = { text = folder.label, icon = "book", submenu = function()
      local sub = { { header = true, text = folder.label } }
      for _, h in ipairs(folder.guides) do
        sub[#sub + 1] = { text = B.GuideLabel(h), checked = cur and cur.id == h.id or false, onClick = function() B.SetGuide(h.id) end }
      end
      return sub
    end }
  end
  return items
end

function B.ShowMenu(anchor)
  if NS.Style and NS.Style.Menu then NS.Style.Menu(anchor, B.MenuItems()) end
end

function B.Status()
  local Eng = E()
  if not Eng then return { "The guide engine isn't loaded." } end
  local g = Eng.GetGuide()
  local i = Eng.GetStepIndex()
  local view = i and Eng.GetStepView(i)
  local wp = Eng.GetWaypoint()
  return {
    ("Guide: %s, step %s of %d."):format(g and B.GuideLabel(g) or "none", tostring(i), Eng.GetStepCount() or 0),
    ("Step: %s."):format(view and view.title or "-"),
    ("Arrow: %s."):format(wp and (wp.label or wp.kind) or "-"),
  }
end

-- Swift Leveler replans whenever the engine's step, goals or arrow change.
local hooked = false
function B.Hook()
  local ns = ens()
  if hooked or not (ns and ns.On) then return end
  hooked = true
  for _, m in ipairs({ "STEP_CHANGED", "STEP_UPDATED", "WAYPOINT_CHANGED", "GUIDE_CHANGED", "GUIDE_PLACED", "TABS_CHANGED" }) do
    ns.On(m, function() if B.On() then replan() end end)
  end
  -- the other faction's guides are never needed: let them go
  local mine = UnitFactionGroup and UnitFactionGroup("player")
  if SwiftLevelerEngineParts and mine then
    for name in pairs(SwiftLevelerEngineParts) do
      if not name:find(mine, 1, true) then SwiftLevelerEngineParts[name] = nil end
    end
  end
end

-- Polestar's guide window answers a few questions the engine asks (an outgrown guide, a
-- finished guide, which zone next). Swift Leveler has no such window, so it answers them the
-- way Polestar recommends, at once:
--   * an outgrown guide: on to the guide for your level (the one Polestar suggests);
--   * a finished guide: the next one loads;
--   * a choice of zones: Polestar's recommended one;
--   * a group quest: skipped (the solo route), as a dungeon is.
do
  local ns = ens()
  -- A leveling guide counts as outgrown once you reach its top level (Polestar waits 3 levels
  -- past it): you're always on the guide for your level, never one below it.
  if ns and ns.Engine then ns.Engine.OUTGROWN = 0 end
  if ns and ns.OnInit and ns.On then
    ns.OnInit(function()
      if not ns.Set then return end
      ns.Set("behavior.guideEnd", "continue")
      ns.Set("behavior.routeChoice", "recommended")
      ns.Set("behavior.groupQuests", "skip")
      ns.Set("behavior.lostQuests", "back")
    end)
    local function later(fn) if C_Timer and C_Timer.After then C_Timer.After(0, fn) else fn() end end
    ns.On("GUIDE_OUTLEVELED", function(id, suggested)
      if not B.On() or not suggested or suggested == id or B.picked == id then return end
      later(function()
        local Eng = E()
        local g = Eng and Eng.GetGuide()
        if g and g.id == id then
          Eng.SetGuide(suggested)
          if NS.Core and NS.Core.msg then
            local h = ns.Guides and ns.Guides.Get and ns.Guides.Get(suggested)
            NS.Core.msg(("On to |cffffd100%s|r, the guide for your level."):format(B.GuideLabel(h) or suggested))
          end
          replan()
        end
      end)
    end)
    ns.On("GUIDE_END", function(id)
      if not B.On() then return end
      later(function() local Eng = E() if Eng and Eng.StartNext(id) then replan() end end)
    end)
    ns.On("ROUTE_CHOICE", function(fromId)
      if not B.On() then return end
      later(function()
        local Eng = E()
        local c = Eng and Eng.GetRouteChoice(fromId)
        if c and c.recommended and not c.chosen then Eng.ChooseRoute(fromId, c.recommended) replan() end
      end)
    end)
  end
end

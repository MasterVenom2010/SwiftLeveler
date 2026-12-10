-- Swift Leveler: the ··· menu (card window, minimap button, floating button), Quick settings,
-- the All steps window and Nearby services.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local M = {}
NS.Menus = M

local function St() return NS.Style end
local function fmtDist(d)
  if not d then return "" end
  if d < 1000 then return ("%d yd"):format(d) end
  return ("%.1fk yd"):format(d / 1000)
end
local function fmtXP(xp)
  if not xp then return "" end
  if xp >= 1000 then return ("%.1fk XP"):format(xp / 1000) end
  return ("%d XP"):format(xp)
end

M.KIND_ICON = { pickup = "exclaim", ["do"] = "sword", turnin = "question", ["goto"] = "pin", zone = "map", fly = "fly",
  hearth = "hearth", train = "train", repair = "hammer", talent = "talent", boat = "fly" }

-- Finished quests waiting in your log, nearest hand-in first.
local function readyQuests()
  local st = NS.Core.state
  local P = NS.Planner
  local out = {}
  for id, e in pairs(st.log or {}) do
    if e.complete then
      local pts = P.finisherPoints and P.finisherPoints(id) or {}
      local d
      if st.pos and P.nearest and #pts > 0 then local _, dd = P.nearest(pts, st.pos) d = dd end
      out[#out + 1] = { id = id, d = d or 1e9, name = e.title or P.QuestName(id) or ("Quest " .. id) }
    end
  end
  table.sort(out, function(a, b) return a.d < b.d end)
  return out
end
M.ReadyQuests = readyQuests

-- Flight masters, inns, banks, mailboxes, trainers: the nearest of each.
function M.Services()
  local E, X, P = NS.Extras, NS.Plus, NS.Planner
  local pos = NS.Core.state and NS.Core.state.pos
  local kinds = {
    { "Flight master", "fly", E and E.flightMasters, "npc" },
    { "Innkeeper", "hearth", E and E.inns, "npc" },
    { "Repair", "hammer", E and E.repairs, "npc" },
    { "Class trainer", "train", E and E.trainers, "npc" },
    { "Bank", "coin", X and X.banks, "npc" },
    { "Auction house", "coin", X and X.auctions, "npc" },
    { "Mailbox", "scroll", X and X.mailboxes, "object" },
  }
  local items = {}
  for _, k in ipairs(kinds) do
    local best, bestD
    if pos and k[3] then
      for _, id in ipairs(k[3]) do
        local pts = (k[4] == "object" and P.objectPoints or P.npcPoints)(id) or {}
        if #pts > 0 then
          local p, d = P.nearest(pts, pos)
          if p and d and (not bestD or d < bestD) then best, bestD = p, d end
        end
      end
    end
    if best then
      items[#items + 1] = { text = k[1], icon = k[2], right = fmtDist(bestD), onClick = function()
        NS.Core.GoToPoints(k[1], { { pt = best.pt, label = best.label or k[1] } })
      end }
    else
      items[#items + 1] = { text = k[1], icon = k[2], right = "none near", disabled = true }
    end
  end
  return items
end

local function toggle(key, after)
  return function()
    SwiftLevelerDB[key] = not (SwiftLevelerDB[key] == true)
    if after then after() end
    if NS.Settings and NS.Settings.Refresh then NS.Settings.Refresh() end
  end
end

-- Following a RestedXP guide: a trip to everyone you can hand finished quests to, nearest
-- first (quests handed in to the same person are one stop), then back to the guide.
function M.HandInTrip(ready)
  local P, st = NS.Planner, NS.Core.state
  local stops = {}
  for _, r in ipairs(ready) do
    local pts = P.finisherPoints and P.finisherPoints(r.id) or {}
    local best = (#pts > 0 and st.pos and P.nearest) and P.nearest(pts, st.pos) or pts[1]
    local pt = best and (best.pt or best)
    if pt and pt.c then
      local key = ("%d:%d:%d"):format(pt.c, math.floor(pt.x / 20), math.floor(pt.y / 20))
      local s = stops[key]
      if not s then
        s = { pt = pt, who = best.label, quests = {}, names = {} }
        stops[key] = s
        stops[#stops + 1] = s
      end
      s.quests[#s.quests + 1] = r.id
      s.names[#s.names + 1] = r.name
    end
  end
  if #stops == 0 then NS.Core.msg("Couldn't find where to hand those in.") return end
  -- nearest stop first, then the nearest to that one, and so on
  local order, from = {}, st.pos
  local left = {}
  for i = 1, #stops do left[i] = stops[i] end
  while #left > 0 do
    local bi, bd = 1, math.huge
    -- a stop on another continent (no distance) goes last, not first
    for i, s in ipairs(left) do
      local d = from and P.dist(from, s.pt) or nil
      if not d then d = 1e9 + i end
      if d < bd then bi, bd = i, d end
    end
    local s = table.remove(left, bi)
    order[#order + 1] = s
    from = s.pt
  end
  local queue = {}
  for _, s in ipairs(order) do
    queue[#queue + 1] = { pt = s.pt, label = "Hand in: " .. table.concat(s.names, ", ") .. (s.who and (" (" .. s.who .. ")") or ""),
      goal = { type = "handin", quests = s.quests } }
  end
  local first = table.remove(queue, 1)
  SwiftLevelerCharDB.point = { pt = first.pt, label = first.label, goal = first.goal, queue = queue,
    guide = "your RestedXP guide", total = #queue + 1 }
  NS.Core.current = nil
  NS.Core.Replan(true)
  NS.Core.msg(("Handing in %d finished quest%s at %d stop%s, then back to your guide."):format(#ready, #ready == 1 and "" or "s", #order, #order == 1 and "" or "s"))
end

-- Keeps a hand-in trip nearest-first from where you are now (called on every replan).
function M.ReorderTrip(pos)
  local cp = SwiftLevelerCharDB.point
  if not (cp and cp.goal and cp.goal.type == "handin") then return end
  local P, G = NS.Planner, NS.Goals
  local all = { { pt = cp.pt, label = cp.label, goal = cp.goal } }
  for _, q in ipairs(cp.queue or {}) do all[#all + 1] = q end
  local keep = {}
  for _, s in ipairs(all) do
    local done = G and s.goal and G.Check(s.goal)
    if not done then keep[#keep + 1] = s end
  end
  if #keep == 0 then return end -- the normal "done" path finishes the trip
  local bi, bd = 1, math.huge
  for i, s in ipairs(keep) do
    local d = pos and P.dist(pos, s.pt) or nil
    if not d then d = 1e9 + i end
    if d < bd then bi, bd = i, d end
  end
  local first = table.remove(keep, bi)
  local function dd(s) return (pos and P.dist(pos, s.pt)) or 1e9 end
  table.sort(keep, function(a, b) return dd(a) < dd(b) end)
  local same = first.label == cp.label and #keep == #(cp.queue or {})
  if same then for i, s in ipairs(keep) do if cp.queue[i].label ~= s.label then same = false break end end end
  if same then return end
  local newFirst = first.label ~= cp.label
  cp.pt, cp.label, cp.goal, cp.queue = first.pt, first.label, first.goal, keep
  if newFirst then NS.Core.current = nil end
end

-- The ··· menu.
function M.Main(anchor, where)
  local cdb = SwiftLevelerCharDB
  local items = {}
  local function add(t) items[#items + 1] = t end
  local ready = readyQuests()
  add({ text = #ready > 0 and (NS.Style.T("Hand in finished quests (%d)")):format(#ready) or "None to hand in", icon = "question", disabled = #ready == 0,
    tip = "Takes you to the nearest place to hand in a finished quest.",
    onClick = function()
      if NS.RXP and NS.RXP.On() and M.HandInTrip then M.HandInTrip(ready) else NS.Core.Focus(ready[1].id) end
    end })
  local drop = NS.Plus and NS.Plus.LowValueCount and NS.Plus.LowValueCount() or 0
  add({ text = drop > 0 and (NS.Style.T("Clean up quest log (%d)")):format(drop) or "Quest log is clean", icon = "trash", disabled = drop == 0,
    onClick = function() NS.Plus.CheckDrops(true) end })
  if SwiftLevelerCharDB.point then
    add({ text = "Back to your guide", icon = "chevron-left", tip = "Stops this trip (hand-ins, a place you picked) and goes back to the guide.",
      onClick = function() NS.Core.BackToGuide() end })
  end
  add({ text = "Skip this step", icon = "skip", disabled = not NS.Core.current, onClick = function() NS.Core.SkipCurrent() end })
  add({ text = "Pause the guide", icon = "pause", checked = cdb.paused == true, tip = "No line, arrow or quest automation until you go on.", onClick = function() NS.Core.TogglePause() end })
  add({ divider = true })
  add({ text = "Settings", icon = "gear", onClick = function() NS.Settings.Toggle("basics") end })
  add({ text = "Move frames", icon = "move", onClick = function() if NS.Movers then NS.Movers.Start() end end })
  add({ text = "Report a problem", icon = "bug", onClick = function() if NS.Tools then NS.Tools.ShowReport() end end })
  add({ text = "Reload UI", icon = "reload", onClick = function() NS.Reload() end })
  return St().Menu(anchor, items, where)
end

---------------------------------------------------------------------------------------------
-- Quick settings: the few things people change mid-play, in a small popover.
---------------------------------------------------------------------------------------------
local quick
function M.ShowQuick(anchor)
  local S = St()
  if quick and quick:IsShown() then quick:Hide() return end
  if not quick then
    quick = S.Window("SwiftLevelerQuick", 300, 330, "SWIFT LEVELER", "Quick settings")
    quick:SetFrameStrata("DIALOG")
    quick.rows = {}
    local y = -62
    local function switchRow(label, key, after)
      local r = CreateFrame("Button", nil, quick)
      r:SetHeight(30)
      r:SetPoint("TOPLEFT", 14, y) r:SetPoint("RIGHT", -14, 0)
      local t = S.Font(r, 12, { 1, 1, 1, 0.92 }) t:SetPoint("LEFT", 2, 0) t:SetText(label)
      r.sw = S.Switch(r, function() return SwiftLevelerDB[key] ~= false and SwiftLevelerDB[key] ~= nil end, function(v)
        SwiftLevelerDB[key] = v and true or false
        if after then after() end
      end)
      r.sw:SetPoint("RIGHT", 0, 0)
      r:SetScript("OnClick", function() r.sw:Toggle() end)
      quick.rows[#quick.rows + 1] = r
      y = y - 32
    end
    local function rowWith(label, make)
      local r = CreateFrame("Frame", nil, quick)
      r:SetHeight(30)
      r:SetPoint("TOPLEFT", 14, y) r:SetPoint("RIGHT", -14, 0)
      local t = S.Font(r, 12, { 1, 1, 1, 0.92 }) t:SetPoint("LEFT", 2, 0) t:SetText(label)
      r.ctl = make(r)
      r.ctl:SetPoint("RIGHT", 0, 0)
      quick.rows[#quick.rows + 1] = r
      y = y - 32
    end
    switchRow("Lock windows", "locked")
    rowWith("Card background", function(r)
      return S.Slider(r, { min = 0.2, max = 1, step = 0.05, fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end,
        get = function() return SwiftLevelerDB.cardOpacity or 0.88 end,
        set = function(v) SwiftLevelerDB.cardOpacity = v if NS.Cards then NS.Cards.Restyle() end end }, 140)
    end)
    rowWith("Show the way", function(r)
      return S.Dropdown(r, { { "line", "Ground line" }, { "arrow", "Arrow" }, { "both", "Both" } },
        function() return SwiftLevelerDB.guide or "line" end,
        function(v) SwiftLevelerDB.guide = v SwiftLevelerDB.showArrow = v ~= "line" NS.UI.ApplyVisibility() end, 120)
    end)
    switchRow("Auto accept quests", "autoAccept")
    switchRow("Auto turn in quests", "autoTurnIn")
    switchRow("Next stop on the maps", "mapPins", function() SwiftLevelerDB.mapDots = SwiftLevelerDB.mapPins if NS.Markers then NS.Markers.RefreshMap() end end)
    local all = S.Button(quick, "All settings...", 140, 26, "ghost")
    all:SetPoint("BOTTOMRIGHT", -14, 14)
    all:SetScript("OnClick", function() quick:Hide() NS.Settings.Toggle("basics") end)
    quick:SetHeight(-y + 50)
  end
  for _, r in ipairs(quick.rows) do
    if r.sw then r.sw:Sync(true) end
    if r.ctl and r.ctl.Sync then r.ctl:Sync() end
  end
  quick:ClearAllPoints()
  if anchor then quick:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4) else quick:SetPoint("CENTER") end
  quick:Show()
end

---------------------------------------------------------------------------------------------
-- All steps: the plan from here, in one list.
---------------------------------------------------------------------------------------------
local stepsWin
local STEP_ROWS, STEP_H = 14, 28
function M.ShowSteps()
  local S = St()
  if not stepsWin then
    stepsWin = S.Window("SwiftLevelerSteps", 460, 66 + STEP_ROWS * STEP_H + 30, "SWIFT LEVELER", "All steps")
    stepsWin.rows, stepsWin.offset = {}, 0
    for i = 1, STEP_ROWS do
      local r = CreateFrame("Button", nil, stepsWin)
      r:SetHeight(STEP_H - 3)
      r:SetPoint("TOPLEFT", 14, -62 - (i - 1) * STEP_H)
      r:SetPoint("RIGHT", -14, 0)
      r.bg = S.Rounded(r, 7, S.CARD)
      r.icon = S.Icon(r, "dots", 13)
      r.icon:SetPoint("LEFT", 10, 0)
      r.right = S.Font(r, 11, S.DIM, "RIGHT")
      r.right:SetPoint("RIGHT", -10, 0)
      r.text = S.Font(r, 12, { 1, 1, 1, 0.92 })
      r.text:SetPoint("LEFT", 30, 0)
      r.text:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
      r.text:SetWordWrap(false)
      r:SetScript("OnEnter", function(self) self.bg:SetColor(unpack(S.CARD_HOVER)) end)
      r:SetScript("OnLeave", function(self) self.bg:SetColor(unpack(S.CARD)) end)
      r:SetScript("OnClick", function(self) if self.step and self.step.id then NS.Core.Focus(self.step.id) end end)
      stepsWin.rows[i] = r
    end
    stepsWin:EnableMouseWheel(true)
    stepsWin:SetScript("OnMouseWheel", function(self, d) self.offset = math.max(0, self.offset - d * 3) M.ShowSteps(true) end)
    stepsWin.foot = S.Font(stepsWin, 11, S.FAINT)
    stepsWin.foot:SetPoint("BOTTOMLEFT", 16, 14)
  end
  local steps = NS.Core.steps or {}
  local maxOff = math.max(0, #steps - STEP_ROWS)
  stepsWin.offset = math.min(stepsWin.offset, maxOff)
  for i, r in ipairs(stepsWin.rows) do
    local s = steps[i + stepsWin.offset]
    r.step = s
    if s then
      local col = NS.UI.KINDCOL[s.kind] or S.DIM
      r.icon:SetTexture(S.IconPath(M.KIND_ICON[s.kind] or "dots"))
      r.icon:SetVertexColor(col[1], col[2], col[3], 1)
      local kind = NS.UI.L(NS.UI.KINDTXT[s.kind] or s.kind)
      r.text:SetText(("%s%s|r  %s"):format(S.Hex(col), kind, s.name or ""))
      r.right:SetText((s.xp and (fmtXP(s.xp) .. "   ") or "") .. fmtDist(s.dist))
      r:Show()
    else
      r:Hide()
    end
  end
  stepsWin.foot:SetText(#steps > STEP_ROWS and ("%d-%d of %d  ·  scroll for more  ·  click a quest to do it now"):format(stepsWin.offset + 1, math.min(#steps, stepsWin.offset + STEP_ROWS), #steps) or "Click a quest to do it now.")
  stepsWin:Show()
end

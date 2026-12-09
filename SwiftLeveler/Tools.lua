-- Swift Leveler: bug reports and the step recorder.
--  * /sl report (or the ! button) opens a report you can copy: version, where you are, the
--    current step and the last errors.
--  * The recorder (on your computer only) times each step and how long each quest took to
--    finish. The planner uses those times for your next characters, and the Stats page shows them.

local ADDON, NS = ...
local T = {}
NS.Tools = T

NS.errors = NS.errors or {}
function T.AddError(text)
  table.insert(NS.errors, 1, date("%H:%M:%S") .. " " .. tostring(text))
  while #NS.errors > 8 do table.remove(NS.errors) end
end

---------------------------------------------------------------------------------------------
-- Report window
---------------------------------------------------------------------------------------------

local report
-- /sl mapdump: write every map's real place in the world (and the flight points) into the saved
-- settings, for building speed routes offline. Kept in SwiftLevelerDB.mapDump until the next dump.
function T.MapDump()
  if not (C_Map and C_Map.GetMapInfo and C_Map.GetWorldPosFromMapPos and CreateVector2D) then
    return 0, 0
  end
  local out = { build = select(2, GetBuildInfo()), maps = {}, taxi = {} }
  local maps, taxis = 0, 0
  for id = 1, 3000 do
    local ok, info = pcall(C_Map.GetMapInfo, id)
    if ok and info and info.mapType and info.mapType <= 4 then
      local ok1, c1, p1 = pcall(C_Map.GetWorldPosFromMapPos, id, CreateVector2D(0, 0))
      local ok2, c2, p2 = pcall(C_Map.GetWorldPosFromMapPos, id, CreateVector2D(1, 1))
      if ok1 and ok2 and p1 and p2 then
        local x0, y0 = p1:GetXY()
        local x1, y1 = p2:GetXY()
        out.maps[id] = { name = info.name, type = info.mapType, parent = info.parentMapID, c = c1,
          x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
        maps = maps + 1
        if info.mapType == 3 and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
          local okT, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, id)
          if okT and type(nodes) == "table" then
            for _, n in ipairs(nodes) do
              if n.nodeID and n.position and not out.taxi[n.nodeID] then
                local px, py = n.position:GetXY()
                out.taxi[n.nodeID] = { name = n.name, map = id, x = px, y = py, faction = n.faction }
                taxis = taxis + 1
              end
            end
          end
        end
      end
    end
  end
  SwiftLevelerDB.mapDump = out
  return maps, taxis
end

function T.ReportText()
  local Core, st = NS.Core, NS.Core.state
  local lines = {}
  local function add(s) lines[#lines + 1] = s end
  local version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "?"
  local build, _, _, iface = GetBuildInfo()
  add(("Swift Leveler %s, game %s (%s), %s"):format(version, tostring(build), tostring(iface), GetLocale and GetLocale() or ""))
  local _, class = UnitClass("player")
  local _, race = UnitRace("player")
  add(("Character: level %d %s %s, %s"):format(UnitLevel("player"), race or "?", class or "?", UnitFactionGroup("player") or "?"))
  local p = Core.PlayerPoint()
  if p then
    local info = C_Map.GetMapInfo(p.m)
    add(("Where: %s (%d) %.1f, %.1f"):format(info and info.name or "?", p.m, p.mx * 100, p.my * 100))
  else
    add("Where: position hidden")
  end
  local cur = Core.current
  if cur then
    add(("Step: %s %s (quest %s), %s yd away"):format(cur.kind or "?", cur.name or "?", tostring(cur.id), cur.dist and math.floor(cur.dist) or "?"))
  else
    add("Step: none")
  end
  -- What the guide and the arrow were doing, so a wrong turn can be traced.
  pcall(function()
    local function at(pt)
      if not pt then return "?" end
      local info = pt.m and C_Map.GetMapInfo(pt.m)
      return ("%s (%s) %.1f, %.1f [c%s %.0f,%.0f]"):format(info and info.name or "?", tostring(pt.m), (pt.mx or 0) * 100, (pt.my or 0) * 100,
        tostring(pt.c), pt.x or 0, pt.y or 0)
    end
    if cur and cur.target then
      add(("Target: %s at %s%s"):format(cur.target.label or "?", at(cur.target.pt), cur.target.areaR and (" area " .. math.floor(cur.target.areaR)) or ""))
    end
    if cur and cur.after then add(("Then: %s %s"):format(cur.after.kind or "?", cur.after.name or "?")) end
    local P = NS.Paths
    if P and cur and cur.target and cur.target.pt then
      local aim = P.Steer and P.Steer(cur.target.pt)
      if aim and aim ~= cur.target.pt then add(("Arrow aims at: %s"):format(at(aim))) end
      if NS.GroundLine and NS.GroundLine.CalReport then
        local ok, line = pcall(NS.GroundLine.CalReport)
        if ok and line then add(line) end
      end
      local under = P.Underground and P.Underground(cur.target.pt)
      add(("Floor: you %s, goal %s, underground %s, off route %s, route ahead %s"):format(
        tostring(P.PlayerZ and P.PlayerZ() and math.floor(P.PlayerZ())), tostring(P.GoalZ and P.GoalZ(cur.target.pt) and math.floor(P.GoalZ(cur.target.pt))),
        tostring(under and math.floor(under) or under), tostring(P.FollowOff and math.floor(P.FollowOff())), tostring(P.RouteAhead and #(P.RouteAhead(cur.target.pt) or {}))))
    end
    local home = SwiftLevelerCharDB.home
    if home then add(("Hearth: %s, ready %s, at home %s"):format(home.name or "?", tostring(NS.Travel and NS.Travel.HearthReady and NS.Travel.HearthReady()),
      tostring(NS.Travel and NS.Travel.AtHome and NS.Travel.AtHome(p)))) end
    local nxt = {}
    for i = 2, math.min(5, #(Core.steps or {})) do local s = Core.steps[i] nxt[#nxt + 1] = (s.kind or "?") .. " " .. (s.name or "?") end
    if #nxt > 0 then add("Up next: " .. table.concat(nxt, "; ")) end
  end)
  local c = SwiftLevelerCharDB
  add(("Mode: %s"):format(c.dungeon and "dungeon" or c.guideList and ("guide " .. c.guideList.name) or c.point and "going to a place" or c.focus and "your pick" or "best route"))
  add(("Quest log: %d/%d, data: %s"):format(st.logCount or 0, st.logMax or 0, NS.Planner.DebugInfo()))
  add(("Walking routes: %s"):format(NS.Paths and NS.Paths.NavSource and (NS.Paths.NavSource() or "off") or "?"))
  add(("Ground line: %s (guide %s, SPF %s, screen %dx%d, UI scale %.2f)"):format(
    (NS.GroundLine and NS.GroundLine.reason) and ("off: " .. NS.GroundLine.reason) or "on",
    tostring(SwiftLevelerDB.guide), tostring(NS.Paths and NS.Paths.SPFActive and NS.Paths.SPFActive()),
    math.floor((GetPhysicalScreenSize and select(1, GetPhysicalScreenSize())) or 0),
    math.floor((GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())) or 0),
    UIParent:GetEffectiveScale() or 0))
  add("Time per frame:")
  for _, l in ipairs(NS.Health and NS.Health.PerfLines() or {}) do add(l) end
  add("Last errors:")
  if #NS.errors == 0 then add("  none") end
  for _, e in ipairs(NS.errors) do add("  " .. e:gsub("\n", " | ")) end
  add("What happened (please write it here): ")
  return table.concat(lines, "\n")
end

T.ISSUES = "https://github.com/MasterVenom2010/SwiftLeveler/issues/new/choose"

function T.ShowReport()
  if not report then
    report = CreateFrame("Frame", "SwiftLevelerReport", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    report:SetSize(520, 330)
    report:SetPoint("CENTER")
    report:SetFrameStrata("DIALOG")
    report:EnableMouse(true)
    report:SetMovable(true)
    report:SetClampedToScreen(true)
    report:RegisterForDrag("LeftButton")
    report:SetScript("OnDragStart", report.StartMoving)
    report:SetScript("OnDragStop", report.StopMovingOrSizing)
    NS.UI.setBackdrop(report, { 0.035, 0.045, 0.065, 0.97 }, { 0.2, 0.6, 0.9, 1 })
    tinsert(UISpecialFrames, "SwiftLevelerReport")
    local title = report:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("|cff33ccffSwift Leveler|r bug report")
    local hint = report:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 12, -32)
    hint:SetText("Press Ctrl+C to copy it, then open a new issue at the address below and paste it there.")
    local url = CreateFrame("EditBox", nil, report, "InputBoxTemplate")
    url:SetPoint("TOPLEFT", 18, -48)
    url:SetSize(480, 20)
    url:SetAutoFocus(false)
    url:SetText(T.ISSUES)
    url:SetScript("OnTextChanged", function(self) if self:GetText() ~= T.ISSUES then self:SetText(T.ISSUES) self:HighlightText() end end)
    url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    url:SetScript("OnEscapePressed", function() report:Hide() end)
    local close = CreateFrame("Button", nil, report, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    local scroll = CreateFrame("ScrollFrame", nil, report, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -76)
    scroll:SetPoint("BOTTOMRIGHT", -30, 12)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetFontObject("ChatFontNormal")
    box:SetWidth(470)
    box:SetAutoFocus(true)
    box:SetScript("OnEscapePressed", function() report:Hide() end)
    scroll:SetScrollChild(box)
    report.box = box
  end
  report.box:SetText(T.ReportText())
  report:Show()
  report.box:SetFocus()
  report.box:HighlightText()
end

---------------------------------------------------------------------------------------------
-- Recorder
---------------------------------------------------------------------------------------------

local last = nil      -- { kind, id, name, start, xp, level, map }
local accepted = {}   -- quest id -> GetTime() when accepted this session

local function totalXP()
  return UnitXP("player"), UnitLevel("player")
end

function T.StepChanged(newStep)
  if SwiftLevelerDB.recorder == false then last = nil return end
  local now = GetTime()
  if last then
    local secs = now - last.start
    if secs > 3 and secs < 7200 then
      local xp, level = totalXP()
      local gained = (level == last.level) and math.max(0, xp - last.xp) or nil
      SwiftLevelerDB.recLog = SwiftLevelerDB.recLog or {}
      local log = SwiftLevelerDB.recLog
      log[#log + 1] = { last.kind, last.id or 0, math.floor(secs), gained or -1, last.map or 0, last.level, time() }
      while #log > 1500 do table.remove(log, 1) end
    end
  end
  if newStep then
    local xp, level = totalXP()
    local p = NS.Core.state.pos
    last = { kind = newStep.kind, id = newStep.id, name = newStep.name, start = now, xp = xp, level = level, map = p and p.m }
  else
    last = nil
  end
end

function T.QuestAccepted(id) if id then accepted[id] = GetTime() end end

-- When a quest in the log turns complete, remember how long it took from accepting it.
function T.CheckCompleted(log)
  if SwiftLevelerDB.recorder == false then return end
  for id, entry in pairs(log) do
    if entry.complete and accepted[id] then
      local secs = GetTime() - accepted[id]
      accepted[id] = nil
      if secs > 10 and secs < 5400 then
        SwiftLevelerDB.questTimes = SwiftLevelerDB.questTimes or {}
        local old = SwiftLevelerDB.questTimes[id]
        SwiftLevelerDB.questTimes[id] = old and math.floor((old + secs) / 2) or math.floor(secs)
      end
    end
  end
end

-- Measured time to finish a quest (from this account), or nil.
function T.QuestTime(id)
  local t = SwiftLevelerDB and SwiftLevelerDB.questTimes and SwiftLevelerDB.questTimes[id]
  if not t and SwiftLevelerDB and SwiftLevelerDB.sharedTimes then t = SwiftLevelerDB.sharedTimes[id] end
  return t
end

-- Summary for the Stats page.
function T.Stats()
  local log = SwiftLevelerDB.recLog or {}
  local byKind, byMap, total, xpTotal, xpTime = {}, {}, 0, 0, 0
  for _, r in ipairs(log) do
    local kind, secs, xp, map = r[1], r[3], r[4], r[5]
    total = total + secs
    local k = byKind[kind] or { n = 0, secs = 0 }
    k.n, k.secs = k.n + 1, k.secs + secs
    byKind[kind] = k
    if xp and xp >= 0 then
      xpTotal, xpTime = xpTotal + xp, xpTime + secs
      local m = byMap[map] or { xp = 0, secs = 0 }
      m.xp, m.secs = m.xp + xp, m.secs + secs
      byMap[map] = m
    end
  end
  local slow = {}
  for id, secs in pairs(SwiftLevelerDB.questTimes or {}) do slow[#slow + 1] = { id = id, secs = secs } end
  table.sort(slow, function(a, b) return a.secs > b.secs end)
  return { steps = #log, total = total, xpPerHour = xpTime > 0 and xpTotal / xpTime * 3600 or nil, byKind = byKind, byMap = byMap, slow = slow }
end

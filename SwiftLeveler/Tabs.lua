-- Swift Leveler: guide tabs. Up to six guides stay open as tabs above the guide window
-- (your Polestar route is always the first), so you can switch between them with one click.
-- Right-click a tab to close it.

local ADDON, NS = ...
local TB = {}
NS.Tabs = TB

local MAX = 6
local strip, buttons = nil, {}

-- Old leveling routes saved as tabs, recent or favourite guides: the Polestar route is the first
-- tab itself, and the speed routes are gone, so those entries are dropped.
local function oldRoute(t)
  if type(t) ~= "table" or t.kind ~= "route" or type(t.key) ~= "string" then return false end
  if t.key:find("^speed:") or t.key:find("^polestar:") then return true end
  local r = SwiftLevelerDB.routes and SwiftLevelerDB.routes[t.key]
  return r == nil or r.polestar == true
end
local function clean(list)
  for i = #list, 1, -1 do if oldRoute(list[i]) then table.remove(list, i) end end
  return list
end

local function tabs()
  SwiftLevelerCharDB.tabs = clean(SwiftLevelerCharDB.tabs or {})
  return SwiftLevelerCharDB.tabs
end

-- What's being followed right now, as a tab.
local function currentTab()
  local c = SwiftLevelerCharDB
  if c.route then
    local r = SwiftLevelerDB.routes and SwiftLevelerDB.routes[c.route.key]
    -- the Polestar route is the first tab itself, not a tab of its own
    if r and r.polestar then return nil end
    return r and { kind = "route", key = c.route.key, name = r.name:gsub("^Swift route: ", "") }
  elseif c.dungeon then
    local d = NS.Planner.GetDungeon(c.dungeon)
    return d and { kind = "dungeon", id = c.dungeon, name = d.name }
  elseif c.guideList then
    return { kind = "list", name = c.guideList.name, ids = c.guideList.ids }
  elseif c.point and c.point.guide then
    local pts = { { pt = c.point.pt, label = c.point.label } }
    for _, q in ipairs(c.point.queue or {}) do pts[#pts + 1] = q end
    return { kind = "points", name = c.point.guide, points = pts }
  end
end

-- Guides you used lately, newest first (the Guides menu's Home lists them).
local function remember(t)
  if oldRoute(t) then return end
  local r = SwiftLevelerCharDB.recentGuides or {}
  SwiftLevelerCharDB.recentGuides = r
  for i = #r, 1, -1 do if r[i].name == t.name then table.remove(r, i) end end
  table.insert(r, 1, t)
  while #r > 8 do table.remove(r) end
end
function TB.Recent() return clean(SwiftLevelerCharDB.recentGuides or {}) end

-- Favourite guides (account-wide).
function TB.IsFavourite(t)
  for _, f in ipairs(SwiftLevelerDB.favGuides or {}) do if f.name == t.name then return true end end
  return false
end
function TB.ToggleFavourite(t)
  SwiftLevelerDB.favGuides = SwiftLevelerDB.favGuides or {}
  local f = SwiftLevelerDB.favGuides
  for i, x in ipairs(f) do if x.name == t.name then table.remove(f, i) return false end end
  f[#f + 1] = t
  return true
end
function TB.Favourites() return clean(SwiftLevelerDB.favGuides or {}) end

function TB.Remember()
  local t = currentTab()
  if not t then return end
  remember(t)
  local list = tabs()
  for i, x in ipairs(list) do
    if x.name == t.name then list[i] = t return end
  end
  table.insert(list, t)
  while #list > MAX - 1 do table.remove(list, 1) end
end

local function activate(t)
  if not t then NS.Core.ClearFocus() return end
  if t.kind == "dungeon" then NS.Core.SetDungeon(t.id)
  elseif t.kind == "list" then NS.Core.SetGuide(t.name, t.ids)
  elseif t.kind == "points" then NS.Core.GoToPoints(t.name, t.points)
  elseif t.kind == "route" then NS.Core.SetRoute(t.key) end
end

local function short(name)
  if #name > 14 then return name:sub(1, 13) .. "." end
  return name
end

local function create()
  strip = CreateFrame("Frame", nil, SwiftLevelerFrame)
  strip:SetPoint("BOTTOMLEFT", SwiftLevelerFrame, "TOPLEFT", 0, 1)
  strip:SetPoint("BOTTOMRIGHT", SwiftLevelerFrame, "TOPRIGHT", 0, 1)
  strip:SetHeight(18)
  for i = 1, MAX do
    local b = NS.UI.FlatButton(strip, "", 60)
    b:SetHeight(17)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
      if button == "RightButton" and self.tab then
        local list = tabs()
        for j, x in ipairs(list) do if x == self.tab then table.remove(list, j) break end end
        if self.active then NS.Core.ClearFocus() end
        TB.Refresh()
      else
        activate(self.tab)
      end
    end)
    buttons[i] = b
  end
end

function TB.Refresh()
  if not SwiftLevelerFrame then return end
  local list = tabs()
  if #list == 0 or SwiftLevelerDB.guideTabs == false or SwiftLevelerCharDB.hidden then
    if strip then strip:Hide() end
    return
  end
  if not strip then create() end
  local cur = currentTab()
  local all = { false }
  for _, t in ipairs(list) do all[#all + 1] = t end
  local width = (SwiftLevelerFrame:GetWidth() - 2) / #all
  for i = 1, MAX do
    local b, t = buttons[i], all[i]
    if t ~= nil then
      b.tab = t or nil
      local name = t and t.name or (NS.PolestarGuides and NS.PolestarGuides.CurrentLabel()) or "Best route"
      b.active = (t and cur and cur.name == t.name) or (not t and not cur)
      b.text:SetText(short(name))
      b.text:SetTextColor(b.active and 0.35 or 0.7, b.active and 0.9 or 0.75, b.active and 1 or 0.8)
      if b.SetBackdropColor then b:SetBackdropColor(b.active and 0.12 or 0.06, b.active and 0.18 or 0.08, b.active and 0.27 or 0.11, 0.95) end
      b.tip = { name, t and "Click: switch to this guide. Right-click: close the tab." or "Click: back to your Polestar route. Right-click: pick a guide." }
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", (i - 1) * (width + 0.5), 0)
      b:SetWidth(width - 1)
      b:Show()
    else
      b:Hide()
    end
  end
  strip:Show()
end

-- For the card window: the tabs, the one in use, switching, closing and reopening.
function TB.List() return tabs() end
function TB.Current() return currentTab() end
TB.Activate = activate
function TB.Close(t)
  local list = tabs()
  for j, x in ipairs(list) do
    if x == t or x.name == t.name then
      table.remove(list, j)
      SwiftLevelerCharDB.closedTabs = SwiftLevelerCharDB.closedTabs or {}
      table.insert(SwiftLevelerCharDB.closedTabs, x)
      while #SwiftLevelerCharDB.closedTabs > 6 do table.remove(SwiftLevelerCharDB.closedTabs, 1) end
      break
    end
  end
  local cur = currentTab()
  if cur and cur.name == t.name then NS.Core.ClearFocus() end
  TB.Refresh()
  if NS.Cards then NS.Cards.Refresh() end
end
function TB.LastClosed()
  local c = SwiftLevelerCharDB.closedTabs
  return c and c[#c]
end
function TB.ReopenLast()
  local c = SwiftLevelerCharDB.closedTabs
  local t = c and table.remove(c)
  if not t then return end
  local list = tabs()
  table.insert(list, t)
  while #list > MAX - 1 do table.remove(list, 1) end
  activate(t)
  TB.Refresh()
end
-- Another open tab whose next place is close by: { tab, dist } or nil. Only tabs that are a
-- list of places can say where they lead without planning them.
function TB.NearbyOther(maxDist)
  local pos = NS.Core.state and NS.Core.state.pos
  if not pos or not NS.Planner.nearest then return end
  local cur = currentTab()
  local best, bestD
  for _, t in ipairs(tabs()) do
    if t.kind == "points" and t.points and not (cur and cur.name == t.name) then
      local ok, p, d = pcall(NS.Planner.nearest, t.points, pos)
      if ok and p and d and d <= (maxDist or 60) and (not bestD or d < bestD) then best, bestD = t, d end
    end
  end
  if best then return best, bestD end
end

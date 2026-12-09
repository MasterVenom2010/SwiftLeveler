-- Swift Leveler: the leveling route from Polestar's guides (PolestarGuideData.lua, GPL-3.0-only,
-- Copyright (C) 2026 The Polestar authors). This file builds your character's route from them:
-- your race's starting guide, then each guide's next one up to 60, with only the steps for your
-- race, class and faction. Names in the notes ({npc:123}, {quest:456}, ...) are filled in from
-- Swift Leveler's own quest data and the game, not from Polestar's packs.

local ADDON, NS = ...
local PG = {}
NS.PolestarGuides = PG

local function P() return NS.Planner end

-- {kind:id} in a note to its name.
local function nameOf(kind, id)
  local Pl = P()
  if kind == "quest" then return Pl and Pl.QuestName and Pl.QuestName(id) end
  if kind == "npc" or kind == "object" or kind == "item" then
    if kind == "item" and C_Item and C_Item.GetItemNameByID then
      local ok, n = pcall(C_Item.GetItemNameByID, id)
      if ok and n then return n end
    end
    if Pl and Pl.Entities and Pl.get then
      local _, NDB, ODB, IDB = Pl.Entities()
      local db = (kind == "npc" and NDB) or (kind == "object" and ODB) or IDB
      return Pl.get(db, id, "name")
    end
  end
  if kind == "zone" then
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    return info and info.name
  end
  if kind == "area" and C_Map and C_Map.GetAreaInfo then
    local ok, n = pcall(C_Map.GetAreaInfo, id)
    if ok then return n end
  end
  if kind == "spell" then
    if C_Spell and C_Spell.GetSpellName then
      local ok, n = pcall(C_Spell.GetSpellName, id)
      if ok and n then return n end
    end
    if GetSpellInfo then local ok, n = pcall(GetSpellInfo, id) if ok then return n end end
  end
  return nil
end
local FALLBACK = { npc = "the NPC", quest = "the quest", item = "the item", object = "the object",
  zone = "the zone", area = "there", spell = "the spell" }

function PG.Text(s)
  if type(s) ~= "string" then return nil end
  return (s:gsub("{(%a+):(%d+)}", function(kind, id)
    local n = nameOf(kind, tonumber(id))
    return n or FALLBACK[kind] or kind
  end))
end

local function has(list, v)
  if not list then return true end
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

-- The chain of guides for your race: its starting guide, then each next one.
local function chainFor(data, raceFile, faction)
  local start
  for id, g in pairs(data) do
    if g.f == faction and g.r and has(g.r, raceFile) and (g.min or 99) <= 1 then start = id break end
  end
  if not start then return nil end
  local chain, seen, id = {}, {}, start
  local lower = faction:lower()
  while id and data[id] and not seen[id] and #chain < 80 do
    seen[id] = true
    chain[#chain + 1] = id
    local g = data[id]
    local nx = g.nx
    if g.nc then
      for _, c in ipairs(g.nc) do if c:find("/" .. lower .. "/", 1, true) then nx = c break end end
    end
    id = nx
  end
  return chain
end

-- Your character's route, built and saved among your guides. Returns route, key (nil when the
-- data or your race's start isn't there).
function PG.Build()
  local data = NS.PolestarGuideData
  if not data or not SwiftLevelerDB then return nil end
  local raceName, raceFile, raceID = UnitRace("player")
  local _, classFile = UnitClass("player")
  local faction = UnitFactionGroup("player")
  if not raceFile or not classFile or not faction then return nil end
  local key = "polestar:" .. raceFile .. ":" .. classFile
  SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
  local have = SwiftLevelerDB.routes[key]
  if have and have.built == PG.VERSION then return have, key end
  local chain = chainFor(data, raceFile, faction)
  if not chain then return nil end
  local fac1 = faction:sub(1, 1)
  local steps, sections = {}, {}
  for _, gid in ipairs(chain) do
    local g = data[gid]
    local zone = PG.Text(g.t) or (g.z and nameOf("zone", g.z)) or gid
    sections[#sections + 1] = { i = #steps + 1, zone = zone, from = g.min, to = g.max, guide = gid }
    for _, s in ipairs(g.s) do
      local races, classes, fac = s[7] or nil, s[8] or nil, s[9] or nil
      if has(races, raceFile) and has(classes, classFile) and (not fac or fac == fac1) then
        steps[#steps + 1] = { s[1], s[2], s[3], s[4] or nil, s[5] or nil, s[6] or nil }
      end
    end
  end
  local route = { name = ("Polestar route 1-60 (%s)"):format(raceName or raceFile), race = raceID, speed = true,
    shipped = true, polestar = true, from = 1, to = 60, steps = steps, sections = sections,
    label = "Polestar", built = PG.VERSION }
  SwiftLevelerDB.routes[key] = route
  return route, key
end
PG.VERSION = 2

-- Credit shown in the About page and the guide window's tooltip.
PG.CREDIT = "Leveling route from Polestar's guides, (C) 2026 The Polestar authors, GPL-3.0-only (github.com/fitzforge/polestar)"

---------------------------------------------------------------------------------------------
-- Labels the way Polestar has them: guides in folders by faction and level band ("Horde 1-30",
-- "Horde 30-40", ...), each guide by its title and levels ("Tirisfal Glades (1-13)").
---------------------------------------------------------------------------------------------

local function bandOf(gid, g)
  local lo, hi = gid:match("/(%d+)%-(%d+)/")
  if lo then return tonumber(lo), tonumber(hi) end
  local lv = g.min or 1
  if lv < 30 then return 1, 30 end
  lo = math.floor(lv / 10) * 10
  return lo, lo + 10
end

function PG.GuideLabel(sec)
  if not sec then return "Polestar" end
  local lv = (sec.from == sec.to) and tostring(sec.from) or ((sec.from or "?") .. "-" .. (sec.to or "?"))
  return ("%s (%s)"):format(sec.zone or "?", lv)
end

-- The guide (section) step i is in.
function PG.SectionAt(route, i)
  local cur
  for _, sec in ipairs(route and route.sections or {}) do
    if sec.i <= (i or 1) then cur = sec else break end
  end
  return cur
end

-- Your route and whether you're on it.
function PG.Current()
  local route, key = PG.Build()
  if not route then return nil end
  local c = SwiftLevelerCharDB or {}
  local on = c.route and c.route.key == key
  return route, key, on, on and c.route.i or nil
end

-- What the first tab and the "back" buttons say: the guide you're in (or the one for your level).
function PG.CurrentLabel()
  local route, _, on, i = PG.Current()
  if not route then return nil end
  if not on then
    local lvl = UnitLevel and UnitLevel("player") or 1
    for _, sec in ipairs(route.sections) do
      if (sec.from or 0) <= lvl and (sec.to or 0) >= lvl then return PG.GuideLabel(sec) end
    end
    return PG.GuideLabel(route.sections[1])
  end
  return PG.GuideLabel(PG.SectionAt(route, i))
end

-- The folders for the Guides page: { { label = "Horde 1-30", guides = { sec, ... } }, ... }
function PG.Folders()
  local route = PG.Build()
  if not route then return {} end
  local data = NS.PolestarGuideData or {}
  local faction = UnitFactionGroup("player") or ""
  local folders, byKey = {}, {}
  for _, sec in ipairs(route.sections) do
    local g = data[sec.guide] or {}
    local lo, hi = bandOf(sec.guide or "", g)
    local key = lo .. "-" .. hi
    local f = byKey[key]
    if not f then
      f = { label = ("%s %d-%d"):format(faction, lo, hi), lo = lo, guides = {} }
      byKey[key] = f
      folders[#folders + 1] = f
    end
    f.guides[#f.guides + 1] = sec
  end
  table.sort(folders, function(a, b) return a.lo < b.lo end)
  return folders
end

-- Follow the route: from guide `sec` (its first step), or by default where you were on it, or the
-- guide for your level.
function PG.Follow(sec, quiet)
  local route, key = PG.Build()
  if not route then return false end
  local c = SwiftLevelerCharDB
  local i
  if sec then i = sec.i
  elseif c.polestarAt and c.polestarAt.key == key then i = c.polestarAt.i
  elseif NS.SpeedRoutes and NS.SpeedRoutes.StartFor then i = NS.SpeedRoutes.StartFor(route) end
  c.route, c.guideList, c.dungeon, c.focus, c.point = { key = key, i = i or 1 }, nil, nil, nil, nil
  c.speedOff = nil
  if not quiet and NS.Core and NS.Core.msg then
    NS.Core.msg(("Following |cffffd100%s|r."):format(PG.GuideLabel(PG.SectionAt(route, c.route.i))))
  end
  if NS.Core then NS.Core.current = nil NS.Core.Replan(true) end
  return true
end

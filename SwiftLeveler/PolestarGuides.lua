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
    local zone = (g.z and nameOf("zone", g.z)) or PG.Text(g.t) or gid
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
    label = "Polestar route", built = PG.VERSION }
  SwiftLevelerDB.routes[key] = route
  return route, key
end
PG.VERSION = 1

-- Credit shown in the About page and the guide window's tooltip.
PG.CREDIT = "Leveling route from Polestar's guides, (C) 2026 The Polestar authors, GPL-3.0-only (github.com/fitzforge/polestar)"

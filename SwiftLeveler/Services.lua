-- Swift Leveler: "Go to" quick access (the pin button on the guide window): the nearest vendor,
-- repairer, innkeeper, flight master, trainers, bank, mailbox, auction house, stable master,
-- battlemaster and transmogrifier of your faction. Read once from QuestieDB after login.

local ADDON, NS = ...
local S = {}
NS.Services = S

local floor = math.floor
local function has(m, f) return m and f and f > 0 and floor(m / f) % 2 == 1 end

-- Vendor kinds, by the merchant's title.
local VENDOR_KINDS = {
  { "Food & drink", { "Food", "Drink", "Bartender", "Baker", "Butcher", "Fruit", "Cheese", "Innkeeper", "Wine", "Meat" } },
  { "General goods", { "General", "Trade Supplies", "Trade Goods", "Supplies$" } },
  { "Ammo & bows", { "Bowyer", "Gunsmith", "Ammo", "Arrow", "Thrown" } },
  { "Weapons", { "Weapon", "Blade", "Staff", "Axe", "Mace", "Sword", "Dagger" } },
  { "Armor", { "Armor", "Clothier", "Armorer", "Shield", "Leather", "Mail" } },
  { "Profession supplies", { "Tailoring", "Leatherworking", "Alchemy", "Blacksmithing", "Engineering", "Enchanting",
      "Fishing", "Cooking", "Herbalism", "Mining", "First Aid", "Skinning" } },
  { "Poisons", { "Poison" } },
}

local CLASS_NAMES = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
local PROFESSIONS = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid", "Fishing",
  "Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring" }

-- Weapon masters and the weapons each one teaches (the classic trainers).
local WEAPON_TEACHERS = {
  ["Woo Ping"] = { "Crossbows", "Daggers", "One-Handed Swords", "Polearms", "Staves", "Two-Handed Swords" },
  ["Bixi Wobblebonk"] = { "Crossbows", "Daggers", "Thrown" },
  ["Buliwyf Stonehand"] = { "Fist Weapons", "Guns", "One-Handed Axes", "One-Handed Maces", "Two-Handed Axes", "Two-Handed Maces" },
  ["Ilyenia Moonfire"] = { "Bows", "Daggers", "Fist Weapons", "Staves", "Thrown" },
  ["Hanashi"] = { "Bows", "One-Handed Axes", "Staves", "Thrown", "Two-Handed Axes" },
  ["Sayoc"] = { "Bows", "Daggers", "Fist Weapons", "One-Handed Axes", "Thrown", "Two-Handed Axes" },
  ["Ansekhwa"] = { "Guns", "One-Handed Maces", "Staves", "Two-Handed Maces" },
  ["Archibald"] = { "Crossbows", "Daggers", "One-Handed Swords", "Polearms", "Two-Handed Swords" },
}
-- The weapons each class can learn (wands come with the class, not from a weapon master).
local CLASS_WEAPONS = {
  WARRIOR = { "Bows", "Crossbows", "Daggers", "Fist Weapons", "Guns", "One-Handed Axes", "One-Handed Maces",
    "One-Handed Swords", "Polearms", "Staves", "Thrown", "Two-Handed Axes", "Two-Handed Maces", "Two-Handed Swords" },
  PALADIN = { "One-Handed Axes", "One-Handed Maces", "One-Handed Swords", "Polearms", "Two-Handed Axes",
    "Two-Handed Maces", "Two-Handed Swords" },
  HUNTER = { "Bows", "Crossbows", "Daggers", "Fist Weapons", "Guns", "One-Handed Axes", "One-Handed Swords",
    "Polearms", "Staves", "Thrown", "Two-Handed Axes", "Two-Handed Swords" },
  ROGUE = { "Bows", "Crossbows", "Daggers", "Fist Weapons", "Guns", "One-Handed Maces", "One-Handed Swords", "Thrown" },
  PRIEST = { "Daggers", "One-Handed Maces", "Staves" },
  SHAMAN = { "Daggers", "Fist Weapons", "One-Handed Axes", "One-Handed Maces", "Staves", "Two-Handed Axes", "Two-Handed Maces" },
  MAGE = { "Daggers", "One-Handed Swords", "Staves" },
  WARLOCK = { "Daggers", "One-Handed Swords", "Staves" },
  DRUID = { "Daggers", "Fist Weapons", "One-Handed Maces", "Staves", "Two-Handed Maces" },
}
S.WEAPON_TEACHERS, S.CLASS_WEAPONS = WEAPON_TEACHERS, CLASS_WEAPONS

-- Weapon skills you already have (from your skills list).
local function knownWeapons()
  local out = {}
  if not (GetNumSkillLines and GetSkillLineInfo) then return out end
  for i = 1, GetNumSkillLines() do
    local name, header = GetSkillLineInfo(i)
    if name and not header then out[name] = true end
  end
  return out
end

S.data = nil

local function kindOf(sub)
  for _, k in ipairs(VENDOR_KINDS) do
    for _, w in ipairs(k[2]) do
      if sub:find(w) then return k[1] end
    end
  end
  return "Other merchants"
end

function S.Scan(onDone)
  local LQ = _G.LibQuestieDB
  if not (LQ and LQ.Npc and LQ.Npc.GetAllIds) or S.scanning then return end
  S.scanning = true
  local get = NS.Planner.get
  local F = (LQ.Enum and LQ.Enum.npcFlags) or {}
  local VENDOR, REPAIR, TRAINER, FLIGHT, INN = F.VENDOR or 4, F.REPAIR or 16384, F.TRAINER or 16, F.FLIGHT_MASTER or 8, F.INNKEEPER or 128
  local BANK, AH, STABLE, BATTLE = F.BANKER or 256, F.AUCTIONEER or 4096, F.STABLEMASTER or 8192, F.BATTLEMASTER or 2048
  local faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
  local _, classToken = UnitClass("player")
  local classTrainer = (CLASS_NAMES[classToken] or "?") .. " Trainer"
  local d = { vendors = {}, repair = {}, inn = {}, flight = {}, class = {}, prof = {}, riding = {}, weapon = {},
    reagents = {}, bank = {}, auction = {}, mailbox = {}, stable = {}, battle = {}, transmog = {} }
  local function add(list, id) list[#list + 1] = id end
  local npcs = LQ.Npc.GetAllIds()
  local objs = LQ.Object and LQ.Object.GetAllIds and LQ.Object.GetAllIds() or {}
  local co = coroutine.create(function()
    for i, id in ipairs(npcs) do
      local f = get(LQ.Npc, id, "npcFlags")
      local sub = get(LQ.Npc, id, "subName")
      if (f and f > 0) or sub then
        local friendly = get(LQ.Npc, id, "friendlyToFaction")
        if friendly and friendly:find(faction, 1, true) then
          sub = type(sub) == "string" and sub or ""
          if has(f, VENDOR) then
            if sub:find("Reagent") then add(d.reagents, id) end
            local k = kindOf(sub)
            d.vendors[k] = d.vendors[k] or {}
            add(d.vendors[k], id)
          end
          if has(f, REPAIR) then add(d.repair, id) end
          if has(f, FLIGHT) then add(d.flight, id) end
          if has(f, INN) then add(d.inn, id) end
          if has(f, BANK) then add(d.bank, id) end
          if has(f, AH) then add(d.auction, id) end
          if has(f, STABLE) or sub == "Stable Master" then add(d.stable, id) end
          if has(f, BATTLE) or sub:find("Battlemaster") then add(d.battle, id) end
          if sub:find("Transmogrif") then add(d.transmog, id) end
          if sub == "Weapon Master" then add(d.weapon, id) end
          if has(f, TRAINER) then
            if sub == classTrainer then add(d.class, id)
            elseif sub:find("Riding") then add(d.riding, id)
            else
              for _, p in ipairs(PROFESSIONS) do
                if sub:find(p .. " Trainer", 1, true) then d.prof[p] = d.prof[p] or {} add(d.prof[p], id) break end
              end
            end
          end
        end
      end
      if i % 400 == 0 then coroutine.yield() end
    end
    for i, id in ipairs(objs) do
      if get(LQ.Object, id, "name") == "Mailbox" then add(d.mailbox, id) end
      if i % 400 == 0 then coroutine.yield() end
    end
  end)
  local driver = CreateFrame("Frame")
  driver:SetScript("OnUpdate", function(self)
    local ok, err = coroutine.resume(co)
    if not ok or coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil)
      S.scanning = nil
      if ok then S.data = d if onDone then onDone() end end
    end
  end)
end

-- The nearest of `ids` to you: point, yards, label. Only on your continent.
local function nearest(ids, kind)
  local P, pos = NS.Planner, NS.Core.state and NS.Core.state.pos
  if not (ids and pos) then return nil end
  local best, bestD
  for _, id in ipairs(ids) do
    local pts = (kind == "object" and P.objectPoints or P.npcPoints)(id) or {}
    if #pts > 0 then
      local p, dd = P.nearest(pts, pos)
      if p and dd and (not bestD or dd < bestD) then best, bestD = p, dd end
    end
  end
  return best, bestD
end
S.Nearest = nearest

local function fmt(d)
  if not d then return "" end
  if d >= 1000 then return ("%.1fk yd"):format(d / 1000) end
  return ("%d yd"):format(d)
end

local function go(label, p)
  NS.Core.GoToPoints(label, { { pt = p.pt, label = p.label or label } })
end

local function row(label, icon, ids, kind)
  local p, d = nearest(ids, kind)
  if p then
    return { text = label, icon = icon, right = fmt(d), tip = p.label, onClick = function() go(label, p) end }
  end
  local pos = NS.Core.state and NS.Core.state.pos
  return { text = label, icon = icon, right = pos and "none near" or "can't tell here", disabled = true,
    tip = not pos and "Swift Leveler can't read where you are here (inside a dungeon, for example)." or nil }
end

-- Professions you have (from your skills list).
local function myProfessions()
  local out = {}
  if not (GetNumSkillLines and GetSkillLineInfo) then return out end
  for i = 1, GetNumSkillLines() do
    local name, header = GetSkillLineInfo(i)
    if name and not header then
      for _, p in ipairs(PROFESSIONS) do if name == p then out[#out + 1] = p end end
    end
  end
  return out
end

function S.MenuItems()
  local d = S.data
  if not d then
    S.Scan()
    return { { text = "Looking for services... open it again in a moment", disabled = true } }
  end
  local items = {}
  items[#items + 1] = { text = "Look up...", icon = "search", onClick = function()
    if NS.Hub and NS.Hub.Show then NS.Hub.Show("lookup") end
  end }
  items[#items + 1] = { divider = true }
  items[#items + 1] = { text = "Vendor", icon = "bag", submenu = function()
    local sub = { { header = true, text = "Vendor" } }
    local kinds = {}
    for _, k in ipairs(VENDOR_KINDS) do kinds[#kinds + 1] = k[1] end
    kinds[#kinds + 1] = "Other merchants"
    for _, k in ipairs(kinds) do
      if d.vendors[k] then sub[#sub + 1] = row(k, nil, d.vendors[k]) end
    end
    return sub
  end }
  items[#items + 1] = row("Repair", "hammer", d.repair)
  items[#items + 1] = row("Innkeeper", "home", d.inn)
  items[#items + 1] = row("Flight master", "fly", d.flight)
  items[#items + 1] = row("Class trainer", "book", d.class)
  for _, p in ipairs(myProfessions()) do
    if d.prof[p] then items[#items + 1] = row(p .. " trainer", "talent", d.prof[p]) end
  end
  items[#items + 1] = row("Riding trainer", "book", d.riding)
  items[#items + 1] = { text = "Weapon master", icon = "sword", submenu = function()
    -- like Polestar: each weapon your class can learn, to the nearest master who teaches it
    local sub = { { header = true, text = "Learn a weapon" } }
    local P = NS.Planner
    local _, classToken = UnitClass("player")
    local known = knownWeapons()
    local teachers = {} -- weapon -> list of master ids
    local other = {}
    for _, id in ipairs(d.weapon) do
      local nm = P.get(_G.LibQuestieDB.Npc, id, "name")
      local list = nm and WEAPON_TEACHERS[nm]
      if list then
        for _, w in ipairs(list) do teachers[w] = teachers[w] or {} table.insert(teachers[w], id) end
      else
        other[#other + 1] = id
      end
    end
    for _, w in ipairs(CLASS_WEAPONS[classToken] or {}) do
      if known[w] then
        sub[#sub + 1] = { text = w .. " (known)", disabled = true }
      else
        local p, dd = nearest(teachers[w])
        if p then
          sub[#sub + 1] = { text = w, right = fmt(dd), tip = p.label, onClick = function() go("Learn " .. w, p) end }
        else
          sub[#sub + 1] = { text = w, right = "none near", disabled = true }
        end
      end
    end
    -- weapon masters this list doesn't know (a server's own), nearest first
    if #other > 0 then
      local list = {}
      for _, id in ipairs(other) do
        local p, dd = nearest({ id })
        if p then list[#list + 1] = { p = p, d = dd } end
      end
      table.sort(list, function(a, b) return a.d < b.d end)
      if #list > 0 then sub[#sub + 1] = { divider = true } end
      for _, e in ipairs(list) do
        sub[#sub + 1] = { text = e.p.label or "Weapon master", right = fmt(e.d), onClick = function() go("Weapon master", e.p) end }
      end
    end
    return sub
  end }
  items[#items + 1] = { divider = true }
  items[#items + 1] = row("Reagents", "bag", d.reagents)
  items[#items + 1] = row("Bank", "coin", d.bank)
  items[#items + 1] = row("Mailbox", "scroll", d.mailbox, "object")
  items[#items + 1] = row("Auction house", "coin", d.auction)
  items[#items + 1] = row("Stable master", "paw", d.stable)
  items[#items + 1] = row("Battlemaster", "flag", d.battle)
  items[#items + 1] = row("Transmogrifier", "palette", d.transmog)
  return items
end

function S.ShowMenu(anchor)
  if NS.Style and NS.Style.Menu then NS.Style.Menu(anchor, S.MenuItems()) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if C_Timer and C_Timer.After then C_Timer.After(25, function() pcall(S.Scan) end) end
end)

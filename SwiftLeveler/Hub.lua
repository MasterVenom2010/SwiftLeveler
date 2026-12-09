-- Swift Leveler: the hub. Guides (leveling, class quests, reputations, attunements), Lookup,
-- Dungeons (with bosses and rewards), Rares, Professions and Talents in one window.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local H = {}
NS.Hub = H

local ROWS, ROW_H = 13, 31
local CARD_H = 104
local NAV_ICON = { home = "home", guides = "book", zones = "map", dungeons = "dungeon", talents = "talent", gear = "trophy",
  grind = "sword", lookup = "search", rares = "skull", explore = "explore", travel = "fly", collect = "paw",
  professions = "hammer", shopping = "coin", alts = "users", stats = "clock" }
local TOP, NAV_W = 66, 168
local LIST_X = NAV_W + 30
local hub, rows, offset, items = nil, {}, 0, {}
local section = "home"
local dungeonView, searchText = nil, ""

local function L(t) return NS.UI.L(t) end
local function hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
local GOLD, BLUE, GRAY, GREEN, RED = "|cffffd100", "|cff66ccff", "|cff8899aa", "|cff33ff66", "|cffff6655"

local function fmtDist(d)
  if not d then return "" end
  if d < 1000 then return ("%d yd"):format(d) end
  return ("%.1fk yd"):format(d / 1000)
end

local function levelText(lo, hi)
  if not lo then return "" end
  local c = { 1, 1, 1 }
  if GetQuestDifficultyColor then
    local ok, col = pcall(GetQuestDifficultyColor, math.floor((lo + (hi or lo)) / 2))
    if ok and col then c = { col.r, col.g, col.b } end
  end
  local t = (hi and hi ~= lo) and ("%d-%d"):format(lo, hi) or tostring(lo)
  return hex(c[1], c[2], c[3]) .. t .. "|r"
end

local function state() return NS.Core.state end
local P = function() return NS.Planner end

---------------------------------------------------------------------------------------------
-- Sections: each fills `items` with rows {text, right, onClick, tip, header}
---------------------------------------------------------------------------------------------

local builders = {}

function builders.guides()
  local st = state()
  local Pl = P()
  local cdb = SwiftLevelerCharDB or {}
  local className = UnitClass("player") or "Class"
  local classGuide = className .. " " .. L("quests")
  local following = NS.Core.guideName
  local onSpeed = not following and not cdb.route and not cdb.dungeon and not cdb.focus and not cdb.point
  local ON = GREEN .. "following|r"

  -- Leveling: Polestar's guides, in Polestar's folders ("Horde 1-30", "Horde 30-40", ...),
  -- each guide by its title and levels ("Tirisfal Glades (1-13)"). Click one to follow the
  -- route from its start.
  local PG = NS.PolestarGuides
  local EB = NS.EngineBridge
  if EB and EB.On() then
    local cur = SwiftLevelerEngineNS.Engine.GetGuide()
    for _, folder in ipairs(EB.Folders()) do
      items[#items + 1] = { header = folder.label }
      for _, h in ipairs(folder.guides) do
        local here = cur and cur.id == h.id
        items[#items + 1] = { text = GOLD .. EB.GuideLabel(h) .. "|r", right = here and ON or nil,
          tip = "Click to follow this guide.",
          onClick = function() EB.SetGuide(h.id) H.Refresh() end }
      end
    end
  end
  local route, _, on, at
  if PG and not (EB and EB.On()) then route, _, on, at = PG.Current() end
  local curSec = on and PG.SectionAt(route, at)
  for _, folder in ipairs((PG and not (EB and EB.On())) and PG.Folders() or {}) do
    items[#items + 1] = { header = folder.label }
    for _, sec in ipairs(folder.guides) do
      local here = curSec and curSec.i == sec.i
      items[#items + 1] = { text = GOLD .. PG.GuideLabel(sec) .. "|r",
        right = here and ON or nil,
        tip = "Guide for " .. (sec.zone or "this zone") .. ". Click to follow the route from here.",
        onClick = function() PG.Follow(sec, false, true) H.Refresh() end }
    end
  end
  items[#items + 1] = { header = L("Class") }
  -- The class guide: every quest for your class you can still do.
  local classIds = Pl.ClassQuests()
  local open = 0
  for _, id in ipairs(classIds) do if not st.done[id] then open = open + 1 end end
  items[#items + 1] = { text = GOLD .. className .. " class guide|r",
    right = (following == classGuide) and ON or (#classIds > 0 and ("%d quests left"):format(open) or (GRAY .. "no class quests found|r")),
    tip = "Every quest for your class you can still do, nearest first: spells, items and class mounts or pets.",
    onClick = function()
      if #classIds == 0 then return end
      NS.Core.SetGuide(classGuide, classIds)
      H.Refresh()
    end }
end

local KINDLABEL = { quest = "Quest", npc = "NPC", object = "Object", item = "Item" }
local KINDCOLOR = { quest = GOLD, npc = BLUE, object = GRAY, item = GREEN }

-- Clicking a Lookup result always does something: a quest in your log becomes your pick; any
-- other quest is followed as a chain when it can be, otherwise you're sent to its quest giver
-- and told what's missing; NPCs, objects and items send you to the nearest spot.
local function goToResult(r)
  local st, Pl = state(), P()
  local function goTo(label, why)
    local pts, how = Pl.PointsFor(r.kind, r.id, st.faction)
    local best = st.pos and Pl.nearest(pts, st.pos)
    best = best or pts[1]
    if best then
      NS.Core.GoToPoint(best.pt, label)
      if why or how then NS.Core.msg(why or how) end
      return true
    end
    NS.Core.msg(("No location known for %s%s"):format(r.name, why and (". " .. why) or "."))
    return false
  end
  if r.kind == "quest" then
    if st.log[r.id] then NS.Core.Focus(r.id) return end
    local qname = r.name
    if st.done[r.id] then
      goTo(qname .. " (quest giver)", ("You've already done |cffffd100%s|r. Showing where it's given."):format(qname))
      return
    end
    NS.Core.SetGuide(qname, Pl.ChainTo(r.id))
    -- The chain guide gives up right away when nothing in it can be done yet: then go to
    -- the quest giver anyway and say what's in the way.
    if NS.Core.guideName ~= qname or not NS.Core.current then
      local why
      local lvl = Pl.QuestLevel and Pl.get and Pl.get(LibQuestieDB.Quest, r.id, "requiredLevel")
      if lvl and lvl > (st.level or 0) then
        why = ("|cffffd100%s|r needs level %d. Showing its quest giver."):format(qname, lvl)
      else
        why = ("|cffffd100%s|r can't be taken yet (another quest comes first, or it's not for your race or class). Showing its quest giver."):format(qname)
      end
      goTo(qname .. " (quest giver)", why)
    end
    return
  end
  goTo(r.name)
end

function builders.lookup()
  local Pl = P()
  if not Pl.names then
    items[#items + 1] = { text = GRAY .. "Reading the quest data for Lookup..." .. "|r" }
    Pl.BuildLookup(function() if hub and hub:IsShown() then H.Refresh() end end)
    return
  end
  if #searchText < 2 then
    items[#items + 1] = { text = GRAY .. "Type at least 2 letters: a quest, NPC, item or object." .. "|r" }
    return
  end
  local q = searchText:lower()
  -- Zones, dungeons and guides first.
  for _, d in ipairs(Pl.BuildDungeons() or {}) do
    if d.name:lower():find(q, 1, true) then
      items[#items + 1] = { text = d.name, right = "|cffcc8cff" .. L("Dungeon") .. "|r  " .. levelText(d.minLvl, d.maxLvl),
        onClick = function() section = "dungeons" dungeonView = d offset = 0 H.Refresh() end }
    end
  end
  for _, z in ipairs(Pl.Zones()) do
    if z.name:lower():find(q, 1, true) then
      local lv = Pl.ZoneLevels(z.id)
      items[#items + 1] = { text = z.name, right = "|cff66ccff" .. L("Zone") .. "|r" .. (lv and ("  " .. levelText(lv[1], lv[2])) or ""),
        onClick = function()
          local pt = Pl.makePoint(z.id, 50, 50)
          if pt then NS.Core.GoToPoint(pt, z.name) end
        end, tip = "Click: guide me to this zone." }
    end
  end
  for _, g in ipairs(NS.CommunityGuides or {}) do
    if g.name:lower():find(q, 1, true) then
      items[#items + 1] = { text = g.name, right = GOLD .. L("Guide") .. "|r", onClick = function()
        if g.quests then NS.Core.SetGuide(g.name, g.quests) elseif g.points then NS.Core.GoToPoints(g.name, g.points) end end }
    end
  end
  for _, a in ipairs(Pl.Attunements()) do
    if a.name:lower():find(q, 1, true) then
      items[#items + 1] = { text = a.name, right = GOLD .. L("Guide") .. "|r", onClick = function() NS.Core.SetGuide(a.name, a.quests) end }
    end
  end
  for _, m in ipairs(Pl.mounts or {}) do
    if m.name:lower():find(q, 1, true) then
      items[#items + 1] = { text = m.name, right = GREEN .. L("Mount") .. "|r", onClick = function() section = "collect" offset = 0 H.Refresh() end, link = { kind = "item", id = m.id } }
    end
  end
  for _, r in ipairs(Pl.rares or {}) do
    if r.name:lower():find(q, 1, true) then
      items[#items + 1] = { text = r.name, right = "|cffff9933" .. L("Rare") .. "|r  " .. levelText(r.minLevel, r.maxLevel), onClick = function()
        local st = state()
        local p = st.pos and Pl.nearest(Pl.npcPoints(r.id), st.pos) or Pl.npcPoints(r.id)[1]
        if p then NS.Core.GoToPoint(p.pt, r.name) end
      end }
    end
  end
  local results, total = Pl.Search(searchText, 80)
  if #results == 0 and #items == 0 then items[#items + 1] = { text = GRAY .. "Nothing found." .. "|r" } return end
  if total > #results then items[#items + 1] = { text = GRAY .. ("Showing %d of %d."):format(#results, total) .. "|r" } end
  local st = state()
  for _, r in ipairs(results) do
    local right = KINDCOLOR[r.kind] .. L(KINDLABEL[r.kind]) .. "|r"
    if r.kind == "quest" then
      local lv = Pl.QuestLevel(r.id)
      right = (st.done[r.id] and (GREEN .. "done|r  ") or st.log[r.id] and (BLUE .. "in log|r  ") or "") .. levelText(lv) .. "  " .. right
    end
    if r.kind ~= "quest" and #(Pl.PointsFor(r.kind, r.id, st.faction)) == 0 then
      right = GRAY .. L("no spot known") .. "|r  " .. right
    end
    local tipFn
    if r.kind == "quest" then
      tipFn = function(tt)
        tt:AddLine(r.name, 1, 0.82, 0)
        local lv = Pl.QuestLevel(r.id)
        if lv then tt:AddLine(("Level %d"):format(lv), 1, 1, 1) end
        tt:AddLine(st.log[r.id] and "Click: work on this quest now." or st.done[r.id] and "Click: show where it's given." or "Click: guide me to it (and anything it needs first).", 0.4, 0.8, 1, true)
      end
    end
    items[#items + 1] = { text = r.name, right = right, onClick = function() goToResult(r) end, tipFn = tipFn,
      tip = r.kind == "item" and "Click: go to where it drops or is sold." or "Click: take me there." , link = r }
  end
end

function builders.dungeons()
  local Pl = P()
  local st = state()
  if dungeonView then
    local d = dungeonView
    if not Pl.names then
      Pl.BuildLookup(function() if hub and hub:IsShown() then H.Refresh() end end)
    end
    items[#items + 1] = { text = GRAY .. "< " .. L("Back") .. "|r", onClick = function() dungeonView = nil H.Refresh() end }
    items[#items + 1] = { header = d.name .. "  " .. levelText(d.minLvl, d.maxLvl) }
    items[#items + 1] = { text = GOLD .. L("Pick up the quests") .. "|r", right = "then the entrance",
      onClick = function() NS.Core.SetDungeon(d.id) end }
    local ent = st.pos and Pl.nearest(d.entrances, st.pos) or d.entrances[1]
    if ent then
      items[#items + 1] = { text = GOLD .. L("Go to the entrance") .. "|r", right = fmtDist(st.pos and Pl.dist(st.pos, ent.pt)),
        onClick = function() NS.Core.GoToPoint(ent.pt, d.name .. " entrance") end }
    end
    local bosses, quests, loot = Pl.DungeonDetails(d)
    if #bosses > 0 then
      items[#items + 1] = { header = L("Bosses") .. GRAY .. "  (in the order you usually meet them)|r" }
      for i, b in ipairs(bosses) do
        local need = {}
        for _, qid in ipairs(b.forQuests or {}) do need[#need + 1] = Pl.QuestName(qid) or ("quest " .. qid) end
        items[#items + 1] = { text = ("%d.  %s"):format(i, b.name or "?") .. (#need > 0 and (GOLD .. "  for " .. table.concat(need, ", ") .. "|r") or ""),
          right = b.level and ("Level " .. b.level) or "" }
      end
    end
    if loot and #loot > 0 then
      items[#items + 1] = { header = "Loot inside for your quests" }
      for _, it in ipairs(loot) do
        items[#items + 1] = { text = (it.name or "?") .. GRAY .. "  from " .. table.concat(it.from, ", ") .. "|r",
          right = GRAY .. (Pl.QuestName(it.quest) or "") .. "|r", link = { kind = "item", id = it.item } }
      end
    end
    items[#items + 1] = { header = L("Quests") }
    for _, q in ipairs(quests) do
      local status = st.done[q.id] and (GREEN .. "done|r") or st.log[q.id] and (BLUE .. "in log|r")
        or (q.req and q.req > st.level) and (GRAY .. "level " .. q.req .. "|r") or ""
      local chainNote = (q.chain and q.chain > 1) and (GRAY .. (" (chain of %d)"):format(q.chain) .. "|r") or ""
      items[#items + 1] = { text = levelText(q.level) .. " " .. (q.name or "?") .. chainNote, right = status,
        onClick = function()
          if st.log[q.id] then NS.Core.Focus(q.id) else NS.Core.SetGuide(q.name, P().ChainTo(q.id)) end
        end, rewards = q.rewards }
      if q.rewards then
        local names = {}
        for _, it in ipairs(q.rewards) do
          local n = GetItemInfo(it) or P().get(select(4, P().Entities()), it, "name")
          if n then names[#names + 1] = n end
        end
        if #names > 0 then items[#items + 1] = { text = GRAY .. "     Reward: " .. table.concat(names, ", ") .. "|r", small = true } end
      end
    end
    return
  end
  local list = Pl.BuildDungeons() or {}
  local level = UnitLevel("player")
  for _, d in ipairs(list) do
    if SwiftLevelerDB.allDungeons or (level >= d.minLvl - 6 and level <= d.maxLvl + 4) then
      local ready, have = Pl.DungeonStatus(d, st)
      local right = levelText(d.minLvl, d.maxLvl)
      if ready > 0 then right = GOLD .. ready .. " to pick up|r  " .. right end
      items[#items + 1] = { text = d.name, right = right, onClick = function() dungeonView = d offset = 0 H.Refresh() end }
    end
  end
  items[#items + 1] = { text = GRAY .. (SwiftLevelerDB.allDungeons and "Show only dungeons for my level" or "Show all dungeons") .. "|r",
    onClick = function() SwiftLevelerDB.allDungeons = not SwiftLevelerDB.allDungeons H.Refresh() end }
end

function builders.rares()
  local Pl = P()
  if not Pl.rares then
    items[#items + 1] = { text = GRAY .. "Reading the rare enemies..." .. "|r" }
    Pl.BuildLookup(function() if hub and hub:IsShown() then H.Refresh() end end)
    return
  end
  local st = state()
  local level = st.level or UnitLevel("player")
  local list = {}
  for _, r in ipairs(Pl.rares) do
    if r.maxLevel >= level - 4 and r.minLevel <= level + 6 then
      local pts = Pl.npcPoints(r.id)
      local best, d = nil, nil
      if st.pos then best, d = Pl.nearest(pts, st.pos) end
      if #pts > 0 then list[#list + 1] = { r = r, pt = best or pts[1], d = d } end
    end
  end
  table.sort(list, function(a, b) return (a.d or 1e9) < (b.d or 1e9) end)
  items[#items + 1] = { header = L("Rare enemies near your level"), right = "#" .. #list }
  local treasureRows = {}
  if Pl.treasure and st.pos then
    local mapID = st.pos.m
    for _, id in ipairs(Pl.treasure) do
      local best, d = Pl.nearest(Pl.objectPoints(id), st.pos)
      if best and best.pt.m == mapID then treasureRows[#treasureRows + 1] = { p = best, d = d } end
    end
    table.sort(treasureRows, function(a, b) return a.d < b.d end)
  end
  for _, x in ipairs(list) do
    local map = x.pt.pt.m and C_Map.GetMapInfo(x.pt.pt.m)
    items[#items + 1] = {
      text = levelText(x.r.minLevel, x.r.maxLevel) .. " " .. x.r.name .. (x.r.elite and (GRAY .. " (elite)|r") or ""),
      right = ((SwiftLevelerDB.rareSeen and SwiftLevelerDB.rareSeen[x.r.id]) and (GREEN .. "seen " .. NS.MapExtras.Ago(SwiftLevelerDB.rareSeen[x.r.id]) .. "|r  ") or "")
        .. (map and map.name or "") .. (x.d and ("  " .. fmtDist(x.d)) or ""),
      onClick = function() NS.Core.GoToPoint(x.pt.pt, x.r.name) end,
      tip = "Click: go to its nearest spawn. You'll get an alert when it's in sight." .. (NS.Assist and NS.Assist.RareDropsText(x.r.id) or ""),
    }
  end
  if #treasureRows > 0 then
    items[#items + 1] = { header = L("Treasure in this zone"), right = "#" .. #treasureRows }
    for i, t in ipairs(treasureRows) do
      if i > 25 then break end
      items[#items + 1] = { text = t.p.label or "Chest", right = fmtDist(t.d), onClick = function() NS.Core.GoToPoint(t.p.pt, t.p.label or "Treasure") end }
    end
  end
end

local GATHERING = { Herbalism = true, Mining = true, Skinning = true, Fishing = true }

function builders.professions()
  local st = state()
  local E = NS.Extras
  local found = false
  for _, prof in ipairs(NS.API.GetProfessions()) do
    local name, rank, maxRank = prof.name, prof.rank, prof.max
    found = true
    local trainers = E.profTrainers and (E.profTrainers[name .. " Trainer"] or E.profTrainers["Expert " .. name .. " Trainer"])
    local capped = rank >= maxRank and maxRank < 300
    local right = ("%d/%d"):format(rank, maxRank) .. (capped and (RED .. "  train now|r") or "")
    items[#items + 1] = { header = name, right = right }
    if trainers and st.pos then
      local p, d = E.NearestOf(trainers, st.pos)
      if p then
        items[#items + 1] = { text = GOLD .. "Go to the nearest " .. name .. " trainer|r", right = fmtDist(d),
          onClick = function() NS.Core.GoToPoint(p.pt, (p.label or name .. " trainer")) end }
      end
    end
    local step, idx, list
    if NS.ProfStep then step, idx, list = NS.ProfStep(name, rank) end
    if step and NS.GatherRoutes[name] then
      items[#items + 1] = { text = GREEN .. ("Now (%d-%d): |r"):format(step[1], step[2]) .. step[3], tip = "Where to gather for your skill." }
      local nxt = list[idx + 1]
      if nxt then items[#items + 1] = { text = GRAY .. ("Then (%d-%d): %s|r"):format(nxt[1], nxt[2], nxt[3]), small = true } end
    elseif step then
      items[#items + 1] = { text = GREEN .. ("Now (%d-%d): |r"):format(step[1], step[2]) .. "craft " .. step[3],
        tip = "Open the profession window: this recipe is picked for you. If you don't know it yet, learn it at the trainer." }
      for j = idx + 1, math.min(idx + 2, #list) do
        items[#items + 1] = { text = GRAY .. ("Then (%d-%d): %s|r"):format(list[j][1], list[j][2], list[j][3]), small = true }
      end
    end
  end
  if not found then items[#items + 1] = { text = GRAY .. "You don't have a profession yet. Trainers are in every capital." .. "|r" } end
  if E.profTrainers and st.pos then
    items[#items + 1] = { header = L("All profession trainers") }
    local names = {}
    for sub in pairs(E.profTrainers) do names[#names + 1] = sub end
    table.sort(names)
    for _, sub in ipairs(names) do
      local p, d = E.NearestOf(E.profTrainers[sub], st.pos)
      if p then
        items[#items + 1] = { text = sub, right = fmtDist(d), onClick = function() NS.Core.GoToPoint(p.pt, p.label or sub) end }
      end
    end
  end
end

function builders.talents()
  local M = NS.More
  local name, list, points = nil, nil, 0
  if M and M.BuildInfo then name, list, points = M.BuildInfo() end
  if not list then items[#items + 1] = { text = GRAY .. "No talent plan for your class." .. "|r" } return end
  items[#items + 1] = { header = name, right = points > 0 and (GREEN .. points .. " point" .. (points > 1 and "s" or "") .. " to spend|r") or "" }
  items[#items + 1] = { text = GRAY .. "Take them in this order, top to bottom. Press N to open your talents.|r", small = true }
  for i, t in ipairs(list) do
    local col = t.next and GREEN or (t.have >= math.min(t.want, t.max)) and GRAY or "|cffffffff"
    local right = t.missing and (GRAY .. "not in this game|r") or ("%d/%d"):format(t.have, math.min(t.want, t.max))
    items[#items + 1] = { text = col .. i .. ". " .. t.name .. (t.next and "  <- next" or "") .. "|r", right = right }
  end
end

function builders.collect()
  local Pl = P()
  if not Pl.mounts then
    items[#items + 1] = { text = GRAY .. "Reading mounts and pets..." .. "|r" }
    Pl.BuildLookup(function() if hub and hub:IsShown() then H.Refresh() end end)
    return
  end
  local st = state()
  local QDB, NDB = Pl.Entities()
  local function friendlyVendor(list)
    local best, bestD, bestName
    for _, v in ipairs(type(list) == "table" and list or {}) do
      local f = Pl.get(NDB, v, "friendlyToFaction")
      if f and f:find(st.faction or "H", 1, true) then
        local p, d = nil, nil
        if st.pos then p, d = Pl.nearest(Pl.npcPoints(v), st.pos) end
        p = p or Pl.npcPoints(v)[1]
        if p and (not bestD or (d and d < bestD)) then best, bestD, bestName = p, d or 1e9, Pl.get(NDB, v, "name") end
      end
    end
    return best, bestD, bestName
  end
  local function add(header, list)
    local rows = {}
    for _, m in ipairs(list) do
      local vp, vd, vname = friendlyVendor(m.vendors)
      local how, click
      if vp then
        how = ("Sold by %s"):format(vname or "a vendor")
        click = function()
          -- Step by step: reach the level, learn riding (mounts), then buy it.
          local list = {}
          local isMount = header == L("Mounts")
          if m.req and UnitLevel("player") < m.req then
            list[#list + 1] = { pt = vp.pt, label = ("Reach level %d"):format(m.req), goal = { type = "level", level = m.req } }
          end
          local E = NS.Extras
          if isMount and E.ridingTrainers and #E.ridingTrainers > 0 then
            local rp = st.pos and E.NearestOf(E.ridingTrainers, st.pos)
            if rp then list[#list + 1] = { pt = rp.pt, label = (rp.label or "Riding trainer") .. ": learn riding", goal = { type = "train" } } end
          end
          list[#list + 1] = { pt = vp.pt, label = (vname or "Vendor") .. ": buy " .. m.name, goal = { type = "item", item = m.id, label = m.name } }
          NS.Core.GoToPoints(m.name, list)
        end
      elseif type(m.quests) == "table" and next(m.quests) then
        local q
        for _, x in pairs(m.quests) do q = q or x end
        how = "Quest reward: " .. (Pl.QuestName(q) or "?")
        click = function() NS.Core.SetGuide(m.name, Pl.ChainTo(q)) end
      elseif type(m.drops) == "table" and next(m.drops) then
        local npc
        for _, x in pairs(m.drops) do npc = npc or x end
        how = "Drops from " .. (Pl.get(NDB, npc, "name") or "?")
        click = function()
          local p = st.pos and Pl.nearest(Pl.npcPoints(npc), st.pos) or Pl.npcPoints(npc)[1]
          if p then
            NS.Core.GoToPoints(m.name, { { pt = p.pt, label = (Pl.get(NDB, npc, "name") or "?") .. ": farm " .. m.name,
              goal = { type = "item", item = m.id, label = m.name } } })
          end
        end
      end
      if how then rows[#rows + 1] = { m = m, how = how, click = click, d = vd or 1e9 } end
    end
    table.sort(rows, function(a, b) if (a.m.req or 0) ~= (b.m.req or 0) then return (a.m.req or 0) < (b.m.req or 0) end return a.d < b.d end)
    if #rows > 0 then items[#items + 1] = { header = header, right = "#" .. #rows } end
    for _, r in ipairs(rows) do
      items[#items + 1] = { text = (r.m.req and (levelText(r.m.req) .. " ") or "") .. r.m.name, right = r.how, onClick = r.click,
        link = { kind = "item", id = r.m.id } }
    end
  end
  add(L("Mounts"), Pl.mounts)
  add(L("Pets"), Pl.pets)
end

function builders.explore()
  local Pl = P()
  if not Pl.zoneNpcs then
    items[#items + 1] = { text = GRAY .. "Reading the map data..." .. "|r" }
    Pl.BuildLookup(function() if hub and hub:IsShown() then H.Refresh() end end)
    return
  end
  local st = state()
  local mapID = C_Map.GetBestMapForUnit("player")
  local info = mapID and C_Map.GetMapInfo(mapID)
  local spots, err, explored = Pl.UnexploredSpots(mapID)
  items[#items + 1] = { header = (info and info.name or "This zone") .. ": " .. L("unexplored areas"), right = spots and ("#" .. #spots) or "" }
  if not spots then items[#items + 1] = { text = GRAY .. (err or "Not available here.") .. "|r" } return end
  if #spots == 0 then items[#items + 1] = { text = GREEN .. "Nothing left to uncover here that I can find.|r" } return end
  -- Nearest-first tour.
  local tour, left, here = {}, {}, st.pos
  for i, s2 in ipairs(spots) do left[i] = s2 end
  while #left > 0 and here do
    local bi, bd
    for i, s2 in ipairs(left) do local d = Pl.dist(here, s2.pt) if d and (not bd or d < bd) then bi, bd = i, d end end
    if not bi then break end
    local s2 = table.remove(left, bi)
    tour[#tour + 1] = { pt = s2.pt, label = ("Unexplored area %.0f, %.0f"):format(s2.pt.mx * 100, s2.pt.my * 100) }
    here = s2.pt
  end
  items[#items + 1] = { text = GOLD .. "Explore them all, nearest first|r", right = #tour .. " stops",
    onClick = function() NS.Core.GoToPoints("Explore " .. (info and info.name or "zone"), tour) end }
  for i, t in ipairs(tour) do
    if i > 30 then break end
    items[#items + 1] = { text = t.label, right = fmtDist(st.pos and Pl.dist(st.pos, t.pt)), onClick = function() NS.Core.GoToPoint(t.pt, t.label) end }
  end
  items[#items + 1] = { text = GRAY .. "Areas are worked out from the map, so a few spots may already be uncovered or be hard to reach.|r", small = true }
end

function builders.stats()
  if NS.Growth and NS.Growth.StatsInto then pcall(NS.Growth.StatsInto, items) end
  if NS.Plus and NS.Plus.RunsInto then pcall(NS.Plus.RunsInto, items) end
  local T = NS.Tools
  if not T then return end
  local s = T.Stats()
  items[#items + 1] = { header = L("Your recorded play"), right = s.steps .. " steps" }
  if s.steps == 0 then
    items[#items + 1] = { text = GRAY .. "Nothing recorded yet. Play a while with the recorder on (Settings > Recorder).|r" }
    return
  end
  items[#items + 1] = { text = "Time recorded", right = ("%dh %02dm"):format(math.floor(s.total / 3600), math.floor(s.total % 3600 / 60)) }
  if s.xpPerHour then items[#items + 1] = { text = "XP per hour while following steps", right = ("%.1fk"):format(s.xpPerHour / 1000) } end
  items[#items + 1] = { header = L("Average time per step") }
  for kind, k in pairs(s.byKind) do
    items[#items + 1] = { text = kind, right = ("%d x  ·  %ds each"):format(k.n, math.floor(k.secs / k.n)) }
  end
  local zones = {}
  for map, m in pairs(s.byMap) do
    local info = C_Map.GetMapInfo(map)
    if info and m.secs > 120 then zones[#zones + 1] = { name = info.name, rate = m.xp / m.secs * 3600 } end
  end
  table.sort(zones, function(a, b) return a.rate > b.rate end)
  if #zones > 0 then
    items[#items + 1] = { header = L("XP per hour by zone") }
    for _, z in ipairs(zones) do items[#items + 1] = { text = z.name, right = ("%.1fk"):format(z.rate / 1000) } end
  end
  if #s.slow > 0 then
    items[#items + 1] = { header = L("Slowest quests to finish") }
    for i, q in ipairs(s.slow) do
      if i > 10 then break end
      items[#items + 1] = { text = P().QuestName(q.id) or ("Quest " .. q.id), right = ("%dm %02ds"):format(math.floor(q.secs / 60), q.secs % 60) }
    end
  end
  items[#items + 1] = { text = GRAY .. "The planner uses these times for your next characters.|r", small = true }
end


---------------------------------------------------------------------------------------------
-- Home: carry on where you were, guides suggested for you (with why), favourites and recent.
---------------------------------------------------------------------------------------------
local function tabRow(t, why)
  local TB = NS.Tabs
  local fav = TB.IsFavourite(t)
  return { text = (fav and (NS.Style.InlineIcon("star", 12) .. " ") or "") .. t.name, right = why or "",
    tip = "Click: follow it. Right-click: " .. (fav and "take it out of favourites." or "add it to favourites."),
    onClick = function() TB.Activate(t) H.Refresh() end,
    onRightClick = function() TB.ToggleFavourite(t) H.Refresh() end }
end

function builders.home()
  local TB = NS.Tabs
  local st = state()
  local Pl = P()
  local lvl = UnitLevel("player") or 1
  local cdb = SwiftLevelerCharDB or {}
  -- suggestions, each with why
  items[#items + 1] = { header = L("Suggested for you") }
  do
    local PG = NS.PolestarGuides
    local proute, pon
    if PG and not (NS.EngineBridge and NS.EngineBridge.On()) then proute, _, pon = PG.Current() end
    if proute and not pon then
      items[#items + 1] = { text = GOLD .. (PG.CurrentLabel() or "Leveling route") .. "|r", right = GRAY .. "Guide for your level|r",
        tip = "Leveling route, from the guide for your level.",
        onClick = function() PG.Follow() H.Refresh() end }
    end
  end
  local classIds = Pl.ClassQuests and Pl.ClassQuests() or {}
  local open = 0
  for _, id in ipairs(classIds) do if not st.done[id] then open = open + 1 end end
  if open > 0 then
    local className = UnitClass("player") or "Class"
    items[#items + 1] = { text = GOLD .. className .. " class quests|r", right = GRAY .. ("%d still open for you|r"):format(open),
      onClick = function() NS.Core.SetGuide(className .. " " .. L("quests"), classIds) H.Refresh() end }
  end
  local ds = Pl.BuildDungeons and Pl.BuildDungeons() or {}
  local fits = {}
  for _, d in ipairs(ds) do
    if d.minLvl and d.maxLvl and lvl >= d.minLvl - 1 and lvl <= d.maxLvl then fits[#fits + 1] = d end
  end
  table.sort(fits, function(a, b) return (a.minLvl or 0) > (b.minLvl or 0) end)
  for i = 1, math.min(2, #fits) do
    local d = fits[i]
    items[#items + 1] = { text = d.name, right = GRAY .. "dungeon for your level|r  " .. levelText(d.minLvl, d.maxLvl),
      onClick = function() dungeonView = d section = "dungeons" H.Refresh() end }
  end
  local ready = NS.Menus and NS.Menus.ReadyQuests and NS.Menus.ReadyQuests() or {}
  if #ready > 0 then
    items[#items + 1] = { text = GREEN .. ("Hand in %d finished quest%s|r"):format(#ready, #ready == 1 and "" or "s"), right = GRAY .. "XP waiting in your log|r",
      onClick = function() NS.Core.Focus(ready[1].id) end }
  end
  local last = NS.Session and NS.Session.SummaryText()
  if last then items[#items + 1] = { text = GRAY .. last .. "|r", small = true } end
  local favs = TB.Favourites()
  if #favs > 0 then
    items[#items + 1] = { header = L("Favourites") }
    for _, t in ipairs(favs) do items[#items + 1] = tabRow(t, GRAY .. "favourite|r") end
  end
  local recent = TB.Recent()
  if #recent > 0 then
    items[#items + 1] = { header = L("Recent") }
    for i = 1, math.min(6, #recent) do items[#items + 1] = tabRow(recent[i]) end
  end
  items[#items + 1] = { text = GRAY .. "Right-click a guide to add it to favourites.|r", small = true }
end

---------------------------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------------------------

-- The tabs: kept to the few players use most. The other pages still open from their own
-- buttons and commands (/sl rares, ...), they just aren't tabs.
local SECTIONS = {
  { "home", "Home" }, { "guides", "Guides" }, { "lookup", "Lookup" }, { "dungeons", "Dungeons" },
  { "professions", "Professions" }, { "talents", "Talents" },
}
local TAB = { home = true, guides = true, lookup = true, dungeons = true, professions = true, talents = true }

-- Other files add pages: H.AddSection("alts", "Alts", function(items) ... end)
function H.AddSection(key, label, fn)
  builders[key] = function() fn(items) end
  if not TAB[key] then return end
  for _, x in ipairs(SECTIONS) do if x[1] == key then return end end
  SECTIONS[#SECTIONS + 1] = { key, label }
end
function H.Show(which) H.Toggle(which or section) end

local sel = nil -- gamepad selection (index into items)

local function padOn()
  return C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
end

local function shownRows() return section == "home" and ROWS - 4 or ROWS end

-- Home's top card: carry on with what you're following.
local function fillResume()
  local c = hub.resume
  local St = NS.Style
  local cur = NS.Core.current
  local cdb = SwiftLevelerCharDB or {}
  local name = NS.Core.guideName or (NS.Core.dungeon and NS.Core.dungeon.name)
    or (NS.PolestarGuides and NS.PolestarGuides.CurrentLabel()) or "Best route"
  c.title:SetText(name)
  if cur then
    local col = NS.UI.KINDCOL[cur.kind] or St.DIM
    c.step:SetText(("%s%s|r  %s"):format(St.Hex(col), NS.UI.L(NS.UI.KINDTXT[cur.kind] or cur.kind), cur.name or ""))
  else
    c.step:SetText(GRAY .. "Nothing to do here right now.|r")
  end
  local share, note = 0, ""
  local r = cdb.route and SwiftLevelerDB.routes and SwiftLevelerDB.routes[cdb.route.key]
  if r and r.steps and #r.steps > 0 then
    share = math.min(1, (cdb.route.i or 1) / #r.steps)
    note = ("step %d of %d"):format(cdb.route.i or 1, #r.steps)
  else
    local mx = UnitXPMax("player") or 0
    share = mx > 0 and (UnitXP("player") or 0) / mx or 0
    note = ("level %d  ·  %d%% to %d"):format(UnitLevel("player") or 1, share * 100, (UnitLevel("player") or 1) + 1)
  end
  c.bar:SetWidth(math.max(1, (c:GetWidth() - 28) * share))
  c.note:SetText(note)
  local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local hasArt = mapID and NS.Plus and NS.Plus.ZoneArt and NS.Plus.ZoneArt(c.art, mapID)
  c.shade:SetShown(hasArt and true or false)
end

local function updateRows()
  local ROWS = shownRows()
  local maxOffset = math.max(0, #items - ROWS)
  if offset > maxOffset then offset = maxOffset end
  local St = NS.Style
  for i = 1, #rows do
    local row, it = rows[i], i <= ROWS and items[i + offset] or nil
    if it then
      row.item = it
      row.left:ClearAllPoints()
      if it.header then
        row.left:SetFont(row.fontFile, 11, row.fontFlags)
        row.left:SetText(St.Hex(St.GOLD) .. tostring(it.header):upper() .. "|r")
        row.left:SetPoint("BOTTOMLEFT", 4, 6)
        row.card:SetShown(false)
        row:EnableMouse(it.onClick ~= nil or it.tip ~= nil)
      else
        row.left:SetFont(row.fontFile, it.small and 11 or 13, row.fontFlags)
        row.left:SetText(it.text or "")
        row.left:SetPoint("LEFT", 14, 0)
        row.card:SetShown(not it.small)
        row:EnableMouse(true)
      end
      row.left:SetPoint("RIGHT", row, "RIGHT", (it.right and it.right ~= "") and -160 or -10, 0)
      row.right:SetText(it.right or "")
      local hot = sel == i + offset
      row.card:SetColor(unpack(hot and St.CARD_HOVER or St.CARD))
      row.hot = hot
      row:Show()
    else
      row.item = nil
      row:Hide()
    end
  end
  hub.scrollText:SetText(#items > ROWS and ("%d-%d of %d"):format(offset + 1, math.min(#items, offset + ROWS), #items) or "")
end

function H.Refresh()
  if not hub then return end
  wipe(items)
  local ok, err = pcall(builders[section])
  if not ok then items[#items + 1] = { text = RED .. "Error: " .. tostring(err) .. "|r" } end
  for _, b in ipairs(hub.tabs) do b:SetSelected(b.key == section) end
  -- The search box: Lookup, and the Guides page once there are more than 5 imported guides.
  local searching = section == "lookup"
    or false
  hub.search.holder:SetShown(searching)
  if searching and hub.searchFor ~= section then
    hub.searchFor = section
    hub.settingSearch = true
    hub.search:SetText(section == "lookup" and searchText or (H.guideFilter or ""))
    hub.settingSearch = false
  end
  hub.search.hint:SetText(L("Search quests, NPCs, items, objects"))
  hub.search.SyncHint()
  hub.listTop:ClearAllPoints()
  local top = searching and (TOP + 34) or TOP
  hub.resume:SetShown(section == "home")
  if section == "home" then
    hub.resume:ClearAllPoints()
    hub.resume:SetPoint("TOPLEFT", hub, "TOPLEFT", LIST_X, -top)
    hub.resume:SetPoint("RIGHT", hub, "RIGHT", -22, 0)
    fillResume()
    top = top + CARD_H + 10
  end
  hub.listTop:SetPoint("TOPLEFT", hub, "TOPLEFT", LIST_X, -top)
  -- counts beside the pages
  for _, b in ipairs(hub.tabs) do
    local n
    if b.key == "home" then n = NS.Menus and NS.Menus.ReadyQuests and #NS.Menus.ReadyQuests() or 0
    elseif b.key == "talents" then n = UnitCharacterPoints and UnitCharacterPoints("player") or 0
    elseif b.key == "dungeons" then
      n = 0
      local lvl = UnitLevel("player") or 1
      for _, d in ipairs(P().BuildDungeons and P().BuildDungeons() or {}) do
        if d.minLvl and d.maxLvl and lvl >= d.minLvl - 1 and lvl <= d.maxLvl then n = n + 1 end
      end
    end
    if b.count then b.count:SetText(n and n > 0 and tostring(n) or "") end
  end
  if hub.sectionTitle then
    local name = section
    for _, x in ipairs(SECTIONS) do if x[1] == section then name = L(x[2]) end end
    hub.title:SetText(name)
  end
  updateRows()
end

local function create()
  local UI, St = NS.UI, NS.Style
  hub = St.Window("SwiftLevelerHub", 740, TOP + ROWS * ROW_H + 44, "SWIFT LEVELER", L("Guides"))
  hub.sectionTitle = true
  hub.swiftCentered = false
  hub.themed = true
  -- Settings, one click away
  local settings = St.Button(hub, L("Settings"), 86, 26, "ghost")
  settings:SetPoint("TOPRIGHT", -46, -20)
  settings:SetScript("OnClick", function() if NS.Settings then NS.Settings.OpenFrom(hub, "basics") end end)
  settings.tip = { "Settings", "All of Swift Leveler's options, page by page." }

  -- The pages, in three groups with a heading each: levelling, the world around you, your character.
  local GROUPS = {
    { "Leveling", { "home", "guides", "zones", "dungeons", "talents", "gear", "grind" } },
    { "World", { "lookup", "rares", "explore", "travel" } },
    { "Character", { "collect", "professions", "shopping", "alts", "stats" } },
  }
  local label, placed = {}, {}
  for _, x in ipairs(SECTIONS) do label[x[1]] = x[2] end
  local ordered = {}
  for _, g in ipairs(GROUPS) do
    local keys = {}
    for _, k in ipairs(g[2]) do if label[k] then keys[#keys + 1] = k placed[k] = true end end
    g.keys = keys
  end
  local extra = {}
  for _, x in ipairs(SECTIONS) do if not placed[x[1]] then extra[#extra + 1] = x[1] end end
  if #extra > 0 then GROUPS[#GROUPS + 1] = { "More", extra, keys = extra } end
  hub.tabs = {}
  local y = -TOP + 4
  for _, g in ipairs(GROUPS) do
    if #g.keys > 0 then
      local head = St.Font(hub, 10, St.FAINT, "LEFT", "GameFontNormalSmall")
      head:SetPoint("TOPLEFT", 26, y - 4)
      head:SetText(L(g[1]):upper())
      y = y - 20
      for _, k in ipairs(g.keys) do
        local b = St.Nav(hub, L(label[k]), NAV_W - 8)
        b:SetHeight(25)
        b.icon = St.Icon(b, NAV_ICON[k] or "dots", 12, St.DIM)
        b.icon:SetPoint("LEFT", 12, 0)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", 30, 0)
        b.text:SetPoint("RIGHT", -24, 0)
        b.count = St.Font(b, 10, St.GOLD, "RIGHT")
        b.count:SetPoint("RIGHT", -8, 0)
        b:SetPoint("TOPLEFT", 14, y)
        b.key = k
        b:SetScript("OnClick", function() section = k offset = 0 dungeonView = nil H.Refresh() end)
        hub.tabs[#hub.tabs + 1] = b
        ordered[#ordered + 1] = { k, label[k] }
        y = y - 26
      end
      y = y - 6
    end
  end
  -- the gamepad's page switching follows the same order
  for i = #SECTIONS, 1, -1 do SECTIONS[i] = nil end
  for i, x in ipairs(ordered) do SECTIONS[i] = x end
  hub.tabsBottom = -y
  if hub.tabsBottom + 16 > hub:GetHeight() then hub:SetHeight(hub.tabsBottom + 16) end
  local div = hub:CreateTexture(nil, "ARTWORK")
  div:SetWidth(1)
  div:SetPoint("TOPLEFT", NAV_W + 14, -TOP + 4)
  div:SetPoint("BOTTOMLEFT", NAV_W + 14, 18)
  div:SetColorTexture(1, 1, 1, 0.06)

  local search = St.Search(hub, "SwiftLevelerHubSearch", 360, "")
  search.holder:SetPoint("TOPLEFT", LIST_X, -TOP)
  search:SetScript("OnTextChanged", function(self)
    if self.SyncHint then self.SyncHint() end
    if hub.settingSearch then return end
    offset = 0
    if section == "guides" then
      H.guideFilter = self:GetText() or ""
      H.Refresh()
    else
      searchText = self:GetText() or ""
      if section == "lookup" then H.Refresh() end
    end
  end)
  hub.search = search
  hub.searchHint = search.hint

  hub.listTop = CreateFrame("Frame", nil, hub)
  hub.listTop:SetSize(1, 1)

  local rc = CreateFrame("Frame", nil, hub)
  rc:SetHeight(CARD_H)
  St.Rounded(rc, 10, St.CARD)
  rc.art = CreateFrame("Frame", nil, rc)
  rc.art:SetPoint("TOPLEFT", 2, -2) rc.art:SetPoint("BOTTOMRIGHT", -2, 2)
  rc.shade = rc.art:CreateTexture(nil, "BACKGROUND", nil, 3)
  rc.shade:SetAllPoints()
  rc.shade:SetColorTexture(0.05, 0.06, 0.09, 0.72)
  -- everything else sits above the painting
  local fg = CreateFrame("Frame", nil, rc)
  fg:SetAllPoints()
  fg:SetFrameLevel(rc.art:GetFrameLevel() + 2)
  rc.kicker = St.Font(fg, 10, St.GOLD, "LEFT", "GameFontNormalSmall")
  rc.kicker:SetPoint("TOPLEFT", 14, -12)
  rc.kicker:SetText("CONTINUE")
  rc.title = St.Font(fg, 17, { 1, 1, 1 })
  rc.title:SetPoint("TOPLEFT", rc.kicker, "BOTTOMLEFT", 0, -3)
  rc.title:SetPoint("RIGHT", -150, 0)
  rc.title:SetWordWrap(false)
  rc.step = St.Font(fg, 12, { 0.85, 0.88, 0.92 })
  rc.step:SetPoint("TOPLEFT", rc.title, "BOTTOMLEFT", 0, -4)
  rc.step:SetPoint("RIGHT", -150, 0)
  rc.step:SetWordWrap(false)
  rc.barBg = fg:CreateTexture(nil, "ARTWORK")
  rc.barBg:SetColorTexture(1, 1, 1, 0.12)
  rc.barBg:SetHeight(4)
  rc.barBg:SetPoint("BOTTOMLEFT", 14, 14) rc.barBg:SetPoint("BOTTOMRIGHT", -14, 14)
  rc.bar = fg:CreateTexture(nil, "OVERLAY")
  rc.bar:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
  rc.bar:SetHeight(4)
  rc.bar:SetPoint("BOTTOMLEFT", 14, 14)
  rc.note = St.Font(fg, 10, St.FAINT, "RIGHT")
  rc.note:SetPoint("BOTTOMRIGHT", -14, 22)
  rc.go = St.Button(fg, "Continue", 110, 28, "primary")
  rc.go:SetPoint("TOPRIGHT", -14, -14)
  rc.go:SetScript("OnClick", function() hub:Hide() if SwiftLevelerCharDB.hidden then SwiftLevelerCharDB.hidden = false NS.UI.ApplyVisibility() end end)
  rc.more = St.Button(fg, "", 30, 28, "ghost")
  rc.more:SetPoint("RIGHT", rc.go, "LEFT", -6, 0)
  local mi = St.Icon(rc.more, "dots", 13, St.DIM) mi:SetPoint("CENTER")
  rc.more:SetScript("OnClick", function(self) if NS.Menus then NS.Menus.Main(self) end end)
  rc:Hide()
  hub.resume = rc
  for i = 1, ROWS do
    local row = CreateFrame("Button", nil, hub)
    row:SetHeight(ROW_H - 4)
    row:SetPoint("TOPLEFT", hub.listTop, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", hub, "RIGHT", -22, 0)
    row.card = St.Rounded(row, 8, St.CARD)
    row.left = St.Font(row, 13, { 1, 1, 1, 0.95 })
    row.left:SetPoint("LEFT", 14, 0)
    row.left:SetPoint("RIGHT", -160, 0)
    row.left:SetWordWrap(false)
    row.fontFile, row.fontFlags = select(1, row.left:GetFont()), select(3, row.left:GetFont())
    row.right = St.Font(row, 11, St.DIM, "RIGHT")
    row.right:SetPoint("RIGHT", -12, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
      local it = self.item
      if button == "RightButton" then
        if it and it.onRightClick then
          local ok, err = pcall(it.onRightClick, self)
          if not ok then NS.Core.msg("That didn't work: " .. tostring(err) .. " (please /sl report it)") end
        end
        return
      end
      if it and it.onClick then
        local ok, err = pcall(it.onClick)
        if not ok then NS.Core.msg("That didn't work: " .. tostring(err) .. " (please /sl report it)") end
      end
    end)
    row:SetScript("OnEnter", function(self)
      local it = self.item
      if not it then return end
      if not it.header and not it.small then self.card:SetColor(unpack(St.CARD_HOVER)) end
      if it.tipFn then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local ok = pcall(it.tipFn, GameTooltip)
        if ok then GameTooltip:Show() else GameTooltip:Hide() end
      elseif it.link and it.link.kind == "item" then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(it.link.id)
        GameTooltip:Show()
      elseif it.tip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(it.text or it.header or "", 1, 1, 1, 1, true)
        GameTooltip:AddLine(it.tip, nil, nil, nil, true)
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", function(self)
      if not self.hot then self.card:SetColor(unpack(St.CARD)) end
      GameTooltip_Hide()
    end)
    rows[i] = row
  end
  hub:EnableMouseWheel(true)
  hub:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta * 3)
    updateRows()
  end)
  hub.scrollText = NS.Style.Font(hub, 11, NS.Style.FAINT, "RIGHT")
  hub.scrollText:SetPoint("BOTTOMRIGHT", -22, 14)
  local hint = NS.Style.Font(hub, 11, NS.Style.FAINT)
  hint:SetPoint("BOTTOMLEFT", LIST_X, 14)
  hint:SetText("Scroll to see more. Click a row to be guided.")
  hub.hint = hint

  -- Gamepad: D-pad moves, A picks, B goes back or closes, LB/RB switch pages, Y searches.
  if hub.EnableGamePadButton then
    hub:EnableGamePadButton(true)
    hub:SetScript("OnGamePadButtonDown", function(self, button)
      local function clickable(i) local it = items[i] return it and it.onClick end
      if button == "PADDDOWN" or button == "PADDUP" then
        local dir = button == "PADDDOWN" and 1 or -1
        local i = (sel or (dir == 1 and 0 or #items + 1)) + dir
        while items[i] and not clickable(i) do i = i + dir end
        if items[i] then
          sel = i
          if sel > offset + shownRows() then offset = sel - shownRows() elseif sel <= offset then offset = sel - 1 end
          updateRows()
        end
      elseif button == "PAD1" then
        local it = sel and items[sel]
        if it and it.onClick then it.onClick() end
      elseif button == "PAD2" then
        if dungeonView then dungeonView = nil sel = nil H.Refresh() else hub:Hide() end
      elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        local idx = 1
        for i, x in ipairs(SECTIONS) do if x[1] == section then idx = i end end
        idx = idx + (button == "PADRSHOULDER" and 1 or -1)
        if idx < 1 then idx = #SECTIONS elseif idx > #SECTIONS then idx = 1 end
        section, offset, sel, dungeonView = SECTIONS[idx][1], 0, nil, nil
        H.Refresh()
      elseif button == "PAD4" and section == "lookup" then
        hub.search:SetFocus()
      else
        return
      end
    end)
  end
  hub:Hide()
end

function H.Toggle(which)
  if not hub then create() end
  if which then section = which dungeonView = nil end
  if hub:IsShown() and not which then hub:Hide() return end
  -- from Settings: the Guides menu takes its place
  if not hub:IsShown() and NS.Settings and NS.Settings.IsShown and NS.Settings.IsShown() then
    NS.Settings.BackToGuides()
    return
  end
  NS.FitToScreen(hub)
  hub:Show()
  sel = nil
  if hub.hint then
    hub.hint:SetText(padOn() and "|cff66ccffA|r Pick   |cff66ccffB|r Back   |cff66ccffLB/RB|r Pages   |cff66ccffD-pad|r Move   |cff66ccffY|r Search"
      or "Scroll to see more. Click a row to be guided.")
  end
  H.Refresh()
end

function H.IsShown() return hub and hub:IsShown() end
function H.Ensure() if not hub then create() end return hub end
function H.Frame() return hub end
function H.Items() return items end

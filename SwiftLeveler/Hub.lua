-- Swift Leveler: the hub. Guides (leveling, class quests, reputations, attunements), Lookup,
-- Dungeons (with bosses and rewards), Rares, Professions and Talents in one window.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local H = {}
NS.Hub = H

local ROWS, ROW_H = 13, 26
local hub, rows, offset, items = nil, {}, 0, {}
local section = "guides"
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

  items[#items + 1] = { header = L("Guides") }
  -- The simulated speed route for your race (SpeedRoutes.lua), when there is one.
  if NS.SpeedRoutes then NS.SpeedRoutes.Into(items) end
  -- The speed-leveling guide: the planner in hub loops (most XP per minute from where you are).
  items[#items + 1] = { text = GOLD .. "Speed leveling guide|r",
    right = onSpeed and ON or (GRAY .. "fastest XP, hub by hub|r"),
    tip = "The fastest way to level from where you are: take every good quest at a hub, do them in one planned loop, hand them in together, then go to the next hub.",
    onClick = function()
      SwiftLevelerDB.hubLoops = true
      NS.Core.guideName = nil
      NS.Core.ClearFocus()
      NS.Core.Replan(true)
      H.Refresh()
    end }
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
  if NS.GuideImport then NS.GuideImport.Into(items) end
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
    local bosses, quests = Pl.DungeonDetails(d)
    if #bosses > 0 then
      items[#items + 1] = { header = L("Bosses") }
      for _, b in ipairs(bosses) do
        items[#items + 1] = { text = b.name or "?", right = b.level and ("Level " .. b.level) or "" }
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
-- Window
---------------------------------------------------------------------------------------------

local SECTIONS = {
  { "guides", "Guides" }, { "lookup", "Lookup" }, { "dungeons", "Dungeons" }, { "rares", "Rares" },
  { "professions", "Professions" }, { "talents", "Talents" }, { "collect", "Mounts & pets" }, { "explore", "Explore" }, { "stats", "Stats" },
}

-- Other files add pages: H.AddSection("alts", "Alts", function(items) ... end)
function H.AddSection(key, label, fn)
  builders[key] = function() fn(items) end
  for _, x in ipairs(SECTIONS) do if x[1] == key then return end end
  SECTIONS[#SECTIONS + 1] = { key, label }
end
function H.Show(which) H.Toggle(which or section) end

local sel = nil -- gamepad selection (index into items)

local function padOn()
  return C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
end

local function updateRows()
  local maxOffset = math.max(0, #items - ROWS)
  if offset > maxOffset then offset = maxOffset end
  for i = 1, ROWS do
    local row, it = rows[i], items[i + offset]
    if it then
      row.item = it
      if it.header then
        row.left:SetFontObject("GameFontNormal")
        row.left:SetText(it.header)
        row.bg:SetColorTexture(0.12, 0.15, 0.21, 0.9)
      else
        row.left:SetFontObject(it.small and "GameFontHighlightSmall" or "GameFontHighlight")
        row.left:SetText(it.text or "")
        row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
      end
      row.right:SetText(it.right or "")
      if row.sel then row.sel:SetShown(sel == i + offset) end
      row.left:SetPoint("RIGHT", row, "RIGHT", (it.right and it.right ~= "") and -150 or -6, 0)
      row:Show()
    else
      row.item = nil
      if row.sel then row.sel:Hide() end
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
  for _, b in ipairs(hub.tabs) do
    local on = b.key == section
    b.text:SetTextColor(on and 0.35 or 0.75, on and 0.85 or 0.78, on and 1 or 0.82)
    if b.SetBackdropColor then b:SetBackdropColor(on and 0.14 or 0.08, on and 0.2 or 0.1, on and 0.3 or 0.14, 1) end
  end
  -- The search box: Lookup, and the Guides page once there are more than 5 imported guides.
  local searching = section == "lookup"
    or (section == "guides" and NS.GuideImport and NS.GuideImport.WantsSearch())
  hub.search:SetShown(searching)
  if searching and hub.searchFor ~= section then
    hub.searchFor = section
    hub.settingSearch = true
    hub.search:SetText(section == "lookup" and searchText or (H.guideFilter or ""))
    hub.settingSearch = false
  end
  if hub.searchHint then
    hub.searchHint:SetText(section == "guides" and L("Search imported guides: name, zone or level") or L("Search quests, NPCs, items, objects"))
    hub.searchHint:SetShown(searching and (hub.search:GetText() or "") == "" and not hub.search:HasFocus())
  end
  hub.listTop:ClearAllPoints()
  hub.listTop:SetPoint("TOPLEFT", hub, "TOPLEFT", 118, searching and -64 or -36)
  updateRows()
end

local function create()
  local UI = NS.UI
  hub = CreateFrame("Frame", "SwiftLevelerHub", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  hub:SetSize(580, 36 + 30 + ROWS * ROW_H + 26)
  hub:SetFrameStrata("HIGH")
  hub:SetPoint("CENTER")
  hub.swiftCentered = false
  hub:SetMovable(true)
  hub:EnableMouse(true)
  hub:RegisterForDrag("LeftButton")
  hub:SetScript("OnDragStart", hub.StartMoving)
  hub:SetScript("OnDragStop", hub.StopMovingOrSizing)
  hub:SetClampedToScreen(true)
  UI.setBackdrop(hub, { 0.035, 0.045, 0.065, 0.96 }, { 0.16, 0.2, 0.28, 1 })
  tinsert(UISpecialFrames, "SwiftLevelerHub")
  hub.themed = true

  local title = hub:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("|cff33ccffSwift|r Leveler")
  local close = CreateFrame("Button", nil, hub, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)
  -- Settings, one click away
  local settings = UI.FlatButton(hub, "Settings", 70, { 0.55, 0.8, 1 })
  settings:SetPoint("TOPRIGHT", -36, -8)
  settings:SetScript("OnClick", function() if NS.Settings then NS.Settings.Toggle("basics") end end)
  settings.tip = { "Settings", "All of Swift Leveler's options, page by page." }

  -- The pages, in three groups with a heading each: levelling, the world around you, your character.
  local GROUPS = {
    { "Leveling", { "guides", "zones", "dungeons", "talents", "gear" } },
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
  local y = -34
  for _, g in ipairs(GROUPS) do
    if #g.keys > 0 then
      local head = hub:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      head:SetPoint("TOPLEFT", 12, y - 2)
      head:SetText(L(g[1]):upper())
      head:SetTextColor(0.55, 0.62, 0.72)
      y = y - 16
      for _, k in ipairs(g.keys) do
        local b = UI.FlatButton(hub, L(label[k]), 100)
        b:SetHeight(21)
        b:SetPoint("TOPLEFT", 10, y)
        b.key = k
        b:SetScript("OnClick", function() section = k offset = 0 dungeonView = nil H.Refresh() end)
        hub.tabs[#hub.tabs + 1] = b
        ordered[#ordered + 1] = { k, label[k] }
        y = y - 23
      end
      y = y - 4
    end
  end
  -- the gamepad's page switching follows the same order
  for i = #SECTIONS, 1, -1 do SECTIONS[i] = nil end
  for i, x in ipairs(ordered) do SECTIONS[i] = x end
  hub.tabsBottom = -y
  if hub:GetHeight() and hub.tabsBottom + 8 > hub:GetHeight() then hub:SetHeight(hub.tabsBottom + 8) end

  local search = CreateFrame("EditBox", "SwiftLevelerHubSearch", hub, "InputBoxTemplate")
  search:SetSize(300, 22)
  search:SetPoint("TOPLEFT", 124, -36)
  search:SetAutoFocus(false)
  search:SetScript("OnTextChanged", function(self)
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
  search.hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  search.hint:SetPoint("LEFT", 6, 0)
  hub.searchHint = search.hint
  search:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
  search:SetScript("OnEditFocusLost", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  hub.search = search
  if NS.EUIS and SwiftLevelerDB.followEUI ~= false then pcall(NS.EUIS.EditBox, search) end

  hub.listTop = CreateFrame("Frame", nil, hub)
  hub.listTop:SetSize(1, 1)
  for i = 1, ROWS do
    local row = CreateFrame("Button", nil, hub)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", hub.listTop, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", hub, "RIGHT", -10, 0)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.3, 0.6, 1, 0.12)
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.left:SetPoint("LEFT", 6, 0)
    row.left:SetPoint("RIGHT", -150, 0)
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -6, 0)
    row.right:SetJustifyH("RIGHT")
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
    row:SetScript("OnLeave", GameTooltip_Hide)
    row.sel = row:CreateTexture(nil, "BORDER")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.3, 0.7, 1, 0.22)
    row.sel:Hide()
    rows[i] = row
  end
  hub:EnableMouseWheel(true)
  hub:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta * 3)
    updateRows()
  end)
  hub.scrollText = hub:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hub.scrollText:SetPoint("BOTTOMRIGHT", -12, 8)
  hub.scrollText:SetTextColor(0.55, 0.6, 0.68)
  local hint = hub:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", 12, 8)
  hint:SetTextColor(0.55, 0.6, 0.68)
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
          if sel > offset + ROWS then offset = sel - ROWS elseif sel <= offset then offset = sel - 1 end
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
function H.Frame() return hub end
function H.Items() return items end

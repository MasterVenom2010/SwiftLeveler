-- Swift Leveler: guide importer. A second way to level, next to the planner: paste a guide you
-- found (or drop its file in the "Swift Leveler Guides" folder) and follow it step by step.
-- Understands Guidelime tags ([QA 123], [QT 123], [G 52.1,30.4 Durotar]), the free-text
-- RestedXP guide format (.accept 123, .turnin 123, .goto Durotar,52.1,30.4) and plain text
-- ("Accept Quest Name", "Turn in Quest Name", "52.1, 30.4 The Barrens").
-- Only the text the player gives it is read: nothing is downloaded, nothing is bundled.

local ADDON, NS = ...
local G = {}
NS.GuideImport = G

local GOLD, GRAY, GREEN, RED = "|cffffd100", "|cff9d9d9d", "|cff33ff66", "|cffff5555"
local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end
local function P() return NS.Planner end

-- Lower case, no punctuation, single spaces: "Thazz'ril's Pick" -> "thazzrils pick".
local function norm(s)
  s = (s or ""):lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  s = s:gsub("['`’]", ""):gsub("[^%w%s]", " "):gsub("%s+", " ")
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
G.norm = norm

---------------------------------------------------------------------------------------------
-- Lookups: quest names and zone names.
---------------------------------------------------------------------------------------------

local names, usable   -- norm(name) -> { ids }, id -> true (your race and class can take it)
local function questNames()
  if names then return names end
  local Pl = P()
  if not (Pl and Pl.index) then return nil end
  names, usable = {}, {}
  for _, e in ipairs(Pl.index) do
    usable[e.id] = true
    local n = Pl.QuestName(e.id)
    if n then
      local k = norm(n)
      names[k] = names[k] or {}
      table.insert(names[k], e.id)
    end
  end
  return names
end

-- Can this character take the quest at all (race, class)?
function G.Usable(id)
  questNames()
  return not usable or usable[id] == true
end

local ZONE_ALIAS = {
  ["barrens"] = "the barrens", ["stv"] = "stranglethorn vale", ["stranglethorn"] = "stranglethorn vale",
  ["ungoro"] = "ungoro crater", ["un goro"] = "ungoro crater", ["hinterlands"] = "the hinterlands",
  ["epl"] = "eastern plaguelands", ["wpl"] = "western plaguelands", ["org"] = "orgrimmar", ["ogri"] = "orgrimmar",
  ["tb"] = "thunder bluff", ["uc"] = "undercity", ["sw"] = "stormwind city", ["stormwind"] = "stormwind city",
  ["if"] = "ironforge", ["darn"] = "darnassus", ["hillsbrad"] = "hillsbrad foothills", ["arathi"] = "arathi highlands",
  ["badlands"] = "badlands", ["searing"] = "searing gorge", ["burning steppes"] = "burning steppes",
  ["thousand needles"] = "thousand needles", ["needles"] = "thousand needles", ["dustwallow"] = "dustwallow marsh",
  ["feralas"] = "feralas", ["tanaris"] = "tanaris", ["silithus"] = "silithus", ["winterspring"] = "winterspring",
  ["felwood"] = "felwood", ["azshara"] = "azshara", ["desolace"] = "desolace", ["stonetalon"] = "stonetalon mountains",
  ["ashenvale"] = "ashenvale", ["swamp"] = "swamp of sorrows", ["blasted lands"] = "blasted lands",
  ["silverpine"] = "silverpine forest", ["tirisfal"] = "tirisfal glades", ["elwynn"] = "elwynn forest",
  ["westfall"] = "westfall", ["redridge"] = "redridge mountains", ["duskwood"] = "duskwood", ["loch modan"] = "loch modan",
  ["wetlands"] = "wetlands", ["dun morogh"] = "dun morogh", ["teldrassil"] = "teldrassil", ["darkshore"] = "darkshore",
  ["mulgore"] = "mulgore", ["durotar"] = "durotar", ["alterac"] = "alterac mountains", ["moonglade"] = "moonglade",
}

local zones, zoneList   -- norm(name) -> uiMapID, and the names longest first (for finding one inside a line)
local function zoneMap()
  if zones then return zones end
  zones, zoneList = {}, {}
  local function add(id)
    local info = C_Map and C_Map.GetMapInfo(id)
    if info and info.name then
      local k = norm(info.name)
      if not zones[k] then zones[k] = id zoneList[#zoneList + 1] = k end
    end
  end
  for _, cont in ipairs({ 1414, 1415 }) do
    add(cont)
    local kids = C_Map and C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(cont, nil, true) or {}
    for _, k in ipairs(kids) do
      if k.mapType == 3 or k.mapType == 2 or k.mapType == 5 then add(k.mapID) end
    end
  end
  for alias, real in pairs(ZONE_ALIAS) do
    if zones[real] and not zones[alias] then zones[alias] = zones[real] zoneList[#zoneList + 1] = alias end
  end
  table.sort(zoneList, function(a, b) return #a > #b end)
  return zones
end

local function zoneId(text)
  local z = zoneMap()
  local k = norm(text)
  if z[k] then return z[k] end
  if z[(k:gsub("^the ", ""))] then return z[(k:gsub("^the ", ""))] end
  if z["the " .. k] then return z["the " .. k] end
end

-- A zone named somewhere inside a line of plain text.
local function zoneIn(line)
  zoneMap()
  local k = " " .. norm(line) .. " "
  for _, name in ipairs(zoneList) do
    if #name > 3 and k:find(" " .. name .. " ", 1, true) then return zones[name] end
  end
end

---------------------------------------------------------------------------------------------
-- The parser. Every format becomes the same steps: { kind, questID, level, {map, x*10, y*10}, note }.
---------------------------------------------------------------------------------------------

local VERBS = {
  { "turn in", "turnin" }, { "turn-in", "turnin" }, { "turnin", "turnin" }, { "hand in", "turnin" },
  { "deliver", "turnin" }, { "return to", "turnin" }, { "complete", "do" }, { "finish", "do" }, { "do ", "do" },
  { "accept", "pickup" }, { "pick up", "pickup" }, { "pickup", "pickup" }, { "get ", "pickup" }, { "grab", "pickup" },
  { "take ", "pickup" },
}

local function cleanNote(s)
  s = (s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%[.-%]", ""):gsub(">>", ""):gsub("[%*\\]", "")
  s = s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if #s > 70 then s = s:sub(1, 67) .. "..." end
  return s ~= "" and s or nil
end

-- Which format is this text in?
local function detect(text)
  if text:find("%[Q[ACT]%s*%d") or text:find("%[N%s*%d") then return "Guidelime" end
  if text:find("\n%s*%.accept%s") or text:find("\n%s*%.turnin%s") or text:find("^%s*%.accept%s") or text:find("#name") then return "RestedXP format" end
  return "plain text"
end

-- Split a file holding several guides (a Guidelime pack, a guide .lua) into one text per guide.
local function splitGuides(text)
  local out = {}
  local i = 1
  while true do
    local s, e, eq = text:find("[Rr]egisterGuide%s*%(%s*[^%[]-%[(=*)%[", i)
    if not s then break end
    local close = "]" .. eq .. "]"
    local e2 = text:find(close, e + 1, true)
    if not e2 then break end
    out[#out + 1] = text:sub(e + 1, e2 - 1)
    i = e2 + #close
  end
  if #out == 0 then out[1] = text end
  return out
end

local function levelOf(id) return P().QuestLevel(id) end

-- Pick the right quest for a name: one this character can take, not yet done, nearest the
-- guide's current level; for hand-ins, one picked up earlier in the same guide.
local function pickByName(name, kind, ctx)
  local idx = questNames()
  local list = idx[norm(name)]
  if not list then return nil end
  local best, bestScore
  for _, id in ipairs(list) do
    local score = math.abs((levelOf(id) or ctx.level) - ctx.level)
    if kind ~= "pickup" and ctx.picked[id] then score = score - 100 end
    if NS.Core.state.done[id] then score = score + 20 end
    if not bestScore or score < bestScore then best, bestScore = id, score end
  end
  return best
end

-- Plain text: the quest name inside a line with a verb. Quoted or bracketed first, then the
-- words after the verb, then the longest known quest name found in the line.
local function nameInLine(line, after)
  local q = line:match('"([^"]+)"') or line:match("%[([^%]]+)%]") or line:match("“([^”]+)”")
  if q and questNames()[norm(q)] then return q end
  local rest = (after or ""):gsub("%b()", ""):gsub("[%d%.]+%s*,%s*[%d%.]+", ""):gsub("%s+at%s.*$", ""):gsub("%s+from%s.*$", "")
    :gsub("%s+to%s.*$", ""):gsub("[%.!:;]+.*$", "")
  rest = rest:gsub("^%s*the quest%s+", ""):gsub("^%s*quest%s+", "")
  if questNames()[norm(rest)] then return rest end
  -- Longest quest name in the line (whole words only).
  local k = " " .. norm(line) .. " "
  local found
  for n in pairs(questNames()) do
    if #n >= 6 and (not found or #n > #found) and k:find(" " .. n .. " ", 1, true) then found = n end
  end
  return found
end

function G.Parse(text)
  if not questNames() then return nil, "The quest data isn't ready yet. Try again in a moment." end
  text = text:gsub("\r\n?", "\n")
  local format = detect(text)
  local ctx = { level = UnitLevel("player") or 1, picked = {}, zone = nil }
  local steps, notes, missing, kinds = {}, 0, {}, { pickup = 0, ["do"] = 0, turnin = 0, go = 0 }
  local name, lo, hi
  local pendingGo, lastNote

  local function flushGo()
    if pendingGo then
      local prev = steps[#steps]
      local same = prev and prev[1] == "go" and prev[4][1] == pendingGo[1]
        and math.abs(prev[4][2] - pendingGo[2]) < 20 and math.abs(prev[4][3] - pendingGo[3]) < 20
      if not same then
        steps[#steps + 1] = { "go", 0, ctx.level, { pendingGo[1], pendingGo[2], pendingGo[3] }, pendingGo.note }
        kinds.go = kinds.go + 1
      end
      pendingGo = nil
    end
  end
  local function goTo(map, x, y)
    if not (map and x and y) or x > 100 or y > 100 then return false end
    flushGo()
    pendingGo = { map, math.floor(x * 10 + 0.5), math.floor(y * 10 + 0.5) }
    pendingGo.note = lastNote
    lastNote = nil
    return true
  end
  local function quest(kind, id, label)
    if not id then
      if label then missing[#missing + 1] = label end
      return
    end
    local lvl = levelOf(id)
    if lvl and lvl > 0 then ctx.level = lvl end
    -- The planner finds the quest giver itself, so a "go here" just before a quest is dropped.
    pendingGo = nil
    lastNote = nil
    local prev = steps[#steps]
    if prev and prev[1] == kind and prev[2] == id then return end
    if kind == "pickup" then ctx.picked[id] = true end
    steps[#steps + 1] = { kind, id, ctx.level }
    kinds[kind] = kinds[kind] + 1
    lo = math.min(lo or ctx.level, ctx.level)
    hi = math.max(hi or ctx.level, ctx.level)
  end
  local function byId(kind, id)
    id = tonumber(id)
    if not id then return end
    if not P().QuestName(id) then missing[#missing + 1] = "quest " .. id return end
    quest(kind, id)
  end

  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    local understood = false
    if format == "Guidelime" then
      name = name or line:match("%[N%s*[%d%.%-]+%s+([^%]]+)%]")
      local zoneTag
      for tag, body in line:gmatch("%[(%u%u?)%s*([^%]]*)%]") do
        if tag == "QA" or tag == "QC" or tag == "QT" then
          local id = body:match("^(%d+)")
          byId(tag == "QA" and "pickup" or tag == "QC" and "do" or "turnin", id)
          understood = true
        elseif tag == "G" then
          local x, y, rest = body:match("^([%d%.]+)%s*,%s*([%d%.]+)[%d%.,%s]*(.*)$")
          if rest and rest ~= "" then ctx.zone = zoneId(rest) or ctx.zone end
          if goTo(ctx.zone, tonumber(x), tonumber(y)) then understood = true end
        elseif tag == "N" or tag == "D" or tag == "GA" or tag == "NX" then
          understood = true
        end
      end
      if pendingGo and pendingGo.line == nil then pendingGo.line = true pendingGo.note = cleanNote(line) or pendingGo.note end
      if not understood then lastNote = cleanNote(line) or lastNote end
    elseif format == "RestedXP format" then
      local l = line:gsub("^%s+", "")
      name = name or l:match("^#name%s+[%d%.%-]*%s*(.+)$")
      local cmd, args = l:match("^%.(%a+)%s+(.*)$")
      if cmd == "accept" or cmd == "turnin" or cmd == "complete" then
        byId(cmd == "accept" and "pickup" or cmd == "turnin" and "turnin" or "do", args:match("^%-?(%d+)"))
        understood = true
      elseif cmd == "goto" then
        local zone, x, y = args:match("^([^,]+),%s*([%d%.]+)%s*,%s*([%d%.]+)")
        if zone then ctx.zone = zoneId(zone) or ctx.zone end
        understood = goTo(ctx.zone, tonumber(x), tonumber(y))
      elseif l:match("^#") or l == "step" or l == "" then
        understood = true
      else
        lastNote = cleanNote(l:gsub("^%.%a+%s*", "")) or lastNote
      end
    else
      local l = line:gsub("^%s*[%-%*%d%.%)]*%s*", "", 1)
      if l ~= "" then
        name = name or line:match("^%s*[Gg]uide:%s*(.+)$")
        ctx.zone = zoneIn(l) or ctx.zone
        local low = l:lower()
        local kind, at, after
        for _, v in ipairs(VERBS) do
          local s = low:find(v[1], 1, true)
          if s and (s == 1 or low:sub(s - 1, s - 1):match("[%s%p]")) and (not at or s < at) then kind, at, after = v[2], s, s + #v[1] end
        end
        local qid = tonumber(l:match("[Qq]uest%s*#?%s*(%d%d%d?%d?%d?)"))
        if kind then
          if qid and P().QuestName(qid) then quest(kind, qid) understood = true
          else
            local qn = nameInLine(l, l:sub(after))
            if qn then quest(kind, pickByName(qn, kind, ctx), qn) understood = true end
          end
        end
        local x, y = l:match("(%d%d?%.?%d*)%s*[, ]%s*(%d%d?%.?%d*)")
        if not understood and x and ctx.zone then
          lastNote = cleanNote((l:gsub("%(?%d%d?%.?%d*%s*[, ]%s*%d%d?%.?%d*%)?", ""))) or lastNote
          understood = goTo(ctx.zone, tonumber(x), tonumber(y))
        end
        if not understood then lastNote = cleanNote(l) or lastNote end
      end
    end
    if not understood and line:match("%S") then notes = notes + 1 end
  end
  flushGo()
  -- A hand-in with no "complete" before it: add one, so the arrow takes you to the objectives first.
  local didDo, out = {}, {}
  for _, s in ipairs(steps) do
    if s[1] == "do" then didDo[s[2]] = true
    elseif s[1] == "turnin" and not didDo[s[2]] and ctx.picked[s[2]] then
      out[#out + 1] = { "do", s[2], s[3] }
      kinds["do"] = kinds["do"] + 1
      didDo[s[2]] = true
    end
    out[#out + 1] = s
  end
  steps = out
  if #steps == 0 then return nil, "I couldn't find any quests or places in that text." end
  return {
    name = name and cleanNote(name) or nil, steps = steps, notes = notes, missing = missing, kinds = kinds,
    format = format, from = lo or 1, to = hi or lo or 1,
  }
end

---------------------------------------------------------------------------------------------
-- Saving, listing and following.
---------------------------------------------------------------------------------------------

local function routes()
  SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
  return SwiftLevelerDB.routes
end

function G.Save(g, name, source)
  name = name or g.name or ("Imported guide " .. date("%d %b %H:%M"))
  local key = "imp:" .. name
  routes()[key] = { name = name, imported = true, steps = g.steps, from = g.from, to = g.to, made = time(),
    format = g.format, source = source }
  return key, name
end

function G.List()
  local out = {}
  for key, r in pairs(routes()) do if r.imported then out[#out + 1] = { key = key, r = r } end end
  table.sort(out, function(a, b)
    if (a.r.from or 0) ~= (b.r.from or 0) then return (a.r.from or 0) < (b.r.from or 0) end
    return a.r.name < b.r.name
  end)
  return out
end

local function report(g, name)
  local k = g.kinds
  local lines = {
    ("Found %d steps in %s: %d pick up, %d complete, %d hand in, %d places to go."):format(#g.steps, g.format, k.pickup, k["do"], k.turnin, k.go),
    ("Levels %d to %d."):format(g.from, g.to),
  }
  if g.notes > 0 then lines[#lines + 1] = ("%d lines are tips or notes I can't follow (they're skipped)."):format(g.notes) end
  if #g.missing > 0 then
    local show = {}
    for i = 1, math.min(8, #g.missing) do show[i] = g.missing[i] end
    lines[#lines + 1] = ("%d quests I couldn't find, so they're left out: %s%s"):format(#g.missing, table.concat(show, ", "), #g.missing > 8 and ", ..." or "")
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "Quests your race or class can't take are passed over while you follow it."
  lines[#lines + 1] = ""
  lines[#lines + 1] = "Name of the guide (change it if you like):"
  lines[#lines + 1] = name
  return table.concat(lines, "\n")
end

-- A preview of what was understood, with the name; Import stores it and starts following it.
function G.Preview(text)
  local X = NS.Plus
  if #splitGuides(text) > 1 then
    local n = G.ImportText(text, "pasted")
    if n > 0 then msg(("Added %d guides. Find them under Guides, Imported guides."):format(n)) end
    if NS.Hub and NS.Hub.Refresh then NS.Hub.Refresh() end
    return n > 0
  end
  local g, err = G.Parse(text)
  if not g then msg(err) return false end
  local name = g.name or ("Imported guide " .. date("%d %b %H:%M"))
  C_Timer.After(0, function()
    X.TextDialog("import a guide: check", "Here's what I understood. Click Import to save it and start following it.", report(g, name), function(edited)
      local newName = cleanNote((edited or ""):match("[^\n]*$")) or name
      local key, saved = G.Save(g, newName, "pasted")
      msg(("Added the guide %s%s|r (%d steps). Following it now; it's under Guides, Imported guides."):format(GOLD, saved, #g.steps))
      NS.Core.SetRoute(key)
      if NS.Hub and NS.Hub.Refresh then NS.Hub.Refresh() end
    end)
  end)
  return true
end

-- The paste box.
function G.OpenImport()
  NS.Plus.TextDialog("import a guide",
    "Paste a leveling guide: Guidelime ([QA 123] [G 52,30 Durotar]), RestedXP-style text (.accept 123, .goto Durotar,52,30) or plain steps (\"Accept Quest Name\", \"Turn in Quest Name\"). It stays on your PC.",
    "", G.Preview)
end

-- Every guide in a text (one, or several in a pack file). Returns how many were saved.
function G.ImportText(text, source)
  local n = 0
  for i, part in ipairs(splitGuides(text)) do
    local g = G.Parse(part)
    if g then
      if not g.name and source then g.name = source:gsub("%.%w+$", "") .. (i > 1 and (" " .. i) or "") end
      G.Save(g, nil, source)
      n = n + 1
    end
  end
  return n
end

-- Guide files from the "Swift Leveler Guides" folder, wrapped into ImportedGuides.lua by
-- "Add my guides.bat". Each file is read once, and again whenever it changes.
local function sig(s)
  local h = #s
  for i = 1, #s, math.max(1, math.floor(#s / 400)) do h = (h * 31 + s:byte(i)) % 2147483647 end
  return h
end

function G.LoadFiles()
  local files = SwiftLevelerGuideFiles
  if type(files) ~= "table" or #files == 0 then return end
  if not questNames() then C_Timer.After(5, G.LoadFiles) return end
  SwiftLevelerDB.guideFiles = SwiftLevelerDB.guideFiles or {}
  local added = 0
  for _, f in ipairs(files) do
    if type(f) == "table" and type(f.text) == "string" and f.file then
      local s = sig(f.text)
      if SwiftLevelerDB.guideFiles[f.file] ~= s then
        added = added + G.ImportText(f.text, f.file)
        SwiftLevelerDB.guideFiles[f.file] = s
      end
    end
  end
  if added > 0 then msg(("Added %d guide(s) from your Swift Leveler Guides folder. Find them under Guides, Imported guides."):format(added)) end
end

-- The Guides page section.
function G.Into(items)
  local list = G.List()
  items[#items + 1] = { header = "Imported guides", right = GRAY .. "a second option next to ours|r" }
  local following = SwiftLevelerCharDB and SwiftLevelerCharDB.route and SwiftLevelerCharDB.route.key
  for _, e in ipairs(list) do
    local r = e.r
    items[#items + 1] = { text = r.name,
      right = (following == e.key) and (GREEN .. "following|r") or (GRAY .. ("%d steps  ·  %d-%d"):format(#r.steps, r.from or 0, r.to or 0) .. "|r"),
      tip = ("Imported from %s. Click to follow it step by step; quests your character can't take are passed over.\nShift-click to delete it."):format(r.format or "text"),
      onClick = function()
        if IsShiftKeyDown() then
          routes()[e.key] = nil
          if following == e.key then SwiftLevelerCharDB.route = nil NS.Core.Replan(true) end
          NS.Hub.Refresh()
          return
        end
        NS.Core.SetRoute(e.key)
        NS.Hub.Refresh()
      end }
  end
  items[#items + 1] = { text = GOLD .. "Import a guide|r", right = GRAY .. "paste text|r",
    tip = "Paste a guide from a website: Guidelime, RestedXP-style text or plain steps.",
    onClick = G.OpenImport }
  items[#items + 1] = { text = GRAY .. "Guide files: put .txt or .lua guides in the \"Swift Leveler Guides\" folder next to your Interface folder, run \"Add my guides\" in the Swift Leveler folder, then /reload.|r", small = true }
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() C_Timer.After(8, G.LoadFiles) end)

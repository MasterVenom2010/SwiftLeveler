-- Swift Leveler: settings profiles. Save your settings under a name, use one per character or
-- per class, and share a profile as a line of text with the parts you choose.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local PR = {}
NS.Profiles = PR

-- What a profile holds: the settings, not your guides, paths, alts or records.
local SKIP = { alts = true, transit = true, loc = true, questTimes = true, sharedTimes = true, recLog = true, routes = true,
  paths = true, profiles = true, runs = true, rareSeen = true, rareLoot = true, pawnScales = true, importedGuides = true,
  mapBounds = true, seenNews = true, gameBest = true, profileFor = true, mapDump = true, xpStats = true, seenNew = true,
  whatsNewSeen = true, setupDone = true }

local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end
local function store() SwiftLevelerDB.profiles = SwiftLevelerDB.profiles or {} return SwiftLevelerDB.profiles end
local function me()
  local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
  return (name or "?") .. "-" .. (realm or "")
end
local function myClass() return select(2, UnitClass("player")) or "?" end

local function snapshot()
  local p = {}
  for k, v in pairs(SwiftLevelerDB) do
    if not SKIP[k] and type(v) ~= "function" then p[k] = copy(v) end
  end
  return p
end

local function applyAll()
  if NS.Style and NS.Style.ApplyAccent then NS.Style.ApplyAccent() end
  if NS.UI.ApplySkin then pcall(NS.UI.ApplySkin) end
  if NS.UI.ApplyStyle then pcall(NS.UI.ApplyStyle) end
  if NS.UI.ApplyScale then pcall(NS.UI.ApplyScale) end
  if NS.Cards and NS.Cards.Restyle then pcall(NS.Cards.Restyle) end
  if NS.Settings and NS.Settings.Refresh then NS.Settings.Refresh() end
  NS.Core.Replan(true)
end

function PR.InUse() return SwiftLevelerCharDB.profile end
function PR.Names()
  local t = {}
  for name in pairs(store()) do t[#t + 1] = name end
  table.sort(t)
  return t
end
function PR.Save(name)
  store()[name] = snapshot()
  SwiftLevelerCharDB.profile = name
end
function PR.Use(name)
  local p = store()[name]
  if not p then return end
  -- keep what you have in the one you leave
  local cur = SwiftLevelerCharDB.profile
  if cur and store()[cur] and cur ~= name then store()[cur] = snapshot() end
  for k, v in pairs(p) do SwiftLevelerDB[k] = copy(v) end
  SwiftLevelerCharDB.profile = name
  applyAll()
  msg("Using the profile |cffffd100" .. name .. "|r.")
end
function PR.Copy(name, newName) store()[newName] = copy(store()[name]) end
function PR.Rename(name, newName)
  local s = store()
  s[newName], s[name] = s[name], nil
  if SwiftLevelerCharDB.profile == name then SwiftLevelerCharDB.profile = newName end
  local f = SwiftLevelerDB.profileFor
  if f then
    for _, map in pairs(f) do for k, v in pairs(map) do if v == name then map[k] = newName end end end
  end
end
function PR.Delete(name)
  store()[name] = nil
  if SwiftLevelerCharDB.profile == name then SwiftLevelerCharDB.profile = nil end
  local f = SwiftLevelerDB.profileFor
  if f then for _, map in pairs(f) do for k, v in pairs(map) do if v == name then map[k] = nil end end end end
end
function PR.NewFrom(name, fromDefaults)
  if fromDefaults then
    local p = {}
    for k, v in pairs(NS.Core.DEFAULTS or {}) do p[k] = copy(v) end
    store()[name] = p
  else
    store()[name] = snapshot()
  end
end

-- Who uses a profile: this character, or every character of this class.
function PR.SetFor(name, scope)
  SwiftLevelerDB.profileFor = SwiftLevelerDB.profileFor or { char = {}, class = {} }
  local f = SwiftLevelerDB.profileFor
  f.char, f.class = f.char or {}, f.class or {}
  if scope == "char" then f.char[me()] = name f.class[myClass()] = f.class[myClass()] == name and nil or f.class[myClass()]
  elseif scope == "class" then f.class[myClass()] = name f.char[me()] = nil
  else f.char[me()] = nil if f.class[myClass()] == name then f.class[myClass()] = nil end end
end
function PR.For()
  local f = SwiftLevelerDB.profileFor
  if not f then return end
  if f.char and f.char[me()] then return f.char[me()], "char" end
  if f.class and f.class[myClass()] then return f.class[myClass()], "class" end
end

---------------------------------------------------------------------------------------------
-- Sharing: a profile as one line of text, with the parts you tick.
---------------------------------------------------------------------------------------------
PR.CATEGORIES = {
  { "quests", "Quests" }, { "route", "Route" }, { "cards", "Card window" }, { "line", "Line & arrow" },
  { "screen", "Maps & markers" }, { "items", "Items & vendors" }, { "group", "Group & social" },
  { "classic", "Classic window" }, { "positions", "Window positions" },
}
local function categoryOf(key)
  if type(key) == "string" and (key:find("Pos$") or key == "settingsSize") then return "positions" end
  local L = NS.Settings and NS.Settings.Layout
  if not L then return nil end
  for pg, secs in pairs(L) do
    if pg ~= "basics" then
      for _, sec in ipairs(secs) do for _, k in ipairs(sec[2]) do if k == key then return pg end end end
    end
  end
end
PR.CategoryOf = categoryOf

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function b64enc(data)
  return ((data:gsub(".", function(x)
    local r, b = "", x:byte()
    for i = 8, 1, -1 do r = r .. (b % 2 ^ i - b % 2 ^ (i - 1) > 0 and "1" or "0") end
    return r
  end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
    if #x < 6 then return "" end
    local c = 0
    for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
    return B64:sub(c + 1, c + 1)
  end) .. ({ "", "==", "=" })[#data % 3 + 1])
end
local function b64dec(data)
  data = data:gsub("[^" .. B64 .. "=]", "")
  return (data:gsub(".", function(x)
    if x == "=" then return "" end
    local r, f = "", (B64:find(x, 1, true) - 1)
    for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
    return r
  end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
    if #x ~= 8 then return "" end
    local c = 0
    for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
    return string.char(c)
  end))
end
local function esc(s) return (tostring(s):gsub("[%%;=,]", function(c) return ("%%%02X"):format(c:byte()) end)) end
local function unesc(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end

local function encodeValue(v)
  local t = type(v)
  if t == "boolean" then return "b" .. (v and "1" or "0") end
  if t == "number" then return "n" .. tostring(v) end
  if t == "string" then return "s" .. esc(v) end
  if t == "table" then
    local parts = {}
    for i = 1, #v do
      if type(v[i]) == "number" then parts[#parts + 1] = tostring(v[i])
      elseif type(v[i]) == "string" then parts[#parts + 1] = "s" .. esc(v[i]) end
    end
    if #parts == #v and #v > 0 then return "t" .. table.concat(parts, ",") end
  end
end
local function decodeValue(s)
  local t, rest = s:sub(1, 1), s:sub(2)
  if t == "b" then return rest == "1" end
  if t == "n" then return tonumber(rest) end
  if t == "s" then return unesc(rest) end
  if t == "t" then
    local out = {}
    for part in rest:gmatch("[^,]+") do
      if part:sub(1, 1) == "s" then out[#out + 1] = unesc(part:sub(2)) else out[#out + 1] = tonumber(part) end
    end
    return out
  end
end

-- settings: a table of settings (nil: the ones in use); cats: { [category] = true }
function PR.Export(settings, cats)
  settings = settings or snapshot()
  local parts = { "SL1" }
  local keys = {}
  for k in pairs(settings) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local c = categoryOf(k)
    if c and cats[c] then
      local ev = encodeValue(settings[k])
      if ev then parts[#parts + 1] = esc(k) .. "=" .. ev end
    end
  end
  return "!SwiftLeveler:" .. b64enc(table.concat(parts, ";"))
end

-- -> { [key] = value }, { [category] = count } or nil, error
function PR.Import(text)
  text = (text or ""):gsub("%s", "")
  local body = text:match("^!SwiftLeveler:(.+)$")
  if not body then return nil, "That isn't a Swift Leveler profile (it starts with !SwiftLeveler:)." end
  local raw = b64dec(body)
  if raw:sub(1, 4) ~= "SL1;" and raw ~= "SL1" then return nil, "That text is cut short or from a newer Swift Leveler." end
  local out, cats = {}, {}
  for pair in raw:gmatch("[^;]+") do
    local k, v = pair:match("^([^=]+)=(.+)$")
    if k then
      k = unesc(k)
      local c = categoryOf(k)
      local val = decodeValue(v)
      if c and val ~= nil then out[k] = val cats[c] = (cats[c] or 0) + 1 end
    end
  end
  if not next(out) then return nil, "There were no settings in that text." end
  return out, cats
end

local lastImport
function PR.ApplyImport(values, cats)
  local before = {}
  for k, v in pairs(values) do
    if cats[categoryOf(k)] then before[k] = copy(SwiftLevelerDB[k]) if before[k] == nil then before[k] = false end SwiftLevelerDB[k] = copy(v) end
  end
  lastImport = before
  applyAll()
end
function PR.UndoImport()
  if not lastImport then return end
  for k, v in pairs(lastImport) do if v == false and type(SwiftLevelerDB[k]) ~= "boolean" then SwiftLevelerDB[k] = nil else SwiftLevelerDB[k] = v end end
  lastImport = nil
  applyAll()
end
function PR.CanUndoImport() return lastImport ~= nil end

---------------------------------------------------------------------------------------------
-- The Profiles page in Settings
---------------------------------------------------------------------------------------------
local function buildPage(parent)
  local St = NS.Style
  local f = CreateFrame("Frame", nil, parent)
  local selected
  local cards = {}
  local exportCats = {}
  for _, c in ipairs(PR.CATEGORIES) do exportCats[c[1]] = c[1] ~= "positions" end

  local function head(text)
    local h = St.Font(f, 11, St.GOLD, "LEFT", "GameFontNormalSmall")
    h:SetText(text:upper())
    return h
  end
  local h1 = head("Your profiles")
  local note1 = St.Font(f, 11, St.FAINT)
  note1:SetWordWrap(true)

  -- actions for the selected profile
  local actions = CreateFrame("Frame", nil, f)
  actions:SetHeight(28)
  local useB = St.Button(actions, "Use", 70, 26, "primary")
  local copyB = St.Button(actions, "Copy", 70, 26, "ghost")
  local renB = St.Button(actions, "Rename", 80, 26, "ghost")
  local delB = St.Button(actions, "Delete", 74, 26, "ghost")
  delB.text:SetTextColor(1, 0.5, 0.45)
  useB:SetPoint("LEFT", 0, 0)
  copyB:SetPoint("LEFT", useB, "RIGHT", 6, 0)
  renB:SetPoint("LEFT", copyB, "RIGHT", 6, 0)
  delB:SetPoint("LEFT", renB, "RIGHT", 6, 0)
  local forLabel = St.Font(actions, 11, St.DIM)
  forLabel:SetText("Use for")
  local forDrop
  local h2 = head("Share")
  local note2 = St.Font(f, 11, St.FAINT)
  note2:SetWordWrap(true)
  note2:SetText("Tick what to include, then Export: copy the text and paste it anywhere. To use someone's, paste it below and press Read.")
  local chips = {}
  for i, c in ipairs(PR.CATEGORIES) do
    local b = St.Button(f, c[2], 128, 24, "ghost")
    b.cat = c[1]
    b.check = St.Icon(b, "check", 11, St.GOLD)
    b.check:SetPoint("LEFT", 10, 0)
    b.text:ClearAllPoints() b.text:SetPoint("LEFT", 26, 0)
    b:SetScript("OnClick", function(self) exportCats[self.cat] = not exportCats[self.cat] self.check:SetShown(exportCats[self.cat]) end)
    b.check:SetShown(exportCats[c[1]])
    chips[i] = b
  end
  local exportB = St.Button(f, "Export", 100, 26, "primary")
  local box = St.TextBox(f, 400, 70)
  local readB = St.Button(f, "Read", 80, 26, "ghost")
  local found = St.Font(f, 11, St.DIM)
  found:SetWordWrap(true)
  local applyB = St.Button(f, "Use these settings", 150, 26, "primary")
  local saveNewB = St.Button(f, "Save as new profile", 150, 26, "ghost")
  local undoB = St.Button(f, "Undo", 70, 26, "ghost")
  local pending, pendingCats

  local function refresh() if NS.Settings and NS.Settings.Relayout then NS.Settings.Relayout() end end

  exportB:SetScript("OnClick", function()
    local src = selected and store()[selected] or nil
    box.edit:SetText(PR.Export(src, exportCats))
    box.edit:SetFocus()
    box.edit:HighlightText()
  end)
  readB:SetScript("OnClick", function()
    local values, cats = PR.Import(box.edit:GetText())
    if not values then pending = nil found:SetText("|cffff7766" .. tostring(cats) .. "|r") refresh() return end
    pending, pendingCats = values, cats
    local parts = {}
    for _, c in ipairs(PR.CATEGORIES) do
      if cats[c[1]] then
        local changes = 0
        for k, v in pairs(values) do
          if categoryOf(k) == c[1] then
            local cur = SwiftLevelerDB[k]
            if type(v) == "table" or cur ~= v then changes = changes + 1 end
          end
        end
        parts[#parts + 1] = ("%s: %d setting%s, %d different from yours"):format(c[2], cats[c[1]], cats[c[1]] == 1 and "" or "s", changes)
      end
    end
    found:SetText(table.concat(parts, "\n"))
    refresh()
  end)
  applyB:SetScript("OnClick", function()
    if not pending then return end
    PR.ApplyImport(pending, pendingCats)
    found:SetText("Done. Undo puts your own settings back.")
    pending = nil
    refresh()
  end)
  saveNewB:SetScript("OnClick", function()
    if not pending then return end
    St.Prompt("New profile", "A name for the shared settings:", "Shared", function(name)
      local p = snapshot()
      for k, v in pairs(pending) do p[k] = copy(v) end
      store()[name] = p
      selected = name
      found:SetText("Saved as " .. name .. ". Pick it above and press Use to switch to it.")
      pending = nil
      refresh()
    end)
  end)
  undoB:SetScript("OnClick", function() PR.UndoImport() found:SetText("Your own settings are back.") refresh() end)

  useB:SetScript("OnClick", function() if selected then PR.Use(selected) refresh() end end)
  copyB:SetScript("OnClick", function()
    if not selected then return end
    St.Prompt("Copy profile", "A name for the copy:", selected .. " copy", function(name) PR.Copy(selected, name) selected = name refresh() end)
  end)
  renB:SetScript("OnClick", function()
    if not selected then return end
    St.Prompt("Rename profile", "A new name:", selected, function(name) PR.Rename(selected, name) selected = name refresh() end)
  end)
  delB:SetScript("OnClick", function()
    if not selected then return end
    St.Confirm("Delete profile", ("Delete the profile %s? Your settings in use stay as they are."):format(selected), "Delete", function()
      PR.Delete(selected) selected = nil refresh()
    end, true)
  end)

  local function card(i)
    local c = cards[i]
    if c then return c end
    c = CreateFrame("Button", nil, f)
    c:SetSize(170, 64)
    c.edge = St.Rounded(c, 10, { 1, 1, 1, 0.08 })
    c.inner = St.Rounded(c, 9, St.CARD, "BACKGROUND", 2, 1)
    c.icon = St.Icon(c, "share", 14, St.DIM)
    c.icon:SetPoint("TOPLEFT", 12, -12)
    c.name = St.Font(c, 13, { 1, 1, 1 })
    c.name:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
    c.name:SetPoint("RIGHT", -10, 0)
    c.name:SetWordWrap(false)
    c.sub = St.Font(c, 10, St.FAINT)
    c.sub:SetPoint("BOTTOMLEFT", 12, 10)
    c.badge = St.Badge(c, "In use", St.GREEN)
    c.badge:SetPoint("BOTTOMRIGHT", -10, 9)
    c:SetScript("OnClick", function(self)
      if self.isNew then
        St.Prompt("New profile", "A name for it. It starts from the settings you have now.", "My settings", function(name)
          PR.NewFrom(name, false) selected = name refresh()
        end)
      else selected = self.pname refresh() end
    end)
    cards[i] = c
    return c
  end

  function f:Layout(width)
    width = width or 500
    local y = 0
    local function at(w, h, x) w:ClearAllPoints() w:SetPoint("TOPLEFT", f, "TOPLEFT", x or 0, -y) w:Show() y = y + (h or w:GetHeight()) end
    at(h1, 18) y = y + 4
    local inUse = PR.InUse()
    local forName, forScope = PR.For()
    note1:SetWidth(width)
    note1:SetText(inUse and ("This character uses |cffffffff%s|r%s."):format(inUse, forName == inUse and (forScope == "class" and ", like every " .. (UnitClass("player") or "character") .. " of yours" or ", picked for this character") or "")
      or "No profile in use: your settings are your own. Save them as a profile to switch back to them later.")
    at(note1, note1:GetStringHeight() + 8)
    local names = PR.Names()
    local perRow = math.max(1, math.floor((width + 8) / 178))
    for i = 1, #names + 1 do
      local c = card(i)
      local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", f, "TOPLEFT", col * 178, -(y + row * 72))
      c:Show()
      if i <= #names then
        local n = names[i]
        c.isNew, c.pname = false, n
        c.name:SetText(n)
        c.icon:SetTexture(St.IconPath("share"))
        local count = 0
        for _ in pairs(store()[n] or {}) do count = count + 1 end
        c.sub:SetText(("%d settings"):format(count))
        c.badge:SetShown(n == inUse)
        local on = n == selected
        c.edge:SetColor(on and St.GOLD[1] or 1, on and St.GOLD[2] or 1, on and St.GOLD[3] or 1, on and 1 or 0.08)
      else
        c.isNew, c.pname = true, nil
        c.name:SetText("New profile")
        c.icon:SetTexture(St.IconPath("plus"))
        c.sub:SetText("from your settings")
        c.badge:Hide()
        c.edge:SetColor(1, 1, 1, 0.08)
      end
    end
    for i = #names + 2, #cards do cards[i]:Hide() end
    y = y + math.ceil((#names + 1) / perRow) * 72 + 4
    actions:SetShown(selected ~= nil)
    if selected then
      at(actions, 28)
      if not forDrop then
        forDrop = St.Dropdown(actions, { { "none", "Nobody in particular" }, { "char", "This character" }, { "class", "Every " .. (UnitClass("player") or "character") } },
          function() local n, sc = PR.For() return n == selected and sc or "none" end,
          function(v) PR.SetFor(selected, v) refresh() end, 170)
        forDrop:SetPoint("RIGHT", actions, "RIGHT", 0, 0)
        forLabel:SetPoint("RIGHT", forDrop, "LEFT", -8, 0)
      end
      actions:SetWidth(width)
      forDrop:Sync()
      y = y + 14
    end
    y = y + 10
    at(h2, 18) y = y + 4
    note2:SetWidth(width)
    at(note2, note2:GetStringHeight() + 8)
    local perChip = math.max(1, math.floor((width + 6) / 134))
    for i, b in ipairs(chips) do
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", f, "TOPLEFT", ((i - 1) % perChip) * 134, -(y + math.floor((i - 1) / perChip) * 30))
      b:Show()
    end
    y = y + math.ceil(#chips / perChip) * 30 + 4
    exportB:SetLabel(selected and ("Export " .. selected) or "Export my settings")
    exportB:SetWidth(selected and 170 or 150)
    at(exportB, 32)
    box:SetWidth(width)
    box.edit:SetWidth(width - 40)
    at(box, 76)
    at(readB, 32)
    if (found:GetText() or "") ~= "" then
      found:SetWidth(width)
      at(found, found:GetStringHeight() + 8)
    else found:Hide() end
    applyB:SetShown(pending ~= nil) saveNewB:SetShown(pending ~= nil)
    if pending then
      applyB:ClearAllPoints() applyB:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
      saveNewB:ClearAllPoints() saveNewB:SetPoint("LEFT", applyB, "RIGHT", 8, 0)
      y = y + 32
    end
    undoB:SetShown(PR.CanUndoImport())
    if PR.CanUndoImport() then at(undoB, 32) end
    f:SetHeight(y + 8)
    return y + 8
  end
  return f
end

-- A profile picked for this character or class is used at login.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if NS.Settings then
    NS.Settings.CustomPages = NS.Settings.CustomPages or {}
    NS.Settings.CustomPages.profiles = buildPage
  end
  local name = PR.For()
  if name and store()[name] and SwiftLevelerCharDB.profile ~= name then
    C_Timer.After(2, function() PR.Use(name) end)
  end
end)

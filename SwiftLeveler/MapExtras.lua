-- Swift Leveler: more on the maps. Quest givers and turn-ins, flight masters, inns, dungeon
-- entrances, rares and treasure on the world map and minimap, plus coordinates and the zone's
-- level range on the world map.

local ADDON, NS = ...
local X = {}
NS.MapExtras = X

local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local ICONS = {
  pickup = { "Interface\\GossipFrame\\AvailableQuestIcon", { 1, 1, 1 }, 16 },
  turnin = { "Interface\\GossipFrame\\ActiveQuestIcon", { 1, 1, 1 }, 16 },
  flight = { "Interface\\Minimap\\Tracking\\FlightMaster", { 1, 1, 1 }, 16 },
  inn = { "Interface\\Minimap\\Tracking\\Innkeeper", { 1, 1, 1 }, 16 },
  bank = { "Interface\\Minimap\\Tracking\\Banker", { 1, 1, 1 }, 15 },
  auction = { "Interface\\Minimap\\Tracking\\Auctioneer", { 1, 1, 1 }, 15 },
  mail = { "Interface\\Minimap\\Tracking\\Mailbox", { 1, 1, 1 }, 14 },
  dungeon = { MEDIA .. "target", { 0.8, 0.55, 1 }, 18 },
  rare = { MEDIA .. "kill", { 1, 0.6, 0.2 }, 18 },
  treasure = { MEDIA .. "loot", { 1, 0.85, 0.3 }, 16 },
}

local function on(k, default)
  local v = SwiftLevelerDB[k]
  if v == nil then return default end
  return v ~= false
end

---------------------------------------------------------------------------------------------
-- What to show on a map: {kind, pt, label}
---------------------------------------------------------------------------------------------

local cache = { map = nil, time = 0, list = nil }

local function collect(mapID)
  local P, E = NS.Planner, NS.Extras
  local st = NS.Core.state
  local out = {}
  if on("questMarkers", true) then
    for _, q in ipairs(P.PickupsOnMap(st, mapID)) do
      out[#out + 1] = { kind = "pickup", pt = q.pt, label = ("[%d] %s"):format(q.lvl or 0, P.QuestName(q.id) or "Quest"), worthy = st.worthy and st.worthy[q.id] }
    end
    for id, entry in pairs(st.log or {}) do
      if entry.complete then
        for _, p in ipairs(P.finisherPoints(id)) do
          if p.pt.m == mapID then out[#out + 1] = { kind = "turnin", pt = p.pt, label = "Turn in: " .. (entry.title or P.QuestName(id) or "") } break end
        end
      end
    end
  end
  if on("mapServices", false) then
    local function addNpcs(list, kind)
      for _, id in ipairs(list or {}) do
        for _, p in ipairs(P.npcPoints(id)) do
          if p.pt.m == mapID then out[#out + 1] = { kind = kind, pt = p.pt, label = p.label } break end
        end
      end
    end
    addNpcs(E.flightMasters, "flight")
    addNpcs(E.inns, "inn")
    local X2 = NS.Plus
    if X2 then
      addNpcs(X2.banks, "bank")
      addNpcs(X2.auctions, "auction")
      for _, id in ipairs(X2.mailboxes or {}) do
        for _, p in ipairs(P.objectPoints(id)) do
          if p.pt.m == mapID then out[#out + 1] = { kind = "mail", pt = p.pt, label = "Mailbox" } end
        end
      end
    end
    for _, d in ipairs(P.BuildDungeons() or {}) do
      for _, ent in ipairs(d.entrances) do
        if ent.pt.m == mapID then out[#out + 1] = { kind = "dungeon", pt = ent.pt, label = d.name } end
      end
    end
  end
  if on("mapRares", false) and P.rares then
    local lvl = st.level or 1
    for _, r in ipairs(P.rares) do
      if r.maxLevel >= lvl - 6 and r.minLevel <= lvl + 8 then
        for _, p in ipairs(P.npcPoints(r.id)) do
          if p.pt.m == mapID then
            local seen = SwiftLevelerDB.rareSeen and SwiftLevelerDB.rareSeen[r.id]
            out[#out + 1] = { kind = "rare", pt = p.pt, label = ("%s (%d)%s"):format(r.name, r.maxLevel, seen and ("  seen " .. NS.MapExtras.Ago(seen)) or "") }
          end
        end
      end
    end
  end
  if on("mapTreasure", false) and P.treasure then
    for _, id in ipairs(P.treasure) do
      for _, p in ipairs(P.objectPoints(id)) do
        if p.pt.m == mapID then out[#out + 1] = { kind = "treasure", pt = p.pt, label = p.label } end
      end
    end
  end
  return out
end

local function listFor(mapID)
  if cache.map ~= mapID or GetTime() - cache.time > 5 then
    cache.map, cache.time = mapID, GetTime()
    local ok, list = pcall(collect, mapID)
    cache.list = ok and list or {}
  end
  return cache.list
end

function X.Invalidate() cache.map = nil end

function X.Ago(t)
  local s = time() - t
  if s < 3600 then return ("%dm ago"):format(math.max(1, math.floor(s / 60))) end
  if s < 86400 then return ("%dh ago"):format(math.floor(s / 3600)) end
  return ("%dd ago"):format(math.floor(s / 86400))
end

---------------------------------------------------------------------------------------------
-- Pins
---------------------------------------------------------------------------------------------

local function makePin(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(16, 16)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetAllPoints()
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.label or "", 1, 1, 1)
    GameTooltip:AddLine("Swift Leveler. Click: take me there.", 0.4, 0.8, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", GameTooltip_Hide)
  f:SetScript("OnClick", function(self) if self.pt then NS.Core.GoToPoint(self.pt, self.label) end end)
  return f
end

local function style(f, item)
  local ic = ICONS[item.kind]
  f.icon:SetTexture(ic[1])
  f.icon:SetVertexColor(ic[2][1], ic[2][2], ic[2][3], (item.kind == "pickup" and not item.worthy) and 0.55 or 1)
  f.label, f.pt = item.label, item.pt
end

-- World map
local worldPins, coordText = {}, nil

local function updateWorld()
  local canvas = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if not canvas or not WorldMapFrame:IsShown() then
    for _, p in ipairs(worldPins) do p:Hide() end
    return
  end
  local mapID = WorldMapFrame:GetMapID()
  local list = mapID and listFor(mapID) or {}
  local w, h = canvas:GetWidth(), canvas:GetHeight()
  local scale = 1 / math.max(0.02, canvas:GetEffectiveScale() / UIParent:GetEffectiveScale())
  local n = 0
  for _, item in ipairs(list) do
    if n >= 250 then break end
    n = n + 1
    local f = worldPins[n]
    if not f then f = makePin(canvas) worldPins[n] = f end
    f:SetParent(canvas)
    f:SetFrameLevel((NS.MapPins and NS.MapPins.TopLevel) and (NS.MapPins.TopLevel(canvas) - 2) or (canvas:GetFrameLevel() + 2000))
    style(f, item)
    f:SetScale(math.min(50, scale))
    f:SetSize(ICONS[item.kind][3], ICONS[item.kind][3])
    f:ClearAllPoints()
    f:SetPoint("CENTER", canvas, "TOPLEFT", item.pt.mx * w / f:GetScale(), -item.pt.my * h / f:GetScale())
    f:Show()
  end
  for i = n + 1, #worldPins do worldPins[i]:Hide() end
end

local function updateCoords()
  if not WorldMapFrame or not WorldMapFrame:IsShown() or not on("mapCoords", true) then
    if coordText then coordText:Hide() end
    return
  end
  if not coordText then
    local holder = CreateFrame("Frame", nil, WorldMapFrame)
    holder:SetFrameStrata("HIGH")
    holder:SetAllPoints(WorldMapFrame)
    coordText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    coordText:SetPoint("BOTTOM", WorldMapFrame.ScrollContainer or WorldMapFrame, "BOTTOM", 0, 6)
    coordText:SetShadowOffset(1, -1)
    coordText.holder = holder
  end
  local mapID = WorldMapFrame:GetMapID()
  local parts = {}
  local levels = mapID and NS.Planner.ZoneLevels(mapID)
  if levels then parts[#parts + 1] = ("Levels |cffffffff%d-%d|r"):format(levels[1], levels[2]) end
  local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
  if pos then
    local x, y = pos:GetXY()
    if x and x > 0 then parts[#parts + 1] = ("You |cffffffff%.1f, %.1f|r"):format(x * 100, y * 100) end
  end
  local sc = WorldMapFrame.ScrollContainer
  if sc and sc.GetNormalizedCursorPosition and sc:IsMouseOver() then
    local cx, cy = sc:GetNormalizedCursorPosition()
    if cx and cx >= 0 and cx <= 1 then parts[#parts + 1] = ("Cursor |cffffffff%.1f, %.1f|r"):format(cx * 100, cy * 100) end
  end
  coordText:SetText(table.concat(parts, "     "))
  coordText.holder:Show()
  coordText:Show()
end

-- Minimap: pins within range.
local miniPins = {}
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local function updateMini()
  if not Minimap or not Minimap:IsVisible() or not on("miniMarkers", false) then
    for _, p in ipairs(miniPins) do p:Hide() end
    return
  end
  local mapID = C_Map.GetBestMapForUnit("player")
  local list = mapID and listFor(mapID) or {}
  local here = NS.Core.state.pos
  if not here then for _, p in ipairs(miniPins) do p:Hide() end return end
  local zoom = Minimap:GetZoom() or 0
  local yards = ((IsIndoors and IsIndoors()) and INDOOR or OUTDOOR)[zoom] or 466
  local half = Minimap:GetWidth() / 2
  local scale = half / (yards / 2)
  local rotate = GetCVar("rotateMinimap") == "1"
  local facing = GetPlayerFacing and GetPlayerFacing() or 0
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local n = 0
  for _, item in ipairs(list) do
    if n >= 40 then break end
    local dx, dy = NS.UI.Offset(item.pt)
    if dx then
      local x, y = dx * scale, -dy * scale
      if rotate then
        local c, s = math.cos(-facing), math.sin(-facing)
        x, y = x * c - y * s, x * s + y * c
      end
      local inside = square and math.max(math.abs(x), math.abs(y)) < half - 8 or (x * x + y * y) < (half - 8) ^ 2
      if inside then
        n = n + 1
        local f = miniPins[n]
        if not f then f = makePin(Minimap) miniPins[n] = f end
        f:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        style(f, item)
        f:SetSize(12, 12)
        f:ClearAllPoints()
        f:SetPoint("CENTER", Minimap, "CENTER", x, y)
        f:Show()
      end
    end
  end
  for i = n + 1, #miniPins do miniPins[i]:Hide() end
end

---------------------------------------------------------------------------------------------
-- Unexplored areas. With Leatrix Maps installed, its own reveal is switched on. Without it,
-- every area any of your characters has explored is remembered (from the game's own map
-- pieces) and drawn faintly on the maps of characters who haven't been there yet.
---------------------------------------------------------------------------------------------

local function leatrix()
  local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return isLoaded and isLoaded("Leatrix_Maps") and type(LeaMapsDB) == "table"
end

function X.ApplyReveal(changed)
  if leatrix() then
    local want = SwiftLevelerDB.revealMap and "On" or "Off"
    if LeaMapsDB["RevealMap"] ~= want then
      LeaMapsDB["RevealMap"] = want
      if changed then NS.Core.msg("Leatrix Maps will " .. (want == "On" and "show" or "hide") .. " unexplored areas after a |cffffd100/reload|r.") end
    end
  elseif changed then
    NS.Core.msg(SwiftLevelerDB.revealMap and "Showing areas your other characters have explored. Each character you explore with adds more." or "Unexplored areas hidden again.")
  end
end

local function recordExplored(mapID)
  if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then return end
  local list = C_MapExplorationInfo.GetExploredMapTextures(mapID)
  if type(list) ~= "table" or #list == 0 then return end
  SwiftLevelerDB.overlays = SwiftLevelerDB.overlays or {}
  local store = SwiftLevelerDB.overlays[mapID] or {}
  SwiftLevelerDB.overlays[mapID] = store
  for _, t in ipairs(list) do
    if t.fileDataIDs and #t.fileDataIDs > 0 then
      local key = ("%d:%d:%d:%d"):format(t.textureWidth, t.textureHeight, t.offsetX, t.offsetY)
      if not store[key] then store[key] = { t.textureWidth, t.textureHeight, t.offsetX, t.offsetY, { unpack(t.fileDataIDs) } } end
    end
  end
end

local revealTex = {}
local function drawReveal(mapID, canvas)
  for _, t in ipairs(revealTex) do t:Hide() end
  if not SwiftLevelerDB.revealMap or leatrix() then return end
  local store = SwiftLevelerDB.overlays and SwiftLevelerDB.overlays[mapID]
  if not store then return end
  local mine = {}
  for _, t in ipairs(C_MapExplorationInfo.GetExploredMapTextures(mapID) or {}) do
    mine[("%d:%d:%d:%d"):format(t.textureWidth, t.textureHeight, t.offsetX, t.offsetY)] = true
  end
  local scale = canvas:GetWidth() / 1002
  local n = 0
  for key, o in pairs(store) do
    if not mine[key] then
      local w, h, ox, oy, ids = o[1], o[2], o[3], o[4], o[5]
      local cols = math.ceil(w / 256)
      local rows = math.ceil(h / 256)
      for r = 0, rows - 1 do
        for c = 0, cols - 1 do
          local id = ids[r * cols + c + 1]
          if id then
            n = n + 1
            local tex = revealTex[n]
            if not tex then tex = canvas:CreateTexture(nil, "BACKGROUND", nil, 7) revealTex[n] = tex end
            tex:SetParent(canvas)
            local tw, th = math.min(256, w - c * 256), math.min(256, h - r * 256)
            tex:SetTexture(id)
            tex:SetTexCoord(0, tw / 256, 0, th / 256)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", canvas, "TOPLEFT", (ox + c * 256) * scale, -(oy + r * 256) * scale)
            tex:SetSize(tw * scale, th * scale)
            tex:SetVertexColor(0.65, 0.65, 0.7, 0.85)
            tex:Show()
          end
        end
      end
    end
  end
end

local lastRevealMap
local function updateReveal()
  local canvas = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if not canvas or not WorldMapFrame:IsShown() then lastRevealMap = nil return end
  local mapID = WorldMapFrame:GetMapID()
  if mapID == lastRevealMap then return end
  lastRevealMap = mapID
  pcall(recordExplored, mapID)
  pcall(drawReveal, mapID, canvas)
end

function X.Init()
  local t, tw = 0, 0
  local ticker = CreateFrame("Frame")
  ticker:SetScript("OnUpdate", NS.Guard("map extras", function(_, e)
    t, tw = t + e, tw + e
    if t >= 0.1 then t = 0 pcall(updateMini) pcall(updateCoords) end
    if tw >= 0.5 then tw = 0 pcall(updateWorld) pcall(updateReveal) end
  end, 1.5))
  -- Remember what this character has explored in its current zone.
  C_Timer.After(20, function()
    local m = C_Map.GetBestMapForUnit("player")
    if m then pcall(recordExplored, m) end
  end)
  pcall(X.ApplyReveal, false)
end

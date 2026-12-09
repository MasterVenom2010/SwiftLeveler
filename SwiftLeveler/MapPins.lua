-- Swift Leveler: your next stop on the world map (with a dotted path from you) and on
-- the minimap (a pin that sticks to the edge and points the way when the stop is far off).

local ADDON, NS = ...
local MP = {}
NS.MapPins = MP

local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local GOLD = { 1, 0.82, 0.2 }
local GREEN = { 0.3, 1, 0.45 }

---------------------------------------------------------------------------------------------
-- World map
---------------------------------------------------------------------------------------------

local mapPin, pathDots, mapArea = nil, {}, nil
local heatDots = {}

-- OpenMap stitches every zone into one world map. Its canvas still belongs to one zone map,
-- but the view reaches past it, so points are placed through OpenMap's own API (stitched
-- world <-> zone map) and may lie outside 0..1 of the map underneath.
local function stitched()
  local OM = OpenMapAPI
  if not (OM and OM.IsStitched) then return false end
  local ok, on = pcall(OM.IsStitched)
  return ok and on
end

-- A point as zone-map coordinates on homeMap (from its world position when needed).
local function onMap(pt, homeMap)
  if pt.m == homeMap and pt.mx then return pt.mx, pt.my end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, pt.c, CreateVector2D(pt.x, pt.y), homeMap)
  if not ok or not pos then return nil end
  return pos:GetXY()
end

local function mapPosFor(pt, mapID, home)
  if stitched() then
    local OM = OpenMapAPI
    local hm = home or pt.m
    local zx, zy
    if hm and hm > 0 then zx, zy = onMap(pt, hm) end
    if zx then
      local ok, u, v = pcall(OM.WorldFromMap, hm, zx, zy)
      if ok and u then
        local ok2, x, y = pcall(OM.MapFromWorld, mapID, u, v)
        if ok2 and x and x > -2 and x < 3 and y > -2 and y < 3 then return x, y end
      end
    end
  end
  if pt.m == mapID then return pt.mx, pt.my end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, pt.c, CreateVector2D(pt.x, pt.y), mapID)
  if not ok or not pos then return nil end
  local x, y = pos:GetXY()
  if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
  return x, y
end

-- Above OpenMap's stitched art, which sits on the canvas at high frame levels.
local function topLevel(canvas)
  local lvl = canvas:GetFrameLevel() + 2100
  local OM = OpenMapAPI
  if OM and OM.ArtTopLevel then
    local ok, art = pcall(OM.ArtTopLevel)
    if ok and type(art) == "number" then lvl = math.max(lvl, art + 20) end
  end
  return math.min(lvl, 9000)
end

MP.TopLevel = topLevel

-- Dots and the area shading live on their own frame so they can sit above the art too.
local overlay
local function overlayOn(canvas)
  if not overlay then overlay = CreateFrame("Frame", nil, canvas) end
  overlay:SetParent(canvas)
  overlay:ClearAllPoints()
  overlay:SetAllPoints(canvas)
  overlay:SetFrameLevel(topLevel(canvas) - 1)
  overlay:Show()
  return overlay
end

local function makeMapPin(canvas)
  local f = CreateFrame("Frame", nil, canvas)
  f:SetSize(34, 34)
  local glow = f:CreateTexture(nil, "BACKGROUND")
  glow:SetTexture(MEDIA .. "glow")
  glow:SetPoint("CENTER")
  glow:SetSize(80, 80)
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
  local rays = f:CreateTexture(nil, "BORDER")
  rays:SetTexture(MEDIA .. "rays")
  rays:SetPoint("CENTER")
  rays:SetSize(76, 76)
  rays:SetBlendMode("ADD")
  rays:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(MEDIA .. "target")
  icon:SetAllPoints()
  icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
  local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("TOP", f, "BOTTOM", 0, -2)
  label:SetShadowOffset(1, -1)
  f.label = label

  local spin = rays:CreateAnimationGroup()
  local rot = spin:CreateAnimation("Rotation")
  rot:SetDegrees(-360) rot:SetDuration(5)
  spin:SetLooping("REPEAT") spin:Play()
  local pulse = glow:CreateAnimationGroup()
  local a = pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(0.5) a:SetToAlpha(1) a:SetDuration(0.6)
  pulse:SetLooping("BOUNCE") pulse:Play()
  return f
end

local function pathDot(canvas, i)
  local d = pathDots[i]
  if not d then
    d = overlayOn(canvas):CreateTexture(nil, "OVERLAY")
    d:SetTexture(MEDIA .. "glow")
    d:SetBlendMode("ADD")
    d:SetSize(14, 14)
    d:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    pathDots[i] = d
  end
  return d
end

-- Spots picked from the quest tracker: a big red "Go here" pin on the nearest one and a solid
-- red dot (with a dark edge, readable on any map art) on every other spot for it. Shown for a
-- few minutes or until another is picked; the map pins setting doesn't hide it.
local spots, spotDots, spotPin = nil, {}, nil
function MP.ShowSpots(points, label, best)
  spots = { pts = points or {}, label = label, best = best, untilT = GetTime() + 240 }
end
function MP.ClearSpots() spots = nil end

local RED = { 1, 0.22, 0.18 }

local function makeSpotPin(canvas)
  local f = CreateFrame("Frame", nil, canvas)
  f:SetSize(40, 40)
  local ring = f:CreateTexture(nil, "BACKGROUND")
  ring:SetTexture(MEDIA .. "glow")
  ring:SetPoint("CENTER")
  ring:SetSize(96, 96)
  ring:SetVertexColor(RED[1], RED[2], RED[3], 0.9)
  local edge = f:CreateTexture(nil, "BORDER")
  edge:SetTexture(MEDIA .. "target")
  edge:SetPoint("CENTER")
  edge:SetSize(46, 46)
  edge:SetVertexColor(0, 0, 0, 0.9)
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(MEDIA .. "target")
  icon:SetPoint("CENTER")
  icon:SetSize(40, 40)
  icon:SetVertexColor(RED[1], RED[2], RED[3])
  local center = f:CreateTexture(nil, "OVERLAY")
  center:SetTexture(MEDIA .. "dot")
  center:SetPoint("CENTER")
  center:SetSize(12, 12)
  center:SetVertexColor(1, 1, 1)
  local label = f:CreateFontString(nil, "OVERLAY")
  label:SetFont("Fonts\\FRIZQT__.TTF", 15, "OUTLINE")
  label:SetTextColor(1, 0.9, 0.3)
  label:SetPoint("TOP", f, "BOTTOM", 0, -4)
  f.label = label
  local pulse = ring:CreateAnimationGroup()
  local a = pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(0.35) a:SetToAlpha(1) a:SetDuration(0.5)
  pulse:SetLooping("BOUNCE") pulse:Play()
  local grow = f:CreateAnimationGroup()
  local sc = grow:CreateAnimation("Scale")
  if sc.SetScaleFrom then sc:SetScaleFrom(1, 1) sc:SetScaleTo(1.15, 1.15) elseif sc.SetScale then sc:SetScale(1.15, 1.15) end
  sc:SetDuration(0.5)
  grow:SetLooping("BOUNCE") grow:Play()
  return f
end

local function spotDot(canvas, i)
  local d = spotDots[i]
  if not d then
    local o = overlayOn(canvas)
    d = { edge = o:CreateTexture(nil, "ARTWORK"), fill = o:CreateTexture(nil, "OVERLAY") }
    d.edge:SetTexture(MEDIA .. "dot")
    d.edge:SetVertexColor(0, 0, 0, 0.85)
    d.fill:SetTexture(MEDIA .. "dot")
    d.fill:SetVertexColor(RED[1], RED[2], RED[3], 1)
    spotDots[i] = d
  end
  return d
end

local function drawSpots(canvas, mapID)
  local n = 0
  local showPin = false
  if spots and GetTime() < spots.untilT then
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    -- the same size on screen at any zoom
    local k = 1 / math.max(0.02, canvas:GetEffectiveScale() / UIParent:GetEffectiveScale())
    local best = spots.best
    for _, p in ipairs(spots.pts) do
      if p ~= best and p.pt and n < 200 then
        local x, y = mapPosFor(p.pt, mapID)
        if x then
          n = n + 1
          local d = spotDot(canvas, n)
          d.edge:ClearAllPoints()
          d.edge:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
          d.edge:SetSize(13 * k, 13 * k)
          d.fill:ClearAllPoints()
          d.fill:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
          d.fill:SetSize(9 * k, 9 * k)
          d.edge:Show() d.fill:Show()
        end
      end
    end
    local bx, by
    if best and best.pt then bx, by = mapPosFor(best.pt, mapID) end
    if bx then
      if not spotPin then spotPin = makeSpotPin(canvas) end
      spotPin:SetParent(canvas)
      spotPin:SetFrameLevel(topLevel(canvas) + 5)
      local scale = math.min(50, k)
      spotPin:SetScale(scale)
      spotPin:ClearAllPoints()
      spotPin:SetPoint("CENTER", canvas, "TOPLEFT", bx * w / scale, -by * h / scale)
      spotPin.label:SetText("Go here: " .. (spots.label or ""))
      spotPin:Show()
      showPin = true
    end
  end
  for i = n + 1, #spotDots do spotDots[i].edge:Hide() spotDots[i].fill:Hide() end
  if spotPin and not showPin then spotPin:Hide() end
end

local function hideMap()
  for _, t in ipairs(heatDots) do t:Hide() end
  for _, d in ipairs(spotDots) do d.edge:Hide() d.fill:Hide() end
  if spotPin then spotPin:Hide() end
  if mapPin then mapPin:Hide() end
  if mapArea then mapArea:Hide() end
  for _, d in ipairs(pathDots) do d:Hide() end
end

function MP.UpdateWorldMap()
  if not WorldMapFrame or not WorldMapFrame:IsShown() then hideMap() return end
  if not (SwiftLevelerDB.mapPins and NS.Core.current and NS.Core.current.kind == "do") then
    for _, t in ipairs(heatDots) do t:Hide() end
  end
  local cur = NS.Core.current
  local canvas = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  local mapID = WorldMapFrame:GetMapID()
  if canvas and mapID then
    local ok, err = pcall(drawSpots, canvas, mapID)
    if not ok and not MP.spotErr then MP.spotErr = true NS.Core.msg("Map marker: " .. tostring(err)) end
  end
  if not SwiftLevelerDB.mapPins then
    if mapPin then mapPin:Hide() end
    if mapArea then mapArea:Hide() end
    for _, d in ipairs(pathDots) do d:Hide() end
    return
  end
  if not cur or not cur.target or not canvas or not mapID then
    if mapPin then mapPin:Hide() end
    if mapArea then mapArea:Hide() end
    for _, d in ipairs(pathDots) do d:Hide() end
    return
  end
  local tx, ty = mapPosFor(cur.target.pt, mapID)
  if not tx then
    if mapPin then mapPin:Hide() end
    if mapArea then mapArea:Hide() end
    for _, d in ipairs(pathDots) do d:Hide() end
    return
  end
  local w, h = canvas:GetWidth(), canvas:GetHeight()
  if not mapPin then mapPin = makeMapPin(canvas) end
  mapPin:SetParent(canvas)
  mapPin:SetFrameLevel(topLevel(canvas))
  overlayOn(canvas)
  -- Same size on screen at any map zoom. A scaled frame's offsets are in its own units,
  -- so the position is divided by the scale; otherwise the pin drifts as the map zooms.
  local scale = math.min(50, 1 / math.max(0.02, canvas:GetEffectiveScale() / UIParent:GetEffectiveScale()))
  mapPin:SetScale(scale)
  mapPin:ClearAllPoints()
  mapPin:SetPoint("CENTER", canvas, "TOPLEFT", tx * w / scale, -ty * h / scale)
  mapPin.label:SetText(cur.name)
  mapPin:Show()

  -- A quest's objectives: shade the whole area, not just one spot.
  local r = cur.kind == "do" and tonumber(cur.target.areaR)
  if r and r > 15 then
    local p = cur.target.pt
    -- how many pixels r yards is on this map (both world axes, the larger)
    local ax, ay = mapPosFor({ c = p.c, x = p.x + r, y = p.y, m = -1 }, mapID, p.m)
    local bx, by = mapPosFor({ c = p.c, x = p.x, y = p.y + r, m = -1 }, mapID, p.m)
    if ax and bx then
      local rad = math.max(math.sqrt(((ax - tx) * w) ^ 2 + ((ay - ty) * h) ^ 2),
        math.sqrt(((bx - tx) * w) ^ 2 + ((by - ty) * h) ^ 2))
      if not mapArea then
        mapArea = overlayOn(canvas):CreateTexture(nil, "OVERLAY")
        mapArea:SetTexture(MEDIA .. "softglow")
        mapArea:SetBlendMode("ADD")
      end
      local a = mapArea
      a:ClearAllPoints()
      a:SetPoint("CENTER", canvas, "TOPLEFT", tx * w, -ty * h)
      a:SetSize(rad * 2.4, rad * 2.4)
      a:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.35)
      a:Show()
    elseif mapArea then
      mapArea:Hide()
    end
  elseif mapArea then
    mapArea:Hide()
  end

  -- Where the quest's mobs and objects actually are: a soft glow per spawn, so busy spots
  -- show up brighter (a heat map of the area).
  local nh = 0
  if cur.kind == "do" and cur.id and SwiftLevelerDB.mobHeat ~= false and NS.Planner.objectivePoints then
    local okP, pts = pcall(NS.Planner.objectivePoints, cur.id, cur.open)
    local p = cur.target.pt
    local ax, ay = mapPosFor({ c = p.c, x = p.x + 100, y = p.y, m = -1 }, mapID, p.m)
    if okP and type(pts) == "table" and ax then
      local per100 = math.sqrt(((ax - tx) * w) ^ 2 + ((ay - ty) * h) ^ 2)
      local size = math.max(6, per100 * 0.6)
      local reach = math.max(250, (tonumber(cur.target.areaR) or 0) * 3)
      for _, sp in ipairs(pts) do
        if nh >= 120 then break end
        local q = sp.pt
        local d = q and q.c == p.c and math.sqrt((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2)
        if d and d <= reach then
          local sx, sy = mapPosFor(q, mapID)
          if sx then
            nh = nh + 1
            local t = heatDots[nh]
            if not t then
              t = overlayOn(canvas):CreateTexture(nil, "OVERLAY")
              t:SetTexture(MEDIA .. "softglow")
              t:SetBlendMode("ADD")
              heatDots[nh] = t
            end
            t:ClearAllPoints()
            t:SetPoint("CENTER", canvas, "TOPLEFT", sx * w, -sy * h)
            t:SetSize(size, size)
            t:SetVertexColor(1, 0.45, 0.2, 0.28)
            t:Show()
          end
        end
      end
    end
  end
  for i = nh + 1, #heatDots do heatDots[i]:Hide() end

  -- Dotted path from you to the stop
  local here = NS.Core.PlayerPoint()
  local px, py
  if here then px, py = mapPosFor(here, mapID) end
  local n = 0
  if px and math.abs(px - tx) < 3 and math.abs(py - ty) < 3 then
    local dx, dy = (tx - px) * w, (ty - py) * h
    local len = math.sqrt(dx * dx + dy * dy)
    local spacing = 18 / math.max(0.02, canvas:GetEffectiveScale() / UIParent:GetEffectiveScale())
    local count = math.min(120, math.floor(len / spacing))
    local phase = (GetTime() * 1.5) % 1
    for i = 1, count - 1 do
      local k = (i + phase) / count
      n = n + 1
      local d = pathDot(canvas, n)
      d:ClearAllPoints()
      d:SetPoint("CENTER", canvas, "TOPLEFT", (px + (tx - px) * k) * w, -(py + (ty - py) * k) * h)
      d:SetSize(spacing * 0.8, spacing * 0.8)
      d:Show()
    end
  end
  for i = n + 1, #pathDots do pathDots[i]:Hide() end
end

---------------------------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------------------------

-- Minimap width in yards at each zoom level (the same for every minimap size).
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local mini

local function makeMini()
  local f = CreateFrame("Frame", nil, Minimap)
  f:SetSize(22, 22)
  f:SetFrameLevel(Minimap:GetFrameLevel() + 20)
  local glow = f:CreateTexture(nil, "BACKGROUND")
  glow:SetTexture(MEDIA .. "glow")
  glow:SetPoint("CENTER")
  glow:SetSize(44, 44)
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
  f.glow = glow
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  f.icon = icon
  local pulse = glow:CreateAnimationGroup()
  local a = pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(0.4) a:SetToAlpha(1) a:SetDuration(0.5)
  pulse:SetLooping("BOUNCE") pulse:Play()
  return f
end

function MP.UpdateMinimap()
  if not Minimap then return end
  local cur = NS.Core.current
  if not SwiftLevelerDB.mapPins or not cur or not cur.target or not Minimap:IsVisible() then
    if mini then mini:Hide() end
    return
  end
  local dx, dy = NS.UI.Offset(cur.target.pt)
  if not dx then if mini then mini:Hide() end return end
  if not mini then mini = makeMini() end

  local zoom = Minimap:GetZoom() or 0
  local yards = ((IsIndoors and IsIndoors()) and INDOOR or OUTDOOR)[zoom] or 466
  local half = Minimap:GetWidth() / 2
  local scale = half / (yards / 2) -- pixels per yard
  local x, y = dx * scale, -dy * scale -- screen: right = east, up = north
  if GetCVar("rotateMinimap") == "1" then
    local facing = GetPlayerFacing() or 0
    local c, s = math.cos(-facing), math.sin(-facing)
    x, y = x * c - y * s, x * s + y * c
  end

  local edge = half - 8
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local outside
  if square then
    local m = math.max(math.abs(x), math.abs(y))
    outside = m > edge
    if outside then x, y = x * edge / m, y * edge / m end
  else
    local r = math.sqrt(x * x + y * y)
    outside = r > edge
    if outside then x, y = x * edge / r, y * edge / r end
  end

  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", x, y)
  if outside then
    mini.icon:SetTexture("Interface\\AddOns\\SwiftLeveler\\arrow")
    mini.icon:SetRotation(math.atan2(-x, y))
    mini.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    mini:SetSize(24, 24)
  else
    local near = math.sqrt(dx * dx + dy * dy) < 15
    local c = near and GREEN or GOLD
    mini.icon:SetTexture(MEDIA .. "target")
    mini.icon:SetRotation(0)
    mini.icon:SetVertexColor(c[1], c[2], c[3])
    mini:SetSize(20, 20)
  end
  mini:Show()
end

---------------------------------------------------------------------------------------------
-- Minimap trail: the same flowing arrowheads as the ground line, from you to the next stop.
---------------------------------------------------------------------------------------------

local TRAIL_N, TRAIL_GAP = 40, 11   -- arrowheads, pixels between them
local trail, trailFrame
local trailTime = 0

local function makeTrail()
  trailFrame = CreateFrame("Frame", nil, Minimap)
  trailFrame:SetAllPoints(Minimap)
  trailFrame:SetFrameLevel(Minimap:GetFrameLevel() + 4)
  trail = {}
  for i = 1, TRAIL_N do
    local t = trailFrame:CreateTexture(nil, "OVERLAY")
    t:SetTexture(MEDIA .. "chevron")
    t:SetBlendMode("ADD")
    t:SetSize(11, 11)
    trail[i] = t
  end
end

local function hideTrail()
  if trail then for i = 1, TRAIL_N do trail[i]:Hide() end end
end

-- World offset (yards east, yards south) to minimap pixels (right, up).
local function toMini(dx, dy, scale, rotate, facing)
  local x, y = dx * scale, -dy * scale
  if rotate then
    local c, s = math.cos(-facing), math.sin(-facing)
    x, y = x * c - y * s, x * s + y * c
  end
  return x, y
end

function MP.UpdateTrail(elapsed)
  if not SwiftLevelerDB.reduceMotion then trailTime = trailTime + (elapsed or 0) end
  local cur = NS.Core.current
  if not SwiftLevelerDB.mapPins or SwiftLevelerDB.miniTrail == false or not cur or not cur.target
    or not Minimap:IsVisible() or SwiftLevelerCharDB.hidden then
    hideTrail() return
  end
  local tdx, tdy = NS.UI.Offset(cur.target.pt)
  if not tdx then hideTrail() return end
  if not trail then makeTrail() end
  local zoom = Minimap:GetZoom() or 0
  local yards = ((IsIndoors and IsIndoors()) and INDOOR or OUTDOOR)[zoom] or 466
  local half = Minimap:GetWidth() / 2
  local scale = half / (yards / 2)
  local rotate = GetCVar("rotateMinimap") == "1"
  local facing = GetPlayerFacing and GetPlayerFacing() or 0
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local edge = half - 6

  -- The way to go: through the next bend of a learned path, then to the stop.
  local pts = { { 0, 0 } }
  local aim = NS.Paths and NS.Paths.Steer(cur.target.pt)
  local route = NS.Paths and NS.Paths.Route(cur.target.pt)
  local here = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
  if route and here then
    -- The whole walking route, from the point nearest you.
    local nearestI, nearestD = 1, math.huge
    for i, p in ipairs(route) do
      local d = NS.Planner.dist(here, p) or math.huge
      if d < nearestD then nearestI, nearestD = i, d end
    end
    for i = nearestI + 1, #route do
      local rdx, rdy = NS.UI.Offset(route[i])
      if rdx then pts[#pts + 1] = { toMini(rdx, rdy, scale, rotate, facing) } end
    end
  elseif aim and aim ~= cur.target.pt then
    local adx, ady = NS.UI.Offset(aim)
    if adx then pts[#pts + 1] = { toMini(adx, ady, scale, rotate, facing) } end
  end
  pts[#pts + 1] = { toMini(tdx, tdy, scale, rotate, facing) }

  local near = math.sqrt(tdx * tdx + tdy * tdy) < 15
  local c = near and { 0.3, 1, 0.5 } or GOLD
  local flow = (trailTime * 22) % TRAIL_GAP     -- pixels the arrows have moved along
  local n = 0
  local walked = 0
  for seg = 1, #pts - 1 do
    local ax, ay = pts[seg][1], pts[seg][2]
    local bx, by = pts[seg + 1][1], pts[seg + 1][2]
    local sx, sy = bx - ax, by - ay
    local len = math.sqrt(sx * sx + sy * sy)
    if len > 0.5 then
      local rot = math.atan2(sy, sx) - math.pi / 2
      local d = (TRAIL_GAP - (walked % TRAIL_GAP) + flow) % TRAIL_GAP
      if d < 4 and walked == 0 then d = d + TRAIL_GAP end   -- keep the first arrow off your icon
      while d < len - 6 and n < TRAIL_N do
        local x, y = ax + sx * d / len, ay + sy * d / len
        local inside
        if square then inside = math.max(math.abs(x), math.abs(y)) <= edge
        else inside = x * x + y * y <= edge * edge end
        if not inside then d = len break end
        n = n + 1
        local t = trail[n]
        t:ClearAllPoints()
        t:SetPoint("CENTER", Minimap, "CENTER", x, y)
        t:SetRotation(rot)
        -- fade in near you and out toward the edge
        local r = square and math.max(math.abs(x), math.abs(y)) or math.sqrt(x * x + y * y)
        local a = math.min(1, (walked + d) / 18) * math.min(1, (edge - r) / 14 + 0.25)
        t:SetVertexColor(c[1], c[2], c[3], math.max(0.15, a))
        t:Show()
        d = d + TRAIL_GAP
      end
      walked = walked + len
    end
  end
  for i = n + 1, TRAIL_N do trail[i]:Hide() end
end

---------------------------------------------------------------------------------------------

function MP.Init()
  local t = 0
  local ticker = CreateFrame("Frame")
  ticker:SetScript("OnUpdate", NS.Guard("map pins", function(_, e)
    t = t + e
    MP.UpdateTrail(e)
    if t < 0.05 then return end
    t = 0
    MP.UpdateMinimap()
    if WorldMapFrame and WorldMapFrame:IsShown() then MP.UpdateWorldMap() end
  end, 1.5))
  if WorldMapFrame then
    WorldMapFrame:HookScript("OnHide", hideMap)
  end
end

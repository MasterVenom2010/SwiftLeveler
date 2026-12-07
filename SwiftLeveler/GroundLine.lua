-- Swift Leveler: a glowing line on the ground in front of your character that curves
-- toward your next stop. Addons can't draw inside the 3D world, so this is drawn on the screen
-- with perspective, assuming the usual camera behind your character.

local ADDON, NS = ...
local G = {}
NS.GroundLine = G

local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local GOLD = { 1, 0.78, 0.25 }
local GREEN = { 0.3, 1, 0.5 }
local N = 16          -- chevrons along the line
local STEP = 1.7      -- yards between chevrons
local REACH = N * STEP
local PITCH = math.rad(22)

local frame, marks, glows, endRing, beam, label, pill

-- The line lives on the 3D view (WorldFrame), not on UIParent: ultrawide and "keep the UI
-- 16:9" addons shrink or move UIParent, and some UIs change its scale. Sizes are matched to
-- UIParent so the line looks the same on every resolution and UI scale.
local function fitToView()
  if not frame then return end
  local ui = UIParent:GetEffectiveScale() or 1
  local wf = WorldFrame:GetEffectiveScale() or 1
  if wf > 0 then frame:SetScale(ui / wf) end
  frame:ClearAllPoints()
  frame:SetAllPoints(WorldFrame)
end
G.FitToView = fitToView

local function create()
  frame = CreateFrame("Frame", "SwiftLevelerGroundLine", WorldFrame)
  frame:SetFrameStrata("BACKGROUND")
  frame:EnableMouse(false)
  fitToView()
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "CVAR_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", fitToView)
  marks, glows = {}, {}
  for i = 1, N do
    local g = frame:CreateTexture(nil, "BORDER")
    g:SetTexture(MEDIA .. "softglow")
    g:SetBlendMode("ADD")
    glows[i] = g
    local t = frame:CreateTexture(nil, "ARTWORK")
    t:SetBlendMode("ADD")
    marks[i] = t
  end
  endRing = frame:CreateTexture(nil, "OVERLAY")
  endRing:SetTexture(MEDIA .. "target")
  endRing:SetBlendMode("ADD")
  beam = frame:CreateTexture(nil, "OVERLAY")
  beam:SetTexture(MEDIA .. "beam")
  beam:SetBlendMode("ADD")
  pill = frame:CreateTexture(nil, "OVERLAY", nil, 6)
  pill:SetColorTexture(0.03, 0.04, 0.06, 0.7)
  label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetDrawLayer("OVERLAY", 7)
  label:SetShadowOffset(1, -1)
end

local function hideAll()
  if not frame then return end
  for i = 1, N do marks[i]:Hide() glows[i]:Hide() end
  endRing:Hide()
  beam:Hide()
  label:Hide()
  pill:Hide()
end

-- Project a ground point (x yards to the right, z yards ahead of the player) to the screen.
-- Focal length from the game's field of view (cameraFov is the horizontal angle at 16:9;
-- the game keeps the vertical angle when the window is wider or narrower).
local function cvarNum(name)
  local ok, v = pcall(function()
    return (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(name)) or (GetCVar and GetCVar(name))
  end)
  return ok and tonumber(v) or nil
end
local fovFactor, shoulder, nextCvarCheck = 1, 0, 0
local function readCamera(now)
  if now < nextCvarCheck then return end
  nextCvarCheck = now + 2
  local fov = cvarNum("cameraFov")
  if fov and fov >= 30 and fov <= 120 then
    -- 0.85 was tuned at the default 90; a wider view makes everything smaller.
    fovFactor = math.tan(math.rad(45)) / math.tan(math.rad(fov / 2))
  else
    fovFactor = 1
  end
  shoulder = cvarNum("test_cameraOverShoulder") or 0
end

local function project(x, z, camBack, camUp, w, h, ground)
  -- camera sits behind and above the player, looking at the player's chest
  local lookY, lookZ = 1.2 - camUp, camBack
  local len = math.sqrt(lookY * lookY + lookZ * lookZ)
  local fy, fz = lookY / len, lookZ / len           -- forward
  local uy, uz = fz, -fy                             -- up (perpendicular, in the y/z plane)
  local px, py, pz = x - shoulder, -camUp + (ground or 0), z + camBack   -- point relative to the camera
  local depth = py * fy + pz * fz
  if depth < 0.5 then return nil end
  local up = py * uy + pz * uz
  local f = h * 0.85 * fovFactor
  return w / 2 + px / depth * f, h / 2 + up / depth * f, f / depth
end

local function mix(a, b, t) return a + (b - a) * t end

---------------------------------------------------------------------------------------------
-- The exact camera. Addons aren't told where the camera points, so the line assumes it looks
-- the way you face, tilted the usual amount. When the game has its own waypoint marker
-- (C_Navigation: the marker the game itself draws over a waypoint, at that spot's place on the
-- screen), we put a hidden waypoint on the route ahead and read where the game draws it. From
-- that we work out how far the camera is turned from your facing and how far it tilts, so the
-- line is drawn where the route really is, even while you swing the camera around.
---------------------------------------------------------------------------------------------
local cal = { yaw = 0, pitch = nil, seen = -1e9, placedAt = -1e9 }
G.cal = cal

local function navReady()
  return type(C_Navigation) == "table" and type(C_Navigation.GetFrame) == "function"
    and C_Map and C_Map.SetUserWaypoint and C_Map.GetMapPosFromWorldPos and C_Map.GetBestMapForUnit
    and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
end

local function calOn()
  local db = SwiftLevelerDB
  -- our own marker would move the map pin you asked for, so not while that's on
  return db and db.exactLine ~= false and not db.blizzardPin and navReady()
end

local function hideBlizzardMarker(hide)
  if SuperTrackedFrame and SuperTrackedFrame.SetAlpha then
    pcall(SuperTrackedFrame.SetAlpha, SuperTrackedFrame, hide and 0 or 1)
  end
end

function G.StopExact()
  if cal.ours then
    if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    hideBlizzardMarker(false)
  end
  cal.ours, cal.placed, cal.yaw, cal.pitch = nil, nil, 0, nil
end

-- Put our marker on `pt` (a world point with height z, or nil).
local function placeMarker(pt, now)
  if now - cal.placedAt < 1 then return end
  -- a waypoint you set yourself stays yours
  if not cal.ours and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then return end
  local m = C_Map.GetBestMapForUnit("player")
  if not m then return end
  local ok, mid, mp = pcall(C_Map.GetMapPosFromWorldPos, pt.c, CreateVector2D(pt.x, pt.y), m)
  if not ok or not mp then return end
  local okp, point = pcall(UiMapPoint.CreateFromCoordinates, mid or m, mp.x, mp.y)
  if not okp or not point then return end
  if NS.Core and NS.Core.MarkOwnPin then NS.Core.MarkOwnPin() end
  if not pcall(C_Map.SetUserWaypoint, point) then return end
  pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
  hideBlizzardMarker(true)
  cal.ours, cal.placed, cal.placedAt = true, { c = pt.c, x = pt.x, y = pt.y, z = pt.z }, now
end

-- Where the game draws our marker, in this frame's units (from its bottom-left), or nil.
local function markerOnScreen()
  local ok, nf = pcall(C_Navigation.GetFrame)
  if not ok or not nf or not nf.GetCenter or not nf:IsVisible() then return nil end
  if C_Navigation.WasClampedToScreen and C_Navigation.WasClampedToScreen() then return nil end
  local cx, cy = nf:GetCenter()
  if not cx then return nil end
  local k = (nf:GetEffectiveScale() or 1) / (frame:GetEffectiveScale() or 1)
  return cx * k - (frame:GetLeft() or 0), cy * k - (frame:GetBottom() or 0)
end

-- Work out the camera's turn (yaw, from your facing) and tilt from where the marker is drawn.
local function calibrate(now, facing, zoom, w, h)
  if not cal.placed then return end
  local sx, sy = markerOnScreen()
  if not sx then return end
  local ox, oy = NS.UI.Offset(cal.placed)
  if not ox then return end
  local d = math.sqrt(ox * ox + oy * oy)
  if d < 8 then return end                          -- too close to tell the angles apart
  local bearing = math.atan2(-ox, -oy)
  local uz = NS.Paths and NS.Paths.PlayerZ and NS.Paths.PlayerZ()
  local ground = (cal.placed.z and uz) and math.max(-15, math.min(15, cal.placed.z - uz)) or 0
  local pitch = cal.pitch or (PITCH + math.rad(tonumber(SwiftLevelerDB.lineTilt) or 0))
  local function at(yaw, pt)
    local r = bearing - facing - yaw
    local cb, cu = zoom * math.cos(pt), zoom * math.sin(pt) + 1.6
    return project(-math.sin(r) * d, math.cos(r) * d, cb, cu, w, h, ground)
  end
  -- yaw: the marker's left/right place (bisection; the screen x falls as the yaw grows)
  -- search the turns that keep the marker in front of the camera (up to ~65 degrees either side)
  local r0 = bearing - facing
  r0 = (r0 + math.pi) % (2 * math.pi) - math.pi
  local lo, hi = r0 - 1.15, r0 + 1.15
  local xlo, xhi = at(lo, pitch), at(hi, pitch)
  if not (xlo and xhi) then return end
  if (xlo - sx) * (xhi - sx) > 0 then return end
  for _ = 1, 24 do
    local mid = (lo + hi) / 2
    local xm = at(mid, pitch)
    if not xm then return end
    if (xm - sx) * (xlo - sx) > 0 then lo, xlo = mid, xm else hi = mid end
  end
  local yaw = (lo + hi) / 2
  -- tilt: the marker's height on the screen, with that yaw
  local plo, phi = -0.2, 1.3
  local _, ylo = at(yaw, plo)
  local _, yhi = at(yaw, phi)
  if ylo and yhi and (ylo - sy) * (yhi - sy) <= 0 then
    for _ = 1, 24 do
      local mid = (plo + phi) / 2
      local _, ym = at(yaw, mid)
      if not ym then break end
      if (ym - sy) * (ylo - sy) > 0 then plo, ylo = mid, ym else phi = mid end
    end
    local p = (plo + phi) / 2
    cal.pitch = cal.pitch and (cal.pitch + (p - cal.pitch) * 0.35) or p
  end
  local dy = yaw - cal.yaw
  dy = (dy + math.pi) % (2 * math.pi) - math.pi
  cal.yaw = cal.yaw + dy * 0.5
  cal.seen = now
end

local orbit = { on = false, x = nil, y = nil }
local function overWorld()
  if GetMouseFoci then
    local ok, foci = pcall(GetMouseFoci)
    local f = ok and type(foci) == "table" and foci[1] or nil
    return f == nil or f == WorldFrame
  elseif GetMouseFocus then
    local ok, f = pcall(GetMouseFocus)
    return not ok or f == nil or f == WorldFrame
  end
  return true
end
function G.CameraTurned(now)
  if not IsMouseButtonDown then return false end
  local left = IsMouseButtonDown("LeftButton")
  local right = IsMouseButtonDown("RightButton")
  -- the exact camera knows the real angle: nothing to hide
  if (now or 0) - (G.cal and G.cal.seen or -1e9) < 0.5 then orbit.on = false return false end
  if right then orbit.on = false return false end          -- turning with the right button turns you too
  local pos = NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos
  if left and overWorld() then
    orbit.on = true
    orbit.x, orbit.y = pos and pos.x, pos and pos.y
    return true
  end
  if orbit.on then
    -- after letting go, the camera stays turned until you walk on (it swings back behind you)
    if pos and orbit.x and ((pos.x - orbit.x) ^ 2 + (pos.y - orbit.y) ^ 2) > 9 then orbit.on = false end
  end
  return orbit.on
end

function G.Update(elapsedTotal)
  local db = SwiftLevelerDB
  local cur = NS.Core.current
  -- G.reason says why nothing is drawn (for /sl why); nil while the line shows.
  local why
  if not db then why = "settings not loaded yet"
  elseif db.guide == "arrow" then why = "the guide is set to Arrow only. Type /sl guide line (or pick Ground line in /sl settings)"
  elseif SwiftLevelerCharDB.hidden then why = "Swift Leveler is hidden. Type /sl to show it"
  elseif not cur then why = "there is no current step yet (still reading quest data, or nothing to do at your level)"
  elseif not cur.target then why = "the current step has no place to go to"
  elseif NS.Paths and NS.Paths.SPFActive() then why = "Shortest Path Forever is drawing the way. Turn off \"Walking route by Shortest Path Forever\" in /sl settings to use Swift Leveler's line"
  end
  -- On a flight path: nothing to steer, so the line and the arrow wait until you land.
  local taxi = UnitOnTaxi and UnitOnTaxi("player") or false
  if taxi ~= G.onTaxi then
    G.onTaxi = taxi
    if NS.UI and NS.UI.ApplyVisibility then NS.UI.ApplyVisibility() end
  end
  if not why and taxi then why = "you're on a flight (it comes back when you land)" end
  if why then G.reason = why hideAll() return end
  if not frame then create() end
  -- Alt+Z (UI hidden) hides the line too.
  if not UIParent:IsShown() then G.reason = "the interface is hidden (Alt+Z)" hideAll() return end
  -- Looking around with the left mouse button turns only the camera, and the game doesn't tell
  -- addons which way it points: the line would turn with it. It steps aside from the moment you
  -- drag until the camera is behind you again (you turn with the right button, or walk on a few
  -- yards), unless the exact camera (the game's waypoint marker) is reading the real angle.
  if G.CameraTurned(elapsedTotal) then
    G.reason = "you turned the camera with the left mouse button (it comes back when you walk on or turn with the right button)"
    hideAll() return
  end
  readCamera(elapsedTotal)
  local zoomNow = (GetCameraZoom and GetCameraZoom()) or 8
  -- First person: the camera's angle isn't known, so the arrow takes over (UI.lua shows it).
  local fp = zoomNow < 0.8
  if fp ~= G.firstPerson then
    G.firstPerson = fp
    if NS.UI and NS.UI.ApplyVisibility then NS.UI.ApplyVisibility() end
  end
  if fp then G.reason = "the camera is in first person: zoom out a little (the arrow shows meanwhile)" hideAll() return end
  local dots = db.lineStyle == "dots"
  local aim = NS.Paths and NS.Paths.Steer(cur.target.pt) or cur.target.pt
  local dx, dy = NS.UI.Offset(aim)
  local facing = GetPlayerFacing and GetPlayerFacing()
  if not dx or not facing then
    G.reason = (not facing) and "the game hides your facing here (dungeons and some areas)" or "your position isn't known here (dungeons, or another continent than the step)"
    hideAll() return
  end
  local dist = math.sqrt(dx * dx + dy * dy)
  local tdx, tdy = NS.UI.Offset(cur.target.pt)
  local realDist = tdx and math.sqrt(tdx * tdx + tdy * tdy) or dist
  -- At the quest's objectives (kill or loot spots) the line steps aside: the marked targets
  -- show what to do. It comes back once you walk out of the area. 40 in / 70 out so it
  -- doesn't blink at the edge; the stop moves to the nearest spot as you clear it.
  if cur.kind == "do" and db.hideLineInArea ~= false then
    if G.areaQuest ~= cur.id then G.areaQuest, G.inArea = cur.id, false end
    -- the area's own size (how far its spawns spread), at least 40 yards
    local r = math.max(40, math.min(120, tonumber(cur.target.areaR) or 0))
    local was = G.inArea
    if realDist < r then G.inArea = true elseif realDist > r + 30 then G.inArea = false end
    -- Arriving: say plainly what to do here.
    if G.inArea and not was and NS.UI and NS.UI.ObjectiveLines and NS.UI.Flash then
      local _, summary = NS.UI.ObjectiveLines(cur.id)
      if summary and summary ~= "" then NS.UI.Flash("You're there: " .. (cur.name or "") .. "\n" .. summary) end
    end
    if G.inArea then
      G.reason = "you're in the quest area: the marked targets show what to kill or loot (it comes back when you leave)"
      hideAll() return
    end
  else
    G.inArea = false
  end
  local zoom = math.max(2, zoomNow)
  local w, h = frame:GetWidth(), frame:GetHeight()
  if not w or w < 10 or not h or h < 10 then G.reason = "the game view has no size yet" hideAll() return end
  -- The exact camera, when the game's waypoint marker can tell us (see above).
  if calOn() then
    local ok = pcall(calibrate, elapsedTotal, facing, zoom, w, h)
    -- the marker sits on the route ahead: 20 yd or more away, moved on when you near it
    local mark = aim ~= cur.target.pt and aim or cur.target.pt
    local md = NS.Planner.dist((NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos), mark) or 0
    local pd = cal.placed and NS.Planner.dist((NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos), cal.placed) or 0
    if md >= 20 and (not cal.placed or pd < 15 or pd > 90 or (NS.Planner.dist(cal.placed, mark) or 0) > 25) then
      pcall(placeMarker, mark, elapsedTotal)
    end
    if elapsedTotal - cal.seen > 1.5 then
      -- marker out of sight for a while: ease back to the usual camera
      cal.yaw = cal.yaw * 0.9
      if cal.pitch then cal.pitch = nil end
    end
  elseif cal.ours then
    G.StopExact()
  end
  facing = facing + (cal.yaw or 0)
  local bearing = math.atan2(-dx, -dy)
  local rel = bearing - facing
  rel = (rel + math.pi) % (2 * math.pi) - math.pi   -- -pi..pi, positive = to your left

  local pitch = cal.pitch or (PITCH + math.rad(tonumber(db.lineTilt) or 0))
  local camBack, camUp = zoom * math.cos(pitch), zoom * math.sin(pitch) + 1.6
  G.reason = nil
  local k = h / 768                                  -- sizes follow the screen, not the UI scale
  local near = realDist < 15

  -- Walk forward from your feet and bend smoothly toward the stop. Chevrons flow along it.
  local x, z, heading = 0, 1.4, 0
  local calm = db.reduceMotion
  if calm then elapsedTotal = 0 end
  local flow = calm and 0.5 or (elapsedTotal * 1.6) % 1
  local pts = {}
  -- A walking route (Polestar's router): lay the arrows along it.
  -- From your place on the route onward (Paths' follower), so the line never doubles back to a
  -- corner you've passed or drops to a cave floor under you.
  local ahead = NS.Paths and NS.Paths.RouteAhead
  local route = NS.Paths and (ahead and ahead(cur.target.pt) or NS.Paths.Route(cur.target.pt))
  local here = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
  if route and here then
    local poly = { { 0, 1.4 } }
    local nearestI, nearestD = 1, math.huge
    if not ahead then
      for i, p in ipairs(route) do
        local d = NS.Planner.dist(here, p) or math.huge
        if d < nearestD then nearestI, nearestD = i, d end
      end
    end
    local function rel(p)
      local ox, oy = NS.UI.Offset(p)
      if not ox then return nil end
      local d = math.sqrt(ox * ox + oy * oy)
      local r = math.atan2(-ox, -oy) - facing
      return { -math.sin(r) * d, math.cos(r) * d }
    end
    -- The line starts at your feet and heads straight for the route: points right by you, or
    -- beside or behind you on the way to the next one (the corner of the walking map you're
    -- already past), are skipped, so it never hooks back or zigzags before going on.
    poly[1] = { 0, 0 }
    local rels = {}
    for i = nearestI + 1, #route do
      local q = rel(route[i])
      if q then rels[#rels + 1] = q end
      if #rels > 40 then break end
    end
    local first = 1
    while first < #rels do
      local q, nx = rels[first], rels[first + 1]
      local dq = math.sqrt(q[1] ^ 2 + q[2] ^ 2)
      if dq > 12 then break end
      local dn = math.sqrt(nx[1] ^ 2 + nx[2] ^ 2)
      -- going on to the next point means turning back past this one: it's behind you
      local back = dn > 0 and (q[1] * nx[1] + q[2] * nx[2]) / (dq * dn + 1e-6) < 0.3
      -- or it's so close it would only make a kink at your feet
      if dq < 4 or (back and dn < dq + 25) then first = first + 1 else break end
    end
    local total = 0
    for i = first, #rels do
      local q = rels[i]
      local last = poly[#poly]
      total = total + math.sqrt((q[1] - last[1]) ^ 2 + (q[2] - last[2]) ^ 2)
      poly[#poly + 1] = q
      if total > REACH + 5 then break end
    end
    local q = rel(cur.target.pt)
    if q and total <= REACH + 5 then poly[#poly + 1] = q end
    -- sample every STEP yards along the polyline
    local seg, segPos = 1, 0
    for i = 1, N + 1 do
      local want = (i - 1 + flow) * STEP + 1.4
      if want > math.min(realDist - 2, REACH) then break end
      local walked = 0
      local placed = false
      for k = 1, #poly - 1 do
        local a, b = poly[k], poly[k + 1]
        local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
        if walked + len >= want and len > 0 then
          local t = (want - walked) / len
          pts[i] = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, want }
          placed = true
          break
        end
        walked = walked + len
      end
      if not placed then break end
    end
  end
  for i = (#pts > 0) and (N + 2) or 1, N + 1 do
    local travelled = (i - 1 + flow) * STEP
    if travelled > math.min(dist - 2, REACH) then break end
    local diff = rel - heading
    -- ease into the turn; close to the stop, point straight at it
    heading = heading + diff * math.max(0.22, math.min(1, 6 / math.max(1, dist)))
    local stepLen = (i == 1) and (flow * STEP) or STEP
    x = x - math.sin(heading) * stepLen
    z = z + math.cos(heading) * stepLen
    pts[i] = { x, z, travelled }
  end
  local lastShown
  for i = 1, N do
    local p, q = pts[i], pts[i + 1]
    local t, g = marks[i], glows[i]
    local sx, sy, scale
    if p then sx, sy, scale = project(p[1], p[2], camBack, camUp, w, h) end
    if sx and sx > -60 and sx < w + 60 and sy > -60 and sy < h + 60 then
      local along = p[3] / REACH                       -- 0 at your feet, 1 at the end
      local fadeIn = math.min(1, p[3] / 3)             -- soft start under the character
      local fadeOut = 1 - along ^ 1.6                  -- melts away at the far end
      local alpha = math.max(0, fadeIn * fadeOut)
      -- a bright pulse runs along the line toward the stop
      local pulse = 0.75 + 0.25 * math.sin((along * 6 - elapsedTotal * 5))
      local c = near and GREEN or GOLD
      local r, gg, b = mix(c[1], 1, 0.15 * pulse), mix(c[2], 1, 0.15 * pulse), mix(c[3], 1, 0.1 * pulse)
      local size = math.max(10 * k, math.min(56 * k, scale * 0.6))
      t:ClearAllPoints()
      t:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy)
      if dots then
        -- round dots, a little flattened as if lying on the ground
        t:SetTexture(MEDIA .. "dot")
        t:SetRotation(0)
        t:SetSize(size * 0.75, size * 0.5)
      else
        t:SetTexture(MEDIA .. "chevron")
        -- point the chevron along the line as it appears on screen
        local nx, ny = sx, sy + 1
        if q then
          local qx, qy = project(q[1], q[2], camBack, camUp, w, h)
          if qx then nx, ny = qx, qy end
        end
        t:SetRotation(math.atan2(ny - sy, nx - sx) - math.pi / 2)
        -- flattened a little, as if lying on the ground
        t:SetSize(size, size)
      end
      t:SetVertexColor(r, gg, b, alpha * pulse)
      t:Show()
      g:ClearAllPoints()
      g:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy - size * 0.05)
      g:SetSize(size * 2.4, size * 1.1)
      g:SetVertexColor(c[1], c[2], c[3], alpha * 0.28)
      g:Show()
      lastShown = { sx, sy, scale, alpha }
    else
      t:Hide() g:Hide()
    end
  end

  -- Beacon at the stop when it's close enough to be on the line.
  local c = near and GREEN or GOLD
  if realDist <= REACH and aim == cur.target.pt then
    local sx, sy, scale = project(-math.sin(rel) * dist, math.cos(rel) * dist, camBack, camUp, w, h)
    if sx then
      local size = math.max(18 * k, math.min(110 * k, scale * 1.2))
      local pulse = 0.6 + 0.4 * math.sin(elapsedTotal * 4)
      endRing:ClearAllPoints()
      endRing:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy)
      endRing:SetSize(size * 1.9 * (0.9 + 0.1 * pulse), size * (0.9 + 0.1 * pulse))
      endRing:SetVertexColor(c[1], c[2], c[3], 0.5 + 0.5 * pulse)
      endRing:Show()
      beam:ClearAllPoints()
      beam:SetPoint("BOTTOM", frame, "BOTTOMLEFT", sx, sy)
      beam:SetSize(size * 0.5, size * 2.6)
      beam:SetVertexColor(c[1], c[2], c[3], 0.35 + 0.25 * pulse)
      beam:Show()
    else
      endRing:Hide() beam:Hide()
    end
  else
    endRing:Hide() beam:Hide()
  end

  -- Distance on a small tag just past the visible line.
  if lastShown and db.lineLabel ~= false then
    local walk = (not near and NS.Paths and NS.Paths.RouteYards) and NS.Paths.RouteYards(cur.target.pt) or nil
    local d = (walk and walk > realDist) and walk or realDist
    local text = near and "Here" or (d < 1000 and ("%d yd"):format(d) or ("%.1fk yd"):format(d / 1000))
    if not near and db.lineEta ~= false then
      local speed = GetUnitSpeed and select(1, GetUnitSpeed("player")) or 0
      if not speed or speed < 1 then speed = 7 end
      local secs = d / speed
      if secs >= 5 then
        text = text .. (secs < 60 and (" · %ds"):format(secs) or (" · %d:%02d"):format(secs / 60, secs % 60))
      end
    end
    label:SetText(text)
    label:SetTextColor(c[1], c[2], c[3])
    label:ClearAllPoints()
    label:SetPoint("BOTTOM", frame, "BOTTOMLEFT", lastShown[1], lastShown[2] + 14)
    pill:ClearAllPoints()
    pill:SetPoint("TOPLEFT", label, "TOPLEFT", -6, 3)
    pill:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 6, -3)
    label:Show()
    pill:Show()
  else
    label:Hide()
    pill:Hide()
  end
end

function G.Init()
  local total, acc = 0, 0
  local ticker = CreateFrame("Frame")
  ticker:SetScript("OnUpdate", function(_, e)
    total = total + e
    acc = acc + e
    if acc < 0.016 then return end
    acc = 0
    G.Update(total)
  end)
end

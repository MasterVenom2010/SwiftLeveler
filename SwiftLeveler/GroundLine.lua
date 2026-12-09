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
local turnLabel, turnPill, edgeArrow, edgeGlow, edgeLabel
local hideStaticFn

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
  -- the next-turn sign
  turnPill = frame:CreateTexture(nil, "OVERLAY", nil, 6)
  turnPill:SetColorTexture(0.03, 0.04, 0.06, 0.72)
  turnLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  turnLabel:SetDrawLayer("OVERLAY", 7)
  turnLabel:SetShadowOffset(1, -1)
  -- the edge pointer
  edgeGlow = frame:CreateTexture(nil, "OVERLAY")
  edgeGlow:SetTexture(MEDIA .. "softglow")
  edgeGlow:SetBlendMode("ADD")
  edgeArrow = frame:CreateTexture(nil, "OVERLAY", nil, 5)
  edgeArrow:SetTexture(MEDIA .. "chevron")
  edgeLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  edgeLabel:SetDrawLayer("OVERLAY", 7)
  edgeLabel:SetShadowOffset(1, -1)
  for _, x in ipairs({ turnPill, turnLabel, edgeGlow, edgeArrow, edgeLabel }) do x:Hide() end
end

local function hideEdge()
  if edgeArrow then edgeArrow:Hide() edgeGlow:Hide() edgeLabel:Hide() end
end

local function hideAll()
  if not frame then return end
  for i = 1, N do marks[i]:Hide() glows[i]:Hide() end
  if hideStaticFn then hideStaticFn() end
  if G.HideCheckUI then G.HideCheckUI() end
  hideEdge()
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

-- How tall you are, for the camera: it turns around a point at your head and looks at your chest,
-- and both sit higher for a Tauren than a Gnome, and higher again on a mount. Relative to a
-- Human (pivot 1.6 yd, chest 1.2 yd), by race; a mount adds about a yard.
local RACE_H = {
  Human = 1, Orc = 1.02, Dwarf = 0.78, NightElf = 1.15, Scourge = 0.95, Undead = 0.95,
  Tauren = 1.3, Gnome = 0.55, Troll = 1.08, BloodElf = 0.98, Draenei = 1.15, Goblin = 0.65,
}
local PIVOT, CHEST, MOUNT = 1.6, 1.2, 1.1
local bodyH, lookH = PIVOT, CHEST
local raceScale
local function readBody()
  if not raceScale then
    local race
    if UnitRace then race = select(2, UnitRace("player")) end
    raceScale = (race and RACE_H[race]) or 1
    if not race then raceScale = nil end           -- not known yet: ask again next time
  end
  local scale = raceScale or 1
  local up = (IsMounted and IsMounted()) and MOUNT or 0
  bodyH, lookH = PIVOT * scale + up, CHEST * scale + up
  return bodyH
end
G.ReadBody = readBody
function G.Body() return bodyH, lookH, raceScale end

local function project(x, z, camBack, camUp, w, h, ground)
  -- camera sits behind and above the player, looking at the player's chest
  local lookY, lookZ = lookH - camUp, camBack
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
-- Guide styles that follow the walking route (lineStyle; "arrows" is the original moving line):
--   wisp       : a glowing orb floats ~7 yd ahead at chest height and waits when you stop
--   compass    : a ring at your feet with one arrowhead pointing the way
--   nextturn   : a short stub ahead, and a big arrow painted at the next turn ("Turn left · 24 yd")
--   footprints : glowing footprints appear step by step ahead of you
--   comet      : every few seconds a streak races along the way to the stop
-- They all work from marks laid along the walk once (fixed on the ground, heights from the
-- walking maps), so they don't swim as you move.
---------------------------------------------------------------------------------------------
local STATIC = {
  wisp = { gap = 1.5, reach = 14 },
  compass = { gap = 1.5, reach = 12 },
  nextturn = { gap = 1.0, reach = 90 },
  footprints = { gap = 1.2, reach = 18 },
  comet = { gap = 0.8 },            -- reaches as far as the line is known to be right (G.Ahead)
}
G.STATIC = STATIC
local AHEAD = 60          -- most yards of line drawn ahead of you (it fades over the last 20)
local SMAX = 64           -- most marks drawn at once
local smarks, sglows, slines, sglowLines, sbeams = {}, {}, {}, {}, {}
local canLine

local function hideStatic()
  if turnLabel then turnLabel:Hide() turnPill:Hide() end
  for i = 1, #smarks do smarks[i]:Hide() sglows[i]:Hide() end
  for i = 1, #slines do slines[i]:Hide() sglowLines[i]:Hide() end
  for i = 1, #sbeams do sbeams[i]:Hide() end
end

hideStaticFn = hideStatic

local function sMark(i)
  if not smarks[i] then
    local g = frame:CreateTexture(nil, "BORDER")
    g:SetTexture(MEDIA .. "softglow")
    g:SetBlendMode("ADD")
    sglows[i] = g
    local t = frame:CreateTexture(nil, "ARTWORK")
    t:SetBlendMode("ADD")
    smarks[i] = t
  end
  return smarks[i], sglows[i]
end

local function sLine(i)
  if canLine == nil then canLine = frame.CreateLine ~= nil end
  if not canLine then return nil end
  if not slines[i] then
    local g = frame:CreateLine(nil, "BORDER")
    g:SetColorTexture(1, 1, 1, 1)
    g:SetBlendMode("ADD")
    sglowLines[i] = g
    local l = frame:CreateLine(nil, "ARTWORK")
    l:SetColorTexture(1, 1, 1, 1)
    slines[i] = l
  end
  return slines[i], sglowLines[i]
end

local function sBeam(i)
  if not sbeams[i] then
    local b = frame:CreateTexture(nil, "OVERLAY")
    b:SetTexture(MEDIA .. "beam")
    b:SetBlendMode("ADD")
    sbeams[i] = b
  end
  return sbeams[i]
end

-- The fixed marks for a walk: world points every `gap` yards (with how far along the walk each
-- one is), and the turns. Worked out once per walk; a new walk (a new stop, or the route found
-- again) lays them out anew.
local laid = {}
local function layOut(route, gap)
  local marks, turns = {}, {}
  local s, nextAt = 0, 0
  for k = 1, #route - 1 do
    local a, b = route[k], route[k + 1]
    local len = (a.c == b.c and a.x and b.x) and math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2) or 0
    while len > 0 and nextAt <= s + len do
      local t = (nextAt - s) / len
      local z = (a.z and b.z) and (a.z + (b.z - a.z) * t) or nil
      marks[#marks + 1] = { c = a.c, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = z, s = nextAt,
        dx = (b.x - a.x) / len, dy = (b.y - a.y) / len }
      nextAt = nextAt + gap
    end
    s = s + len
    -- a turn: the way bends more than ~35 degrees at this point (short kinks don't count)
    local c = route[k + 2]
    if c and len > 2 and c.x and b.c == c.c then
      local len2 = math.sqrt((c.x - b.x) ^ 2 + (c.y - b.y) ^ 2)
      if len2 > 2 then
        local dot = ((b.x - a.x) * (c.x - b.x) + (b.y - a.y) * (c.y - b.y)) / (len * len2)
        if dot < 0.82 then
          -- left or right: the turn's sense seen from above (x north, y west, z up)
          local cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
          turns[#turns + 1] = { c = b.c, x = b.x, y = b.y, z = b.z, s = s, left = cross > 0 }
        end
      end
    end
  end
  local last = route[#route]
  turns[#turns + 1] = { c = last.c, x = last.x, y = last.y, z = last.z, s = s, stop = true }
  return marks, turns, s
end

-- How far along the walk you are: the nearest mark near where you were last time.
local function progressOn(marks, pos, prevI)
  local lo, hi = 1, #marks
  if prevI then lo, hi = math.max(1, prevI - 8), math.min(#marks, prevI + 40) end
  local best, bestD = prevI or 1, math.huge
  for i = lo, hi do
    local m = marks[i]
    local d = (m.x - pos.x) ^ 2 + (m.y - pos.y) ^ 2
    if d < bestD then best, bestD = i, d end
  end
  return best, math.sqrt(bestD)
end

-- Heights along a line, smoothed: the walking maps give a height per cell, and next to each other
-- they can step up and down by a yard or so. Right in front of you that would draw as a zigzag,
-- so gaps are filled in from the neighbours, then a median over ~5 yd takes out spikes, an average
-- over ~5 yd rounds it off, and no step climbs faster than a steep stair (about 1 yd per yd).
-- zs[i] (a height or nil) for points `gap` yards apart; returns the smoothed list, or nil when
-- none was known.
local function smoothHeights(zs, n, gap)
  local known = false
  for i = 1, n do if zs[i] then known = true break end end
  if not known then return nil end
  local f = {}
  local lastI
  for i = 1, n do
    if zs[i] then
      if lastI and i - lastI > 1 then
        for j = lastI + 1, i - 1 do
          local t = (j - lastI) / (i - lastI)
          f[j] = zs[lastI] + (zs[i] - zs[lastI]) * t
        end
      elseif not lastI then
        for j = 1, i - 1 do f[j] = zs[i] end
      end
      f[i] = zs[i]
      lastI = i
    end
  end
  for j = lastI + 1, n do f[j] = zs[lastI] end
  -- the windows are in yards, not points: about 2.4 yd either side, for the median and the mean
  local hw = math.max(2, math.ceil(2.4 / gap))
  local hw2 = math.max(1, math.floor(2.4 / gap + 0.5))
  local med = {}
  local win = {}
  for i = 1, n do
    local c = 0
    for j = math.max(1, i - hw), math.min(n, i + hw) do c = c + 1 win[c] = f[j] end
    for a = 2, c do                                  -- tiny insertion sort
      local v, b = win[a], a - 1
      while b >= 1 and win[b] > v do win[b + 1] = win[b] b = b - 1 end
      win[b + 1] = v
    end
    med[i] = win[math.floor((c + 1) / 2)]
  end
  local out = {}
  for i = 1, n do
    local sum, cnt = 0, 0
    for j = math.max(1, i - hw2), math.min(n, i + hw2) do sum, cnt = sum + med[j], cnt + 1 end
    out[i] = sum / cnt
  end
  local rise = 1.0 * gap
  for i = 2, n do out[i] = math.max(out[i - 1] - rise, math.min(out[i - 1] + rise, out[i])) end
  for i = n - 1, 1, -1 do out[i] = math.max(out[i + 1] - rise, math.min(out[i + 1] + rise, out[i])) end
  return out
end
G._smoothHeights = smoothHeights

-- Your own height, eased: the floor reading under you steps when you cross a cell, and the whole
-- line would hop with it.
local uzEased, uzAt
local function easedPlayerZ()
  local uz = NS.Paths and NS.Paths.PlayerZ and NS.Paths.PlayerZ()
  if not uz then uzEased = nil return nil end
  local now = GetTime and GetTime() or 0
  if not uzEased or math.abs(uz - uzEased) > 6 then uzEased = uz
  else
    local dt = math.max(0, math.min(0.2, now - (uzAt or now)))
    uzEased = uzEased + (uz - uzEased) * math.min(1, dt * 10)
  end
  uzAt = now
  return uzEased
end
G.EasedPlayerZ = easedPlayerZ

-- Draw a static style. Returns the screen spot of the farthest mark shown (for the label), or nil.
local axesOk = true      -- world x = north, y = west (checked against the map each frame)
local function drawStatic(style, cur, here, facing, camBack, camUp, w, h, k, c, t, tdx, tdy)
  local spec0 = STATIC[style]
  local AHEAD = spec0.reach or G.Ahead()
  local spec = STATIC[style]
  local db = SwiftLevelerDB
  local calm = db.reduceMotion
  local to = cur.target.pt
  -- The walk: the walking route when there is one, else a straight line from where you were
  -- when this stop came up (laid again if you wander far off it).
  local route = NS.Paths and NS.Paths.Route and NS.Paths.Route(to)
  -- the rough first line (while the walk is still worked out) can head off sideways: lay the
  -- marks on the real walk only, a straight line meanwhile
  if route and NS.Paths.RouteKind and NS.Paths.RouteKind(to) == "rough" then route = nil end
  -- and without out-and-back loops (where the walking maps say the straight way is walkable)
  if route and NS.Paths.Untangle then route = NS.Paths.Untangle(route) end
  G.staticRoute = route and (#route .. " points") or "straight line"
  if not route or #route < 2 then
    local st = laid.straight
    local off = 0
    if st and st.to == to and here then
      -- distance from the straight line
      local a, b = st.from, to
      local vx, vy = b.x - a.x, b.y - a.y
      local L2 = vx * vx + vy * vy
      local u = L2 > 0 and math.max(0, math.min(1, ((here.x - a.x) * vx + (here.y - a.y) * vy) / L2)) or 0
      off = math.sqrt((a.x + vx * u - here.x) ^ 2 + (a.y + vy * u - here.y) ^ 2)
    end
    if not st or st.to ~= to or off > 35 then
      st = { to = to, from = { c = here.c, x = here.x, y = here.y }, route = nil }
      st.route = { st.from, to }
      laid.straight = st
    end
    route = st.route
  end
  if laid.route ~= route or laid.style ~= style then
    laid.route, laid.style = route, style
    laid.marks, laid.turns, laid.len = layOut(route, spec.gap)
    laid.i = nil
  end
  local marks, turns = laid.marks, laid.turns
  if #marks == 0 then return nil end
  local pi_, offBy = progressOn(marks, here, laid.i)
  laid.i = pi_
  -- How far along the walk you are, smoothly: your spot projected on the walk at the nearest
  -- mark (not the mark itself, which would jump a mark at a time), and how far beside it you are.
  local m0 = marks[pi_]
  local ax, ay = here.x - m0.x, here.y - m0.y
  local alongM = ax * m0.dx + ay * m0.dy
  local prog = m0.s + math.max(-spec.gap, math.min(spec.gap, alongM))
  offBy = math.min(offBy, math.abs(-ax * m0.dy + ay * m0.dx) + 0.5)

  local uz = easedPlayerZ()
  local ch, sh = math.cos(facing), math.sin(facing)
  -- Check the world axes against the map's own offset to the stop; if they ever disagree, ask
  -- the map for every mark (slower, always right).
  if tdx and to.x and to.c == here.c then
    local ex, ey = -(to.y - here.y), -(to.x - here.x)
    local d = math.sqrt(tdx * tdx + tdy * tdy)
    if d > 20 then axesOk = math.abs(ex - tdx) + math.abs(ey - tdy) < math.max(10, d * 0.1) end
  end
  G.axesOk = axesOk
  -- world (x north, y west) to "x yards right, z yards ahead of you", and the height step
  local function relOf(p)
    local nx, wy = p.x - here.x, p.y - here.y
    if not axesOk then
      local ox, oy = NS.UI.Offset(p)
      if not ox then return 0, -100, 0 end
      nx, wy = -oy, -ox
    end
    -- turn by your facing (0 = north, growing to the west)
    local ahead = nx * ch + wy * sh
    local left = -nx * sh + wy * ch
    local ground = (uz and p.z) and math.max(-12, math.min(12, p.z - uz)) or 0
    return -left, ahead, ground
  end
  local function alphaAt(s)
    local behind = math.max(0, math.min(1, (s - (prog - 0.5)) / 2.5))
    local far = math.max(0, math.min(1, (prog + AHEAD - s) / 20))
    return behind * far
  end
  local lastShown
  local used, usedL = 0, 0
  local waveAt = prog + (calm and -100 or ((t * 22) % 45))
  -- Off the route (you walked beside it): a short link from your feet joins the line ahead,
  -- at about 45 degrees, instead of the line starting off to one side.
  local joinS = (offBy > 3) and (prog + math.max(4, math.min(25, AHEAD * 0.6, offBy))) or nil
  local pts = {}
  local first = math.max(1, pi_ - 2)
  for i = first, #marks do
    local m = marks[i]
    if m.s > prog + AHEAD then break end
    if (not joinS or m.s >= joinS) and m.c == here.c then pts[#pts + 1] = { m = m, s = m.s } end
  end
  if joinS and pts[1] then
    local j = pts[1].m
    local D = math.sqrt((j.x - here.x) ^ 2 + (j.y - here.y) ^ 2)
    local n = math.ceil(D / spec.gap)
    local link = {}
    for k = 1, n - 1 do
      local f = k / n
      local p = { c = here.c, x = here.x + (j.x - here.x) * f, y = here.y + (j.y - here.y) * f, z = nil,
        dx = (j.x - here.x) / D, dy = (j.y - here.y) / D }
      link[#link + 1] = { m = p, s = j.s - D * (1 - f), link = D * f }
    end
    for k = #link, 1, -1 do table.insert(pts, 1, link[k]) end
  end
  -- the ground under each point, going on from the last one's (stairs and floors followed, not
  -- jumped), then smoothed along the line
  local zs, chainZ = {}, uz
  for i, q in ipairs(pts) do
    local m = q.m
    local gz = NS.Paths and NS.Paths.GroundAt and NS.Paths.GroundAt(m.c, m.x, m.y, m.z or chainZ)
    if gz then chainZ = gz end
    zs[i] = gz
  end
  local sm = uz and smoothHeights(zs, #pts, spec.gap)
  local shownTurn = false
  local scr = {}
  for i, q in ipairs(pts) do
    local m = q.m
    local a
    if q.link then a = 0.8 * math.min(1, q.link / 2.5)        -- the link fades in from your feet
    else a = alphaAt(q.s) end
    q.ground = sm and math.max(-12, math.min(12, sm[i] - uz)) or select(3, relOf(m))
    if a > 0.01 then
      local x, z = relOf(m)
      local sx, sy, scale = project(x, z, camBack, camUp, w, h, q.ground)
      if sx and sx > -80 and sx < w + 80 and sy > -80 and sy < h + 80 then
        scr[#scr + 1] = { sx, sy, scale, a, m, q.s, q }
      end
    end
  end
  -- a point `yd` along the line (world point and its height step), between the laid points
  local function along(yd)
    for i = 2, #pts do
      local p, q = pts[i - 1], pts[i]
      if q.s >= yd then
        local f = (q.s > p.s) and math.max(0, math.min(1, (yd - p.s) / (q.s - p.s))) or 1
        local pm, qm = p.m, q.m
        return { c = pm.c, x = pm.x + (qm.x - pm.x) * f, y = pm.y + (qm.y - pm.y) * f,
          dx = qm.dx or pm.dx, dy = qm.dy or pm.dy }, (p.ground or 0) + ((q.ground or 0) - (p.ground or 0)) * f
      end
    end
    local l = pts[#pts]
    if l then return l.m, l.ground or 0 end
  end
  -- screen spot of a world point (with a height step), or nil
  local function spot(p, ground)
    local x, z = relOf(p)
    return project(x, z, camBack, camUp, w, h, ground)
  end
  -- which way the walk runs on screen at world point p: the angle to turn an "up" texture by
  local function screenTurn(p, ground, sx, sy)
    local q = { c = p.c, x = p.x + (p.dx or 0) * 1.5, y = p.y + (p.dy or 0) * 1.5 }
    local nx, ny = spot(q, ground)
    return nx and (math.atan2(ny - sy, nx - sx) - math.pi / 2) or 0
  end
  local function put(tex, glow, sx, sy, w_, h_, rot, col, a, glowA, glowW, glowH)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy)
    tex:SetSize(w_, h_)
    tex:SetRotation(rot or 0)
    tex:SetVertexColor(col[1], col[2], col[3], a)
    tex:Show()
    if glowA and glowA > 0 then
      glow:ClearAllPoints()
      glow:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy)
      glow:SetSize(glowW or w_ * 2.4, glowH or h_ * 1.1)
      glow:SetVertexColor(c[1], c[2], c[3], a * glowA)
      glow:Show()
    else
      glow:Hide()
    end
  end
  local function nextMark()
    if used >= SMAX then return nil end
    used = used + 1
    return sMark(used)
  end
  G.wayPoint = nil
  do local wp = along(prog + 10) if wp then G.wayPoint = wp end end

  if G.onlyBeacons then
    -- in the quest area: nothing but the beacons (below)
  elseif style == "footprints" then
    -- left, right, left... laid on the ground (fixed), shown step by step ahead of you
    -- all prints of the next 14 yd show; a light steps along them, one print after the other
    local span = 14
    local step = calm and -100 or ((t * 9) % (span + 4))
    for _, p in ipairs(scr) do
      local m, ms = p[5], p[6]
      local din = ms - (prog + 1.5)
      if din >= 0 and din <= span and not p[7].link then
        local side = (math.floor(ms / spec.gap + 0.5) % 2 == 0) and 1 or -1
        local fp = { c = m.c, x = m.x - (m.dy or 0) * 0.3 * side, y = m.y + (m.dx or 0) * 0.3 * side, dx = m.dx, dy = m.dy }
        local sx, sy, scale = spot(fp, p[7].ground)
        if sx then
          local lit = math.exp(-((din - step) / 1.6) ^ 2)
          local a = p[4] * (0.55 + 0.45 * lit) * math.min(1, (span - din) / 3 + 0.2)
          local tex, glow = nextMark()
          if not tex then break end
          tex:SetTexture(MEDIA .. "footprint")
          local size = math.max(8 * k, math.min(48 * k, scale * 0.75))
          put(tex, glow, sx, sy, size, size, screenTurn(fp, p[7].ground, sx, sy), c, a, 0.25, size * 1.6, size)
          lastShown = { sx, sy, scale, a }
        end
      end
    end
  elseif style == "comet" then
    -- a streak runs from you to the stop every few seconds (with reduce motion: a short still one)
    -- runs the length of the line in about 1.6 s, then a pause; every 3.2 s
    local tail = 16
    local phase = t % 3.2
    local head = calm and (prog + 16) or (phase < 1.8 and (prog + 1 + (phase / 1.8) * (AHEAD + tail)) or -1e9)
    local prev
    for _, p in ipairs(scr) do
      local ms = p[6]
      if ms <= head and ms >= head - tail then
        local f = (ms - (head - tail)) / tail
        local a = p[4] * f * (calm and 0.5 or 1)
        if prev and canLine ~= false and sLine(1) and usedL < SMAX and ms - prev[6] <= spec.gap * 1.6 then
          usedL = usedL + 1
          local l, g = sLine(usedL)
          local sc = (prev[3] + p[3]) / 2
          l:SetStartPoint("BOTTOMLEFT", frame, prev[1], prev[2])
          l:SetEndPoint("BOTTOMLEFT", frame, p[1], p[2])
          l:SetThickness(math.max(2, math.min(30 * k, sc * 0.6)))
          l:SetVertexColor(c[1], c[2], c[3], 0.95 * a)
          l:Show()
          g:SetStartPoint("BOTTOMLEFT", frame, prev[1], prev[2])
          g:SetEndPoint("BOTTOMLEFT", frame, p[1], p[2])
          g:SetThickness(math.max(6, math.min(70 * k, sc * 1.8)))
          g:SetVertexColor(c[1], c[2], c[3], 0.2 * a)
          g:Show()
        elseif canLine == false then
          local tex, glow = nextMark()
          if tex then
            tex:SetTexture(MEDIA .. "dot")
            local size = math.max(4 * k, math.min(30 * k, p[3] * 0.4))
            put(tex, glow, p[1], p[2], size, size * 0.55, 0, c, a, 0.3)
          end
        end
        prev = p
      end
    end
    if prev then
      -- the bright head
      local tex, glow = nextMark()
      if tex then
        tex:SetTexture(MEDIA .. "glow")
        local size = math.max(14 * k, math.min(90 * k, prev[3] * 1.2))
        put(tex, glow, prev[1], prev[2], size, size * 0.6, 0, { 1, 0.95, 0.75 }, calm and 0.5 or 1, 0.5, size * 2.2, size * 1.1)
      end
    end
    local near10 = along(prog + 8)
    if near10 then
      local sx, sy, scale = spot(near10, select(2, along(prog + 8)))
      if sx then lastShown = { sx, sy, scale, 1 } end
    end
  elseif style == "nextturn" then
    -- a short stub of arrows ahead of you
    for _, p in ipairs(scr) do
      local ms = p[6]
      if ms >= prog + 2 and ms <= prog + 6 then
        local tex, glow = nextMark()
        if not tex then break end
        tex:SetTexture(MEDIA .. "chevron")
        local size = math.max(10 * k, math.min(56 * k, p[3] * 0.6))
        put(tex, glow, p[1], p[2], size, size, screenTurn(p[5], p[7].ground, p[1], p[2]), c, p[4] * (1 - (ms - prog - 2) / 6), 0.28)
        lastShown = { p[1], p[2], p[3], p[4] }
      end
    end
    -- the next turn: a big arrow painted round it, and a sign over it
    local tn
    for _, x in ipairs(turns) do
      if not x.stop and x.s > prog + 1.5 and x.s < prog + spec.reach and x.c == here.c then tn = x break end
    end
    G.nextTurn = tn
    if tn then
      local pulse = calm and 1 or (0.85 + 0.15 * math.sin(t * 5))
      local lastP
      for _, p in ipairs(scr) do
        local ms = p[6]
        if ms >= tn.s - 5 and ms <= tn.s + 4.5 then
          local tex, glow = nextMark()
          if not tex then break end
          tex:SetTexture(MEDIA .. "chevron")
          local size = math.max(12 * k, math.min(80 * k, p[3] * 0.95))
          put(tex, glow, p[1], p[2], size, size, screenTurn(p[5], p[7].ground, p[1], p[2]), c, pulse, 0.35)
          lastP = p
        end
      end
      if lastP then
        -- the arrow's head, bigger, at the end of the bend
        local tex, glow = nextMark()
        if tex then
          tex:SetTexture(MEDIA .. "chevron")
          local size = math.max(18 * k, math.min(120 * k, lastP[3] * 1.6))
          put(tex, glow, lastP[1], lastP[2], size, size, screenTurn(lastP[5], lastP[7].ground, lastP[1], lastP[2]), { 1, 0.9, 0.5 }, pulse, 0.4)
        end
      end
      local gz = select(2, along(tn.s)) or 0
      local sx, sy = spot(tn, gz + 2.6)
      if sx and turnLabel then
        turnLabel:SetText(("%s  ·  %d yd"):format(tn.left and "Turn left" or "Turn right", math.max(0, tn.s - prog)))
        turnLabel:SetTextColor(c[1], c[2], c[3])
        turnLabel:ClearAllPoints()
        turnLabel:SetPoint("BOTTOM", frame, "BOTTOMLEFT", sx, sy)
        turnPill:ClearAllPoints()
        turnPill:SetPoint("TOPLEFT", turnLabel, "TOPLEFT", -8, 4)
        turnPill:SetPoint("BOTTOMRIGHT", turnLabel, "BOTTOMRIGHT", 8, -4)
        turnLabel:Show() turnPill:Show()
        shownTurn = true
      end
    end
  elseif style == "compass" then
    -- a ring around your feet, an arrowhead on it pointing the way (to the walk ~6 yd ahead)
    local fx, fy, fscale = project(0, 0, camBack, camUp, w, h, 0)
    local wp, wg = along(prog + 6)
    if fx then
      local R = 1.8
      local ex = project(R, 0, camBack, camUp, w, h, 0)
      local _, ny = project(0, R, camBack, camUp, w, h, 0)
      local _, by = project(0, -R, camBack, camUp, w, h, 0)
      local rw = ex and (ex - fx) * 2 or fscale * R * 2
      local rh = (ny and by) and math.abs(ny - by) or rw * 0.45
      local tex, glow = nextMark()
      if tex then
        tex:SetTexture(MEDIA .. "target")
        put(tex, glow, fx, (ny and by) and (ny + by) / 2 or fy, rw * 1.35, rh * 1.35, 0, c, 0.9, 0.25, rw * 1.7, rh * 1.7)
      end
      if wp then
        local x, z = relOf(wp)
        local d = math.sqrt(x * x + z * z)
        if d > 0.5 then
          local ux, uz2 = x / d, z / d
          local ax, ay, as = project(ux * (R + 0.4), uz2 * (R + 0.4), camBack, camUp, w, h, 0)
          local bx, by2 = project(ux * (R + 1.6), uz2 * (R + 1.6), camBack, camUp, w, h, 0)
          if ax then
            local arrow, ag = nextMark()
            if arrow then
              arrow:SetTexture(MEDIA .. "chevron")
              local size = math.max(16 * k, math.min(90 * k, as * 1.5))
              local rot = bx and (math.atan2(by2 - ay, bx - ax) - math.pi / 2) or 0
              put(arrow, ag, ax, ay, size, size, rot, { 1, 0.88, 0.4 }, 1, 0.35)
            end
          end
        end
      end
      -- the distance goes under the ring
      lastShown = { fx, ((ny and by) and math.min(ny, by) or fy) - 40 * k, fscale, 1, below = true }
    end
  elseif style == "wisp" then
    -- Where the wisp wants to be: 7.5 yd ahead of you along the way you'd walk (the walk itself,
    -- or straight toward where you'd join it when you're off to the side).
    local function onWalk(sv)
      sv = math.max(0, math.min(sv, (laid.len or sv)))
      local lo, hi = 1, #marks
      while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if marks[mid].s <= sv then lo = mid else hi = mid end
      end
      local p, q = marks[lo], marks[hi]
      local f = (q.s > p.s) and math.max(0, math.min(1, (sv - p.s) / (q.s - p.s))) or 0
      return p.x + (q.x - p.x) * f, p.y + (q.y - p.y) * f
    end
    -- It stays ON the walk (the route's own path round walls and corners), a set distance ahead
    -- of how far along it you are. That distance is measured along the walk, not in a straight
    -- line, so at a corner it waits round the corner instead of cutting through the wall, and as
    -- it is tied to your progress it moves exactly as fast as you do and never drops behind.
    -- It leads 7.5 yd ahead of you, so it's clearly showing the way (not trailing beside you).
    -- Indoors (cities, buildings, caves), when there's no walking route or you're off it, the
    -- straight way can cross a wall, so there it keeps closer: 3.5 yd.
    -- Outdoors it leads 12 yd ahead, so from the camera it plainly sits out in front. When you're
    -- facing away from it (more than 60 degrees off) it moves out to 15 yd and beckons with a
    -- trail of sparks from you to it. Indoors (cities, buildings, caves), where the straight way
    -- can cross a wall, it keeps closer: 3.5 yd when there's no walking route, 7.5 on one.
    local indoors = IsIndoors and NS.Open(IsIndoors()) or false
    local straight = laid.straight and laid.route == laid.straight.route
    local W0 = laid.wisp
    local away = false
    if W0 and W0.x and W0.c == here.c then
      local vx, vy = W0.x - here.x, W0.y - here.y
      local L = math.sqrt(vx * vx + vy * vy)
      if L > 1 then
        local cosA = (vx * ch + vy * sh) / L
        -- a little give either way, so it doesn't flick between the two
        if W0.away then away = cosA < 0.7 else away = cosA < 0.5 end
      end
    end
    -- How far ahead: about 1.4 seconds of travel at your speed (on foot ~10 yd, mounted up to
    -- 18 yd), a little further when you're facing away. Standing still counts as walking pace.
    local okS, spd = pcall(GetUnitSpeed or function() return 0 end, "player")
    spd = okS and NS.Open(spd) or 0
    if type(spd) ~= "number" or spd < 7 then spd = 7 end
    local LEAD = math.max(10, math.min(18, spd * 1.4)) + (away and 3 or 0)
    local MINLEAD = 6
    if indoors then LEAD, MINLEAD = straight and 3.5 or 7.5, 3 end
    -- Settings > Line > Wisp distance: Close / Normal / Far
    local wd = SwiftLevelerDB and SwiftLevelerDB.wispDistance
    local mult = (wd == "close" and 0.6) or (wd == "far" and 1.5) or 1
    if indoors and mult > 1 then mult = 1 end   -- never further indoors: it would cut through walls
    LEAD, MINLEAD = LEAD * mult, MINLEAD * math.min(mult, 1)
    local LINK = indoors and 3.5 or LEAD
    local now = t
    local W_ = laid.wisp
    if not W_ or W_.c ~= here.c or W_.route ~= laid.route then
      W_ = { c = here.c, route = laid.route, lead = LEAD, at = now, trail = {}, trailAt = now }
      laid.wisp = W_
    end
    local dt = math.max(0, math.min(0.1, now - W_.at))
    W_.at = now
    local len = laid.len or (marks[#marks] and marks[#marks].s) or 0
    local tx, ty
    local jx, jy, D
    if joinS then
      jx, jy = onWalk(joinS)
      D = math.sqrt((jx - here.x) ^ 2 + (jy - here.y) ^ 2)
    end
    if straight and to and to.x and to.c == here.c then
      -- No walking route: just the way to the stop from where you are now (not back onto the
      -- line from where you were when this step began, which pointed off to the side).
      local vx, vy = to.x - here.x, to.y - here.y
      local L = math.sqrt(vx * vx + vy * vy)
      W_.lead = W_.lead + (LEAD - W_.lead) * (1 - math.exp(-dt / 0.3))
      local lead = math.min(W_.lead, L)
      if L > 0.01 then tx, ty = here.x + vx / L * lead, here.y + vy / L * lead else tx, ty = to.x, to.y end
    elseif joinS and D > LINK then
      -- off the walk: it waits just ahead of you on the short link toward where you'd rejoin it
      tx, ty = here.x + (jx - here.x) / D * LINK, here.y + (jy - here.y) / D * LINK
      W_.lead = MINLEAD
    else
      local base = joinS and (joinS - D) or prog
      -- the lead eases back to its length after a jump, but never below MINLEAD
      W_.lead = W_.lead + (LEAD - W_.lead) * (1 - math.exp(-dt / 0.3))
      W_.lead = math.max(MINLEAD, W_.lead)
      local sv = math.min(len, base + W_.lead)
      -- At a bend, it waits at the corner (2 yd into the new direction) instead of already being
      -- round it off to the side, and moves on once you're at the corner. turns are the places
      -- the walk bends more than ~35 degrees.
      for _, tn in ipairs(turns or {}) do
        if not tn.stop and tn.s > base + 3 then
          if tn.s + 2 < sv then sv = math.max(base + MINLEAD * 0.5, tn.s + 2) W_.atTurn = true else W_.atTurn = false end
          break
        end
      end
      tx, ty = onWalk(sv)
    end
    -- a very short glide only when it switches between the link and the walk (no corner cutting:
    -- the glide is ~0.1 s, far shorter than the time to walk past a corner)
    if W_.x and ((W_.x - tx) ^ 2 + (W_.y - ty) ^ 2) < 400 then
      local e = 1 - math.exp(-dt / 0.06)
      W_.x, W_.y = W_.x + (tx - W_.x) * e, W_.y + (ty - W_.y) * e
    else
      W_.x, W_.y = tx, ty
    end
    W_.away = away
    G.wispAt = { x = W_.x, y = W_.y, lead = W_.lead, away = away }     -- for /sl why and the tests
    -- the ground under it, eased too (no hopping over bumps)
    local gz = NS.Paths and NS.Paths.GroundAt and NS.Paths.GroundAt(here.c, W_.x, W_.y, W_.z or uz)
    if gz then
      W_.z = W_.z and (W_.z + (gz - W_.z) * (1 - math.exp(-dt / 0.4))) or gz
    elseif not W_.z then
      W_.z = uz
    end
    local ground = (W_.z and uz) and math.max(-12, math.min(12, W_.z - uz)) or 0
    -- a slow, small bob
    local bob = calm and 0 or 0.1 * math.sin(now * 2.2)
    -- a short trail of where it has been (a point every 0.08 s)
    if now - W_.trailAt >= 0.08 then
      W_.trailAt = now
      table.insert(W_.trail, 1, { x = W_.x, y = W_.y, g = ground + 1.7 + bob })
      if #W_.trail > 5 then table.remove(W_.trail) end
    end
    local WARM = { 1, 0.86, 0.5 }
    -- facing away: sparks run from you out to it, "this way"
    if away and not calm then
      for i = 0, 3 do
        local f = ((now * 0.9) + i / 4) % 1
        local fx, fy = here.x + (W_.x - here.x) * f, here.y + (W_.y - here.y) * f
        local sx, sy, scale = spot({ c = here.c, x = fx, y = fy }, ground * f + 0.4 + 1.3 * f)
        if sx then
          local tex, glow = nextMark()
          if tex then
            tex:SetTexture(MEDIA .. "spark")
            local size = math.max(6 * k, math.min(22 * k, scale * 0.2))
            put(tex, glow, sx, sy, size, size, now * 2 + i, WARM, 0.7 * math.sin(f * math.pi), 0)
          end
        end
      end
    end
    -- the trail: a few small twinkles drifting behind, fading out
    for i = #W_.trail, 2, -1 do
      local tp = W_.trail[i]
      local sx, sy, scale = spot({ c = here.c, x = tp.x, y = tp.y }, tp.g)
      if sx then
        local tex, glow = nextMark()
        if tex then
          tex:SetTexture(MEDIA .. "spark")
          local size = math.max(6 * k, math.min(26 * k, scale * 0.22)) * (1 - i * 0.1)
          put(tex, glow, sx, sy, size, size, calm and 0 or (now * 1.5 + i), WARM, 0.55 * (1 - i / 6), 0)
        end
      end
    end
    local wp = { c = here.c, x = W_.x, y = W_.y }
    local pulse = calm and 1 or (0.92 + 0.08 * math.sin(now * 3))
    local gx, gy, gscale = spot(wp, ground)
    if gx then
      local tex, glow = nextMark()          -- a soft pool of its light on the ground
      if tex then
        tex:SetTexture(MEDIA .. "halo")
        local size = math.max(24 * k, math.min(150 * k, gscale * 1.6))
        put(tex, glow, gx, gy, size, size * 0.35, 0, WARM, 0.22 * pulse, 0)
      end
    end
    local sx, sy, scale = spot(wp, ground + 1.7 + bob)
    if sx then
      local size = math.max(9 * k, math.min(56 * k, scale * 0.45))
      local halo, hg = nextMark()            -- the wide warm halo
      if halo then
        halo:SetTexture(MEDIA .. "halo")
        put(halo, hg, sx, sy, size * 3.4, size * 3.4, 0, WARM, 0.42 * pulse, 0)
      end
      local core, cg = nextMark()            -- the bright core
      if core then
        core:SetTexture(MEDIA .. "orb")
        put(core, cg, sx, sy, size, size, 0, { 1, 0.97, 0.88 }, pulse, 0)
      end
      lastShown = { sx, sy + size * 1.2, scale, 1 }
    end
  end
  -- Beacons over the objective's spawn spots far away (50-350 yd), where name plates (and so
  -- the markers on the mobs themselves) don't reach: a pillar of light with the kill or loot
  -- icon. Spots close together count once; at most 8, nearest first.
  local usedB = 0
  if db.objectiveBeacons ~= false and cur.kind == "do" and cur.id and here then
    local bc = G.beaconCache
    local key = cur.id .. ":" .. tostring(cur.open and #cur.open or 0)
    if not bc or bc.key ~= key or t - bc.at > 1.5 then
      local P = NS.Planner
      local entry = NS.Core.state.log and NS.Core.state.log[cur.id]
      local did = (entry and entry.dataId) or cur.id
      local okP, pts = pcall(P.objectivePoints, did, cur.open)
      local list = {}
      if okP and type(pts) == "table" then
        for _, p in ipairs(pts) do
          local pt = p.pt
          if pt and pt.c == here.c then
            local dd = math.sqrt((pt.x - here.x) ^ 2 + (pt.y - here.y) ^ 2)
            if dd >= 50 and dd <= 350 then list[#list + 1] = { pt = pt, d = dd } end
          end
        end
      end
      table.sort(list, function(a, b) return a.d < b.d end)
      local chosen = {}
      for _, e in ipairs(list) do
        local near = false
        for _, c in ipairs(chosen) do
          if (c.pt.x - e.pt.x) ^ 2 + (c.pt.y - e.pt.y) ^ 2 < 400 then near = true break end
        end
        if not near then
          chosen[#chosen + 1] = e
          if #chosen >= 8 then break end
        end
      end
      local loot = false
      for _, line in ipairs(cur.open or {}) do
        if type(line) == "string" and not line:find("slain") then loot = true end
      end
      bc = { key = key, at = t, spots = chosen, icon = loot and "loot" or "kill" }
      G.beaconCache = bc
    end
    G.beacons = #bc.spots
    for _, e in ipairs(bc.spots) do
      local gz = NS.Paths and NS.Paths.GroundAt and NS.Paths.GroundAt(here.c, e.pt.x, e.pt.y, uz)
      local g = (gz and uz) and math.max(-40, math.min(40, gz - uz)) or 0
      local bx, by, scale = spot(e.pt, g)
      local tx2, ty2 = spot(e.pt, g + 9)
      if bx and tx2 then
        -- fade in from 50 yd, out toward 350 yd
        local dd = math.sqrt((e.pt.x - here.x) ^ 2 + (e.pt.y - here.y) ^ 2)
        local a = math.min(1, (dd - 50) / 25) * math.min(1, (350 - dd) / 80)
        if a > 0.02 then
          usedB = usedB + 1
          local beam = sBeam(usedB)
          local hgt = math.max(24, math.abs(ty2 - by))
          beam:ClearAllPoints()
          beam:SetPoint("BOTTOM", frame, "BOTTOMLEFT", bx, by)
          beam:SetSize(math.max(6, math.min(26, scale * 1.4)), hgt)
          beam:SetVertexColor(1, 0.82, 0.3, 0.75 * a)
          beam:Show()
          local icon, ig = nextMark()
          if icon then
            icon:SetTexture(MEDIA .. bc.icon)
            local sz = math.max(14, math.min(30, scale * 2.2))
            put(icon, ig, tx2, ty2 + sz * 0.5, sz, sz, 0, { 1, 0.85, 0.35 }, a, 0.5, sz * 2.4, sz * 2.4)
          end
        end
      end
    end
  else
    G.beacons = 0
  end
  for i = used + 1, #smarks do smarks[i]:Hide() sglows[i]:Hide() end
  for i = usedL + 1, #slines do slines[i]:Hide() sglowLines[i]:Hide() end
  for i = usedB + 1, #sbeams do sbeams[i]:Hide() end
  if not shownTurn and turnLabel then turnLabel:Hide() turnPill:Hide() end
  return lastShown
end

---------------------------------------------------------------------------------------------
-- The exact camera. Addons aren't told where the camera points, so the line assumes it looks
-- the way you face, tilted the usual amount. When the game has its own waypoint marker
-- (C_Navigation: the marker the game itself draws over a waypoint, at that spot's place on the
-- screen), we put a hidden waypoint on the route ahead and read where the game draws it. From
-- that we work out how far the camera is turned from your facing and how far it tilts, so the
-- line is drawn where the route really is, even while you swing the camera around.
---------------------------------------------------------------------------------------------
local cal = { yaw = 0, pitch = nil, zs = nil, seen = -1e9, placedAt = -1e9, phase = "far",
  reads = 0, err = nil, errNear = nil, errFar = nil, lastErr = nil, tried = false }
G.cal = cal

-- The camera settings the line uses when the game's marker can't tell us: your own calibration
-- (/sl calibrate), or the usual ones.
local function manualPitch()
  return PITCH + math.rad(tonumber(SwiftLevelerDB and SwiftLevelerDB.lineTilt) or 0)
end
local function manualDist()
  local v = tonumber(SwiftLevelerDB and SwiftLevelerDB.lineDist)
  return (v and v >= 0.3 and v <= 1.6) and v or 1
end
G.ManualPitch, G.ManualDist = manualPitch, manualDist

local function navReady()
  return type(C_Navigation) == "table" and type(C_Navigation.GetFrame) == "function"
    and C_Map and C_Map.SetUserWaypoint and C_Map.GetMapPosFromWorldPos and C_Map.GetBestMapForUnit
    and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
end
G.NavReady = navReady

-- Measuring runs for the exact line, and for the accuracy check (which measures even with the
-- exact line off, to show how far the plain guess is).
local function calOn()
  local db = SwiftLevelerDB
  if not db or db.blizzardPin or not navReady() then return false end
  return db.exactLine ~= false or G.checkMode
end
local function calApplies()
  return SwiftLevelerDB and SwiftLevelerDB.exactLine ~= false and not G.calMode
end

local function hideBlizzardMarker(hide)
  if SuperTrackedFrame and SuperTrackedFrame.SetAlpha then
    -- the accuracy check shows the game's own marker next to ours
    pcall(SuperTrackedFrame.SetAlpha, SuperTrackedFrame, (hide and not G.checkMode) and 0 or 1)
  end
end

function G.StopExact()
  if cal.ours then
    if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    hideBlizzardMarker(false)
  end
  cal.ours, cal.placed, cal.yaw, cal.pitch, cal.zs = nil, nil, 0, nil, nil
end

-- Height of the ground at a world point, from the walking maps (nil when not known).
local function groundZ(pt, refZ)
  if not pt or not pt.x then return nil end
  if NS.Paths and NS.Paths.GroundAt then return NS.Paths.GroundAt(pt.c, pt.x, pt.y, refZ or pt.z) end
  return pt.z
end

-- Put our marker on `pt` (a world point with height z, or nil). `phase` says which one it is:
-- "near" (about 12 yd ahead: tells the camera's real distance) or "far" (20+ yd: its turn and tilt).
local function placeMarker(pt, now, phase)
  if now - cal.placedAt < 0.8 then return end
  -- a waypoint you set yourself stays yours
  if not cal.ours and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then cal.blocked = true return end
  cal.blocked = nil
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
  local uz = NS.Paths and NS.Paths.PlayerZ and NS.Paths.PlayerZ()
  local z = groundZ(pt, pt.z or uz) or pt.z
  cal.ours, cal.placed, cal.placedAt, cal.phase = true, { c = pt.c, x = pt.x, y = pt.y, z = z }, now, phase or "far"
  cal.tried = true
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
G.MarkerOnScreen = function() if frame then return markerOnScreen() end end

-- Where our own sums put the marker's spot, with the camera as the line now uses it.
local function predict(pt, facing, zoom, pitch, yaw, w, h)
  local ox, oy = NS.UI.Offset(pt)
  if not ox then return nil end
  local d = math.sqrt(ox * ox + oy * oy)
  local uz = NS.Paths and NS.Paths.PlayerZ and NS.Paths.PlayerZ()
  local ground = (pt.z and uz) and math.max(-15, math.min(15, pt.z - uz)) or 0
  local r = math.atan2(-ox, -oy) - facing - yaw
  local cb, cu = zoom * math.cos(pitch), zoom * math.sin(pitch) + bodyH
  local sx, sy = project(-math.sin(r) * d, math.cos(r) * d, cb, cu, w, h, ground)
  return sx, sy, d, ground
end
G.Predict = predict
G._project = project

-- Work out the camera from where the marker is drawn: its turn (yaw, from your facing) and tilt
-- from the far marker, and its real distance (walls and slopes pull it in closer than your zoom
-- setting) from the near one. Also keeps how far the line was off (for the report and the check).
local function calibrate(now, facing, zoomSet, w, h)
  if not cal.placed then return end
  local sx, sy = markerOnScreen()
  if not sx then return end
  cal.lastSeen = now
  local applies = calApplies()
  local pitchNow = (applies and cal.pitch) or manualPitch()
  local zsNow = (applies and cal.zs) or manualDist()
  local yawNow = applies and cal.yaw or 0
  local px, py, d, ground = predict(cal.placed, facing, zoomSet * zsNow, pitchNow, yawNow, w, h)
  if not px or d < 7 then return end
  -- how far off the line was just now, in pixels at a 1080-high screen
  local e = math.sqrt((px - sx) ^ 2 + (py - sy) ^ 2) * 1080 / h
  cal.lastErr, cal.reads, cal.errAt = e, cal.reads + 1, now
  cal.err = cal.err and (cal.err * 0.9 + e * 0.1) or e
  if cal.phase == "near" then cal.errNear = cal.errNear and (cal.errNear * 0.85 + e * 0.15) or e
  else cal.errFar = cal.errFar and (cal.errFar * 0.85 + e * 0.15) or e end
  cal.mx, cal.my, cal.qx, cal.qy = sx, sy, px, py
  if not applies then cal.seen = now return end
  -- the readings come every frame and wobble by a pixel; follow them over a fraction of a
  -- second (time-based, the same at any frame rate) so the line doesn't shake
  -- (at most a frame's worth: after a pause between readings it must not catch up in one go)
  local dt = math.max(1 / 120, math.min(0.05, now - (cal.calT or now)))
  cal.calT = now
  local function ease(tau) return 1 - math.exp(-dt / tau) end
  local ox, oy = NS.UI.Offset(cal.placed)
  local bearing = math.atan2(-ox, -oy)
  local function at(yaw, pt, zs)
    local r = bearing - facing - yaw
    local z = zoomSet * (zs or zsNow)
    local cb, cu = z * math.cos(pt), z * math.sin(pt) + bodyH
    return project(-math.sin(r) * d, math.cos(r) * d, cb, cu, w, h, ground)
  end
  local pitch = pitchNow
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
  if cal.phase == "near" and d < 30 then
    -- the camera's real distance: the near marker's height on the screen, with that tilt
    local zlo, zhi = 0.25, 1.4
    local _, ylo = at(yaw, pitch, zlo)
    local _, yhi = at(yaw, pitch, zhi)
    if ylo and yhi and (ylo - sy) * (yhi - sy) <= 0 then
      for _ = 1, 24 do
        local mid = (zlo + zhi) / 2
        local _, ym = at(yaw, pitch, mid)
        if not ym then break end
        if (ym - sy) * (ylo - sy) > 0 then zlo, ylo = mid, ym else zhi = mid end
      end
      local z = (zlo + zhi) / 2
      local z0 = cal.zs or manualDist()             -- blend in from what the line used so far
      cal.zs = z0 + (z - z0) * ease(0.6)
      cal.zsAt, cal.zoomAt = now, zoomSet
    end
  else
    -- tilt: the far marker's height on the screen, with that yaw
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
      local p0 = cal.pitch or manualPitch()
      cal.pitch = p0 + (p - p0) * ease(0.5)
    end
  end
  local dy = yaw - cal.yaw
  dy = (dy + math.pi) % (2 * math.pi) - math.pi
  -- tiny changes are the marker's own pixel rounding: leave them
  if math.abs(dy) > 0.002 then cal.yaw = cal.yaw + dy * ease(0.12) end
  cal.seen = now
end

-- A spot `yards` along the walk ahead of you (the walking route, or straight toward `aim`).
local function spotAhead(cur, aim, here, yards)
  local route = NS.Paths and NS.Paths.RouteAhead and NS.Paths.RouteAhead(cur.target.pt)
  local prev = here
  local left = yards
  if route then
    for i = 1, #route do
      local q = route[i]
      if q.c == here.c and q.x then
        local len = math.sqrt((q.x - prev.x) ^ 2 + (q.y - prev.y) ^ 2)
        if len >= left and len > 0 then
          local t = left / len
          local z = (prev.z and q.z) and (prev.z + (q.z - prev.z) * t) or q.z
          return { c = here.c, x = prev.x + (q.x - prev.x) * t, y = prev.y + (q.y - prev.y) * t, z = z }
        end
        left = left - len
        prev = q
      end
    end
  end
  local tx, ty = aim.x - here.x, aim.y - here.y
  local len = math.sqrt(tx * tx + ty * ty)
  if len < yards or len == 0 then return nil end
  return { c = here.c, x = here.x + tx / len * yards, y = here.y + ty / len * yards, z = nil }
end

-- Which marker to show next: near and far in turn, each kept until the game has drawn it (or a
-- couple of seconds pass), moved on when you walk up to it.
local function steerMarker(now, cur, aim)
  local here = NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos
  if not here or not here.x then return end
  local P = NS.Planner
  local pd = cal.placed and P.dist(here, cal.placed) or nil
  local read = cal.placed and (cal.seen or -1e9) > cal.placedAt + 0.15
  local stale = now - cal.placedAt > 2.5
  local passed = pd and ((cal.phase == "near" and pd < 7) or (cal.phase == "far" and (pd < 15 or pd > 90)))
  if cal.placed and not read and not stale and not passed then return end
  if cal.placed and read and now - cal.placedAt < 1.0 and not passed then return end
  local want = (cal.placed and cal.phase == "far") and "near" or "far"
  local spot
  if want == "near" then
    spot = spotAhead(cur, aim, here, 12)
    if not spot then want = "far" end
  end
  if want == "far" then
    local mark = aim ~= cur.target.pt and aim or cur.target.pt
    local md = P.dist(here, mark) or 0
    if md >= 20 then spot = mark
    else spot = spotAhead(cur, aim, here, 25) end
  end
  if spot then placeMarker(spot, now, want) end
end

-- How far ahead the static styles reach. Errors grow with distance, so the line only reaches far
-- when it's known to be right: 60 yd while the game's marker shows it within ~25 px, 45 yd when
-- you've calibrated it yourself, else 30 yd. It grows and shrinks gently, not in jumps.
local aheadNow, aheadAt = 30, nil
function G.Ahead()
  local now = GetTime and GetTime() or 0
  local db = SwiftLevelerDB or {}
  local want = 30
  if calApplies() and now - (cal.seen or -1e9) < 2 and cal.err and cal.err < 25 then
    want = AHEAD
  elseif (tonumber(db.lineTilt) or 0) ~= 0 or manualDist() ~= 1 then
    want = 45
  end
  local dt = aheadAt and math.max(0, math.min(0.5, now - aheadAt)) or 0
  aheadAt = now
  if aheadNow < want then aheadNow = math.min(want, aheadNow + 15 * dt)
  elseif aheadNow > want then aheadNow = math.max(want, aheadNow - 15 * dt) end
  return aheadNow
end

-- One line for the report: is the exact camera reading the game's marker, and how far off.
function G.CalReport()
  local db = SwiftLevelerDB or {}
  local now = GetTime and GetTime() or 0
  local state
  if not navReady() then state = "not available in this game client (no waypoint marker API)"
  elseif db.blizzardPin then state = "off (the map pin option uses the waypoint)"
  elseif db.exactLine == false then state = "off (Exact ground line unticked)"
  elseif cal.blocked then state = "waiting (your own map waypoint is set)"
  elseif not cal.tried then state = "not started yet"
  elseif not cal.lastSeen then state = "on, but the game's marker was never seen"
  elseif now - cal.lastSeen > 3 then state = ("on, marker last seen %ds ago"):format(now - cal.lastSeen)
  else state = "on, reading the marker" end
  local function n(v, f) return v and (f or "%d"):format(v) or "-" end
  local bh, lh, rs = G.Body()
  if G.Ahead then G.Ahead() end
  return ("Exact camera: %s. Reads %d; off by %s px now, %s px on average (near %s, far %s). Tilt %s deg, turn %s deg, camera distance x%s. Manual: tilt %s, distance x%s. Body x%s, pivot %.1f yd. Static line %d yd ahead on %s (%s loops cut)."):format(
    state, cal.reads or 0, n(cal.lastErr), n(cal.err), n(cal.errNear), n(cal.errFar),
    n(cal.pitch and math.deg(cal.pitch)), n(cal.yaw and math.deg(cal.yaw)), n(cal.zs, "%.2f"),
    tostring(db.lineTilt or 0), ("%.2f"):format(manualDist()), rs and ("%.2f"):format(rs) or "?", bh or 0, aheadNow,
    G.staticRoute or "-", tostring(NS.Paths and NS.Paths.untangleCut or 0))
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

---------------------------------------------------------------------------------------------
-- Calibrate (/sl calibrate): for when the game's marker can't measure the camera. Rings at your
-- feet and 10 and 20 yards ahead; you nudge the height and distance until the first ring sits
-- around your character's feet and the far ones lie flat. Saved as lineTilt / lineDist.
---------------------------------------------------------------------------------------------
local calUI, calRings, checkUI

local function ring(i)
  calRings = calRings or {}
  if not calRings[i] then
    local r = frame:CreateTexture(nil, "OVERLAY")
    r:SetTexture(MEDIA .. "target")
    r:SetBlendMode("ADD")
    calRings[i] = r
  end
  return calRings[i]
end
local function hideCalRings()
  if calRings then for _, r in pairs(calRings) do r:Hide() end end
end

local function drawCalMode(elapsedTotal)
  local w, h = frame:GetWidth(), frame:GetHeight()
  if not w or w < 10 or not h or h < 10 then return end
  hideAll()
  readCamera(elapsedTotal)
  readBody()
  local zoom = math.max(2, (GetCameraZoom and GetCameraZoom()) or 8) * manualDist()
  local pitch = manualPitch()
  local camBack, camUp = zoom * math.cos(pitch), zoom * math.sin(pitch) + bodyH
  local k = h / 768
  local spots = { { 0, 0, 1.2, { 0.3, 1, 0.5 } }, { 0, 10, 2.4, GOLD }, { 0, 20, 2.4, GOLD } }
  for i, sp in ipairs(spots) do
    local sx, sy, scale = project(sp[1], sp[2], camBack, camUp, w, h, 0)
    local r = ring(i)
    if sx then
      local size = math.max(16 * k, math.min(260 * k, scale * sp[3]))
      r:ClearAllPoints()
      r:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy)
      r:SetSize(size * 1.9, size)
      r:SetVertexColor(sp[4][1], sp[4][2], sp[4][3], 0.95)
      r:Show()
    else
      r:Hide()
    end
  end
  -- dots straight ahead, every 2 yards
  local used = 0
  for z = 2, 24, 2 do
    local sx, sy, scale = project(0, z, camBack, camUp, w, h, 0)
    if sx then
      used = used + 1
      local t, g = sMark(used)
      local size = math.max(5 * k, math.min(30 * k, scale * 0.3))
      t:SetTexture(MEDIA .. "dot") t:SetRotation(0)
      t:ClearAllPoints() t:SetPoint("CENTER", frame, "BOTTOMLEFT", sx, sy)
      t:SetSize(size, size * 0.55) t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9) t:Show()
      g:Hide()
    end
  end
  for i = used + 1, #smarks do smarks[i]:Hide() sglows[i]:Hide() end
end

local function calText()
  local db = SwiftLevelerDB
  return ("Height %+d   ·   Distance x%.2f"):format(tonumber(db.lineTilt) or 0, manualDist())
end

function G.OpenCalibrate()
  if not frame then create() end
  if not calUI then
    local f = CreateFrame("Frame", "SwiftLevelerLineCalibrate", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(400, 214)
    f:SetPoint("TOP", UIParent, "TOP", 0, -70)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      f:SetBackdropColor(0.05, 0.06, 0.09, 0.95)
      f:SetBackdropBorderColor(0.35, 0.45, 0.6, 1)
    end
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -12)
    title:SetText("Calibrate the ground line")
    local tip = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tip:SetPoint("TOPLEFT", 14, -38)
    tip:SetWidth(372)
    tip:SetJustifyH("LEFT")
    tip:SetText("Stand on flat ground with the camera behind you (don't drag it). 1. Move the green ring with Lower/Higher until it sits around your character's feet. 2. Then use Closer/Farther until the gold rings and dots lie flat on the ground, not tilted. The exact ground line (the game's marker) still corrects it where it can.")
    local val = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    val:SetPoint("TOP", 0, -112)
    f.val = val
    local function nudge(key, d)
      local db = SwiftLevelerDB
      if key == "lineTilt" then
        db.lineTilt = math.max(-15, math.min(25, (tonumber(db.lineTilt) or 0) + d))
      else
        db.lineDist = math.max(0.3, math.min(1.6, math.floor((manualDist() + d) * 100 + 0.5) / 100))
      end
      val:SetText(calText())
    end
    local btn = NS.UI.FlatButton
    local defs = {
      { "Lower", -150, -136, function() nudge("lineTilt", -1) end },
      { "Higher", -50, -136, function() nudge("lineTilt", 1) end },
      { "Closer", 50, -136, function() nudge("lineDist", -0.05) end },
      { "Farther", 150, -136, function() nudge("lineDist", 0.05) end },
      { "Reset", -55, -176, function() SwiftLevelerDB.lineTilt, SwiftLevelerDB.lineDist = 0, nil val:SetText(calText()) end },
      { "Done", 55, -176, function() G.CloseCalibrate() end },
    }
    for _, d in ipairs(defs) do
      local b = btn(f, d[1], 92)
      b:SetPoint("TOP", f, "TOP", d[2], d[3])
      b:SetScript("OnClick", d[4])
    end
    f:SetScript("OnHide", function() G.calMode = false hideCalRings() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "SwiftLevelerLineCalibrate") end
    calUI = f
  end
  calUI.val:SetText(calText())
  G.calMode = true
  calUI:Show()
end

function G.CloseCalibrate()
  G.calMode = false
  hideCalRings()
  if calUI then calUI:Hide() end
end

---------------------------------------------------------------------------------------------
-- Accuracy check (/sl linecheck): the game's own marker stays visible, our sums put a cyan ring
-- where we think the same spot is, and the gap is written next to it.
---------------------------------------------------------------------------------------------
function G.ToggleCheck(on)
  if on == nil then on = not G.checkMode end
  G.checkMode = on and true or false
  if not G.checkMode then
    if checkUI then checkUI.ring:Hide() checkUI.text:Hide() checkUI.info:Hide() end
    if cal.ours then hideBlizzardMarker(true) end
    if SwiftLevelerDB and SwiftLevelerDB.exactLine == false and cal.ours then G.StopExact() end
  end
  return G.checkMode
end

function G.HideCheckUI()
  if checkUI then checkUI.ring:Hide() checkUI.text:Hide() checkUI.info:Hide() end
end

local function drawCheck(facing, zoom, pitch, camBack, camUp, w, h, k)
  if not checkUI then
    checkUI = {}
    checkUI.ring = frame:CreateTexture(nil, "OVERLAY")
    checkUI.ring:SetTexture(MEDIA .. "target")
    checkUI.ring:SetBlendMode("ADD")
    checkUI.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    checkUI.info = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    checkUI.info:SetWidth(900)
  end
  local info
  local px, py, sx, sy
  if cal.placed then
    px, py = predict(cal.placed, facing, zoom, pitch, 0, w, h)
    sx, sy = markerOnScreen()
  end
  if px then
    local size = 46 * k
    checkUI.ring:ClearAllPoints()
    checkUI.ring:SetPoint("CENTER", frame, "BOTTOMLEFT", px, py)
    checkUI.ring:SetSize(size * 1.9, size)
    checkUI.ring:SetVertexColor(0.3, 0.9, 1, 0.95)
    checkUI.ring:Show()
    local gap = sx and math.sqrt((px - sx) ^ 2 + (py - sy) ^ 2) * 1080 / h
    checkUI.text:SetText(gap and ("|cff66ddffSwift Leveler|r  %d px from the game's marker (%s)"):format(gap, cal.phase or "?")
      or "|cff66ddffSwift Leveler|r  (the game's marker isn't on screen)")
    checkUI.text:ClearAllPoints()
    checkUI.text:SetPoint("TOP", frame, "BOTTOMLEFT", px, py - size * 0.6)
    checkUI.text:Show()
  else
    checkUI.ring:Hide() checkUI.text:Hide()
  end
  local db = SwiftLevelerDB
  if not navReady() then
    info = "Accuracy check: this game client has no waypoint marker to measure against. Use /sl calibrate to set the line by eye."
  elseif db.blizzardPin then
    info = "Accuracy check: turn off \"map pin\" (the line uses the waypoint to measure)."
  elseif cal.blocked then
    info = "Accuracy check: remove your own map waypoint so the line can place its marker."
  else
    info = ("Accuracy check (%s): average %s px, near %s, far %s. The cyan ring should sit on the game's marker. /sl linecheck to stop."):format(
      db.exactLine ~= false and "exact line on" or "exact line off: plain guess",
      cal.err and ("%d"):format(cal.err) or "-", cal.errNear and ("%d"):format(cal.errNear) or "-",
      cal.errFar and ("%d"):format(cal.errFar) or "-")
  end
  checkUI.info:SetText(info)
  checkUI.info:ClearAllPoints()
  checkUI.info:SetPoint("TOP", frame, "TOPLEFT", w / 2, -120 * k)
  checkUI.info:Show()
end

local REMOVED = { dots = true, crumbs = true, trail = true, wave = true, beacons = true }
function G.Update(elapsedTotal)
  local db = SwiftLevelerDB
  if db and REMOVED[db.lineStyle] then db.lineStyle = "arrows" end
  if G.calMode and db then
    if not frame then create() end
    G.reason = "you're calibrating the line (/sl calibrate)"
    drawCalMode(elapsedTotal)
    return
  end
  local cur = NS.Core.current
  -- G.reason says why nothing is drawn (for /sl why); nil while the line shows.
  local why
  if not db then why = "settings not loaded yet"
  elseif db.guide == "arrow" then why = "the guide is set to Arrow only. Type /sl guide line (or pick Ground line in /sl settings)"
  elseif SwiftLevelerCharDB.hidden then why = "Swift Leveler is hidden. Type /sl to show it"
  elseif SwiftLevelerCharDB.paused then why = "the guide is paused (/sl pause to go on)"
  elseif not cur then why = "there is no current step yet (still reading quest data, or nothing to do at your level)"
  elseif not cur.target then why = "the current step has no place to go to"
  elseif NS.Paths and NS.Paths.SPFActive() then why = "Shortest Path Forever is drawing the way. Turn off \"Walking route by Shortest Path Forever\" in /sl settings to use Swift Leveler's line"
  end
  -- On a flight path: nothing to steer, so the line and the arrow wait until you land.
  local taxi = UnitOnTaxi and NS.Open(UnitOnTaxi("player")) or false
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
  readBody()
  local zoomNow = (GetCameraZoom and GetCameraZoom()) or 8
  -- First person: the camera's angle isn't known, so the arrow takes over (UI.lua shows it).
  local fp = zoomNow < 0.8
  if fp ~= G.firstPerson then
    G.firstPerson = fp
    if NS.UI and NS.UI.ApplyVisibility then NS.UI.ApplyVisibility() end
  end
  if fp then G.reason = "the camera is in first person: zoom out a little (the arrow shows meanwhile)" hideAll() return end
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
      hideAll()
      -- the line goes, but beacons still show the spots past name plate range
      if db.objectiveBeacons ~= false then G.onlyBeacons = true else G.beacons = 0 return end
    else
      G.onlyBeacons = false
    end
  else
    G.inArea = false
    G.onlyBeacons = false
  end
  local zoom = math.max(2, zoomNow)
  local w, h = frame:GetWidth(), frame:GetHeight()
  if not w or w < 10 or not h or h < 10 then G.reason = "the game view has no size yet" hideAll() return end
  -- The exact camera, when the game's waypoint marker can tell us (see above).
  if calOn() and not G.calMode then
    pcall(calibrate, elapsedTotal, facing, zoom, w, h)
    pcall(steerMarker, elapsedTotal, cur, aim)
    -- Marker out of sight for a while, or the camera distance is old (8 s) or you zoomed a lot
    -- since: glide back to your own camera settings over about a second, never in one jump.
    local dtU = math.max(0, math.min(0.25, elapsedTotal - (cal.updT or elapsedTotal)))
    cal.updT = elapsedTotal
    local back = 1 - math.exp(-dtU / 0.8)
    if elapsedTotal - cal.seen > 1.5 then
      cal.yaw = cal.yaw + (0 - cal.yaw) * back
      if cal.pitch then
        local mp = manualPitch()
        cal.pitch = cal.pitch + (mp - cal.pitch) * back
        if math.abs(cal.pitch - mp) < 0.002 then cal.pitch = nil end
      end
    end
    if cal.zs and ((cal.zoomAt and math.abs(zoom - cal.zoomAt) > math.max(1.5, cal.zoomAt * 0.2))
        or elapsedTotal - (cal.zsAt or 0) > 8) then
      local md = manualDist()
      cal.zs = cal.zs + (md - cal.zs) * back
      if math.abs(cal.zs - md) < 0.005 then cal.zs = nil end
    end
  elseif cal.ours then
    G.StopExact()
  end
  local applies = calApplies()
  if not applies then cal.yawUse = 0 else cal.yawUse = cal.yaw or 0 end
  facing = facing + (cal.yawUse or 0)
  local bearing = math.atan2(-dx, -dy)
  local rel = bearing - facing
  rel = (rel + math.pi) % (2 * math.pi) - math.pi   -- -pi..pi, positive = to your left

  local pitch = (applies and cal.pitch) or manualPitch()
  zoom = zoom * ((applies and cal.zs) or manualDist())
  local camBack, camUp = zoom * math.cos(pitch), zoom * math.sin(pitch) + bodyH
  G.reason = nil
  local k = h / 768                                  -- sizes follow the screen, not the UI scale
  local near = realDist < 15

  -- World axes check (x north, y west) against the map's offset to the stop, for the ground heights.
  do
    local here = NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos
    local to = cur.target.pt
    if here and here.x and to.x and to.c == here.c and tdx and realDist > 20 then
      local ex, ey = -(to.y - here.y), -(to.x - here.x)
      G.axesOk = math.abs(ex - tdx) + math.abs(ey - tdy) < math.max(10, realDist * 0.1)
    end
  end
  local lastShown
  local staticStyle = STATIC[db.lineStyle] and db.lineStyle or nil
  local here0 = NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos
  if staticStyle and here0 and here0.x then
    for i = 1, N do marks[i]:Hide() glows[i]:Hide() end
    local ok, res = pcall(drawStatic, staticStyle, cur, here0, facing, camBack, camUp, w, h, k,
      near and GREEN or GOLD, elapsedTotal, tdx, tdy)
    if ok then lastShown = res else hideStatic() G.staticError = res end
    if G.onlyBeacons then
      G.reason = "you're in the quest area: the marked targets and beacons show what to kill or loot"
      return
    end
  else
  hideStatic()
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
  -- The ground under each arrow, from the walking maps: from your own height on, point by point.
  local here1 = NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos
  local uz = easedPlayerZ()
  if uz and here1 and here1.x and NS.Paths.GroundAt and G.axesOk ~= false then
    local chainZ = uz
    local ch, sh = math.cos(facing), math.sin(facing)
    local zs, n = {}, 0
    for i = 1, N + 1 do
      local p = pts[i]
      if not p then break end
      -- back from "x right, z ahead" to the world (x north, y west)
      local left = -p[1]
      local wx = here1.x + p[2] * ch - left * sh
      local wy = here1.y + p[2] * sh + left * ch
      local gz = NS.Paths.GroundAt(here1.c, wx, wy, chainZ)
      if gz then chainZ = gz end
      n = i
      zs[i] = gz
    end
    -- the ground right under your feet starts the line (the arrows begin there)
    table.insert(zs, 1, uz)
    local sm = smoothHeights(zs, n + 1, STEP)
    if sm then
      for i = 1, n do pts[i][4] = math.max(-12, math.min(12, sm[i + 1] - uz)) end
    end
  end
  for i = 1, N do
    local p, q = pts[i], pts[i + 1]
    local t, g = marks[i], glows[i]
    local sx, sy, scale
    if p then sx, sy, scale = project(p[1], p[2], camBack, camUp, w, h, p[4]) end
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
      t:SetTexture(MEDIA .. "chevron")
      -- point the chevron along the line as it appears on screen
      local nx, ny = sx, sy + 1
      if q then
        local qx, qy = project(q[1], q[2], camBack, camUp, w, h, q[4])
        if qx then nx, ny = qx, qy end
      end
      t:SetRotation(math.atan2(ny - sy, nx - sx) - math.pi / 2)
      -- flattened a little, as if lying on the ground
      t:SetSize(size, size)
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
  end -- moving styles

  -- Beacon at the stop when it's close enough to be on the line.
  local c = near and GREEN or GOLD
  if realDist <= (staticStyle and G.Ahead() or REACH) and (aim == cur.target.pt or staticStyle) then
    local ex, ez, eg = -math.sin(rel) * dist, math.cos(rel) * dist, 0
    if staticStyle and tdx then
      -- the stop itself (the static line runs all the way there), at its own height
      local r = math.atan2(-tdx, -tdy) - facing
      ex, ez = -math.sin(r) * realDist, math.cos(r) * realDist
      local uz = easedPlayerZ()
      local tp = cur.target.pt
      local tz = (NS.Paths.GroundAt and NS.Paths.GroundAt(tp.c, tp.x, tp.y, tp.z or uz)) or tp.z
      if uz and tz then eg = math.max(-12, math.min(12, tz - uz)) end
    end
    local sx, sy, scale = project(ex, ez, camBack, camUp, w, h, eg)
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

  -- Edge pointer: when the way on is off screen (you faced away, say in a fight), an arrow at the
  -- edge of the view points to it.
  if db.edgePointer ~= false and not near then
    local x, z
    local wp = staticStyle and G.wayPoint
    if wp and here0 and here0.x then
      local nx, wy = wp.x - here0.x, wp.y - here0.y
      local ch, sh = math.cos(facing), math.sin(facing)
      z = nx * ch + wy * sh
      x = -(-nx * sh + wy * ch)
    else
      local d = math.min(dist, 12)
      x, z = -math.sin(rel) * d, math.cos(rel) * d
    end
    local sx, sy = project(x, z, camBack, camUp, w, h, 0)
    local m = 60 * k
    local off = not sx or sx < m or sx > w - m or sy < m or sy > h - m
    if off and (x * x + z * z) > 1 then
      local len = math.sqrt(x * x + z * z)
      local dx, dy = x / len, z / len                -- on screen: ahead is up
      local cx, cy = w / 2, h / 2
      local kx = dx ~= 0 and (w / 2 - 80 * k) / math.abs(dx) or 1e9
      local ky = dy ~= 0 and (h / 2 - 90 * k) / math.abs(dy) or 1e9
      local kk = math.min(kx, ky)
      local ex, ey = cx + dx * kk, cy + dy * kk
      local pulse = db.reduceMotion and 1 or (0.8 + 0.2 * math.sin(elapsedTotal * 6))
      local size = 64 * k
      edgeArrow:ClearAllPoints()
      edgeArrow:SetPoint("CENTER", frame, "BOTTOMLEFT", ex, ey)
      edgeArrow:SetSize(size, size)
      edgeArrow:SetRotation(math.atan2(dy, dx) - math.pi / 2)
      edgeArrow:SetVertexColor(1, 0.86, 0.35, pulse)
      edgeArrow:Show()
      edgeGlow:ClearAllPoints()
      edgeGlow:SetPoint("CENTER", frame, "BOTTOMLEFT", ex, ey)
      edgeGlow:SetSize(size * 2.2, size * 2.2)
      edgeGlow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.35 * pulse)
      edgeGlow:Show()
      edgeLabel:SetText("Quest this way")
      edgeLabel:SetTextColor(1, 0.9, 0.5)
      edgeLabel:ClearAllPoints()
      edgeLabel:SetPoint("CENTER", frame, "BOTTOMLEFT", ex - dx * 70 * k, ey - dy * 70 * k)
      edgeLabel:Show()
    else
      hideEdge()
    end
  else
    hideEdge()
  end

  if G.checkMode then pcall(drawCheck, facing, zoom, pitch, camBack, camUp, w, h, k)
  elseif checkUI then G.HideCheckUI() end

  -- Distance on a small tag just past the visible line.
  if lastShown and db.lineLabel ~= false then
    local walk = (not near and NS.Paths and NS.Paths.RouteYards) and NS.Paths.RouteYards(cur.target.pt) or nil
    local d = (walk and walk > realDist) and walk or realDist
    local text = near and "Here" or (d < 1000 and ("%d yd"):format(d) or ("%.1fk yd"):format(d / 1000))
    if not near and db.lineEta ~= false then
      -- the game hides some numbers in combat ("secret" values): fall back to run speed
      local speed = GetUnitSpeed and select(1, GetUnitSpeed("player")) or 0
      if not speed or (issecretvalue and issecretvalue(speed)) or type(speed) ~= "number" or speed < 1 then speed = 7 end
      local secs = d / speed
      if secs >= 5 then
        text = text .. (secs < 60 and (" · %ds"):format(secs) or (" · %d:%02d"):format(secs / 60, secs % 60))
      end
    end
    label:SetText(text)
    label:SetTextColor(c[1], c[2], c[3])
    label:ClearAllPoints()
    label:SetPoint("BOTTOM", frame, "BOTTOMLEFT", lastShown[1], lastShown[2] + (lastShown.below and 0 or 14))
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
  ticker:SetScript("OnUpdate", NS.Guard("ground line", function(_, e)
    total = total + e
    acc = acc + e
    if acc < 0.016 then return end
    acc = 0
    G.Update(total)
  end, 3))
end

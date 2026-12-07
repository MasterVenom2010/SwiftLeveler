local W, H = 1600, 900
local function tex() local t = {} setmetatable(t, { __index = function() return function() end end }) return t end
CreateFrame = function()
  local f = setmetatable({}, { __index = function() return function() end end })
  f.CreateTexture = function() return tex() end
  f.CreateFontString = function() return tex() end
  f.GetWidth = function() return W end
  f.GetHeight = function() return H end
  f.GetEffectiveScale = function() return 1 end
  f.GetLeft = function() return 0 end
  f.GetBottom = function() return 0 end
  f.SetScript = function() end
  return f
end
WorldFrame = { GetEffectiveScale = function() return 1 end }
UIParent = { GetEffectiveScale = function() return 1 end, IsShown = function() return true end }
GetCVar = function() return nil end
SwiftLevelerDB = { guide = "line", lineLabel = false, lineTilt = 0 }
SwiftLevelerCharDB = {}
local POS = { c = 1, x = 0, y = 0 }
local AIM = { c = 1, x = 30, y = -40, z = nil }
local TARGET = { c = 1, x = 300, y = -400 }
NS = { Core = { current = { kind = "pickup", target = { pt = TARGET }, name = "x" }, state = { pos = POS }, MarkOwnPin = function() end }, UI = {} }
NS.UI.Offset = function(p) return p.x - POS.x, p.y - POS.y end
NS.Planner = { dist = function(a, b) if not a or not b then return nil end return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end }
NS.Paths = { Steer = function() return AIM end, Route = function() return nil end, RouteAhead = function() return nil end, SPFActive = function() return false end, PlayerZ = function() return nil end }
FACING = -1.2
GetPlayerFacing = function() return FACING end
GetCameraZoom = function() return 12 end
UnitOnTaxi = function() return false end
-- the game's waypoint marker: drawn where the TRUE camera would put the placed point
TRUE_YAW, TRUE_PITCH = 0.45, 0.62
local placed
C_Map = { SetUserWaypoint = function(p) placed = p end, GetMapPosFromWorldPos = function(c, v, m) return m, { x = v.x, y = v.y } end,
  GetBestMapForUnit = function() return 1413 end, HasUserWaypoint = function() return placed ~= nil end, ClearUserWaypoint = function() placed = nil end }
CreateVector2D = function(x, y) return { x = x, y = y } end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
local function trueScreen(p)
  local ox, oy = p.x - POS.x, p.y - POS.y
  local d = math.sqrt(ox * ox + oy * oy)
  local r = math.atan2(-ox, -oy) - FACING - TRUE_YAW
  local x, z = -math.sin(r) * d, math.cos(r) * d
  local zoom = 12
  local camBack, camUp = zoom * math.cos(TRUE_PITCH), zoom * math.sin(TRUE_PITCH) + 1.6
  local lookY, lookZ = 1.2 - camUp, camBack
  local len = math.sqrt(lookY * lookY + lookZ * lookZ)
  local fy, fz = lookY / len, lookZ / len
  local uy, uz = fz, -fy
  local px, py, pz = x, -camUp, z + camBack
  local depth = py * fy + pz * fz
  local up = py * uy + pz * uz
  local f = H * 0.85
  return W / 2 + px / depth * f, H / 2 + up / depth * f
end
C_Navigation = { GetFrame = function()
  if not placed then return nil end
  return { GetCenter = function() return trueScreen({ x = placed.x, y = placed.y }) end, IsVisible = function() return true end, GetEffectiveScale = function() return 1 end }
end, WasClampedToScreen = function() return false end }
assert(loadfile("/home/claude/build/SwiftLeveler/GroundLine.lua"))("x", NS)
local G = NS.GroundLine
for i = 1, 30 do G.Update(i * 0.1 + 2) end
print(("solved yaw %.3f (true %.3f)  pitch %s (true %.3f)"):format(G.cal.yaw, TRUE_YAW, G.cal.pitch and ("%.3f"):format(G.cal.pitch) or "nil", TRUE_PITCH))
TRUE_YAW = -0.8; FACING = 0.0
for i = 31, 60 do G.Update(i * 0.1 + 2) end
print(("after swinging the camera: yaw %.3f (true %.3f)  pitch %.3f"):format(G.cal.yaw, TRUE_YAW, G.cal.pitch or -1))
print("reason", G.reason)

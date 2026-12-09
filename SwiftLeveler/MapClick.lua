-- Swift Leveler: Alt-click anywhere on the world map and the guide leads you there (the wisp,
-- the line and the arrow), until you arrive or type /sl best to go back to your guide.

local ADDON, NS = ...

local function zoneAt(mapID, x, y)
  -- clicked on a continent or the world: the zone under the cursor
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
  if info and info.mapType and info.mapType >= 3 then return mapID, x, y end
  if C_Map.GetMapInfoAtPosition then
    local sub = C_Map.GetMapInfoAtPosition(mapID, x, y)
    if sub and sub.mapID and sub.mapID ~= mapID and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D then
      local cont, world = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
      if cont and world then
        local _, pos = C_Map.GetMapPosFromWorldPos(cont, world, sub.mapID)
        if pos then return sub.mapID, pos.x, pos.y end
      end
    end
  end
  return mapID, x, y
end

-- where the press began (the map may zoom in on the click before the button comes up)
local down
local function onDown(self, button)
  down = nil
  if button ~= "LeftButton" or not IsAltKeyDown() then return end
  local map = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
  local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
  if not (map and sc and sc.GetNormalizedCursorPosition) then return end
  local x, y = sc:GetNormalizedCursorPosition()
  if not x or x < 0 or x > 1 or y < 0 or y > 1 then return end
  down = { map = map, x = x, y = y }
end

local function onClick(self, button)
  local d = down
  down = nil
  if not d or button ~= "LeftButton" then return end
  if not (NS.Core and NS.Planner and NS.Planner.makePoint) then return end
  local map, x, y = zoneAt(d.map, d.x, d.y)
  local ok, pt = pcall(NS.Planner.makePoint, map, x * 100, y * 100)
  if not ok or not pt then
    NS.Core.msg("Can't lead you there from this map: zoom in to the zone and Alt-click again.")
    return
  end
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  local label = ("%s %.1f, %.1f"):format(info and info.name or "Map", x * 100, y * 100)
  NS.Core.GoToPoint(pt, label)
end

local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
  hooked = true
  WorldMapFrame.ScrollContainer:HookScript("OnMouseDown", onDown)
  WorldMapFrame.ScrollContainer:HookScript("OnMouseUp", onClick)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function() pcall(hook) end)

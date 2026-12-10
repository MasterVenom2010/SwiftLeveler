-- Swift Leveler: a self-check. /sl check (or Settings > About > Check my setup) lists what
-- works and what doesn't; at login it runs quietly and only speaks up about a problem.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local H = {}
NS.Health = H

local function loaded(name)
  local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  return f and f(name)
end

-- -> list of { ok = bool, text }
function H.Results()
  local out = {}
  local function add(ok, text) out[#out + 1] = { ok = ok, text = text } end
  local P = NS.Planner
  add(LibQuestieDB ~= nil or (QuestieLoader ~= nil), "Quest data (Questie)")
  local n = P and P.index and #P.index or 0
  add(n > 0, n > 0 and ("Quests ready for you: %d"):format(n) or "Quest list not built yet (it builds in the first seconds after login)")
  local maps = 0
  if P and P.DebugInfo then local s = P.DebugInfo() maps = tonumber(s:match("maps (%d+)")) or 0 end
  add(maps > 0, ("Map table: %d areas"):format(maps))
  -- walking maps: ours or Polestar's both count (they load when first needed)
  local src = NS.Paths and NS.Paths.NavSource and select(2, pcall(NS.Paths.NavSource)) or nil
  if SwiftLevelerDB and SwiftLevelerDB.usePolestarNav == false then
    add(true, "Walking maps switched off in settings")
  else
    add(type(src) == "string", type(src) == "string" and ("Walking maps (" .. src .. ")") or "Walking maps (SwiftLeveler_Nav) not found")
  end
  local _, _, race = UnitRace("player")
  local hasRoute = NS.PolestarGuides and NS.PolestarGuides.Build() ~= nil
  add(hasRoute and true or false, hasRoute and "Leveling route for your race and class" or "No leveling route for your race yet")
  add(#(NS.errors or {}) == 0, #(NS.errors or {}) == 0 and "No errors this session" or ("%d error(s) this session: /sl report"):format(#NS.errors))
  local slow = {}
  for name, ms in pairs(NS.perf or {}) do if ms > 2 then slow[#slow + 1] = ("%s %.1f ms"):format(name, ms) end end
  add(#slow == 0, #slow == 0 and "Every frame's work under budget" or ("Slow: " .. table.concat(slow, ", ")))
  if NS.Compat and NS.Compat.Problems then
    local ok, probs = pcall(NS.Compat.Problems)
    if ok and type(probs) == "table" then
      add(#probs == 0, #probs == 0 and "No conflicts with your other addons" or ("%d setting(s) clash with other addons: /sl setup"):format(#probs))
    end
  end
  return out
end

function H.Check(verbose)
  local res = H.Results()
  local bad = 0
  for _, r in ipairs(res) do if not r.ok then bad = bad + 1 end end
  if not verbose and bad == 0 then return true end
  local say = NS.Core and NS.Core.msg or print
  say(bad == 0 and "Self-check: everything works." or ("Self-check: %d thing(s) to look at."):format(bad))
  for _, r in ipairs(res) do
    if verbose or not r.ok then print(("  %s %s"):format(r.ok and "|cff33ff66OK|r" or "|cffff7766!!|r", r.text)) end
  end
  return bad == 0
end

-- Per-frame timings for the report.
function H.PerfLines()
  local t = {}
  for name, ms in pairs(NS.perf or {}) do t[#t + 1] = { name, ms } end
  table.sort(t, function(a, b) return a[2] > b[2] end)
  local out = {}
  for _, x in ipairs(t) do out[#out + 1] = ("  %s: %.2f ms a frame"):format(x[1], x[2]) end
  return out
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  C_Timer.After(20, function() pcall(H.Check, false) end)
end)

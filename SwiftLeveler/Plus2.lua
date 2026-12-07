-- Swift Leveler: gear scores from ForeverLevelingBiS or an imported Pawn scale, quest items
-- glowing in your bags (the game's bags, Baganator and EllesmereUI Bags), a quest tracker in
-- guide order, zone banners, and your race's written route worked out on its own.

local ADDON, NS = ...
local GetItemInfo = NS.API.GetItemInfo
local X = NS.Plus
local GOLD, BLUE, GRAY, GREEN, RED = "|cffffd100", "|cff66ccff", "|cff8899aa", "|cff33ff66", "|cffff6655"
local floor, max, min = math.floor, math.max, math.min
local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end

---------------------------------------------------------------------------------------------
-- Gear scores. Settings, Gear: Automatic uses ForeverLevelingBiS when it's installed (through
-- its public API, so its own weights and spec lines), else your imported Pawn scale, else
-- Swift Leveler's weights for your spec.
---------------------------------------------------------------------------------------------

function X.FLB()
  local api = ForeverLevelingBiS_API
  if type(api) == "table" and (api.version or 1) >= 2 and type(api.GetGain) == "function" then return api end
end

function X.GearSource()
  local want = SwiftLevelerDB.gearSource or "auto"
  local _, class = UnitClass("player")
  local pawn = SwiftLevelerDB.pawnScales and SwiftLevelerDB.pawnScales[class]
  if want == "flb" or (want == "auto" and X.FLB()) then
    if X.FLB() then return "flb" end
  end
  if want == "pawn" or want == "auto" then
    if pawn then return "pawn", pawn end
  end
  return "swift"
end

function X.GearSourceName()
  local src, pawn = X.GearSource()
  if src == "flb" then return "ForeverLevelingBiS" end
  if src == "pawn" then return "Pawn scale: " .. (pawn.name or "imported") end
  return "Swift Leveler (" .. (NS.More and NS.More.specName or "class weights") .. ")"
end

-- Gain from ForeverLevelingBiS: returns used, gain. used = false when it isn't the source.
-- Gains under its own upgrade line count as no upgrade, so its bag arrows and ours agree.
function X.FLBGain(link)
  if X.GearSource() ~= "flb" or not link then return false end
  local api = X.FLB()
  local ok, gain, loading = pcall(api.GetGain, link)
  if not ok or loading then return true, nil end
  if gain and gain > 0 and api.UPGRADE_GAIN and gain < api.UPGRADE_GAIN then gain = 0 end
  return true, gain
end

-- Weights from an imported Pawn scale, in Swift Leveler's stat keys.
function X.Weights()
  local src, pawn = X.GearSource()
  if src == "pawn" then return pawn.weights end
end

local PAWN = {
  Strength = "STR", Agility = "AGI", Stamina = "STA", Intellect = "INT", Spirit = "SPI", Armor = "ARMOR",
  Dps = "DPS", MeleeDps = "DPS", RangedDps = "DPS", Ap = "AP", Rap = "RAP", FeralAp = "AP",
  SpellDamage = "SP", SpellPower = "SP", Healing = "HEAL",
  HitRating = "HIT", Hit = "HIT", SpellHitRating = "SHIT", SpellHit = "SHIT",
  CritRating = "CRIT", Crit = "CRIT", SpellCritRating = "SCRIT", SpellCrit = "SCRIT",
  Mp5 = "MP5", Hp5 = "HP5", DefenseRating = "DEF", Defense = "DEF", DodgeRating = "DODGE", Dodge = "DODGE",
  ParryRating = "PARRY", Parry = "PARRY", BlockRating = "BLOCK", Block = "BLOCK", BlockValue = "BLOCKV",
}
local CLASSES = { warrior = "WARRIOR", paladin = "PALADIN", hunter = "HUNTER", rogue = "ROGUE", priest = "PRIEST",
  shaman = "SHAMAN", mage = "MAGE", warlock = "WARLOCK", druid = "DRUID" }

-- ( Pawn: v1: "Name": Class=Priest, Spec=3, Intellect=1.2, Stamina=.8, ... )
function X.ParsePawn(text)
  if type(text) ~= "string" then return nil, "empty" end
  local body = text:match("Pawn%s*:%s*v1%s*:%s*(.-)%)?%s*$")
  if not body then return nil, "That isn't a Pawn scale. It starts with ( Pawn: v1:" end
  local name = body:match('^%s*"([^"]*)"')
  local weights, n, ignored, class = {}, 0, {}, nil
  for k, v in body:gmatch("([%a_][%w_]*)%s*=%s*([%-%d%.]+)") do
    local num = tonumber(v)
    if k == "Class" then
    elseif PAWN[k] and num then
      weights[PAWN[k]] = (weights[PAWN[k]] or 0) + num
      n = n + 1
    elseif num then
      ignored[#ignored + 1] = k
    end
  end
  local c = body:match("Class%s*=%s*([%a]+)")
  if c then class = CLASSES[c:lower()] end
  if n == 0 then return nil, "No stats I know in that scale." end
  return { name = name ~= "" and name or nil, weights = weights, mapped = n, ignored = ignored, class = class }
end

function X.ImportPawn()
  X.TextDialog("Pawn scale", "Paste a Pawn scale string, like ( Pawn: v1: \"My scale\": Class=Priest, Intellect=1.5, Spirit=1, ... ). Swift Leveler then scores gear with it.", "", function(text)
    local scale, err = X.ParsePawn(text)
    if not scale then msg(err) return end
    local _, myClass = UnitClass("player")
    local class = scale.class or myClass
    SwiftLevelerDB.pawnScales = SwiftLevelerDB.pawnScales or {}
    SwiftLevelerDB.pawnScales[class] = scale
    if class == myClass and not X.FLB() then SwiftLevelerDB.gearSource = SwiftLevelerDB.gearSource == "swift" and "pawn" or SwiftLevelerDB.gearSource end
    msg(("Imported %s for %s: %d stats%s."):format(GOLD .. (scale.name or "the scale") .. "|r", class:lower(), scale.mapped,
      #scale.ignored > 0 and (" (left out: " .. table.concat(scale.ignored, ", ") .. ")") or ""))
    if NS.Hub.IsShown() then NS.Hub.Refresh() end
  end)
end

-- The Gear page's head: where scores come from, and the buttons to change it.
local baseGear = X.GearPage
function X.GearPage(items)
  items[#items + 1] = { header = "Scores from", right = X.GearSourceName() }
  local cur = SwiftLevelerDB.gearSource or "auto"
  local opts = { { "auto", "Automatic" }, { "flb", "ForeverLevelingBiS" }, { "pawn", "Pawn scale" }, { "swift", "Swift Leveler" } }
  for _, o in ipairs(opts) do
    local note = ""
    if o[1] == "flb" and not X.FLB() then note = GRAY .. "  (not installed)|r" end
    if o[1] == "pawn" then
      local _, class = UnitClass("player")
      local s = SwiftLevelerDB.pawnScales and SwiftLevelerDB.pawnScales[class]
      note = s and (GRAY .. "  (" .. (s.name or "imported") .. ")|r") or (GRAY .. "  (none imported)|r")
    end
    items[#items + 1] = { text = (cur == o[1] and (GREEN .. "> ") or "   ") .. o[2] .. (cur == o[1] and "|r" or "") .. note, small = true,
      onClick = function() SwiftLevelerDB.gearSource = o[1] NS.Hub.Refresh() end }
  end
  items[#items + 1] = { text = GOLD .. "Import a Pawn scale|r", small = true, onClick = X.ImportPawn,
    tip = "Paste a scale from Pawn, a guide site or a friend. It's used when Scores from is Pawn scale, or Automatic without ForeverLevelingBiS." }
  baseGear(items)
end
NS.Hub.AddSection("gear", "Gear", X.GearPage)

---------------------------------------------------------------------------------------------
-- Quest items glowing in your bags: items a quest in your log needs, items that start a quest,
-- and the item the current step uses.
---------------------------------------------------------------------------------------------

local glowCache, glowAt = {}, 0
local function wanted(itemID)
  if not itemID or SwiftLevelerDB.bagGlow == false then return false end
  if GetTime() - glowAt > 2 then wipe(glowCache) glowAt = GetTime() end
  local v = glowCache[itemID]
  if v ~= nil then return v end
  v = false
  if X.QuestNeeds(itemID) then v = true end
  if not v then
    local _, _, _, IDB = NS.Planner.Entities()
    local starts = IDB and NS.Planner.get(IDB, itemID, "startQuest")
    local st = NS.Core.state
    if starts and starts ~= 0 and not (st.done and st.done[starts]) and not (st.log and st.log[starts]) then v = true end
  end
  if not v then
    local cur = NS.Core.current
    local use = cur and NS.Extras and NS.Extras.CurrentItem and NS.Extras.CurrentItem()
    if use and use == itemID then v = true end
  end
  glowCache[itemID] = v
  return v
end
X.BagWanted = wanted

local glows = setmetatable({}, { __mode = "k" })
local function setGlow(button, on)
  local g = glows[button]
  if on and not g then
    g = button:CreateTexture(nil, "OVERLAY", nil, 2)
    g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    g:SetBlendMode("ADD")
    g:SetVertexColor(1, 0.82, 0.1)
    g:SetPoint("CENTER")
    local w = button:GetWidth() or 37
    g:SetSize(w * 1.9, w * 1.9)
    glows[button] = g
  end
  if g then g:SetShown(on and true or false) end
end

local function buttonItem(button)
  local bag = button.GetBagID and button:GetBagID() or (button:GetParent() and button:GetParent():GetID())
  local slot = button:GetID()
  if not bag or not slot or not C_Container or not C_Container.GetContainerItemID then return nil end
  local ok, id = pcall(C_Container.GetContainerItemID, bag, slot)
  return ok and id or nil
end

local function paintBlizzardBags()
  local function each(frame)
    if not frame or not frame:IsShown() then return end
    if frame.EnumerateValidItems then
      for _, button in frame:EnumerateValidItems() do setGlow(button, wanted(buttonItem(button))) end
    else
      local name = frame:GetName()
      for i = 1, 40 do
        local button = name and _G[name .. "Item" .. i]
        if not button then break end
        setGlow(button, wanted(buttonItem(button)))
      end
    end
  end
  if ContainerFrameCombinedBags then each(ContainerFrameCombinedBags) end
  for i = 1, 13 do each(_G["ContainerFrame" .. i]) end
end

local function hookBagAddons()
  -- Baganator (and BagSmith, which has the same API): a corner widget with the same ring.
  local B = Baganator and Baganator.API
  if B and B.RegisterCornerWidget then
    pcall(B.RegisterCornerWidget, "Swift Leveler: quest item", "swiftleveler_quest_glow",
      function(frame, details)
        local id = details and (details.itemID or (details.itemLink and tonumber(details.itemLink:match("item:(%d+)"))))
        if not id then return nil end
        return wanted(id)
      end,
      function(itemButton)
        local f = CreateFrame("Frame", nil, itemButton)
        f:SetSize(12, 12)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, 0.82, 0.1)
        local w = itemButton:GetWidth() or 37
        t:SetSize(w * 1.9, w * 1.9)
        t:SetPoint("CENTER", itemButton, "CENTER")
        f.padding = 0
        return f
      end,
      { corner = "bottom_left", priority = 1 })
    -- Upgrade arrows from Swift Leveler, when ForeverLevelingBiS (which has its own) isn't there.
    if B.RegisterUpgradePlugin and not X.FLB() then
      pcall(B.RegisterUpgradePlugin, "Swift Leveler", "swiftleveler", function(link)
        local gain = NS.Extras.UpgradeGain(link)
        if gain == nil then return nil end
        return gain > 0
      end)
    end
  end
end

local function refreshBags()
  pcall(paintBlizzardBags)
  if Baganator and Baganator.API and Baganator.API.RequestItemButtonsRefresh then
    pcall(Baganator.API.RequestItemButtonsRefresh)
  end
end
X.RefreshBags = refreshBags

---------------------------------------------------------------------------------------------
-- Quest tracker: your quests in the order the guide will do them, with what's left and how far.
-- Click a quest to be guided to it; finished ones show in green.
---------------------------------------------------------------------------------------------

local tracker, lines = nil, {}
local MAXL = 12

local function createTracker()
  tracker = CreateFrame("Frame", "SwiftLevelerTracker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  tracker:SetSize(250, 40)
  local pos = SwiftLevelerDB.trackerPos
  if pos then tracker:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else tracker:SetPoint("RIGHT", UIParent, "RIGHT", -40, 60) end
  tracker:SetMovable(true)
  tracker:EnableMouse(true)
  tracker:RegisterForDrag("LeftButton")
  tracker:SetScript("OnDragStart", function(self) if not SwiftLevelerDB.locked then self:StartMoving() end end)
  tracker:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, b, x, y = self:GetPoint()
    SwiftLevelerDB.trackerPos = { a, b, x, y }
  end)
  NS.KeepOnScreen(tracker, function()
    SwiftLevelerDB.trackerPos = nil
    tracker:ClearAllPoints()
    tracker:SetPoint("RIGHT", UIParent, "RIGHT", -40, 60)
  end)
  NS.UI.setBackdrop(tracker, { 0.03, 0.04, 0.06, 0.6 }, { 0.16, 0.2, 0.28, 0.8 })
  local title = tracker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 8, -6)
  tracker.title = title
  for i = 1, MAXL do
    local b = CreateFrame("Button", nil, tracker)
    b:SetHeight(28)
    b:SetPoint("TOPLEFT", 6, -22 - (i - 1) * 30)
    b:SetPoint("RIGHT", -6, 0)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", 0, 0)
    b.name:SetPoint("RIGHT", -40, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.dist = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.dist:SetPoint("TOPRIGHT", 0, 0)
    b.obj = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.obj:SetPoint("TOPLEFT", 8, -13)
    b.obj:SetPoint("RIGHT", 0, 0)
    b.obj:SetJustifyH("LEFT")
    b.obj:SetWordWrap(false)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.3, 0.6, 1, 0.1)
    b:SetScript("OnClick", function(self) if self.qid then NS.Core.Focus(self.qid) end end)
    lines[i] = b
  end
  if NS.EUIS and SwiftLevelerDB.followEUI ~= false and NS.EUIS.Panel then pcall(NS.EUIS.Panel, tracker) end
end

function X.UpdateTracker()
  if SwiftLevelerDB.tracker ~= true or (SwiftLevelerCharDB and SwiftLevelerCharDB.hidden) then
    if tracker then tracker:Hide() end
    return
  end
  if not tracker then createTracker() end
  local st = NS.Core.state
  if not st or not st.log then return end
  -- Guide order first, then the rest of the log.
  local order, seen = {}, {}
  for _, s in ipairs(NS.Core.steps or {}) do
    if s.id and st.log[s.id] and not seen[s.id] then
      seen[s.id] = true
      order[#order + 1] = { id = s.id, dist = s.dist }
    end
  end
  for id in pairs(st.log) do if not seen[id] then order[#order + 1] = { id = id } end end
  local n = 0
  for _, o in ipairs(order) do
    if n >= MAXL then break end
    local e = st.log[o.id]
    n = n + 1
    local b = lines[n]
    b.qid = o.id
    local lvl = NS.Planner.QuestLevel(o.id)
    local color = e.complete and GREEN or (e.failed and RED or "|cffffffff")
    b.name:SetText(("%s%s%s|r"):format(lvl and (GRAY .. "[" .. lvl .. "] |r") or "", color, e.title or NS.Planner.QuestName(o.id) or ("Quest " .. o.id)))
    b.dist:SetText(o.dist and (o.dist < 1000 and ("%d yd"):format(o.dist) or ("%.1fk"):format(o.dist / 1000)) or "")
    if e.complete then b.obj:SetText(GREEN .. "Ready to turn in|r")
    elseif e.failed then b.obj:SetText(RED .. "Failed|r")
    else b.obj:SetText(table.concat(e.open or {}, "  ·  ")) end
    b:Show()
  end
  for i = n + 1, MAXL do lines[i]:Hide() lines[i].qid = nil end
  tracker.title:SetText(("|cff33ccffSwift|r Quests  " .. GRAY .. "%d/%d|r"):format(st.logCount or 0, st.logMax or 20))
  tracker:SetHeight(28 + n * 30)
  tracker:SetShown(n > 0)
end

---------------------------------------------------------------------------------------------
-- Zone banner: entering a zone shows its name, level range, how many quests are there for you,
-- and what the zone route says.
---------------------------------------------------------------------------------------------

local banner
local function showBanner()
  if SwiftLevelerDB.zoneBanner == false then return end
  local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local info = m and C_Map.GetMapInfo(m)
  if not info or (info.mapType and info.mapType ~= 3) then return end
  if banner and banner.map == m then return end
  if not banner then
    banner = CreateFrame("Frame", "SwiftLevelerZoneBanner", UIParent)
    banner:SetSize(520, 90)
    banner:SetPoint("TOP", UIParent, "TOP", 0, -150)
    banner:SetFrameStrata("MEDIUM")
    local bg = banner:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 1)
    if bg.SetGradient and CreateColor then
      pcall(bg.SetGradient, bg, "HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.55))
    end
    banner.bg = bg
    local line = banner:CreateTexture(nil, "ARTWORK")
    line:SetHeight(2)
    line:SetPoint("BOTTOMLEFT", 40, 0)
    line:SetPoint("BOTTOMRIGHT", -40, 0)
    line:SetColorTexture(0.2, 0.8, 1, 0.8)
    banner.title = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    banner.title:SetPoint("TOP", 0, -10)
    banner.sub = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    banner.sub:SetPoint("TOP", banner.title, "BOTTOM", 0, -6)
    banner.note = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    banner.note:SetPoint("TOP", banner.sub, "BOTTOM", 0, -4)
    banner:SetScript("OnUpdate", function(self, e)
      self.t = (self.t or 0) + e
      local a = self.t < 0.5 and self.t / 0.5 or (self.t > 5 and math.max(0, 1 - (self.t - 5) / 1) or 1)
      self:SetAlpha(a)
      if self.t > 6 then self:Hide() end
    end)
  end
  banner.map = m
  banner.title:SetText(info.name)
  local art = X.ZoneArt and X.ZoneArt(banner, m)
  banner.bg:SetAlpha(art and 0.55 or 1)
  local lv = NS.Planner.ZoneLevels and NS.Planner.ZoneLevels(m)
  local lo, hi = lv and lv[1], lv and lv[2]
  local lvl = UnitLevel("player")
  local count = 0
  for _, s in ipairs(NS.Core.steps or {}) do
    if s.target and s.target.pt and s.target.pt.m == m and (s.kind == "pickup" or s.kind == "do" or s.kind == "turnin") then count = count + 1 end
  end
  local range = lo and ("Levels %d-%d"):format(lo, hi or lo) or ""
  local col = (lo and lvl < lo - 2) and RED or ((hi and lvl > hi + 3) and GRAY or GREEN)
  banner.sub:SetText(col .. range .. "|r" .. (count > 0 and ("   ·   %d quest steps for you here"):format(count) or ""))
  local note = ""
  local set, first = X.ZoneFocus(lvl)
  if set then
    if set[m] then note = GREEN .. "On your zone route.|r"
    else
      local f = C_Map.GetMapInfo(first)
      note = GOLD .. "Your zone route says: " .. (f and f.name or "another zone") .. "|r"
    end
  end
  banner.note:SetText(note)
  banner.t = 0
  banner:SetAlpha(0)
  banner:Show()
end

---------------------------------------------------------------------------------------------
-- Your race's written route: worked out once in the background when you have none, so it's
-- ready in Guides like a hand-written guide, but for your race, class and the real map.
---------------------------------------------------------------------------------------------

local function autoRoute()
  if SwiftLevelerDB.autoRoute == false or not NS.Routes or NS.Routes.building then return end
  if UnitLevel("player") >= 58 or InCombatLockdown() then return end
  if #NS.Routes.List() > 0 then return end
  NS.Routes.Build(false, 60, function(r)
    msg("Your race's written route (1-60) is ready: open " .. GOLD .. "Guides|r and pick it to follow it step by step.")
  end)
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
  pcall(ev.RegisterEvent, ev, e)
end
local trackAt = 0
ev:SetScript("OnEvent", function(_, event)
  if not SwiftLevelerDB then return end
  if event == "PLAYER_LOGIN" then
    hookBagAddons()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags.HookScript then
      ContainerFrameCombinedBags:HookScript("OnShow", function() C_Timer.After(0.05, refreshBags) end)
    end
    for i = 1, 13 do
      local f = _G["ContainerFrame" .. i]
      if f and f.HookScript then f:HookScript("OnShow", function() C_Timer.After(0.05, refreshBags) end) end
    end
    if C_Timer.NewTicker then
      C_Timer.NewTicker(1, function()
        if GetTime() > trackAt then pcall(X.UpdateTracker) end
      end)
    end
    C_Timer.After(45, function() pcall(autoRoute) end)
  elseif event == "BAG_UPDATE_DELAYED" or event == "QUEST_LOG_UPDATE" then
    glowAt = 0
    C_Timer.After(0.1, refreshBags)
  elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(1.5, function() pcall(showBanner) end)
  end
end)

-- For tests.
X._showBanner = showBanner
X._autoRoute = autoRoute

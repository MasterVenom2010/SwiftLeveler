-- Swift Leveler: class trainer and repair stops, best quest reward, quest item button and
-- rare mob alerts.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local E = {}
NS.Extras = E

local floor, max = math.floor, math.max

local function hasFlag(mask, flag)
  if not mask or not flag or flag == 0 then return false end
  return floor(mask / flag) % 2 == 1
end

---------------------------------------------------------------------------------------------
-- Services: your class trainers and repair vendors, found once in QuestieDB.
---------------------------------------------------------------------------------------------

local CLASS_NAMES = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}

E.trainers, E.repairs = nil, nil

function E.ScanServices(onDone)
  local LQ = _G.LibQuestieDB
  local NDB = LQ and LQ.Npc
  if not NDB or not NDB.GetAllIds then return end
  local get = NS.Planner.get
  local flags = (LQ.Enum and LQ.Enum.npcFlags) or {}
  local TRAINER, REPAIR = flags.TRAINER or 16, flags.REPAIR or 16384
  local _, classToken = UnitClass("player")
  local classTrainer = (CLASS_NAMES[classToken] or "") .. " Trainer"
  local faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
  local ids = NDB.GetAllIds()
  local trainers, repairs, profTrainers, flightMasters, inns, ridingTrainers = {}, {}, {}, {}, {}, {}
  local FLIGHT, INN = flags.FLIGHT_MASTER or 8, flags.INNKEEPER or 128
  local i = 1
  local co = coroutine.create(function()
    while i <= #ids do
      local id = ids[i]
      local f = get(NDB, id, "npcFlags")
      if f and (hasFlag(f, FLIGHT) or hasFlag(f, INN)) then
        local friendly = get(NDB, id, "friendlyToFaction")
        if friendly and friendly:find(faction, 1, true) then
          if hasFlag(f, FLIGHT) then flightMasters[#flightMasters + 1] = id end
          if hasFlag(f, INN) then inns[#inns + 1] = id end
        end
      end
      if f and (hasFlag(f, TRAINER) or hasFlag(f, REPAIR)) then
        local friendly = get(NDB, id, "friendlyToFaction")
        if friendly and friendly:find(faction, 1, true) then
          local sub = get(NDB, id, "subName")
          if hasFlag(f, TRAINER) and sub == classTrainer then trainers[#trainers + 1] = id end
          local isClass = false
          for _, cn in pairs(CLASS_NAMES) do if sub and sub:find(cn .. " Trainer", 1, true) then isClass = true end end
          if hasFlag(f, TRAINER) and sub and sub:find("Riding", 1, true) then
            ridingTrainers[#ridingTrainers + 1] = id
          end
          if hasFlag(f, TRAINER) and sub and not isClass and sub:find("Trainer", 1, true) then
            profTrainers[sub] = profTrainers[sub] or {}
            table.insert(profTrainers[sub], id)
          end
          if hasFlag(f, REPAIR) then repairs[#repairs + 1] = id end
        end
      end
      i = i + 1
      if i % 300 == 0 then coroutine.yield() end
    end
  end)
  local driver = CreateFrame("Frame")
  driver:SetScript("OnUpdate", function(self)
    local ok, err = coroutine.resume(co)
    if not ok then self:SetScript("OnUpdate", nil) geterrorhandler()(err) return end
    if coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil)
      E.trainers, E.repairs, E.profTrainers = trainers, repairs, profTrainers
      E.flightMasters, E.inns, E.ridingTrainers = flightMasters, inns, ridingTrainers
      if onDone then onDone() end
    end
  end)
end

function E.NearestOf(list, pos) return E._nearestOf(list, pos) end
local function nearestOf(list, pos, label)
  if not list or not pos then return nil end
  local P = NS.Planner
  local best, bestD
  for _, id in ipairs(list) do
    local p, d = P.nearest(P.npcPoints(id), pos)
    if d and (not bestD or d < bestD) then best, bestD = p, d end
  end
  return best, bestD
end
E._nearestOf = nearestOf

local function lowestDurability()
  local low = 1
  for slot = 1, 18 do
    local cur, maxD = GetInventoryItemDurability(slot)
    if cur and maxD and maxD > 0 then low = math.min(low, cur / maxD) end
  end
  return low
end

-- Steps that should come before questing: training new spells, repairing.
function E.SpecialSteps(st)
  local out = {}
  local pos = st.pos
  if not pos then return out end
  local db = SwiftLevelerDB

  if db.repairReminder ~= false and E.repairs and lowestDurability() < 0.2 then
    local p, d = nearestOf(E.repairs, pos)
    if p then
      out[#out + 1] = { kind = "repair", name = "Repair your gear", target = p, dist = d,
        note = "Your gear is almost broken." }
    end
  end

  local level = st.level
  local trained = SwiftLevelerCharDB.trainedLevel or 0
  if db.trainReminder ~= false and E.trainers and level >= 2 and level % 2 == 0 and trained < level then
    local p, d = nearestOf(E.trainers, pos)
    -- Only send you there when it's reasonably close; otherwise it shows under Up next.
    if p then
      out[#out + 1] = { kind = "train", name = "Train new spells", target = p, dist = d,
        note = "New spells are ready at level " .. level .. ".", soft = d > 1500 }
    end
  end
  if NS.Plus and NS.Plus.FlightStep then
    local ok, f = pcall(NS.Plus.FlightStep, st)
    if ok and f then out[#out + 1] = f end
  end
  return out
end

---------------------------------------------------------------------------------------------
-- Best quest reward
---------------------------------------------------------------------------------------------

local WEIGHTS = {
  WARRIOR = { STR = 1, AGI = 0.6, STA = 0.8, ARMOR = 0.04, DPS = 3 },
  PALADIN = { STR = 1, INT = 0.5, STA = 0.7, SPI = 0.2, ARMOR = 0.03, DPS = 2.5 },
  HUNTER = { AGI = 1, INT = 0.3, STA = 0.6, ARMOR = 0.02, DPS = 2, RDPS = 3 },
  ROGUE = { AGI = 1, STR = 0.5, STA = 0.6, ARMOR = 0.02, DPS = 3 },
  PRIEST = { INT = 1, SPI = 0.8, STA = 0.6, SP = 1, ARMOR = 0.01, DPS = 0.3 },
  SHAMAN = { INT = 0.8, STR = 0.7, AGI = 0.4, STA = 0.6, SPI = 0.3, SP = 0.7, ARMOR = 0.02, DPS = 2 },
  MAGE = { INT = 1, SPI = 0.5, STA = 0.6, SP = 1, ARMOR = 0.01, DPS = 0.3 },
  WARLOCK = { INT = 1, SPI = 0.4, STA = 0.7, SP = 1, ARMOR = 0.01, DPS = 0.3 },
  DRUID = { INT = 0.8, SPI = 0.6, STA = 0.6, STR = 0.4, AGI = 0.4, SP = 0.6, ARMOR = 0.02, DPS = 1 },
}
local STATKEYS = {
  ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SP",
  ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS",
  -- Used by imported Pawn scales (Swift Leveler's own weights leave them out).
  ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP",
  ITEM_MOD_HIT_RATING_SHORT = "HIT", ITEM_MOD_CRIT_RATING_SHORT = "CRIT",
  ITEM_MOD_HIT_SPELL_RATING_SHORT = "SHIT", ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SCRIT",
  ITEM_MOD_MANA_REGENERATION_SHORT = "MP5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF", ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
  ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK", ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKV",
}
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 },
  INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}

local function canWearArmor(subclass, classToken, level)
  if subclass == 1 or subclass == 0 then return true end -- cloth, misc
  if subclass == 2 then return classToken ~= "MAGE" and classToken ~= "PRIEST" and classToken ~= "WARLOCK" end
  if subclass == 3 then
    if classToken == "WARRIOR" or classToken == "PALADIN" then return true end
    return (classToken == "HUNTER" or classToken == "SHAMAN") and level >= 40
  end
  if subclass == 4 then return (classToken == "WARRIOR" or classToken == "PALADIN") and level >= 40 end
  if subclass == 6 then return classToken == "WARRIOR" or classToken == "PALADIN" or classToken == "SHAMAN" end
  return true
end

local function getStats(link)
  if C_Item and C_Item.GetItemStats then
    local ok, t = pcall(C_Item.GetItemStats, link)
    if ok and t then return t end
  end
  if GetItemStats then
    local ok, t = pcall(GetItemStats, link)
    if ok and t then return t end
  end
  return {}
end

local function score(link, weights)
  if not link then return 0 end
  local total = 0
  for k, v in pairs(getStats(link)) do
    local key = STATKEYS[k]
    if key and weights[key] then total = total + v * weights[key] end
  end
  return total
end

-- Returns the reward index to take and a short reason, or nil when unsure.
function E.PickReward()
  local n = GetNumQuestChoices()
  if not n or n < 2 then return nil end
  local _, classToken = UnitClass("player")
  local weights = (NS.Plus and NS.Plus.Weights and NS.Plus.Weights()) or (NS.More and NS.More.SpecWeights and NS.More.SpecWeights()) or WEIGHTS[classToken] or WEIGHTS.WARRIOR
  local level = UnitLevel("player")
  local bestUp, bestUpI, bestSell, bestSellI = 0, nil, -1, nil
  -- ForeverLevelingBiS (or a Pawn scale) decides when it's the gear source.
  if NS.Plus and NS.Plus.GearSource and NS.Plus.GearSource() == "flb" then
    for i = 1, n do
      local link = GetQuestItemLink("choice", i)
      if not link then return nil end
      local used, gain = NS.Plus.FLBGain(link)
      if used and gain and gain > bestUp then bestUp, bestUpI = gain, i end
      local name, _, _, _, _, _, _, _, _, _, sellPrice = GetItemInfo(link)
      if not name then return nil end
      local value = math.max(sellPrice or 0, (NS.Plus.AHPrice and NS.Plus.AHPrice(link) or 0) * 0.8)
      if value > bestSell then bestSell, bestSellI = value, i end
    end
    if bestUpI then return bestUpI, "an upgrade for you (ForeverLevelingBiS)" end
    if bestSellI then return bestSellI, "none are upgrades, so the one worth the most" end
    return nil
  end
  for i = 1, n do
    local link = GetQuestItemLink("choice", i)
    if not link then return nil end
    local name, _, _, _, _, _, _, _, equipLoc, _, sellPrice, classID, subclassID = GetItemInfo(link)
    if not name then return nil end -- item info not loaded yet: let the player choose
    local value = math.max(sellPrice or 0, (NS.Plus and NS.Plus.AHPrice and NS.Plus.AHPrice(link) or 0) * 0.8)
    if value > bestSell then bestSell, bestSellI = value, i end
    local slots = SLOTS[equipLoc or ""]
    local wearable = slots and (classID ~= 4 or canWearArmor(subclassID, classToken, level))
    if wearable and classID == 2 then
      -- weapons: only compare with the same kind you already use
      local cur = GetInventoryItemLink("player", slots[1])
      local curSub = cur and select(13, GetItemInfo(cur))
      wearable = not cur or curSub == subclassID
    end
    if wearable then
      local new = score(link, weights)
      local worst = math.huge
      for _, slot in ipairs(slots) do
        local cur = GetInventoryItemLink("player", slot)
        worst = math.min(worst, cur and score(cur, weights) or 0)
      end
      local gain = new - worst
      if gain > bestUp then bestUp, bestUpI = gain, i end
    end
  end
  if bestUpI then return bestUpI, "an upgrade for you" end
  if bestSellI then return bestSellI, "none are upgrades, so the one worth the most" end
  return nil
end

-- How much better an item is than what you wear in that slot (by your class's stat weights).
-- Returns gain (can be negative), or nil when you can't use it or it isn't gear.
function E.UpgradeGain(link)
  if not link then return nil end
  if NS.Plus and NS.Plus.FLBGain then
    local used, gain = NS.Plus.FLBGain(link)
    if used then return gain end
  end
  local name, _, _, _, _, _, _, _, equipLoc, _, _, classID, subclassID = GetItemInfo(link)
  if not name then return nil end
  local slots = SLOTS[equipLoc or ""]
  if not slots then return nil end
  local _, classToken = UnitClass("player")
  local level = UnitLevel("player")
  if classID == 4 and not canWearArmor(subclassID, classToken, level) then return nil end
  if classID == 2 then
    local cur = GetInventoryItemLink("player", slots[1])
    local curSub = cur and select(13, GetItemInfo(cur))
    if cur and curSub ~= subclassID then return nil end
  end
  local weights = (NS.Plus and NS.Plus.Weights and NS.Plus.Weights()) or (NS.More and NS.More.SpecWeights and NS.More.SpecWeights()) or WEIGHTS[classToken] or WEIGHTS.WARRIOR
  local new = score(link, weights)
  local worst = math.huge
  for _, slot in ipairs(slots) do
    local cur = GetInventoryItemLink("player", slot)
    if cur == link then return 0 end
    worst = math.min(worst, cur and score(cur, weights) or 0)
  end
  return new - worst
end

---------------------------------------------------------------------------------------------
-- Quest item button: a button (and key binding) to use the current quest's item.
---------------------------------------------------------------------------------------------

BINDING_HEADER_SWIFTLEVELER = "Swift Leveler"
_G["BINDING_NAME_CLICK SwiftLevelerItemButton:LeftButton"] = "Use quest item"

local itemBtn, pendingItem

-- The item the quest item button holds now (an item id), for the bag glow.
function E.CurrentItem() return type(pendingItem) == "number" and pendingItem or nil end

local function findQuestItem(step)
  if step and step.spell then return "spell:" .. step.spell end
  if step and step.kind == "hearth" and (GetItemCount(6948) or 0) > 0 then return 6948 end
  if not step or not step.id or (step.kind ~= "do" and step.kind ~= "turnin") then return nil end
  local logIndex = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(step.id)
  if logIndex and GetQuestLogSpecialItemInfo then
    local link = GetQuestLogSpecialItemInfo(logIndex)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then return id end
  end
  local get = NS.Planner.get
  local QDB = NS.Planner.Entities()
  local candidates = {}
  local src = get(QDB, step.id, "sourceItemId")
  if src then candidates[#candidates + 1] = src end
  local req = get(QDB, step.id, "requiredSourceItems")
  if type(req) == "table" then for _, v in pairs(req) do candidates[#candidates + 1] = v end end
  for _, id in ipairs(candidates) do
    local spell = GetItemSpell and GetItemSpell(id)
    if spell and (GetItemCount(id) or 0) > 0 then return id end
  end
  return nil
end

E.FindQuestItem = findQuestItem

-- Under the main window, or under the card window in the card layout; or where you dragged it.
function E.AnchorItemButton()
  if not itemBtn or InCombatLockdown() then return end
  itemBtn:ClearAllPoints()
  local pos = SwiftLevelerDB.itemPos
  if pos then itemBtn:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) return end
  local cards = NS.Cards and NS.Cards.On() and NS.Cards.Frame()
  if cards then itemBtn:SetPoint("TOPRIGHT", cards, "TOPLEFT", -6, -30)
  else itemBtn:SetPoint("TOPLEFT", SwiftLevelerFrame, "BOTTOMLEFT", 0, -6) end
end

local function createItemButton()
  itemBtn = CreateFrame("Button", "SwiftLevelerItemButton", UIParent, "SecureActionButtonTemplate")
  itemBtn:SetSize(40, 40)
  itemBtn:RegisterForClicks("AnyUp", "AnyDown")
  itemBtn:SetAttribute("type", "item")
  itemBtn:SetMovable(true)
  itemBtn:RegisterForDrag("LeftButton")
  itemBtn:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() and not InCombatLockdown() then self:StartMoving() end
  end)
  itemBtn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    SwiftLevelerDB.itemPos = { p, rp, x, y }
  end)
  E.AnchorItemButton()
  NS.KeepOnScreen(itemBtn, function()
    SwiftLevelerDB.itemPos = nil
    E.AnchorItemButton()
  end)
  local icon = itemBtn:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  itemBtn.icon = icon
  local border = itemBtn:CreateTexture(nil, "OVERLAY")
  border:SetPoint("TOPLEFT", -2, 2)
  border:SetPoint("BOTTOMRIGHT", 2, -2)
  border:SetColorTexture(1, 0.82, 0.2, 0.35)
  border:SetDrawLayer("BACKGROUND")
  local count = itemBtn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  count:SetPoint("BOTTOMRIGHT", -2, 2)
  itemBtn.count = count
  local key = itemBtn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
  key:SetPoint("TOPRIGHT", -2, -2)
  itemBtn.key = key
  itemBtn:SetScript("OnEnter", function(self)
    if self.itemID then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if type(self.itemID) == "string" then GameTooltip:SetSpellByID(tonumber(self.itemID:match("%d+")))
      else GameTooltip:SetItemByID(self.itemID) end
      GameTooltip:AddLine("Swift Leveler: click to use. Shift-drag to move. Set a key in Key Bindings.", 0.4, 0.8, 1, true)
      GameTooltip:Show()
    end
  end)
  itemBtn:SetScript("OnLeave", GameTooltip_Hide)
  itemBtn:Hide()
end

function E.UpdateItemButton(step)
  if SwiftLevelerDB.itemButton == false then
    pendingItem = false
  else
    pendingItem = findQuestItem(step) or false
  end
  if InCombatLockdown() then return end -- applied after combat
  if not itemBtn then createItemButton() end
  local id = pendingItem
  if not id then
    itemBtn.itemID = nil
    itemBtn:Hide()
    return
  end
  if itemBtn.itemID ~= id then
    itemBtn.itemID = id
    if type(id) == "string" then
      -- A spell, such as a class teleport: "spell:3567"
      local spell = tonumber(id:match("%d+"))
      itemBtn:SetAttribute("type", "spell")
      itemBtn:SetAttribute("spell", spell)
      local tex = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell)) or (GetSpellTexture and GetSpellTexture(spell))
      itemBtn.icon:SetTexture(tex or 134400)
    else
      itemBtn:SetAttribute("type", "item")
      itemBtn:SetAttribute("item", "item:" .. id)
      local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
      itemBtn.icon:SetTexture(tex or 134400)
    end
  end
  local c = type(id) == "number" and GetItemCount(id) or 0
  itemBtn.count:SetText(c > 1 and c or "")
  local bind = GetBindingKey and GetBindingKey("CLICK SwiftLevelerItemButton:LeftButton")
  itemBtn.key:SetText(bind or "")
  itemBtn:Show()
end

---------------------------------------------------------------------------------------------
-- Rare mobs
---------------------------------------------------------------------------------------------

local seenRares = {}

local function rareCheck(unit)
  if SwiftLevelerDB.rareAlerts == false then return end
  local okC, class = pcall(UnitClassification, unit)
  class = okC and NS.Open(class)
  if not class or (class ~= "rare" and class ~= "rareelite") then return end
  if NS.Open(UnitIsDead(unit)) then return end
  local name = UnitName(unit)
  if not name or (issecretvalue and issecretvalue(name)) then return end
  local level = NS.Open(UnitLevel(unit))
  local key = name .. (level or "")
  if seenRares[key] and GetTime() - seenRares[key] < 300 then return end
  seenRares[key] = GetTime()
  local okG, guid = pcall(UnitGUID, unit)
  if okG and guid and not (issecretvalue and issecretvalue(guid)) then
    local kind, _, _, _, _, npcID = strsplit("-", guid)
    if kind == "Creature" and tonumber(npcID) then
      SwiftLevelerDB.rareSeen = SwiftLevelerDB.rareSeen or {}
      SwiftLevelerDB.rareSeen[tonumber(npcID)] = time()
    end
  end
  local text = ("Rare nearby: %s%s"):format(name, (level and level > 0) and (" (level " .. level .. ")") or "")
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "|cffff9933" .. text .. "|r", ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.6, b = 0.2 })
  end
  if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
  NS.Core.msg(text)
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local trainerOpen = false
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED")
ev:RegisterEvent("TRAINER_SHOW")
ev:RegisterEvent("TRAINER_CLOSED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("UPDATE_BINDINGS")
ev:SetScript("OnEvent", function(_, event, unit)
  if not SwiftLevelerDB then return end
  if event == "PLAYER_REGEN_ENABLED" or event == "BAG_UPDATE_DELAYED" or event == "UPDATE_BINDINGS" then
    if pendingItem ~= nil or event ~= "PLAYER_REGEN_ENABLED" then E.UpdateItemButton(NS.Core.current) end
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    rareCheck(unit)
  elseif event == "TRAINER_SHOW" then
    local tradeskill = IsTradeskillTrainer and IsTradeskillTrainer()
    trainerOpen = not tradeskill
  elseif event == "TRAINER_CLOSED" then
    if trainerOpen then
      SwiftLevelerCharDB.trainedLevel = UnitLevel("player")
      trainerOpen = false
      NS.Core.Replan(true)
    end
  end
end)

---------------------------------------------------------------------------------------------
-- Part 2
---------------------------------------------------------------------------------------------
do
-- Swift Leveler: talent advice, flight timer, junk selling and repairs, bag space, party sync.

local M = {}
NS.More = M

local function msg(t) NS.Core.msg(t) end

---------------------------------------------------------------------------------------------
-- Talent advice
-- Each build is a list of {talent name, ranks}. The advice is the first talent in the list you
-- can still put a point into right now, so a name the game doesn't have is simply skipped.
---------------------------------------------------------------------------------------------

local BUILDS = {
  PRIEST = { name = "Shadow leveling", list = {
    { "Wand Specialization", 5 }, { "Spirit Tap", 5 }, { "Improved Shadow Word: Pain", 2 },
    { "Shadow Focus", 3 }, { "Improved Mind Blast", 5 }, { "Mind Flay", 1 }, { "Shadow Reach", 3 },
    { "Improved Fade", 2 }, { "Shadow Weaving", 5 }, { "Vampiric Embrace", 1 }, { "Darkness", 5 },
    { "Improved Vampiric Embrace", 2 }, { "Silence", 1 }, { "Shadowform", 1 }, { "Unbreakable Will", 5 },
    { "Improved Power Word: Shield", 3 }, { "Improved Power Word: Fortitude", 2 }, { "Inner Focus", 1 },
    { "Meditation", 3 }, { "Mental Agility", 5 },
  } },
  WARRIOR = { name = "Arms leveling", list = {
    { "Deflection", 5 }, { "Improved Rend", 3 }, { "Tactical Mastery", 5 }, { "Improved Overpower", 2 },
    { "Anger Management", 1 }, { "Deep Wounds", 3 }, { "Two-Handed Weapon Specialization", 5 },
    { "Impale", 2 }, { "Axe Specialization", 5 }, { "Sweeping Strikes", 1 }, { "Polearm Specialization", 5 },
    { "Improved Hamstring", 3 }, { "Mortal Strike", 1 }, { "Cruelty", 5 }, { "Unbridled Wrath", 5 },
    { "Improved Battle Shout", 5 }, { "Enrage", 5 }, { "Flurry", 5 },
  } },
  ROGUE = { name = "Combat leveling", list = {
    { "Improved Sinister Strike", 2 }, { "Improved Gouge", 3 }, { "Lightning Reflexes", 5 },
    { "Precision", 5 }, { "Deflection", 5 }, { "Riposte", 1 }, { "Dual Wield Specialization", 5 },
    { "Blade Flurry", 1 }, { "Sword Specialization", 5 }, { "Weapon Expertise", 2 }, { "Aggression", 3 },
    { "Adrenaline Rush", 1 }, { "Malice", 5 }, { "Ruthlessness", 3 }, { "Murder", 2 }, { "Relentless Strikes", 1 },
    { "Improved Slice and Dice", 3 }, { "Lethality", 5 },
  } },
  MAGE = { name = "Frost leveling", list = {
    { "Improved Frostbolt", 5 }, { "Elemental Precision", 3 }, { "Ice Shards", 5 }, { "Permafrost", 3 },
    { "Piercing Ice", 3 }, { "Cold Snap", 1 }, { "Improved Blizzard", 3 }, { "Arctic Reach", 2 },
    { "Frost Channeling", 3 }, { "Shatter", 5 }, { "Ice Block", 1 }, { "Improved Cone of Cold", 3 },
    { "Winter's Chill", 5 }, { "Ice Barrier", 1 }, { "Arcane Subtlety", 2 }, { "Arcane Focus", 5 },
    { "Improved Arcane Missiles", 5 }, { "Arcane Concentration", 5 },
  } },
  WARLOCK = { name = "Affliction leveling", list = {
    { "Improved Corruption", 5 }, { "Improved Life Tap", 2 }, { "Improved Curse of Agony", 3 },
    { "Suppression", 5 }, { "Fel Concentration", 5 }, { "Nightfall", 2 }, { "Grim Reach", 2 },
    { "Siphon Life", 1 }, { "Shadow Mastery", 5 }, { "Amplify Curse", 1 }, { "Improved Drain Life", 5 },
    { "Dark Pact", 1 }, { "Improved Imp", 3 }, { "Demonic Embrace", 5 }, { "Improved Voidwalker", 3 },
    { "Fel Domination", 1 }, { "Fel Intellect", 5 }, { "Fel Stamina", 5 },
  } },
  HUNTER = { name = "Beast Mastery leveling", list = {
    { "Improved Aspect of the Hawk", 5 }, { "Endurance Training", 5 }, { "Thick Hide", 3 },
    { "Unleashed Fury", 5 }, { "Improved Revive Pet", 2 }, { "Pathfinding", 2 }, { "Ferocity", 5 },
    { "Intimidation", 1 }, { "Bestial Discipline", 2 }, { "Spirit Bond", 2 }, { "Frenzy", 5 },
    { "Bestial Wrath", 1 }, { "Lethal Shots", 5 }, { "Improved Concussive Shot", 5 }, { "Efficiency", 5 },
    { "Aimed Shot", 1 }, { "Mortal Shots", 5 },
  } },
  SHAMAN = { name = "Enhancement leveling", list = {
    { "Shield Specialization", 5 }, { "Thundering Strikes", 5 }, { "Improved Ghost Wolf", 2 },
    { "Improved Lightning Shield", 3 }, { "Flurry", 5 }, { "Two-Handed Axes and Maces", 1 },
    { "Anticipation", 5 }, { "Toughness", 5 }, { "Elemental Weapons", 3 }, { "Parry", 1 },
    { "Weapon Mastery", 5 }, { "Stormstrike", 1 }, { "Ancestral Knowledge", 5 }, { "Guardian Totems", 2 },
    { "Enhancing Totems", 2 }, { "Convection", 5 }, { "Concussion", 5 },
  } },
  PALADIN = { name = "Retribution leveling", list = {
    { "Benediction", 5 }, { "Improved Judgement", 2 }, { "Improved Seal of the Crusader", 3 },
    { "Seal of Command", 1 }, { "Deflection", 5 }, { "Vindication", 3 }, { "Conviction", 5 },
    { "Pursuit of Justice", 2 }, { "Eye for an Eye", 2 }, { "Improved Retribution Aura", 2 },
    { "Two-Handed Weapon Specialization", 3 }, { "Sanctity Aura", 1 }, { "Vengeance", 5 },
    { "Repentance", 1 }, { "Divine Strength", 5 }, { "Divine Intellect", 5 }, { "Spiritual Focus", 5 },
  } },
  DRUID = { name = "Feral leveling", list = {
    { "Ferocity", 5 }, { "Feral Instinct", 5 }, { "Brutal Impact", 2 }, { "Sharpened Claws", 3 },
    { "Thick Hide", 5 }, { "Feline Swiftness", 2 }, { "Predatory Strikes", 3 }, { "Feral Charge", 1 },
    { "Blood Frenzy", 2 }, { "Primal Fury", 2 }, { "Savage Fury", 2 }, { "Faerie Fire (Feral)", 1 },
    { "Heart of the Wild", 5 }, { "Leader of the Pack", 1 }, { "Improved Mark of the Wild", 5 },
    { "Furor", 5 }, { "Natural Shapeshifter", 3 }, { "Nature's Grasp", 1 },
  } },
}

-- WoW Forever uses the modern talent trees (C_ClassTalents / C_Traits).
local function traitsConfig()
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil end
  local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
  if not ok or not configID then return nil end
  local info = C_Traits.GetConfigInfo(configID)
  if not info or not info.treeIDs then return nil end
  return configID, info.treeIDs
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function readTraits()
  local configID, trees = traitsConfig()
  if not configID then return nil end
  local out, unspent = {}, 0
  for _, treeID in ipairs(trees) do
    local okC, currencies = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
    if okC and type(currencies) == "table" then
      for _, c in ipairs(currencies) do unspent = unspent + (c.quantity or 0) end
    end
    for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
      local node = C_Traits.GetNodeInfo(configID, nodeID)
      if node and node.ID and node.ID ~= 0 and node.entryIDs then
        for _, entryID in ipairs(node.entryIDs) do
          local entry = C_Traits.GetEntryInfo(configID, entryID)
          local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
          local name = def and (def.overrideName or (def.spellID and spellName(def.spellID)))
          if name and not out[name] then
            local active = node.activeEntry and node.activeEntry.entryID == entryID
            out[name] = { tab = treeID, index = nodeID, tier = 1, rank = (active or #node.entryIDs == 1) and (node.currentRank or 0) or 0,
              max = node.maxRanks or 1, available = node.canPurchaseRank or node.isAvailable or false, node = nodeID, entry = entryID }
          end
        end
      end
    end
  end
  return out, unspent
end

local function unspentPoints()
  local t, n = readTraits()
  if t then return n end
  if GetUnspentTalentPoints then
    local ok, n = pcall(GetUnspentTalentPoints)
    if ok and n then return n end
  end
  if UnitCharacterPoints then return (UnitCharacterPoints("player")) or 0 end
  return 0
end

-- Every talent the character has, by name: {tab, index, tier, rank, max, available}.
local function readTalents()
  local out, spent = {}, {}
  local traits = readTraits()
  if traits then return traits, {} end
  if not GetNumTalentTabs then return out, spent end
  for tab = 1, GetNumTalentTabs() do
    spent[tab] = 0
    for i = 1, (GetNumTalents(tab) or 0) do
      local name, _, tier, _, rank, maxRank, _, available = GetTalentInfo(tab, i)
      if name then
        out[name] = { tab = tab, index = i, tier = tier or 1, rank = rank or 0, max = maxRank or 1, available = available ~= false }
        spent[tab] = spent[tab] + (rank or 0)
      end
    end
  end
  return out, spent
end

-- The next talent to take, or nil.
function M.NextTalent()
  if SwiftLevelerDB.talentAdvice == false then return nil end
  if unspentPoints() <= 0 then return nil end
  local _, classToken = UnitClass("player")
  local build = BUILDS[classToken]
  if not build then return nil end
  local talents, spent = readTalents()
  for _, want in ipairs(build.list) do
    local t = talents[want[1]]
    if t and t.rank < math.min(want[2], t.max) and t.available and (spent[t.tab] or 0) >= (t.tier - 1) * 5 then
      return want[1], t, build.name
    end
  end
  return nil
end

function M.DebugTalents()
  local t, n = readTraits()
  if not t then return "traits: none" end
  local names, c = {}, 0
  for name, x in pairs(t) do c = c + 1 if #names < 8 then names[#names + 1] = name .. " " .. x.rank .. "/" .. x.max end end
  return ("traits: %d talents, %d unspent; %s"):format(c, n or 0, table.concat(names, ", "))
end

-- Stat weights for your spec, worked out from where your talent points are.
local SPECS = {
  PRIEST = {
    { name = "Shadow", sig = { "Spirit Tap", "Shadow Focus", "Mind Flay", "Shadow Weaving", "Vampiric Embrace", "Shadowform", "Darkness", "Improved Shadow Word: Pain" },
      w = { INT = 0.8, SPI = 0.6, STA = 0.8, SP = 1, ARMOR = 0.01, DPS = 0.3 } },
    { name = "Healing", sig = { "Holy Specialization", "Spiritual Healing", "Divine Fury", "Improved Renew", "Spiritual Guidance", "Holy Reach", "Power Infusion", "Meditation", "Mental Agility" },
      w = { INT = 1, SPI = 0.9, STA = 0.5, SP = 1, ARMOR = 0.01, DPS = 0.2 } },
  },
  WARRIOR = {
    { name = "Protection", sig = { "Shield Specialization", "Defiance", "Toughness", "Improved Shield Block", "Shield Slam", "Last Stand" },
      w = { STA = 1, STR = 0.6, AGI = 0.6, ARMOR = 0.06, DPS = 2 } },
  },
  PALADIN = {
    { name = "Holy", sig = { "Divine Intellect", "Spiritual Focus", "Illumination", "Holy Shock", "Healing Light" }, w = { INT = 1, SPI = 0.5, STA = 0.5, SP = 1, ARMOR = 0.01 } },
    { name = "Protection", sig = { "Redoubt", "Toughness", "Shield Specialization", "Holy Shield", "Reckoning" }, w = { STA = 1, STR = 0.6, INT = 0.3, ARMOR = 0.05, DPS = 1.5 } },
  },
  DRUID = {
    { name = "Feral", sig = { "Ferocity", "Feral Instinct", "Sharpened Claws", "Thick Hide", "Heart of the Wild", "Leader of the Pack" }, w = { AGI = 1, STR = 0.9, STA = 0.7, ARMOR = 0.03 } },
    { name = "Balance", sig = { "Improved Wrath", "Nature's Grace", "Moonglow", "Vengeance", "Moonkin Form" }, w = { INT = 1, SPI = 0.5, STA = 0.6, SP = 1 } },
    { name = "Restoration", sig = { "Improved Healing Touch", "Reflection", "Tranquil Spirit", "Swiftmend", "Nature's Swiftness" }, w = { INT = 1, SPI = 0.9, STA = 0.5, SP = 1 } },
  },
  SHAMAN = {
    { name = "Enhancement", sig = { "Thundering Strikes", "Flurry", "Stormstrike", "Two-Handed Axes and Maces", "Elemental Weapons" }, w = { STR = 1, AGI = 0.8, STA = 0.6, INT = 0.3, DPS = 3 } },
    { name = "Elemental", sig = { "Convection", "Concussion", "Call of Thunder", "Elemental Fury", "Elemental Mastery" }, w = { INT = 1, SPI = 0.4, STA = 0.6, SP = 1 } },
    { name = "Restoration", sig = { "Tidal Focus", "Improved Healing Wave", "Purification", "Mana Tide Totem", "Healing Way" }, w = { INT = 1, SPI = 0.7, STA = 0.5, SP = 1 } },
  },
  MAGE = {}, WARLOCK = {}, HUNTER = {}, ROGUE = {},
}

local specCache, specTime = nil, 0
function M.SpecWeights()
  if specCache ~= nil and GetTime() - specTime < 30 then return specCache or nil end
  specTime = GetTime()
  specCache = false
  local _, classToken = UnitClass("player")
  local specs = SPECS[classToken]
  if not specs or #specs == 0 then return nil end
  local talents = readTalents()
  local best, bestN = nil, 0
  for _, sp in ipairs(specs) do
    local n = 0
    for _, name in ipairs(sp.sig) do local t = talents[name] if t then n = n + (t.rank or 0) end end
    if n > bestN then best, bestN = sp, n end
  end
  if best and bestN >= 3 then specCache = best.w M.specName = best.name end
  return specCache or nil
end

-- The whole build with your ranks, for the Talents page: name, {name, want, have, max, next}.
function M.BuildInfo()
  local _, classToken = UnitClass("player")
  local build = BUILDS[classToken]
  if not build then return nil end
  local talents = readTalents()
  local nextName = M.NextTalent()
  local out = {}
  for _, want in ipairs(build.list) do
    local t = talents[want[1]]
    out[#out + 1] = { name = want[1], want = want[2], have = t and t.rank or 0, max = t and t.max or want[2],
      missing = t == nil, next = want[1] == nextName }
  end
  return build.name, out, unspentPoints()
end

-- Glow on the advised talent in the talent window.
local glow
local function highlightTalent()
  if glow then glow:Hide() end
  local name, t = M.NextTalent()
  if not name then return end
  local frame = _G.PlayerTalentFrame or _G.TalentFrame
  if not frame or not frame:IsShown() then return end
  local selected = (PanelTemplates_GetSelectedTab and PanelTemplates_GetSelectedTab(frame)) or frame.selectedTab or 1
  if selected ~= t.tab then return end
  local prefix = frame:GetName() .. "Talent"
  local button
  for i = 1, 40 do
    local b = _G[prefix .. i]
    if b and b:GetID() == t.index and b:IsShown() then button = b break end
  end
  if not button then return end
  if not glow then
    glow = CreateFrame("Frame", nil, UIParent)
    glow:SetFrameStrata("TOOLTIP")
    local tex = glow:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(0.3, 1, 0.4)
    local ag = glow:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1) a:SetToAlpha(0.3) a:SetDuration(0.6)
    ag:SetLooping("BOUNCE")
    ag:Play()
  end
  glow:SetParent(button)
  glow:SetFrameStrata("TOOLTIP")
  glow:ClearAllPoints()
  glow:SetPoint("TOPLEFT", button, -8, 8)
  glow:SetPoint("BOTTOMRIGHT", button, 8, -8)
  glow:Show()
end

local hookedTalentUI = false
local function hookTalentUI()
  if hookedTalentUI then return end
  local frame = _G.PlayerTalentFrame or _G.TalentFrame
  if not frame then return end
  hookedTalentUI = true
  frame:HookScript("OnShow", function() C_Timer.After(0, highlightTalent) end)
  frame:HookScript("OnHide", function() if glow then glow:Hide() end end)
  for _, fn in ipairs({ "TalentFrame_Update", "PlayerTalentFrame_Update" }) do
    if _G[fn] then hooksecurefunc(fn, function() C_Timer.After(0, highlightTalent) end) end
  end
end

function M.TalentStep()
  local name, t, buildName = M.NextTalent()
  if not name then return nil end
  return {
    kind = "talent", name = ("Talent: %s (%d/%d)"):format(name, t.rank + 1, t.max), soft = true,
    note = ("You have a talent point. %s suggests %s. Press N to open your talents."):format(buildName, name),
  }
end

---------------------------------------------------------------------------------------------
-- Flight timer
---------------------------------------------------------------------------------------------

local flight = { from = nil, to = nil, start = nil }
local bar

local function createBar()
  bar = CreateFrame("StatusBar", "SwiftLevelerFlightBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  bar:SetSize(260, 18)
  bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetStatusBarColor(0.3, 0.8, 1)
  NS.UI.setBackdrop(bar, { 0.05, 0.06, 0.09, 0.85 }, { 0.2, 0.6, 0.9, 0.8 })
  local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  text:SetPoint("CENTER")
  bar.text = text
  bar:SetScript("OnUpdate", function(self)
    if not flight.start then self:Hide() return end
    local elapsed = GetTime() - flight.start
    local known = flight.known
    if known then
      local left = math.max(0, known - elapsed)
      self:SetMinMaxValues(0, known)
      self:SetValue(math.min(elapsed, known))
      self.text:SetText(("%s  ·  %d:%02d left"):format(flight.to or "Flying", floor(left / 60), floor(left % 60)))
    else
      self:SetMinMaxValues(0, 1)
      self:SetValue(1)
      self.text:SetText(("%s  ·  %d:%02d (timing this flight)"):format(flight.to or "Flying", floor(elapsed / 60), floor(elapsed % 60)))
    end
  end)
  bar:Hide()
end

local function onTaxiTaken(index)
  if not TaxiNodeName then return end
  flight.to = TaxiNodeName(index)
  flight.from = nil
  if NumTaxiNodes and TaxiNodeGetType then
    for i = 1, NumTaxiNodes() do
      if TaxiNodeGetType(i) == "CURRENT" then flight.from = TaxiNodeName(i) break end
    end
  end
  flight.pending = GetTime()
end

local function checkTaxi()
  local onTaxi = UnitOnTaxi and NS.Open(UnitOnTaxi("player"))
  if onTaxi and not flight.start and flight.pending and GetTime() - flight.pending < 15 then
    flight.start = GetTime()
    local key = (flight.from or "?") .. ">" .. (flight.to or "?")
    flight.key = key
    flight.known = SwiftLevelerDB.flightTimes and SwiftLevelerDB.flightTimes[key]
    if SwiftLevelerDB.flightTimer ~= false then
      if not bar then createBar() end
      bar:Show()
    end
  elseif not onTaxi and flight.start then
    local took = GetTime() - flight.start
    if took > 10 and flight.key then
      SwiftLevelerDB.flightTimes = SwiftLevelerDB.flightTimes or {}
      SwiftLevelerDB.flightTimes[flight.key] = floor(took)
    end
    flight.start, flight.pending, flight.known = nil, nil, nil
    if bar then bar:Hide() end
  end
end

M.CheckTaxi = checkTaxi

---------------------------------------------------------------------------------------------
-- Vendors: sell gray items and repair
---------------------------------------------------------------------------------------------

local function bagSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function slotInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info then return info.hyperlink, info.quality, info.stackCount, info.hasNoValue end
    return nil
  end
  if GetContainerItemInfo then
    local _, count, _, quality, _, _, link, _, noValue = GetContainerItemInfo(bag, slot)
    return link, quality, count, noValue
  end
end

local function useItem(bag, slot)
  if C_Container and C_Container.UseContainerItem then C_Container.UseContainerItem(bag, slot)
  elseif UseContainerItem then UseContainerItem(bag, slot) end
end

local function money(c)
  c = floor(c or 0)
  local g, s, cp = floor(c / 10000), floor(c / 100) % 100, c % 100
  if g > 0 then return ("%dg %ds %dc"):format(g, s, cp) end
  if s > 0 then return ("%ds %dc"):format(s, cp) end
  return ("%dc"):format(cp)
end

local function onMerchant()
  if IsShiftKeyDown() then return end
  if SwiftLevelerDB.autoRepair ~= false and CanMerchantRepair and CanMerchantRepair() then
    local cost, can = GetRepairAllCost()
    if can and cost and cost > 0 then
      local guild = SwiftLevelerDB.guildRepair and CanGuildBankRepair and CanGuildBankRepair()
        and (not GetGuildBankWithdrawMoney or GetGuildBankWithdrawMoney() == -1 or GetGuildBankWithdrawMoney() >= cost)
      if guild then
        RepairAllItems(true)
        msg("Repaired your gear from the guild bank for " .. money(cost) .. ".")
      elseif GetMoney() >= cost then
        RepairAllItems()
        msg("Repaired your gear for " .. money(cost) .. ".")
      end
    end
  end
  if SwiftLevelerDB.sellJunk ~= false then
    local total, n = 0, 0
    for bag = 0, 4 do
      for slot = 1, bagSlots(bag) do
        local link, quality, count, noValue = slotInfo(bag, slot)
        if link and quality == 0 and not noValue then
          local price = select(11, GetItemInfo(link)) or 0
          if price > 0 then
            total = total + price * (count or 1)
            n = n + 1
            useItem(bag, slot)
          end
        end
      end
    end
    if n > 0 then msg(("Sold %d gray item%s for %s."):format(n, n == 1 and "" or "s", money(total))) end
  end
end

function M.FreeBagSlots()
  local free = 0
  for bag = 0, 4 do
    if C_Container and C_Container.GetContainerNumFreeSlots then
      local n, family = C_Container.GetContainerNumFreeSlots(bag)
      if (family or 0) == 0 then free = free + (n or 0) end
    elseif GetContainerNumFreeSlots then
      local n, family = GetContainerNumFreeSlots(bag)
      if (family or 0) == 0 then free = free + (n or 0) end
    end
  end
  return free
end

---------------------------------------------------------------------------------------------
-- Party sync: groupmates with Swift Leveler share which quest they're on.
---------------------------------------------------------------------------------------------

local PREFIX = "SWIFTLVL"
M.party = {} -- [name] = {id, kind, time}
local lastSent

function M.SendStep(step)
  if SwiftLevelerDB.partySync == false then return end
  if not IsInGroup or not IsInGroup() then return end
  local text = step and step.id and (step.kind .. ":" .. step.id) or "none"
  if text == lastSent then return end
  lastSent = text
  local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if send then pcall(send, PREFIX, text, IsInRaid and IsInRaid() and "RAID" or "PARTY") end
end

local function onAddonMessage(prefix, text, _, sender)
  if prefix ~= PREFIX or not text then return end
  local me = UnitName("player")
  local name = sender and sender:match("^[^-]+") or sender
  if not name or name == me then return end
  local kind, id = text:match("^(%a+):(%d+)$")
  M.party[name] = { kind = kind, id = tonumber(id), time = GetTime() }
  NS.UI.Update()
end

-- Names of groupmates on this quest.
function M.PartyOn(questID)
  if not questID then return nil end
  local names = {}
  for name, p in pairs(M.party) do
    if p.id == questID and GetTime() - p.time < 600 and UnitInParty and (UnitInParty(name) or UnitInRaid(name)) then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  return #names > 0 and names or nil
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "MERCHANT_SHOW", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
  "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP", "ADDON_LOADED", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE",
  "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
  if not SwiftLevelerDB then return end
  if event == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    elseif RegisterAddonMessagePrefix then RegisterAddonMessagePrefix(PREFIX) end
    if TakeTaxiNode then hooksecurefunc("TakeTaxiNode", onTaxiTaken) end
    hookTalentUI()
  elseif event == "ADDON_LOADED" then
    if a1 == "Blizzard_TalentUI" then hookTalentUI() end
  elseif event == "MERCHANT_SHOW" then
    onMerchant()
  elseif event == "PLAYER_CONTROL_LOST" or event == "PLAYER_CONTROL_GAINED" then
    C_Timer.After(0.5, checkTaxi)
    C_Timer.After(2, checkTaxi)
  elseif event == "CHAT_MSG_ADDON" then
    onAddonMessage(a1, a2, a3, a4)
  elseif event == "GROUP_ROSTER_UPDATE" then
    lastSent = nil
    M.SendStep(NS.Core.current)
  else -- talent points changed
    C_Timer.After(0.3, function()
      highlightTalent()
      NS.Core.Replan(true)
      if event == "PLAYER_LEVEL_UP" or event == "CHARACTER_POINTS_CHANGED" then
        local name = M.NextTalent()
        if name and event == "PLAYER_LEVEL_UP" then
          msg(("New talent point: take |cff33ff66%s|r (press N)."):format(name))
        end
      end
    end)
  end
end)

end

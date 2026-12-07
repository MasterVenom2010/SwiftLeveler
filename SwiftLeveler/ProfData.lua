-- Swift Leveler: profession leveling routes 1-300 (the usual Classic routes).
-- Each step: { from, to, recipe }. In game, a recipe you don't know or that has turned gray is
-- skipped for the next one that still gives skill.

local ADDON, NS = ...

NS.ProfRoutes = {
  Alchemy = {
    { 1, 60, "Minor Healing Potion" }, { 60, 110, "Lesser Healing Potion" }, { 110, 140, "Healing Potion" },
    { 140, 155, "Lesser Mana Potion" }, { 155, 185, "Greater Healing Potion" }, { 185, 210, "Elixir of Agility" },
    { 210, 215, "Elixir of Greater Defense" }, { 215, 230, "Superior Healing Potion" }, { 230, 250, "Elixir of Detect Undead" },
    { 250, 265, "Elixir of Greater Agility" }, { 265, 285, "Superior Mana Potion" }, { 285, 300, "Major Healing Potion" },
  },
  Blacksmithing = {
    { 1, 25, "Rough Sharpening Stone" }, { 25, 45, "Rough Grinding Stone" }, { 45, 75, "Copper Chain Belt" },
    { 75, 80, "Coarse Grinding Stone" }, { 80, 100, "Runed Copper Belt" }, { 100, 105, "Silver Rod" },
    { 105, 125, "Rough Bronze Leggings" }, { 125, 150, "Heavy Grinding Stone" }, { 150, 155, "Golden Rod" },
    { 155, 165, "Green Iron Leggings" }, { 165, 190, "Green Iron Bracers" }, { 190, 200, "Golden Scale Bracers" },
    { 200, 210, "Solid Grinding Stone" }, { 210, 225, "Steel Breastplate" }, { 225, 235, "Steel Plate Helm" },
    { 235, 250, "Mithril Coif" }, { 250, 260, "Dense Sharpening Stone" }, { 260, 270, "Thorium Belt" },
    { 270, 285, "Thorium Bracers" }, { 285, 300, "Imperial Plate Bracers" },
  },
  Enchanting = {
    { 1, 2, "Runed Copper Rod" }, { 2, 75, "Enchant Bracer - Minor Health" }, { 75, 100, "Enchant Bracer - Minor Stamina" },
    { 100, 101, "Runed Silver Rod" }, { 101, 120, "Greater Magic Wand" }, { 120, 130, "Enchant Shield - Minor Stamina" },
    { 130, 150, "Enchant Bracer - Lesser Stamina" }, { 150, 160, "Enchant Bracer - Lesser Strength" },
    { 160, 165, "Enchant Cloak - Defense" }, { 165, 180, "Enchant Bracer - Spirit" }, { 180, 200, "Enchant Bracer - Strength" },
    { 200, 201, "Runed Golden Rod" }, { 201, 205, "Enchant Bracer - Strength" }, { 205, 225, "Enchant Cloak - Greater Defense" },
    { 225, 235, "Enchant Gloves - Agility" }, { 235, 245, "Enchant Chest - Superior Health" },
    { 245, 250, "Enchant Bracer - Greater Strength" }, { 250, 270, "Lesser Mana Oil" },
    { 270, 290, "Enchant Shield - Greater Stamina" }, { 290, 291, "Runed Arcanite Rod" }, { 291, 300, "Enchant Cloak - Superior Defense" },
  },
  Engineering = {
    { 1, 40, "Rough Blasting Powder" }, { 40, 50, "Handful of Copper Bolts" }, { 50, 51, "Arclight Spanner" },
    { 51, 65, "Copper Tube" }, { 65, 75, "Rough Boomstick" }, { 75, 95, "Coarse Blasting Powder" },
    { 95, 105, "Coarse Dynamite" }, { 105, 125, "Silver Contact" }, { 125, 145, "Bronze Tube" },
    { 145, 150, "Small Bronze Bomb" }, { 150, 175, "Iron Strut" }, { 175, 195, "Solid Blasting Powder" },
    { 195, 216, "Mithril Tube" }, { 216, 238, "Unstable Trigger" }, { 238, 250, "Mithril Casing" },
    { 250, 260, "Dense Blasting Powder" }, { 260, 285, "Thorium Widget" }, { 285, 300, "Thorium Tube" },
  },
  Leatherworking = {
    { 1, 35, "Light Armor Kit" }, { 35, 55, "Cured Light Hide" }, { 55, 85, "Embossed Leather Gloves" },
    { 85, 100, "Fine Leather Belt" }, { 100, 120, "Cured Medium Hide" }, { 120, 125, "Fine Leather Belt" },
    { 125, 150, "Dark Leather Belt" }, { 150, 160, "Cured Heavy Hide" }, { 160, 170, "Heavy Armor Kit" },
    { 170, 180, "Barbaric Shoulders" }, { 180, 190, "Barbaric Leggings" }, { 190, 200, "Barbaric Belt" },
    { 200, 220, "Thick Armor Kit" }, { 220, 250, "Nightscape Headband" }, { 250, 260, "Nightscape Boots" },
    { 260, 270, "Wicked Leather Bracers" }, { 270, 285, "Rugged Armor Kit" }, { 285, 300, "Wicked Leather Headband" },
  },
  Tailoring = {
    { 1, 50, "Bolt of Linen Cloth" }, { 50, 70, "Linen Bag" }, { 70, 75, "Reinforced Linen Cape" },
    { 75, 100, "Bolt of Woolen Cloth" }, { 100, 110, "Gray Woolen Shirt" }, { 110, 125, "Double-stitched Woolen Shoulders" },
    { 125, 145, "Bolt of Silk Cloth" }, { 145, 160, "Azure Silk Hood" }, { 160, 170, "Silk Headband" },
    { 170, 175, "Formal White Shirt" }, { 175, 185, "Bolt of Mageweave" }, { 185, 200, "Crimson Silk Vest" },
    { 200, 215, "Crimson Silk Pantaloons" }, { 215, 220, "Black Mageweave Leggings" }, { 220, 230, "Black Mageweave Gloves" },
    { 230, 250, "Black Mageweave Headband" }, { 250, 260, "Bolt of Runecloth" }, { 260, 275, "Runecloth Belt" },
    { 275, 280, "Runecloth Bag" }, { 280, 300, "Runecloth Gloves" },
  },
  Cooking = {
    { 1, 40, "Spiced Wolf Meat" }, { 40, 85, "Smoked Bear Meat" }, { 85, 125, "Boiled Clams" },
    { 125, 175, "Curiously Tasty Omelet" }, { 175, 225, "Spider Sausage" }, { 225, 275, "Monster Omelet" },
    { 275, 300, "Grilled Squid" },
  },
  ["First Aid"] = {
    { 1, 40, "Linen Bandage" }, { 40, 80, "Heavy Linen Bandage" }, { 80, 115, "Wool Bandage" },
    { 115, 150, "Heavy Wool Bandage" }, { 150, 180, "Silk Bandage" }, { 180, 210, "Heavy Silk Bandage" },
    { 210, 240, "Mageweave Bandage" }, { 240, 260, "Heavy Mageweave Bandage" }, { 260, 290, "Runecloth Bandage" },
    { 290, 300, "Heavy Runecloth Bandage" },
  },
}

-- Gathering: where to go at each skill.
NS.GatherRoutes = {
  Mining = {
    { 1, 65, "Copper: Durotar, Mulgore, Tirisfal Glades, the Barrens" },
    { 65, 125, "Tin: the Barrens, Stonetalon Mountains, Silverpine Forest, Hillsbrad Foothills" },
    { 125, 175, "Iron and gold: Arathi Highlands, Desolace, Thousand Needles, Stranglethorn Vale" },
    { 175, 245, "Mithril and truesilver: Badlands, Tanaris, Searing Gorge, Feralas" },
    { 245, 300, "Thorium: Un'Goro Crater, Burning Steppes, Winterspring, Eastern Plaguelands" },
  },
  Herbalism = {
    { 1, 70, "Peacebloom, Silverleaf, Earthroot: Durotar, Mulgore, Tirisfal Glades, the Barrens" },
    { 70, 115, "Mageroyal, Briarthorn, Bruiseweed: the Barrens, Silverpine Forest, Stonetalon Mountains" },
    { 115, 160, "Wild Steelbloom, Kingsblood: Hillsbrad Foothills, Arathi Highlands, Thousand Needles" },
    { 160, 205, "Fadeleaf, Goldthorn, Khadgar's Whisker: Stranglethorn Vale, Desolace, Swamp of Sorrows" },
    { 205, 230, "Sungrass, Purple Lotus: Feralas, the Hinterlands, Tanaris" },
    { 230, 270, "Gromsblood, Golden Sansam: Un'Goro Crater, Felwood, Western Plaguelands" },
    { 270, 300, "Dreamfoil, Mountain Silversage, Plaguebloom: Felwood, Winterspring, Eastern Plaguelands" },
  },
  Skinning = {
    { 1, 75, "Your starting zone, then the Barrens" },
    { 75, 150, "The Barrens, Stonetalon Mountains, Hillsbrad Foothills" },
    { 150, 200, "Arathi Highlands, Desolace, Stranglethorn Vale" },
    { 200, 250, "Feralas, Tanaris, the Hinterlands" },
    { 250, 300, "Un'Goro Crater, Winterspring, Burning Steppes" },
  },
  Fishing = {
    { 1, 75, "Any river or lake near your starting city" },
    { 75, 150, "The Barrens, Silverpine Forest, Stonetalon Mountains" },
    { 150, 225, "Desolace, Stranglethorn Vale, Arathi Highlands" },
    { 225, 300, "Tanaris, Feralas, Azshara (coasts)" },
  },
}

-- The step for a skill level.
function NS.ProfStep(prof, rank)
  local list = NS.ProfRoutes[prof] or NS.GatherRoutes[prof]
  if not list then return nil end
  for i, s in ipairs(list) do
    if rank < s[2] then return s, i, list end
  end
  return list[#list], #list, list
end

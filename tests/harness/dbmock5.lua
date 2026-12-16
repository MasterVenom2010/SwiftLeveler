local function ent(g) return { Get = function(id,k) return g(id,k) end } end
LibQuestieDB = {
  Quest = ent(py_qget), Npc = ent(py_nget), Object = ent(py_oget), Item = ent(py_iget),
  RequireContract = function() return true end,
  Support = { Get = function(n)
    if n == "ZoneDB" then return { private = { areaIdToUiMapId = zsrc } } end
    if n == "QuestXP" then return { db = xpdb } end
  end },
}
do
  local mods = { ZoneDB = { private = {} }, Expansions = { Current = 1, Era = 1, Classic = 1, Tbc = 2, Wotlk = 3, Cata = 4, MoP = 5 } }
  QuestieLoader = { ImportModule = function(_, n) mods[n] = mods[n] or {} return mods[n] end }
  UnitFactionGroup = function() return "Horde" end
  assert(loadfile("/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/Zones/dungeons.lua"))()
  DUNGEONS = mods.ZoneDB.private.dungeons
end
LibQuestieDB.Quest.GetAllIds = function() return py_qids end
-- fake world: each Kalimdor zone 1000x1000 yd at fixed offsets
OFF = { [1421]={-3000,-3000}, [1420]={-3000,-4000}, [1417]={-4000,-3000}, [1411]={0,1000}, [1413]={0,0}, [1454]={-1000,1000}, [1412]={0,-1000}, [1440]={-1000,0}, [1442]={-1000,-1000}, [1456]={0,-2000}, [1441]={1000,-1000}, [1445]={1000,0}, [1443]={-2000,-1000} }
CreateVector2D = function(x,y) return {x=x,y=y, GetXY=function(s) return s.x,s.y end} end
C_Map = { GetWorldPosFromMapPos = function(m, v)
  local o = OFF[m] or {m*10, m*10}
  return 1, CreateVector2D(o[1] + v.x*1000, o[2] + v.y*1000) end }

LibQuestieDB.Npc.GetAllIds = function() return py_nids end
LibQuestieDB.Item.GetAllIds = function() return py_iids end
LibQuestieDB.Object.GetAllIds = function() return py_oids end

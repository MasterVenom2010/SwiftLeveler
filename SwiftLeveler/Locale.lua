-- Swift Leveler: window labels in the game's language. Chat messages stay in English.

local ADDON, NS = ...

-- The WoW Forever client moved some old functions into C_ namespaces. These work on both.
local API = {}
NS.API = API
function API.GetItemCount(...)
  local f = _G.GetItemCount or (C_Item and C_Item.GetItemCount)
  return f and f(...) or 0
end
function API.GetItemInfo(...)
  local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo)
  if f then return f(...) end
end
function API.GetItemIcon(id)
  local f = _G.GetItemIcon or (C_Item and C_Item.GetItemIconByID)
  if f then return f(id) end
end
function API.GetItemSpell(...)
  local f = _G.GetItemSpell or (C_Item and C_Item.GetItemSpell)
  if f then return f(...) end
end
function API.GetItemCooldown(id)
  if C_Container and C_Container.GetItemCooldown then return C_Container.GetItemCooldown(id) end
  if C_Item and C_Item.GetItemCooldown then return C_Item.GetItemCooldown(id) end
  if _G.GetItemCooldown then return _G.GetItemCooldown(id) end
end
function API.IsSpellKnown(id)
  if _G.IsSpellKnown then return _G.IsSpellKnown(id) end
  if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
  if _G.IsPlayerSpell then return _G.IsPlayerSpell(id) end
  return false
end
function API.GetCVarBool(name)
  if _G.GetCVarBool then return _G.GetCVarBool(name) end
  if C_CVar and C_CVar.GetCVarBool then return C_CVar.GetCVarBool(name) end
end
function API.GetFactionName(id)
  if _G.GetFactionInfoByID then return (_G.GetFactionInfoByID(id)) end
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local d = C_Reputation.GetFactionDataByID(id)
    return d and d.name
  end
end
-- Professions: {name, rank, max}
function API.GetProfessions()
  local out = {}
  if _G.GetProfessions and _G.GetProfessionInfo then
    for _, idx in ipairs({ _G.GetProfessions() }) do
      if idx then
        local name, _, rank, maxRank = _G.GetProfessionInfo(idx)
        if name then out[#out + 1] = { name = name, rank = rank or 0, max = maxRank or 0 } end
      end
    end
    if #out > 0 then return out end
  end
  if _G.GetNumSkillLines and _G.GetSkillLineInfo then
    local header
    for i = 1, _G.GetNumSkillLines() do
      local name, isHeader, _, rank, _, _, maxRank = _G.GetSkillLineInfo(i)
      if isHeader then header = name
      elseif header and (header:find("Profession") or header:find("Secondary")) and name then
        out[#out + 1] = { name = name, rank = rank or 0, max = maxRank or 0 }
      end
    end
  end
  return out
end

local T = {
  deDE = {
    ["Swift routes"] = "Swift-Routen",
    ["Community guides"] = "Community-Leitfäden", ["Mounts"] = "Reittiere", ["Pets"] = "Haustiere", ["unexplored areas"] = "unerforschte Gebiete", ["Mounts & pets"] = "Reit- & Haustiere", ["Explore"] = "Erkunden",
    ["PICK UP"] = "ANNEHMEN", ["DO"] = "ERLEDIGEN", ["TURN IN"] = "ABGEBEN", ["GO TO"] = "GEHE ZU", ["NEXT ZONE"] = "NÄCHSTE ZONE",
    ["FLY"] = "FLIEGEN", ["HEARTH"] = "RUHESTEIN", ["TRAIN"] = "LERNEN", ["REPAIR"] = "REPARIEREN", ["TALENT"] = "TALENT", ["TRAVEL"] = "REISE",
    ["DUNGEON"] = "DUNGEON", ["GOING TO"] = "UNTERWEGS ZU", ["GUIDE"] = "LEITFADEN", ["YOUR PICK"] = "DEINE WAHL",
    ["Guides"] = "Leitfäden", ["Lookup"] = "Suche", ["Dungeons"] = "Dungeons", ["Rares"] = "Seltene", ["Professions"] = "Berufe", ["Talents"] = "Talente",
    ["Skip"] = "Überspringen", ["Best route"] = "Beste Route", ["UP NEXT"] = "ALS NÄCHSTES",
    ["Leveling"] = "Leveln", ["Class quests"] = "Klassenquests", ["quests"] = "Quests", ["Attunements and keys"] = "Zugänge und Schlüssel",
    ["Reputation"] = "Ruf", ["reputation"] = "Ruf", ["Quest"] = "Quest", ["NPC"] = "NPC", ["Object"] = "Objekt", ["Item"] = "Gegenstand",
    ["Back"] = "Zurück", ["Pick up the quests"] = "Quests annehmen", ["Go to the entrance"] = "Zum Eingang", ["Bosses"] = "Bosse", ["Quests"] = "Quests",
    ["Rare enemies near your level"] = "Seltene Gegner auf deiner Stufe", ["All profession trainers"] = "Alle Berufslehrer",
  },
  frFR = {
    ["Swift routes"] = "Itinéraires Swift",
    ["Community guides"] = "Guides de la communauté", ["Mounts"] = "Montures", ["Pets"] = "Mascottes", ["unexplored areas"] = "zones inexplorées", ["Mounts & pets"] = "Montures et mascottes", ["Explore"] = "Explorer",
    ["PICK UP"] = "PRENDRE", ["DO"] = "FAIRE", ["TURN IN"] = "RENDRE", ["GO TO"] = "ALLER À", ["NEXT ZONE"] = "ZONE SUIVANTE",
    ["FLY"] = "VOLER", ["HEARTH"] = "PIERRE DE FOYER", ["TRAIN"] = "APPRENDRE", ["REPAIR"] = "RÉPARER", ["TALENT"] = "TALENT", ["TRAVEL"] = "VOYAGE",
    ["DUNGEON"] = "DONJON", ["GOING TO"] = "EN ROUTE VERS", ["GUIDE"] = "GUIDE", ["YOUR PICK"] = "VOTRE CHOIX",
    ["Guides"] = "Guides", ["Lookup"] = "Recherche", ["Dungeons"] = "Donjons", ["Rares"] = "Rares", ["Professions"] = "Métiers", ["Talents"] = "Talents",
    ["Skip"] = "Passer", ["Best route"] = "Meilleur trajet", ["UP NEXT"] = "ENSUITE",
    ["Leveling"] = "Montée de niveau", ["Class quests"] = "Quêtes de classe", ["quests"] = "quêtes", ["Attunements and keys"] = "Accès et clés",
    ["Reputation"] = "Réputation", ["reputation"] = "réputation", ["Quest"] = "Quête", ["NPC"] = "PNJ", ["Object"] = "Objet", ["Item"] = "Objet",
    ["Back"] = "Retour", ["Pick up the quests"] = "Prendre les quêtes", ["Go to the entrance"] = "Aller à l'entrée", ["Bosses"] = "Boss", ["Quests"] = "Quêtes",
    ["Rare enemies near your level"] = "Ennemis rares de votre niveau", ["All profession trainers"] = "Tous les maîtres de métier",
  },
  esES = {
    ["Swift routes"] = "Rutas Swift",
    ["Community guides"] = "Guías de la comunidad", ["Mounts"] = "Monturas", ["Pets"] = "Mascotas", ["unexplored areas"] = "zonas sin explorar", ["Mounts & pets"] = "Monturas y mascotas", ["Explore"] = "Explorar",
    ["PICK UP"] = "ACEPTAR", ["DO"] = "HACER", ["TURN IN"] = "ENTREGAR", ["GO TO"] = "IR A", ["NEXT ZONE"] = "SIGUIENTE ZONA",
    ["FLY"] = "VOLAR", ["HEARTH"] = "PIEDRA DE HOGAR", ["TRAIN"] = "ENTRENAR", ["REPAIR"] = "REPARAR", ["TALENT"] = "TALENTO", ["TRAVEL"] = "VIAJE",
    ["DUNGEON"] = "MAZMORRA", ["GOING TO"] = "RUMBO A", ["GUIDE"] = "GUÍA", ["YOUR PICK"] = "TU ELECCIÓN",
    ["Guides"] = "Guías", ["Lookup"] = "Buscar", ["Dungeons"] = "Mazmorras", ["Rares"] = "Raros", ["Professions"] = "Profesiones", ["Talents"] = "Talentos",
    ["Skip"] = "Saltar", ["Best route"] = "Mejor ruta", ["UP NEXT"] = "A CONTINUACIÓN",
    ["Leveling"] = "Subir de nivel", ["Class quests"] = "Misiones de clase", ["quests"] = "misiones", ["Attunements and keys"] = "Accesos y llaves",
    ["Reputation"] = "Reputación", ["reputation"] = "reputación", ["Quest"] = "Misión", ["NPC"] = "PNJ", ["Object"] = "Objeto", ["Item"] = "Objeto",
    ["Back"] = "Atrás", ["Pick up the quests"] = "Aceptar las misiones", ["Go to the entrance"] = "Ir a la entrada", ["Bosses"] = "Jefes", ["Quests"] = "Misiones",
    ["Rare enemies near your level"] = "Enemigos raros de tu nivel", ["All profession trainers"] = "Todos los instructores de profesión",
  },
  ptBR = {
    ["Swift routes"] = "Rotas Swift",
    ["Community guides"] = "Guias da comunidade", ["Mounts"] = "Montarias", ["Pets"] = "Mascotes", ["unexplored areas"] = "áreas inexploradas", ["Mounts & pets"] = "Montarias e mascotes", ["Explore"] = "Explorar",
    ["PICK UP"] = "PEGAR", ["DO"] = "FAZER", ["TURN IN"] = "ENTREGAR", ["GO TO"] = "IR PARA", ["NEXT ZONE"] = "PRÓXIMA ZONA",
    ["FLY"] = "VOAR", ["HEARTH"] = "PEDRA DE REGRESSO", ["TRAIN"] = "TREINAR", ["REPAIR"] = "REPARAR", ["TALENT"] = "TALENTO", ["TRAVEL"] = "VIAGEM",
    ["DUNGEON"] = "MASMORRA", ["GOING TO"] = "INDO PARA", ["GUIDE"] = "GUIA", ["YOUR PICK"] = "SUA ESCOLHA",
    ["Guides"] = "Guias", ["Lookup"] = "Buscar", ["Dungeons"] = "Masmorras", ["Rares"] = "Raros", ["Professions"] = "Profissões", ["Talents"] = "Talentos",
    ["Skip"] = "Pular", ["Best route"] = "Melhor rota", ["UP NEXT"] = "A SEGUIR",
    ["Leveling"] = "Evolução", ["Class quests"] = "Missões de classe", ["quests"] = "missões", ["Attunements and keys"] = "Sintonizações e chaves",
    ["Reputation"] = "Reputação", ["reputation"] = "reputação", ["Quest"] = "Missão", ["NPC"] = "PNJ", ["Object"] = "Objeto", ["Item"] = "Item",
    ["Back"] = "Voltar", ["Pick up the quests"] = "Pegar as missões", ["Go to the entrance"] = "Ir para a entrada", ["Bosses"] = "Chefes", ["Quests"] = "Missões",
    ["Rare enemies near your level"] = "Inimigos raros do seu nível", ["All profession trainers"] = "Todos os mentores de profissão",
  },
  ruRU = {
    ["Swift routes"] = "Маршруты Swift",
    ["Community guides"] = "Гиды сообщества", ["Mounts"] = "Верховые животные", ["Pets"] = "Питомцы", ["unexplored areas"] = "неисследованные места", ["Mounts & pets"] = "Транспорт и питомцы", ["Explore"] = "Исследование",
    ["PICK UP"] = "ВЗЯТЬ", ["DO"] = "ВЫПОЛНИТЬ", ["TURN IN"] = "СДАТЬ", ["GO TO"] = "ИДТИ К", ["NEXT ZONE"] = "СЛЕДУЮЩАЯ ЗОНА",
    ["FLY"] = "ЛЕТЕТЬ", ["HEARTH"] = "КАМЕНЬ", ["TRAIN"] = "ОБУЧЕНИЕ", ["REPAIR"] = "ПОЧИНКА", ["TALENT"] = "ТАЛАНТ", ["TRAVEL"] = "ПУТЬ",
    ["DUNGEON"] = "ПОДЗЕМЕЛЬЕ", ["GOING TO"] = "ПУТЬ К", ["GUIDE"] = "ГИД", ["YOUR PICK"] = "ВАШ ВЫБОР",
    ["Guides"] = "Гиды", ["Lookup"] = "Поиск", ["Dungeons"] = "Подземелья", ["Rares"] = "Редкие", ["Professions"] = "Профессии", ["Talents"] = "Таланты",
    ["Skip"] = "Пропустить", ["Best route"] = "Лучший путь", ["UP NEXT"] = "ДАЛЕЕ",
    ["Leveling"] = "Прокачка", ["Class quests"] = "Классовые задания", ["quests"] = "задания", ["Attunements and keys"] = "Допуски и ключи",
    ["Reputation"] = "Репутация", ["reputation"] = "репутация", ["Quest"] = "Задание", ["NPC"] = "НИП", ["Object"] = "Объект", ["Item"] = "Предмет",
    ["Back"] = "Назад", ["Pick up the quests"] = "Взять задания", ["Go to the entrance"] = "К входу", ["Bosses"] = "Боссы", ["Quests"] = "Задания",
    ["Rare enemies near your level"] = "Редкие противники вашего уровня", ["All profession trainers"] = "Все учителя профессий",
  },
  koKR = {
    ["Swift routes"] = "Swift 경로",
    ["Community guides"] = "커뮤니티 가이드", ["Mounts"] = "탈것", ["Pets"] = "애완동물", ["unexplored areas"] = "미탐험 지역", ["Mounts & pets"] = "탈것과 애완동물", ["Explore"] = "탐험",
    ["PICK UP"] = "수락", ["DO"] = "진행", ["TURN IN"] = "완료", ["GO TO"] = "이동", ["NEXT ZONE"] = "다음 지역",
    ["FLY"] = "비행", ["HEARTH"] = "귀환석", ["TRAIN"] = "기술 배우기", ["REPAIR"] = "수리", ["TALENT"] = "특성", ["TRAVEL"] = "이동",
    ["DUNGEON"] = "던전", ["GOING TO"] = "이동 중", ["GUIDE"] = "가이드", ["YOUR PICK"] = "직접 선택",
    ["Guides"] = "가이드", ["Lookup"] = "검색", ["Dungeons"] = "던전", ["Rares"] = "희귀", ["Professions"] = "전문 기술", ["Talents"] = "특성",
    ["Skip"] = "건너뛰기", ["Best route"] = "최적 경로", ["UP NEXT"] = "다음",
    ["Leveling"] = "레벨업", ["Class quests"] = "직업 퀘스트", ["quests"] = "퀘스트", ["Attunements and keys"] = "입장 조건과 열쇠",
    ["Reputation"] = "평판", ["reputation"] = "평판", ["Quest"] = "퀘스트", ["NPC"] = "NPC", ["Object"] = "오브젝트", ["Item"] = "아이템",
    ["Back"] = "뒤로", ["Pick up the quests"] = "퀘스트 받기", ["Go to the entrance"] = "입구로 가기", ["Bosses"] = "우두머리", ["Quests"] = "퀘스트",
    ["Rare enemies near your level"] = "내 레벨의 희귀 몬스터", ["All profession trainers"] = "모든 전문 기술 전문가",
  },
  zhCN = {
    ["Swift routes"] = "Swift 路线",
    ["Community guides"] = "社区指南", ["Mounts"] = "坐骑", ["Pets"] = "宠物", ["unexplored areas"] = "未探索区域", ["Mounts & pets"] = "坐骑和宠物", ["Explore"] = "探索",
    ["PICK UP"] = "接受", ["DO"] = "完成目标", ["TURN IN"] = "交任务", ["GO TO"] = "前往", ["NEXT ZONE"] = "下一个区域",
    ["FLY"] = "飞行", ["HEARTH"] = "炉石", ["TRAIN"] = "训练", ["REPAIR"] = "修理", ["TALENT"] = "天赋", ["TRAVEL"] = "旅行",
    ["DUNGEON"] = "地下城", ["GOING TO"] = "前往", ["GUIDE"] = "指南", ["YOUR PICK"] = "你的选择",
    ["Guides"] = "指南", ["Lookup"] = "查找", ["Dungeons"] = "地下城", ["Rares"] = "稀有", ["Professions"] = "专业技能", ["Talents"] = "天赋",
    ["Skip"] = "跳过", ["Best route"] = "最佳路线", ["UP NEXT"] = "接下来",
    ["Leveling"] = "升级", ["Class quests"] = "职业任务", ["quests"] = "任务", ["Attunements and keys"] = "进入资格与钥匙",
    ["Reputation"] = "声望", ["reputation"] = "声望", ["Quest"] = "任务", ["NPC"] = "NPC", ["Object"] = "物体", ["Item"] = "物品",
    ["Back"] = "返回", ["Pick up the quests"] = "接取任务", ["Go to the entrance"] = "前往入口", ["Bosses"] = "首领", ["Quests"] = "任务",
    ["Rare enemies near your level"] = "你等级附近的稀有怪物", ["All profession trainers"] = "所有专业训练师",
  },
  zhTW = {
    ["Swift routes"] = "Swift 路線",
    ["Community guides"] = "社群指南", ["Mounts"] = "坐騎", ["Pets"] = "寵物", ["unexplored areas"] = "未探索區域", ["Mounts & pets"] = "坐騎和寵物", ["Explore"] = "探索",
    ["PICK UP"] = "接受", ["DO"] = "完成目標", ["TURN IN"] = "交任務", ["GO TO"] = "前往", ["NEXT ZONE"] = "下一個區域",
    ["FLY"] = "飛行", ["HEARTH"] = "爐石", ["TRAIN"] = "訓練", ["REPAIR"] = "修理", ["TALENT"] = "天賦", ["TRAVEL"] = "旅行",
    ["DUNGEON"] = "地城", ["GOING TO"] = "前往", ["GUIDE"] = "指南", ["YOUR PICK"] = "你的選擇",
    ["Guides"] = "指南", ["Lookup"] = "查找", ["Dungeons"] = "地城", ["Rares"] = "稀有", ["Professions"] = "專業技能", ["Talents"] = "天賦",
    ["Skip"] = "跳過", ["Best route"] = "最佳路線", ["UP NEXT"] = "接下來",
    ["Leveling"] = "升級", ["Class quests"] = "職業任務", ["quests"] = "任務", ["Attunements and keys"] = "進入資格與鑰匙",
    ["Reputation"] = "聲望", ["reputation"] = "聲望", ["Quest"] = "任務", ["NPC"] = "NPC", ["Object"] = "物件", ["Item"] = "物品",
    ["Back"] = "返回", ["Pick up the quests"] = "接取任務", ["Go to the entrance"] = "前往入口", ["Bosses"] = "首領", ["Quests"] = "任務",
    ["Rare enemies near your level"] = "你等級附近的稀有怪物", ["All profession trainers"] = "所有專業訓練師",
  },
}
T.esMX = T.esES

local locale = GetLocale and GetLocale() or "enUS"
NS.L = T[locale] or {}
NS.Locale = locale

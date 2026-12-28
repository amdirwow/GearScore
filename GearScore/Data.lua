-- GearScore: сталі таблиці. Формула та сама, що й на сервері (AmdirGearScore.h): міняти лише разом.
local _, G = ...

-- mod - вага слота, slots - у які слоти річ одягається
GS_ItemTypes = {
    INVTYPE_HEAD = { mod = 1, slots = { 1 } }, INVTYPE_NECK = { mod = 0.5625, slots = { 2 } }, INVTYPE_SHOULDER = { mod = 0.75, slots = { 3 } },
    INVTYPE_CHEST = { mod = 1, slots = { 5 } }, INVTYPE_ROBE = { mod = 1, slots = { 5 } }, INVTYPE_WAIST = { mod = 0.75, slots = { 6 } },
    INVTYPE_LEGS = { mod = 1, slots = { 7 } }, INVTYPE_FEET = { mod = 0.75, slots = { 8 } }, INVTYPE_WRIST = { mod = 0.5625, slots = { 9 } },
    INVTYPE_HAND = { mod = 0.75, slots = { 10 } }, INVTYPE_FINGER = { mod = 0.5625, slots = { 11, 12 } }, INVTYPE_TRINKET = { mod = 0.5625, slots = { 13, 14 } },
    INVTYPE_CLOAK = { mod = 0.5625, slots = { 15 } }, INVTYPE_2HWEAPON = { mod = 2, slots = { 16 } }, INVTYPE_WEAPON = { mod = 1, slots = { 16, 17 } },
    INVTYPE_WEAPONMAINHAND = { mod = 1, slots = { 16 } }, INVTYPE_WEAPONOFFHAND = { mod = 1, slots = { 17 } }, INVTYPE_SHIELD = { mod = 1, slots = { 17 } },
    INVTYPE_HOLDABLE = { mod = 1, slots = { 17 } }, INVTYPE_RANGED = { mod = 0.3164, slots = { 18 } }, INVTYPE_THROWN = { mod = 0.3164, slots = { 18 } },
    INVTYPE_RANGEDRIGHT = { mod = 0.3164, slots = { 18 } }, INVTYPE_RELIC = { mod = 0.3164, slots = { 18 } },
}
-- [якість] = { A, B }: high - рівень речі понад 120
G.FORMULA = {
    high = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73, 1 } },
    low = { [4] = { 26, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8, 2 } },
}
-- Кольори оцінки: від, до, колір на початку, колір у кінці
G.TONES = {
    { 0, 1000, { 0.55, 0.55, 0.55 }, { 0.55, 0.55, 0.55 } }, { 1000, 2000, { 1, 1, 1 }, { 0.12, 1, 0 } }, { 2000, 3000, { 0.12, 1, 0 }, { 0, 0.5, 1 } },
    { 3000, 4000, { 0, 0.5, 1 }, { 0.69, 0.28, 0.97 } }, { 4000, 5000, { 0.69, 0.28, 0.97 }, { 0.94, 0.47, 0 } }, { 5000, 6000, { 0.94, 0.47, 0 }, { 1, 0, 0 } },
}

-- Коди в збереженій базі лишаються старими: інакше записи гравців довелося б викинути.
G.CLASS_CODE = { WARRIOR = "WA", DEATHKNIGHT = "DK", PALADIN = "PA", SHAMAN = "SH", HUNTER = "HU", DRUID = "DR", ROGUE = "RO", WARLOCK = "WK", PRIEST = "PR", MAGE = "MA" }
G.CLASS_BY_CODE = {}
for class, code in pairs(G.CLASS_CODE) do G.CLASS_BY_CODE[code] = class end
G.CLASS_BY_ID = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", [11] = "DRUID" }
G.CLASS_NAME = {
    DRUID = "Друїд", HUNTER = "Мисливець", MAGE = "Маг", PALADIN = "Паладин", PRIEST = "Жрець",
    ROGUE = "Розбійник", SHAMAN = "Шаман", WARLOCK = "Чорнокнижник", WARRIOR = "Воїн", DEATHKNIGHT = "Лицар смерті",
}
G.RACE_CODE = { "HU", "OR", "DW", "NE", "UN", "TA", "GN", "TR", [10] = "BE", [11] = "DR" }
G.RACE_NAME = {
    HU = "Людина", OR = "Орк", DW = "Дворф", NE = "Нічний ельф", UN = "Нежить", TA = "Таурен", GN = "Гном", TR = "Троль", BE = "Ельф крові", DR = "Дреней",
}

-- Що клас носить: номери підкласів GetAuctionItemSubClasses, бо самі назви гра віддає мовою клієнта.
-- Зброя: 1/2 сокири, 3 луки, 4 рушниці, 5/6 булави, 7 держакова, 8/9 мечі, 10 посохи, 11 кастети, 12 різне, 13 кинджали, 14 метальна, 15 арбалети, 16 жезли.
-- Броня: 1 різне, 2 тканина, 3 шкіра, 4 кольчуга, 5 лати, 6 щити, 7 манускрипти, 8 ідоли, 9 тотеми, 10 печатки.
G.WEAR = {
    WARRIOR = { weapon = "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15", armor = "1 2 3 4 5 6", main = 5, token = "Protector" },
    PALADIN = { weapon = "1 2 5 6 7 8 9 12", armor = "1 2 3 4 5 6 7", main = 5, token = "Conqueror" },
    DEATHKNIGHT = { weapon = "1 2 5 6 7 8 9 12", armor = "1 2 3 4 5 10", main = 5, token = "Vanquisher" },
    HUNTER = { weapon = "1 2 3 4 7 8 9 10 11 12 13 14 15", armor = "1 2 3 4", main = 4, token = "Protector" },
    SHAMAN = { weapon = "1 2 5 6 10 11 12 13", armor = "1 2 3 4 6 9", main = 4, token = "Protector" },
    ROGUE = { weapon = "1 3 4 5 8 11 12 13 14 15", armor = "1 2 3", main = 3, token = "Vanquisher" },
    DRUID = { weapon = "5 6 7 10 11 12 13", armor = "1 2 3 8", main = 3, token = "Vanquisher" },
    MAGE = { weapon = "8 10 12 13 16", armor = "1 2", main = 2, token = "Vanquisher" },
    WARLOCK = { weapon = "8 10 12 13 16", armor = "1 2", main = 2, token = "Conqueror" },
    PRIEST = { weapon = "5 10 12 13 16", armor = "1 2", main = 2, token = "Conqueror" },
}
-- "Легкі" обмеження: кому ще дозволено броню, легшу за основну (цілителям буває треба)
G.LIGHT = { PALADIN = true, SHAMAN = true, DRUID = true, HUNTER = 3 }

GS_SpecDisplayNames = {
    ["Elemental"] = "Стихії", ["Enhancement"] = "Посилення", ["Restoration"] = "Відновлення",
    ["Arcane"] = "Таємна магія", ["Fire"] = "Вогонь", ["Frost"] = "Крига",
    ["Combat"] = "Бій", ["Assassination"] = "Вбивство", ["Subtlety"] = "Скритність",
    ["Marksmanship"] = "Стрільба", ["Beast Mastery"] = "Звірі", ["Survival"] = "Виживання",
    ["Balance"] = "Баланс", ["Feral (DPS)"] = "Звір (шкода)", ["Feral (Tank)"] = "Звір (танк)",
    ["Affliction"] = "Страждання", ["Demonology"] = "Демонологія", ["Destruction"] = "Руйнування",
    ["Arms"] = "Зброя", ["Fury"] = "Лють", ["Protection"] = "Захист",
    ["Blood (DPS)"] = "Кров (шкода)", ["Unholy (DPS)"] = "Нечестивість (шкода)", ["Frost (DPS)"] = "Крига (шкода)", ["Tanking"] = "Танк",
    ["Discipline"] = "Послух", ["Holy"] = "Світло", ["Shadow"] = "Темрява", ["Retribution"] = "Відплата",
}
-- Ціна одиниці характеристики відносно рейтингу
GS_StatCost = {
    STR = 1, AGI = 1, STA = 2 / 3, INT = 1, SPI = 1, BLOCK = 1, BLOCKVALUE = 0.65, DODGE = 1, PARRY = 1, RESILIENCE = 1, ARMORPEN = 1, EXPERTISE = 1, DEFENSE = 1,
    ATTACKPOWER = 0.5, RANGEDATTACKPOWER = 0.5, CRIT = 1, RANGEDCRIT = 1, TOHIT = 1, RANGEDHIT = 1, HASTE = 1, SPELLPEN = 0.8, SPELLPOW = 6 / 7, MANAREG = 2,
}
-- Корисні спеку характеристики (вага 1). Назви спеків - ключі збережених налаштувань, на екрані GS_SpecDisplayNames.
GS_Specs = {
    WARRIOR = {
        { "Arms", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Fury", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Protection", "AGI ARMORPEN ATTACKPOWER BLOCK BLOCKVALUE CRIT DEFENSE DODGE EXPERTISE HASTE PARRY STA STR TOHIT" },
    },
    PALADIN = {
        { "Holy", "BLOCKVALUE CRIT HASTE INT MANAREG SPELLPOW SPI STA" },
        { "Protection", "AGI ATTACKPOWER BLOCK BLOCKVALUE CRIT DEFENSE DODGE EXPERTISE PARRY SPELLPOW SPI STA STR TOHIT" },
        { "Retribution", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE SPELLPOW SPI STA STR TOHIT" },
    },
    HUNTER = {
        { "Marksmanship", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE INT RANGEDATTACKPOWER RANGEDCRIT RANGEDHIT STA STR TOHIT" },
        { "Beast Mastery", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE INT RANGEDATTACKPOWER RANGEDCRIT RANGEDHIT STA STR TOHIT" },
        { "Survival", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE INT RANGEDATTACKPOWER RANGEDCRIT RANGEDHIT STA STR TOHIT" },
    },
    ROGUE = {
        { "Combat", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Assassination", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Subtlety", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
    },
    PRIEST = {
        { "Discipline", "CRIT HASTE INT MANAREG SPELLPOW SPI STA" },
        { "Holy", "CRIT HASTE INT MANAREG SPELLPOW SPI STA" },
        { "Shadow", "CRIT HASTE INT MANAREG SPELLPOW SPI STA TOHIT" },
    },
    DEATHKNIGHT = {
        { "Blood (DPS)", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Unholy (DPS)", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Frost (DPS)", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Tanking", "AGI ARMORPEN ATTACKPOWER CRIT DEFENSE DODGE EXPERTISE HASTE PARRY STA STR TOHIT" },
    },
    SHAMAN = {
        { "Elemental", "BLOCK BLOCKVALUE CRIT HASTE INT SPELLPOW STA TOHIT" },
        { "Enhancement", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE INT STA STR TOHIT" },
        { "Restoration", "BLOCK BLOCKVALUE CRIT HASTE INT MANAREG SPELLPOW STA" },
    },
    MAGE = {
        { "Arcane", "CRIT HASTE INT SPELLPOW SPI STA TOHIT" },
        { "Fire", "CRIT HASTE INT SPELLPOW SPI STA TOHIT" },
        { "Frost", "CRIT HASTE INT SPELLPOW SPI STA TOHIT" },
    },
    WARLOCK = {
        { "Affliction", "CRIT HASTE INT SPELLPOW SPI STA TOHIT" },
        { "Demonology", "CRIT HASTE INT SPELLPOW SPI STA TOHIT" },
        { "Destruction", "CRIT HASTE INT SPELLPOW SPI STA TOHIT" },
    },
    DRUID = {
        { "Balance", "CRIT HASTE INT MANAREG SPELLPOW SPI STA TOHIT" },
        { "Feral (DPS)", "AGI ARMORPEN ATTACKPOWER CRIT EXPERTISE HASTE STA STR TOHIT" },
        { "Feral (Tank)", "AGI ARMORPEN ATTACKPOWER CRIT DEFENSE DODGE EXPERTISE HASTE STA STR TOHIT" },
        { "Restoration", "CRIT HASTE INT MANAREG SPELLPOW SPI STA" },
    },
}
GS_Tokens = {
    [40610] = { score = 310, group = "Conqueror", slot = 5, level = 200 },
    [40611] = { score = 310, group = "Protector", slot = 5, level = 200 },
    [40612] = { score = 310, group = "Vanquisher", slot = 5, level = 200 },
    [40613] = { score = 233, group = "Conqueror", slot = 10, level = 200 },
    [40614] = { score = 233, group = "Protector", slot = 10, level = 200 },
    [40615] = { score = 233, group = "Vanquisher", slot = 10, level = 200 },
    [40616] = { score = 310, group = "Conqueror", slot = 1, level = 200 },
    [40617] = { score = 310, group = "Protector", slot = 1, level = 200 },
    [40618] = { score = 310, group = "Vanquisher", slot = 1, level = 200 },
    [40619] = { score = 310, group = "Conqueror", slot = 7, level = 200 },
    [40620] = { score = 310, group = "Protector", slot = 7, level = 200 },
    [40621] = { score = 310, group = "Vanquisher", slot = 7, level = 200 },
    [40622] = { score = 233, group = "Conqueror", slot = 3, level = 200 },
    [40623] = { score = 233, group = "Protector", slot = 3, level = 200 },
    [40624] = { score = 233, group = "Vanquisher", slot = 3, level = 200 },
    [40625] = { score = 348, group = "Conqueror", slot = 5, level = 213 },
    [40626] = { score = 348, group = "Protector", slot = 5, level = 213 },
    [40627] = { score = 348, group = "Vanquisher", slot = 5, level = 213 },
    [40628] = { score = 261, group = "Conqueror", slot = 10, level = 213 },
    [40629] = { score = 261, group = "Protector", slot = 10, level = 213 },
    [40630] = { score = 261, group = "Vanquisher", slot = 10, level = 213 },
    [40631] = { score = 348, group = "Conqueror", slot = 1, level = 213 },
    [40632] = { score = 348, group = "Protector", slot = 1, level = 213 },
    [40633] = { score = 348, group = "Vanquisher", slot = 1, level = 213 },
    [40634] = { score = 348, group = "Conqueror", slot = 7, level = 213 },
    [40635] = { score = 348, group = "Protector", slot = 7, level = 213 },
    [40636] = { score = 348, group = "Vanquisher", slot = 7, level = 213 },
    [40637] = { score = 261, group = "Conqueror", slot = 3, level = 213 },
    [40638] = { score = 261, group = "Protector", slot = 3, level = 213 },
    [40639] = { score = 261, group = "Vanquisher", slot = 3, level = 213 },
    [45632] = { score = 385, group = "Conqueror", slot = 5, level = 226 },
    [45633] = { score = 385, group = "Protector", slot = 5, level = 226 },
    [45634] = { score = 385, group = "Vanquisher", slot = 5, level = 226 },
    [45635] = { score = 365, group = "Conqueror", slot = 5, level = 219 },
    [45636] = { score = 365, group = "Protector", slot = 5, level = 219 },
    [45637] = { score = 365, group = "Vanquisher", slot = 5, level = 219 },
    [45638] = { score = 385, group = "Conqueror", slot = 1, level = 226 },
    [45639] = { score = 385, group = "Protector", slot = 1, level = 226 },
    [45640] = { score = 385, group = "Vanquisher", slot = 1, level = 226 },
    [45641] = { score = 289, group = "Conqueror", slot = 10, level = 226 },
    [45642] = { score = 289, group = "Protector", slot = 10, level = 226 },
    [45643] = { score = 289, group = "Vanquisher", slot = 10, level = 226 },
    [45644] = { score = 274, group = "Conqueror", slot = 10, level = 219 },
    [45645] = { score = 274, group = "Protector", slot = 10, level = 219 },
    [45646] = { score = 274, group = "Vanquisher", slot = 10, level = 219 },
    [45647] = { score = 365, group = "Conqueror", slot = 1, level = 219 },
    [45648] = { score = 365, group = "Protector", slot = 1, level = 219 },
    [45649] = { score = 365, group = "Vanquisher", slot = 1, level = 219 },
    [45650] = { score = 365, group = "Conqueror", slot = 7, level = 219 },
    [45651] = { score = 365, group = "Protector", slot = 7, level = 219 },
    [45652] = { score = 365, group = "Vanquisher", slot = 7, level = 219 },
    [45653] = { score = 385, group = "Conqueror", slot = 7, level = 226 },
    [45654] = { score = 385, group = "Protector", slot = 7, level = 226 },
    [45655] = { score = 385, group = "Vanquisher", slot = 7, level = 226 },
    [45656] = { score = 289, group = "Conqueror", slot = 3, level = 226 },
    [45657] = { score = 289, group = "Protector", slot = 3, level = 226 },
    [45658] = { score = 289, group = "Vanquisher", slot = 3, level = 226 },
    [45659] = { score = 274, group = "Conqueror", slot = 3, level = 219 },
    [45660] = { score = 274, group = "Protector", slot = 3, level = 219 },
    [45661] = { score = 274, group = "Vanquisher", slot = 3, level = 219 },
}

-- GearScore: наскільки річ корисна спеку. Характеристики бере GetItemStats: від мови клієнта це не залежить.
local _, G = ...

GS_ItemStatKeys = {
	ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
	ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI",
	ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK", ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKVALUE",
	ITEM_MOD_DODGE_RATING_SHORT = "DODGE", ITEM_MOD_PARRY_RATING_SHORT = "PARRY",
	ITEM_MOD_RESILIENCE_RATING_SHORT = "RESILIENCE", ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ARMORPEN",
	ITEM_MOD_EXPERTISE_RATING_SHORT = "EXPERTISE", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE",
	ITEM_MOD_ATTACK_POWER_SHORT = "ATTACKPOWER", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RANGEDATTACKPOWER",
	ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_RANGED_RATING_SHORT = "RANGEDCRIT",
	ITEM_MOD_HIT_RATING_SHORT = "TOHIT", ITEM_MOD_HIT_MELEE_RATING_SHORT = "TOHIT", ITEM_MOD_HIT_RANGED_RATING_SHORT = "RANGEDHIT",
	ITEM_MOD_HASTE_RATING_SHORT = "HASTE", ITEM_MOD_HASTE_MELEE_RATING_SHORT = "HASTE",
	ITEM_MOD_SPELL_PENETRATION_SHORT = "SPELLPEN", ITEM_MOD_SPELL_POWER_SHORT = "SPELLPOW",
	ITEM_MOD_POWER_REGEN0_SHORT = "MANAREG", ITEM_MOD_MANA_REGENERATION_SHORT = "MANAREG",
	RESISTANCE2_NAME = "FIRERES", RESISTANCE4_NAME = "FROSTRES", RESISTANCE5_NAME = "SHADOWRES", RESISTANCE6_NAME = "ARCANERES",
}

local function Add(stats, link)
    for key, value in pairs(link and GetItemStats(link) or {}) do
        local stat = GS_ItemStatKeys[key]
        if stat then stats[stat] = (stats[stat] or 0) + value end
    end
end
local useful = {}
for class, specs in pairs(GS_Specs) do
    useful[class] = {}
    for i, spec in ipairs(specs) do
        local t = {}
        for stat in spec[2]:gmatch("%S+") do t[stat] = true end
        useful[class][i] = t
    end
end
-- Сума характеристик у тій самій мірі, що й бюджет речі
local POW = 1.7095
local function Budget(stats, want, wanted)
    local sum = 0
    for stat, value in pairs(stats) do
        if (want[stat] or false) == wanted then sum = sum + (value * (GS_StatCost[stat] or 0)) ^ POW end
    end
    return sum
end
local function Minus(score, useless) return math.max(0, (score / 1.74) ^ POW - useless) end

function G.SpecScore(link, class, index)
    local want = useful[class] and useful[class][index]
    local score, _, loc = G.ItemScore(link)
    if not want or not loc or score <= 0 then return 0 end
    local own, gems = {}, {}
    Add(own, link)
    for i = 1, 3 do Add(gems, select(2, GetItemGem(link, i))) end
    local kind = GS_ItemTypes[loc]
    local weapon = loc:find("WEAPON", 1, true) or loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT"
    local sum
    if weapon or loc == "INVTYPE_TRINKET" or loc == "INVTYPE_RELIC" or loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" or loc == "INVTYPE_THROWN" then
        -- тут чимало важить не в характеристиках (шкода, ефекти): від оцінки віднімаємо зайве
        sum = Minus(score, Budget(own, want, false)) + Budget(gems, want, true)
    else
        for stat, value in pairs(gems) do own[stat] = (own[stat] or 0) + value end
        sum = Budget(own, want, true)
    end
    return math.floor(sum ^ (1 / POW) * 1.74 * G.SlotFactor(class, kind.slots[1]))
end

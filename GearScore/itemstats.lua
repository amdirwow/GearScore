-- Item stats for the spec scores (weights.lua), in place of the BonusScanner
-- addon. BonusScanner read the tooltip text with English/Russian patterns, so
-- on this server's Ukrainian texts it found next to nothing; GetItemStats()
-- does not depend on the language. Gems are added; enchants are not counted.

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

GS_ItemStats = {}

local function AddStats(Bonuses, ItemLink)
	local Stats = ItemLink and GetItemStats(ItemLink)
	if not Stats then return; end
	for Key, Value in pairs(Stats) do
		local Stat = GS_ItemStatKeys[Key]
		if Stat then Bonuses[Stat] = (Bonuses[Stat] or 0) + Value; end
	end
end

-- Same result shape as BonusScanner:ScanItem(): { STR = 40, CRIT = 20, ... }.
function GS_ItemStats:ScanItem(ItemLink)
	if not ItemLink or ItemLink == "" then return nil; end
	local Bonuses = {}
	AddStats(Bonuses, ItemLink)
	for i = 1, 3 do
		local _, GemLink = GetItemGem(ItemLink, i)
		AddStats(Bonuses, GemLink)
	end
	return Bonuses
end

-- Same as BonusScanner:GetEmptySockets(): meta, red, yellow, blue.
function GS_ItemStats:GetEmptySockets(ItemLink)
	if not ItemLink or ItemLink == "" then return 0, 0, 0, 0; end
	if not GS_ItemStatsTooltip then
		GS_ItemStatsTooltip = CreateFrame("GameTooltip", "GS_ItemStatsTooltip", UIParent, "GameTooltipTemplate")
	end
	local Tooltip = GS_ItemStatsTooltip
	for i = 1, 10 do
		local Texture = _G["GS_ItemStatsTooltipTexture"..i]
		if Texture then Texture:SetTexture(""); end
	end
	Tooltip:SetOwner(UIParent, "ANCHOR_NONE")
	Tooltip:ClearLines()
	Tooltip:SetHyperlink(ItemLink)
	local Meta, Red, Yellow, Blue = 0, 0, 0, 0
	for i = 1, 10 do
		local Texture = _G["GS_ItemStatsTooltipTexture"..i]
		local Path = Texture and Texture:IsShown() and Texture:GetTexture()
		if Path == "Interface\\ItemSocketingFrame\\UI-EmptySocket-Meta" then Meta = Meta + 1; end
		if Path == "Interface\\ItemSocketingFrame\\UI-EmptySocket-Red" then Red = Red + 1; end
		if Path == "Interface\\ItemSocketingFrame\\UI-EmptySocket-Yellow" then Yellow = Yellow + 1; end
		if Path == "Interface\\ItemSocketingFrame\\UI-EmptySocket-Blue" then Blue = Blue + 1; end
	end
	Tooltip:Hide()
	return Meta, Red, Yellow, Blue
end

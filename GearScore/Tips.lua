-- GearScore: рядки в підказках, цифра у вікні персонажа, чат.
local _, G = ...
local MUTE = { 0.56, 0.60, 0.68 }

---------------------------------------------------------------------------------------------------
-- Гравець

local function UnitTip(tip)
    if not G.On("Player") then return end
    local name, unit = tip:GetUnit()
    if not unit or not UnitIsPlayer(unit) then return end
    name = UnitName(unit)
    local me = UnitName("player")
    if name ~= me and not InCombatLockdown() then G.Ask(name, "hover") end
    local rec = G.Players()[name]
    if not rec or not tonumber(rec.GearScore) then
        if G.Pending(name) then tip:AddLine("GearScore: запит...", unpack(MUTE)) end
        return
    end
    if rec.GearScore <= 0 then return end
    local r, g, b = G.Tone(rec.GearScore)
    if G.On("Level") then tip:AddDoubleLine("GearScore: " .. rec.GearScore, "рівень речей " .. (rec.Average or 0), r, g, b, r, g, b)
    else tip:AddLine("GearScore: " .. rec.GearScore, r, g, b) end
    if G.On("Date2") and not G.ServerAge(rec, true) then
        local min, text, ar, ag, ab = G.Age(rec)
        if min and min >= 10 then tip:AddLine("Дані: " .. text, ar, ag, ab) end
    end
    local mine = G.On("Compare") and name ~= me and G.Players()[me]
    if mine then
        local d = mine.GearScore - rec.GearScore
        tip:AddDoubleLine("Твій GearScore: " .. mine.GearScore, (d > 0 and "+" or "") .. d, 0.93, 0.91, 0.85, d < 0 and 0.95 or 0.49, d < 0 and 0.40 or 0.86, d < 0 and 0.34 or 0.42)
    end
    if G.On("Detail") and not rec.ServerSummary then
        for slot = 1, 18 do
            local code = slot ~= 4 and rec.Equip[slot]
            local item, _, quality = GetItemInfo(G.HasItem(code) and "item:" .. code or 0)
            if item then
                local score, level, _, tone = G.ItemScore("item:" .. code)
                local ir, ig, ib = GetItemQualityColor(quality)
                local sr, sg, sb = G.Tone(tone or 0)
                tip:AddDoubleLine(item, math.max(0, math.floor(score * G.SlotFactor(G.Class(rec), slot))) .. (G.On("Level") and " (" .. level .. ")" or ""), ir, ig, ib, sr, sg, sb)
            end
        end
    end
end
GameTooltip:HookScript("OnTooltipSetUnit", UnitTip)

-- Прийшов запис гравця під курсором: перемалювати підказку
G.Listen(function(what, name)
    if what ~= "record" or not GameTooltip:IsVisible() then return end
    local _, unit = GameTooltip:GetUnit()
    if unit and UnitExists(unit) and UnitIsPlayer(unit) and UnitName(unit) == name then GameTooltip:SetUnit(unit) end
end)

---------------------------------------------------------------------------------------------------
-- Річ

-- Назва підкласу мовою клієнта -> номер
local kinds
local function Kinds()
    if kinds then return kinds end
    kinds = { weapon = {}, armor = {} }
    for i, name in ipairs({ GetAuctionItemSubClasses(1) }) do kinds.weapon[name] = i end
    for i, name in ipairs({ GetAuctionItemSubClasses(2) }) do kinds.armor[name] = i end
    return kinds
end
local function Has(text, n) return (" " .. text .. " "):find(" " .. n .. " ", 1, true) end
-- Чи класові це до речі: зброя - яку вміє, броня - за обмеженням з налаштувань
function G.CanWear(class, link, token)
    local wear = G.WEAR[class]
    if not wear then return end
    if token then return token.group == wear.token end
    local _, _, _, _, _, kind, sub, _, loc = GetItemInfo(link)
    if loc == "INVTYPE_CLOAK" or loc == "INVTYPE_FINGER" or loc == "INVTYPE_TRINKET" or loc == "INVTYPE_NECK" then return true end
    local weapon, armor = Kinds().weapon[sub or ""], Kinds().armor[sub or ""]
    if select(1, GetAuctionItemClasses()) == kind then return weapon and Has(wear.weapon, weapon) end
    if not armor or not Has(wear.armor, armor) then return end
    if armor < 2 or armor > 5 or armor == wear.main or GS_Settings.Restrict == 1 then return true end
    local light = GS_Settings.Restrict ~= 3 and G.LIGHT[class]
    return light == true or light and armor >= light
end

-- На скільки зміниться GearScore гравця, якщо він одягне цю річ
function G.Gain(rec, link)
    local score, _, loc, _, token = G.ItemScore(link)
    local class = G.Class(rec)
    local function Worn(slot)
        local code = rec.Equip[slot]
        if not G.HasItem(code) then return 0 end
        return math.max(0, (G.ItemScore("item:" .. code))), select(9, GetItemInfo("item:" .. code))
    end
    if token then return score - (Worn(token.slot)) end
    local slots = GS_ItemTypes[loc].slots
    if slots[1] ~= 16 and slots[1] ~= 17 then
        local least
        for _, slot in ipairs(slots) do local s = Worn(slot); if not least or s < least then least = s end end
        return (score - least) * G.SlotFactor(class, slots[1])
    end
    local main, mainLoc = Worn(16)
    local off, offLoc = Worn(17)
    local twoMain, twoOff = mainLoc == "INVTYPE_2HWEAPON", offLoc == "INVTYPE_2HWEAPON"
    local grip = mainLoc and offLoc and (twoMain or twoOff)
    local now = (main + off) * (grip and 0.5 or 1)
    local best
    local function Try(m, o, half) local sum = (m + o) * (half and 0.5 or 1); if not best or sum > best then best = sum end end
    if loc == "INVTYPE_2HWEAPON" then
        if grip then Try(score, off, true); Try(main, score, true) else Try(score, 0) end
    elseif loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND" then
        Try(score, off, twoOff)
        if loc == "INVTYPE_WEAPON" and (offLoc == "INVTYPE_WEAPON" or offLoc == "INVTYPE_WEAPONOFFHAND") then Try(main, score, twoMain) end
    else
        if twoMain and not offLoc then return nil end -- до ліворучної речі бракує праворучної: порівнювати нема з чим
        Try(main, score, twoMain)
    end
    return (best - now) * G.SlotFactor(class, 16)
end

local function GroupUnits()
    local t, raid = {}, GetNumRaidMembers()
    if raid > 0 then for i = 1, raid do t[i] = "raid" .. i end return t end
    t[1] = "player"
    for i = 1, GetNumPartyMembers() do t[#t + 1] = "party" .. i end
    return t
end
-- Рядок "Класи: ..." з підказки: чужому класові така річ ні до чого
local function OnlyFor(tip)
    local head = ITEM_CLASSES_ALLOWED:gsub("%%s.*$", "")
    for i = 2, tip:NumLines() do
        local text = _G[tip:GetName() .. "TextLeft" .. i]:GetText()
        if text and text:sub(1, #head) == head then return text:sub(#head + 1) .. "," end
    end
end
local function LootTip(tip, link, token)
    local rows, wait, only = {}, 0, OnlyFor(tip)
    for _, unit in ipairs(GroupUnits()) do
        local name, _ = UnitName(unit)
        local _, class = UnitClass(unit)
        if name and class and G.CanWear(class, link, token) and (not only or only:find(LOCALIZED_CLASS_NAMES_MALE[class] .. ",", 1, true)) then
            local rec = G.Players()[name]
            if not G.ServerAge(rec) then G.Ask(name, nil, 600) end
            if rec and not rec.ServerSummary and (tonumber(rec.GearScore) or 0) > 0 then
                local gain = G.Gain(rec, link)
                if gain then rows[#rows + 1] = { name = name, class = class, gain = math.floor(gain + 0.5), part = gain / rec.GearScore * 100 } end
            elseif G.Pending(name) then wait = wait + 1 end
        end
    end
    if not rows[1] and wait == 0 then return end
    table.sort(rows, function(a, b) if a.part ~= b.part then return a.part > b.part end return a.name < b.name end)
    tip:AddLine("Кому в групі річ корисніша:", 0.84, 0.63, 0.24)
    for i = 1, math.min(#rows, 10) do
        local v = rows[i]
        local r, g, b = G.ClassColor(v.class)
        local up, same = v.gain > 0, v.gain == 0
        tip:AddDoubleLine(v.name, ("%s%d (%s%.1f%%)"):format(up and "+" or "", v.gain, up and "+" or "", v.part), r, g, b, up and 0.49 or same and 0.9 or 0.95, up and 0.86 or same and 0.85 or 0.40, up and 0.42 or same and 0.45 or 0.34)
    end
    if #rows > 10 then tip:AddLine("... і ще " .. #rows - 10, unpack(MUTE)) end
    if wait > 0 then tip:AddLine("Чекаємо на дані: " .. wait, unpack(MUTE)) end
end

local function ItemTip(tip)
    if not GS_Settings then return end
    local _, link = tip:GetItem()
    if not link then return end
    local score, level, loc, tone, token = G.ItemScore(link)
    if not token and not IsEquippableItem(link) then return end
    if not token and (score < 0 or not GS_ItemTypes[loc]) then return end
    local _, class = UnitClass("player")
    if G.On("Item") then
        local r, g, b = G.Tone(tone or 0)
        if G.On("Level") and level > 0 then tip:AddDoubleLine("GearScore: " .. score, "рівень речі " .. level, r, g, b, r, g, b)
        else tip:AddLine("GearScore: " .. score, r, g, b) end
        local factor = loc and G.SlotFactor(class, GS_ItemTypes[loc].slots[1]) or 1
        if factor ~= 1 and loc ~= "INVTYPE_THROWN" then tip:AddLine("Для мисливця: " .. math.floor(score * factor), r, g, b) end
    end
    if tip == ShoppingTooltip1 or tip == ShoppingTooltip2 then return end
    if not token then
        for i, spec in ipairs(GS_Specs[class] or {}) do
            if GS_Settings.ShowSpecScores[spec[1]] == 1 then
                local value = G.SpecScore(link, class, i)
                tip:AddLine("Для спеку «" .. GS_SpecDisplayNames[spec[1]] .. "»: " .. value, G.Tone(value * 11.25 / GS_ItemTypes[loc].mod / G.SlotFactor(class, GS_ItemTypes[loc].slots[1])))
            end
        end
    end
    if G.On("ML") and (GetNumPartyMembers() > 0 or GetNumRaidMembers() > 0) then LootTip(tip, link, token) end
end
for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do tip:HookScript("OnTooltipSetItem", ItemTip) end

---------------------------------------------------------------------------------------------------
-- Вікно персонажа

local own = CreateFrame("Frame", "GearScorePanel", PaperDollFrame)
own:SetWidth(70); own:SetHeight(26)
own:SetPoint("BOTTOMLEFT", PaperDollFrame, "TOPLEFT", 72, -265)
own:SetFrameLevel(PaperDollFrame:GetFrameLevel() + 6)
PersonalGearScore = own:CreateFontString(nil, "OVERLAY")
PersonalGearScore:SetFont(GameFontNormal:GetFont(), 14, "OUTLINE")
PersonalGearScore:SetPoint("BOTTOMLEFT", 0, 11)
own.label = own:CreateFontString(nil, "OVERLAY")
own.label:SetFont(GameFontNormal:GetFont(), 9, "OUTLINE")
own.label:SetPoint("BOTTOMLEFT")
own.label:SetTextColor(0.78, 0.76, 0.70)
own.label:SetText("GearScore")
local function DrawOwn()
    if G.On("Panel") then own:Show() else own:Hide() end
    local rec = G.Players()[UnitName("player")]
    if rec then PersonalGearScore:SetText(rec.GearScore); PersonalGearScore:SetTextColor(G.Tone(rec.GearScore)) end
end
G.DrawOwn = DrawOwn
G.Listen(function(what, name) if what == "ready" or name == UnitName("player") then DrawOwn() end end)
PaperDollFrame:HookScript("OnShow", function() G.Ask(UnitName("player"), "show", 60); DrawOwn() end)

---------------------------------------------------------------------------------------------------
-- Чат: оцінка перед словами того, чий запис уже є. Клік по ній відкриває профіль.

local function Chat(_, _, msg, author, ...)
    if not G.On("CHAT") or not msg or not author then return end
    local name = G.CleanName(author)
    local rec = name and G.Players()[name]
    if not rec or (tonumber(rec.GearScore) or 0) <= 0 then return end
    return false, ("%s|Hgearscore:%s|h(%d)|h|r %s"):format(G.Hex(G.Tone(rec.GearScore)), name, rec.GearScore, msg), author, ...
end
for event in ("CHANNEL SAY YELL PARTY PARTY_LEADER RAID RAID_LEADER GUILD OFFICER WHISPER BATTLEGROUND BATTLEGROUND_LEADER"):gmatch("%S+") do
    ChatFrame_AddMessageEventFilter("CHAT_MSG_" .. event, Chat)
end
local SetRef = SetItemRef
function SetItemRef(link, ...)
    local name = type(link) == "string" and link:match("^gearscore:(.+)$")
    if name then G.OpenProfile(name) return end
    return SetRef(link, ...)
end

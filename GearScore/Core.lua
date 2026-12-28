-- GearScore: налаштування, підрахунок, база й обмін із сервером.
-- Оцінку рахує сервер (mod-transmog, відповіді GSTMOGR і GSTMOGL); тут формула потрібна для речей і для себе, поки відповідь у дорозі.
local ADDON, G = ...
GearScoreAmdir = G

local DEFAULTS = {
    Player = 1, Item = 1, Level = 1, Date2 = 1, Compare = -1, Detail = -1, CHAT = -1, ML = -1, Panel = 1,
    Restrict = 2, AutoPrune = 1, DatabaseAgeSlider = 30, Slider = 10,
}
function G.On(key) return GS_Settings and GS_Settings[key] == 1 end
function G.Set(key, on) GS_Settings[key] = on and 1 or -1 end
function G.Print(text) DEFAULT_CHAT_FRAME:AddMessage("|cffd6a13dGearScore:|r " .. text) end
function G.Players()
    local realm = GS_Data and GS_Data[GetRealmName()]
    return realm and realm.Players or {}
end

local listeners = {}
function G.Listen(f) listeners[#listeners + 1] = f end
local function Fire(what, name) for _, f in ipairs(listeners) do f(what, name) end end
G.Fire = Fire

---------------------------------------------------------------------------------------------------
-- Рядки й час

-- strlower гри кирилиці не чіпає
local LOWER = { ["\210\144"] = "\210\145" }
for i = 0x90, 0xAF do LOWER["\208" .. string.char(i)] = i < 0xA0 and "\208" .. string.char(i + 0x20) or "\209" .. string.char(i - 0x20) end
for i = 0x80, 0x8F do LOWER["\208" .. string.char(i)] = "\209" .. string.char(i + 0x10) end
function G.Lower(text) return (strlower(tostring(text or "")):gsub("[\208\210][\128-\191]", LOWER)) end
local Lower = G.Lower

function G.CleanName(name)
    name = tostring(name or ""):gsub("%-.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" or name:find("[%s,\t]") or name == UNKNOWNOBJECT then return nil end
    return name
end

-- Дата в записах - число РРРРММДДггхх, як і було: стара база лишається придатною.
function G.Stamp() return tonumber(date("%Y%m%d%H%M")) end
local function Seconds(stamp)
    stamp = tonumber(stamp)
    if not stamp or stamp < 200000000000 then return nil end
    local function Part(div, size) return math.floor(stamp / div) % size end
    return time({ year = math.floor(stamp / 100000000), month = Part(1000000, 100), day = Part(10000, 100), hour = Part(100, 100), min = Part(1, 100) })
end
-- Вік запису: хвилини, напис, колір
function G.Age(rec)
    local at = rec and Seconds(rec.Date)
    if not at then return nil, "", 0.56, 0.60, 0.68 end
    local min = math.max(0, math.floor((time() - at) / 60))
    if min < 2 then return min, "щойно", 0.49, 0.86, 0.42 end
    if min < 60 then return min, min .. " хв тому", 0.49, 0.86, 0.42 end
    if min < 1440 then return min, math.floor(min / 60) .. " год тому", 0.90, 0.85, 0.45 end
    local days = math.floor(min / 1440)
    if days < 14 then return min, days .. " дн. тому", 0.95, 0.65, 0.30 end
    return min, days .. " дн. тому", 0.95, 0.40, 0.34
end

---------------------------------------------------------------------------------------------------
-- Оцінка речі й спорядження

function G.Tone(score)
    score = math.min(5999, math.max(0, tonumber(score) or 0))
    for _, t in ipairs(G.TONES) do
        if score <= t[2] then
            local k = (score - t[1]) / (t[2] - t[1])
            return t[3][1] + (t[4][1] - t[3][1]) * k, t[3][2] + (t[4][2] - t[3][2]) * k, t[3][3] + (t[4][3] - t[3][3]) * k
        end
    end
end
function G.Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end

-- Оцінка (-1 - річ не оцінюється), рівень речі, INVTYPE, "тон" для кольору
function G.ItemScore(link)
    if not link then return 0, 0 end
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local token = id and GS_Tokens[id]
    if token then
        local mod = (token.slot == 3 or token.slot == 10) and 0.75 or 1
        return token.score, token.level, nil, token.score / mod * 12.25, token
    end
    local _, _, quality, level, _, _, _, _, loc = GetItemInfo(link)
    if not quality or not level then return 0, 0 end
    local kind, scale, use = GS_ItemTypes[loc], 1, level
    if quality == 5 then quality, scale = 4, 1.3 elseif quality < 2 then quality, scale = 2, 0.005 end
    if quality == 7 then quality, use, level = 3, 187.05, 0 end
    local t = (use > 120 and G.FORMULA.high or G.FORMULA.low)[quality]
    if not kind or not t then return -1, level, loc end
    local raw = (use - t[1]) / t[2] * 1.8618
    local score = math.max(0, math.floor(raw * kind.mod * scale))
    if level > 0 and score < 1 then score = 1 end
    return score, level, loc, math.max(1, math.floor(raw) * 12.25)
end

local function IsTwoHand(code) return code and select(9, GetItemInfo("item:" .. code)) == "INVTYPE_2HWEAPON" end
function G.SlotFactor(class, slot) -- мисливцю ближня зброя важить менше, дальня - більше
    if class ~= "HUNTER" then return 1 end
    return (slot == 16 or slot == 17) and 0.3164 or slot == 18 and 5.3224 or 1
end
function G.HasItem(code) return code and code ~= "" and not code:find("^0:") and code ~= "0" end

-- Сума за кодами речей: оцінка, середній рівень, скількох речей клієнт ще не знає
function G.EquipScore(equip, class)
    local sum, levels, count, missing = 0, 0, 0, 0
    local grip = G.HasItem(equip[16]) and G.HasItem(equip[17]) and (IsTwoHand(equip[16]) or IsTwoHand(equip[17])) and 0.5 or 1
    for slot = 1, 18 do
        local code = equip[slot]
        if slot ~= 4 and G.HasItem(code) then
            if GetItemInfo("item:" .. code) then
                local score, level = G.ItemScore("item:" .. code)
                sum = sum + score * G.SlotFactor(class, slot) * ((slot == 16 or slot == 17) and grip or 1)
                levels, count = levels + level, count + 1
            else
                missing = missing + 1
                G.Prime(code)
            end
        end
    end
    return math.max(0, math.floor(sum)), count > 0 and math.floor(levels / count + 0.5) or 0, missing
end

-- Попросити в сервера опис речі, якої клієнт ще не бачив
local prime
function G.Prime(code)
    if not prime then prime = CreateFrame("GameTooltip", "GearScorePrimeTooltip", UIParent, "GameTooltipTemplate") end
    prime:SetOwner(UIParent, "ANCHOR_NONE")
    prime:SetHyperlink("item:" .. code)
end

function GearScore_GetItemCode(link)
    local code = link and tostring(link):match("item:([%-%d:]+)")
    return code, code and code:match("^%d+")
end

---------------------------------------------------------------------------------------------------
-- База

function G.Find(name)
    local players = G.Players()
    if players[name] then return players[name], name end
    local key = Lower(name)
    for stored, rec in pairs(players) do if Lower(stored) == key then return rec, stored end end
end
function G.Class(rec) return rec and G.CLASS_BY_CODE[rec.Class] end
function G.ClassColor(class)
    local c = class and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end
function G.Guild(rec)
    local g = rec and rec.Guild
    return (g and g ~= "" and g ~= "*" and g ~= "<>") and tostring(g) or ""
end
-- Наскільки давно відповідав сервер у цій грі, у секундах. summary - досить і короткої відповіді зі списку.
function G.ServerAge(rec, summary)
    if not rec or rec.Scanned ~= "Server" then return nil end
    local at = not rec.ServerSummary and rec.ServerCachedAt or nil
    if summary and rec.ServerListAt and rec.ServerListAt > (at or 0) then at = rec.ServerListAt end
    local age = at and GetTime() - at
    return age and age >= 0 and age or nil
end

-- Те, що сервер надсилає щоразу, між іграми зберігати ні до чого (GetTime після перезапуску теж інший).
local SESSION = { "Sets", "Sockets", "Stats", "StatString", "TempEnchants", "ServerCachedAt", "ServerListAt", "ServerPendingBuild", "ServerBridge", "ServerBridgeVersion" }
local function Slim()
    if not GS_Data then return end
    GS_Data.CurrentTarget = nil
    local realm = GS_Data[GetRealmName()]
    if realm then realm.CurrentPlayer = nil end
    for _, rec in pairs(G.Players()) do for _, field in ipairs(SESSION) do rec[field] = nil end end
end

-- Прибрати старе й зіпсоване (записи з розсилок давніх версій бувають без полів)
function G.Prune(all)
    local players, me, drop = G.Players(), UnitName("player"), {}
    local limit = G.On("AutoPrune") and (tonumber(GS_Settings.DatabaseAgeSlider) or 30) * 1440
    for key, rec in pairs(players) do
        local broken = type(rec) ~= "table" or not rec.Name or type(rec.Equip) ~= "table" or not G.CLASS_BY_CODE[rec.Class or 0] or not rec.Race or not tonumber(rec.GearScore) or not G.Age(rec)
        if broken or all or key ~= me and limit and G.Age(rec) > limit then drop[#drop + 1] = key end
    end
    for _, key in ipairs(drop) do players[key] = nil end
    return #drop
end

---------------------------------------------------------------------------------------------------
-- Власне спорядження

local function OwnEquip()
    local equip = {}
    for slot = 1, 18 do
        local link = slot ~= 4 and GetInventoryItemLink("player", slot)
        equip[slot] = link and GearScore_GetItemCode(link) or "0:0"
    end
    return equip
end
-- Поки сервер не відповів, рахуємо самі. Відповідь сервера сильніша: клієнт може показувати вигляд трансмогу замість речі.
local function ScanSelf()
    local me = UnitName("player")
    local rec = G.Players()[me]
    if not me or not GS_Data or G.ServerAge(rec) then return rec end
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    local equip = OwnEquip()
    local score, level, missing = G.EquipScore(equip, class)
    if missing > 0 and rec then return rec end
    local raceCode = ({ Human = "HU", Orc = "OR", Dwarf = "DW", NightElf = "NE", Scourge = "UN", Tauren = "TA", Gnome = "GN", Troll = "TR", BloodElf = "BE", Draenei = "DR" })[race] or "HU"
    rec = {
        Name = me, GearScore = score, Average = level, PVP = 1, Spec = 1, Level = UnitLevel("player"), Faction = UnitFactionGroup("player") == "Horde" and "H" or "A",
        Sex = UnitSex("player"), Guild = GetGuildInfo("player") or "*", Race = raceCode, Class = G.CLASS_CODE[class], Location = "Unknown Location",
        Scanned = me, Date = G.Stamp(), Equip = equip, ServerOnline = 1,
    }
    G.Players()[me] = rec
    return rec
end
G.ScanSelf = ScanSelf

-- Так питають інші аддони (RaidBrowser): оцінка й середній рівень речей
function GearScore_GetScore(name, unit)
    if unit and UnitIsUnit(unit, "player") or name == UnitName("player") then ScanSelf() end
    local rec = name and G.Find(name)
    if rec then return rec.GearScore, rec.Average end
    return 0, 0
end
function GearScore_GetItemScore(link)
    local score, level, loc, tone = G.ItemScore(link)
    local r, g, b = G.Tone(tone or 0)
    local kind = loc and GS_ItemTypes[loc]
    return score, level, kind and kind.slots[1] or 50, r, b, g, 0, loc -- колір так і віддавався: червоний, синій, зелений
end
function GearScore_GetQuality(score)
    local r, g, b = G.Tone(score)
    return r, b, g
end

---------------------------------------------------------------------------------------------------
-- Запити. Сервер відповідає раз на 2 секунди й зайве мовчки відкидає, тож у дорозі завжди один запит, а без відповіді він повторюється.

local GAP, WAIT, TRIES, PER_LIST = 2.2, 3, 3, 25
local want, order = {}, {}          -- повні відповіді: [ключ] = { name, kind }, черга
local list, listed = {}, {}         -- імена для короткої відповіді
local flight, lastAt = nil, -10
G.failed = {}                       -- [ключ] = коли сервер так і не відповів
local pump = CreateFrame("Frame")
pump:Hide()

local function TakeFull()
    -- відкритий профіль, потім гравець під курсором
    for _, kind in ipairs({ "show", "hover" }) do
        for i, key in ipairs(order) do if want[key].kind == kind then tremove(order, i); return key end end
    end
    if not list[1] and order[1] then return tremove(order, 1) end
end
local function TakeList()
    local names, text = {}, ""
    while list[1] and #names < PER_LIST do
        local more = text == "" and list[1] or text .. "," .. list[1]
        if #more > 230 and text ~= "" then break end
        text = more
        names[#names + 1] = tremove(list, 1)
    end
    return names, text
end
local function Send()
    lastAt, flight.at, flight.tries = GetTime(), GetTime(), flight.tries + 1
    GearScore_TransmogSetDebug("-> " .. flight.text:gsub("\t", " "))
    SendAddonMessage("GSTMOG", flight.text, "WHISPER", UnitName("player"))
end
local function Land(answered)
    local f = flight
    flight = nil
    if not f then return end
    if f.names then
        for _, name in ipairs(f.names) do
            listed[Lower(name)] = nil
            if not answered or not answered[Lower(name)] then G.failed[Lower(name)] = GetTime() end
        end
        if not answered then Fire("list") end
    else
        want[f.key] = nil
        -- під курсором питаємо один раз, тож і забуваємо про невдачу швидше: за 10 секунд, а не за хвилину
        if not answered then G.failed[f.key] = GetTime() - (f.kind == "hover" and 50 or 0); Fire("failed", f.name) end
    end
end
local function Tick()
    local now = GetTime()
    if flight then
        if now - flight.at < WAIT then return end
        if flight.tries < (flight.kind == "hover" and 1 or TRIES) then Send() else Land() end
        return
    end
    if now - lastAt < GAP then return end
    local key = TakeFull()
    if key then
        flight = { key = key, name = want[key].name, kind = want[key].kind, text = "REQ\t" .. want[key].name, tries = 0 }
    elseif list[1] then
        local names, text = TakeList()
        flight = { names = names, text = "LIST\t" .. text, tries = 0 }
    else pump:Hide() return end
    Send()
end
pump:SetScript("OnUpdate", function(self, e)
    self.wait = (self.wait or 0) - e
    if self.wait <= 0 then self.wait = 0.1; Tick() end
end)

-- kind: show - відкритий профіль, hover - під курсором, інакше - коли дійде черга. age - наскільки свіжий запис уже годиться.
function G.Ask(name, kind, age)
    name = G.CleanName(name)
    if not name or not IsLoggedIn() then return end
    local key = Lower(name)
    local fresh = G.ServerAge((G.Find(name)))
    if fresh and fresh < (age or 15) then return end
    if kind ~= "show" and G.failed[key] and GetTime() - G.failed[key] < 60 then return end
    if kind == "hover" then -- курсор уже далі: попередніх не питаємо
        for i = #order, 1, -1 do if want[order[i]].kind == "hover" and order[i] ~= key then want[order[i]] = nil; tremove(order, i) end end
    end
    if flight and flight.key == key then return end
    if want[key] then
        if kind == "show" or not want[key].kind then want[key].kind = kind end
    else
        want[key] = { name = name, kind = kind }
        order[#order + 1] = key
    end
    if kind == "show" then G.failed[key] = nil end
    pump:Show()
end
function G.Pending(name)
    local key = Lower(name)
    return want[key] ~= nil or listed[key] ~= nil
end
-- Складу вкладки досить короткої відповіді: 25 гравців за раз. Спершу ті, хто в грі.
function G.AskList(entries)
    local need = {}
    for _, e in ipairs(entries) do
        local key = Lower(e.name)
        local age = G.ServerAge((G.Players()[e.name]), true)
        if not listed[key] and (not age or age > 600) and not (G.failed[key] and GetTime() - G.failed[key] < 60) and G.CleanName(e.name) then need[#need + 1] = e end
    end
    table.sort(need, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
    for i = 1, math.min(#need, 300) do
        listed[Lower(need[i].name)] = true
        list[#list + 1] = need[i].name
    end
    if need[1] then pump:Show() end
end

---------------------------------------------------------------------------------------------------
-- Відповіді

local function Decode(text) return (tostring(text or ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function Split(text)
    local parts = {}
    for part in (text .. "~"):gmatch("([^~]*)~") do parts[#parts + 1] = part end
    return parts
end
local function Pairs(text, decode)
    local t = {}
    for key, value in text:gmatch("([^=;]+)=([^;]*)") do
        value = decode and Decode(value) or value
        t[key] = key ~= "guild" and tonumber(value) or value
    end
    return next(t) and t
end
local function Sets(text)
    local sets = { BySlot = {} }
    for entry in text:gmatch("[^^]+") do
        local p = Split(entry)
        local slot, id = tonumber(p[1]), tonumber(p[2])
        if slot and id then sets.BySlot[slot] = { Slot = slot, SetId = id }; sets[id] = sets[id] or {} end
    end
    return next(sets.BySlot) and sets
end
-- setId~~слот~назва: усі речі комплекту так, як їх друкує підказка
local function Members(text)
    local by = {}
    for entry in text:gmatch("[^^]+") do
        local p = Split(entry)
        local id, slot, name = tonumber(p[1]), tonumber(p[3]), p[4] and Decode(p[4])
        if id and slot and name and name ~= "" then
            local m = by[id] or { Rows = {}, NormRows = {}, Ordered = {} }
            by[id] = m
            local row = { SetId = id, Slot = slot, RowName = name }
            m.Rows[name] = row
            m.Ordered[#m.Ordered + 1] = row
            local norm = GearScore_NormalizeSetItemName(name)
            if norm then m.NormRows[norm] = row end
        end
    end
    return by
end

function G.ItemReply(message)
    local fields = {}
    for value in message:gmatch("[^$]+") do fields[#fields + 1] = value end
    local name = fields[1]
    if not name or not GS_Data then return end
    local equip = {}
    for slot = 1, 18 do equip[slot] = slot ~= 4 and fields[slot + 1] or "0:0" end
    local part = {}
    for i = 20, #fields do
        local key, body = fields[i]:match("^(%u+)@(.*)$")
        if key then part[key] = body end
    end
    local meta = part.META and Pairs(part.META, true)
    if not meta then return end
    local class = G.CLASS_BY_ID[meta.class_id or 0]
    local race = G.RACE_CODE[meta.race_id or 0]
    if not class or not race then return end

    local sets = part.SETS and Sets(part.SETS)
    if sets then
        for id, m in pairs(Members(part.MEMB or "")) do if sets[id] then sets[id].Members = m end end
        sets.Bonuses = {}
        for id, needs in (part.SETB or ""):gmatch("(%d+)~([%d,]+)") do
            local t = {}
            for n in needs:gmatch("%d+") do t[#t + 1] = tonumber(n) end
            sets.Bonuses[tonumber(id)] = t
        end
    end
    local sockets, temp = { BySlot = {} }, {}
    for slot, bonus, metaGem in (part.SOCK or ""):gmatch("(%d+)~(%-?%d+)~(%-?%d+)") do
        sockets.BySlot[tonumber(slot)] = { SocketBonusActive = tonumber(bonus), MetaActive = tonumber(metaGem) }
    end
    for slot, id in (part.TEMP or ""):gmatch("(%d+)~(%d+)") do temp[tonumber(slot)] = tonumber(id) end

    local score, level = meta.gs, meta.ilvl
    if not score then score, level = G.EquipScore(equip, class) end
    G.Players()[name] = {
        Name = name, GearScore = score, Average = level or 0, PVP = 1, Spec = 1, Level = meta.level or 0, Faction = meta.faction or "A",
        Sex = meta.sex == 1 and 3 or 2, Guild = meta.guild and meta.guild ~= "" and meta.guild or "*", Race = race, Class = G.CLASS_CODE[class],
        Location = "Unknown Location", Scanned = "Server", Date = G.Stamp(), Equip = equip, ServerCachedAt = GetTime(), ServerOnline = tonumber(meta.online),
        Stats = part.STATS and Pairs(part.STATS), Sets = sets, Sockets = sockets, TempEnchants = temp,
    }
    G.failed[Lower(name)] = nil
    if flight and flight.key == Lower(name) then Land(true) end
    Fire("record", name)
end

-- ім'я~гс~рівень речей~рівень~клас~раса~фракція~у грі~гільдія^...
function G.ListReply(message)
    if not GS_Data then return end
    local players, seen = G.Players(), {}
    for entry in message:gmatch("[^^]+") do
        local p = Split(entry)
        local name, score = Decode(p[1]), tonumber(p[2])
        local class, race = G.CLASS_BY_ID[tonumber(p[5]) or 0], G.RACE_CODE[tonumber(p[6]) or 0]
        if name ~= "" and score and class and race then
            local rec = players[name]
            if not rec or type(rec.Equip) ~= "table" then
                rec = { Name = name, PVP = 1, Sex = 2, Spec = 1, Location = "Unknown Location", Equip = {}, ServerSummary = 1 }
                for slot = 1, 18 do rec.Equip[slot] = "0:0" end
                players[name] = rec
            end
            local guild = Decode(p[9])
            rec.GearScore, rec.Average, rec.Level = score, tonumber(p[3]) or 0, tonumber(p[4]) or 0
            rec.Class, rec.Race, rec.Faction, rec.Guild = G.CLASS_CODE[class], race, p[7] ~= "" and p[7] or "A", guild ~= "" and guild or "*"
            rec.ServerOnline, rec.Scanned, rec.Date, rec.ServerListAt = tonumber(p[8]), "Server", G.Stamp(), GetTime()
            seen[Lower(name)] = true
            G.failed[Lower(name)] = nil
        end
    end
    -- відповідь на давніший запит не означає, що теперішніх імен немає
    for _, name in ipairs(flight and flight.names or {}) do if seen[Lower(name)] then Land(seen) break end end
    Fire("list")
end

---------------------------------------------------------------------------------------------------
-- Події

local f = CreateFrame("Frame")
G.events = f
local selfAt
local function SelfChanged(delay)
    local rec = G.Players()[UnitName("player") or ""]
    if rec then rec.ServerCachedAt = nil end -- до відповіді сервера запис уже не про те, що вдягнено
    selfAt = GetTime() + delay
    f:Show()
end
f:Hide()
f:SetScript("OnUpdate", function(self)
    if not selfAt or GetTime() < selfAt then return end
    selfAt = nil
    self:Hide()
    ScanSelf()
    Fire("record", UnitName("player"))
    G.Ask(UnitName("player"), "show")
end)
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", function(self, event, a1, a2, a3, a4)
    if event == "CHAT_MSG_ADDON" then
        if a3 ~= "WHISPER" or a1 ~= "GSTMOGR" and a1 ~= "GSTMOGL" then return end
        -- Сервер відповідає від нашого імені, а про гравця, який у грі, - від його імені. Інше надіслав чужий аддон.
        if a4 ~= UnitName("player") and not (a1 == "GSTMOGR" and flight and flight.key == Lower(a4) and a2:match("^[^$]*") == a4) then return end
        if a1 == "GSTMOGR" then G.ItemReply(a2) elseif a1 == "GSTMOGL" then G.ListReply(a2) end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then SelfChanged(0.5)
    elseif event == "PLAYER_ENTERING_WORLD" then SelfChanged(2)
    elseif event == "PLAYER_LOGOUT" then Slim()
    elseif event == "ADDON_LOADED" and a1 == ADDON then
        self:UnregisterEvent("ADDON_LOADED")
        GS_Settings = type(GS_Settings) == "table" and GS_Settings or {}
        for key, value in pairs(DEFAULTS) do if GS_Settings[key] == nil then GS_Settings[key] = value end end
        if type(GS_Settings.ShowSpecScores) ~= "table" then GS_Settings.ShowSpecScores = {} end
        GS_Settings.CurrentClassMouseoverItem = nil
        GS_Data = type(GS_Data) == "table" and GS_Data or {}
        local realm = GetRealmName()
        GS_Data[realm] = type(GS_Data[realm]) == "table" and GS_Data[realm] or {}
        GS_Data[realm].Players = GS_Data[realm].Players or {}
        Slim()
        G.Prune()
        Fire("ready")
    end
end)

function G.ResetSettings()
    for key, value in pairs(DEFAULTS) do GS_Settings[key] = value end
    GS_Settings.ShowSpecScores, GS_Settings.Point = {}, nil
end

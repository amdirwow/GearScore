-- GearScore: вікно - профіль гравця, база, налаштування. Команда /gs.
local _, G = ...
local K = G.Kit
local C, Size, Fill, Text, Edge, Panel, Button, Head = K.C, K.Size, K.Fill, K.Text, K.Edge, K.Panel, K.Button, K.Head

local W, H, PAD = 780, 540, 14
local win, pages, tabs, tab = nil, {}, {}, "profile"
local shown                                 -- чий профіль відкрито

local function Page(name)
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", PAD, -56); p:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    p:Hide()
    pages[name] = p
    return p
end

---------------------------------------------------------------------------------------------------
-- Профіль

local STATS = {
    primary = { { "strength", "Сила" }, { "agility", "Спритність" }, { "stamina", "Витривалість" }, { "intellect", "Інтелект" }, { "spirit", "Дух" }, { "armor", "Броня" }, { "resilience", "Стійкість" } },
    melee = { { "damage", "Шкода" }, { "speed", "Швидкість", "%.2f" }, { "ap", "Сила атаки" }, { "hit", "Влучання", "%.2f%%" }, { "crit", "Крит. удар", "%.2f%%" }, { "haste", "Прискорення", "%.2f%%" }, { "expertise", "Майстерність" } },
    ranged = { { "ranged_damage", "Шкода" }, { "ranged_speed", "Швидкість", "%.2f" }, { "ranged_ap", "Сила атаки" }, { "hit_ranged", "Влучання", "%.2f%%" }, { "crit_ranged", "Крит. удар", "%.2f%%" }, { "haste_ranged", "Прискорення", "%.2f%%" } },
    caster = { { "spellpower", "Сила заклинань" }, { "healpower", "Дод. зцілення" }, { "hit_spell", "Влучання", "%.2f%%" }, { "crit_spell", "Крит. удар", "%.2f%%" }, { "haste_spell", "Прискорення", "%.2f%%" }, { "mp5", "Мана за 5 с" } },
    defense = { { "defense", "Захист" }, { "dodge", "Ухилення", "%.2f%%" }, { "parry", "Парирування", "%.2f%%" }, { "block", "Блокування", "%.2f%%" }, { "armor", "Броня" }, { "resilience", "Стійкість" } },
}
local kind                                  -- що показувати в другій половині; nil - за класом

local function OwnStats()
    local function Rate(n) return GetCombatRatingBonus(n) or 0 end
    local s = {}
    for i, key in ipairs({ "strength", "agility", "stamina", "intellect", "spirit" }) do s[key] = select(2, UnitStat("player", i)) end
    s.armor = select(2, UnitArmor("player"))
    local base, extra = UnitDefense("player")
    s.defense = base + extra
    s.dodge, s.parry, s.block, s.resilience = GetDodgeChance(), GetParryChance(), GetBlockChance(), GetCombatRating(CR_CRIT_TAKEN_MELEE)
    local lo, hi = UnitDamage("player")
    s.damage, s.speed = ("%d-%d"):format(lo, hi), UnitAttackSpeed("player")
    local a, up, down = UnitAttackPower("player")
    s.ap = a + up + down
    local speed, rlo, rhi = UnitRangedDamage("player")
    s.ranged_damage, s.ranged_speed = ("%d-%d"):format(rlo or 0, rhi or 0), speed
    a, up, down = UnitRangedAttackPower("player")
    s.ranged_ap = a + up + down
    s.crit, s.crit_ranged, s.expertise = GetCritChance(), GetRangedCritChance(), GetExpertise()
    s.hit, s.hit_ranged, s.hit_spell = Rate(CR_HIT_MELEE), Rate(CR_HIT_RANGED), Rate(CR_HIT_SPELL)
    s.haste, s.haste_ranged, s.haste_spell = Rate(CR_HASTE_MELEE), Rate(CR_HASTE_RANGED), Rate(CR_HASTE_SPELL)
    s.spellpower, s.crit_spell = 0, 0
    for school = 2, 7 do
        s.spellpower = math.max(s.spellpower, GetSpellBonusDamage(school))
        s.crit_spell = math.max(s.crit_spell, GetSpellCritChance(school))
    end
    s.healpower, s.mp5 = GetSpellBonusHealing(), math.floor((GetManaRegen() or 0) * 5)
    return s
end
local function StatText(value, how)
    if value == nil then return "-" end
    if value == "0-0" then return "немає" end
    if type(value) == "string" then return value end
    return how and how:format(value) or tostring(math.floor(value + 0.5))
end
local function DefaultKind(class, s)
    if class == "HUNTER" then return "ranged" end
    if class == "MAGE" or class == "PRIEST" or class == "WARLOCK" then return "caster" end
    s = s or {}
    if (class == "SHAMAN" or class == "DRUID" or class == "PALADIN") and (tonumber(s.spellpower) or 0) > (tonumber(s.ap) or 0) then return "caster" end
    if (class == "WARRIOR" or class == "DEATHKNIGHT" or class == "PALADIN") and (tonumber(s.defense) or 0) >= 500 then return "defense" end
    return "melee"
end

local function UnitOf(name)
    for _, unit in ipairs({ "player", "target", "mouseover", "focus" }) do if UnitIsPlayer(unit) and UnitName(unit) == name then return unit end end
    for i = 1, GetNumRaidMembers() do if UnitName("raid" .. i) == name then return "raid" .. i end end
    for i = 1, GetNumPartyMembers() do if UnitName("party" .. i) == name then return "party" .. i end end
end

local SLOTS = { left = { 1, 2, 3, 15, 5, 9, 10 }, right = { 6, 7, 8, 11, 12, 13, 14 }, low = { 16, 17, 18 } }
local SLOT_NAME = {
    "HeadSlot", "NeckSlot", "ShoulderSlot", nil, "ChestSlot", "WaistSlot", "LegsSlot", "FeetSlot", "WristSlot", "HandsSlot",
    "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot", "BackSlot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot",
}
local slots = {}
local ICON = 38

local function CreateSlot(parent, id, side)
    local b = CreateFrame("Button", nil, parent)
    Size(b, ICON, ICON)
    Fill(b, "BACKGROUND", C.ink):SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    Edge(b, nil, nil, 2)
    b.empty = select(2, GetInventorySlotInfo(SLOT_NAME[id]))
    b.score = Text(b, 13, C.text, side == "right" and "RIGHT" or "LEFT")
    b.level = Text(b, 11, C.mute, side == "right" and "RIGHT" or "LEFT")
    if side == "right" then b.score:SetPoint("TOPRIGHT", b, "TOPLEFT", -7, -5); b.level:SetPoint("TOPRIGHT", b.score, "BOTTOMRIGHT", 0, -3)
    else b.score:SetPoint("TOPLEFT", b, "TOPRIGHT", 7, -5); b.level:SetPoint("TOPLEFT", b.score, "BOTTOMLEFT", 0, -3) end
    function b:Draw(code, class, grip)
        self.code = G.HasItem(code) and code or nil
        local name, link, quality, _, _, _, _, _, _, icon
        if self.code then name, link, quality, _, _, _, _, _, _, icon = GetItemInfo("item:" .. self.code) end
        self.link = link
        if not self.code then
            self.icon:SetTexture(self.empty); self.icon:SetTexCoord(0, 1, 0, 1); self.icon:SetVertexColor(0.45, 0.45, 0.5)
            self:SetEdge(C.line); self.score:SetText(""); self.level:SetText("")
            return true
        end
        self.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark"); self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); self.icon:SetVertexColor(1, 1, 1)
        if not name then self:SetEdge(C.line); self.score:SetText("..."); self.score:SetTextColor(unpack(C.mute)); self.level:SetText(""); G.Prime(self.code) return end
        local r, g, bl = GetItemQualityColor(quality)
        self:SetEdge({ r, g, bl })
        local score, level, _, tone = G.ItemScore(link)
        self.score:SetText(math.floor(math.max(0, score) * G.SlotFactor(class, id) * (id > 15 and id < 18 and grip or 1)))
        self.score:SetTextColor(G.Tone(tone or 0))
        self.level:SetText(level > 0 and "рів. " .. level or "")
        return true
    end
    b:SetScript("OnEnter", function(self)
        local rec = shown and G.Find(shown)
        if not self.code or not rec then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        G.SetRecordItem(GameTooltip, rec, id)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) if self.link then HandleModifiedItemClick(self.link) end end)
    slots[id] = b
    return b
end

local function BuildProfile()
    local p = Page("profile")
    p.name = K.Edit(p, 158, 26, "Ім'я гравця", function(text) if G.CleanName(text) then G.OpenProfile(G.CleanName(text)) end end)
    p.name:SetPoint("TOPLEFT")
    p.find = Button(p, 74, 26, "Знайти", function() p.name:GetScript("OnEnterPressed")(p.name) end):Kind("gold")
    p.find:SetPoint("TOPLEFT", 164, 0)

    local s = Panel(p, 238, 398)
    s:SetPoint("TOPLEFT", 0, -34)
    Head(s, "ОСНОВНІ", 12, -10)
    p.rows = {}
    for i = 1, 14 do
        local y = -28 - (i - 1) * 20 - (i > 7 and 82 or 0)
        local a, b = Text(s, 12, C.mute), Text(s, 13, C.text, "RIGHT")
        a:SetPoint("TOPLEFT", 12, y); b:SetPoint("TOPRIGHT", -12, y)
        p.rows[i] = { a, b }
    end
    p.kinds = K.Choice(s, 214, 24, 2, { { "melee", "Ближній бій" }, { "ranged", "Дальній бій" }, { "caster", "Магія" }, { "defense", "Захист" } },
        function() return p.kind end, function(k) kind = k; G.Draw() end)
    p.kinds:SetPoint("TOPLEFT", 12, -182)
    p.noStats = Text(s, 12, C.mute, "CENTER")
    p.noStats:SetPoint("TOPLEFT", 14, -60); p.noStats:SetPoint("TOPRIGHT", -14, -60)

    p.invite = Button(p, 76, 26, "У групу", function() if shown then InviteUnit(shown) end end)
    p.invite:SetPoint("BOTTOMLEFT")
    p.whisper = Button(p, 76, 26, "Шепнути", function() if shown then ChatFrame_SendTell(shown) end end)
    p.whisper:SetPoint("BOTTOMLEFT", 81, 0)
    p.forget = Button(p, 76, 26, "Забути", function()
        local _, key = G.Find(shown or "")
        if key then G.Players()[key] = nil; G.ShowTab("base") end
    end, "Забути", "Прибрати запис цього гравця з бази"):Kind("red")
    p.forget:SetPoint("BOTTOMLEFT", 162, 0)

    local x = Panel(p, W - PAD * 2 - 248, 470)
    x:SetPoint("TOPLEFT", 248, 0)
    p.title = Text(x, 18); p.title:SetPoint("TOPLEFT", 14, -12)
    p.info = Text(x, 12, C.mute); p.info:SetPoint("TOPLEFT", 14, -36)
    p.guild = Text(x, 12, C.brass); p.guild:SetPoint("TOPLEFT", 14, -53)
    p.score = Text(x, 26, C.text, "RIGHT"); p.score:SetPoint("TOPRIGHT", -14, -10)
    p.level = Text(x, 12, C.mute, "RIGHT"); p.level:SetPoint("TOPRIGHT", -14, -38)
    p.date = Text(x, 12, C.mute, "RIGHT"); p.date:SetPoint("TOPRIGHT", -14, -54)
    local line = Fill(x, "BORDER", C.line); line:SetHeight(1); line:SetPoint("TOPLEFT", 1, -76); line:SetPoint("TOPRIGHT", -1, -76)
    for i, id in ipairs(SLOTS.left) do CreateSlot(x, id, "left"):SetPoint("TOPLEFT", 14, -88 - (i - 1) * (ICON + 6)) end
    for i, id in ipairs(SLOTS.right) do CreateSlot(x, id, "right"):SetPoint("TOPRIGHT", -14, -88 - (i - 1) * (ICON + 6)) end
    for i, id in ipairs(SLOTS.low) do CreateSlot(x, id, "low"):SetPoint("TOPLEFT", 112 + (i - 1) * 100, -422) end

    local box = CreateFrame("Frame", nil, x)
    box:SetPoint("TOPLEFT", 118, -88); box:SetPoint("BOTTOMRIGHT", x, "TOPRIGHT", -118, -412)
    Fill(box, "BACKGROUND", C.ink):SetAllPoints()
    Edge(box)
    p.model = CreateFrame("DressUpModel", nil, box)
    p.model:SetPoint("TOPLEFT", 1, -1); p.model:SetPoint("BOTTOMRIGHT", -1, 1)
    p.noModel = Text(box, 12, C.mute, "CENTER")
    p.noModel:SetPoint("LEFT", 14, 0); p.noModel:SetPoint("RIGHT", -14, 0)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function(self) self.x = GetCursorPosition() end)
    box:SetScript("OnMouseUp", function(self) self.x = nil end)
    box:SetScript("OnHide", function(self) self.x = nil end)
    box:SetScript("OnUpdate", function(self)
        if not self.x then return end
        local now = GetCursorPosition()
        p.turn = (p.turn or 0) + (now - self.x) * 0.012
        self.x = now
        p.model:SetFacing(p.turn)
    end)
    p:SetScript("OnShow", function() p.dressed = nil end)
    -- речі, яких клієнт ще не знає, довантажуються: перемальовуємо, поки не прийдуть
    p:SetScript("OnUpdate", function(self, e)
        if not self.left then return end
        self.wait = (self.wait or 0) + e
        if self.wait < 0.5 then return end
        self.wait, self.left = 0, self.left > 1 and self.left - 1 or nil
        G.Draw(true)
    end)
end

local function DrawModel(p, rec, force)
    local unit = UnitOf(shown)
    local online = rec and rec.ServerOnline ~= 0
    local see = unit and UnitIsVisible(unit)
    if not see then
        p.dressed = nil
        p.model:Hide()
        p.noModel:SetText(not rec and "" or not online and "Персонаж не в грі" or "Модель видно, коли гравець поруч")
        p.noModel:Show()
        return
    end
    p.noModel:Hide(); p.model:Show()
    local key = shown .. (rec and table.concat(rec.Equip, " ") or "")
    if p.dressed == key and not force then return end
    if p.modelOf ~= shown then p.turn = 0; p.modelOf = shown end
    p.dressed = key
    p.model:SetUnit(unit)
    p.model:SetFacing(p.turn or 0)
    if not rec or rec.ServerSummary then return end
    p.model:Undress()
    for slot = 1, 18 do
        local link = slot ~= 4 and G.HasItem(rec.Equip[slot]) and select(2, GetItemInfo("item:" .. rec.Equip[slot]))
        if link then p.model:TryOn(link) end
    end
end

local function DrawProfile(p, retry)
    local rec, key = G.Find(shown)
    if key then shown = key end
    local me = shown == UnitName("player")
    local full = rec and not rec.ServerSummary
    local class = G.Class(rec)
    if not p.name.focus then p.name:SetText(shown); p.name:SetCursorPosition(0) end
    p.title:SetText(shown)
    p.title:SetTextColor(G.ClassColor(class))
    p.forget:Use(rec and not me); p.invite:Use(not me); p.whisper:Use(not me)
    if rec then
        p.info:SetText(("%s, %s, рівень %s"):format(G.CLASS_NAME[class] or "", G.RACE_NAME[rec.Race] or "", rec.Level or "?"))
        p.guild:SetText(G.Guild(rec) ~= "" and "<" .. G.Guild(rec) .. ">" or "")
        p.score:SetText(rec.GearScore)
        p.score:SetTextColor(G.Tone(rec.GearScore))
        p.level:SetText("середній рівень речей: |cffede8d9" .. (rec.Average or 0) .. "|r")
        local _, text, r, g, b = G.Age(rec)
        p.date:SetText((rec.ServerOnline == 0 and "не в грі, " or "") .. "дані: " .. G.Hex(r, g, b) .. text .. "|r")
    else
        local wait = G.Pending(shown)
        p.info:SetText(wait and "Завантаження..." or "Гравця з таким іменем не знайдено")
        p.guild:SetText(""); p.score:SetText(""); p.level:SetText(""); p.date:SetText("")
    end

    local grip = 1
    if full then
        local function Two(slot) return G.HasItem(rec.Equip[slot]) and select(9, GetItemInfo("item:" .. rec.Equip[slot])) == "INVTYPE_2HWEAPON" end
        if G.HasItem(rec.Equip[16]) and G.HasItem(rec.Equip[17]) and (Two(16) or Two(17)) then grip = 0.5 end
    end
    local all = true
    for id, b in pairs(slots) do if not b:Draw(rec and rec.Equip[id], class, grip) then all = false end end
    if all then p.left = nil elseif not retry then p.left = 20 end
    DrawModel(p, rec, retry)

    local s = me and OwnStats() or rec and rec.Stats
    if s and s.available == 0 then s = nil end
    p.kind = kind or DefaultKind(class, s)
    p.kinds:Draw()
    -- про того, хто не в грі, сервер знає не все: порожніх рядків не показуємо
    local second = {}
    for _, def in ipairs(STATS[p.kind]) do if s and s[def[1]] ~= nil then second[#second + 1] = def end end
    for i, row in ipairs(p.rows) do
        local def = i <= 7 and STATS.primary[i] or second[i - 7]
        row[1]:SetText(s and def and def[2] or ""); row[2]:SetText(s and def and StatText(s[def[1]], def[3]) or "")
    end
    if s then p.noStats:Hide(); p.kinds:Show()
    else
        p.kinds:Hide(); p.noStats:Show()
        p.noStats:SetText(G.Pending(shown) and "Завантаження..." or "")
        if rec and not G.Pending(shown) then p.noStats:SetText("Характеристик немає: сервер збереже їх, коли гравець наступного разу вийде з гри.") end
    end
end

---------------------------------------------------------------------------------------------------
-- База

local LINES, ROW = 18, 21
local group, order, dir, offset, filter = "Party", "GearScore", {}, 0, ""
local view = {}
local Lower = G.Lower
local COLS = {
    { "#", 30, "RIGHT" },
    { "GearScore", 76, "RIGHT", "GearScore", function(v) return tonumber(v.rec and v.rec.GearScore) or -1 end, -1 },
    { "Ім'я", 126, "LEFT", "Name", function(v) return Lower(v.name) end, 1 },
    { "Речі", 48, "CENTER", "iLevel", function(v) return tonumber(v.rec and v.rec.Average) or -1 end, -1 },
    { "Рівень", 54, "CENTER", "Level", function(v) return tonumber(v.level) or 0 end, -1 },
    { "Клас", 108, "LEFT", "Class", function(v) return v.className end, 1 },
    { "Раса", 90, "LEFT", "Race", function(v) return v.race end, 1 },
    { "Гільдія", 126, "LEFT", "Guild", function(v) return Lower(v.guild) end, 1 },
    { "Дані", 78, "RIGHT", "Date", function(v) return tonumber(v.rec and v.rec.Date) or 0 end, -1 },
}

local function Collect(what)
    local out, ask, seen, players = {}, {}, {}, G.Players()
    local function Add(name, info)
        name = G.CleanName(name)
        if not name or seen[name] then return end
        seen[name] = true
        local rec = players[name]
        local class = info.class or G.Class(rec)
        out[#out + 1] = {
            name = name, rec = rec, level = info.level or rec and rec.Level, class = class, className = G.CLASS_NAME[class or ""] or info.className or "",
            race = rec and G.RACE_NAME[rec.Race] or "", guild = info.guild or G.Guild(rec), online = info.online,
        }
        if what ~= "All" and name ~= UnitName("player") then ask[#ask + 1] = { name = name, online = info.online ~= false } end
    end
    if what == "Party" then
        if GetNumRaidMembers() > 0 then
            for i = 1, GetNumRaidMembers() do
                local name, _, _, level, _, class, _, online = GetRaidRosterInfo(i)
                Add(name, { level = level, class = class, online = online and true or false })
            end
        else
            local units = { "player", "party1", "party2", "party3", "party4" }
            for i = 1, GetNumPartyMembers() + 1 do
                local unit = units[i]
                Add(UnitName(unit), { level = UnitLevel(unit), class = select(2, UnitClass(unit)), online = UnitIsConnected(unit) and true or false })
            end
        end
    elseif what == "Guild" then
        for i = 1, GetNumGuildMembers(true) do
            local name, _, _, level, className, _, _, _, online, _, class = GetGuildRosterInfo(i)
            Add(name, { level = level, class = class, className = className, guild = GetGuildInfo("player"), online = online and true or false })
        end
    elseif what == "Friends" then
        for i = 1, GetNumFriends() do
            local name, level, className, _, online = GetFriendInfo(i)
            Add(name, { level = level and level > 0 and level or nil, className = className ~= UNKNOWN and className or nil, online = online and true or false })
        end
    else
        for name, rec in pairs(players) do Add(name, { online = rec.ServerOnline ~= 0 or nil }) end
    end
    return out, ask
end
G.Collect = Collect
local function Sort(t, by, way)
    local col
    for _, c in ipairs(COLS) do if c[4] == by then col = c end end
    way = way or col[6]
    local key = {}
    for _, v in ipairs(t) do key[v] = col[5](v) end
    table.sort(t, function(a, b)
        local x, y = key[a], key[b]
        if x ~= y then if way == 1 then return x < y end return x > y end
        return a.name < b.name
    end)
    return t
end

local function BuildReport(p)
    local r = Panel(p, 330, 236)
    r:SetFrameLevel(p:GetFrameLevel() + 30)
    r:SetPoint("TOPRIGHT", 0, -32)
    r:EnableMouse(true)
    r:Hide()
    Head(r, "КУДИ НАДІСЛАТИ СПИСОК", 14, -12)
    local to, top = "PARTY", GS_Settings.Slider or 10
    local field
    local pick = K.Choice(r, 302, 24, 4, { { "SAY", "Сказати" }, { "PARTY", "Група" }, { "RAID", "Рейд" }, { "GUILD", "Гільдія" }, { "OFFICER", "Офіцери" }, { "TARGET", "Цілі" }, { "WHISPER", "Шепіт" }, { "CHANNEL", "Канал" } },
        function() return to end, function(v) to = v; if v == "WHISPER" or v == "CHANNEL" then field:Show(); field.hint:SetText(v == "WHISPER" and "Ім'я гравця" or "Номер каналу") else field:Hide() end end)
    pick:SetPoint("TOPLEFT", 14, -30)
    field = K.Edit(r, 302, 24, "Ім'я гравця")
    field:SetPoint("TOPLEFT", 14, -90)
    field:Hide()
    Head(r, "СКІЛЬКИ РЯДКІВ", 14, -126)
    local count = K.Choice(r, 302, 24, 4, { { 5, "5" }, { 10, "10" }, { 15, "15" }, { 25, "25" } }, function() return top end, function(v) top = v; GS_Settings.Slider = v end)
    count:SetPoint("TOPLEFT", 14, -144)
    local send = Button(r, 148, 28, "Надіслати", function()
        local channel, who = to, nil
        if to == "TARGET" then
            channel, who = "WHISPER", UnitIsPlayer("target") and UnitName("target")
            if not who then G.Print("візьми гравця в ціль.") return end
        elseif to == "WHISPER" or to == "CHANNEL" then
            who = strtrim(field:GetText())
            if who == "" then G.Print("впиши, кому надіслати.") return end
        end
        G.Report(view, channel, who, top)
        r:Hide()
    end):Kind("gold")
    send:SetPoint("BOTTOMLEFT", 14, 14)
    Button(r, 148, 28, "Скасувати", function() r:Hide() end):SetPoint("BOTTOMRIGHT", -14, 14)
    r:SetScript("OnShow", function() if GetNumRaidMembers() > 0 and to == "PARTY" then to = "RAID" end; pick:Draw(); count:Draw() end)
    p:HookScript("OnHide", function() r:Hide() end)
    return r
end

local function BuildBase()
    local p = Page("base")
    p.groups = K.Choice(p, 380, 26, 4, { { "Party", "Група" }, { "Guild", "Гільдія" }, { "Friends", "Друзі" }, { "All", "Усі" } }, function() return group end, function(v) G.ShowBase(v) end)
    p.groups:SetPoint("TOPLEFT")
    p.filter = K.Edit(p, 262, 26, "Пошук: ім'я, клас, раса, гільдія", function(text) if view[1] then G.OpenProfile(view[1].name) elseif G.CleanName(text) then G.OpenProfile(G.CleanName(text)) end end, function(text) filter = text; offset = 0; G.Draw() end)
    p.filter:SetPoint("TOPLEFT", 390, 0)
    p.report = Button(p, 92, 26, "У чат", function() if p.send:IsShown() then p.send:Hide() else p.send:Show() end end, "У чат", "Надіслати цей список у чат")
    p.report:SetPoint("TOPRIGHT")
    p.send = BuildReport(p)

    local box = Panel(p, W - PAD * 2, 24 + LINES * ROW + 4)
    box:SetPoint("TOPLEFT", 0, -34)
    p.heads = {}
    local x = 0
    for i, c in ipairs(COLS) do
        local b = CreateFrame("Button", nil, box)
        Size(b, c[2], 24)
        b:SetPoint("TOPLEFT", x, 0)
        b.label = Text(b, 11, C.mute, c[3])
        b.label:SetPoint("LEFT", 4, 0); b.label:SetPoint("RIGHT", -4, 0)
        b.label:SetText(c[1])
        if c[4] then
            b:SetScript("OnClick", function()
                PlaySound("igMainMenuOptionCheckBoxOn")
                if order == c[4] then dir[order] = -(dir[order] or c[6]) else order = c[4] end
                offset = 0
                G.Draw()
            end)
            b:SetScript("OnEnter", function(self) self.label:SetTextColor(unpack(C.text)) end)
            b:SetScript("OnLeave", function(self) self.label:SetTextColor(unpack(order == c[4] and C.brass or C.mute)) end)
        end
        c.x = x
        x = x + c[2]
        p.heads[i] = b
    end
    local line = Fill(box, "BORDER", C.line); line:SetHeight(1); line:SetPoint("TOPLEFT", 1, -24); line:SetPoint("TOPRIGHT", -1, -24)
    p.lines = {}
    for n = 1, LINES do
        local b = CreateFrame("Button", nil, box)
        Size(b, x, ROW)
        b:SetPoint("TOPLEFT", 1, -26 - (n - 1) * ROW)
        if n % 2 == 0 then Fill(b, "BACKGROUND", C.raised, 0.35):SetAllPoints() end
        b.over = Fill(b, "BORDER", C.brass, 0.16); b.over:SetAllPoints(); b.over:Hide()
        b.cells = {}
        for i, c in ipairs(COLS) do
            local t = Text(b, 12, C.text, c[3])
            t:SetPoint("LEFT", c.x + 4, 0); t:SetWidth(c[2] - 8); t:SetHeight(14)
            b.cells[i] = t
        end
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", function(self) self.over:Show() end)
        b:SetScript("OnLeave", function(self) self.over:Hide() end)
        b:SetScript("OnClick", function(self, button) if button == "RightButton" then ChatFrame_SendTell(self.name) else G.OpenProfile(self.name) end end)
        p.lines[n] = b
    end
    p.empty = Text(box, 13, C.mute, "CENTER")
    p.empty:SetPoint("CENTER")

    local bar = CreateFrame("Slider", nil, box)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPRIGHT", -3, -28); bar:SetPoint("BOTTOMRIGHT", -3, 4); bar:SetWidth(8)
    Fill(bar, "BACKGROUND", C.raised, 0.8):SetAllPoints()
    local thumb = Fill(bar, "ARTWORK", C.brass, 0.8)
    Size(thumb, 8, 46)
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(0, 0); bar:SetValueStep(1); bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, v) v = math.floor(v + 0.5); if v ~= offset then offset = v; G.DrawLines() end end)
    p.bar = bar
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, d) bar:SetValue(offset - d * 3) end)
    p.count = Text(p, 12, C.mute); p.count:SetPoint("BOTTOMLEFT", 2, 3)
    p.hint = Text(p, 12, C.mute, "RIGHT"); p.hint:SetPoint("BOTTOMRIGHT", -2, 3)
    p.hint:SetText("Клік - профіль, правий клік - шепнути")
end

function G.DrawLines()
    local p = pages.base
    for n, b in ipairs(p.lines) do
        local v = view[n + offset]
        if not v then b:Hide() else
            b.name = v.name
            local rec, cell = v.rec, b.cells
            local r, g, bl = G.ClassColor(v.class)
            if v.online == false then r, g, bl = r * 0.6, g * 0.6, bl * 0.6 end
            cell[1]:SetText(n + offset); cell[1]:SetTextColor(unpack(C.mute))
            if rec then cell[2]:SetText(rec.GearScore); cell[2]:SetTextColor(G.Tone(rec.GearScore))
            else cell[2]:SetText(G.Pending(v.name) and "..." or "-"); cell[2]:SetTextColor(unpack(C.mute)) end
            cell[3]:SetText(v.name); cell[3]:SetTextColor(r, g, bl)
            cell[4]:SetText(rec and rec.Average or "")
            cell[5]:SetText(v.level or "")
            cell[6]:SetText(v.className); cell[6]:SetTextColor(r, g, bl)
            cell[7]:SetText(v.race)
            cell[8]:SetText(v.guild); cell[8]:SetTextColor(unpack(C.mute))
            local _, text, ar, ag, ab = G.Age(rec)
            cell[9]:SetText(text); cell[9]:SetTextColor(ar, ag, ab)
            b:Show()
        end
    end
end
local function DrawBase(p)
    local ask
    view, ask = Collect(group)
    G.AskList(ask)
    local want = Lower(strtrim(filter))
    local total = #view
    if want ~= "" then
        local keep = {}
        for _, v in ipairs(view) do if Lower(v.name .. " " .. v.className .. " " .. v.race .. " " .. v.guild):find(want, 1, true) then keep[#keep + 1] = v end end
        view = keep
    end
    Sort(view, order, dir[order])
    for i, c in ipairs(COLS) do
        local way = dir[order] or c[6]
        p.heads[i].label:SetText(c[1] .. (c[4] == order and (way == 1 and " +" or " -") or ""))
        p.heads[i].label:SetTextColor(unpack(c[4] == order and C.brass or C.mute))
    end
    p.groups:Draw()
    local most = math.max(0, #view - LINES)
    offset = math.min(offset, most)
    p.bar:SetMinMaxValues(0, most); p.bar:SetValue(offset)
    if most > 0 then p.bar:Show() else p.bar:Hide() end
    p.report:Use(view[1] ~= nil)
    p.count:SetText(#view == total and "Записів: " .. total or ("Знайдено: %d з %d"):format(#view, total))
    p.empty:SetText(view[1] and "" or want ~= "" and "Нічого не знайдено. Enter - запитати гравця в сервера." or group == "Guild" and "Ти не в гільдії" or group == "Friends" and "Список друзів порожній" or "Порожньо")
    G.DrawLines()
end

---------------------------------------------------------------------------------------------------
-- Список у чат. Сервер карає мовчанкою за 10 повідомлень на секунду, тож надсилаємо поволі.

local queue, mail = {}, CreateFrame("Frame")
mail:Hide()
mail:SetScript("OnUpdate", function(self, e)
    self.wait = (self.wait or 0) - e
    if self.wait > 0 then return end
    self.wait = 0.35
    local m = tremove(queue, 1)
    if m then SendChatMessage(m[1], m[2], nil, m[3]) else self:Hide() end
end)
local ORDER_NAME = { GearScore = "GearScore", Name = "іменем", iLevel = "рівнем речей", Level = "рівнем", Race = "расою", Class = "класом", Guild = "гільдією", Date = "давністю даних" }
function G.Report(rows, channel, who, top)
    if queue[1] then G.Print("попередній список ще надсилається.") return end
    if channel == "CHANNEL" then who = GetChannelName(who); if not who or who == 0 then G.Print("такого каналу немає.") return end end
    local sent = 0
    queue[1] = { "GearScore, список за " .. (rows == view and ORDER_NAME[order] or "GearScore") .. ":", channel, who }
    for _, v in ipairs(rows) do
        if v.rec and sent < top then
            sent = sent + 1
            queue[#queue + 1] = { ("%d. %s - %d (рівень речей %d)"):format(sent, v.name, v.rec.GearScore, v.rec.Average or 0), channel, who }
        end
    end
    if sent == 0 then queue = {}; G.Print("оцінок ще немає, спробуй за кілька секунд.") return end
    mail:Show()
end

---------------------------------------------------------------------------------------------------
-- Налаштування

StaticPopupDialogs["GEARSCORE_PURGE"] = {
    text = "Видалити всі записи з бази GearScore?", button1 = YES, button2 = NO, timeout = 0, whileDead = 1, hideOnEscape = 1,
    OnAccept = function() G.Print("видалено записів: " .. G.Prune(true)); G.ScanSelf(); G.Draw() end,
}

local function BuildOptions()
    local p = Page("options")
    p.items = {}
    local cw = (W - PAD * 2 - 12) / 2
    local col = { CreateFrame("Frame", nil, p), CreateFrame("Frame", nil, p) }
    local y = { 0, 0 }
    local box
    local function Section(c, title, rows)
        box = Panel(col[c], cw, 34 + rows)
        box:SetPoint("TOPLEFT", 0, -y[c])
        y[c] = y[c] + 34 + rows + 12
        Head(box, title, 14, -12)
        box.y = 30
    end
    local function Put(f, h) f:SetPoint("TOPLEFT", box, 14, -box.y); box.y = box.y + h; p.items[#p.items + 1] = f; return f end
    local function Switch(key, text, hint) Put(K.Switch(box, cw - 28, text, function() return G.On(key) end, function(on) G.Set(key, on); G.DrawOwn() end, hint), 26) end
    for i = 1, 2 do Size(col[i], cw, 10); col[i]:SetPoint("TOPLEFT", (i - 1) * (cw + 12), 0) end

    Section(1, "ПІДКАЗКА ГРАВЦЯ", 26 * 4 + 4)
    Switch("Player", "GearScore гравця")
    Switch("Compare", "Порівняння з моїм")
    Switch("Date2", "Давність даних", "Коли запис зроблено, якщо сервер ще не дав свіжого")
    Switch("Detail", "Перелік речей з оцінками")
    Section(1, "ПІДКАЗКА РЕЧІ", 26 + 4)
    Switch("Item", "GearScore речі")
    Section(1, "ВСЮДИ", 26 * 3 + 4)
    Switch("Level", "Рівень речей поруч з оцінкою")
    Switch("Panel", "Мій GearScore у вікні персонажа")
    Switch("CHAT", "GearScore перед повідомленнями в чаті", "Для тих, чий запис уже є в базі. Клік по числу відкриває профіль.")

    local _, class = UnitClass("player")
    local specs = GS_Specs[class] or {}
    Section(2, "КОРИСНІСТЬ РЕЧІ ДЛЯ СПЕКУ", 26 * #specs + 4)
    for _, spec in ipairs(specs) do
        Put(K.Switch(box, cw - 28, GS_SpecDisplayNames[spec[1]], function() return GS_Settings.ShowSpecScores[spec[1]] == 1 end, function(on) GS_Settings.ShowSpecScores[spec[1]] = on and 1 or 0 end,
            "Рядок у підказці речі: яка частина її оцінки припадає на потрібні спеку характеристики"), 26)
    end
    Section(2, "РОЗПОДІЛ ЗДОБИЧІ", 26 + 34)
    Switch("ML", "Кому в групі річ корисніша", "У підказці речі: на скільки зросте GearScore кожного, хто може її вдягнути")
    Put(K.Choice(box, cw - 28, 24, 3, { { 3, "Своя броня", "Лише основна броня класу" }, { 2, "І легша", "Паладинам, шаманам і друїдам - також легша броня, мисливцям - шкіра" }, { 1, "Уся", "Усе, що клас може вдягнути" } },
        function() return GS_Settings.Restrict end, function(v) GS_Settings.Restrict = v end), 28)
    Section(2, "БАЗА", 26 + 34 + 34)
    Switch("AutoPrune", "Прибирати записи, старші за (днів):")
    Put(K.Choice(box, cw - 28, 24, 4, { { 7, "7" }, { 14, "14" }, { 30, "30" }, { 90, "90" } }, function() return GS_Settings.DatabaseAgeSlider end, function(v) GS_Settings.DatabaseAgeSlider = v end), 32)
    local purge = Button(box, 150, 24, "Очистити базу", function() StaticPopup_Show("GEARSCORE_PURGE") end):Kind("red")
    purge:SetPoint("TOPLEFT", 14, -box.y)
    local reset = Button(box, 150, 24, "Типові налаштування", function() G.ResetSettings(); G.DrawOwn(); G.Draw() end)
    reset:SetPoint("TOPRIGHT", -14, -box.y)
    p.note = Text(p, 12, C.mute)
    p.note:SetPoint("BOTTOMLEFT", 2, 3)
    p.note:SetText("/gs - профіль цілі, /gs Ім'я - профіль гравця, /gspam - оцінки групи в чат")
end

---------------------------------------------------------------------------------------------------
-- Вікно

local BUILD = { profile = BuildProfile, base = BuildBase, options = BuildOptions }
local function Build()
    win = CreateFrame("Frame", "GearScoreFrame", UIParent)
    win:Hide()
    Size(win, W, H)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    local at = GS_Settings.Point
    if type(at) == "table" then win:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else win:SetPoint("CENTER") end
    Fill(win, "BACKGROUND", C.ink, 0.97):SetAllPoints()
    Edge(win)
    tinsert(UISpecialFrames, "GearScoreFrame")

    local head = CreateFrame("Frame", nil, win)
    head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(44)
    Fill(head, "BORDER", C.panel):SetAllPoints()
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() win:StartMoving() end)
    head:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        local a, _, b, x, y = win:GetPoint()
        GS_Settings.Point = { a, b, x, y }
    end)
    local stripe = Fill(head, "ARTWORK", C.brass); stripe:SetHeight(1); stripe:SetPoint("BOTTOMLEFT"); stripe:SetPoint("BOTTOMRIGHT")
    local title = Text(head, 18, C.brass); title:SetPoint("LEFT", 14, 0); title:SetText("GearScore")
    for i, t in ipairs({ { "profile", "Профіль" }, { "base", "База" }, { "options", "Налаштування" } }) do
        local b = Button(head, 126, 26, t[2], function() G.ShowTab(t[1]) end)
        b:SetPoint("LEFT", 170 + (i - 1) * 132, 0)
        tabs[t[1]] = b
    end
    Button(head, 26, 26, "x", function() win:Hide() end):SetPoint("RIGHT", -9, 0)
    win:SetScript("OnShow", function() PlaySound("igCharacterInfoOpen") end)
    win:SetScript("OnHide", function() PlaySound("igCharacterInfoClose") end)
end

function G.Draw(retry)
    if not win or not win:IsShown() then return end
    if tab == "profile" then DrawProfile(pages.profile, retry == true)
    elseif tab == "base" then DrawBase(pages.base)
    else for _, item in ipairs(pages.options.items) do item:Draw() end end
end
function G.ShowTab(name)
    if not GS_Settings then return end
    if not win then Build() end
    if not pages[name] then BUILD[name]() end
    tab = name
    for key, b in pairs(tabs) do b:On(key == name) end
    for key, p in pairs(pages) do if key == name then p:Show() else p:Hide() end end
    if name == "profile" then
        shown = shown or UnitName("player")
        G.Ask(shown, "show")
    elseif name == "base" and group == "Guild" and IsInGuild() then GuildRoster()
    elseif name == "base" and group == "Friends" then ShowFriends() end
    win:Show()
    G.Draw()
end
function G.OpenProfile(name)
    name = G.CleanName(name) or UnitName("player")
    shown = select(2, G.Find(name)) or name
    kind = nil
    if pages.profile then pages.profile.name:ClearFocus() end
    G.ShowTab("profile")
end
function G.ShowBase(what)
    if what and what ~= group then group, offset = what, 0 end
    G.ShowTab("base")
end
function G.Toggle(name)
    if win and win:IsShown() and tab == name then win:Hide()
    elseif name == "profile" then G.OpenProfile(UnitIsPlayer("target") and UnitName("target") or UnitName("player"))
    else G.ShowTab(name) end
end

-- Перемальовуємо не частіше, ніж раз на пів секунди: гільдія й відповіді сервера сиплють подіями.
local later = CreateFrame("Frame")
later:Hide()
later:SetScript("OnUpdate", function(self, e)
    self.wait = self.wait - e
    if self.wait <= 0 then self:Hide(); G.Draw() end
end)
local function Later() if win and win:IsShown() and not later:IsShown() then later.wait = 0.5; later:Show() end end
G.Listen(function(what, name)
    if not win or not win:IsShown() then return end
    if tab == "profile" then
        if name and shown and Lower(name) == Lower(shown) then
            if what == "record" then shown = name end
            G.Draw()
        end
    elseif tab == "base" then Later() end
end)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "PARTY_MEMBERS_CHANGED", "RAID_ROSTER_UPDATE" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" then
        if not UnitIsPlayer("target") then return end
        if not InCombatLockdown() then G.Ask(UnitName("target"), "hover") end
        -- відкритий профіль іде за ціллю
        if win and win:IsShown() and tab == "profile" and not pages.profile.name.focus then G.OpenProfile(UnitName("target")) end
    elseif tab == "base" and (event ~= "GUILD_ROSTER_UPDATE" or group == "Guild") then Later() end
end)

---------------------------------------------------------------------------------------------------
-- Команди

SlashCmdList["GEARSCORE"] = function(text)
    text = strtrim(text or "")
    if text ~= "" then G.OpenProfile(text) else G.OpenProfile(UnitIsPlayer("target") and UnitName("target") or UnitName("player")) end
end
SLASH_GEARSCORE1, SLASH_GEARSCORE2, SLASH_GEARSCORE3 = "/gs", "/gscan", "/gsearch"

local OPTION = {
    show = { "Player", "GearScore гравців" }, player = { "Player", "GearScore гравців" }, item = { "Item", "GearScore речей" }, level = { "Level", "рівні речей" },
    compare = { "Compare", "порівняння з моїм" }, date = { "Date2", "давність даних" }, time = { "Date2", "давність даних" }, chat = { "CHAT", "GearScore у чаті" },
    ml = { "ML", "порівняння для групи" }, detail = { "Detail", "перелік речей" }, details = { "Detail", "перелік речей" },
}
SlashCmdList["GEARSCORESET"] = function(text)
    text = strlower(strtrim(text or ""))
    local o = OPTION[text]
    if o then G.Set(o[1], not G.On(o[1])); G.Print(o[2] .. ": " .. (G.On(o[1]) and "увімкнено" or "вимкнено")); G.Draw()
    elseif text == "reset" then G.ResetSettings(); G.Print("налаштування типові"); G.Draw()
    elseif text == "purge" then StaticPopup_Show("GEARSCORE_PURGE")
    else G.ShowTab("options") end
end
SLASH_GEARSCORESET1, SLASH_GEARSCORESET2 = "/gset", "/gearscore"

-- /gspam [party|raid|guild|officer|say|whisper Ім'я|channel N]. Старе "/gspam party guild" теж працює: група в чат гільдії.
SlashCmdList["GEARSCORESPAM"] = function(text)
    local words = {}
    for w in (text or ""):gmatch("%S+") do words[#words + 1] = w end
    local KNOWN = { PARTY = 1, RAID = 1, GUILD = 1, OFFICER = 1, SAY = 1, WHISPER = 2, CHANNEL = 2 }
    local first, second = strupper(words[1] or ""), strupper(words[2] or "")
    if (first == "PARTY" or first == "RAID" or first == "GROUP") and KNOWN[second] then tremove(words, 1); first = second end
    if first == "" or first == "GROUP" then first = GetNumRaidMembers() > 0 and "RAID" or "PARTY" end
    if not KNOWN[first] or KNOWN[first] == 2 and not words[2] then G.Print("/gspam party, raid, guild, officer, say, whisper Ім'я або channel номер") return end
    local rows, ask = Collect("Party")
    G.AskList(ask)
    G.Report(Sort(rows, "GearScore"), first, KNOWN[first] == 2 and words[2] or nil, 40)
end
SLASH_GEARSCORESPAM1 = "/gspam"

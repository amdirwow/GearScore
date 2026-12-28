-- GearScore: режими Recount - шкода, зцілення й ефективність відносно GearScore.
if not Recount or not Recount.AddModeTooltip then return end
local _, G = ...
local function Score(name) local rec = name and G.Players()[name]; return rec and tonumber(rec.GearScore) or 0 end
local function Fight(data) return data.Fights and data.Fights[Recount.db.profile.CurDataSet] or {} end
local function Mode(value, word)
    return function(_, data)
        if not data then return 0, 0 end
        local score, v = Score(data.unit), value(data)
        if score <= 0 then return 0 end
        return math.floor(v / score), ("%d %s / %d GS"):format(v, word, score)
    end
end
local function Damage(data) return (Recount:MergedPetDamageDPS(data, Recount.db.profile.CurDataSet)) or 0 end
local function DPS(data) return select(2, Recount:MergedPetDamageDPS(data, Recount.db.profile.CurDataSet)) or 0 end
local function Tip(_, name, data)
    GameTooltip:ClearLines()
    GameTooltip:AddLine(name)
    local score = Score(data and data.unit)
    if score <= 0 then GameTooltip:AddLine("GearScore невідомий") return end
    GameTooltip:AddLine("GearScore: " .. score, G.Tone(score))
end
local modes = {
    { "Шкода / GearScore", Mode(Damage, "шкоди") },
    { "Зцілення / GearScore", Mode(function(data) return Fight(data).Healing or 0 end, "зцілення") },
    { "Шкода за секунду / GearScore, %", function(_, data)
        local score = data and Score(data.unit) or 0
        if score <= 0 then return 0 end
        local dps = DPS(data)
        return math.floor(dps * 100 / score), ("%d DPS / %d GS"):format(dps, score)
    end },
}
for _, m in ipairs(modes) do Recount:AddModeTooltip(m[1], m[2], Tip, "GearScore", "GearScore", "GearScore", "GearScore") end

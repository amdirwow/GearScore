-- GearScore: кнопка для панелей LibDataBroker (Titan, BTCollector, Amdir Interface).
local _, G = ...
local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
if not LDB then return end
local data = LDB:NewDataObject("GearScore", {
    type = "data source", icon = "Interface\\Icons\\INV_Chest_Plate12", text = "GearScore", label = "GearScore",
    OnClick = function(_, button) G.Toggle(button == "RightButton" and "options" or IsShiftKeyDown() and "base" or "profile") end,
    OnTooltipShow = function(tip)
        tip:AddLine("GearScore", 0.84, 0.63, 0.24)
        tip:AddLine("Клік - профіль, Shift+клік - база, правий клік - налаштування", 0.75, 0.78, 0.84, true)
    end,
})
G.Listen(function(_, name)
    local me = UnitName("player")
    local rec = name == me and G.Players()[me]
    if data and rec then data.text = tostring(rec.GearScore) end
end)

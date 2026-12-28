-- GearScore: цеглинки вікна, спільний вигляд аддонів Amdir.
local _, G = ...
local C = {
    ink = { 0.030, 0.036, 0.052 }, panel = { 0.055, 0.066, 0.094 }, raised = { 0.095, 0.113, 0.158 }, line = { 0.20, 0.23, 0.30 },
    brass = { 0.84, 0.63, 0.24 }, text = { 0.93, 0.91, 0.85 }, mute = { 0.56, 0.60, 0.68 }, green = { 0.49, 0.86, 0.42 }, red = { 0.95, 0.40, 0.34 },
}
local FONT = GameFontNormal:GetFont()
local K = { C = C }
G.Kit = K

function K.Size(f, w, h) f:SetWidth(w); f:SetHeight(h) end
function K.Fill(parent, layer, color, alpha)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    color = color or C.raised
    t:SetTexture(color[1], color[2], color[3], alpha or 1)
    return t
end
function K.Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size)
    fs:SetTextColor(unpack(color or C.text))
    fs:SetJustifyH(justify or "LEFT")
    fs:SetShadowColor(0, 0, 0, 0.8)
    fs:SetShadowOffset(1, -1)
    return fs
end
-- Лінія, тонша за піксель екрана, на частині сторін зникає
local function Pixel()
    if AmdirInterface and AmdirInterface.Px then return AmdirInterface.Px() end
    return 768 / (tonumber((GetCVar("gxResolution") or ""):match("x(%d+)")) or 768) / UIParent:GetEffectiveScale() * 1.01
end
function K.Edge(f, color, alpha, thick)
    local e = {}
    thick = math.max(thick or 1, Pixel())
    for i = 1, 4 do e[i] = K.Fill(f, "BORDER", color or C.line, alpha) end
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(thick)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(thick)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(thick)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(thick)
    f.SetEdge = function(_, c, a) for i = 1, 4 do e[i]:SetTexture(c[1], c[2], c[3], a or 1) end end
end
function K.Panel(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    K.Size(f, w, h)
    K.Fill(f, "BACKGROUND", C.panel):SetAllPoints()
    K.Edge(f)
    return f
end
function K.Tip(f, title, text)
    if not title then return end
    GameTooltip:SetOwner(f, "ANCHOR_TOP")
    GameTooltip:SetText(title, 1, 1, 1, 1, true)
    if text then GameTooltip:AddLine(text, 0.75, 0.78, 0.84, true) end
    GameTooltip:Show()
end

-- kind: gold - головна дія, plain - решта, red - небезпечна; on - обрано
function K.Button(parent, w, h, text, click, tip, tip2)
    local b = CreateFrame("Button", nil, parent)
    K.Size(b, w, h)
    b.bg = K.Fill(b)
    b.bg:SetAllPoints()
    K.Edge(b)
    b.label = K.Text(b, 12, C.text, "CENTER")
    b.label:SetPoint("LEFT", 4, 0); b.label:SetPoint("RIGHT", -4, 0); b.label:SetHeight(14)
    b.label:SetText(text or "")
    b.kind = "plain"
    function b:Paint()
        local dead = self:IsEnabled() ~= 1
        local hot = self.over and not dead
        local m = hot and 1.5 or 1
        if dead then
            self.bg:SetTexture(unpack(C.panel)); self:SetEdge(C.line, 0.6); self.label:SetTextColor(unpack(C.mute))
        elseif self.kind == "gold" then
            m = hot and 1.12 or 1
            self.bg:SetTexture(C.brass[1] * m, C.brass[2] * m, C.brass[3] * m); self:SetEdge(C.brass); self.label:SetTextColor(0.08, 0.06, 0.02)
        elseif self.on then
            self.bg:SetTexture(0.26, 0.21, 0.11); self:SetEdge(C.brass); self.label:SetTextColor(1, 0.86, 0.52)
        else
            self.bg:SetTexture(C.raised[1] * m, C.raised[2] * m, C.raised[3] * m)
            self:SetEdge(self.kind == "red" and C.red or hot and C.brass or C.line, self.kind == "red" and 0.5 or 1)
            self.label:SetTextColor(unpack(self.kind == "red" and C.red or C.text))
        end
        self.label:SetShadowColor(0, 0, 0, self.kind == "gold" and not dead and 0 or 0.8)
    end
    function b:On(on) self.on = on and true or nil; self:Paint() end
    function b:Use(ok) if ok then self:Enable() else self:Disable() end; self:Paint() end
    function b:Kind(k) self.kind = k; self:Paint(); return self end
    b:SetScript("OnEnter", function(self) self.over = true; self:Paint(); K.Tip(self, tip, tip2) end)
    b:SetScript("OnLeave", function(self) self.over = nil; self:Paint(); GameTooltip:Hide() end)
    b:SetScript("OnHide", function(self) self.over = nil; self:Paint() end)
    b:SetScript("OnClick", function(self, button) PlaySound("igMainMenuOptionCheckBoxOn"); if click then click(self, button) end end)
    b:Paint()
    return b
end

-- Ряд кнопок, з яких обрано одну: items = { { значення, напис, підказка }, ... }
function K.Choice(parent, w, h, cols, items, get, set)
    local f = CreateFrame("Frame", nil, parent)
    local rows = math.ceil(#items / cols)
    K.Size(f, w, rows * (h + 4) - 4)
    local bw = (w - (cols - 1) * 4) / cols
    f.buttons = {}
    for i, item in ipairs(items) do
        local b = K.Button(f, bw, h, item[2], function() set(item[1]); f:Draw() end, item[3] and item[2], item[3])
        b:SetPoint("TOPLEFT", ((i - 1) % cols) * (bw + 4), -math.floor((i - 1) / cols) * (h + 4))
        f.buttons[i] = b
    end
    function f:Draw() local now = get(); for i, item in ipairs(items) do self.buttons[i]:On(item[1] == now) end end
    return f
end

function K.Switch(parent, w, text, get, set, hint)
    local b = CreateFrame("Button", nil, parent)
    K.Size(b, w, 24)
    b.label = K.Text(b, 12)
    b.label:SetPoint("LEFT")
    b.label:SetText(text)
    b.box = CreateFrame("Frame", nil, b)
    K.Size(b.box, 34, 18)
    b.box:SetPoint("RIGHT")
    b.bg = K.Fill(b.box)
    b.bg:SetAllPoints()
    K.Edge(b.box)
    b.knob = K.Fill(b.box, "ARTWORK", C.text)
    K.Size(b.knob, 12, 12)
    function b:Draw()
        local on = get()
        self.knob:ClearAllPoints()
        self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
        if on then self.bg:SetTexture(0.20, 0.42, 0.20); self.knob:SetTexture(unpack(C.green)) else self.bg:SetTexture(unpack(C.ink)); self.knob:SetTexture(unpack(C.mute)) end
    end
    b:SetScript("OnClick", function(self) PlaySound("igMainMenuOptionCheckBoxOn"); set(not get()); self:Draw() end)
    b:SetScript("OnEnter", function(self) self.box:SetEdge(C.brass); if hint then K.Tip(self, text, hint) end end)
    b:SetScript("OnLeave", function(self) self.box:SetEdge(C.line); GameTooltip:Hide() end)
    return b
end

-- Клієнт 3.3.5 губить текст поля без власного імені та відступів.
local fields = 0
function K.Edit(parent, w, h, hint, enter, typed)
    fields = fields + 1
    local e = CreateFrame("EditBox", "GearScoreField" .. fields, parent)
    K.Size(e, w, h)
    K.Fill(e, "BACKGROUND", C.ink):SetAllPoints()
    K.Edge(e)
    e:SetFont(FONT, 12)
    e:SetTextColor(unpack(C.text))
    e:SetAutoFocus(false)
    e:SetTextInsets(8, 8, 0, 0)
    e:SetMaxLetters(40)
    e.hint = K.Text(e, 12, C.mute)
    e.hint:SetPoint("LEFT", 8, 0)
    e.hint:SetText(hint or "")
    local function Hint(self) if self:GetText() == "" and not self.focus then self.hint:Show() else self.hint:Hide() end end
    e:SetScript("OnTextChanged", function(self) Hint(self); if self.focus and typed then typed(self:GetText()) end end)
    e:SetScript("OnEditFocusGained", function(self) self.focus = true; self:SetEdge(C.brass); self:HighlightText(); Hint(self) end)
    e:SetScript("OnEditFocusLost", function(self) self.focus = nil; self:SetEdge(C.line); self:HighlightText(0, 0); Hint(self) end)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if enter then enter(self:GetText()) end end)
    return e
end
function K.Head(parent, text, x, y)
    local t = K.Text(parent, 11, C.mute)
    t:SetPoint("TOPLEFT", x, y)
    t:SetText(text)
    return t
end

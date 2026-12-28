-- GearScore: виправлення підказок речей. Підказка, зібрана з посилання, фарбує комплект за речами того, хто дивиться,
-- і губить тимчасові зачарування та гніздо пряжки; за трансмогу ще й показує чужий комплект. Справжні дані дає сервер.
local _, G = ...

function GearScore_TransmogSetDebug(Message)
	if GS_TransmogSetDebug then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100GSTSet:|r "..tostring(Message)); end
end

function GearScore_ItemCodeEntry(ItemCode)
	if not ItemCode then return "0"; end
	return string.match(tostring(ItemCode), "^([^:]+)") or tostring(ItemCode)
end

function GearScore_GetTooltipFrame(Name)
	if not Name then return nil; end
	local Frame = _G[Name]
	return Frame
end

function GearScore_GetHiddenSetTooltip()
	if not GS_TransmogSetTooltip then
		GS_TransmogSetTooltip = CreateFrame("GameTooltip", "GS_TransmogSetTooltip", UIParent, "GameTooltipTemplate")
		GS_TransmogSetTooltip:SetOwner(UIParent, "ANCHOR_NONE")
	end
	return GS_TransmogSetTooltip
end

function GearScore_CleanTooltipText(Text)
	if not Text then return nil; end
	Text = string.gsub(Text, "|c%x%x%x%x%x%x%x%x", "")
	Text = string.gsub(Text, "|r", "")
	Text = string.gsub(Text, "|T.-|t", "")
	Text = string.gsub(Text, "^%s+", "")
	Text = string.gsub(Text, "%s+$", "")
	if Text == "" then return nil; end
	return Text
end

function GearScore_ParseItemSetFromTooltip(Tooltip)
	if not Tooltip then return nil; end
	local SetData = nil
	local ReadingItems = nil

	for i = 1, Tooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if Text then
			local SetName, Count, Total = string.match(Text, "^(.-)%s*%((%d+)/(%d+)%)$")
			if SetName and Count and Total then
				SetData = { Name = SetName, Count = tonumber(Count), Total = tonumber(Total), Items = {}, ItemMap = {} }
				ReadingItems = 1
			elseif SetData and ReadingItems then
				if string.find(Text, "^%(") or string.find(Text, ":") or string.find(Text, "^%d") then
					ReadingItems = nil
				else
					tinsert(SetData.Items, Text)
					SetData.ItemMap[Text] = 1
				end
			end
		elseif SetData and ReadingItems then
			ReadingItems = nil
		end
	end

	if SetData and table.getn(SetData.Items) > 0 then return SetData; end
	return nil
end

function GearScore_GetItemSetDataFromCode(ItemCode)
	if not ItemCode or ItemCode == "0:0" then return nil; end
	if not GS_TransmogSetCache then GS_TransmogSetCache = {}; end

	local CacheEntry = GS_TransmogSetCache[ItemCode]
	if CacheEntry and (GetTime() - CacheEntry.Time) < 300 then
		GearScore_TransmogSetDebug("set cache "..ItemCode.." -> "..(CacheEntry.Data and CacheEntry.Data.Name or "none"))
		return CacheEntry.Data
	end

	local Tooltip = GearScore_GetHiddenSetTooltip()
	Tooltip:ClearLines()
	Tooltip:SetHyperlink("item:"..ItemCode)
	local SetData = GearScore_ParseItemSetFromTooltip(Tooltip)
	GearScore_TransmogSetDebug("parse item "..ItemCode.." -> "..(SetData and (SetData.Name.." "..table.getn(SetData.Items).." items") or "no set"))
	-- A set header whose rows are still empty means the client is still asking
	-- the server for the member names: that is "not yet", not "no set". Caching
	-- it as no set hid the set from this item's tooltip for five minutes.
	local HasSetHeader = nil
	if not SetData then
		for i = 1, Tooltip:NumLines() do
			local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
			local Text = Left and GearScore_CleanTooltipText(Left:GetText())
			if Text and string.match(Text, "%(%d+/%d+%)$") then HasSetHeader = 1; break; end
		end
	end
	if SetData or (Tooltip:NumLines() > 0 and not HasSetHeader) then
		GS_TransmogSetCache[ItemCode] = { Time = GetTime(), Data = SetData or false }
	end
	return SetData
end

function GearScore_NormalizeSetItemName(Text)
	Text = GearScore_CleanTooltipText(Text)
	if not Text then return nil; end
	Text = G.Lower(Text)
	Text = string.gsub(Text, "%s+", "")
	Text = string.gsub(Text, "[%(%)]", "")
	Text = string.gsub(Text, "[%[%]]", "")
	Text = string.gsub(Text, "[%.,:;%-']", "")
	return Text
end

function GearScore_IsSocketBonusLine(Text)
	if not Text then return nil; end
	if string.find(Text, "соответствии цвета") then return 1; end
	if string.find(Text, "відповідності кольор") then return 1; end
	if string.find(Text, "Socket Bonus") then return 1; end
	return nil
end

function GearScore_IsGemEffectLine(Text)
	if not Text then return nil; end
	if GearScore_IsSocketBonusLine(Text) then return 1; end
	if string.find(Text, "^Комплект %(") then return nil; end
	if string.find(Text, "Socket") then return 1; end
	if string.find(Text, "Meta") then return 1; end
	if string.find(Text, "мета") then return 1; end
	if GearScore_IsMetaGemLine(Text) then return 1; end
	return nil
end

function GearScore_IsMetaGemLine(Text)
	if not Text then return nil; end
	if string.find(Text, "Требуется хотя бы") then return 1; end
	if string.find(Text, "Потріб") and string.find(Text, "кам") then return 1; end
	if string.find(Text, "Requires at least") then return 1; end
	return nil
end

function GearScore_IsMetaSocketBlockLine(Text)
	if not Text then return nil; end
	if GearScore_IsSocketBonusLine(Text) then return 1; end
	if GearScore_IsMetaGemLine(Text) then return 1; end
	return nil
end

function GearScore_GetTooltipLineColor(Tooltip, Line)
	local Left = Tooltip and GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..Line)
	if Left and Left.GetTextColor then
		local Red, Green, Blue = Left:GetTextColor()
		return Red, Green, Blue
	end
	return nil, nil, nil
end

function GearScore_TooltipHasCleanLine(Tooltip, CleanText)
	if not Tooltip or not CleanText then return nil; end
	for i = 1, Tooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if Text == CleanText then return 1; end
	end
	return nil
end

function GearScore_FindSocketInsertLine(Tooltip)
	if not Tooltip then return nil; end
	for i = 1, Tooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if GearScore_IsSocketBonusLine(Text) then return i; end
	end
	for i = 1, Tooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if Text and string.match(Text, "^(.-)%s*%(%d+/%d+%)$") then return i; end
	end
	return Tooltip:NumLines() + 1
end

function GearScore_InsertTooltipLeftLine(Tooltip, Line, Text, Red, Green, Blue)
	if not Tooltip or not Line or not Text then return; end

	local Lines = Tooltip:NumLines()
	local Existing = {}
	for i = Line, Lines do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		if Left then
			local R, G, B = GearScore_GetTooltipLineColor(Tooltip, i)
			Existing[i] = { Text = Left:GetText(), Red = R, Green = G, Blue = B }
		end
	end

	Tooltip:AddLine(" ")
	for i = Lines, Line, -1 do
		local Target = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..(i + 1))
		local Source = Existing[i]
		if Target and Source then
			Target:SetText(Source.Text or "")
			if Source.Red and Source.Green and Source.Blue then Target:SetTextColor(Source.Red, Source.Green, Source.Blue); end
		end
	end

	local Insert = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..Line)
	if Insert then
		Insert:SetText(Text)
		if Red and Green and Blue then Insert:SetTextColor(Red, Green, Blue); end
	end
end

function GearScore_PatchVisibleSocketBonus(Tooltip, RealItemCode, SocketInfo)
	if not Tooltip or not RealItemCode or RealItemCode == "0:0" then return; end

	local RealTooltip = GearScore_GetHiddenSetTooltip()
	RealTooltip:ClearLines()
	RealTooltip:SetHyperlink("item:"..RealItemCode)

	local MissingGemLines = {}
	local RealSocketLines = {}
	local RealText, RealRed, RealGreen, RealBlue = nil, nil, nil, nil
	for i = 1, RealTooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(RealTooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if GearScore_IsGemEffectLine(Text) then
			local Red, Green, Blue = GearScore_GetTooltipLineColor(RealTooltip, i)
			local GemLine = { Text = Text, Red = Red, Green = Green, Blue = Blue }
			RealSocketLines[Text] = GemLine
			local NormText = GearScore_NormalizeSetItemName(Text)
			if NormText then RealSocketLines[NormText] = GemLine; end
			if not GearScore_TooltipHasCleanLine(Tooltip, Text) then
				tinsert(MissingGemLines, GemLine)
			end
		end
		if GearScore_IsSocketBonusLine(Text) then
			RealText = Text
			if Left.GetTextColor then RealRed, RealGreen, RealBlue = Left:GetTextColor(); end
		end
	end

	local ColoredGemLines = 0
	for i = 1, Tooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		local NormText = GearScore_NormalizeSetItemName(Text)
		local RealLine = Text and (RealSocketLines[Text] or (NormText and RealSocketLines[NormText]))
		if Left and RealLine and GearScore_IsMetaSocketBlockLine(Text) then
			if GearScore_IsMetaSocketBlockLine(Text) then
				Left:SetText(Text)
				if SocketInfo and SocketInfo.MetaActive == 1 then
					Left:SetTextColor(1, 1, 1)
					GearScore_TransmogSetDebug("forced white active meta line "..tostring(i))
				elseif SocketInfo and SocketInfo.MetaActive == 0 then
					Left:SetTextColor(0.5, 0.5, 0.5)
					GearScore_TransmogSetDebug("forced gray inactive meta line "..tostring(i))
				end
			end
			ColoredGemLines = ColoredGemLines + 1
		end
	end
	if ColoredGemLines > 0 then GearScore_TransmogSetDebug("colored visible gem lines "..tostring(ColoredGemLines)); end

	if RealText then for i = 1, Tooltip:NumLines() do
		local Left = GearScore_GetTooltipFrame(Tooltip:GetName().."TextLeft"..i)
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if GearScore_IsSocketBonusLine(Text) then
			Left:SetText(RealText)
			if SocketInfo and SocketInfo.SocketBonusActive == 1 then
				Left:SetTextColor(1, 1, 1)
				GearScore_TransmogSetDebug("patched active visible socket bonus")
			elseif SocketInfo and SocketInfo.SocketBonusActive == 0 then
				Left:SetTextColor(0.5, 0.5, 0.5)
				GearScore_TransmogSetDebug("patched inactive visible socket bonus")
			else
				GearScore_TransmogSetDebug("patched visible socket bonus text")
			end
			break
		end
	end end

	if table.getn(MissingGemLines) > 0 then
		local InsertLine = GearScore_FindSocketInsertLine(Tooltip)
		for _, GemLine in ipairs(MissingGemLines) do
			GearScore_InsertTooltipLeftLine(Tooltip, InsertLine, GemLine.Text, GemLine.Red, GemLine.Green, GemLine.Blue)
			InsertLine = InsertLine + 1
		end
		GearScore_TransmogSetDebug("inserted missing gem lines "..tostring(table.getn(MissingGemLines)))
	end

	if RealText and table.getn(MissingGemLines) == 0 then return; end
	if RealText then return; end
	GearScore_TransmogSetDebug("real socket bonus exists but visible line is missing")
end

-- Set blocks of item tooltips. A tooltip built from an item link (another
-- player's item, the profile window) colours the set rows and bonuses by what
-- the viewer wears, and the transmog core can show the appearance item's set
-- on one's own items. The server tells which set each real item belongs to and
-- names every member row as the tooltip prints it (MEMB), so the block is
-- recoloured by name. The old guesses by name similarity and row order marked
-- a sanctified piece among plain ones as not part of the set.
GS_SetRowWornColor = { 1, 1, 0.6 }
GS_SetRowMissingColor = { 0.5, 0.5, 0.5 }
GS_SetRowCurrentColor = { 1, 0.45, 0 }

function GearScore_ParseSetHeader(Text)
	if not Text then return nil; end
	local SetName, Count, Total = string.match(Text, "^(.-)%s*%((%d+)/(%d+)%)$")
	if SetName and SetName ~= "" then return SetName, tonumber(Count), tonumber(Total); end
	return nil
end

-- Nil when the bridge sent no row names (a core older than bridge 6): the
-- tooltip is then left as the client drew it.
function GearScore_GetServerSetInfo(Record, Slot)
	local Sets = Record and Record.Sets
	local Current = Sets and Sets.BySlot and Sets.BySlot[Slot]
	if not Current or not Current.SetId then return nil; end
	local Members = Sets[Current.SetId] and Sets[Current.SetId].Members
	if not Members or not Members.Ordered or not Members.Ordered[1] or not Members.Ordered[1].RowName then return nil; end

	local Worn = {}
	local Count = 0
	for WornSlot, Row in pairs(Sets.BySlot) do
		if Row.SetId == Current.SetId and not Worn[WornSlot] then Worn[WornSlot] = 1; Count = Count + 1; end
	end
	return { SetId = Current.SetId, Slot = Slot, Members = Members, Worn = Worn, Count = Count, Bonuses = Sets.Bonuses and Sets.Bonuses[Current.SetId] }
end

function GearScore_FindSetMember(Members, Text)
	if not Members or not Text then return nil; end
	local Row = Members.Rows[Text]
	if not Row then
		local Norm = GearScore_NormalizeSetItemName(Text)
		Row = Norm and Members.NormRows[Norm]
	end
	return Row
end

function GearScore_SetMemberColor(Info, Row)
	if Row.Slot == Info.Slot then return GS_SetRowCurrentColor; end
	if Info.Worn[Row.Slot] then return GS_SetRowWornColor; end
	return GS_SetRowMissingColor
end

-- The client's own wording: ITEM_SET_BONUS for a bonus that is on,
-- ITEM_SET_BONUS_GRAY with the needed count for one that is off.
function GearScore_SetBonusText(Text, Required, Active)
	local Body = string.gsub(Text, "^%(%d+%)%s*", "")
	Body = string.match(Body, "^[^:%(]+%(%d[^%)]*%):%s*(.*)$") or string.match(Body, "^[^:%(]+:%s*(.*)$") or Body
	if Active then return string.format(ITEM_SET_BONUS, Body); end
	return string.format(ITEM_SET_BONUS_GRAY, Required, Body)
end

-- The set block of a tooltip: header line, member rows, bonus lines.
function GearScore_ReadSetBlock(Tooltip)
	local Prefix = Tooltip:GetName().."TextLeft"
	local Lines = Tooltip:NumLines()
	local Block = { Rows = {}, Bonuses = {} }
	for i = 1, Lines do
		local Left = _G[Prefix..i]
		local Text = Left and GearScore_CleanTooltipText(Left:GetText())
		if not Block.Header then
			local SetName, _, Total = GearScore_ParseSetHeader(Text)
			if SetName then Block.Header, Block.Name, Block.Total = Left, SetName, Total; end
		elseif Block.Closed then
			if Text and string.find(Text, ":") then tinsert(Block.Bonuses, { Left = Left, Text = Text }); elseif Block.Bonuses[1] then break; end
		elseif Text and not string.find(Text, ":") then
			tinsert(Block.Rows, { Left = Left, Text = Text })
			if table.getn(Block.Rows) == Block.Total then Block.Closed = 1; end
		else
			Block.Closed = 1
			if Text then tinsert(Block.Bonuses, { Left = Left, Text = Text }); end
		end
	end
	return Block.Header and Block
end

-- One entry per row of the set, in the order the client lists them.
function GearScore_SetRows(Info)
	local Seen, Rows = {}, {}
	for _, Row in ipairs(Info.Members.Ordered) do
		if not Seen[Row.RowName] then Seen[Row.RowName] = 1; tinsert(Rows, Row); end
	end
	return Rows
end

-- The client names the rows from its own item cache, which can hold names from
-- before a translation was corrected; matching by name alone took such a block
-- for another set and added the real one below it a second time. Rows are now
-- matched by name first, the rest by their place, and written anew. The block
-- of a transmog appearance's set is overwritten the same way.
function GearScore_PatchSetBlock(Tooltip, Info, RealItemCode)
	local Block = GearScore_ReadSetBlock(Tooltip)
	if not Block then return nil; end
	local Rows = GearScore_SetRows(Info)

	local Taken, Matched = {}, 0
	for _, Entry in ipairs(Block.Rows) do
		local Row = GearScore_FindSetMember(Info.Members, Entry.Text)
		if Row and not Taken[Row.RowName] then Entry.Row = Row; Taken[Row.RowName] = 1; Matched = Matched + 1; end
	end
	local Same = Matched > 0
	local Hidden = nil
	if not Same then
		local RealTooltip = GearScore_GetHiddenSetTooltip()
		RealTooltip:ClearLines()
		RealTooltip:SetHyperlink("item:"..RealItemCode)
		Hidden = GearScore_ReadSetBlock(RealTooltip)
		Same = Hidden and Hidden.Name == Block.Name
	end
	if Matched < table.getn(Block.Rows) then
		if table.getn(Block.Rows) == table.getn(Rows) then
			local Free = {}
			for _, Row in ipairs(Rows) do if not Taken[Row.RowName] then tinsert(Free, Row); end; end
			for i, Entry in ipairs(Block.Rows) do
				if Matched == 0 then Entry.Row = Rows[i]; elseif not Entry.Row then Entry.Row = tremove(Free, 1); end
			end
		elseif not Same then
			return nil
		end
	end

	-- Another set's block: its name and bonuses go as well.
	if not Same then
		if not Hidden or table.getn(Hidden.Bonuses) ~= table.getn(Block.Bonuses) then return nil; end
		Block.Name = Hidden.Name
		for i, Entry in ipairs(Block.Bonuses) do Entry.Text = Hidden.Bonuses[i].Text; end
	end

	Block.Header:SetText(Block.Name.." ("..Info.Count.."/"..(table.getn(Rows))..")")
	for _, Entry in ipairs(Block.Rows) do
		if Entry.Row then
			local Color = GearScore_SetMemberColor(Info, Entry.Row)
			Entry.Left:SetText("  "..Entry.Row.RowName)
			Entry.Left:SetTextColor(Color[1], Color[2], Color[3])
		end
	end
	-- The bonuses follow in ascending order of the pieces they need. Lines of
	-- other addons can come right after them.
	for i, Required in ipairs(Info.Bonuses or {}) do
		local Entry = Block.Bonuses[i]
		if not Entry then break; end
		local Active = Required <= Info.Count
		Entry.Left:SetText(GearScore_SetBonusText(Entry.Text, Required, Active))
		if Active then Entry.Left:SetTextColor(0, 1, 0); else Entry.Left:SetTextColor(0.5, 0.5, 0.5); end
	end
	return 1
end

-- No block to correct at all (the appearance has no set, or one of another
-- size): the real set goes below.
function GearScore_AddRealSetBlock(Tooltip, Info, RealItemCode)
	for i = 1, Tooltip:NumLines() do
		local Left = _G[Tooltip:GetName().."TextLeft"..i]
		local Text = Left and Left:GetText()
		if Text and string.find(Text, "^Справжній комплект") then return; end
	end

	local SetData = GearScore_GetItemSetDataFromCode(RealItemCode)
	local Rows = GearScore_SetRows(Info)
	Tooltip:AddLine(" ")
	Tooltip:AddLine("Справжній комплект: "..(SetData and SetData.Name or "").." ("..Info.Count.."/"..table.getn(Rows)..")", 1, 0.82, 0)
	for _, Row in ipairs(Rows) do
		local Color = GearScore_SetMemberColor(Info, Row)
		Tooltip:AddLine("  "..Row.RowName, Color[1], Color[2], Color[3])
	end
end

-- Temporary enchants (rogue poisons, oils, stones) of another player's weapons:
-- an item link has no field for them. The server sends the enchant id (TEMP);
-- the client names it itself, in its own language, when the id is put into the
-- link's enchant field.
function GearScore_GetTempEnchant(Record, Slot)
	local Temp = Record and Record.ServerOnline == 1 and Record.TempEnchants
	return Temp and Temp[Slot]
end

function GearScore_SetCodeEnchant(ItemCode, EnchantId)
	local Entry, Rest = string.match(ItemCode, "^(%d+):[^:]*(.*)$")
	if not Entry then return ItemCode; end
	return Entry..":"..EnchantId..Rest
end

function GearScore_HasPermanentEnchant(ItemCode)
	local Enchant = tonumber(string.match(ItemCode or "", "^%d+:(%d+)"))
	return Enchant and Enchant > 0
end

-- The link for a rebuilt tooltip: without a permanent enchant the temporary one
-- takes its field and lands where the client puts it.
function GearScore_GetRecordTooltipCode(Record, Slot)
	local ItemCode = Record and Record.Equip and Record.Equip[Slot]
	if not ItemCode then return nil; end
	local Temp = GearScore_GetTempEnchant(Record, Slot)
	if Temp and not GearScore_HasPermanentEnchant(ItemCode) then
		return GearScore_SetCodeEnchant(ItemCode, Temp)
	end
	return ItemCode
end

-- The green line an enchant adds to an item's tooltip.
function GearScore_GetEnchantLine(ItemCode, EnchantId)
	if not GS_EnchantLineCache then GS_EnchantLineCache = {}; end
	if GS_EnchantLineCache[EnchantId] then return GS_EnchantLineCache[EnchantId]; end
	local Entry = string.match(ItemCode, "^(%d+)")
	local Tooltip = GearScore_GetHiddenSetTooltip()
	local Plain = {}
	Tooltip:ClearLines()
	Tooltip:SetHyperlink("item:"..Entry)
	for i = 1, Tooltip:NumLines() do
		local Left = _G[Tooltip:GetName().."TextLeft"..i]
		local Text = Left and Left:GetText()
		if Text then Plain[Text] = 1; end
	end
	Tooltip:ClearLines()
	Tooltip:SetHyperlink("item:"..Entry..":"..EnchantId)
	for i = 1, Tooltip:NumLines() do
		local Left = _G[Tooltip:GetName().."TextLeft"..i]
		local Text = Left and Left:GetText()
		if Text and not Plain[Text] then
			GS_EnchantLineCache[EnchantId] = Text
			return Text
		end
	end
	return nil
end

-- With a permanent enchant as well, the temporary one goes on the permanent
-- enchant's line, under it: inserting a line would shift the socket icons.
function GearScore_AddTempEnchantLine(Tooltip, Record, Slot)
	local ItemCode = Record and Record.Equip and Record.Equip[Slot]
	local Temp = GearScore_GetTempEnchant(Record, Slot)
	if not Temp or not GearScore_HasPermanentEnchant(ItemCode) then return; end
	local PermLine = GearScore_GetEnchantLine(ItemCode, tonumber(string.match(ItemCode, "^%d+:(%d+)")))
	local TempLine = GearScore_GetEnchantLine(ItemCode, Temp)
	if not PermLine or not TempLine then return; end
	for i = 1, Tooltip:NumLines() do
		local Left = _G[Tooltip:GetName().."TextLeft"..i]
		if Left and Left:GetText() == PermLine then
			Left:SetText(PermLine.."\n"..TempLine)
			return
		end
	end
end

function GearScore_FixRecordItemTooltip(Tooltip, Record, Slot, Name)
	if not Tooltip or not Record or not Record.Equip or not Slot then return; end

	local RealItemCode = Record.Equip[Slot]
	if not RealItemCode or RealItemCode == "0:0" then return; end

	local SocketInfo = Record.Sockets and Record.Sockets.BySlot and Record.Sockets.BySlot[Slot]
	GearScore_PatchVisibleSocketBonus(Tooltip, RealItemCode, SocketInfo)

	local Info = GearScore_GetServerSetInfo(Record, Slot)
	if Info then
		GearScore_TransmogSetDebug("set tooltip "..tostring(Name).." slot="..tostring(Slot).." setId="..tostring(Info.SetId).." worn="..tostring(Info.Count))
		if not GearScore_PatchSetBlock(Tooltip, Info, RealItemCode) then
			GearScore_AddRealSetBlock(Tooltip, Info, RealItemCode)
		end
	end
	Tooltip:Show()
end

-- Snapshot of a tooltip: one entry per line with texts, colors and the texture
-- (socket/gem icon) that sits on that line.
GS_EmptySocketTextures = {
	{ "EMPTY_SOCKET_RED", "Interface\\ItemSocketingFrame\\UI-EmptySocket-Red" },
	{ "EMPTY_SOCKET_YELLOW", "Interface\\ItemSocketingFrame\\UI-EmptySocket-Yellow" },
	{ "EMPTY_SOCKET_BLUE", "Interface\\ItemSocketingFrame\\UI-EmptySocket-Blue" },
	{ "EMPTY_SOCKET_META", "Interface\\ItemSocketingFrame\\UI-EmptySocket-Meta" },
	{ "EMPTY_SOCKET_NO_COLOR", "Interface\\ItemSocketingFrame\\UI-EmptySocket-Prismatic" },
}

function GearScore_EmptySocketTexture(Text)
	if not Text then return nil; end
	for _, Entry in ipairs(GS_EmptySocketTextures) do
		local Label = _G[Entry[1]]
		if Label and Text == Label then return Entry[2], Entry[1]; end
	end
	return nil
end

function GearScore_TooltipTextureLine(TipName, Texture, Count)
	for n = 1, (Texture:GetNumPoints() or 0) do
		local _, Relative = Texture:GetPoint(n)
		local RelName = Relative and Relative.GetName and Relative:GetName()
		local Index = RelName and string.match(RelName, "^"..TipName.."Text[LR][ei][fg]h?t?(%d+)$")
		if Index then return tonumber(Index); end
	end
	local _, Center = Texture:GetCenter()
	if not Center then return nil; end
	local Best, BestDist = nil, nil
	for i = 1, Count do
		local Left = _G[TipName.."TextLeft"..i]
		local Top, Bottom = Left and Left:GetTop(), Left and Left:GetBottom()
		if Top and Bottom then
			local Dist = math.abs((Top + Bottom) / 2 - Center)
			if not BestDist or Dist < BestDist then Best, BestDist = i, Dist; end
		end
	end
	return Best
end

function GearScore_SnapshotTooltip(Tooltip)
	local TipName = Tooltip and Tooltip:GetName()
	if not TipName then return nil; end
	local Lines = {}
	local Count = Tooltip:NumLines() or 0
	for i = 1, Count do
		local Left = _G[TipName.."TextLeft"..i]
		local Right = _G[TipName.."TextRight"..i]
		local Line = {}
		if Left and Left:IsShown() then
			Line.Left = Left:GetText()
			Line.LR, Line.LG, Line.LB = Left:GetTextColor()
		end
		if Right and Right:IsShown() then
			Line.Right = Right:GetText()
			Line.RR, Line.RG, Line.RB = Right:GetTextColor()
		end
		Lines[i] = Line
	end
	for t = 1, 30 do
		local Texture = _G[TipName.."Texture"..t]
		if not Texture then break; end
		if Texture:IsShown() and Texture:GetTexture() then
			local Index = GearScore_TooltipTextureLine(TipName, Texture, Count)
			if Index and Lines[Index] and not Lines[Index].Texture then
				Lines[Index].Texture = Texture:GetTexture()
			end
		end
	end
	for _, Line in ipairs(Lines) do
		if not Line.Texture then Line.Texture = GearScore_EmptySocketTexture(Line.Left); end
	end
	return Lines
end

function GearScore_IsPrismaticSocketLine(Line)
	if not Line then return false; end
	if EMPTY_SOCKET_NO_COLOR and Line.Left == EMPTY_SOCKET_NO_COLOR then return true; end
	return Line.Texture and string.find(string.lower(Line.Texture), "emptysocket%-prismatic") and true or false
end

function GearScore_FindPrismaticSocketLine(Tooltip)
	local Lines = GearScore_SnapshotTooltip(Tooltip)
	if not Lines then return nil; end
	local Found = nil
	for i, Line in ipairs(Lines) do
		if GearScore_IsPrismaticSocketLine(Line) then
			if not Found then
				local Prev = Lines[i - 1]
				Found = { Line = Line, PrevText = Prev and Prev.Left, Count = 0 }
			end
			Found.Count = Found.Count + 1
		end
	end
	GearScore_TransmogSetDebug("native prismatic sockets: "..tostring(Found and Found.Count or 0).." of "..tostring(table.getn(Lines)).." lines")
	return Found
end

function GearScore_RestorePrismaticSocketLine(Tooltip, Buckle)
	local Lines = GearScore_SnapshotTooltip(Tooltip)
	if not Lines or table.getn(Lines) == 0 then return; end
	local Have = 0
	local LastSocket = nil
	local InsertAfter = nil
	for i, Line in ipairs(Lines) do
		if GearScore_IsPrismaticSocketLine(Line) then Have = Have + 1; end
		if i > 1 and Line.Texture then LastSocket = i; end
		if Buckle.PrevText and Line.Left == Buckle.PrevText and not InsertAfter then InsertAfter = i; end
	end
	GearScore_TransmogSetDebug("rebuilt prismatic sockets: "..tostring(Have).." native: "..tostring(Buckle.Count))
	if Have >= Buckle.Count then return; end
	InsertAfter = InsertAfter or LastSocket or table.getn(Lines)
	for n = 1, Buckle.Count - Have do
		table.insert(Lines, InsertAfter + 1, Buckle.Line)
	end
	GearScore_TransmogSetDebug("restore buckle socket after line "..tostring(InsertAfter))

	Tooltip:ClearLines()
	for _, Line in ipairs(Lines) do
		local Left = Line.Left or " "
		if Line.Right then
			Tooltip:AddDoubleLine(Left, Line.Right, Line.LR or 1, Line.LG or 1, Line.LB or 1, Line.RR or 1, Line.RG or 1, Line.RB or 1)
		else
			Tooltip:AddLine(Left, Line.LR or 1, Line.LG or 1, Line.LB or 1, 1)
		end
		if Line.Texture then Tooltip:AddTexture(Line.Texture); end
	end
	Tooltip:Show()
end


-- Tooltip:SetInventoryItem(UnitToken, Slot): put the real item, its set and its sockets in.
function GearScore_FixTransmogSetTooltip(Tooltip, UnitToken, Slot)
	Slot = tonumber(Slot)
	-- SetInventoryItem is also used by the main bank slots (39+). Never let a
	-- bank/container button ID fall through to Record.Equip.
	if not Tooltip or not Slot or Slot < 1 or Slot > 18 or Slot == 4 then return; end
	if not UnitToken or not UnitExists(UnitToken) or not UnitIsPlayer(UnitToken) then return; end

	local IsSelf = UnitIsUnit(UnitToken, "player")
	local Name = UnitName(UnitToken)
	local Record = G.Players()[Name]
	G.Ask(Name, "hover", 60)
	-- Only a record the server sent this session describes what is worn now. One
	-- saved days ago used to replace the item on screen with a long gone one.
	local Age = G.ServerAge(Record)
	if not Age or Age > 600 then return; end

	local RealItemCode = Record.Equip[Slot]
	if not G.HasItem(RealItemCode) then return; end
	local _, VisibleItemLink = Tooltip:GetItem()
	local _, VisibleItemId = GearScore_GetItemCode(VisibleItemLink)
	local RealItemId = GearScore_ItemCodeEntry(RealItemCode)
	-- The player's own tooltip is built from the item object itself, so it is
	-- already the real item - and it alone carries what an item link cannot:
	-- the temporary enchant (rogue poisons, oils, stones), durability, the
	-- remaining duration. Only its set block is corrected below, in place.
	if not (IsSelf and tostring(VisibleItemId) == tostring(RealItemId)) then
		if not GetItemInfo("item:"..RealItemCode) then G.Prime(RealItemCode); return; end
		-- The transmog core can keep the real GetItem() ID while injecting the
		-- appearance item's set block. Comparing IDs is therefore not sufficient:
		-- always rebuild an equipment tooltip from the real equipped item code.
		-- The belt buckle socket lives on the item instance, not in the item
		-- link, so SetHyperlink drops it. Remember it from the native tooltip.
		local BuckleSocket = (Slot == 6) and GearScore_FindPrismaticSocketLine(Tooltip) or nil
		Tooltip:ClearLines()
		Tooltip:SetHyperlink("item:"..(GearScore_GetRecordTooltipCode(Record, Slot) or RealItemCode))
		GearScore_AddTempEnchantLine(Tooltip, Record, Slot)
		if BuckleSocket then GearScore_RestorePrismaticSocketLine(Tooltip, BuckleSocket); end
	end
	GearScore_FixRecordItemTooltip(Tooltip, Record, Slot, Name)
end

function G.SetRecordItem(Tooltip, Record, Slot)
	Tooltip:SetHyperlink("item:"..(GearScore_GetRecordTooltipCode(Record, Slot) or Record.Equip[Slot]))
	GearScore_AddTempEnchantLine(Tooltip, Record, Slot)
	if G.ServerAge(Record) then GearScore_FixRecordItemTooltip(Tooltip, Record, Slot, Record.Name); end
end

hooksecurefunc(GameTooltip, "SetInventoryItem", GearScore_FixTransmogSetTooltip)
-- That hook is not reliably the last tooltip handler on every 3.3.5 client: the
-- character window's own buttons are hooked as well.
for _, Slot in ipairs({ "Head", "Neck", "Shoulder", "Chest", "Waist", "Legs", "Feet", "Wrist", "Hands", "Finger0", "Finger1", "Trinket0", "Trinket1", "Back", "MainHand", "SecondaryHand", "Ranged" }) do
	local Frame = _G["Character"..Slot.."Slot"]
	if Frame then Frame:HookScript("OnEnter", function(Self) GearScore_FixTransmogSetTooltip(GameTooltip, "player", Self:GetID()); end); end
end

SlashCmdList["GSTSETDEBUG"] = function()
	GS_TransmogSetDebug = not GS_TransmogSetDebug
	G.Print("налагодження комплектів: "..(GS_TransmogSetDebug and "увімкнено" or "вимкнено"))
end
SLASH_GSTSETDEBUG1 = "/gstsetdebug"

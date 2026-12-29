--!strict
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Input = game:GetService("UserInputService")
local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes
local Windows = require(ReplicatedStorage.Shared.FwjelaaUI.FwjelaaUIController)
local View = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("BackpackView"))
local player = Players.LocalPlayer
local Backpack = {}
local refs: View.Refs
-- False marks an empty hotbar slot while keeping later slots at their chosen number.
local items: { Tool | boolean } = {}
local quick: { [Tool]: View.Cell } = {}
local results: { [Tool]: View.Cell } = {}
local watchers: { [Tool]: { RBXScriptConnection } } = {}
local nextRender = false
local activeTab = 1
local capacity = 10
-- The first assigned entries are shortcuts. Spare slots may stay empty even with items in storage.
local assigned = 0
local open = false
local busy = false
local setHudInteractive: (boolean) -> ()
local equip: RemoteEvent
local hovered: GuiObject? = nil
local equipped: Tool? = nil
local carriedTotal: number? = nil
local render: () -> ()

type Press = {
	input: InputObject,
	start: Vector2,
	startTime: number,
	tool: Tool?,
	source: GuiObject?,
	ghost: View.Cell?,
}
local press: Press? = nil

local function cancelPress()
	local current = press
	press = nil
	if current and current.ghost then
		current.ghost.Root:Destroy()
		refs.Grid.ScrollingEnabled = true
	end
end

local function tooltip(target: GuiObject, name: string)
	hovered = target
	View.showTip(refs, target, name)
end

local function hideTip(target: GuiObject?)
	if target == nil or hovered == target then
		hovered = nil
		refs.Tip.Visible = false
	end
end

local function toggleItem(tool: Tool?)
	if tool and refs.Gui.Enabled and not Windows.getCurrent() then
		equip:FireServer(tool)
	end
end

local function contains(target: GuiObject, pos: Vector2): boolean
	local offset = pos - target.AbsolutePosition
	return offset.X >= 0 and offset.Y >= 0 and offset.X < target.AbsoluteSize.X and offset.Y < target.AbsoluteSize.Y
end

local function drop(tool: Tool, pos: Vector2, refresh: () -> ())
	local from = table.find(items, tool)
	if not from then return end
	local overGrid = contains(refs.Panel, pos)
	local overBar = contains(refs.Bar, pos)
	if not overGrid and not overBar then return end
	local playerGui = refs.Gui.Parent :: PlayerGui
	for _, target in playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y) do
		local index = target:GetAttribute("ShortcutIndex")
		if not index or not target:IsDescendantOf(refs.Gui) then continue end
		-- Dropping a shortcut anywhere in storage frees a hotbar slot.
		if overGrid and from <= assigned then break end
		local other = items[index]
		if other == false and from > assigned then
			items[index] = tool
			table.remove(items, from)
			refresh()
			return
		end
		if other == false and from <= assigned then
			items[index], items[from] = tool, false
			refresh()
			return
		end
		if index > assigned and from > assigned and index <= capacity then
			table.remove(items, from)
			while assigned < index do
				assigned += 1
				table.insert(items, assigned, false)
			end
			items[index] = tool
			refresh()
			return
		end
		if typeof(other) == "Instance" and other:IsA("Tool") and other ~= tool then
			items[from], items[index] = other, tool
			if from > assigned and other == equipped then toggleItem(other) end
			refresh()
		end
		return
	end
	if overGrid and from <= assigned then
		table.remove(items, from)
		table.insert(items, tool)
		assigned -= 1
		if tool == equipped then toggleItem(tool) end
	elseif overBar and from > assigned and assigned < capacity then
		table.remove(items, from)
		assigned += 1
		table.insert(items, assigned, tool)
	else
		return
	end
	refresh()
end

local function transfer(tool: Tool)
	local from = table.find(items, tool)
	if not from then return end
	if from <= assigned then
		items[from] = false
		table.insert(items, tool)
		while assigned > 0 and items[assigned] == false do
			table.remove(items, assigned)
			assigned -= 1
		end
		if tool == equipped then toggleItem(tool) end
	else
		local free: number? = nil
		for slot = 1, assigned do
			if items[slot] == false then
				free = slot
				break
			end
		end
		if free then
			table.remove(items, from)
			items[free] = tool
		elseif assigned < capacity then
			table.remove(items, from)
			assigned += 1
			table.insert(items, assigned, tool)
		else
			return
		end
	end
	hideTip(nil)
	render()
end

local function shiftDown(): boolean
	return Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift)
end

local function makeCell(tool: Tool, parent: Instance): View.Cell
	local cell = View.cell(parent, tool)
	local root = cell.Root
	local function enter()
		if press then return end
		cell.Hovered = true
		View.highlight(cell)
		tooltip(root, if tool:GetAttribute("IsDisplayCase") then tool.ToolTip else tool.Name)
	end
	local function leave()
		cell.Hovered = false
		View.highlight(cell)
		hideTip(root)
	end
	root.MouseEnter:Connect(enter)
	root.MouseLeave:Connect(leave)
	root.SelectionGained:Connect(enter)
	root.SelectionLost:Connect(leave)
	root.Activated:Connect(function(input)
		-- When Storage is open the pointer handler distinguishes a tap from a drag.
		if open and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			return
		end
		if not open and input.UserInputType == Enum.UserInputType.MouseButton1 and shiftDown() then
			transfer(tool)
			return
		end
		toggleItem(tool)
	end)
	return cell
end

local function matches(tool: Tool, query: string): boolean
	if activeTab == 2 and not tool:GetAttribute("IsDisplayCase") then return false end
	if activeTab == 3 and not tool:GetAttribute("IsFigureBox") then return false end
	if query == "" then return true end
	local info = table.concat({
		tool.Name, tool:GetAttribute("VariantId") or "", tool:GetAttribute("RosterName") or "",
		if tool:GetAttribute("IsDisplayCase") then "display case" else "",
	}, " ")
	return string.find(string.lower(info), query, 1, true) ~= nil
end

local function discardUnused(cache: { [Tool]: View.Cell }, keep: { [Tool]: boolean })
	for tool, cell in cache do
		if not keep[tool] then
			hideTip(cell.Root)
			cell.Root:Destroy()
			cache[tool] = nil
		end
	end
end

render = function()
	local layout = View.layout(refs, if open then 10 else assigned, Input.PreferredInput == Enum.PreferredInput.Touch)
	capacity = layout.Capacity
	assigned = math.min(assigned, capacity)
	local query = string.lower(refs.Search.Text):match("^%s*(.-)%s*$") or ""
	local filtered = activeTab ~= 1 or query ~= ""
	local grid = refs.Grid
	local scroll = grid.CanvasPosition.Y
	local height = grid.AbsoluteSize.Y
	local inBar: { [Tool]: boolean } = {}
	local onScreen: { [Tool]: boolean } = {}
	local stored, total, found = 0, 0, 0
	-- A newly equipped overflow item takes the last shortcut. All other shortcuts stay put.
	local char = player.Character
	local held = char and char:FindFirstChildOfClass("Tool")
	local index = held and held ~= equipped and table.find(items, held)
	equipped = held
	if index and index > assigned then
		assigned = math.min(assigned + 1, capacity)
		items[assigned], items[index] = items[index], items[assigned]
	end
	if not open then
		local visibleCount = 0
		for slot = 1, assigned do
			if items[slot] ~= false then visibleCount += 1 end
		end
		layout = View.layout(refs, visibleCount, Input.PreferredInput == Enum.PreferredInput.Touch)
	end
	View.emptySlots(refs, layout, assigned, open, items)
	local visibleIndex = 0
	for i, tool in items do
		if tool == false then continue end
		tool = tool :: Tool
		total += tool:GetAttribute("Count") or 1
		if i <= assigned then
			visibleIndex += 1
			inBar[tool] = true
			local cell = quick[tool] or makeCell(tool, refs.Bar)
			quick[tool] = cell
			cell.Root:SetAttribute("ShortcutIndex", i)
			local displayIndex = if open then i else visibleIndex
			cell.Root.Position = UDim2.fromOffset((displayIndex - 1) * layout.Step, 0)
			View.paint(cell, layout.Size, i, open, true)
			continue
		end
		stored += tool:GetAttribute("Count") or 1
		if not open or not matches(tool, query) then continue end
		local y = 4 + math.floor(found / layout.Columns) * layout.Step
		local x = layout.Pad + found % layout.Columns * layout.Step
		found += 1
		if y + layout.Size < scroll or y > scroll + height then continue end
		onScreen[tool] = true
		local cell = results[tool] or makeCell(tool, grid)
		results[tool] = cell
		cell.Root:SetAttribute("ShortcutIndex", i)
		cell.Root.Position = UDim2.fromOffset(x, y)
		View.paint(cell, layout.Size, nil, true, true)
	end
	discardUnused(quick, inBar)
	discardUnused(results, onScreen)
	refs.Storage.Text = ("Storage: %d  (%d/%d total)"):format(stored, carriedTotal or total, Shared.GameConfig.InventoryLimit)
	grid.CanvasSize = UDim2.fromOffset(0, math.ceil(found / layout.Columns) * layout.Step + layout.Pad)
	refs.Empty.Visible = found == 0
	refs.Empty.Text = if filtered then "No matching items" else "Your storage is empty"
	for i, tab in refs.Tabs do
		local border = tab:FindFirstChildOfClass("UIStroke")
		if border then border.Enabled = i == activeTab end
		tab.BackgroundTransparency = 0.24
	end
end

local function scheduleRender()
	if nextRender then return end
	nextRender = true
	task.defer(function()
		nextRender = false
		render()
	end)
end

function Backpack.UpdateState(data: { [string]: any })
	local count = Shared.GameConfig.GetCarriedItemCount(data)
	if count ~= carriedTotal then
		carriedTotal = count
		scheduleRender()
	end
end

local function setOpen(value: boolean)
	if value == open or (value and not refs.Gui.Enabled) then return end
	if value then Windows.closeAll() end
	open = value
	cancelPress()
	hideTip(nil)
	refs.Panel.Visible = open
	refs.Dismiss.Visible = open
	if not open then
		refs.Search:ReleaseFocus()
		refs.Search.Text = ""
		refs.Grid.CanvasPosition = Vector2.zero
		activeTab = 1
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(refs.Gui) then GuiService.SelectedObject = nil end
	elseif Input.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = refs.Tabs[1]
	end
	setHudInteractive(not open)
	render()
end

function Backpack.SetVisible(visible: boolean)
	refs.Gui.Enabled = visible
	if not visible then
		setOpen(false)
		hideTip(nil)
	end
end

-- Reconcile after both sides of Backpack <-> Character transfers. A Tool keeps
-- its shortcut and its preview as it moves; changes to a crate count only repaint text.
local function reconcile()
	local owned: { [Tool]: boolean } = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if not container then continue end
		for _, tool in container:GetChildren() do
			if not tool:IsA("Tool") then continue end
			owned[tool] = true
			if watchers[tool] then continue end
			if assigned < capacity then
				assigned += 1
				table.insert(items, assigned, tool)
			else
				table.insert(items, tool)
			end
			watchers[tool] = {
				tool:GetAttributeChangedSignal("Count"):Connect(scheduleRender),
				tool.DescendantAdded:Connect(function(child)
					if not child:IsA("BasePart") then return end
					for _, cache in { quick, results } do
						local cell = cache[tool]
						if cell and cell.Model then
							cell.Model:Destroy()
							cell.Model = nil
						end
					end
					scheduleRender()
				end),
			}
		end
	end
	for i = #items, 1, -1 do
		local tool = items[i]
		if tool == false then continue end
		tool = tool :: Tool
		if owned[tool] then continue end
		for _, connection in watchers[tool] do connection:Disconnect() end
		watchers[tool] = nil
		if i <= assigned then assigned -= 1 end
		table.remove(items, i)
	end
	render()
end

-- Preserve the types already in the hotbar when a mode change rebuilds Tools.
function Backpack.SetStacking(enabled: boolean): boolean
	local preferred: { [string]: number } = {}
	for i = 1, assigned do
		local tool = items[i]
		if typeof(tool) == "Instance" and tool:IsA("Tool") then
			local key = tool:GetAttribute("ItemKey")
			if type(key) == "string" and not preferred[key] then preferred[key] = i end
		end
	end
	local ok, response = Remotes.Invoke(Remotes.FunctionNames.SetItemStacking, enabled)
	if not ok then return false end
	local deadline = os.clock() + 5
	repeat
		task.wait(0.1)
		reconcile()
		local count = 0
		local ready = true
		for _, entry in items do
			if typeof(entry) ~= "Instance" or not entry:IsA("Tool") then continue end
			if entry:GetAttribute("IsFigureBox") or entry:GetAttribute("IsDisplayCase") then
				count += 1
				if entry:GetAttribute("Stacked") ~= enabled then ready = false end
			end
		end
		if ready and count == response.ToolCount then break end
	until os.clock() >= deadline
	local ordered: { Tool } = {}
	for _, tool in items do
		if typeof(tool) == "Instance" and tool:IsA("Tool") then table.insert(ordered, tool) end
	end
	table.sort(ordered, function(a, b)
		local aPriority = preferred[a:GetAttribute("ItemKey")] or math.huge
		local bPriority = preferred[b:GetAttribute("ItemKey")] or math.huge
		if aPriority ~= bPriority then return aPriority < bPriority end
		local aValue, bValue = a:GetAttribute("SellValue") or 0, b:GetAttribute("SellValue") or 0
		if aValue ~= bValue then return aValue > bValue end
		return tostring(a:GetAttribute("InstanceId") or a.Name) < tostring(b:GetAttribute("InstanceId") or b.Name)
	end)
	items = ordered :: any
	assigned = math.min(#items, capacity)
	render()
	return true
end

local function observeTools()
	local queued = false
	local function changed(child: Instance)
		if queued or not child:IsA("Tool") then return end
		queued = true
		task.defer(function()
			queued = false
			reconcile()
		end)
	end
	local connections: { RBXScriptConnection } = {}
	local function reconnect()
		for _, connection in connections do connection:Disconnect() end
		table.clear(connections)
		for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
			if not container then continue end
			table.insert(connections, container.ChildAdded:Connect(changed))
			table.insert(connections, container.ChildRemoved:Connect(changed))
		end
		reconcile()
	end
	player:GetPropertyChangedSignal("Character"):Connect(reconnect)
	local function bagChanged(item: Instance)
		if item:IsA("Backpack") then reconnect() end
	end
	player.ChildAdded:Connect(bagChanged)
	player.ChildRemoved:Connect(bagChanged)
	reconnect()
end

local function position(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

-- Classify the original press once. A release over the backdrop can never
-- dismiss Storage after a drag that started on a slot.
local function bindPointer(playerGui: PlayerGui)
	Input.InputBegan:Connect(function(input)
		if not open or press or GuiService.MenuIsOpen then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local pos = position(input)
		for _, target in playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y) do
			if not target:IsDescendantOf(refs.Gui) then return end
			local index = target:GetAttribute("ShortcutIndex")
			if index or target == refs.Dismiss then
				local tool = if index then items[index] else nil
				if index and (typeof(tool) ~= "Instance" or not tool:IsA("Tool")) then return end
				if input.UserInputType == Enum.UserInputType.MouseButton1 and shiftDown()
					and typeof(tool) == "Instance" and tool:IsA("Tool") then
					transfer(tool)
					return
				end
				press = {
					input = input, start = pos, startTime = os.clock(),
					tool = if typeof(tool) == "Instance" and tool:IsA("Tool") then tool else nil,
					source = if index then target else nil,
					ghost = nil,
				}
				hideTip(nil)
				return
			end
			if target == refs.Bar or target == refs.Panel or target:IsA("GuiButton") or target:IsA("TextBox") then
				return
			end
		end
	end)

	Input.InputChanged:Connect(function(input)
		local current = press
		if not current or not current.tool or not current.source then return end
		local touch = current.input.UserInputType == Enum.UserInputType.Touch
		if touch then
			if input ~= current.input then return end
		elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local pos = position(input)
		if not current.ghost then
			local size = current.source.AbsoluteSize.X
			if (pos - current.start).Magnitude < math.max(5, size * 0.1) then return end
			if touch and current.source.Parent == refs.Grid and refs.Grid.AbsoluteCanvasSize.Y > refs.Grid.AbsoluteSize.Y
				and os.clock() - current.startTime < 0.25 then
				cancelPress()
				return
			end
			if touch then refs.Grid.ScrollingEnabled = false end
			local copy = View.cell(refs.Gui, current.tool)
			View.paint(copy, size, nil, true, true)
			copy.Root.AnchorPoint = Vector2.new(0.5, 0.5)
			copy.Root.Selectable = false
			copy.Root.ZIndex = 10
			current.ghost = copy
		end
		current.ghost.Root.Position = UDim2.fromOffset(pos.X, pos.Y)
	end)

	Input.InputEnded:Connect(function(input)
		local current = press
		if not current or input ~= current.input then return end
		local pos = position(input)
		cancelPress()
		if input.UserInputState == Enum.UserInputState.Cancel then return end
		if not current.tool then
			-- Keep the blocker up until the HUD has finished processing this click.
			task.defer(setOpen, false)
		elseif current.ghost then
			drop(current.tool, pos, render)
		elseif current.source and contains(current.source, pos) then
			toggleItem(current.tool)
		end
	end)
	Input.WindowFocusReleased:Connect(cancelPress)
end

local function bindControls()
	local context = Instance.new("InputContext")
	context.Name = "BackpackControls"
	context.Enabled = true
	local function bind(name: string, keys: { Enum.KeyCode }, callback: () -> ())
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Pressed:Connect(function()
			if refs.Gui.Enabled and not GuiService.MenuIsOpen and not Input:GetFocusedTextBox() then callback() end
		end)
		action.Parent = context
	end
	local key = Enum.KeyCode
	bind("Toggle", { key.Backquote, key.B }, function() setOpen(not open) end)
	bind("GamepadOpen", { key.DPadUp }, function()
		if not open and not GuiService.SelectedObject then setOpen(true) end
	end)
	bind("GamepadClose", { key.ButtonB }, function() setOpen(false) end)
	for i, code in { key.One, key.Two, key.Three, key.Four, key.Five, key.Six, key.Seven, key.Eight, key.Nine, key.Zero } do
		bind("Slot" .. i, { code }, function()
			local index = hovered and hovered.Parent == refs.Grid and hovered:GetAttribute("ShortcutIndex")
			local item = index and items[index]
			if open and typeof(item) == "Instance" and item:IsA("Tool") and not press then
				if i > capacity then return end
				if i <= assigned then
					local displaced = items[i]
					items[i], items[index] = item, displaced
					if displaced == equipped then toggleItem(equipped) end
				else
					table.remove(items, index)
					while assigned < i do
						assigned += 1
						table.insert(items, assigned, false)
					end
					items[i] = item
				end
				hideTip(nil)
				render()
			else
				local tool = if i <= assigned then items[i] else nil
				if typeof(tool) == "Instance" and tool:IsA("Tool") then toggleItem(tool) end
			end
		end)
	end
	local function cycle(step: number)
		local count = assigned
		if count == 0 then return end
		local char = player.Character
		local held = char and char:FindFirstChildOfClass("Tool")
		local i = held and table.find(items, held)
		local slot = if i then i else if step > 0 then 0 else 1
		for _ = 1, count do
			slot = (slot - 1 + step) % count + 1
			local tool = items[slot]
			if typeof(tool) == "Instance" and tool:IsA("Tool") then
				toggleItem(tool)
				break
			end
		end
	end
	bind("Previous", { key.ButtonL1 }, function() cycle(-1) end)
	bind("Next", { key.ButtonR1 }, function() cycle(1) end)
	context.Parent = refs.Gui
end

function Backpack.Start(setInteractive: (boolean) -> ())
	setHudInteractive = setInteractive
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	equip = Remotes.GetFolder():WaitForChild(Remotes.EventNames.EquipTool) :: RemoteEvent
	refs = View.build(playerGui)
	local function resetGrid()
		hideTip(nil)
		refs.Grid.CanvasPosition = Vector2.zero
		scheduleRender()
	end
	refs.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(scheduleRender)
	if refs.Money then
		refs.Money:GetPropertyChangedSignal("AbsoluteSize"):Connect(scheduleRender)
	end
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(scheduleRender)
	refs.Grid:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		hideTip(nil)
		scheduleRender()
	end)
	refs.Search:GetPropertyChangedSignal("Text"):Connect(resetGrid)
	refs.Toggle.Activated:Connect(function() setOpen(not open) end)
	refs.Toggle.MouseEnter:Connect(function() tooltip(refs.Toggle, "Storage  [B]") end)
	refs.Toggle.MouseLeave:Connect(function() hideTip(refs.Toggle) end)
	bindPointer(playerGui)
	Windows.onChanged(function(_, visible)
		if visible then setOpen(false) end
	end)
	for i, tab in refs.Tabs do
		tab.Activated:Connect(function()
			activeTab = i
			resetGrid()
		end)
		tab.MouseEnter:Connect(function() tooltip(tab, tab.Name) end)
		tab.MouseLeave:Connect(function() hideTip(tab) end)
	end
	refs.Best.Activated:Connect(function()
		if busy then return end
		busy = true
		refs.Best.Text = "Placing…"
		local ok, result = Remotes.Invoke(Remotes.FunctionNames.EquipBest)
		refs.Best.Text = if not ok then "Try again" elseif result.Placed == 0 then "No cases" else "Equipped!"
		task.delay(1.1, function()
			refs.Best.Text = "Equip Best"
			busy = false
		end)
	end)
	observeTools()
	bindControls()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end

return Backpack

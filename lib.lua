--[[
	seraph.wtf
	A dark, translucent UI library for Roblox.

	Usage:
		local Library = loadstring(game:HttpGet("<url>"))()
		local Window = Library:CreateWindow({ Title = "seraph.wtf" })
		-- The watermark (top left) and the keybind list (bottom left) start built in.
		-- Disable them with { Watermark = false, KeybindList = false }.
		-- Other side: { KeybindList = { Side = "Right" } }

		local Aimbot = Window:Tab("Aimbot", "◎")
		local Main = Aimbot:Section("Aimbot")

		Main:Toggle({ Name = "Aimbot", Flag = "aimbot", Default = true, Keybind = "MB2" })
		Main:Toggle({ Name = "Visible Check", Flag = "visible", Default = true })
		Main:Keybind({ Name = "Silent Aim", Flag = "silentkey", Default = "E" })
		Main:Slider({ Name = "Aim Smoothness", Flag = "smoothness", Min = 0, Max = 100, Default = 35, Suffix = "%" })
		Main:Dropdown({ Name = "Aim Part", Flag = "aimpart", Values = { "Head", "Torso", "Arms", "Legs" }, Default = "Head" })
		Main:MultiDropdown({ Name = "Hitboxes", Flag = "hitboxes", Values = { "Builderman", "Shedletsky" }, Default = { "Shedletsky" } })
		Main:Colorpicker({ Name = "Field Of View Color", Flag = "fovcolor", Default = Color3.fromRGB(134, 124, 255) })
		Main:Label({ Name = "Loaded Profile", Value = "Legit Main" })
		Main:Paragraph("Labels Wrap Onto New Lines When The Text Is Longer Than The Section Is Wide")
		Main:Textbox({ Name = "Profile Name", Placeholder = "Enter A Name...", Flag = "profile" })
		Main:Buttons({
			{ Name = "Save", Accent = true, Callback = function() end },
			{ Name = "Load", Style = "Text", Callback = function() end },
		})

		Library:Notify("Notification", "Loaded Config 'Legit' Successfully")
		Library:SetAccent(Color3.fromRGB(255, 120, 60))

	Keybinds:
		Click the key chip to bind it. Esc, Backspace or Delete clears it.
		Right-click the row, the chip or the gear for the settings menu:
		Show In List, and Mode (Toggle or Hold).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local Library = {}
Library.Flags = {}
Library.Options = {}
Library.Elements = {}
Library.Keybinds = {}
Library.RefreshKeybinds = {}
Library.AccentObjects = {}
Library.NotifyOffset = 0
Library.Scale = 1

Library.Theme = {
	Accent = Color3.fromRGB(124, 92, 250),
	Background = Color3.fromRGB(23, 23, 27),
	Window = Color3.fromRGB(25, 25, 29),
	Sidebar = Color3.fromRGB(18, 18, 21),
	Topbar = Color3.fromRGB(25, 25, 29),
	Element = Color3.fromRGB(34, 34, 40),
	ElementHover = Color3.fromRGB(42, 42, 49),
	Field = Color3.fromRGB(29, 29, 34),
	Popup = Color3.fromRGB(26, 26, 31),
	Stroke = Color3.fromRGB(46, 46, 55),
	Track = Color3.fromRGB(45, 45, 53),
	Text = Color3.fromRGB(230, 230, 236),
	TextDim = Color3.fromRGB(126, 126, 140),
	Green = Color3.fromRGB(90, 205, 145),
	Red = Color3.fromRGB(235, 95, 95),
}
local Theme = Library.Theme

--// helpers

local function new(class, props)
	local inst = Instance.new(class)
	local parent
	if props then
		for k, v in next, props do
			if k == "Parent" then
				parent = v
			else
				inst[k] = v
			end
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
	return c
end

local function stroke(inst, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Stroke
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function tween(inst, props, time)
	TweenService:Create(inst, TweenInfo.new(time or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function popIn(inst, from)
	local scale = inst:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = inst
	end
	scale.Scale = from or 0.94
	TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return scale
end

local function bounce(inst, from, time)
	local scale = inst:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = inst
	end
	scale.Scale = from or 0.7
	TweenService:Create(scale, TweenInfo.new(time or 0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return scale
end

local function hoverRow(row, rounding)
	local highlight = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = row,
	})
	corner(highlight, rounding or 4)
	row.MouseEnter:Connect(function()
		tween(highlight, { BackgroundTransparency = 0.5 }, 0.12)
	end)
	row.MouseLeave:Connect(function()
		tween(highlight, { BackgroundTransparency = 1 }, 0.12)
	end)
	return highlight
end

local function drawTabIcon(parent, index)
	if type(index) == "string" then
		index = ({ crosshair = 1, aim = 2, list = 3, gear = 4 })[index] or 1
	end
	local wrap = new("Frame", {
		Size = UDim2.fromOffset(18, 18),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local parts = {}

	local function add(obj, prop)
		table.insert(parts, { obj, prop })
		return obj
	end

	local function bar(w, h, x, y, rot)
		local f = new("Frame", {
			Size = UDim2.fromOffset(w, h),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Rotation = rot or 0,
			BackgroundColor3 = Theme.TextDim,
			BorderSizePixel = 0,
			Parent = wrap,
		})
		corner(f, math.min(w, h) / 2)
		add(f, "BackgroundColor3")
		return f
	end

	local function ring(size)
		local f = new("Frame", {
			Size = UDim2.fromOffset(size, size),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Parent = wrap,
		})
		corner(f, size / 2)
		add(stroke(f, Theme.TextDim, 1), "Color")
		return f
	end

	if index == 1 then
		ring(12)
		bar(1, 15, 0.5, 0.5)
		bar(15, 1, 0.5, 0.5)
	elseif index == 2 then
		ring(13)
		local dot = new("Frame", {
			Size = UDim2.fromOffset(3, 3),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.TextDim,
			BorderSizePixel = 0,
			Parent = wrap,
		})
		corner(dot, 2)
		add(dot, "BackgroundColor3")
	elseif index == 3 then
		bar(10, 1.5, 0.5, 0.28)
		bar(10, 1.5, 0.5, 0.5)
		bar(6, 1.5, 0.5, 0.72)
	else
		ring(8)
		for i = 0, 3 do
			local angle = math.rad(i * 90)
			local tooth = new("Frame", {
				Size = UDim2.fromOffset(1.5, 3),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, math.cos(angle) * 6.5, 0.5, math.sin(angle) * 6.5),
				Rotation = i * 90,
				BackgroundColor3 = Theme.TextDim,
				BorderSizePixel = 0,
				Parent = wrap,
			})
			corner(tooth, 0.75)
			add(tooth, "BackgroundColor3")
		end
	end

	return {
		Frame = wrap,
		SetColor = function(color)
			for _, part in next, parts do
				tween(part[1], { [part[2]] = color }, 0.12)
			end
		end,
	}
end

local function drawGear(parent, color)
	local wrap = new("Frame", {
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local ring = new("Frame", {
		Size = UDim2.fromOffset(6, 6),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = wrap,
	})
	corner(ring, 3)
	stroke(ring, color, 1)
	for i = 0, 3 do
		local angle = math.rad(i * 90)
		local tooth = new("Frame", {
			Size = UDim2.fromOffset(1.5, 3),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(angle) * 5, 0.5, math.sin(angle) * 5),
			Rotation = i * 90,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = wrap,
		})
		corner(tooth, 0.75)
	end
	return wrap
end

local function pad(inst, l, r, t, b)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, l)
	p.PaddingRight = UDim.new(0, r == nil and l or r)
	p.PaddingTop = UDim.new(0, t or 0)
	p.PaddingBottom = UDim.new(0, b or 0)
	p.Parent = inst
	return p
end

local function list(inst, spacing)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, spacing or 0)
	l.FillDirection = Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = inst
	return l
end

local function label(parent, props)
	local p = {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = "",
		TextColor3 = Theme.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	}
	for k, v in next, props or {} do
		p[k] = v
	end
	p.Parent = parent
	return new("TextLabel", p)
end

local function checkmark(parent, visible)
	local wrap = new("Frame", {
		Name = "Check",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = visible and true or false,
		Parent = parent,
	})
	local a = new("Frame", {
		Size = UDim2.fromOffset(2, 5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.35, 0.6),
		Rotation = -45,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = wrap,
	})
	local b = new("Frame", {
		Size = UDim2.fromOffset(2, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.62, 0.43),
		Rotation = 45,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = wrap,
	})
	corner(a, 1)
	corner(b, 1)
	return wrap
end

local function chevron(parent, color)
	local wrap = new("Frame", {
		Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local l = new("Frame", {
		Size = UDim2.fromOffset(1.5, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.3, 0.45),
		Rotation = 25,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = wrap,
	})
	local r = new("Frame", {
		Size = UDim2.fromOffset(1.5, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.7, 0.45),
		Rotation = -25,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = wrap,
	})
	corner(l, 1)
	corner(r, 1)
	return wrap
end

local function chevronPair(parent, color)
	local wrap = new("Frame", {
		Size = UDim2.fromOffset(8, 12),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local function bar(px, py, rot)
		local f = new("Frame", {
			Size = UDim2.fromOffset(1.5, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(px, py),
			Rotation = rot,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = wrap,
		})
		corner(f, 1)
	end
	bar(0.35, 0.3, -22)
	bar(0.65, 0.3, 22)
	bar(0.35, 0.7, 22)
	bar(0.65, 0.7, -22)
	return wrap
end

local function registerAccent(entry)
	table.insert(Library.AccentObjects, entry)
	return entry
end

function Library:SetAccent(color)
	Theme.Accent = color
	for _, entry in next, Library.AccentObjects do
		if entry.inst.Parent then
			if entry.fn then
				entry.fn(color)
			elseif entry.prop then
				entry.inst[entry.prop] = color
			end
		end
	end
end

function Library:RefreshKeybindLists()
	for _, fn in next, Library.RefreshKeybinds do
		task.spawn(fn)
	end
end

--// screen

local Gui
local function getGui()
	if Gui and Gui.Parent then
		return Gui
	end
	Gui = new("ScreenGui", {
		Name = "seraph.wtf",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 999999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local ok = pcall(function()
		Gui.Parent = game:GetService("CoreGui")
	end)
	if not ok or not Gui.Parent then
		Gui.Parent = player:WaitForChild("PlayerGui")
	end

	-- every size in this library is a fixed pixel size. On a big screen that made the
	-- whole menu look half as big as the reference, so the GUI is scaled to the screen.
	-- 900 px tall (the size the design was copied at) uses a scale of 1.
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = Gui
	local function applyScale()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1600, 900)
		uiScale.Scale = math.clamp(viewport.Y / 900, 0.75, 2.4)
		Library.Scale = uiScale.Scale
	end
	applyScale()
	task.spawn(function()
		local camera = workspace.CurrentCamera
		while Gui.Parent do
			local cam = workspace.CurrentCamera
			if cam and cam ~= camera then
				camera = cam
				cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyScale)
			end
			applyScale()
			task.wait(1)
		end
	end)
	return Gui
end

--// popups

local activePopup, activePopupRow, popupOpenAt

local function closePopup()
	if activePopup then
		activePopup:Destroy()
	end
	activePopup, activePopupRow = nil, nil
end

local function trackPopup(popup, row)
	activePopup, activePopupRow = popup, row
	popupOpenAt = os.clock()
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		if not popup.Parent then
			conn:Disconnect()
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if os.clock() - popupOpenAt < 0.15 then
			return
		end
		local pos = input.Position
		local p, s = popup.AbsolutePosition, popup.AbsoluteSize
		if pos.X < p.X or pos.X > p.X + s.X or pos.Y < p.Y or pos.Y > p.Y + s.Y then
			closePopup()
			conn:Disconnect()
		end
	end)
end

local function clampToScreen(x, y, w, h)
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	x = math.clamp(x, 8, math.max(8, viewport.X - w - 8))
	y = math.clamp(y, 8, math.max(8, viewport.Y - h - 8))
	return x, y
end

--// keybind input

local pendingKeybind

local MOUSE_INPUTS = {
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}

local function inputId(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		return input.KeyCode
	end
	if MOUSE_INPUTS[input.UserInputType] then
		return input.UserInputType
	end
	return nil
end

local function inputName(id)
	if not id then
		return nil
	end
	if MOUSE_INPUTS[id] then
		return MOUSE_INPUTS[id]
	end
	if typeof(id) == "EnumItem" then
		return id.Name
	end
	return nil
end

local function parseInput(value)
	if value == nil then
		return nil
	end
	if typeof(value) == "EnumItem" then
		return value
	end
	if type(value) ~= "string" then
		return nil
	end
	for inputType, name in next, MOUSE_INPUTS do
		if name == value then
			return inputType
		end
	end
	local ok, key = pcall(function()
		return Enum.KeyCode[value]
	end)
	if ok and key then
		return key
	end
	return nil
end

local function matchesInput(kb, input)
	if not kb.Input then
		return false
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		return kb.Input == input.KeyCode
	end
	return kb.Input == input.UserInputType
end

local function fireKeybinds(input)
	for _, kb in next, Library.Keybinds do
		if matchesInput(kb, input) then
			-- only the library's own toggle/hold logic changes Held for bound toggles;
			-- plain keybind elements get it here so the list can turn purple
			if kb.Mode == "Hold" then
				kb.Held = true
			elseif not kb.Callback then
				kb.Held = not kb.Held
			end
			if kb.Callback then
				task.spawn(kb.Callback, input)
			end
			Library:RefreshKeybindLists()
		end
	end
end

local function releaseKeybinds(input)
	for _, kb in next, Library.Keybinds do
		if matchesInput(kb, input) then
			if kb.Mode == "Hold" then
				kb.Held = false
				Library:RefreshKeybindLists()
			end
			if kb.OnRelease then
				task.spawn(kb.OnRelease, input)
			end
		end
	end
end

-- Roblox flags an input as "used by the UI" while the cursor is over a GUI or a text
-- box has focus. That flag is ignored here, because it stopped keybinds from working
-- while the menu was open. Only real typing is skipped.
UserInputService.InputBegan:Connect(function(input)
	if pendingKeybind then
		local id = inputId(input)
		if id then
			local fn = pendingKeybind
			pendingKeybind = nil
			fn(id)
			return
		end
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	fireKeybinds(input)
end)

UserInputService.InputEnded:Connect(function(input)
	releaseKeybinds(input)
end)

--// keybind menu

local openKeyMenu

openKeyMenu = function(row, kb)
	if activePopupRow == row then
		closePopup()
		return
	end
	closePopup()

	local width, height = 152, 88
	local x = row.AbsolutePosition.X + row.AbsoluteSize.X - width
	local y = row.AbsolutePosition.Y + row.AbsoluteSize.Y + 4
	x, y = clampToScreen(x, y, width, height)

	local popup = new("Frame", {
		Name = "KeyMenu",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.Popup,
		BorderSizePixel = 0,
		ZIndex = 320,
		Parent = getGui(),
	})
	corner(popup, 6)
	stroke(popup, Theme.Stroke, 1, 0.05)
	pad(popup, 6, 6, 6, 6)
	popIn(popup, 0.96)

	local showRow = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 321,
		Parent = popup,
	})
	corner(showRow, 4)
	hoverRow(showRow)

	local box = new("Frame", {
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.new(0, 4, 0.5, -6),
		BackgroundColor3 = kb.ShowInList and Theme.Accent or Theme.Element,
		BorderSizePixel = 0,
		ZIndex = 322,
		Parent = showRow,
	})
	corner(box, 3)
	local boxStroke = stroke(box, Theme.Stroke, 1)
	boxStroke.Transparency = kb.ShowInList and 1 or 0
	local boxCheck = checkmark(box, kb.ShowInList)
	registerAccent({
		inst = box,
		fn = function(c)
			if kb.ShowInList then
				box.BackgroundColor3 = c
			end
		end,
	})

	label(showRow, {
		Text = "Show In List",
		TextSize = 11,
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -22, 1, 0),
		ZIndex = 322,
	})

	showRow.MouseButton1Click:Connect(function()
		kb.ShowInList = not kb.ShowInList
		tween(box, { BackgroundColor3 = kb.ShowInList and Theme.Accent or Theme.Element }, 0.12)
		boxStroke.Transparency = kb.ShowInList and 1 or 0
		boxCheck.Visible = kb.ShowInList
		bounce(box, 0.7, 0.22)
		Library:RefreshKeybindLists()
	end)

	label(popup, {
		Text = "Mode",
		TextSize = 10,
		TextColor3 = Theme.TextDim,
		Position = UDim2.fromOffset(4, 26),
		Size = UDim2.new(1, -8, 0, 14),
		ZIndex = 321,
	})

	local modeLabels = {}
	local modes = { "Toggle", "Hold" }
	for i, mode in next, modes do
		local opt = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.fromOffset(0, 40 + (i - 1) * 18),
			BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 321,
			Parent = popup,
		})
		corner(opt, 4)
		hoverRow(opt)
		local optLbl = label(opt, {
			Text = mode,
			TextSize = 11,
			TextColor3 = kb.Mode == mode and Theme.Accent or Theme.TextDim,
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.new(1, -24, 1, 0),
			ZIndex = 322,
		})
		local marker = new("Frame", {
			Size = UDim2.fromOffset(10, 10),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			BackgroundTransparency = 1,
			Visible = kb.Mode == mode,
			ZIndex = 322,
			Parent = opt,
		})
		checkmark(marker, true)

		opt.MouseButton1Click:Connect(function()
			kb.Mode = mode
			for name, entry in next, modeLabels do
				entry.Label.TextColor3 = name == mode and Theme.Accent or Theme.TextDim
				entry.Marker.Visible = name == mode
			end
			Library:RefreshKeybindLists()
		end)

		modeLabels[mode] = { Label = optLbl, Marker = marker }
	end

	trackPopup(popup, row)
end

function Library:CreateKeybind(cfg)
	cfg = cfg or {}
	local kb = {
		Name = cfg.Name or "Keybind",
		Mode = cfg.Mode or "Toggle",
		ShowInList = cfg.ShowInList ~= false,
		Input = nil,
		Held = false,
		Active = cfg.Active,
		Callback = cfg.Callback,
		OnRelease = cfg.OnRelease,
		Listeners = {},
	}

	function kb:IsActive()
		if self.Active then
			return self.Active() and true or false
		end
		return self.Held
	end

	function kb:SetInput(value)
		self.Input = parseInput(value)
		Library:RefreshKeybindLists()
		for _, fn in next, self.Listeners do
			task.spawn(fn, self.Input)
		end
	end

	function kb:GetName()
		return inputName(self.Input) or "None"
	end

	function kb:Set(value)
		self:SetInput(value)
	end

	function kb:Get()
		return inputName(self.Input)
	end

	table.insert(Library.Keybinds, kb)
	if cfg.Default ~= nil then
		kb:SetInput(cfg.Default)
	end
	Library:RefreshKeybindLists()
	return kb
end

function Library:AttachKeybind(row, kb, opts)
	opts = opts or {}

	local gear
	if opts.Gear then
		gear = new("TextButton", {
			Size = UDim2.fromOffset(12, 12),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 3,
			Parent = row,
		})
		drawGear(gear, Theme.TextDim)
	end

	-- plain text key, like the reference: no box around it
	local chip = new("TextButton", {
		Size = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, gear and -16 or 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 3,
		Parent = row,
	})
	local chipLbl = label(chip, {
		Text = "",
		TextSize = 11,
		TextColor3 = Theme.Text,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})

	local function paint()
		local name = kb:GetName()
		local bound = name ~= "None"
		chipLbl.Text = bound and name or "—"
		chipLbl.TextColor3 = bound and Theme.Text or Theme.TextDim
	end

	local function listen()
		chipLbl.Text = "…"
		chipLbl.TextColor3 = Theme.Accent
		pendingKeybind = function(id)
			if id == Enum.KeyCode.Escape or id == Enum.KeyCode.Backspace or id == Enum.KeyCode.Delete then
				kb:SetInput(nil)
			else
				kb:SetInput(inputName(id))
			end
			paint()
			bounce(chipLbl, 0.7, 0.24)
		end
	end

	chip.MouseButton1Click:Connect(listen)
	chip.MouseButton2Click:Connect(function()
		openKeyMenu(row, kb)
	end)
	if gear then
		gear.MouseButton1Click:Connect(function()
			openKeyMenu(row, kb)
		end)
		gear.MouseEnter:Connect(function()
			tween(gear, { BackgroundTransparency = 0.55 }, 0.1)
		end)
		gear.MouseLeave:Connect(function()
			tween(gear, { BackgroundTransparency = 1 }, 0.1)
		end)
	end

	table.insert(kb.Listeners, function()
		paint()
		if opts.Flag then
			Library.Flags[opts.Flag] = inputName(kb.Input)
		end
	end)

	paint()
	return chip
end

--// notifications

local notifyHolder

local function getNotifyHolder()
	if notifyHolder and notifyHolder.Parent then
		return notifyHolder
	end
	notifyHolder = new("Frame", {
		Name = "Notifications",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 14 + (Library.NotifyOffset or 0)),
		Size = UDim2.fromOffset(236, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 500,
		Parent = getGui(),
	})
	list(notifyHolder, 6)
	return notifyHolder
end

function Library:Notify(title, content, duration)
	duration = duration or 4
	local holder = getNotifyHolder()
	local card = new("Frame", {
		Name = "Notification",
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundColor3 = Color3.fromRGB(20, 20, 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 500,
		Parent = holder,
	})
	corner(card, 6)
	stroke(card, Theme.Stroke, 1, 0.35)
	new("Frame", {
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		ZIndex = 501,
		Parent = card,
	})
	local titleLbl = label(card, {
		Text = title or "Notification",
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 14),
		ZIndex = 501,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local contentLbl = label(card, {
		Text = content or "",
		TextColor3 = Theme.TextDim,
		TextSize = 11,
		Position = UDim2.fromOffset(10, 20),
		Size = UDim2.new(1, -20, 0, 14),
		ZIndex = 501,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	titleLbl.TextTransparency = 1
	contentLbl.TextTransparency = 1
	popIn(card, 0.88)
	tween(card, { BackgroundTransparency = 0.05 }, 0.2)
	tween(titleLbl, { TextTransparency = 0 }, 0.2)
	tween(contentLbl, { TextTransparency = 0 }, 0.2)

	task.delay(duration, function()
		if not card.Parent then
			return
		end
		tween(card, { BackgroundTransparency = 1 }, 0.2)
		tween(titleLbl, { TextTransparency = 1 }, 0.2)
		tween(contentLbl, { TextTransparency = 1 }, 0.2)
		for _, child in next, card:GetChildren() do
			if child:IsA("Frame") then
				tween(child, { BackgroundTransparency = 1 }, 0.2)
			end
		end
		task.wait(0.25)
		card:Destroy()
	end)

	return card
end

--// window

function Library:CreateWindow(config)
	config = config or {}
	local gui = getGui()

	local Window = {}
	Window.Title = config.Title or "seraph.wtf"
	Window.Tabs = {}
	Window.Sections = {}
	Window.Elements = {}
	Window.SearchMatches = {}
	Window.SearchIndex = 1

	local main = new("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(config.Width or 640, config.Height or 430),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 10,
		Parent = gui,
	})
	corner(main, 10)
	stroke(main, Theme.Stroke, 1)
	popIn(main, 0.97)

	-- the frame that sits behind the window, plus a soft shadow (reference image)
	local backdrop = new("Frame", {
		Name = "Backdrop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 6, 0.5, 8),
		Size = UDim2.fromOffset((config.Width or 640) + 12, (config.Height or 430) + 12),
		BackgroundColor3 = Color3.fromRGB(16, 16, 19),
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = gui,
	})
	corner(backdrop, 13)
	stroke(backdrop, Color3.fromRGB(40, 40, 48), 1, 0.3)

	-- soft shadow around the window: three rounded layers, each bigger than the window
	-- and centred on it. No image asset, so it cannot stretch or sit off centre.
	local shadowLayers = {}
	do
		local specs = {
			{ pad = 8, alpha = 0.62, round = 12 },
			{ pad = 16, alpha = 0.78, round = 18 },
			{ pad = 26, alpha = 0.9, round = 26 },
		}
		for i, spec in next, specs do
			local layer = new("Frame", {
				Name = "Shadow",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset((config.Width or 640) + spec.pad * 2, (config.Height or 430) + spec.pad * 2),
				BackgroundColor3 = Color3.fromRGB(20, 20, 24),
				BackgroundTransparency = spec.alpha,
				BorderSizePixel = 0,
				ZIndex = 5 - i,
				Parent = gui,
			})
			corner(layer, spec.round)
			table.insert(shadowLayers, layer)
		end
	end

	local function syncBackdrop()
		local p = main.Position
		backdrop.Position = UDim2.new(p.X.Scale, p.X.Offset + 6, p.Y.Scale, p.Y.Offset + 8)
		for _, layer in next, shadowLayers do
			layer.Position = p
		end
	end
	main:GetPropertyChangedSignal("Position"):Connect(syncBackdrop)

	-- sidebar
	local sidebar = new("Frame", {
		Name = "Sidebar",
		Size = UDim2.new(0, 52, 1, 0),
		BackgroundColor3 = Theme.Sidebar,
		BorderSizePixel = 0,
		Parent = main,
	})
	new("Frame", {
		Size = UDim2.new(0, 1, 1, 0),
		Position = UDim2.new(0, 51, 0, 0),
		BackgroundColor3 = Color3.fromRGB(31, 31, 37),
		BorderSizePixel = 0,
		Parent = sidebar,
	})

	local logo = new("Frame", {
		Size = UDim2.fromOffset(24, 22),
		Position = UDim2.fromOffset(14, 15),
		BackgroundTransparency = 1,
		Parent = sidebar,
	})
	local logoA = new("Frame", {
		Size = UDim2.fromOffset(4, 18),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.34, 0.5),
		Rotation = 18,
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Parent = logo,
	})
	local logoB = new("Frame", {
		Size = UDim2.fromOffset(4, 12),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.68, 0.5),
		Rotation = -18,
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Parent = logo,
	})
	corner(logoA, 2)
	corner(logoB, 2)
	registerAccent({ inst = logoA, prop = "BackgroundColor3" })
	registerAccent({ inst = logoB, prop = "BackgroundColor3" })

	local tabHolder = new("Frame", {
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -60),
		BackgroundTransparency = 1,
		Parent = sidebar,
	})
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabHolder

	-- topbar
	local top = new("Frame", {
		Name = "Topbar",
		Position = UDim2.fromOffset(52, 0),
		Size = UDim2.new(1, -52, 0, 40),
		BackgroundColor3 = Theme.Topbar,
		BorderSizePixel = 0,
		Parent = main,
	})
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = Color3.fromRGB(31, 31, 37),
		BorderSizePixel = 0,
		Parent = top,
	})

	local searchField = new("Frame", {
		Name = "SearchField",
		Position = UDim2.new(0, 6, 0, 8),
		Size = UDim2.new(1, -12, 0, 24),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		Parent = top,
	})
	corner(searchField, 5)
	stroke(searchField, Theme.Stroke, 1, 0.35)

	local searchBox = new("TextBox", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(9, 0),
		Size = UDim2.new(1, -38, 1, 0),
		Font = Enum.Font.Gotham,
		Text = "",
		PlaceholderText = "Search...",
		PlaceholderColor3 = Theme.TextDim,
		TextColor3 = Theme.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = searchField,
	})

	local mag = new("Frame", {
		Size = UDim2.fromOffset(10, 10),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		BackgroundTransparency = 1,
		Parent = searchField,
	})
	local magRing = new("Frame", {
		Size = UDim2.fromOffset(7, 7),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Parent = mag,
	})
	corner(magRing, 4)
	stroke(magRing, Theme.TextDim, 1)
	local magHandle = new("Frame", {
		Size = UDim2.fromOffset(1, 4),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(7, 6),
		Rotation = -45,
		BackgroundColor3 = Theme.TextDim,
		BorderSizePixel = 0,
		Parent = mag,
	})
	corner(magHandle, 1)

	-- content
	local content = new("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(52, 40),
		Size = UDim2.new(1, -52, 1, -40),
		BackgroundColor3 = Theme.Background,
		BorderSizePixel = 0,
		Parent = main,
	})

	local results = new("Frame", {
		Name = "SearchResults",
		Position = UDim2.new(0, 58, 0, 44),
		Size = UDim2.new(1, -64, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Popup,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 50,
		Parent = main,
	})
	corner(results, 6)
	stroke(results, Theme.Stroke, 1, 0.1)
	pad(results, 4, 4, 4, 4)
	list(results, 1)

	-- header inside the palette: magnifier, the typed query, Esc
	local searchHeader = new("Frame", {
		Name = "SearchHeader",
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		LayoutOrder = -1,
		ZIndex = 51,
		Parent = results,
	})
	local hMag = new("Frame", {
		Size = UDim2.fromOffset(9, 9),
		Position = UDim2.fromOffset(4, 5),
		BackgroundTransparency = 1,
		ZIndex = 52,
		Parent = searchHeader,
	})
	local hRing = new("Frame", {
		Size = UDim2.fromOffset(6, 6),
		BackgroundTransparency = 1,
		ZIndex = 52,
		Parent = hMag,
	})
	corner(hRing, 3)
	stroke(hRing, Theme.TextDim, 1)
	new("Frame", {
		Size = UDim2.fromOffset(1, 3),
		Position = UDim2.fromOffset(6, 5),
		Rotation = -45,
		BackgroundColor3 = Theme.TextDim,
		BorderSizePixel = 0,
		ZIndex = 52,
		Parent = hMag,
	})
	local queryLbl = label(searchHeader, {
		Text = "",
		TextSize = 11,
		TextColor3 = Theme.Text,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -58, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 52,
	})
	local escChip = new("Frame", {
		Size = UDim2.fromOffset(26, 14),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundColor3 = Theme.Element,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 52,
		Parent = searchHeader,
	})
	corner(escChip, 3)
	label(escChip, {
		Text = "Esc",
		TextSize = 10,
		TextColor3 = Theme.TextDim,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 53,
	})

	local footer = new("Frame", {
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		LayoutOrder = 999,
		Parent = results,
	})
	local footerCount = label(footer, {
		Text = "0 Results",
		TextSize = 10,
		TextColor3 = Theme.TextDim,
		Size = UDim2.new(0.5, 0, 1, 0),
	})
	label(footer, {
		Text = "↑ ↓   Navigate      ↵   Open",
		TextSize = 10,
		TextColor3 = Theme.TextDim,
		Size = UDim2.new(0.5, 0, 1, 0),
		Position = UDim2.fromScale(0.5, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local searchModal = new("Frame", {
		Name = "SearchModal",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = main,
	})
	searchModal.Visible = false

	-- dragging: hold the side bar or the top bar and move the window
	do
		local dragging, dragStart, startPos

		local function inside(pos, frame)
			if not frame or not frame.Parent then
				return false
			end
			local p, s = frame.AbsolutePosition, frame.AbsoluteSize
			return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
		end

		UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			local pos = input.Position
			if not inside(pos, main) then
				return
			end
			-- the search box keeps its own clicks
			if inside(pos, searchField) then
				return
			end
			if not (inside(pos, top) or inside(pos, sidebar)) then
				return
			end
			dragging = true
			dragStart = input.Position
			startPos = main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end)

		UserInputService.InputChanged:Connect(function(input)
			if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				-- the screen scale grows every offset, so the mouse delta is divided by it
				local scale = Library.Scale or 1
				local delta = (input.Position - dragStart) / scale
				main.Position = UDim2.new(
					startPos.X.Scale,
					startPos.X.Offset + delta.X,
					startPos.Y.Scale,
					startPos.Y.Offset + delta.Y
				)
			end
		end)
	end

	function Window:SelectTab(tab)
		if Window.ActiveTab == tab then
			return
		end
		for _, t in next, Window.Tabs do
			local active = t == tab
			t.Page.Visible = active
			t.Button.BackgroundColor3 = active and Theme.Element or Theme.Sidebar
			tween(t.Button, { BackgroundTransparency = active and 0 or 1 }, 0.12)
			t.Icon.SetColor(active and Theme.Accent or Theme.TextDim)
			t.Indicator.Visible = active
			tween(t.Indicator, { Size = UDim2.fromOffset(2, active and 14 or 0) }, 0.15)
		end
		Window.ActiveTab = tab
		popIn(tab.Page, 0.98)
	end

	--// search

	function Window:PaintResults()
		for _, match in next, Window.SearchMatches do
			local active = match.Index == Window.SearchIndex
			tween(match.Frame, { BackgroundTransparency = active and 0 or 1 }, 0.1)
			match.Frame.BackgroundColor3 = active and Theme.Accent or Theme.Element
			match.Name.TextColor3 = active and Color3.new(1, 1, 1) or Theme.TextDim
			if match.Sub then
				match.Sub.TextColor3 = active and Color3.fromRGB(228, 222, 255) or Theme.TextDim
			end
		end
	end

	function Window:OpenResult(index)
		local match = Window.SearchMatches[index]
		if not match then
			return
		end
		Window:SelectTab(match.Element.Tab)
		searchBox.Text = ""
		searchModal.Visible = false
		results.Visible = false
		local row = match.Element.Row
		local flash = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0.8,
			BackgroundColor3 = Theme.Accent,
			BorderSizePixel = 0,
			ZIndex = 30,
			Parent = row,
		})
		corner(flash, 4)
		tween(flash, { BackgroundTransparency = 1 }, 0.6)
		task.delay(0.7, function()
			flash:Destroy()
		end)
	end

	function Window:Search(query)
		query = string.lower(query or "")

		for _, sec in next, Window.Sections do
			sec.VisibleCount = 0
		end

		for _, el in next, Window.Elements do
			local match = query == "" or string.find(string.lower(el.Name), query, 1, true) ~= nil
			el.Row.Visible = match
			if match then
				el.Section.VisibleCount = (el.Section.VisibleCount or 0) + 1
			end
		end

		for _, sec in next, Window.Sections do
			sec.Frame.Visible = query == "" or (sec.VisibleCount or 0) > 0
		end

		for _, child in next, results:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		Window.SearchMatches = {}
		Window.SearchIndex = 1

		if query == "" then
			results.Visible = false
			searchModal.Visible = false
			escChip.Visible = false
			return
		end

		local total = 0
		for _, el in next, Window.Elements do
			if string.find(string.lower(el.Name), query, 1, true) then
				total = total + 1
				if total <= 8 then
					local item = new("TextButton", {
						Size = UDim2.new(1, 0, 0, 34),
						BackgroundColor3 = Theme.Accent,
						BackgroundTransparency = 1,
						AutoButtonColor = false,
						Text = "",
						LayoutOrder = total,
						ZIndex = 51,
						Parent = results,
					})
					corner(item, 5)
					local nameLbl = label(item, {
						Text = el.Name,
						TextSize = 11,
						TextColor3 = Theme.TextDim,
						Position = UDim2.fromOffset(8, 4),
						Size = UDim2.new(1, -58, 0, 14),
						TextTruncate = Enum.TextTruncate.AtEnd,
						ZIndex = 52,
					})
					local subLbl = label(item, {
						Text = el.Tab.Name .. " / " .. el.Section.Name,
						TextSize = 10,
						TextColor3 = Theme.TextDim,
						Position = UDim2.fromOffset(8, 18),
						Size = UDim2.new(1, -16, 0, 12),
						TextTruncate = Enum.TextTruncate.AtEnd,
						ZIndex = 52,
					})
					local match = { Element = el, Frame = item, Name = nameLbl, Sub = subLbl, Index = #Window.SearchMatches + 1 }
					if el.Keybind and el.Keybind.Input then
						local keyName = inputName(el.Keybind.Input)
						local badge = new("Frame", {
							Size = UDim2.fromOffset(math.min(34, 12 + #keyName * 5), 14),
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -8, 0.5, 0),
							BackgroundColor3 = Theme.Element,
							BackgroundTransparency = 0.25,
							BorderSizePixel = 0,
							ZIndex = 52,
							Parent = item,
						})
						corner(badge, 3)
						label(badge, {
							Text = keyName,
							TextSize = 9,
							TextColor3 = Theme.TextDim,
							Size = UDim2.fromScale(1, 1),
							TextXAlignment = Enum.TextXAlignment.Center,
							ZIndex = 53,
						})
					end
					table.insert(Window.SearchMatches, match)
					item.MouseButton1Click:Connect(function()
						Window:OpenResult(match.Index)
					end)
				end
			end
		end

		footerCount.Text = tostring(total) .. " Results"
		queryLbl.Text = query
		escChip.Visible = true
		if not results.Visible then
			popIn(results, 0.97)
		end
		results.Visible = #Window.SearchMatches > 0
		searchModal.Visible = true
		Window:PaintResults()
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		Window:Search(searchBox.Text)
	end)

	searchBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			Window:OpenResult(Window.SearchIndex)
		end
	end)

	searchModal.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			searchBox.Text = ""
		end
	end)

	UserInputService.InputBegan:Connect(function(input)
		if not results.Visible then
			return
		end
		if input.KeyCode == Enum.KeyCode.Down then
			Window.SearchIndex = math.min(Window.SearchIndex + 1, #Window.SearchMatches)
			Window:PaintResults()
		elseif input.KeyCode == Enum.KeyCode.Up then
			Window.SearchIndex = math.max(Window.SearchIndex - 1, 1)
			Window:PaintResults()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			searchBox.Text = ""
		end
	end)

	--// tabs

	function Window:Tab(name, icon)
		local tab = { Name = name, Window = Window, Sections = {}, Count = 0 }
		local index = #Window.Tabs + 1

		tab.Page = new("Frame", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = content,
		})

		local function column(x, w)
			return new("ScrollingFrame", {
				Position = UDim2.new(x, 3, 0, 6),
				Size = UDim2.new(w, -6, 1, -12),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 2,
				ScrollBarImageColor3 = Theme.Stroke,
				ScrollBarImageTransparency = 0.25,
				CanvasSize = UDim2.new(0, 0, 0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ElasticBehavior = Enum.ElasticBehavior.Never,
				Parent = tab.Page,
			})
		end

		tab.Left = column(0, 0.5)
		tab.Right = column(0.5, 0.5)
		list(tab.Left, 10)
		list(tab.Right, 10)

		local button = new("TextButton", {
			Name = name .. "Tab",
			Size = UDim2.fromOffset(36, 36),
			BackgroundColor3 = Theme.Sidebar,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = index,
			Parent = tabHolder,
		})
		corner(button, 7)

		local drawnIcons = { crosshair = true, aim = true, list = true, gear = true }
		local iconObject
		if type(icon) == "string" and not drawnIcons[icon] then
			local iconLbl = label(button, {
				Text = icon,
				TextSize = 15,
				TextColor3 = Theme.TextDim,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			iconObject = {
				SetColor = function(color)
					tween(iconLbl, { TextColor3 = color }, 0.12)
				end,
			}
		else
			iconObject = drawTabIcon(button, index)
		end

		local indicator = new("Frame", {
			Size = UDim2.fromOffset(2, 14),
			Position = UDim2.new(0, 3, 0.5, -7),
			BackgroundColor3 = Theme.Accent,
			BorderSizePixel = 0,
			Visible = false,
			Parent = button,
		})
		corner(indicator, 1)
		registerAccent({ inst = indicator, prop = "BackgroundColor3" })

		button.MouseEnter:Connect(function()
			if Window.ActiveTab ~= tab then
				button.BackgroundTransparency = 0.85
				button.BackgroundColor3 = Theme.Element
			end
		end)
		button.MouseLeave:Connect(function()
			if Window.ActiveTab ~= tab then
				button.BackgroundTransparency = 1
			end
		end)
		button.MouseButton1Click:Connect(function()
			Window:SelectTab(tab)
		end)

		tab.Button = button
		tab.Icon = iconObject
		tab.Indicator = indicator

		--// sections

		function tab:Section(title, side)
			self.Count = self.Count + 1
			side = side or (self.Count % 2 == 1 and "Left" or "Right")
			local parent = side == "Right" and self.Right or self.Left

			local section = { Name = title, Tab = self, Window = Window, Order = 0, VisibleCount = 0 }

			section.Frame = new("Frame", {
				Name = title,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = self.Count,
				Parent = parent,
			})
			list(section.Frame, 3)

			local header = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = 1,
				Parent = section.Frame,
			})
			local chev = label(header, {
				Text = "»",
				TextColor3 = Theme.Accent,
				TextSize = 12,
				Size = UDim2.new(0, 14, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			label(header, {
				Text = title,
				Font = Enum.Font.GothamBold,
				TextSize = 12,
				Position = UDim2.fromOffset(14, 0),
				Size = UDim2.new(1, -14, 1, 0),
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			registerAccent({ inst = chev, prop = "TextColor3" })

			section.Container = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				Parent = section.Frame,
			})
			list(section.Container, 2)
			pad(section.Container, 2, 2, 0, 4)

			local open = true
			local sliding = false
			header.MouseButton1Click:Connect(function()
				if sliding then
					return
				end
				sliding = true
				open = not open
				chev.Text = open and "»" or "›"
				local container = section.Container
				container.ClipsDescendants = true
				if open then
					container.Visible = true
					container.AutomaticSize = Enum.AutomaticSize.Y
					container.Size = UDim2.new(1, 0, 0, 0)
					task.wait()
					local full = container.AbsoluteSize.Y
					container.AutomaticSize = Enum.AutomaticSize.None
					container.Size = UDim2.new(1, 0, 0, 0)
					local tw = TweenService:Create(container, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, full) })
					tw:Play()
					tw.Completed:Wait()
					container.AutomaticSize = Enum.AutomaticSize.Y
					container.Size = UDim2.new(1, 0, 0, 0)
				else
					local full = container.AbsoluteSize.Y
					container.AutomaticSize = Enum.AutomaticSize.None
					container.Size = UDim2.new(1, 0, 0, full)
					local tw = TweenService:Create(container, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, 0) })
					tw:Play()
					tw.Completed:Wait()
					container.Visible = false
					container.AutomaticSize = Enum.AutomaticSize.Y
					container.Size = UDim2.new(1, 0, 0, 0)
				end
				sliding = false
			end)

			table.insert(self.Sections, section)
			table.insert(Window.Sections, section)

			local function rowBase(height, clickable)
				section.Order = section.Order + 1
				local props = {
					Size = UDim2.new(1, 0, 0, height),
					BackgroundTransparency = 1,
					LayoutOrder = section.Order,
					Parent = section.Container,
				}
				if clickable then
					props.Text = ""
					props.AutoButtonColor = false
					return new("TextButton", props)
				end
				return new("Frame", props)
			end

			local function register(name, row, kb)
				if name and row then
					table.insert(Window.Elements, {
						Name = name,
						Row = row,
						Tab = self,
						Section = section,
						Keybind = kb,
					})
				end
			end

			local function buildButton(parent, cfg, layoutOrder)
				local accent = cfg.Accent and true or false
				local plain = cfg.Style == "Text"
				local btn = new("TextButton", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = accent and Theme.Accent or Theme.Element,
					BackgroundTransparency = plain and 1 or 0,
					AutoButtonColor = false,
					Text = cfg.Name or "Button",
					Font = Enum.Font.GothamMedium,
					TextSize = 12,
					TextColor3 = accent and Color3.new(1, 1, 1) or (plain and Theme.TextDim or Theme.Text),
					LayoutOrder = layoutOrder or 1,
					Parent = parent,
				})
				corner(btn, 5)
				if not plain then
					stroke(btn, Theme.Stroke, 1, 0.2)
				end
				local idle = accent and Theme.Accent or (plain and Color3.fromRGB(0, 0, 0) or Theme.Element)
				btn.MouseEnter:Connect(function()
					if plain then
						tween(btn, { TextColor3 = Theme.Text }, 0.1)
					else
						tween(btn, { BackgroundColor3 = idle:Lerp(Color3.new(1, 1, 1), 0.09) }, 0.1)
					end
				end)
				btn.MouseLeave:Connect(function()
					if plain then
						tween(btn, { TextColor3 = Theme.TextDim }, 0.1)
					else
						tween(btn, { BackgroundColor3 = idle }, 0.1)
					end
				end)
				if accent then
					registerAccent({
						inst = btn,
						fn = function(c)
							idle = c
							btn.BackgroundColor3 = c
						end,
					})
				end
				btn.MouseButton1Click:Connect(function()
					if cfg.Callback then
						task.spawn(cfg.Callback)
					end
				end)
				return btn
			end

			--// elements

			function section:Label(cfg)
				if type(cfg) == "string" then
					cfg = { Text = cfg }
				end
				local row = rowBase(18, false)
				local name = label(row, {
					Text = cfg.Name or cfg.Text or "",
					Size = UDim2.new(0.55, 0, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				local value = label(row, {
					Text = tostring(cfg.Value or ""),
					TextColor3 = Theme.TextDim,
					Position = UDim2.new(0.55, 0, 0, 0),
					Size = UDim2.new(0.45, 0, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Right,
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				register(cfg.Name or cfg.Text, row)
				return {
					SetName = function(_, text)
						name.Text = text
					end,
					Set = function(_, text)
						value.Text = text
					end,
				}
			end

			function section:Paragraph(text)
				local row = rowBase(0, false)
				row.AutomaticSize = Enum.AutomaticSize.Y
				label(row, {
					Text = text or "",
					TextColor3 = Theme.TextDim,
					TextSize = 11,
					TextWrapped = true,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
				})
				register(text, row)
			end

			function section:Toggle(cfg)
				local row = rowBase(20, true)
				hoverRow(row)

				local box = new("Frame", {
					Size = UDim2.fromOffset(13, 13),
					Position = UDim2.new(0, 0, 0.5, -6.5),
					BackgroundColor3 = Theme.Element,
					BorderSizePixel = 0,
					ZIndex = 2,
					Parent = row,
				})
				corner(box, 3)
				local boxStroke = stroke(box, Theme.Stroke, 1)
				-- the check always shows, like the reference: grey box = off, purple box = on
				local check = checkmark(box, true)

				local nameLbl = label(row, {
					Text = cfg.Name or "Toggle",
					Position = UDim2.fromOffset(20, 0),
					Size = UDim2.new(1, (cfg.Keybind and -46 or -20) - (cfg.Swatch and 26 or 0), 1, 0),
					TextColor3 = cfg.Color or Theme.Text,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 2,
				})

				-- small colour preview at the right of the row (see "Draw Field Of View")
				if cfg.Swatch then
					local swatch = new("Frame", {
						Size = UDim2.fromOffset(22, 10),
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, 0, 0.5, 0),
						BackgroundTransparency = 1,
						ZIndex = 2,
						Parent = row,
					})
					local main = new("Frame", {
						Size = UDim2.fromOffset(13, 10),
						BackgroundColor3 = cfg.Swatch,
						BorderSizePixel = 0,
						Parent = swatch,
					})
					corner(main, 2)
					local light = new("Frame", {
						Size = UDim2.fromOffset(7, 10),
						Position = UDim2.fromOffset(15, 0),
						BackgroundColor3 = cfg.Swatch:Lerp(Color3.new(1, 1, 1), 0.3),
						BorderSizePixel = 0,
						Parent = swatch,
					})
					corner(light, 2)
					cfg.SwatchFrame = swatch
					cfg.SwatchSet = function(c)
						main.BackgroundColor3 = c
						light.BackgroundColor3 = c:Lerp(Color3.new(1, 1, 1), 0.3)
					end
				end

				local state = cfg.Default and true or false
				local toggle = {}
				local kb

				registerAccent({
					inst = box,
					fn = function(c)
						if state then
							box.BackgroundColor3 = c
						end
					end,
				})

				function toggle:Set(value, silent)
					state = value and true or false
					tween(box, { BackgroundColor3 = state and Theme.Accent or Theme.Element }, 0.12)
					boxStroke.Transparency = state and 1 or 0
					check.Visible = true
					bounce(box, state and 0.6 or 0.85, 0.2)
					if cfg.Flag then
						Library.Flags[cfg.Flag] = state
					end
					if not state and cfg.OnKeybind then
						cfg.OnKeybind(false)
					end
					if kb then
						kb.Held = false
					end
					Library:RefreshKeybindLists()
					if not silent and cfg.Callback then
						task.spawn(cfg.Callback, state)
					end
				end

				function toggle:Get()
					return state
				end

				row.MouseButton1Click:Connect(function()
					toggle:Set(not state)
				end)

				if cfg.Keybind then
					kb = Library:CreateKeybind({
						Name = cfg.Name,
						Mode = cfg.Mode or "Toggle",
						ShowInList = cfg.ShowInList,
						-- purple in the keybind list only while the key itself is triggered
						Active = function()
							return kb and kb.Held or false
						end,
						Callback = function()
							if not state then
								return
							end
							if kb.Mode == "Hold" then
								kb.Held = true
								if cfg.OnKeybind then
									cfg.OnKeybind(true)
								end
							else
								kb.Held = not kb.Held
								if cfg.OnKeybind then
									cfg.OnKeybind(kb.Held)
								end
							end
							Library:RefreshKeybindLists()
						end,
						OnRelease = function()
							if kb.Mode == "Hold" then
								kb.Held = false
								if cfg.OnKeybind then
									cfg.OnKeybind(false)
								end
								Library:RefreshKeybindLists()
							end
						end,
					})
					kb:SetInput(cfg.Keybind)
					Library:AttachKeybind(row, kb)
				end

				row.MouseButton2Click:Connect(function()
					if kb then
						openKeyMenu(row, kb)
					end
				end)

				toggle:Set(state, true)
				register(cfg.Name, row, kb)
				return toggle
			end

			function section:Slider(cfg)
				local min = cfg.Min or 0
				local max = cfg.Max or 100
				local decimals = cfg.Decimals or 0
				local step = cfg.Step or (10 ^ -decimals)
				local suffix = cfg.Suffix or ""

				local row = rowBase(32, false)
				label(row, {
					Text = cfg.Name or "Slider",
					Size = UDim2.new(0.68, 0, 0, 16),
					TextColor3 = cfg.Color or Theme.Text,
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				local valueBox = new("TextBox", {
					BackgroundTransparency = 1,
					Position = UDim2.new(0.68, 0, 0, 0),
					Size = UDim2.new(0.32, 0, 0, 16),
					Font = Enum.Font.Gotham,
					Text = "",
					TextColor3 = Theme.TextDim,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					ClearTextOnFocus = false,
					Parent = row,
				})

				local track = new("Frame", {
					Size = UDim2.new(1, 0, 0, 4),
					Position = UDim2.fromOffset(0, 22),
					BackgroundColor3 = Theme.Track,
					BorderSizePixel = 0,
					Parent = row,
				})
				corner(track, 2)
				local fill = new("Frame", {
					Size = UDim2.new(0, 0, 1, 0),
					BackgroundColor3 = Theme.Accent,
					BorderSizePixel = 0,
					Parent = track,
				})
				corner(fill, 2)
				local knob = new("Frame", {
					Size = UDim2.fromOffset(10, 10),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, 0, 0.5, 0),
					BackgroundColor3 = Color3.fromRGB(245, 245, 250),
					BorderSizePixel = 0,
					Parent = track,
				})
				corner(knob, 5)

				registerAccent({ inst = fill, prop = "BackgroundColor3" })

				local value = math.clamp(cfg.Default or min, min, max)
				local slider = {}

				local function format(v)
					if decimals > 0 then
						return string.format("%." .. tostring(decimals) .. "f", v) .. suffix
					end
					return tostring(math.floor(v + 0.5)) .. suffix
				end

				local function apply(v, silent)
					value = math.clamp(v, min, max)
					local alpha = (value - min) / math.max(max - min, 1e-6)
					fill.Size = UDim2.new(alpha, 0, 1, 0)
					knob.Position = UDim2.new(alpha, 0, 0.5, 0)
					valueBox.Text = format(value)
					if cfg.Flag then
						Library.Flags[cfg.Flag] = value
					end
					if not silent and cfg.Callback then
						task.spawn(cfg.Callback, value)
					end
				end

				local function fromInput(input)
					local rel = (input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
					rel = math.clamp(rel, 0, 1)
					local raw = min + (max - min) * rel
					raw = math.floor(raw / step + 0.5) * step
					apply(raw)
				end

				local knobScale = new("UIScale", { Scale = 1, Parent = knob })
				hoverRow(row)

				local hit = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 16),
					Position = UDim2.fromOffset(0, 16),
					BackgroundTransparency = 1,
					Text = "",
					Parent = row,
				})

				local dragging = false
				hit.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = true
						tween(knobScale, { Scale = 1.4 }, 0.12)
						fromInput(input)
					end
				end)
				UserInputService.InputChanged:Connect(function(input)
					if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
						fromInput(input)
					end
				end)
				UserInputService.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = false
						tween(knobScale, { Scale = 1 }, 0.15)
					end
				end)

				valueBox.FocusLost:Connect(function()
					local raw = tonumber((string.gsub(valueBox.Text, "[^%d%.%-]", "")))
					if raw then
						apply(raw)
					else
						apply(value, true)
					end
				end)

				function slider:Set(v, silent)
					apply(v, silent)
				end

				function slider:Get()
					return value
				end

				apply(value, true)
				register(cfg.Name, row)
				return slider
			end

			local function createDropdown(cfg, multi)
				local values = cfg.Values or {}
				-- label on its own line, field under it (reference image)
				local row = rowBase(42, true)
				label(row, {
					Text = cfg.Name or "Dropdown",
					Size = UDim2.new(1, 0, 0, 16),
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				local field = new("Frame", {
					Position = UDim2.fromOffset(0, 20),
					Size = UDim2.new(1, 0, 0, 20),
					BackgroundColor3 = Theme.Field,
					BorderSizePixel = 0,
					ZIndex = 1,
					Parent = row,
				})
				corner(field, 4)
				local glowStroke = stroke(field, Theme.Stroke, 1, 0.35)
				local valueLbl = label(field, {
					Text = "",
					Position = UDim2.fromOffset(8, 0),
					Size = UDim2.new(1, -30, 1, 0),
					TextColor3 = Theme.TextDim,
					TextSize = 12,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 2,
				})
				local chev = chevronPair(field, Theme.TextDim)
				chev.AnchorPoint = Vector2.new(1, 0.5)
				chev.Position = UDim2.new(1, -10, 0.5, 0)
				chev.ZIndex = 2

				local current = cfg.Default or values[1]
				local selected = {}
				if multi then
					if type(cfg.Default) == "table" then
						for _, v in next, cfg.Default do
							selected[v] = true
						end
					elseif cfg.Default ~= nil then
						selected[cfg.Default] = true
					end
				end

				local function selectedValues()
					local out = {}
					for _, v in next, values do
						if selected[v] then
							table.insert(out, v)
						end
					end
					return out
				end

				local function valueText()
					if multi then
						local out = selectedValues()
						if #out == 0 then
							return "None"
						end
						return table.concat(out, ", ")
					end
					return tostring(current or "None")
				end

				local function fire()
					valueLbl.Text = valueText()
					if cfg.Flag then
						Library.Flags[cfg.Flag] = multi and selectedValues() or current
					end
					if cfg.Callback then
						task.spawn(cfg.Callback, multi and selectedValues() or current)
					end
				end

				local function open()
					if activePopupRow == row then
						closePopup()
						return
					end
					closePopup()
					glowStroke.Color = Theme.Accent
					tween(glowStroke, { Transparency = 0 }, 0.12)

					local itemHeight = 20
					local height = math.min(#values * (itemHeight + 2) + 8, 170)
					local x, y = field.AbsolutePosition.X, field.AbsolutePosition.Y + field.AbsoluteSize.Y + 2
					if y + height > (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 1080) - 8 then
						y = field.AbsolutePosition.Y - height - 2
					end
					x, y = clampToScreen(x, y, field.AbsoluteSize.X, height)

					local popup = new("Frame", {
						Name = "Dropdown",
						Position = UDim2.fromOffset(x, y),
						Size = UDim2.fromOffset(field.AbsoluteSize.X, height),
						BackgroundColor3 = Theme.Popup,
						BorderSizePixel = 0,
						ClipsDescendants = true,
						ZIndex = 300,
						Parent = gui,
					})
					corner(popup, 6)
					popup.Destroying:Connect(function()
						glowStroke.Color = Theme.Stroke
						glowStroke.Transparency = 0.35
					end)
					stroke(popup, Theme.Stroke, 1, 0.1)
					popIn(popup, 0.97)
					pad(popup, 4, 4, 4, 4)

					local scroll = new("ScrollingFrame", {
						Size = UDim2.new(1, 0, 1, 0),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ScrollBarThickness = 2,
						ScrollBarImageColor3 = Theme.Stroke,
						CanvasSize = UDim2.new(0, 0, 0, 0),
						AutomaticCanvasSize = Enum.AutomaticSize.Y,
						ScrollingDirection = Enum.ScrollingDirection.Y,
						ZIndex = 301,
						Parent = popup,
					})
					list(scroll, 2)

					for i, v in next, values do
						local isSelected = multi and selected[v] or (not multi and v == current)
						local item = new("TextButton", {
							Size = UDim2.new(1, 0, 0, itemHeight),
							BackgroundColor3 = Theme.Element,
							BackgroundTransparency = 1,
							AutoButtonColor = false,
							Text = "",
							LayoutOrder = i,
							ZIndex = 302,
							Parent = scroll,
						})
						corner(item, 4)
						local itemLbl = label(item, {
							Text = tostring(v),
							Position = UDim2.fromOffset(6, 0),
							Size = UDim2.new(1, -24, 1, 0),
							TextColor3 = isSelected and Theme.Accent or Theme.TextDim,
							TextSize = 12,
							TextTruncate = Enum.TextTruncate.AtEnd,
							ZIndex = 303,
						})
						registerAccent({
							inst = itemLbl,
							fn = function(c)
								if multi and selected[v] or (not multi and v == current) then
									itemLbl.TextColor3 = c
								end
							end,
						})
						local check
						if isSelected then
							local holder = new("Frame", {
								Size = UDim2.fromOffset(10, 10),
								AnchorPoint = Vector2.new(1, 0.5),
								Position = UDim2.new(1, -4, 0.5, 0),
								BackgroundTransparency = 1,
								Parent = item,
							})
							check = checkmark(holder, true)
						end

						item.MouseEnter:Connect(function()
							tween(item, { BackgroundTransparency = 0.4 }, 0.1)
						end)
						item.MouseLeave:Connect(function()
							tween(item, { BackgroundTransparency = 1 }, 0.1)
						end)
						item.MouseButton1Click:Connect(function()
							if multi then
								selected[v] = not selected[v] or nil
								itemLbl.TextColor3 = selected[v] and Theme.Accent or Theme.TextDim
								if selected[v] and not check then
									local holder = new("Frame", {
										Size = UDim2.fromOffset(10, 10),
										AnchorPoint = Vector2.new(1, 0.5),
										Position = UDim2.new(1, -4, 0.5, 0),
										BackgroundTransparency = 1,
										Parent = item,
									})
									check = checkmark(holder, true)
								elseif not selected[v] and check then
									check.Parent:Destroy()
									check = nil
								end
							else
								current = v
								closePopup()
							end
							fire()
						end)
					end

					trackPopup(popup, row)
				end

				row.MouseButton1Click:Connect(open)

				local dropdown = {}
				function dropdown:Set(v)
					if multi then
						selected = {}
						if type(v) == "table" then
							for _, item in next, v do
								selected[item] = true
							end
						end
					else
						current = v
					end
					fire()
				end
				function dropdown:Get()
					return multi and selectedValues() or current
				end
				function dropdown:Open()
					open()
				end
				function dropdown:Close()
					closePopup()
				end

				valueLbl.Text = valueText()
				if cfg.Flag then
					Library.Flags[cfg.Flag] = multi and selectedValues() or current
				end
				register(cfg.Name, row)
				return dropdown
			end

			function section:Dropdown(cfg)
				return createDropdown(cfg, false)
			end

			-- values shown as a plain list with checks on the right, like the reference
			function section:MultiDropdown(cfg)
				local values = cfg.Values or {}
				local selected = {}
				if type(cfg.Default) == "table" then
					for _, v in next, cfg.Default do
						selected[v] = true
					end
				elseif cfg.Default ~= nil then
					selected[cfg.Default] = true
				end

				local row = rowBase(18 + #values * 16, false)
				label(row, {
					Text = cfg.Name or "Multi Dropdown",
					Size = UDim2.new(1, 0, 0, 16),
					TextTruncate = Enum.TextTruncate.AtEnd,
				})

				local holder = new("Frame", {
					Position = UDim2.fromOffset(0, 18),
					Size = UDim2.new(1, 0, 0, #values * 16),
					BackgroundTransparency = 1,
					Parent = row,
				})
				list(holder, 0)

				local dropdown = {}

				local function valuesOut()
					local out = {}
					for _, v in next, values do
						if selected[v] then
							table.insert(out, v)
						end
					end
					return out
				end

				local function fire()
					if cfg.Flag then
						Library.Flags[cfg.Flag] = valuesOut()
					end
					if cfg.Callback then
						task.spawn(cfg.Callback, valuesOut())
					end
				end

				local entries = {}
				for i, v in next, values do
					local item = new("TextButton", {
						Size = UDim2.new(1, 0, 0, 16),
						BackgroundTransparency = 1,
						AutoButtonColor = false,
						Text = "",
						LayoutOrder = i,
						Parent = holder,
					})
					local itemLbl = label(item, {
						Text = tostring(v),
						Size = UDim2.new(1, -16, 1, 0),
						TextSize = 12,
						TextColor3 = selected[v] and Theme.Accent or Theme.TextDim,
						TextTruncate = Enum.TextTruncate.AtEnd,
					})
					local mark = new("Frame", {
						Size = UDim2.fromOffset(10, 10),
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, 0, 0.5, 0),
						BackgroundTransparency = 1,
						Visible = selected[v] and true or false,
						Parent = item,
					})
					checkmark(mark, true)
					entries[v] = { Label = itemLbl, Mark = mark }
					item.MouseButton1Click:Connect(function()
						selected[v] = not selected[v] or nil
						itemLbl.TextColor3 = selected[v] and Theme.Accent or Theme.TextDim
						mark.Visible = selected[v] and true or false
						fire()
					end)
				end

				function dropdown:Get()
					return valuesOut()
				end

				function dropdown:Set(v)
					selected = {}
					if type(v) == "table" then
						for _, item in next, v do
							selected[item] = true
						end
					end
					for value, entry in next, entries do
						entry.Label.TextColor3 = selected[value] and Theme.Accent or Theme.TextDim
						entry.Mark.Visible = selected[value] and true or false
					end
					fire()
				end

				if cfg.Flag then
					Library.Flags[cfg.Flag] = valuesOut()
				end
				register(cfg.Name, row)
				return dropdown
			end

			function section:Button(cfg)
				local row = rowBase(cfg.Height or 24, false)
				local btn = buildButton(row, cfg)
				btn.Size = UDim2.fromScale(1, 1)
				register(cfg.Name, row)
				return btn
			end

			function section:Buttons(cfgList)
				local row = rowBase(cfgList.Height or 24, false)
				row.BackgroundTransparency = 1
				local layout = Instance.new("UIListLayout")
				layout.FillDirection = Enum.FillDirection.Horizontal
				layout.Padding = UDim.new(0, 6)
				layout.SortOrder = Enum.SortOrder.LayoutOrder
				layout.Parent = row

				local count = #cfgList
				for i, cfg in next, cfgList do
					local holder = new("Frame", {
						Size = UDim2.new(1 / count, -(6 * (count - 1) / count), 1, 0),
						BackgroundTransparency = 1,
						LayoutOrder = i,
						Parent = row,
					})
					buildButton(holder, cfg, i)
					register(cfg.Name, holder)
				end
				return row
			end

			function section:Textbox(cfg)
				local hasName = cfg.Name ~= nil
				local row = rowBase(hasName and 42 or 24, false)
				if hasName then
					label(row, {
						Text = cfg.Name,
						Size = UDim2.new(1, 0, 0, 16),
						TextTruncate = Enum.TextTruncate.AtEnd,
					})
				end
				local field = new("Frame", {
					Position = UDim2.fromOffset(0, hasName and 20 or 0),
					Size = UDim2.new(1, 0, 0, 20),
					BackgroundColor3 = Theme.Field,
					BorderSizePixel = 0,
					Parent = row,
				})
				corner(field, 5)
				local fieldStroke = stroke(field, Theme.Stroke, 1, 0.35)
				local box = new("TextBox", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(7, 0),
					Size = UDim2.new(1, -14, 1, 0),
					Font = Enum.Font.Gotham,
					Text = cfg.Default and tostring(cfg.Default) or "",
					PlaceholderText = cfg.Placeholder or "Enter...",
					PlaceholderColor3 = Theme.TextDim,
					TextColor3 = Theme.TextDim,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					ClearTextOnFocus = false,
					Parent = field,
				})
				box.Focused:Connect(function()
					box.TextColor3 = Theme.Text
					fieldStroke.Color = Theme.Accent
					fieldStroke.Transparency = 0.2
				end)
				box.FocusLost:Connect(function()
					box.TextColor3 = Theme.TextDim
					fieldStroke.Color = Theme.Stroke
					fieldStroke.Transparency = 0.35
					if cfg.Flag then
						Library.Flags[cfg.Flag] = box.Text
					end
					if cfg.Callback then
						task.spawn(cfg.Callback, box.Text)
					end
				end)
				register(cfg.Name, row)
				return box
			end

			function section:Keybind(cfg)
				local row = rowBase(22, true)
				hoverRow(row)
				label(row, {
					Text = cfg.Name or "Keybind",
					Size = UDim2.new(1, -92, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 2,
				})

				local kb = Library:CreateKeybind({
					Name = cfg.Name or "Keybind",
					Mode = cfg.Mode or "Toggle",
					ShowInList = cfg.ShowInList,
					Callback = cfg.Callback,
					OnRelease = cfg.OnRelease,
				})
				if cfg.Default ~= nil then
					kb:SetInput(cfg.Default)
				end
				Library:AttachKeybind(row, kb, { Gear = true, Flag = cfg.Flag })

				row.MouseButton2Click:Connect(function()
					openKeyMenu(row, kb)
				end)

				register(cfg.Name, row, kb)
				return kb
			end

			function section:Colorpicker(cfg)
				local color = cfg.Default or Color3.fromRGB(124, 92, 250)
				local alpha = 1
				local hue, sat, val = color:ToHSV()

				local row = rowBase(20, true)
				label(row, {
					Text = cfg.Name or "Color",
					Size = UDim2.new(1, -20, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				local swatch = new("Frame", {
					Size = UDim2.fromOffset(24, 12),
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					BackgroundTransparency = 1,
					Parent = row,
				})
				local swMain = new("Frame", {
					Size = UDim2.fromOffset(14, 12),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Parent = swatch,
				})
				corner(swMain, 2)
				local swLight = new("Frame", {
					Size = UDim2.fromOffset(8, 12),
					Position = UDim2.fromOffset(16, 0),
					BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3),
					BorderSizePixel = 0,
					Parent = swatch,
				})
				corner(swLight, 2)

				local picker = {}

				local function fire()
					swMain.BackgroundColor3 = color
					swLight.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3)
					if cfg.Flag then
						Library.Flags[cfg.Flag] = color
					end
					if cfg.Callback then
						task.spawn(cfg.Callback, color, alpha)
					end
				end

				local function open()
					if activePopupRow == row then
						closePopup()
						return
					end
					closePopup()

					local width, height = 172, 208
					local x, y = row.AbsolutePosition.X + row.AbsoluteSize.X - width, row.AbsolutePosition.Y + row.AbsoluteSize.Y + 4
					x, y = clampToScreen(x, y, width, height)

					local popup = new("Frame", {
						Name = "Colorpicker",
						Position = UDim2.fromOffset(x, y),
						Size = UDim2.fromOffset(width, height),
						BackgroundColor3 = Theme.Popup,
						BorderSizePixel = 0,
						ClipsDescendants = true,
						ZIndex = 300,
						Parent = gui,
					})
					corner(popup, 6)
					stroke(popup, Theme.Stroke, 1, 0.1)
					popIn(popup, 0.97)

					label(popup, {
						Text = cfg.Name or "Color",
						TextSize = 12,
						Position = UDim2.fromOffset(10, 6),
						Size = UDim2.new(1, -20, 0, 16),
						ZIndex = 301,
						TextTruncate = Enum.TextTruncate.AtEnd,
					})

					local sv = new("Frame", {
						Position = UDim2.fromOffset(10, 28),
						Size = UDim2.fromOffset(116, 88),
						BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
						BorderSizePixel = 0,
						ClipsDescendants = true,
						ZIndex = 301,
						Parent = popup,
					})
					corner(sv, 4)
					local whiteLayer = new("Frame", {
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
						ZIndex = 302,
						Parent = sv,
					})
					local wg = Instance.new("UIGradient")
					wg.Color = ColorSequence.new(Color3.new(1, 1, 1))
					wg.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(1, 1),
					})
					wg.Parent = whiteLayer

					local blackLayer = new("Frame", {
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = Color3.new(0, 0, 0),
						BorderSizePixel = 0,
						ZIndex = 303,
						Parent = sv,
					})
					local bg = Instance.new("UIGradient")
					bg.Rotation = 90
					bg.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(1, 0),
					})
					bg.Parent = blackLayer

					local svKnob = new("Frame", {
						Size = UDim2.fromOffset(10, 10),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						ZIndex = 304,
						Parent = sv,
					})
					corner(svKnob, 5)
					stroke(svKnob, Color3.new(1, 1, 1), 1.5)

					local hueBar = new("Frame", {
						Position = UDim2.fromOffset(132, 28),
						Size = UDim2.fromOffset(10, 88),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
						ZIndex = 301,
						Parent = popup,
					})
					corner(hueBar, 3)
					local hg = Instance.new("UIGradient")
					hg.Rotation = 90
					hg.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
						ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17, 1, 1)),
						ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 1, 1)),
						ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 1, 1)),
						ColorSequenceKeypoint.new(0.67, Color3.fromHSV(0.67, 1, 1)),
						ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
					})
					hg.Parent = hueBar

					local hueKnob = new("Frame", {
						Size = UDim2.new(1, 3, 0, 2),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
						ZIndex = 302,
						Parent = hueBar,
					})

					-- alpha runs along the bottom of the square, like the reference
					local alphaBar = new("Frame", {
						Position = UDim2.fromOffset(10, 120),
						Size = UDim2.fromOffset(116, 8),
						BackgroundColor3 = color,
						BorderSizePixel = 0,
						ZIndex = 301,
						Parent = popup,
					})
					corner(alphaBar, 2)
					local ag = Instance.new("UIGradient")
					ag.Color = ColorSequence.new(Color3.new(1, 1, 1))
					ag.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(1, 1),
					})
					ag.Parent = alphaBar

					local alphaKnob = new("Frame", {
						Size = UDim2.new(0, 2, 1, 3),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(1, 0, 0.5, 0),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
						ZIndex = 302,
						Parent = alphaBar,
					})

					local hexField = new("Frame", {
						Position = UDim2.fromOffset(10, 136),
						Size = UDim2.fromOffset(92, 20),
						BackgroundColor3 = Theme.Field,
						BorderSizePixel = 0,
						ZIndex = 301,
						Parent = popup,
					})
					corner(hexField, 4)
					stroke(hexField, Theme.Stroke, 1, 0.3)
					label(hexField, {
						Text = "HEX",
						TextSize = 9,
						TextColor3 = Theme.TextDim,
						Position = UDim2.fromOffset(6, 0),
						Size = UDim2.fromOffset(20, 20),
						ZIndex = 302,
					})
					local hexBox = new("TextBox", {
						BackgroundTransparency = 1,
						Size = UDim2.new(1, -30, 1, 0),
						Position = UDim2.fromOffset(24, 0),
						Font = Enum.Font.Gotham,
						TextSize = 11,
						Text = "",
						TextColor3 = Theme.Text,
						TextXAlignment = Enum.TextXAlignment.Left,
						ClearTextOnFocus = false,
						ZIndex = 302,
						Parent = hexField,
					})

					local alphaLbl = label(popup, {
						Text = "A 100%",
						Position = UDim2.fromOffset(108, 136),
						Size = UDim2.new(1, -116, 0, 20),
						TextSize = 10,
						TextColor3 = Theme.TextDim,
						TextXAlignment = Enum.TextXAlignment.Right,
						ZIndex = 301,
					})

					local rgbLbl = label(popup, {
						Text = "",
						Position = UDim2.fromOffset(10, 162),
						Size = UDim2.new(1, -20, 0, 14),
						TextSize = 10,
						TextColor3 = Theme.TextDim,
						ZIndex = 301,
					})

					local rainbowBtn, fadingBtn
					local rainbowOn, fadingOn = false, false
					local rainbowConn, fadingConn

					local function styleToggle(btn, on)
						btn.TextColor3 = on and Theme.Accent or Theme.TextDim
					end

					rainbowBtn = new("TextButton", {
						Position = UDim2.fromOffset(4, 182),
						Size = UDim2.fromOffset(76, 20),
						BackgroundTransparency = 1,
						AutoButtonColor = false,
						Text = "Rainbow",
						Font = Enum.Font.Gotham,
						TextSize = 10,
						TextColor3 = Theme.TextDim,
						ZIndex = 301,
						Parent = popup,
					})
					fadingBtn = new("TextButton", {
						Position = UDim2.fromOffset(84, 182),
						Size = UDim2.fromOffset(76, 20),
						BackgroundTransparency = 1,
						AutoButtonColor = false,
						Text = "Fading",
						Font = Enum.Font.Gotham,
						TextSize = 10,
						TextColor3 = Theme.TextDim,
						ZIndex = 301,
						Parent = popup,
					})

					local function refresh(silent)
						color = Color3.fromHSV(hue, sat, val)
						sv.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
						svKnob.Position = UDim2.fromScale(sat, 1 - val)
						hueKnob.Position = UDim2.new(0.5, 0, hue, 0)
						alphaKnob.Position = UDim2.new(1 - alpha, 0, 0.5, 0)
						alphaBar.BackgroundColor3 = color
						hexBox.Text = string.format(
							"#%02X%02X%02X",
							math.floor(color.R * 255 + 0.5),
							math.floor(color.G * 255 + 0.5),
							math.floor(color.B * 255 + 0.5)
						)
						alphaLbl.Text = string.format("A %d%%", math.floor(alpha * 100 + 0.5))
						rgbLbl.Text = string.format(
							"RGB %d, %d, %d",
							math.floor(color.R * 255 + 0.5),
							math.floor(color.G * 255 + 0.5),
							math.floor(color.B * 255 + 0.5)
						)
						if not silent then
							fire()
						end
					end

					local function dragArea(area, handler)
						local dragging = false
						area.InputBegan:Connect(function(input)
							if input.UserInputType == Enum.UserInputType.MouseButton1 then
								dragging = true
								handler(input)
							end
						end)
						UserInputService.InputChanged:Connect(function(input)
							if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
								handler(input)
							end
						end)
						UserInputService.InputEnded:Connect(function(input)
							if input.UserInputType == Enum.UserInputType.MouseButton1 then
								dragging = false
							end
						end)
					end

					dragArea(sv, function(input)
						sat = math.clamp((input.Position.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
						val = 1 - math.clamp((input.Position.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
						refresh()
					end)
					dragArea(hueBar, function(input)
						hue = math.clamp((input.Position.Y - hueBar.AbsolutePosition.Y) / math.max(hueBar.AbsoluteSize.Y, 1), 0, 1)
						refresh()
					end)
					dragArea(alphaBar, function(input)
						alpha = 1 - math.clamp((input.Position.X - alphaBar.AbsolutePosition.X) / math.max(alphaBar.AbsoluteSize.X, 1), 0, 1)
						refresh()
					end)

					hexBox.FocusLost:Connect(function()
						local hex = string.gsub(hexBox.Text, "#", "")
						local num = tonumber(hex, 16)
						if num and #hex == 6 then
							color = Color3.fromRGB(math.floor(num / 65536), math.floor(num / 256) % 256, num % 256)
							hue, sat, val = color:ToHSV()
							refresh()
						else
							refresh(true)
						end
					end)

					rainbowBtn.MouseButton1Click:Connect(function()
						rainbowOn = not rainbowOn
						styleToggle(rainbowBtn, rainbowOn)
						if rainbowConn then
							rainbowConn:Disconnect()
							rainbowConn = nil
						end
						if rainbowOn then
							rainbowConn = RunService.Heartbeat:Connect(function(dt)
								hue = (hue + dt * 0.15) % 1
								refresh()
							end)
						end
					end)

					fadingBtn.MouseButton1Click:Connect(function()
						fadingOn = not fadingOn
						styleToggle(fadingBtn, fadingOn)
						if fadingConn then
							fadingConn:Disconnect()
							fadingConn = nil
						end
						if fadingOn then
							fadingConn = RunService.Heartbeat:Connect(function(dt)
								alpha = (math.sin(os.clock() * 2) + 1) / 2
								refresh()
							end)
						end
					end)

					popup.Destroying:Connect(function()
						if rainbowConn then
							rainbowConn:Disconnect()
						end
						if fadingConn then
							fadingConn:Disconnect()
						end
					end)

					refresh(true)
					trackPopup(popup, row)
				end

				row.MouseButton1Click:Connect(open)

				function picker:Set(newColor, newAlpha)
					color = newColor or color
					alpha = newAlpha or alpha
					hue, sat, val = color:ToHSV()
					fire()
				end

				function picker:Get()
					return color, alpha
				end

				register(cfg.Name, row)
				return picker
			end

			return section
		end

		table.insert(Window.Tabs, tab)
		if #Window.Tabs == 1 then
			Window:SelectTab(tab)
		end
		return tab
	end

	--// watermark

	function Window:Watermark(config)
		config = config or {}

		local bar = new("Frame", {
			Name = "Watermark",
			Position = UDim2.fromOffset(16, 48),
			Size = UDim2.new(0, 0, 0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Color3.fromRGB(15, 15, 18),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = 450,
			Parent = gui,
		})
		corner(bar, 6)
		stroke(bar, Theme.Stroke, 1, 0.45)

		-- soft shadow behind the bar: bigger than the bar and centred on it
		local shadow = new("Frame", {
			Name = "Shadow",
			BackgroundColor3 = Color3.fromRGB(20, 20, 24),
			BackgroundTransparency = 0.7,
			BorderSizePixel = 0,
			ZIndex = 448,
			Parent = gui,
		})
		corner(shadow, 10)
		local shadowOuter = new("Frame", {
			Name = "ShadowOuter",
			BackgroundColor3 = Color3.fromRGB(20, 20, 24),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			ZIndex = 447,
			Parent = gui,
		})
		corner(shadowOuter, 14)
		local function syncShadow()
			local scale = Library.Scale or 1
			local pos, size = bar.AbsolutePosition, bar.AbsoluteSize
			shadow.Size = UDim2.fromOffset(size.X / scale + 14, size.Y / scale + 14)
			shadow.Position = UDim2.fromOffset(pos.X / scale - 7, pos.Y / scale - 7)
			shadowOuter.Size = UDim2.fromOffset(size.X / scale + 30, size.Y / scale + 30)
			shadowOuter.Position = UDim2.fromOffset(pos.X / scale - 15, pos.Y / scale - 15)
		end
		task.defer(syncShadow)

		local row = new("Frame", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			ZIndex = 451,
			Parent = bar,
		})
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = row
		pad(row, 10, 10, 0, 0)

		local logo = new("Frame", {
			Size = UDim2.fromOffset(10, 12),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			ZIndex = 451,
			Parent = row,
		})
		local logoA = new("Frame", {
			Size = UDim2.fromOffset(2, 10),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.3, 0.5),
			Rotation = 18,
			BackgroundColor3 = Theme.Accent,
			BorderSizePixel = 0,
			ZIndex = 452,
			Parent = logo,
		})
		local logoB = new("Frame", {
			Size = UDim2.fromOffset(2, 7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.68, 0.5),
			Rotation = -18,
			BackgroundColor3 = Theme.Accent,
			BorderSizePixel = 0,
			ZIndex = 452,
			Parent = logo,
		})
		corner(logoA, 1)
		corner(logoB, 1)
		registerAccent({ inst = logoA, prop = "BackgroundColor3" })
		registerAccent({ inst = logoB, prop = "BackgroundColor3" })

		label(row, {
			Text = config.Title or Window.Title,
			TextSize = 11,
			Font = Enum.Font.GothamMedium,
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 2,
			ZIndex = 452,
		})

		local order = 3
		local function addStat()
			local dot = new("Frame", {
				Size = UDim2.fromOffset(3, 3),
				BackgroundColor3 = Theme.Accent,
				BorderSizePixel = 0,
				LayoutOrder = order,
				ZIndex = 452,
				Parent = row,
			})
			corner(dot, 2)
			order = order + 1
			local lbl = label(row, {
				Text = "-",
				TextSize = 11,
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = order,
				ZIndex = 452,
			})
			order = order + 1
			return lbl
		end

		local fpsLbl, pingLbl, timeLbl
		if config.FPS ~= false then
			fpsLbl = addStat()
		end
		if config.Ping ~= false then
			pingLbl = addStat()
		end
		if config.Clock ~= false then
			timeLbl = addStat()
		end

		local frames = 0
		local conn = RunService.RenderStepped:Connect(function()
			frames = frames + 1
		end)

		task.spawn(function()
			local stats = game:GetService("Stats")
			while bar.Parent do
				local fps = math.floor(frames * 2 + 0.5)
				frames = 0
				local ping = 0
				pcall(function()
					ping = math.floor(stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
				end)
				if fpsLbl then
					fpsLbl.Text = tostring(fps) .. " FPS"
				end
				if pingLbl then
					pingLbl.Text = tostring(ping) .. " MS"
				end
				if timeLbl then
					timeLbl.Text = os.date("%H:%M:%S")
				end
				syncShadow()
				task.wait(0.5)
			end
			conn:Disconnect()
		end)

		Library.NotifyOffset = 66
		if notifyHolder and notifyHolder.Parent then
			notifyHolder.Position = UDim2.fromOffset(14, 14 + Library.NotifyOffset)
		end

		return bar
	end

	--// keybind list

	function Window:KeybindList(config)
		config = config or {}

		local side = config.Side or "Left"
		local anchorX = side == "Right" and 1 or 0
		local xOffset = side == "Right" and -16 or 16
		-- no Y given: sit on the bottom of the screen, like the reference image
		local anchor = Vector2.new(anchorX, config.Y and 0 or 1)
		local position = config.Y and UDim2.new(anchorX, xOffset, 0, config.Y) or UDim2.new(anchorX, xOffset, 1, -16)

		local panel = new("Frame", {
			Name = "KeybindList",
			AnchorPoint = anchor,
			Position = position,
			Size = UDim2.fromOffset(config.Width or 178, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Color3.fromRGB(19, 19, 23),
			BackgroundTransparency = config.Transparency or 0.3,
			BorderSizePixel = 0,
			ZIndex = 400,
			Parent = gui,
		})
		corner(panel, 6)
		stroke(panel, Theme.Stroke, 1, 0.25)
		pad(panel, 0, 0, 0, 6)

		-- shadow behind the panel, bigger than the panel and centred on it
		local panelShadow = new("Frame", {
			Name = "KeybindShadow",
			BackgroundColor3 = Color3.fromRGB(20, 20, 24),
			BackgroundTransparency = 0.72,
			BorderSizePixel = 0,
			ZIndex = 398,
			Parent = gui,
		})
		corner(panelShadow, 11)
		local panelShadowOuter = new("Frame", {
			Name = "KeybindShadowOuter",
			BackgroundColor3 = Color3.fromRGB(20, 20, 24),
			BackgroundTransparency = 0.9,
			BorderSizePixel = 0,
			ZIndex = 397,
			Parent = gui,
		})
		corner(panelShadowOuter, 16)
		local function syncPanelShadow()
			local scale = Library.Scale or 1
			local pos, size = panel.AbsolutePosition, panel.AbsoluteSize
			panelShadow.Size = UDim2.fromOffset(size.X / scale + 14, size.Y / scale + 14)
			panelShadow.Position = UDim2.fromOffset(pos.X / scale - 7, pos.Y / scale - 7)
			panelShadowOuter.Size = UDim2.fromOffset(size.X / scale + 28, size.Y / scale + 28)
			panelShadowOuter.Position = UDim2.fromOffset(pos.X / scale - 14, pos.Y / scale - 14)
		end
		task.defer(syncPanelShadow)

		local root = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			ZIndex = 401,
			Parent = panel,
		})
		list(root, 2)

		local header = new("TextButton", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = -1,
			ZIndex = 401,
			Parent = root,
		})
					label(header, {
				Text = "Keybinds",
				TextSize = 12,
				Font = Enum.Font.GothamBold,
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -30, 1, 0),
				ZIndex = 402,
			})
			local dot = new("Frame", {
				Size = UDim2.fromOffset(10, 10),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				BackgroundColor3 = Theme.Accent,
				BorderSizePixel = 0,
				ZIndex = 403,
				Parent = header,
			})
			corner(dot, 3)
			registerAccent({ inst = dot, prop = "BackgroundColor3" })

		local columns = new("Frame", {
			Name = "Columns",
			Size = UDim2.new(1, -16, 0, 16),
			Position = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			LayoutOrder = 0,
			ZIndex = 401,
			Parent = root,
		})
		local colPadding = Instance.new("UIPadding")
		colPadding.PaddingLeft = UDim.new(0, 10)
		colPadding.PaddingRight = UDim.new(0, 10)
		colPadding.Parent = columns
		label(columns, {
			Text = "Mode",
			TextSize = 10,
			TextColor3 = Theme.TextDim,
			Size = UDim2.new(0.5, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 402,
		})
		label(columns, {
			Text = "Key",
			TextSize = 10,
			TextColor3 = Theme.TextDim,
			Size = UDim2.new(0.5, 0, 1, 0),
			Position = UDim2.fromScale(0.5, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 402,
		})

		local function refresh()
			for _, child in next, root:GetChildren() do
				if child:IsA("Frame") and child.Name == "Row" then
					child:Destroy()
				end
			end
			local order = 1
			for _, kb in next, Library.Keybinds do
				if kb.Input and kb.ShowInList ~= false then
					local row = new("Frame", {
						Name = "Row",
						Size = UDim2.new(1, -16, 0, 16),
						BackgroundTransparency = 1,
						LayoutOrder = order,
						ZIndex = 401,
						Parent = root,
					})
					local p = Instance.new("UIPadding")
					p.PaddingLeft = UDim.new(0, 10)
					p.PaddingRight = UDim.new(0, 10)
					p.Parent = row
					label(row, {
						Text = kb.Name,
						TextSize = 11,
						TextColor3 = kb:IsActive() and Theme.Accent or Theme.Text,
						Size = UDim2.new(0.5, 0, 1, 0),
						TextTruncate = Enum.TextTruncate.AtEnd,
						ZIndex = 402,
					})
					label(row, {
						Text = kb.Mode,
						TextSize = 10,
						TextColor3 = Theme.TextDim,
						Size = UDim2.new(0.25, 0, 1, 0),
						Position = UDim2.fromScale(0.5, 0),
						TextXAlignment = Enum.TextXAlignment.Right,
						ZIndex = 402,
					})
					label(row, {
						Text = inputName(kb.Input) or "",
						TextSize = 11,
						Size = UDim2.new(0.25, 0, 1, 0),
						Position = UDim2.fromScale(0.75, 0),
						TextXAlignment = Enum.TextXAlignment.Right,
						ZIndex = 402,
					})
					order = order + 1
				end
			end
		end

		table.insert(Library.RefreshKeybinds, refresh)
		refresh()
		task.defer(syncPanelShadow)

		-- drag
		local dragging, dragStart, startPos
		header.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				dragStart = input.Position
				startPos = panel.Position
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						dragging = false
					end
				end)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				local scale = Library.Scale or 1
				local delta = (input.Position - dragStart) / scale
				panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
				syncPanelShadow()
			end
		end)

		UserInputService.InputBegan:Connect(function(input)
			if UserInputService:GetFocusedTextBox() then
				return
			end
			if input.KeyCode == (config.Toggle or Enum.KeyCode.RightShift) then
				panel.Visible = not panel.Visible
			end
		end)

		return panel
	end

	function Window:Destroy()
		main:Destroy()
		if backdrop then
			backdrop:Destroy()
		end
		for _, layer in next, shadowLayers do
			if layer.Parent then
				layer:Destroy()
			end
		end
	end

	if config.Watermark ~= false then
		Window:Watermark(type(config.Watermark) == "table" and config.Watermark or {})
	end
	if config.KeybindList ~= false then
		Window:KeybindList(type(config.KeybindList) == "table" and config.KeybindList or {})
	end

	return Window
end

Library.new = Library.CreateWindow

shared.Seraph = Library

return Library

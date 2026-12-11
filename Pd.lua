-- vanta.wtf.luau
-- Standalone vanta.wtf menu + full feature suite

if not game:IsLoaded() then game.Loaded:Wait() end

local LPH_JIT_MAX      = function(f) return f end
local LPH_NO_VIRTUALIZE = function(f) return f end

local cloneref = cloneref or function(inst) return inst end
local newcclosure = newcclosure or function(f) return f end
local checkcaller = checkcaller or function() return false end

local VantaUI = (function()
-- VantaUI.luau
-- Minimal obsidian & violet Luau UI library:
-- Top bar (left title, right underlined tabs), full-height 2-column split,
-- purple section headers, checkmark toggles, bracketless keybinds, pill color swatches,
-- thin-track circular-knob sliders, dropdowns, HSV color picker, and config serialization.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local VantaUI = {}
VantaUI.__index = VantaUI

type Theme = {
	Background: Color3,
	PanelBackground: Color3,
	ControlBackground: Color3,
	Border: Color3,
	Divider: Color3,
	Accent: Color3,
	Text: Color3,
	MutedText: Color3,
	ActiveTab: Color3,
	InactiveTab: Color3,
	Checkmark: Color3,
}

local DEFAULT_THEME: Theme = {
	Background = Color3.fromRGB(11, 11, 14),
	PanelBackground = Color3.fromRGB(13, 13, 17),
	ControlBackground = Color3.fromRGB(14, 14, 18),
	Border = Color3.fromRGB(30, 30, 38),
	Divider = Color3.fromRGB(26, 26, 33),
	Accent = Color3.fromRGB(139, 77, 255),
	Text = Color3.fromRGB(236, 236, 242),
	MutedText = Color3.fromRGB(108, 108, 120),
	ActiveTab = Color3.fromRGB(236, 236, 242),
	InactiveTab = Color3.fromRGB(110, 110, 122),
	Checkmark = Color3.fromRGB(255, 255, 255),
}

local KEY_ALIASES: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.LeftShift] = "LShift",
	[Enum.KeyCode.RightShift] = "RShift",
	[Enum.KeyCode.LeftControl] = "LCtrl",
	[Enum.KeyCode.RightControl] = "RCtrl",
	[Enum.KeyCode.LeftAlt] = "LAlt",
	[Enum.KeyCode.RightAlt] = "RAlt",
	[Enum.KeyCode.Return] = "Enter",
	[Enum.KeyCode.Backspace] = "Back",
	[Enum.KeyCode.Space] = "Space",
	[Enum.KeyCode.CapsLock] = "Caps",
	[Enum.KeyCode.Tab] = "Tab",
	[Enum.KeyCode.Insert] = "Insert",
	[Enum.KeyCode.Delete] = "Delete",
	[Enum.KeyCode.Home] = "Home",
	[Enum.KeyCode.End] = "End",
	[Enum.KeyCode.PageUp] = "PgUp",
	[Enum.KeyCode.PageDown] = "PgDn",
}

local MOUSE_ALIASES: { [Enum.UserInputType]: string } = {
	[Enum.UserInputType.MouseButton1] = "Mouse 1",
	[Enum.UserInputType.MouseButton2] = "Mouse 2",
	[Enum.UserInputType.MouseButton3] = "Mouse 3",
}

local GLOBAL_ACTIVE_KEY = "__VantaUI_ActiveWindow"

local function cloneTheme(custom: { [string]: Color3 }?): Theme
	local t: any = {}
	for k, v in pairs(DEFAULT_THEME) do
		t[k] = v
	end
	if custom then
		for k, v in pairs(custom) do
			if t[k] ~= nil then
				t[k] = v
			end
		end
	end
	return t :: Theme
end

local function createInstance(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function addStroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	return createInstance("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function addCorner(parent: Instance, radius: number)
	return createInstance("UICorner", {
		CornerRadius = UDim.new(0, radius),
		Parent = parent,
	})
end

local function addPadding(parent: Instance, top: number, right: number, bottom: number, left: number): UIPadding
	return createInstance("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
		Parent = parent,
	})
end

local function resolveGuiParent(): Instance
	local okGethui, hui = pcall(function()
		local fn = (getfenv() :: any).gethui
		if type(fn) == "function" then
			return fn()
		end
		return nil
	end)
	if okGethui and typeof(hui) == "Instance" then
		return hui
	end

	local okCore = pcall(function()
		local probe = Instance.new("Folder")
		probe.Parent = CoreGui
		probe:Destroy()
	end)
	if okCore then
		return CoreGui
	end

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		Players.PlayerAdded:Wait()
		localPlayer = Players.LocalPlayer
	end
	return localPlayer:WaitForChild("PlayerGui")
end

local function formatKeyName(input: Enum.KeyCode | Enum.UserInputType | string | nil): string
	if input == nil or input == "None" or input == "NONE" then
		return "None"
	end
	if typeof(input) == "EnumItem" then
		if input.EnumType == Enum.KeyCode then
			local kc = input :: Enum.KeyCode
			if kc == Enum.KeyCode.Unknown then
				return "None"
			end
			return KEY_ALIASES[kc] or kc.Name
		elseif input.EnumType == Enum.UserInputType then
			local ut = input :: Enum.UserInputType
			return MOUSE_ALIASES[ut] or ut.Name
		end
	end
	if type(input) == "string" then
		return input
	end
	return "None"
end

local function parseKeyName(name: string?): (Enum.KeyCode | Enum.UserInputType | nil)
	if not name or name == "" or string.lower(name) == "none" then
		return nil
	end
	local lower = string.lower(name)
	for kc, alias in pairs(KEY_ALIASES) do
		if string.lower(alias) == lower or string.lower(kc.Name) == lower then
			return kc
		end
	end
	for ut, alias in pairs(MOUSE_ALIASES) do
		if string.lower(alias) == lower or string.lower(ut.Name) == lower then
			return ut
		end
	end
	for _, kc in ipairs(Enum.KeyCode:GetEnumItems()) do
		if string.lower(kc.Name) == lower then
			return kc
		end
	end
	return nil
end

local function roundStep(value: number, step: number, decimals: number?): number
	local snapped = math.round(value / step) * step
	local dec = decimals
	if dec == nil then
		local s = tostring(step)
		local dot = string.find(s, "%.")
		dec = if dot then (#s - dot) else 0
	end
	local mult = 10 ^ (dec :: number)
	return math.round(snapped * mult) / mult
end

local function formatNumber(value: number, decimals: number?, fixedDecimals: boolean?): string
	local dec = decimals or 0
	if dec <= 0 then
		return tostring(math.round(value))
	end
	local str = string.format("%." .. tostring(dec) .. "f", value)
	if not fixedDecimals then
		str = string.gsub(str, "(%..-)0+$", "%1")
		str = string.gsub(str, "%.$", "")
	end
	return str
end

function VantaUI.new(options: {
	Title: string?,
	Size: UDim2?,
	ToggleKey: Enum.KeyCode?,
	Font: Enum.Font?,
	MediumFont: Enum.Font?,
	Theme: { [string]: Color3 }?,
}?)
	local opts = options or {}

	local env = getfenv() :: any
	local gTable = if type(_G) == "table" then _G else env
	local prev = gTable[GLOBAL_ACTIVE_KEY]
	if type(prev) == "table" and type(prev.Unload) == "function" then
		pcall(prev.Unload, prev)
	end

	local self = setmetatable({}, VantaUI)
	self.Theme = cloneTheme(opts.Theme)
	self.Font = opts.Font or Enum.Font.Gotham
	self.MediumFont = opts.MediumFont or Enum.Font.GothamMedium
	self.ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift
	self.Visible = true
	self.IsOpen = true
	self.Unloaded = false

	self._connections = {} :: { RBXScriptConnection }
	self._themeBindings = {} :: { { Object: Instance, Property: string, Key: string } }
	self._unloadCallbacks = {} :: { () -> () }
	self._tabs = {} :: { any }
	self._activeTab = nil :: any
	self._flags = {} :: { [string]: any }
	self._setFlags = {} :: { [string]: (any) -> () }
	self.Flags = self._flags
	self.SetFlags = self._setFlags
	self._controls = {} :: { [string]: any }
	self._keybinds = {} :: { any }
	self._listeningKeybind = nil :: any
	self._activePopupClose = nil :: (() -> ())?

	local guiParent = resolveGuiParent()
	local screenGui: ScreenGui = createInstance("ScreenGui", {
		Name = "VantaUI_ScreenGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 100,
		Parent = guiParent,
	})
	self.ScreenGui = screenGui

	local windowSize = opts.Size or UDim2.fromOffset(760, 510)
	local mainFrame: Frame = createInstance("Frame", {
		Name = "MainFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = windowSize,
		BackgroundColor3 = self.Theme.Background,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = screenGui,
	})
	self.MainFrame = mainFrame
	self.RootHolder = mainFrame
	addCorner(mainFrame, 3)
	self:_bindTheme(mainFrame, "BackgroundColor3", "Background")
	local mainStroke = addStroke(mainFrame, self.Theme.Border, 1, 0)
	self:_bindTheme(mainStroke, "Color", "Border")

	-- Subtle dark drop shadow behind window
	local shadow: Frame = createInstance("Frame", {
		Name = "WindowShadow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 14, 1, 14),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.68,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = mainFrame,
	})
	addCorner(shadow, 6)

	-- Top Header Bar (Title left, Tabs right)
	local headerBar: Frame = createInstance("Frame", {
		Name = "HeaderBar",
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = self.Theme.PanelBackground,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = mainFrame,
	})
	self:_bindTheme(headerBar, "BackgroundColor3", "PanelBackground")

	local headerDivider: Frame = createInstance("Frame", {
		Name = "HeaderDivider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = self.Theme.Divider,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = headerBar,
	})
	self:_bindTheme(headerDivider, "BackgroundColor3", "Divider")

	local titleLabel: TextLabel = createInstance("TextLabel", {
		Name = "TitleLabel",
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(0, 220, 1, 0),
		BackgroundTransparency = 1,
		Font = self.MediumFont,
		Text = opts.Title or "vanta.wtf",
		TextColor3 = self.Theme.Accent,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 6,
		Parent = headerBar,
	})
	self.TitleLabel = titleLabel
	self:_bindTheme(titleLabel, "TextColor3", "Accent")

	local tabBar: Frame = createInstance("Frame", {
		Name = "TabBar",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 0),
		Size = UDim2.new(1, -240, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = headerBar,
	})
	self.TabBar = tabBar
	createInstance("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 18),
		Parent = tabBar,
	})

	-- Content Body (Full-height 2-column split)
	local contentShell: Frame = createInstance("Frame", {
		Name = "ContentShell",
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = mainFrame,
	})
	self.ContentShell = contentShell

	local centerDivider: Frame = createInstance("Frame", {
		Name = "CenterDivider",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = self.Theme.Divider,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = contentShell,
	})
	self:_bindTheme(centerDivider, "BackgroundColor3", "Divider")

	-- Floating Popup Layer
	local popupLayer: Frame = createInstance("Frame", {
		Name = "PopupLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = screenGui,
	})
	self.PopupLayer = popupLayer

	-- Toast Notification Stack (top-left, obsidian + accent bar)
	local notifHolder: Frame = createInstance("Frame", {
		Name = "NotifHolder",
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.fromOffset(300, 400),
		BackgroundTransparency = 1,
		ZIndex = 60,
		Parent = screenGui,
	})
	self.NotifHolder = notifHolder
	createInstance("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = notifHolder,
	})

	-- Drag from header
	self:_attachDrag(headerBar, mainFrame)

	-- Global Input Handling
	self:_trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if self.Unloaded then
			return
		end

		if self._listeningKeybind then
			local target = self._listeningKeybind
			self._listeningKeybind = nil
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
					target:Set(nil)
				elseif input.KeyCode ~= Enum.KeyCode.Unknown then
					target:Set(input.KeyCode)
				end
			elseif MOUSE_ALIASES[input.UserInputType] then
				target:Set(input.UserInputType)
			end
			return
		end

		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == self.ToggleKey then
			self:SetVisible(not self.Visible)
			return
		end

		if self._activePopupClose and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2) then
			if not self:_isPointerInsidePopup(input.Position) then
				self:_closePopups()
			end
		end

		if gameProcessed then
			return
		end

		for _, kb in ipairs(self._keybinds) do
			kb:_handleInputBegan(input)
		end
	end))

	self:_trackConnection(UserInputService.InputEnded:Connect(function(input)
		if self.Unloaded then
			return
		end
		for _, kb in ipairs(self._keybinds) do
			kb:_handleInputEnded(input)
		end
	end))

	self:_trackConnection(screenGui.Destroying:Connect(function()
		if not self.Unloaded then
			self:Unload()
		end
	end))

	gTable[GLOBAL_ACTIVE_KEY] = self
	return self
end

function VantaUI:_trackConnection(conn: RBXScriptConnection): RBXScriptConnection
	table.insert(self._connections, conn)
	return conn
end

function VantaUI:_bindTheme(object: Instance, property: string, key: string)
	table.insert(self._themeBindings, {
		Object = object,
		Property = property,
		Key = key,
	})
end

function VantaUI:_rebindTheme(object: Instance, property: string, newKey: string)
	for _, binding in ipairs(self._themeBindings) do
		if binding.Object == object and binding.Property == property then
			binding.Key = newKey
			return
		end
	end
	self:_bindTheme(object, property, newKey)
end

function VantaUI:_closePopups()
	if self._activePopupClose then
		local closeFn = self._activePopupClose
		self._activePopupClose = nil
		closeFn()
	end
end

function VantaUI:_isPointerInsidePopup(pos: Vector3): boolean
	for _, child in ipairs(self.PopupLayer:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible then
			local absPos = child.AbsolutePosition
			local absSize = child.AbsoluteSize
			if pos.X >= absPos.X and pos.X <= absPos.X + absSize.X and pos.Y >= absPos.Y and pos.Y <= absPos.Y + absSize.Y then
				return true
			end
		end
	end
	return false
end

function VantaUI:_attachDrag(handle: GuiObject, target: GuiObject)
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = target.Position

	self:_trackConnection(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = target.Position
			self:_closePopups()
		end
	end))

	self:_trackConnection(UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))

	self:_trackConnection(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end))
end

function VantaUI:SetVisible(visible: boolean)
	self.Visible = visible
	self.IsOpen = visible
	self.MainFrame.Visible = visible
	if not visible then
		self:_closePopups()
	end
end

function VantaUI:OnUnload(fn: () -> ())
	table.insert(self._unloadCallbacks, fn)
end

function VantaUI:Notify(text: string, duration: number?, accentColor: Color3?)
	if self.Unloaded or not self.NotifHolder then
		return
	end
	local dur = duration or 3
	local barColor = accentColor or self.Theme.Accent

	local card: Frame = createInstance("Frame", {
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = self.Theme.Background,
		BorderSizePixel = 0,
		ZIndex = 61,
		Parent = self.NotifHolder,
	})
	addCorner(card, 3)
	addStroke(card, self.Theme.Border, 1, 0)

	local bar: Frame = createInstance("Frame", {
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = barColor,
		BorderSizePixel = 0,
		ZIndex = 62,
		Parent = card,
	})
	addCorner(bar, 2)

	local lbl: TextLabel = createInstance("TextLabel", {
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = self.Font,
		Text = text,
		TextColor3 = self.Theme.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 62,
		Parent = card,
	})
	addPadding(lbl, 0, 12, 0, 12)

	task.delay(dur, function()
		if card and card.Parent then
			card:Destroy()
		end
	end)
end

function VantaUI:SetTitle(text: string)
	self.TitleLabel.Text = text
end

function VantaUI:SetThemeColor(key: string, color: Color3)
	if (self.Theme :: any)[key] == nil then
		return
	end
	(self.Theme :: any)[key] = color
	for _, binding in ipairs(self._themeBindings) do
		if binding.Key == key and binding.Object.Parent ~= nil then
			(binding.Object :: any)[binding.Property] = color
		end
	end
	for _, tab in ipairs(self._tabs) do
		tab:_refreshStyle()
	end
end

function VantaUI:ExportConfig(): string
	local payload: { [string]: any } = {}
	for flag, control in pairs(self._controls) do
		if type(control.Serialize) == "function" then
			payload[flag] = control:Serialize()
		end
	end
	return HttpService:JSONEncode(payload)
end

function VantaUI:ImportConfig(jsonText: string): (boolean, string?)
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(jsonText)
	end)
	if not ok or type(decoded) ~= "table" then
		return false, "Invalid JSON config"
	end
	for flag, value in pairs(decoded) do
		local control = self._controls[flag]
		if control and type(control.Deserialize) == "function" then
			pcall(control.Deserialize, control, value)
		end
	end
	return true, nil
end

function VantaUI:Unload()
	if self.Unloaded then
		return
	end
	self.Unloaded = true
	self.IsOpen = false
	self:_closePopups()

	for _, fn in ipairs(self._unloadCallbacks) do
		pcall(fn)
	end
	table.clear(self._unloadCallbacks)

	for _, conn in ipairs(self._connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self._connections)
	table.clear(self._themeBindings)
	table.clear(self._keybinds)
	table.clear(self._controls)
	table.clear(self._setFlags)

	local env = getfenv() :: any
	local gTable = if type(_G) == "table" then _G else env
	if gTable[GLOBAL_ACTIVE_KEY] == self then
		gTable[GLOBAL_ACTIVE_KEY] = nil
	end

	if self.ScreenGui and self.ScreenGui.Parent then
		self.ScreenGui:Destroy()
	end
end

-- Tabs
function VantaUI:AddTab(name: string)
	local window = self
	local tab = {}
	tab.Name = name
	tab.Window = window

	local button: TextButton = createInstance("TextButton", {
		Name = "Tab_" .. name,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Font = window.MediumFont,
		Text = name,
		TextColor3 = window.Theme.InactiveTab,
		TextSize = 13,
		LayoutOrder = #window._tabs + 1,
		ZIndex = 7,
		Parent = window.TabBar,
	})

	local underline: Frame = createInstance("Frame", {
		Name = "Underline",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 6, 0, 2),
		BackgroundColor3 = window.Theme.Accent,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 8,
		Parent = button,
	})
	window:_bindTheme(underline, "BackgroundColor3", "Accent")

	local page: Frame = createInstance("Frame", {
		Name = "Page_" .. name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 5,
		Parent = window.ContentShell,
	})

	local function createColumn(colName: string, posX: UDim, anchorX: number): ScrollingFrame
		local col: ScrollingFrame = createInstance("ScrollingFrame", {
			Name = colName,
			AnchorPoint = Vector2.new(anchorX, 0),
			Position = UDim2.new(posX.Scale, posX.Offset, 0, 0),
			Size = UDim2.new(0.5, -1, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = window.Theme.Accent,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			BottomImage = "",
			TopImage = "",
			ZIndex = 5,
			Parent = page,
		})
		window:_bindTheme(col, "ScrollBarImageColor3", "Accent")
		createInstance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
			Parent = col,
		})
		return col
	end

	local leftCol = createColumn("LeftColumn", UDim.new(0, 0), 0)
	local rightCol = createColumn("RightColumn", UDim.new(1, 0), 1)

	tab.Button = button
	tab.Underline = underline
	tab.Page = page
	tab.LeftColumn = leftCol
	tab.RightColumn = rightCol
	tab._sectionCount = { Left = 0, Right = 0 }

	function tab:_refreshStyle()
		local active = (window._activeTab == tab)
		button.TextColor3 = if active then window.Theme.ActiveTab else window.Theme.InactiveTab
		underline.Visible = active
		page.Visible = active
	end

	function tab:Select()
		window:_closePopups()
		window._activeTab = tab
		for _, other in ipairs(window._tabs) do
			other:_refreshStyle()
		end
	end

	window:_trackConnection(button.MouseButton1Click:Connect(function()
		tab:Select()
	end))

	table.insert(window._tabs, tab)
	if #window._tabs == 1 then
		tab:Select()
	else
		tab:_refreshStyle()
	end

	local function createContainerMethods(containerApi: any, bodyFrame: Frame)
		local controlOrder = 0
		local function nextOrder(): number
			controlOrder += 1
			return controlOrder
		end

		function containerApi:AddLabel(text: string, color: Color3?)
			local row: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, 18),
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})

			local lbl: TextLabel = createInstance("TextLabel", {
				Size = UDim2.new(1, -36, 1, 0),
				BackgroundTransparency = 1,
				Font = window.Font,
				Text = text,
				TextColor3 = color or window.Theme.MutedText,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 7,
				Parent = row,
			})
			if not color then
				window:_bindTheme(lbl, "TextColor3", "MutedText")
			end

			local rightExtras: Frame = createInstance("Frame", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(0, 18),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				ZIndex = 10,
				Parent = row,
			})
			createInstance("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
				Parent = rightExtras,
			})

			local api = {}
			function api:SetText(newText: string)
				lbl.Text = newText
			end
			function api:AddColorPicker(cpOptions: {
				Flag: string?,
				Default: Color3?,
				Alpha: number?,
				Callback: ((Color3, number) -> ())?,
			})
				local cpFlag = cpOptions.Flag or (text .. "_Color")
				local color = cpOptions.Default or Color3.fromRGB(255, 255, 255)
				local alpha = if cpOptions.Alpha == nil then 1 else cpOptions.Alpha
				window._flags[cpFlag] = { Color = color, Alpha = alpha }

				local swatch: TextButton = createInstance("TextButton", {
					Size = UDim2.fromOffset(26, 12),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = 1,
					ZIndex = 11,
					Parent = rightExtras,
				})
				addCorner(swatch, 3)
				addStroke(swatch, window.Theme.Border, 1, 0)

				local cpApi = {}
				function cpApi:Set(newColor: Color3, newAlpha: number?)
					color = newColor
					if newAlpha ~= nil then
						alpha = newAlpha
					end
					swatch.BackgroundColor3 = newColor
					window._flags[cpFlag] = { Color = newColor, Alpha = alpha }
					if cpOptions.Callback then
						task.spawn(cpOptions.Callback, newColor, alpha)
					end
				end
				function cpApi:Get(): (Color3, number)
					return color, alpha
				end
				function cpApi:Serialize(): { any }
					return { math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255), alpha }
				end
				function cpApi:Deserialize(v: any)
					if type(v) == "table" and #v >= 3 then
						cpApi:Set(
							Color3.fromRGB(tonumber(v[1]) or 255, tonumber(v[2]) or 255, tonumber(v[3]) or 255),
							tonumber(v[4])
						)
					end
				end

				window:_trackConnection(swatch.MouseButton1Click:Connect(function()
					window:_openColorPicker(swatch, color, alpha, function(picked: Color3, pickedAlpha: number)
						cpApi:Set(picked, pickedAlpha)
					end)
				end))

				window._controls[cpFlag] = cpApi
				window._setFlags[cpFlag] = function(v: any, a: number?)
					if typeof(v) == "Color3" then
						cpApi:Set(v, a)
					elseif type(v) == "table" and v.Color then
						cpApi:Set(v.Color, v.Alpha)
					end
				end
				return cpApi
			end
			return api
		end

		function containerApi:AddDivider()
			local div: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, 1),
				BackgroundColor3 = window.Theme.Divider,
				BorderSizePixel = 0,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})
			window:_bindTheme(div, "BackgroundColor3", "Divider")
			return div
		end

		function containerApi:AddButton(text: string, callback: (() -> ())?)
			local btn: TextButton = createInstance("TextButton", {
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundColor3 = window.Theme.ControlBackground,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Font = window.Font,
				Text = text,
				TextColor3 = window.Theme.Text,
				TextSize = 12,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})
			addCorner(btn, 3)
			window:_bindTheme(btn, "BackgroundColor3", "ControlBackground")
			window:_bindTheme(btn, "TextColor3", "Text")
			local stroke = addStroke(btn, window.Theme.Border, 1, 0)
			window:_bindTheme(stroke, "Color", "Border")

			window:_trackConnection(btn.MouseEnter:Connect(function()
				stroke.Color = window.Theme.Accent
			end))
			window:_trackConnection(btn.MouseLeave:Connect(function()
				stroke.Color = window.Theme.Border
			end))
			window:_trackConnection(btn.MouseButton1Click:Connect(function()
				window:_closePopups()
				if callback then
					task.spawn(callback)
				end
			end))

			local api = {}
			function api:SetText(newText: string)
				btn.Text = newText
			end
			return api
		end

		function containerApi:AddTextbox(options: {
			Flag: string?,
			Title: string?,
			Default: string?,
			Placeholder: string?,
			ClearOnFocus: boolean?,
			Callback: ((string) -> ())?,
		})
			local flag = options.Flag or (options.Title or ("Textbox_" .. tostring(controlOrder + 1)))
			local hasTitle = options.Title ~= nil and options.Title ~= ""

			local holder: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, if hasTitle then 44 else 26),
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})

			if hasTitle then
				local titleLbl: TextLabel = createInstance("TextLabel", {
					Size = UDim2.new(1, 0, 0, 16),
					BackgroundTransparency = 1,
					Font = window.Font,
					Text = options.Title :: string,
					TextColor3 = window.Theme.MutedText,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 7,
					Parent = holder,
				})
				window:_bindTheme(titleLbl, "TextColor3", "MutedText")
			end

			local box: TextBox = createInstance("TextBox", {
				Position = UDim2.fromOffset(0, if hasTitle then 18 else 0),
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundColor3 = window.Theme.ControlBackground,
				BorderSizePixel = 0,
				Font = window.Font,
				Text = options.Default or "",
				PlaceholderText = options.Placeholder or "",
				PlaceholderColor3 = window.Theme.MutedText,
				TextColor3 = window.Theme.Text,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = if options.ClearOnFocus == nil then false else options.ClearOnFocus,
				ZIndex = 7,
				Parent = holder,
			})
			addCorner(box, 3)
			addPadding(box, 0, 8, 0, 8)
			window:_bindTheme(box, "BackgroundColor3", "ControlBackground")
			window:_bindTheme(box, "TextColor3", "Text")
			window:_bindTheme(box, "PlaceholderColor3", "MutedText")
			local stroke = addStroke(box, window.Theme.Border, 1, 0)
			window:_bindTheme(stroke, "Color", "Border")

			window._flags[flag] = box.Text

			local api = {}
			function api:Set(val: string)
				box.Text = val
				window._flags[flag] = val
				if options.Callback then
					task.spawn(options.Callback, val)
				end
			end
			function api:Get(): string
				return window._flags[flag]
			end
			function api:Serialize(): string
				return window._flags[flag]
			end
			function api:Deserialize(v: any)
				if type(v) == "string" then
					api:Set(v)
				end
			end

			window:_trackConnection(box.FocusLost:Connect(function()
				window._flags[flag] = box.Text
				if options.Callback then
					task.spawn(options.Callback, box.Text)
				end
			end))

			window._controls[flag] = api
			window._setFlags[flag] = function(v: any)
				if type(v) == "string" then
					api:Set(v)
				end
			end
			return api
		end

		function containerApi:AddToggle(options: {
			Flag: string?,
			Title: string,
			Default: boolean?,
			LabelColor: Color3?,
			Callback: ((boolean) -> ())?,
		})
			local flag = options.Flag or options.Title
			local state = options.Default == true
			window._flags[flag] = state

			local row: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})

			local clickArea: TextButton = createInstance("TextButton", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 8,
				Parent = row,
			})

			local box: Frame = createInstance("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				Size = UDim2.fromOffset(14, 14),
				BackgroundColor3 = if state then window.Theme.Accent else window.Theme.ControlBackground,
				BorderSizePixel = 0,
				ZIndex = 7,
				Parent = row,
			})
			addCorner(box, 3)
			local boxStroke = addStroke(box, if state then window.Theme.Accent else window.Theme.Border, 1, 0)

			local checkMark: TextLabel = createInstance("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = window.MediumFont,
				Text = "✓",
				TextColor3 = window.Theme.Checkmark,
				TextSize = 11,
				Visible = state,
				ZIndex = 8,
				Parent = box,
			})
			window:_bindTheme(checkMark, "TextColor3", "Checkmark")

			local label: TextLabel = createInstance("TextLabel", {
				Position = UDim2.fromOffset(22, 0),
				Size = UDim2.new(1, -22, 1, 0),
				BackgroundTransparency = 1,
				Font = if state then window.MediumFont else window.Font,
				Text = options.Title,
				TextColor3 = options.LabelColor or (if state then window.Theme.Text else window.Theme.MutedText),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 7,
				Parent = row,
			})

			local rightExtras: Frame = createInstance("Frame", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(0, 18),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				ZIndex = 10,
				Parent = row,
			})
			createInstance("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
				Parent = rightExtras,
			})

			local toggleApi = {}

			local function syncBindings()
				window:_rebindTheme(box, "BackgroundColor3", if state then "Accent" else "ControlBackground")
				window:_rebindTheme(boxStroke, "Color", if state then "Accent" else "Border")
				if not options.LabelColor then
					window:_rebindTheme(label, "TextColor3", if state then "Text" else "MutedText")
				end
			end
			syncBindings()

			local function refreshVisual()
				box.BackgroundColor3 = if state then window.Theme.Accent else window.Theme.ControlBackground
				boxStroke.Color = if state then window.Theme.Accent else window.Theme.Border
				checkMark.Visible = state
				if not options.LabelColor then
					label.TextColor3 = if state then window.Theme.Text else window.Theme.MutedText
				end
				label.Font = if state then window.MediumFont else window.Font
			end

			function toggleApi:Set(value: boolean)
				local nextState = value == true
				if state == nextState then
					return
				end
				state = nextState
				window._flags[flag] = state
				syncBindings()
				refreshVisual()
				if options.Callback then
					task.spawn(options.Callback, state)
				end
			end

			function toggleApi:Get(): boolean
				return state
			end

			function toggleApi:Serialize(): boolean
				return state
			end

			function toggleApi:Deserialize(v: any)
				if type(v) == "boolean" then
					toggleApi:Set(v)
				end
			end

			window:_trackConnection(clickArea.MouseButton1Click:Connect(function()
				window:_closePopups()
				toggleApi:Set(not state)
			end))

			function toggleApi:AddColorPicker(cpOptions: {
				Flag: string?,
				Default: Color3?,
				Alpha: number?,
				Callback: ((Color3, number) -> ())?,
			})
				local cpFlag = cpOptions.Flag or (flag .. "_Color")
				local color = cpOptions.Default or Color3.fromRGB(255, 255, 255)
				local alpha = if cpOptions.Alpha == nil then 1 else cpOptions.Alpha
				window._flags[cpFlag] = { Color = color, Alpha = alpha }

				local swatch: TextButton = createInstance("TextButton", {
					Size = UDim2.fromOffset(26, 12),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = 2,
					ZIndex = 11,
					Parent = rightExtras,
				})
				addCorner(swatch, 3)
				addStroke(swatch, window.Theme.Border, 1, 0)

				local cpApi = {}
				function cpApi:Set(newColor: Color3, newAlpha: number?)
					color = newColor
					if newAlpha ~= nil then
						alpha = newAlpha
					end
					swatch.BackgroundColor3 = newColor
					window._flags[cpFlag] = { Color = newColor, Alpha = alpha }
					if cpOptions.Callback then
						task.spawn(cpOptions.Callback, newColor, alpha)
					end
				end
				function cpApi:Get(): (Color3, number)
					return color, alpha
				end
				function cpApi:Serialize(): { any }
					return { math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255), alpha }
				end
				function cpApi:Deserialize(v: any)
					if type(v) == "table" and #v >= 3 then
						cpApi:Set(
							Color3.fromRGB(tonumber(v[1]) or 255, tonumber(v[2]) or 255, tonumber(v[3]) or 255),
							tonumber(v[4])
						)
					end
				end

				window:_trackConnection(swatch.MouseButton1Click:Connect(function()
					window:_openColorPicker(swatch, color, alpha, function(picked: Color3, pickedAlpha: number)
						cpApi:Set(picked, pickedAlpha)
					end)
				end))

				window._controls[cpFlag] = cpApi
				window._setFlags[cpFlag] = function(v: any, a: number?)
					if typeof(v) == "Color3" then
						cpApi:Set(v, a)
					elseif type(v) == "table" and v.Color then
						cpApi:Set(v.Color, v.Alpha)
					end
				end
				return cpApi
			end

			function toggleApi:AddKeybind(kbOptions: {
				Flag: string?,
				Default: Enum.KeyCode | Enum.UserInputType | string | nil,
				Mode: string?,
				SyncToggle: boolean?,
				Callback: ((boolean) -> ())?,
				ChangedCallback: ((Enum.KeyCode | Enum.UserInputType | nil) -> ())?,
			}?)
				local kopts = kbOptions or {}
				local kbFlag = kopts.Flag or (flag .. "_Keybind")
				local boundKey: (Enum.KeyCode | Enum.UserInputType | nil) = if typeof(kopts.Default) == "EnumItem"
					then kopts.Default :: any
					elseif type(kopts.Default) == "string" then parseKeyName(kopts.Default)
					else nil
				local mode = kopts.Mode or "Toggle"
				local active = (mode == "Always")
				local syncToggle = if kopts.SyncToggle == nil then true else kopts.SyncToggle

				window._flags[kbFlag] = { Key = formatKeyName(boundKey), Mode = mode, Active = active }

				local kbBtn: TextButton = createInstance("TextButton", {
					Size = UDim2.fromOffset(0, 16),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 1,
					Font = window.Font,
					Text = formatKeyName(boundKey),
					TextColor3 = if boundKey then window.Theme.Text else window.Theme.MutedText,
					TextSize = 12,
					AutoButtonColor = false,
					LayoutOrder = 1,
					ZIndex = 11,
					Parent = rightExtras,
				})

				local function refreshKbColor()
					local key = if boundKey then "Text" else "MutedText"
					window:_rebindTheme(kbBtn, "TextColor3", key)
					kbBtn.TextColor3 = (window.Theme :: any)[key]
				end
				refreshKbColor()

				local kbApi = {}

				function kbApi:Set(newKey: Enum.KeyCode | Enum.UserInputType | string | nil)
					if type(newKey) == "string" then
						boundKey = parseKeyName(newKey)
					else
						boundKey = newKey
					end
					kbBtn.Text = formatKeyName(boundKey)
					refreshKbColor()
					window._flags[kbFlag] = { Key = formatKeyName(boundKey), Mode = mode, Active = active }
					if kopts.ChangedCallback then
						task.spawn(kopts.ChangedCallback, boundKey)
					end
				end

				function kbApi:SetMode(newMode: string)
					mode = newMode
					if mode == "Always" then
						active = true
						if syncToggle then
							toggleApi:Set(true)
						end
					elseif mode == "Hold" then
						active = false
					end
					window._flags[kbFlag] = { Key = formatKeyName(boundKey), Mode = mode, Active = active }
				end

				function kbApi:GetState(): boolean
					return active
				end

				function kbApi:_handleInputBegan(input: InputObject)
					if not boundKey then
						return
					end
					local matched = false
					if typeof(boundKey) == "EnumItem" then
						if (boundKey :: EnumItem).EnumType == Enum.KeyCode and input.KeyCode == boundKey then
							matched = true
						elseif (boundKey :: EnumItem).EnumType == Enum.UserInputType and input.UserInputType == boundKey then
							matched = true
						end
					end
					if not matched then
						return
					end
					if mode == "Toggle" then
						active = not active
						if syncToggle then
							toggleApi:Set(active)
						end
					elseif mode == "Hold" then
						active = true
						if syncToggle then
							toggleApi:Set(true)
						end
					elseif mode == "Always" then
						active = true
					end
					window._flags[kbFlag] = { Key = formatKeyName(boundKey), Mode = mode, Active = active }
					if kopts.Callback then
						task.spawn(kopts.Callback, active)
					end
				end

				function kbApi:_handleInputEnded(input: InputObject)
					if mode ~= "Hold" or not boundKey then
						return
					end
					local matched = false
					if typeof(boundKey) == "EnumItem" then
						if (boundKey :: EnumItem).EnumType == Enum.KeyCode and input.KeyCode == boundKey then
							matched = true
						elseif (boundKey :: EnumItem).EnumType == Enum.UserInputType and input.UserInputType == boundKey then
							matched = true
						end
					end
					if matched then
						active = false
						if syncToggle then
							toggleApi:Set(false)
						end
						window._flags[kbFlag] = { Key = formatKeyName(boundKey), Mode = mode, Active = active }
						if kopts.Callback then
							task.spawn(kopts.Callback, active)
						end
					end
				end

				function kbApi:Serialize(): { Key: string, Mode: string }
					return { Key = formatKeyName(boundKey), Mode = mode }
				end

				function kbApi:Deserialize(v: any)
					if type(v) == "table" then
						if v.Mode then
							kbApi:SetMode(tostring(v.Mode))
						end
						if v.Key then
							kbApi:Set(tostring(v.Key))
						end
					end
				end

				window:_trackConnection(kbBtn.MouseButton1Click:Connect(function()
					window:_closePopups()
					kbBtn.Text = "..."
					window._listeningKeybind = kbApi
				end))

				window:_trackConnection(kbBtn.MouseButton2Click:Connect(function()
					window:_openKeybindModeMenu(kbBtn, mode, function(chosenMode: string)
						kbApi:SetMode(chosenMode)
					end)
				end))

				table.insert(window._keybinds, kbApi)
				window._controls[kbFlag] = kbApi
				window._setFlags[kbFlag] = function(v: any)
					kbApi:Set(v)
				end
				return kbApi
			end

			window._controls[flag] = toggleApi
			window._setFlags[flag] = function(v: any)
				toggleApi:Set(v == true)
			end
			return toggleApi
		end

		function containerApi:AddSlider(options: {
			Flag: string?,
			Title: string,
			Min: number,
			Max: number,
			Default: number?,
			Step: number?,
			Increment: number?,
			Decimals: number?,
			FixedDecimals: boolean?,
			Suffix: string?,
			Callback: ((number) -> ())?,
		})
			local flag = options.Flag or options.Title
			local minVal = options.Min
			local maxVal = options.Max
			local step = options.Step or options.Increment or 1
			local decimals = options.Decimals
			if decimals == nil then
				local s = tostring(step)
				local dot = string.find(s, "%.")
				decimals = if dot then (#s - dot) else 0
			end
			local fixedDec = if options.FixedDecimals == nil then ((decimals :: number) > 0) else options.FixedDecimals
			local suffix = options.Suffix or ""
			local fallbackDefault = if options.Default ~= nil then options.Default elseif minVal <= 0 and maxVal >= 0 then 0 else minVal
			local current = math.clamp(roundStep(fallbackDefault, step, decimals), minVal, maxVal)
			window._flags[flag] = current

			local holder: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})

			local topRow: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, 16),
				BackgroundTransparency = 1,
				ZIndex = 7,
				Parent = holder,
			})

			local titleLbl: TextLabel = createInstance("TextLabel", {
				Size = UDim2.new(0.65, 0, 1, 0),
				BackgroundTransparency = 1,
				Font = window.Font,
				Text = options.Title,
				TextColor3 = window.Theme.MutedText,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 7,
				Parent = topRow,
			})
			window:_bindTheme(titleLbl, "TextColor3", "MutedText")

			local valueLbl: TextLabel = createInstance("TextLabel", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0.35, 0, 1, 0),
				BackgroundTransparency = 1,
				Font = window.Font,
				Text = "",
				TextColor3 = window.Theme.MutedText,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 7,
				Parent = topRow,
			})
			window:_bindTheme(valueLbl, "TextColor3", "MutedText")

			local hitArea: TextButton = createInstance("TextButton", {
				Position = UDim2.fromOffset(0, 17),
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 8,
				Parent = holder,
			})

			local track: Frame = createInstance("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, 3),
				BackgroundColor3 = window.Theme.Divider,
				BorderSizePixel = 0,
				ZIndex = 7,
				Parent = hitArea,
			})
			addCorner(track, 2)
			window:_bindTheme(track, "BackgroundColor3", "Divider")

			local fill: Frame = createInstance("Frame", {
				Size = UDim2.fromScale(0, 1),
				BackgroundColor3 = window.Theme.Accent,
				BorderSizePixel = 0,
				ZIndex = 8,
				Parent = track,
			})
			addCorner(fill, 2)
			window:_bindTheme(fill, "BackgroundColor3", "Accent")

			local knob: Frame = createInstance("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(9, 9),
				BackgroundColor3 = window.Theme.Accent,
				BorderSizePixel = 0,
				ZIndex = 9,
				Parent = track,
			})
			addCorner(knob, 9)
			window:_bindTheme(knob, "BackgroundColor3", "Accent")

			local sliderApi = {}

			local function refreshVisual()
				local denom = maxVal - minVal
				local pct = if denom > 0 then math.clamp((current - minVal) / denom, 0, 1) else 0
				fill.Size = UDim2.fromScale(pct, 1)
				knob.Position = UDim2.fromScale(pct, 0.5)
				valueLbl.Text = formatNumber(current, decimals, fixedDec) .. suffix
			end

			function sliderApi:Set(value: number)
				local clamped = math.clamp(roundStep(value, step, decimals), minVal, maxVal)
				current = clamped
				window._flags[flag] = current
				refreshVisual()
				if options.Callback then
					task.spawn(options.Callback, current)
				end
			end

			function sliderApi:Get(): number
				return current
			end

			function sliderApi:Serialize(): number
				return current
			end

			function sliderApi:Deserialize(v: any)
				local num = tonumber(v)
				if num then
					sliderApi:Set(num)
				end
			end

			refreshVisual()

			local sliding = false
			local function updateFromMouseX(mouseX: number)
				local absPos = track.AbsolutePosition.X
				local absWidth = math.max(track.AbsoluteSize.X, 1)
				local alpha = math.clamp((mouseX - absPos) / absWidth, 0, 1)
				local raw = minVal + (maxVal - minVal) * alpha
				sliderApi:Set(raw)
			end

			window:_trackConnection(hitArea.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 then
					window:_closePopups()
					sliding = true
					updateFromMouseX(input.Position.X)
				end
			end))

			window:_trackConnection(UserInputService.InputChanged:Connect(function(input)
				if sliding and input.UserInputType == Enum.UserInputType.MouseMovement then
					updateFromMouseX(input.Position.X)
				end
			end))

			window:_trackConnection(UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 then
					sliding = false
				end
			end))

			window._controls[flag] = sliderApi
			window._setFlags[flag] = function(v: any)
				local num = tonumber(v)
				if num then
					sliderApi:Set(num)
				end
			end
			return sliderApi
		end

		function containerApi:AddDropdown(options: {
			Flag: string?,
			Title: string?,
			Values: { string }?,
			Options: { string }?,
			Default: string | { string } | nil,
			Multi: boolean?,
			Callback: ((any) -> ())?,
		})
			local flag = options.Flag or (options.Title or ("Dropdown_" .. tostring(controlOrder + 1)))
			local multi = options.Multi == true
			local values = options.Values or options.Options or {}
			local hasTitle = options.Title ~= nil and options.Title ~= ""

			local selectedSingle: string = if type(options.Default) == "string"
				then options.Default
				else (values[1] or "")
			local selectedMulti: { [string]: boolean } = {}
			if multi and type(options.Default) == "table" then
				for _, item in ipairs(options.Default :: { string }) do
					selectedMulti[item] = true
				end
			end

			local holder: Frame = createInstance("Frame", {
				Size = UDim2.new(1, 0, 0, if hasTitle then 45 else 26),
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				ZIndex = 7,
				Parent = bodyFrame,
			})

			if hasTitle then
				local titleLbl: TextLabel = createInstance("TextLabel", {
					Size = UDim2.new(1, 0, 0, 16),
					BackgroundTransparency = 1,
					Font = window.Font,
					Text = options.Title :: string,
					TextColor3 = window.Theme.MutedText,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 7,
					Parent = holder,
				})
				window:_bindTheme(titleLbl, "TextColor3", "MutedText")
			end

			local box: TextButton = createInstance("TextButton", {
				Position = UDim2.fromOffset(0, if hasTitle then 18 else 0),
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundColor3 = window.Theme.ControlBackground,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 7,
				Parent = holder,
			})
			addCorner(box, 3)
			window:_bindTheme(box, "BackgroundColor3", "ControlBackground")
			local stroke = addStroke(box, window.Theme.Border, 1, 0)
			window:_bindTheme(stroke, "Color", "Border")

			local valueLbl: TextLabel = createInstance("TextLabel", {
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -28, 1, 0),
				BackgroundTransparency = 1,
				Font = window.Font,
				Text = "",
				TextColor3 = Color3.fromRGB(162, 162, 174),
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 8,
				Parent = box,
			})

			local arrowLbl: TextLabel = createInstance("TextLabel", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -9, 0.5, 0),
				Size = UDim2.fromOffset(12, 14),
				BackgroundTransparency = 1,
				Font = window.Font,
				Text = "v",
				TextColor3 = window.Theme.MutedText,
				TextSize = 11,
				ZIndex = 8,
				Parent = box,
			})
			window:_bindTheme(arrowLbl, "TextColor3", "MutedText")

			local ddApi = {}

			local function formatDisplay(): string
				if not multi then
					return selectedSingle
				end
				local list = {}
				for _, v in ipairs(values) do
					if selectedMulti[v] then
						table.insert(list, v)
					end
				end
				if #list == 0 then
					return "None"
				end
				return table.concat(list, ", ")
			end

			local function commitState(fireCallback: boolean)
				valueLbl.Text = formatDisplay()
				if multi then
					local out = {}
					for _, v in ipairs(values) do
						if selectedMulti[v] then
							table.insert(out, v)
						end
					end
					window._flags[flag] = out
					if fireCallback and options.Callback then
						task.spawn(options.Callback, out)
					end
				else
					window._flags[flag] = selectedSingle
					if fireCallback and options.Callback then
						task.spawn(options.Callback, selectedSingle)
					end
				end
			end

			function ddApi:Set(val: any)
				if multi then
					table.clear(selectedMulti)
					if type(val) == "table" then
						for _, item in ipairs(val) do
							selectedMulti[tostring(item)] = true
						end
					end
				else
					selectedSingle = tostring(val)
				end
				commitState(true)
			end

			function ddApi:SetValues(newValues: { string })
				values = newValues
				if not multi and not table.find(values, selectedSingle) then
					selectedSingle = values[1] or ""
				end
				commitState(false)
			end

			function ddApi:Get(): any
				return window._flags[flag]
			end

			function ddApi:Serialize(): any
				return window._flags[flag]
			end

			function ddApi:Deserialize(v: any)
				ddApi:Set(v)
			end

			commitState(false)

			window:_trackConnection(box.MouseButton1Click:Connect(function()
				window:_openDropdownMenu(box, values, multi, selectedSingle, selectedMulti, arrowLbl, function(choice: string)
					if multi then
						selectedMulti[choice] = not selectedMulti[choice]
					else
						selectedSingle = choice
					end
					commitState(true)
				end)
			end))

			window._controls[flag] = ddApi
			window._setFlags[flag] = function(v: any)
				ddApi:Set(v)
			end
			return ddApi
		end
	end

	function tab:AddSection(side: "Left" | "Right", title: string)
		local targetCol = if side == "Right" then rightCol else leftCol
		local colKey = if side == "Right" then "Right" else "Left"
		tab._sectionCount[colKey] += 1

		local section: Frame = createInstance("Frame", {
			Name = "Section_" .. title,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = tab._sectionCount[colKey],
			ZIndex = 6,
			Parent = targetCol,
		})

		local header: Frame = createInstance("Frame", {
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = section,
		})

		local titleLbl: TextLabel = createInstance("TextLabel", {
			Position = UDim2.fromOffset(18, 0),
			Size = UDim2.new(1, -36, 1, -1),
			BackgroundTransparency = 1,
			Font = window.MediumFont,
			Text = title,
			TextColor3 = window.Theme.Accent,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 7,
			Parent = header,
		})
		window:_bindTheme(titleLbl, "TextColor3", "Accent")

		local headerLine: Frame = createInstance("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = window.Theme.Divider,
			BorderSizePixel = 0,
			ZIndex = 7,
			Parent = header,
		})
		window:_bindTheme(headerLine, "BackgroundColor3", "Divider")

		local body: Frame = createInstance("Frame", {
			Position = UDim2.fromOffset(0, 34),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = section,
		})
		addPadding(body, 10, 18, 10, 18)
		createInstance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
			Parent = body,
		})

		local sectionApi = {}
		createContainerMethods(sectionApi, body)
		return sectionApi
	end

	return tab
end

-- Floating Dropdown Menu
function VantaUI:_openDropdownMenu(
	anchor: GuiObject,
	values: { string },
	multi: boolean,
	selectedSingle: string,
	selectedMulti: { [string]: boolean },
	arrowLbl: TextLabel,
	onSelect: (string) -> ()
)
	local alreadyOpenFor = self._openDropdownAnchor == anchor
	self:_closePopups()
	if alreadyOpenFor then
		return
	end
	self._openDropdownAnchor = anchor
	arrowLbl.Text = "^"

	local absPos = anchor.AbsolutePosition
	local absSize = anchor.AbsoluteSize
	local itemH = 22
	local maxH = math.min(#values * itemH + 6, 176)
	local viewSize = self.ScreenGui.AbsoluteSize
	local posY = absPos.Y + absSize.Y + 3
	if posY + maxH > viewSize.Y - 8 then
		posY = math.max(8, absPos.Y - maxH - 3)
	end
	local posX = math.clamp(absPos.X, 8, math.max(8, viewSize.X - absSize.X - 8))

	local menu: ScrollingFrame = createInstance("ScrollingFrame", {
		Name = "DropdownMenu",
		Position = UDim2.fromOffset(posX, posY),
		Size = UDim2.fromOffset(absSize.X, maxH),
		BackgroundColor3 = self.Theme.ControlBackground,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = self.Theme.Accent,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 55,
		Parent = self.PopupLayer,
	})
	addCorner(menu, 3)
	addStroke(menu, self.Theme.Border, 1, 0)
	addPadding(menu, 3, 3, 3, 3)
	createInstance("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 1),
		Parent = menu,
	})

	local function buildItems()
		for _, child in ipairs(menu:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		for i, item in ipairs(values) do
			local isSelected = if multi then (selectedMulti[item] == true) else (selectedSingle == item)
			local optBtn: TextButton = createInstance("TextButton", {
				Size = UDim2.new(1, 0, 0, itemH),
				BackgroundColor3 = if isSelected then self.Theme.Divider else self.Theme.ControlBackground,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Font = self.Font,
				Text = item,
				TextColor3 = if isSelected then self.Theme.Accent else self.Theme.Text,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = i,
				ZIndex = 56,
				Parent = menu,
			})
			addCorner(optBtn, 2)
			addPadding(optBtn, 0, 8, 0, 8)
			optBtn.MouseButton1Click:Connect(function()
				onSelect(item)
				if multi then
					buildItems()
				else
					self:_closePopups()
				end
			end)
		end
	end
	buildItems()

	self._activePopupClose = function()
		self._openDropdownAnchor = nil
		arrowLbl.Text = "v"
		if menu.Parent then
			menu:Destroy()
		end
	end
end

-- Floating Keybind Mode Menu
function VantaUI:_openKeybindModeMenu(anchor: GuiObject, currentMode: string, onChoose: (string) -> ())
	self:_closePopups()
	local absPos = anchor.AbsolutePosition
	local absSize = anchor.AbsoluteSize

	local menu: Frame = createInstance("Frame", {
		Name = "KeybindModeMenu",
		Position = UDim2.fromOffset(absPos.X - 30, absPos.Y + absSize.Y + 4),
		Size = UDim2.fromOffset(72, 66),
		BackgroundColor3 = self.Theme.ControlBackground,
		BorderSizePixel = 0,
		ZIndex = 55,
		Parent = self.PopupLayer,
	})
	addCorner(menu, 3)
	addStroke(menu, self.Theme.Border, 1, 0)
	addPadding(menu, 3, 3, 3, 3)
	createInstance("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 1),
		Parent = menu,
	})

	for i, modeName in ipairs({ "Toggle", "Hold", "Always" }) do
		local active = (modeName == currentMode)
		local btn: TextButton = createInstance("TextButton", {
			Size = UDim2.new(1, 0, 0, 19),
			BackgroundColor3 = if active then self.Theme.Divider else self.Theme.ControlBackground,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = self.Font,
			Text = modeName,
			TextColor3 = if active then self.Theme.Accent else self.Theme.Text,
			TextSize = 11,
			LayoutOrder = i,
			ZIndex = 56,
			Parent = menu,
		})
		addCorner(btn, 2)
		btn.MouseButton1Click:Connect(function()
			onChoose(modeName)
			self:_closePopups()
		end)
	end

	self._activePopupClose = function()
		if menu.Parent then
			menu:Destroy()
		end
	end
end

-- Floating HSV + Alpha Color Picker
function VantaUI:_openColorPicker(anchor: GuiObject, initial: Color3, initialAlpha: number?, onChanged: (Color3, number) -> ())
	local alreadyOpenFor = self._openPickerAnchor == anchor
	self:_closePopups()
	if alreadyOpenFor then
		return
	end
	self._openPickerAnchor = anchor

	local h, s, v = initial:ToHSV()
	local a = math.clamp(if initialAlpha == nil then 1 else initialAlpha, 0, 1)
	local absPos = anchor.AbsolutePosition
	local absSize = anchor.AbsoluteSize
	local viewSize = self.ScreenGui.AbsoluteSize
	local panelW, panelH = 176, 198
	local posX = math.clamp(absPos.X - panelW + absSize.X, 8, math.max(8, viewSize.X - panelW - 8))
	local posY = absPos.Y + absSize.Y + 4
	if posY + panelH > viewSize.Y - 8 then
		posY = math.max(8, absPos.Y - panelH - 4)
	end

	local panel: Frame = createInstance("Frame", {
		Name = "ColorPickerPopup",
		Position = UDim2.fromOffset(posX, posY),
		Size = UDim2.fromOffset(panelW, panelH),
		BackgroundColor3 = self.Theme.PanelBackground,
		BorderSizePixel = 0,
		ZIndex = 55,
		Parent = self.PopupLayer,
	})
	addCorner(panel, 3)
	addStroke(panel, self.Theme.Border, 1, 0)
	addPadding(panel, 6, 6, 6, 6)

	local svBox: TextButton = createInstance("TextButton", {
		Size = UDim2.fromOffset(140, 140),
		BackgroundColor3 = Color3.fromHSV(h, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 56,
		Parent = panel,
	})
	addStroke(svBox, self.Theme.Border, 1, 0)

	local satOverlay: Frame = createInstance("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 57,
		Parent = svBox,
	})
	createInstance("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = satOverlay,
	})

	local valOverlay: Frame = createInstance("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 58,
		Parent = svBox,
	})
	createInstance("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = valOverlay,
	})

	local svCursor: Frame = createInstance("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(s, 1 - v),
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 59,
		Parent = svBox,
	})
	addCorner(svCursor, 6)
	addStroke(svCursor, Color3.new(0, 0, 0), 1, 0)

	local hueBar: TextButton = createInstance("TextButton", {
		Position = UDim2.fromOffset(146, 0),
		Size = UDim2.fromOffset(16, 140),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 56,
		Parent = panel,
	})
	addStroke(hueBar, self.Theme.Border, 1, 0)
	createInstance("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
		}),
		Parent = hueBar,
	})

	local hueMarker: Frame = createInstance("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -1, h, 0),
		Size = UDim2.new(1, 2, 0, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 58,
		Parent = hueBar,
	})
	addStroke(hueMarker, Color3.new(0, 0, 0), 1, 0)

	local alphaBar: TextButton = createInstance("TextButton", {
		Position = UDim2.fromOffset(0, 146),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 56,
		Parent = panel,
	})
	addCorner(alphaBar, 2)
	addStroke(alphaBar, self.Theme.Border, 1, 0)
	local alphaGrad = createInstance("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 16, 20)),
			ColorSequenceKeypoint.new(1, initial),
		}),
		Parent = alphaBar,
	})
	local alphaMarker: Frame = createInstance("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(a, 0, 0, -1),
		Size = UDim2.new(0, 3, 1, 2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 58,
		Parent = alphaBar,
	})
	addStroke(alphaMarker, Color3.new(0, 0, 0), 1, 0)

	local hexLabel: TextLabel = createInstance("TextLabel", {
		Position = UDim2.fromOffset(0, 164),
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundColor3 = self.Theme.ControlBackground,
		BorderSizePixel = 0,
		Font = self.Font,
		Text = string.format("#%s  A:%.2f", string.upper(initial:ToHex()), a),
		TextColor3 = self.Theme.Text,
		TextSize = 11,
		ZIndex = 56,
		Parent = panel,
	})
	addCorner(hexLabel, 2)
	addStroke(hexLabel, self.Theme.Border, 1, 0)

	local function applyHSV()
		local c = Color3.fromHSV(h, s, v)
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svCursor.Position = UDim2.fromScale(s, 1 - v)
		hueMarker.Position = UDim2.new(0, -1, h, 0)
		alphaGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 16, 20)),
			ColorSequenceKeypoint.new(1, c),
		})
		alphaMarker.Position = UDim2.new(a, 0, 0, -1)
		hexLabel.Text = string.format("#%s  A:%.2f", string.upper(c:ToHex()), a)
		onChanged(c, a)
	end

	local draggingSV = false
	local draggingHue = false
	local draggingAlpha = false

	local function updateSV(pos: Vector3)
		local p = svBox.AbsolutePosition
		local sz = svBox.AbsoluteSize
		s = math.clamp((pos.X - p.X) / math.max(sz.X, 1), 0, 1)
		v = 1 - math.clamp((pos.Y - p.Y) / math.max(sz.Y, 1), 0, 1)
		applyHSV()
	end

	local function updateHue(pos: Vector3)
		local p = hueBar.AbsolutePosition
		local sz = hueBar.AbsoluteSize
		h = math.clamp((pos.Y - p.Y) / math.max(sz.Y, 1), 0, 1)
		applyHSV()
	end

	local function updateAlpha(pos: Vector3)
		local p = alphaBar.AbsolutePosition
		local sz = alphaBar.AbsoluteSize
		a = math.round(math.clamp((pos.X - p.X) / math.max(sz.X, 1), 0, 1) * 100) / 100
		applyHSV()
	end

	local c1 = svBox.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSV = true
			updateSV(input.Position)
		end
	end)
	local c2 = hueBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingHue = true
			updateHue(input.Position)
		end
	end)
	local c2a = alphaBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingAlpha = true
			updateAlpha(input.Position)
		end
	end)
	local c3 = UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			if draggingSV then
				updateSV(input.Position)
			elseif draggingHue then
				updateHue(input.Position)
			elseif draggingAlpha then
				updateAlpha(input.Position)
			end
		end
	end)
	local c4 = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSV = false
			draggingHue = false
			draggingAlpha = false
		end
	end)

	self._activePopupClose = function()
		self._openPickerAnchor = nil
		c1:Disconnect()
		c2:Disconnect()
		c2a:Disconnect()
		c3:Disconnect()
		c4:Disconnect()
		if panel.Parent then
			panel:Destroy()
		end
	end
end

return VantaUI
end)()

local Window = VantaUI.new({
	Title = "vanta.wtf",
	Size = UDim2.fromOffset(780, 540),
	ToggleKey = Enum.KeyCode.RightShift,
})

local Library = {}
Library.Flags = Window.Flags
Library.SetFlags = Window.SetFlags
Library.Theme = setmetatable({
	["Background 1"] = Window.Theme.Background,
}, {
	__index = Window.Theme,
})
function Library:Notification(txt, duration, color)
	Window:Notify(txt, duration, color)
end
function Library:Connect(signal, fn)
	return Window:_trackConnection(signal:Connect(fn))
end

local Players           = cloneref(game:GetService("Players"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local RunService        = cloneref(game:GetService("RunService"))
local Lighting          = cloneref(game:GetService("Lighting"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local HttpService = cloneref(game:GetService("HttpService"))
local GuiInset = cloneref(game:GetService("GuiService")):GetGuiInset()
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local Workspace = workspace
local Camera = workspace.CurrentCamera

local _CFramenew = CFrame.new
local _Vector2new = Vector2.new
local _Vector3new = Vector3.new
local _IsDescendantOf = game.IsDescendantOf
local _FindFirstChild = game.FindFirstChild
local _FindFirstChildOfClass = game.FindFirstChildOfClass
local _Raycast = workspace.Raycast
local _IsKeyDown = UserInputService.IsKeyDown
local _WorldToViewportPoint = Camera.WorldToViewportPoint
local _Vector3zeromin = Vector3.zero.Min
local _Vector2zeromin = Vector2.zero.Min
local _Vector3zeromax = Vector3.zero.Max
local _Vector2zeromax = Vector2.zero.Max
local _IsA = game.IsA
local tablecreate = table.create
local mathfloor = math.floor
local mathround = math.round
local tostring = tostring
local unpack = unpack
local getupvalues = debug.getupvalues
local getupvalue = debug.getupvalue
local setupvalue = debug.setupvalue
local getconstants = debug.getconstants
local getconstant = debug.getconstant
local setconstant = debug.setconstant
local getstack = debug.getstack
local setstack = debug.setstack
local getinfo = debug.getinfo
local rawget = rawget
local cheat = {
    connections = {
        heartbeats = {},
        renderstepped = {}
    },
    drawings = {},
    hooks = {},
}
cheat.utility = {} do
    cheat.utility.new_heartbeat = function(func)
        local obj = {}
        cheat.connections.heartbeats[func] = func
        function obj:Disconnect()
            if func then
                cheat.connections.heartbeats[func] = nil
                func = nil
            end
        end
        return obj
    end
    cheat.utility.new_renderstepped = function(func)
        local obj = {}
        cheat.connections.renderstepped[func] = func
        function obj:Disconnect()
            if func then
                cheat.connections.renderstepped[func] = nil
                func = nil
            end
        end
        return obj
    end
    
    local vischeck_params = RaycastParams.new()
    vischeck_params.FilterType = Enum.RaycastFilterType.Exclude
    vischeck_params.CollisionGroup = "WeaponRay"
    vischeck_params.IgnoreWater = true

    cheat.utility.is_visible = function(cframe, target, target_part)
        if not (target and target_part and cframe) then return false end
        local char = LocalPlayer.Character
        if char ~= cheat.utility._last_vis_char then
            cheat.utility._last_vis_char = char
            vischeck_params.FilterDescendantsInstances = { Workspace.NoCollision, Camera, char }
        end
        local castresults = Workspace:Raycast(cframe.p, target_part.Position - cframe.p, vischeck_params)
        if not castresults then return true end
        if castresults and castresults.Instance then
            if target_part and castresults.Instance == target_part then return true end
            return castresults.Instance:IsDescendantOf(target)
        end
        return false
    end
    
    cheat.utility.spawn_kill_effect = function(pos)
        local part = Instance.new("Part")
        part.Anchored = true
        part.CanCollide = false
        part.Transparency = 1
        part.Position = pos
        part.Parent = workspace.Terrain
        
        local emit = Instance.new("ParticleEmitter")
        emit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        emit.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0)})
        emit.Color = ColorSequence.new(Color3.new(1, 1, 1))
        emit.LightEmission = 1
        emit.LightInfluence = 0
        emit.ZOffset = 1
        emit.Lifetime = NumberRange.new(1, 2)
        emit.Rate = 0
        emit.Speed = NumberRange.new(15, 40)
        emit.SpreadAngle = Vector2.new(360, 360)
        emit.Drag = 2
        emit.Parent = part
        
        local amount = Library.Flags.killeffect_amount or 100
        emit:Emit(amount)
        
        game:GetService("Debris"):AddItem(part, 3)
    end

    cheat.utility.spawn_hit_effect = function(pos, style, color, lifetime)
        if typeof(pos) ~= "Vector3" then return end
        local parent = workspace:FindFirstChild("NoCollision") or workspace.Terrain
        local part = Instance.new("Part")
        part.Anchored = true; part.CanCollide = false; part.CanQuery = false
        part.Transparency = 1; part.Size = Vector3.new(0.1, 0.1, 0.1)
        part.CFrame = CFrame.new(pos)
        part.Parent = parent
        local col = color or Color3.fromRGB(139, 77, 255)
        local dur = tonumber(lifetime) or 1.5

        if style == "Sparks" then
            local att = Instance.new("Attachment", part)
            local shards = Instance.new("ParticleEmitter", att)
            shards.Brightness = 4; shards.Color = ColorSequence.new(col); shards.Drag = 7.5
            shards.Lifetime = NumberRange.new(0.5, 1); shards.Orientation = Enum.ParticleOrientation.VelocityParallel
            shards.Rate = 0; shards.Rotation = NumberRange.new(90, 90)
            shards.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 0.65), NumberSequenceKeypoint.new(1, 0) })
            shards.Speed = NumberRange.new(10, 15); shards.SpreadAngle = Vector2.new(-360, 360)
            shards.Texture = "rbxassetid://8030734851"
            local sparkles = Instance.new("ParticleEmitter", att)
            sparkles.Acceleration = Vector3.new(0, 18, 0); sparkles.Brightness = 5
            sparkles.Color = ColorSequence.new(col); sparkles.Drag = 6
            sparkles.Lifetime = NumberRange.new(0.2, 0.5); sparkles.LightEmission = 1; sparkles.Rate = 0
            sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 0) })
            sparkles.Speed = NumberRange.new(10, 18); sparkles.SpreadAngle = Vector2.new(360, 360)
            sparkles.Texture = "rbxassetid://10598374841"
            shards:Emit(12); sparkles:Emit(20)
        else
            local texMap = {
                Dots = "rbxassetid://124005197513236",
                Catalyst = "rbxassetid://12602224662",
                Mist = "rbxassetid://12830011666",
                Chiral = "rbxassetid://15011464541",
            }
            local em = Instance.new("ParticleEmitter", part)
            em.Texture = texMap[style] or texMap.Dots
            em.Brightness = 15; em.LightEmission = 1; em.Rate = 0
            em.Lifetime = NumberRange.new(0.6, 1.4); em.Drag = 3
            em.SpreadAngle = Vector2.new(-180, 180); em.Speed = NumberRange.new(2, 10)
            em.Color = ColorSequence.new(col)
            em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
            if style == "Catalyst" or style == "Chiral" then
                em.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
                em.FlipbookBlendFrames = true
                em.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
            end
            em:Emit(style == "Dots" and 12 or 2)
        end
        game:GetService("Debris"):AddItem(part, math.max(dur, 1.5))
    end

    cheat.utility.spawn_impact_point = function(pos, color, size, lifetime)
        if typeof(pos) ~= "Vector3" then return end
        local parent = workspace:FindFirstChild("NoCollision") or workspace.Terrain
        local sz = tonumber(size) or 0.4
        local dur = tonumber(lifetime) or 1.5
        local p = Instance.new("Part")
        p.Anchored = true; p.CanCollide = false; p.CanQuery = false
        p.Material = Enum.Material.Neon
        p.Color = color or Color3.fromRGB(139, 77, 255)
        p.Size = Vector3.new(sz, sz, sz)
        p.Transparency = 0.15
        p.CFrame = CFrame.new(pos)
        p.Parent = parent
        local tw = TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1, Size = Vector3.zero })
        tw:Play()
        game:GetService("Debris"):AddItem(p, dur + 0.1)
    end

    cheat.utility.spawn_hit_chams = function(char, color, lifetime)
        if not char or not char.Parent then return end
        local dur = tonumber(lifetime) or 1.2
        local col = color or Color3.fromRGB(139, 77, 255)
        local hl = Instance.new("Highlight")
        hl.Adornee = char
        hl.FillColor = col
        hl.OutlineColor = col
        hl.FillTransparency = 0.25
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = Window.ScreenGui.Parent
        local tw = TweenService:Create(hl, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FillTransparency = 1, OutlineTransparency = 1 })
        tw:Play()
        game:GetService("Debris"):AddItem(hl, dur + 0.1)
    end

    cheat.utility._hitmarker_events = {}
    cheat.utility.trigger_hitmarker = function(worldPos)
        table.insert(cheat.utility._hitmarker_events, {
            pos = worldPos,
            created = tick(),
        })
    end
    
    cheat.utility.world_to_screen = function(world)
        local screen, inBounds = Camera:WorldToViewportPoint(world)
        return Vector2.new(screen.X, screen.Y), inBounds, screen.Z
    end
    -- Drawing.new silently fails to render on some executors (Delta/Solara builds return
    -- dummy objects that accept every property but draw nothing). Every visual is therefore
    -- backed by real Instances inside a ScreenGui, exposed through a Drawing-style wrapper
    -- so all existing drawing code (ESP, FOV circle, hitmarkers, crosshair, logs) keeps
    -- working untouched. All state lives in closures: iterating a wrapper only ever yields
    -- child wrappers (skeleton lines etc.), never primitives.
    local draw_gui = Instance.new("ScreenGui")
    draw_gui.Name = "VantaDraw_Overlay"
    draw_gui.IgnoreGuiInset = true -- coordinates then match WorldToViewportPoint exactly
    draw_gui.DisplayOrder = 999
    draw_gui.ResetOnSpawn = false
    do
        local ok, cg = pcall(game.GetService, game, "CoreGui")
        draw_gui.Parent = (ok and cg:FindFirstChild("RobloxGui")) or Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") or Players.LocalPlayer
    end

    local DRAW_FONT_MAP = {
        [0] = Enum.Font.SourceSans,     -- Drawing.Fonts.UI
        [1] = Enum.Font.SourceSansBold, -- Drawing.Fonts.System
        [2] = Enum.Font.Gotham,         -- Drawing.Fonts.Plex
        [3] = Enum.Font.Code,           -- Drawing.Fonts.Monospace
    }

    local function new_wrapper(dtype)
        local inst, stroke
        local filled    = false   -- Square/Circle fill mode
        local thickness = 1       -- Line/Square/Circle thickness
        local from, to            -- Line endpoints (Vector2)
        local store = {}          -- cached set-values so reads return the last assigned value

        if dtype == "Square" then
            inst = Instance.new("Frame")
            inst.BorderSizePixel = 0
            inst.BackgroundTransparency = 1
            stroke = Instance.new("UIStroke")
            stroke.Thickness = 1
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.Parent = inst
        elseif dtype == "Text" then
            inst = Instance.new("TextLabel")
            inst.BackgroundTransparency = 1
            inst.BorderSizePixel = 0
            inst.Font = Enum.Font.Code
            inst.Text = ""
        elseif dtype == "Line" then
            inst = Instance.new("Frame")
            inst.BorderSizePixel = 0
            inst.AnchorPoint = Vector2.new(0.5, 0.5)
            inst.BackgroundColor3 = Color3.new(1, 1, 1)
        elseif dtype == "Circle" then
            -- Filled=false renders as a ring (UIStroke); Filled=true as a solid disc
            inst = Instance.new("Frame")
            inst.BorderSizePixel = 0
            inst.AnchorPoint = Vector2.new(0.5, 0.5)
            inst.BackgroundTransparency = 1
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(1, 0)
            corner.Parent = inst
            stroke = Instance.new("UIStroke")
            stroke.Thickness = 1
            stroke.Parent = inst
            inst.Size = UDim2.fromOffset(8, 8)
        else
            return nil -- unsupported type: caller falls back to executor Drawing
        end
        inst.Visible = false
        inst.Parent = draw_gui

        local function apply_line_geom()
            if not (from and to) then return end
            local d = to - from
            inst.Position = UDim2.fromOffset((from.X + to.X) * 0.5, (from.Y + to.Y) * 0.5)
            inst.Size = UDim2.fromOffset(math.max(d.Magnitude, 0.1), thickness)
            inst.Rotation = math.deg(math.atan2(d.Y, d.X))
        end

        local o = {}
        setmetatable(o, {
            __index = function(_, k)
                if k == "TextBounds" then return inst.TextBounds end
                if k == "Visible" then return inst.Visible end
                if k == "Remove" then return function() inst:Destroy() end end
                return store[k]
            end,
            __newindex = function(_, k, v)
                store[k] = v
                if k == "Visible" then inst.Visible = v
                elseif k == "Color" then
                    if dtype == "Text" then inst.TextColor3 = v
                    elseif dtype == "Square" then
                        if filled then inst.BackgroundColor3 = v else stroke.Color = v end
                    elseif dtype == "Circle" then
                        if filled then inst.BackgroundColor3 = v else stroke.Color = v end
                    else inst.BackgroundColor3 = v end
                elseif k == "Transparency" then
                    if dtype == "Text" then inst.TextTransparency = v
                    elseif dtype == "Square" then
                        if filled then inst.BackgroundTransparency = v else stroke.Transparency = v end
                    elseif dtype == "Circle" then
                        if filled then inst.BackgroundTransparency = v else stroke.Transparency = v end
                    else inst.BackgroundTransparency = v end
                elseif k == "Position" then inst.Position = UDim2.fromOffset(v.X, v.Y)
                elseif k == "Size" then
                    if dtype == "Square" then inst.Size = UDim2.fromOffset(math.max(v.X, 0), math.max(v.Y, 0)) end
                elseif k == "Thickness" then
                    if dtype == "Square" then stroke.Thickness = v
                    elseif dtype == "Line" then thickness = v; apply_line_geom()
                    elseif dtype == "Circle" then stroke.Thickness = v end
                elseif k == "Filled" then
                    if dtype == "Square" then
                        filled = v
                        inst.BackgroundTransparency = v and 0 or 1
                        stroke.Thickness = v and 0 or 1
                    elseif dtype == "Circle" then
                        filled = v
                        inst.BackgroundTransparency = v and 0 or 1
                        stroke.Transparency = v and 1 or 0
                    end
                elseif k == "Text" then inst.Text = tostring(v)
                elseif k == "TextSize" then inst.TextSize = v
                elseif k == "Font" then
                    inst.Font = (typeof(v) == "EnumItem" and v) or DRAW_FONT_MAP[v] or Enum.Font.Code
                elseif k == "Outline" then inst.TextStrokeTransparency = v and 0 or 1
                elseif k == "OutlineColor" then inst.TextStrokeColor3 = v
                elseif k == "Center" then inst.AnchorPoint = Vector2.new(v and 0.5 or 0, 0)
                elseif k == "From" then from = v; apply_line_geom()
                elseif k == "To" then to = v; apply_line_geom()
                elseif k == "Radius" then
                    inst.Size = UDim2.fromOffset(math.max(v * 2, 1), math.max(v * 2, 1))
                elseif k == "ZIndex" then inst.ZIndex = v
                else store[k] = nil; rawset(o, k, v) end
            end
        })
        return o
    end

    cheat.utility.new_drawing = function(drawobj, args)
        local obj = new_wrapper(drawobj)
        if not obj then
            obj = Drawing.new(drawobj) -- unsupported type: fall back to executor Drawing
        end
        for i, v in pairs(args) do
            obj[i] = v
        end
        cheat.drawings[obj] = obj
        return obj
    end
    cheat.utility.new_hook = function(f, newf, usecclosure) LPH_NO_VIRTUALIZE(function()
        if usecclosure then
            local old; old = hookfunction(f, newcclosure(function(...)
                return newf(old, ...)
            end))
            cheat.hooks[f] = old
            return old
        else
            local old; old = hookfunction(f, function(...)
                return newf(old, ...)
            end)
            cheat.hooks[f] = old
            return old
        end
    end)() end
    local connection; connection = RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function(delta)
        for _, func in pairs(cheat.connections.heartbeats) do
            pcall(func, delta)
        end
    end))
    local connection1; connection1 = Library:Connect(RunService.RenderStepped, LPH_NO_VIRTUALIZE(function(delta)
        for _, func in pairs(cheat.connections.renderstepped) do
            -- pcall: one failing callback must not kill every drawing downstream
            pcall(func, delta)
        end
    end))
    cheat.utility.unload = function()
        connection:Disconnect()
        connection1:Disconnect()
        for key, _ in pairs(cheat.connections.heartbeats) do
            cheat.connections.heartbeats[key] = nil
        end
        for key, _ in pairs(cheat.connections.renderstepped) do
            cheat.connections.renderstepped[key] = nil
        end
        local to_remove = {}
        for k in pairs(cheat.drawings) do to_remove[#to_remove+1] = k end
        for _, k in ipairs(to_remove) do cheat.drawings[k]:Remove(); cheat.drawings[k] = nil end
        for hooked, original in pairs(cheat.hooks) do
            if type(original) == "function" then
                hookfunction(hooked, clonefunction(original))
            else
                hookmetamethod(original["instance"], original["metamethod"], clonefunction(original["func"]))
            end
        end
    end
end
task.wait()
cheat.EspLibrary = {} LPH_NO_VIRTUALIZE(function()
    local esp_table = {}
    local workspace = cloneref(Workspace)
    local plrs = cloneref(Players)
    local lplr = plrs.LocalPlayer
    local success, coregui = pcall(game.GetService, game, "CoreGui")
    local container = Instance.new("Folder", (success and coregui:FindFirstChild("RobloxGui")) or lplr:WaitForChild("PlayerGui", 2) or lplr)
    esp_table = {
        container = container,
        __loaded = false,
        main_settings = {
            textSize = 14,
            textFont = Drawing.Fonts.Monospace,
            distancelimit = false,
            maxdistance = 200,
            fadetime = 1,
            infiniterange = false
        },
        main_object_settings = {
            textSize = 15,
            textFont = Drawing.Fonts.Monospace,
            distancelimit = false,
            maxdistance = 200,
            useteamcolor = false,
            teamcheck = false,
            sleepcheck = false,
            allowed = {}
        },
        settings = {
            enemy = {
                enabled = false,
                box = false,
                box_fill = false,
                realname = false,
                health = false,
                dist = false,
                weapon = false,
                skeleton = false,
                health_outline = false,
                dist_outline = false,
                box_color = { Color3.new(1, 1, 1), 1 },
                box_fill_color = { Color3.new(1, 0, 0), 0.5 },
                realname_color = { Color3.new(1, 1, 1), 1 },
                health_color = { Color3.new(1, 1, 1), 1 },
                dist_color = { Color3.new(1, 1, 1), 1 },
                weapon_color = { Color3.new(1, 1, 1), 1 },
                skeleton_color = { Color3.new(1, 1, 1), 1 },
                health_color_top = Color3.new(0, 1, 0),
                health_color_bottom = Color3.new(1, 0, 0),
                health_thickness = 2,
                health_glow_size = 5,
                dist_outline_color = Color3.new(),
                chams = false,
                chams_visible_only = false,
                chams_fill_color        = { Color3.fromRGB(255, 255, 255), 0.7 },
                chamsoutline_color      = { Color3.fromRGB(255, 255, 255), 0 },
                chams_outline           = false,
                chams_material          = "Neon",
                chams_rainbow           = false,
                chams_pulse             = false,
                chams_health_reactive   = false,
                chams_visible_split     = false,
                chams_occluded_color    = { Color3.fromRGB(255, 50, 50), 0.5 },
                chams_outline_pulse     = false,
                chams_strobe            = false,
                chams_team_color        = false,
                chams_intensity         = 0.5,   -- 0=max opacity, 0.5=natural alpha, 1=invisible
                chams_saturation        = 1.0
            },
            corpse = {
                enabled = false,
                name = true,
                distance = false,
                color = Color3.fromRGB(0, 255, 0),
                outline = false,
                outline_color = Color3.new()
            }
        }
    }
    local loaded_plrs = {}
    local camera = workspace.CurrentCamera
    local viewportsize = camera.ViewportSize
    local VERTICES = {
        _Vector3new(-1, -1, -1),
        _Vector3new(-1, 1, -1),
        _Vector3new(-1, 1, 1),
        _Vector3new(-1, -1, 1),
        _Vector3new(1, -1, -1),
        _Vector3new(1, 1, -1),
        _Vector3new(1, 1, 1),
        _Vector3new(1, -1, 1)
    }
    local skeleton_order = {
        ["LeftFoot"] = "LeftLowerLeg",
        ["LeftLowerLeg"] = "LeftUpperLeg",
        ["LeftUpperLeg"] = "LowerTorso",
        ["RightFoot"] = "RightLowerLeg",
        ["RightLowerLeg"] = "RightUpperLeg",
        ["RightUpperLeg"] = "LowerTorso",
        ["LeftHand"] = "LeftLowerArm",
        ["LeftLowerArm"] = "LeftUpperArm",
        ["LeftUpperArm"] = "UpperTorso",
        ["RightHand"] = "RightLowerArm",
        ["RightLowerArm"] = "RightUpperArm",
        ["RightUpperArm"] = "UpperTorso",
        ["LowerTorso"] = "UpperTorso",
        ["UpperTorso"] = "Head"
    }
    local esp = {}
    esp.create_obj = cheat.utility.new_drawing -- Instance-backed Drawing wrapper (see cheat.utility)
    local function isBodyPart(name)
        return name == "Head" or name:find("Torso") or name:find("Leg") or name:find("Arm") or name:find("Mi24") or name:find("Prop_") or name:find("Hull") or name:find("BTR") or name:find("Pilot")
    end
    local function getBoundingBox(parts)
        local min, max
        for i = 1, #parts do
            local part = parts[i]
            local cframe, size = part.CFrame, part.Size
            min = _Vector3zeromin(min or cframe.Position, (cframe - size * 0.5).Position)
            max = _Vector3zeromax(max or cframe.Position, (cframe + size * 0.5).Position)
        end
        local center = (min + max) * 0.5
        local front = _Vector3new(center.X, center.Y, max.Z)
        return _CFramenew(center, front), max - min
    end
    local function worldToScreen(world)
        local screen, inBounds = _WorldToViewportPoint(camera, world)
        return _Vector2new(screen.X, screen.Y), inBounds, screen.Z
    end
    local function calculateCorners(cframe, size)
        local corners = table.create(#VERTICES)
        for i = 1, #VERTICES do
            corners[i] = worldToScreen((cframe + size * 0.5 * VERTICES[i]).Position)
        end
        local min = _Vector2zeromin(camera.ViewportSize, unpack(corners))
        local max = _Vector2zeromax(Vector2.zero, unpack(corners))
        return {
            corners = corners,
            topLeft = _Vector2new(mathfloor(min.X), mathfloor(min.Y)),
            topRight = _Vector2new(mathfloor(max.X), mathfloor(min.Y)),
            bottomLeft = _Vector2new(mathfloor(min.X), mathfloor(max.Y)),
            bottomRight = _Vector2new(mathfloor(max.X), mathfloor(max.Y))
        }
    end
    local get_mainpart = function(model, modelname)
        if modelname == "corpse" then
            return _FindFirstChild(model, "UpperTorso")
        end
    end
    local identify_model = function(model, modelname)
        if not model then return false, false end
        if modelname == "corpse" and _FindFirstChildOfClass(model, "Humanoid") then
            return model.Name.."'s corpse"
        end
        return false, false
    end
    local function create_esp(player, isnpc)
        if not player then return end
        if player.ClassName == "Model" then isnpc = true end
        loaded_plrs[player] = {
            obj = {
                box_fill = esp.create_obj("Square", { Filled = true, Visible = false }),
                box = esp.create_obj("Square", { Filled = false, Thickness = 1, Visible = false }),
                realname = esp.create_obj("Text", { Center = true, Visible = false, Text = player.Name }),
                healthtext = esp.create_obj("Text", { Center = false, Visible = false }),
                health_bar_cap_top = esp.create_obj("Circle", { Visible = false, Filled = true, ZIndex = 2 }),
                health_bar_cap_bottom = esp.create_obj("Circle", { Visible = false, Filled = true, ZIndex = 2 }),
                dist = esp.create_obj("Text", { Center = true, Visible = false }),
                weapon = esp.create_obj("Text", { Center = true, Visible = false }),
            },
            chams_object = Instance.new("Highlight", container),
            chams_active = false,
            chams_original = {},
            last_chams_update = 0,
            plr_instance = player
        }
        for required, _ in next, skeleton_order do
            loaded_plrs[player].obj["skeleton_" .. required] = esp.create_obj("Line", { Visible = false })
        end
        for i = 1, 10 do
            loaded_plrs[player].obj["health_bar_" .. i] = esp.create_obj("Line", { Visible = false, Thickness = 2, ZIndex = 2 })
        end
        for i = 1, 6 do
            loaded_plrs[player].obj["health_bar_glow_" .. i] = esp.create_obj("Line", { Visible = false, ZIndex = 1 })
            loaded_plrs[player].obj["health_bar_glow_cap_top_" .. i] = esp.create_obj("Circle", { Visible = false, Filled = true, ZIndex = 1 })
            loaded_plrs[player].obj["health_bar_glow_cap_bottom_" .. i] = esp.create_obj("Circle", { Visible = false, Filled = true, ZIndex = 1 })
        end
        local plr = loaded_plrs[player]
        local obj = plr.obj
        local esp = plr.esp
        local box = obj.box
        local box_fill = obj.box_fill
        local healthtext = obj.healthtext
        local realname = obj.realname
        local dist = obj.dist
        local weapon = obj.weapon
        local cham = plr.chams_object
        local cham_original = plr.chams_original
        local settings = esp_table.settings.enemy
        local main_settings = esp_table.main_settings
        local character = isnpc and player or not isnpc and player.Character
        local head = character and _FindFirstChild(character, "Head")
        local humanoid = character and _FindFirstChildOfClass(character, "Humanoid")
        local setvis_cache = false
        local fadetime = main_settings.fadetime
        local fadethread
        function plr:forceupdate()
            fadetime = main_settings.fadetime
            local isWireframe = settings.chams_material == "Wireframe"
            cham.DepthMode = settings.chams_visible_only and 1 or 0
            cham.FillColor = settings.chams_fill_color[1]
            cham.FillTransparency = isWireframe and 1 or settings.chams_fill_color[2]
            cham.OutlineColor = settings.chamsoutline_color[1]
            cham.OutlineTransparency = settings.chams_outline and settings.chamsoutline_color[2] or 1
            box.Color = settings.box_color[1]
            box_fill.Color = settings.box_fill_color[1]
            realname.Size = main_settings.textSize
            realname.Font = main_settings.textFont
            realname.Color = settings.realname_color[1]
            realname.Outline = settings.dist_outline
            realname.OutlineColor = settings.dist_outline_color
            dist.Size = main_settings.textSize
            dist.Font = main_settings.textFont
            dist.Color = settings.dist_color[1]
            dist.Outline = settings.dist_outline
            dist.OutlineColor = settings.dist_outline_color
            weapon.Size = main_settings.textSize
            weapon.Font = main_settings.textFont
            weapon.Color = settings.weapon_color[1]
            weapon.Outline = settings.dist_outline
            weapon.OutlineColor = settings.dist_outline_color
            for required, _ in next, skeleton_order do
                local skeletonobj = obj["skeleton_" .. required]
                if skeletonobj then
                    skeletonobj.Color = settings.skeleton_color[1]
                end
            end
            box.Transparency = settings.box_color[2]
            box_fill.Transparency = settings.box_fill_color[2]
            realname.Transparency = settings.realname_color[2]
            dist.Transparency = settings.dist_color[2]
            weapon.Transparency = settings.weapon_color[2]
            for required, _ in next, skeleton_order do
                obj["skeleton_" .. required].Transparency = settings.skeleton_color[2]
            end

            for i = 1, 10 do
                if obj["health_bar_"..i] then
                    obj["health_bar_"..i].Thickness = settings.health_thickness
                end
            end
            if setvis_cache then
                cham.Enabled = settings.chams
                box.Visible = settings.box
                box_fill.Visible = settings.box_fill
                realname.Visible = settings.realname
                obj.health_bar_cap_top.Visible = settings.health
                obj.health_bar_cap_bottom.Visible = settings.health
                for i = 1, 6 do
                    if obj["health_bar_glow_"..i] then
                        obj["health_bar_glow_"..i].Visible = settings.health
                        obj["health_bar_glow_cap_top_"..i].Visible = settings.health
                        obj["health_bar_glow_cap_bottom_"..i].Visible = settings.health
                    end
                end
                for i = 1, 10 do
                    if obj["health_bar_"..i] then
                        obj["health_bar_"..i].Visible = settings.health
                    end
                end
                dist.Visible = settings.dist
                weapon.Visible = settings.weapon
                for required, _ in next, skeleton_order do
                    local skeletonobj = obj["skeleton_" .. required]
                    if (skeletonobj) then
                        skeletonobj.Visible = settings.skeleton
                    end
                end
            end
        end
        function plr:togglevis(bool, fade)
            if setvis_cache ~= bool then
                setvis_cache = bool
                if not bool then
                        for _, v in obj do v.Visible = false end
                        cham.Enabled = false
                else
                    cham.Enabled = settings.chams
                    box.Visible = settings.box
                    box_fill.Visible = settings.box_fill
                    realname.Visible = settings.realname
                    healthtext.Visible = false -- disabled for neon bar
                    obj.health_bar_cap_top.Visible = settings.health
                    obj.health_bar_cap_bottom.Visible = settings.health
                    for i = 1, 6 do
                        if obj["health_bar_glow_"..i] then 
                            obj["health_bar_glow_"..i].Visible = settings.health
                            obj["health_bar_glow_cap_top_"..i].Visible = settings.health
                            obj["health_bar_glow_cap_bottom_"..i].Visible = settings.health
                        end
                    end
                    for i = 1, 10 do
                        obj["health_bar_"..i].Visible = settings.health
                    end
                    dist.Visible = settings.dist
                    weapon.Visible = settings.weapon
                    for required, _ in next, skeleton_order do
                        local skeletonobj = obj["skeleton_" .. required]
                        if (skeletonobj) then
                            skeletonobj.Visible = settings.skeleton
                        end
                    end
                end
            end
        end
        plr.connection = cheat.utility.new_renderstepped(function(delta)
            local plr = loaded_plrs[player]
            -- cap ESP redraws at ~45 fps; drawings persist between updates
            plr._esp_acc = (plr._esp_acc or 0) + (delta or 0.016)
            if plr._esp_acc < 0.022 then return end
            plr._esp_acc = 0
            if not settings.enabled then
                return plr:togglevis(false)
            end
            character = isnpc and player or not isnpc and player.Character
            humanoid = character and _FindFirstChildOfClass(character, "Humanoid")
            head = character and _FindFirstChild(character, "Head")
            
            local is_heli = isnpc and (character.Name == "MI24V" or character.Name == "BTR80")
            if is_heli then
                local pilots = _FindFirstChild(character, "Pilots")
                head = character:FindFirstChild("CollisionPilot", true) or character:FindFirstChild("Mi24_Prop_M", true)
                humanoid = humanoid or { Health = character:GetAttribute("Health") or 1000, MaxHealth = 1000, Parent = character }
            end
            
            if not (character and head and humanoid and character.Parent and (head.Parent or is_heli) and (humanoid.Parent or is_heli)) then
                if main_settings.infiniterange and not isnpc then
                    local res = (function()
                        local rp_plr = _FindFirstChild(ReplicatedStorage.Players, player.Name)
                        local plrstatus = rp_plr and _FindFirstChild(rp_plr, "Status")
                        local worldpos = plrstatus and _FindFirstChild(plrstatus, "UAC") and _FindFirstChild(plrstatus, "UAC"):GetAttribute("LastVerifiedPos")
                        local screenpos, onscreen = typeof(worldpos) == "Vector3" and worldToScreen(worldpos)
                        if not (onscreen) then return false end
                        realname.Position = screenpos
                        realname.Text = player.Name .. " ["..mathround((worldpos - camera.CFrame.p).Magnitude / 3).."]"
                        return true
                    end)();
                    plr:togglevis(false)
                    realname.Visible = res
                    return
                else
                    realname.Visible = false
                    return plr:togglevis(false)
                end
            end
            local _, onScreen = _WorldToViewportPoint(camera, head.Position)
            if not onScreen then
                return plr:togglevis(false)
            end
            local humanoid_distance = (camera.CFrame.p - head.Position).Magnitude
            local humanoid_health = humanoid.Health
            
            if plr.last_health and humanoid_health < plr.last_health then
                local hitmarker_recent = cheat.utility.last_hitmarker_tick and (tick() - cheat.utility.last_hitmarker_tick < 0.25)
                if hitmarker_recent and Library.Flags.killeffect then
                    cheat.utility.spawn_kill_effect(head.Position)
                end
            end
            plr.last_health = humanoid_health
            
            if humanoid_health <= 0 then
                if not plr.was_dead then
                    plr.was_dead = true
                end
                return plr:togglevis(false)
            else
                plr.was_dead = false
            end
            local humanoid_max_health = humanoid.MaxHealth
            local corners do
                if plr.last_character ~= character then
                    plr.last_character = character
                    plr.body_parts = {}
                    plr._skel_parts = nil
                    local check_descendants = isnpc and (character.Name == "MI24V" or character.Name == "BTR80")
                    local parts_to_check = check_descendants and character:GetDescendants() or character:GetChildren()
                    for _, part in parts_to_check do
                        if _IsA(part, "BasePart") and isBodyPart(part.Name) then
                            plr.body_parts[#plr.body_parts + 1] = part
                        end
                    end
                end
                local cache = plr.body_parts
                if not cache or #cache <= 0 then return plr:togglevis(false) end
                corners = calculateCorners(getBoundingBox(cache))
            end
            plr:togglevis(true)
            cham.Adornee = character
            
            
            do
                local pos = corners.topLeft
                local size = corners.bottomRight - corners.topLeft
                box.Position = pos
                box.Size = size
                box_fill.Position = pos
                box_fill.Size = size
            end
            do
                local min_healthbar_height = 5
                local healthbar_top_y = corners.topLeft.Y
                if (corners.bottomLeft.Y - corners.topLeft.Y) < min_healthbar_height then
                    healthbar_top_y = corners.bottomLeft.Y - min_healthbar_height
                end
                local top_text_y = math.min(corners.topLeft.Y, healthbar_top_y)
                
                local pos = _Vector2new((corners.topLeft.X + corners.topRight.X) * 0.5, top_text_y) - Vector2.yAxis
                realname.Position = pos - (Vector2.yAxis * realname.TextBounds.Y) - _Vector2new(0, 2)
                realname.Text = player.Name
                realname.OutlineColor = settings.dist_outline_color
            end
            do
                local pos = (corners.bottomLeft + corners.bottomRight) * 0.5
                dist.Text = mathround(humanoid_distance / 3) .. " meters"
                dist.Position = pos
                local _cl = os.clock()
                if not plr._gun_cache_time or (_cl - plr._gun_cache_time) > 0.5 then
                    plr._gun_cache_time = _cl
                    plr._gun_cache_text = isnpc and "" or esp_table.get_gun(player)
                end
                weapon.Text = plr._gun_cache_text or ""
                weapon.Position = pos + (dist.Visible and Vector2.yAxis * dist.TextBounds.Y - _Vector2new(0, 2) or Vector2.zero)
                
                dist.OutlineColor = settings.dist_outline_color
                weapon.OutlineColor = settings.dist_outline_color
            end
            -- Neon Gradient Health Bar
            healthtext.Visible = false
            local h_percent = math.clamp(humanoid_health / humanoid_max_health, 0, 1)
            local bar_start = corners.bottomLeft - _Vector2new(6, 0)
            local bar_end = corners.topLeft - _Vector2new(6, 0)
            
            local min_healthbar_height = 5
            if (bar_start.Y - bar_end.Y) < min_healthbar_height then
                bar_end = bar_start - _Vector2new(0, min_healthbar_height)
            end
            
            local glow_color = settings.health_color_top:Lerp(settings.health_color_bottom, 0.5)
            
            for i = 1, 6 do
                local glow = obj["health_bar_glow_"..i]
                local cap_top = obj["health_bar_glow_cap_top_"..i]
                local cap_bottom = obj["health_bar_glow_cap_bottom_"..i]
                
                if settings.health and h_percent > 0 then
                    local th = (i / 6) * settings.health_glow_size
                    local tr = 0.3 - (i * 0.04)
                    
                    glow.Visible = true
                    glow.From = bar_start
                    glow.To = bar_start:Lerp(bar_end, h_percent)
                    glow.Color = glow_color
                    glow.Thickness = th
                    glow.Transparency = tr
                    
                    cap_top.Visible = true
                    cap_top.Position = bar_start:Lerp(bar_end, h_percent)
                    cap_top.Color = glow_color
                    cap_top.Radius = th / 2
                    cap_top.Transparency = tr
                    
                    cap_bottom.Visible = true
                    cap_bottom.Position = bar_start
                    cap_bottom.Color = glow_color
                    cap_bottom.Radius = th / 2
                    cap_bottom.Transparency = tr
                else
                    glow.Visible = false
                    cap_top.Visible = false
                    cap_bottom.Visible = false
                end
            end
            
            if settings.health and h_percent > 0 then
                obj.health_bar_cap_top.Visible = true
                obj.health_bar_cap_top.Position = bar_start:Lerp(bar_end, h_percent)
                obj.health_bar_cap_top.Color = settings.health_color_top:Lerp(settings.health_color_bottom, 1 - h_percent)
                obj.health_bar_cap_top.Radius = settings.health_thickness / 2

                obj.health_bar_cap_bottom.Visible = true
                obj.health_bar_cap_bottom.Position = bar_start
                obj.health_bar_cap_bottom.Color = settings.health_color_bottom
                obj.health_bar_cap_bottom.Radius = settings.health_thickness / 2
            else
                obj.health_bar_cap_top.Visible = false
                obj.health_bar_cap_bottom.Visible = false
            end
            
            for i = 1, 10 do
                local seg_line = obj["health_bar_"..i]
                if settings.health and i <= math.ceil(h_percent * 10) then
                    seg_line.Visible = true
                    local seg_start = bar_start:Lerp(bar_end, (i - 1) / 10)
                    local seg_end = bar_start:Lerp(bar_end, i / 10)
                    if i == math.ceil(h_percent * 10) then
                        seg_end = bar_start:Lerp(bar_end, h_percent)
                    end
                    seg_line.From = seg_start
                    seg_line.To = seg_end
                    local col_percent = 1 - (i / 10)
                    seg_line.Color = settings.health_color_top:Lerp(settings.health_color_bottom, col_percent)
                else
                    seg_line.Visible = false
                end
            end
            if settings.skeleton then
                if not plr._skel_parts then
                    plr._skel_parts = {}
                    for _, part in next, character:GetChildren() do
                        local parent_name = skeleton_order[part.Name]
                        if parent_name then
                            local parent_instance = _FindFirstChild(character, parent_name)
                            local line = obj["skeleton_" .. part.Name]
                            if parent_instance and line then
                                plr._skel_parts[#plr._skel_parts + 1] = { part = part, parent = parent_instance, line = line }
                            end
                        end
                    end
                end
                for i = 1, #plr._skel_parts do
                    local entry = plr._skel_parts[i]
                    if entry.part.Parent and entry.parent.Parent then
                        local part_position = _WorldToViewportPoint(camera, entry.part.Position)
                        local parent_part_position = _WorldToViewportPoint(camera, entry.parent.Position)
                        entry.line.From = _Vector2new(part_position.X, part_position.Y)
                        entry.line.To = _Vector2new(parent_part_position.X, parent_part_position.Y)
                    end
                end
            end
            cham.Adornee = character
            cham.Enabled = settings.chams
            if settings.chams then
                -- Depth mode: split overrides visible-only
                if settings.chams_visible_split then
                    cham.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                else
                    cham.DepthMode = settings.chams_visible_only
                        and Enum.HighlightDepthMode.Occluded
                        or  Enum.HighlightDepthMode.AlwaysOnTop
                end

                -- intensity 0-1: 0=fully opaque, 0.5=natural configured alpha, 1=invisible
                local _int_off = (math.clamp(settings.chams_intensity or 0.5, 0, 1) - 0.5) * 2

                -- Fill color priority: health-reactive -> visible-split -> team-color -> standard
                -- (rainbow + pulse are handled per-frame in CrazyChamsRS)
                if settings.chams_health_reactive and not settings.chams_rainbow then
                    local hp_pct = math.clamp(humanoid_health / math.max(humanoid_max_health, 1), 0, 1)
                    local sat = math.clamp(settings.chams_saturation or 1, 0, 1)
                    cham.FillColor        = Color3.fromHSV(hp_pct * (1/3), sat, 1)
                    cham.FillTransparency = math.clamp(settings.chams_fill_color[2] + _int_off, 0, 0.99)
                elseif settings.chams_visible_split then
                    local is_vis = silent_aim and silent_aim.isvisible or false
                    if is_vis then
                        cham.FillColor        = settings.chams_fill_color[1]
                        cham.FillTransparency = math.clamp(settings.chams_fill_color[2] + _int_off, 0, 0.99)
                    else
                        cham.FillColor        = settings.chams_occluded_color[1]
                        cham.FillTransparency = math.clamp(settings.chams_occluded_color[2] + _int_off, 0, 0.99)
                    end
                elseif settings.chams_team_color then
                    local tc = lplr.TeamColor
                    cham.FillColor        = tc and tc.Color or settings.chams_fill_color[1]
                    cham.FillTransparency = math.clamp(settings.chams_fill_color[2] + _int_off, 0, 0.99)
                elseif not settings.chams_rainbow and not settings.chams_pulse then
                    cham.FillColor        = settings.chams_fill_color[1]
                    cham.FillTransparency = math.clamp(settings.chams_fill_color[2] + _int_off, 0, 0.99)
                end

                -- Outline (CrazyChamsRS handles outline_pulse; set base values here)
                cham.OutlineColor        = settings.chamsoutline_color[1]
                cham.OutlineTransparency = settings.chams_outline
                    and math.clamp(settings.chamsoutline_color[2] + _int_off, 0, 0.99)
                    or 1

                -- Material pass (throttled 0.5s)
                if tick() - plr.last_chams_update >= 0.5 then
                    plr.chams_active = true
                    for _, part in pairs(character:GetDescendants()) do
                        if part:IsA("BasePart") then
                            if not cham_original[part] then
                                cham_original[part] = { Material = part.Material, Color = part.Color, Transparency = part.Transparency }
                            end
                            if settings.chams_material == "Wireframe" then
                                part.Transparency = 0.99
                            elseif settings.chams_material == "Neon" then
                                part.Material    = Enum.Material.SmoothPlastic
                                part.Color       = settings.chams_fill_color[1]
                                part.Transparency = 0.5
                            else
                                part.Material    = Enum.Material[settings.chams_material or "Neon"]
                                part.Color       = settings.chams_fill_color[1]
                                part.Transparency = 0
                            end
                            local sa = part:FindFirstChildOfClass("SurfaceAppearance")
                            if sa then sa:Destroy() end
                        end
                    end
                    plr.last_chams_update = tick()
                end
            elseif plr.chams_active then
                for _, part in pairs(character:GetDescendants()) do
                    if part:IsA("BasePart") and cham_original[part] then
                        part.Material    = cham_original[part].Material
                        part.Color       = cham_original[part].Color
                        part.Transparency= cham_original[part].Transparency
                        cham_original[part] = nil
                    end
                end
                plr.chams_active      = false
                plr.last_chams_update = 0
            end
        end)
        plr:forceupdate()
    end
    local function create_object_esp(model, modelname)
        if not model then return end
        local espname = identify_model(model, modelname)
        if not (espname) then return end
        loaded_plrs[model] = {
            obj = {
                name = esp.create_obj("Text", { Center = true, Visible = false, Text = espname }),
            }
        }
        local plr = loaded_plrs[model]
        local obj = plr.obj
        local realname = obj.name
        
        local main_settings = esp_table.main_settings
        local enemy_settings = esp_table.settings.enemy
        local corpse_settings = esp_table.settings.corpse
        
        local setvis_cache = false
        function plr:forceupdate()
            realname.Size = main_settings.textSize
            realname.Font = main_settings.textFont
            realname.Color = corpse_settings.color
            realname.Outline = corpse_settings.outline
            realname.OutlineColor = corpse_settings.outline_color
            realname.Transparency = 1
        end
        function plr:togglevis(bool)
            if setvis_cache ~= bool then
                for _, v in obj do v.Visible = bool end
                setvis_cache = bool
            end
        end
        plr.connection = cheat.utility.new_heartbeat(function(delta)
            local plr = loaded_plrs[model]
            if not corpse_settings.enabled then
                return plr:togglevis(false)
            end
            
            local mainpart = get_mainpart(model, modelname)
            local worldPos = mainpart and mainpart.Position or model:GetPivot().Position
            local position, onscreen = worldToScreen(worldPos)
            if not onscreen then
                return plr:togglevis(false)
            end
            
            local str = ""
            if corpse_settings.name then str = espname end
            if corpse_settings.distance then
                local dist = math.floor((Camera.CFrame.p - worldPos).Magnitude / 4)
                if str ~= "" then str = str .. " [" .. dist .. "m]" else str = "[" .. dist .. "m]" end
            end
            
            if str == "" then
                return plr:togglevis(false)
            end
            
            realname.Text = str
            realname.Position = position
            plr:togglevis(true)
        end)
        plr:forceupdate()
    end
    local function destroy_esp(player)
        if not loaded_plrs[player] then return end
        loaded_plrs[player].connection:Disconnect()
        for i,v in loaded_plrs[player].obj do
            v:Remove()
        end
        if loaded_plrs[player].chams_object then
            loaded_plrs[player].chams_object:Destroy()
        end
        loaded_plrs[player] = nil
    end
    function esp_table.load()
        assert(not esp_table.__loaded, "[ESP] already loaded");
        local shortcut = function(is_obj, remove, name)
            return function(model)(remove and destroy_esp or (is_obj and create_object_esp or create_esp))(model, is_obj and name or nil) end;
        end
        for i, v in next, plrs:GetPlayers() do
            if v ~= lplr then create_esp(v) end
        end
        local _aiZones = workspace:FindFirstChild("AiZones")
        local _dropped = workspace:FindFirstChild("DroppedItems")
        if _aiZones then
            for _, folder in next, _aiZones:GetChildren() do
                for _, npc in next, folder:GetChildren() do
                    create_esp(npc, true)
                end
            end
        end
        if _dropped then
            for _, item in next, _dropped:GetChildren() do
                create_object_esp(item, "corpse")
            end
        end
        esp_table.objectAdded = {
            plrs.PlayerAdded:Connect(shortcut(false, false)),
        };
        esp_table.objectRemoving = {
            plrs.PlayerRemoving:Connect(shortcut(false, true)),
        };
        if _dropped then
            esp_table.objectAdded[#esp_table.objectAdded + 1] = _dropped.ChildAdded:Connect(shortcut(true, false, "corpse"))
            esp_table.objectRemoving[#esp_table.objectRemoving + 1] = _dropped.ChildRemoved:Connect(shortcut(true, true, "corpse"))
        end
        if _aiZones then
            for _, __no in pairs(_aiZones:GetChildren()) do
                esp_table.objectAdded[#esp_table.objectAdded + 1] = __no.ChildAdded:Connect(shortcut(false, false))
                esp_table.objectRemoving[#esp_table.objectRemoving + 1] = __no.ChildRemoved:Connect(shortcut(false, true))
            end
        end
        esp_table.__loaded = true;
    end
    function esp_table.unload()
        assert(esp_table.__loaded, "[ESP] not loaded yet");
        for player, _ in next, loaded_plrs do
            destroy_esp(player)
        end
        for _, connection in next, esp_table.objectAdded do
            connection:Disconnect()
        end
        for _, connection in next, esp_table.objectRemoving do
            connection:Disconnect()
        end
        esp_table.__loaded = false;
    end
    function esp_table.get_gun(player)
        local Player = _FindFirstChild(ReplicatedStorage.Players, player.Name);
        if Player and _FindFirstChild(Player, "Status") and _FindFirstChild(Player.Status, "GameplayVariables") and _FindFirstChild(Player.Status.GameplayVariables, "EquippedTool") and Player.Status.GameplayVariables.EquippedTool.Value then
            local Equipped = Player.Status.GameplayVariables.EquippedTool.Value;
            return tostring(Equipped);
        end;
        return "None";
    end
    function esp_table.icaca()
        for _, v in loaded_plrs do
            v.last_chams_update = 0
            task.spawn(function() v:forceupdate() end)
        end
    end
    do
        local _chams_hue    = 0
        local _outline_hue  = 0
        local _strobe_phase = 0
        pcall(RunService.UnbindFromRenderStep, RunService, "CrazyChamsRS"); RunService:BindToRenderStep("CrazyChamsRS", Enum.RenderPriority.Last.Value + 2, function(delta)
            local settings = esp_table.settings and esp_table.settings.enemy
            if not settings then return end
            local anyActive = settings.chams_rainbow
                or settings.chams_pulse
                or settings.chams_outline_pulse
                or settings.chams_strobe
            if not anyActive then return end

            _chams_hue    = (_chams_hue    + delta * 0.3) % 1
            _outline_hue  = (_outline_hue  + delta * 0.5) % 1
            _strobe_phase = (_strobe_phase + delta * 12)  % (2 * math.pi)

            local sat            = math.clamp(settings.chams_saturation or 1, 0, 1)
            local rainbowColor   = Color3.fromHSV(_chams_hue,  sat, 1)
            local outlineColor   = Color3.fromHSV(_outline_hue, sat, 1)
            local pulseAlpha     = (math.sin(tick() * 3) + 1) / 2
            local strobeAlpha    = (math.sin(_strobe_phase) > 0) and 0.0 or 0.99
            local isWireframe    = settings.chams_material == "Wireframe"
            -- bidirectional: 0=max opaque, 0.5=no change to base alpha, 1=invisible
            local int_offset     = (math.clamp(settings.chams_intensity or 0.5, 0, 1) - 0.5) * 2

            for _, plrdata in next, loaded_plrs do
                local cham = plrdata.chams_object
                if not (cham and cham.Enabled) then continue end

                if settings.chams_strobe then
                    if not isWireframe then
                        cham.FillTransparency = strobeAlpha
                    end
                    if settings.chams_outline then
                        cham.OutlineTransparency = strobeAlpha
                    end
                    if settings.chams_rainbow then
                        cham.FillColor = rainbowColor
                        if settings.chams_outline then cham.OutlineColor = rainbowColor end
                    end
                    continue
                end

                if settings.chams_rainbow and not settings.chams_health_reactive then
                    cham.FillColor = rainbowColor
                end

                if settings.chams_outline_pulse and settings.chams_outline then
                    local pulse_out = (math.sin(tick() * 5) + 1) / 2
                    cham.OutlineColor        = outlineColor
                    cham.OutlineTransparency = math.clamp(pulse_out + int_offset, 0, 0.99)
                elseif settings.chams_rainbow and settings.chams_outline then
                    cham.OutlineColor = rainbowColor
                end

                if settings.chams_pulse
                    and not isWireframe
                    and not settings.chams_health_reactive
                    and not settings.chams_visible_split then
                    cham.FillTransparency = math.clamp(pulseAlpha + int_offset, 0, 0.99)
                end
            end
        end)
    end
    cheat.EspLibrary = esp_table
end)()

-- These are declared upfront so the UI callbacks and GC loop share them
local norecoil         = false
local nobob            = false
local instantaim       = false
local forceauto        = false
local packetautoshoot  = false
local packetpred       = false
local packetscan       = false
local packetthruscan   = false
local shootspeed       = 1
local instant_equip    = false
local rapid_fire       = false
local rapid_fire_delay = 0.05
local original_recoils = {}

-- Coincide-ported shared state (kept in a single table to preserve Luau local limit)
local coincide = {
    remove_sway = false,
    remove_tilt = false,
    remove_move_anim = false,
    remove_occlusions = false,
    force_ads = false,
    remove_weight = false,
    anti_drown = false,
    ragebot = false,
    autowall = false,
    killaura = false,
    killaura_dist = 8,
    spiderman = false,
    spiderman_speed = 15,
    resolve_pitch = false,
    aa_pitch_mode = "None",
    aa_visualize_pitch = false,
    enemy_tracers = false,
    ug_manip = false,
    team_check = false,
    ranged_weapon_default = nil,
    material_ballistics = nil,
    projectile_ignore = nil,
    current_bullet_velocity = 1000,
    ac_hooked = setmetatable({}, { __mode = "k" }),
    aura_times = setmetatable({}, { __mode = "k" }),
    dropped_world = {},
    target_hud_gui = nil,
}

-- CharacterController AC scanner (Coincide PD.ACBypass)
do
    local function ac_scan()
        if type(getgc) ~= "function" or type(hookfunction) ~= "function" then return false end
        local found = false
        for _, fn in ipairs(getgc(true)) do
            if type(fn) ~= "function" or coincide.ac_hooked[fn] then continue end
            if type(islclosure) == "function" and not islclosure(fn) then continue end
            if type(isexecutorclosure) == "function" and isexecutorclosure(fn) then continue end
            local okInfo, info = pcall(debug.getinfo, fn)
            if okInfo and type(info) == "table" and type(info.source) == "string" and info.source:find("CharacterController") then
                local okConst, constants = pcall(debug.getconstants, fn)
                if okConst and type(constants) == "table" then
                    local fires_remote = false
                    for _, c in ipairs(constants) do
                        if c == "FireServer" then fires_remote = true; break end
                    end
                    if fires_remote and constants[1] == "PrimaryPart" then
                        coincide.ac_hooked[fn] = true
                        found = true
                        hookfunction(fn, function()
                            return coroutine.yield()
                        end)
                    end
                end
            end
        end
        return found
    end
    task.spawn(function()
        pcall(ac_scan)
        Library:Connect(LocalPlayer.CharacterAdded, function()
            for _ = 1, 20 do
                if pcall(ac_scan) and ac_scan() then break end
                task.wait(0.25)
            end
        end)
    end)
end

-- set while WE read ammo stats: the __namecall hook spoofs Drag/ProjectileDrop
-- to 0 for game code when silent aim is on. if checkcaller() is unreliable on
-- this executor our own reads get zeroed too, wrecking travel-time/drop math
local manip_stats_reading = false

-- Autowall / Material penetration helper (Coincide CanPenetrate)
local function get_bullet_pen_stats()
    local rp = ReplicatedStorage:FindFirstChild("Players")
    local folder = rp and rp:FindFirstChild(LocalPlayer.Name)
    local status = folder and folder:FindFirstChild("Status")
    local vars = status and status:FindFirstChild("GameplayVariables")
    local eq = vars and vars:FindFirstChild("EquippedTool")
    local tool = eq and eq.Value
    if not tool then return coincide.current_bullet_velocity, 0.013, nil end
    local ammo
    for _, obj in ipairs(tool:GetDescendants()) do
        if obj.Name == "LoadedAmmo" then
            ammo = obj:GetChildren()[1]
            if ammo then break end
        end
    end
    local ammoType = ammo and ammo:GetAttribute("AmmoType")
    local ammoTypes = ReplicatedStorage:FindFirstChild("AmmoTypes")
    local cfg = ammoType and ammoTypes and ammoTypes:FindFirstChild(ammoType)
    local speed = cfg and cfg:GetAttribute("MuzzleVelocity") or coincide.current_bullet_velocity
    manip_stats_reading = true
    local drag = cfg and cfg:GetAttribute("Drag") or 0.013
    manip_stats_reading = false
    return tonumber(speed) or 1000, tonumber(drag) or 0.013, cfg
end

local function can_penetrate(origin, part, autowall)
    if not part or not part.Parent then return false end
    if autowall and coincide.material_ballistics == nil then
        local ok, ut = pcall(function()
            return require(ReplicatedStorage.Modules.UniversalTables).UniversalTable
        end)
        coincide.material_ballistics = (ok and ut and ut.MaterialBallistics) or false
        coincide.projectile_ignore = ok and ut and ut.GlobalIgnoreListProjectile
    end
    local power = 0
    if autowall and coincide.material_ballistics then
        local _, _, bstats = get_bullet_pen_stats()
        power = bstats and tonumber(bstats:GetAttribute("ArmorPen")) or 0
    end
    local character = part.Parent
    local dir = part.Position - origin
    if dir.Magnitude <= 0 then return false end
    dir = dir.Unit

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.CollisionGroup = "WeaponRay"
    local filter = {}
    if LocalPlayer.Character then filter[#filter + 1] = LocalPlayer.Character end
    if Camera then filter[#filter + 1] = Camera end
    if type(coincide.projectile_ignore) == "table" then
        for _, obj in ipairs(coincide.projectile_ignore) do
            if typeof(obj) == "Instance" then filter[#filter + 1] = obj end
        end
    else
        local nc = workspace:FindFirstChild("NoCollision")
        if nc then filter[#filter + 1] = nc end
    end
    params.FilterDescendantsInstances = filter

    local exitParams = RaycastParams.new()
    exitParams.FilterType = Enum.RaycastFilterType.Include
    exitParams.IgnoreWater = true
    exitParams.CollisionGroup = "WeaponRay"

    for _ = 1, 40 do
        local remaining = (part.Position - origin).Magnitude + part.Size.Magnitude
        local res = workspace:Raycast(origin, dir * remaining, params)
        if not res then return false end
        if res.Instance:IsDescendantOf(character) then return true end
        if not autowall or power <= 0 or not coincide.material_ballistics or res.Instance:GetAttribute("NoPen") then
            return false
        end
        exitParams.FilterDescendantsInstances = { res.Instance }
        local exitRes = workspace:Raycast(res.Position + dir * 5, -dir * 5, exitParams)
        if not exitRes then return false end
        local mat = coincide.material_ballistics[exitRes.Material.Name]
        if not mat then return false end
        local thickness = (exitRes.Position - res.Position).Magnitude
        local resistance = res.Instance:GetAttribute("PenResistance")
        local strength = tonumber(resistance or mat.StrengthPerStud)
        if not strength then return false end
        power -= strength * thickness
        if power <= 0 then return false end
        origin = exitRes.Position + dir * 0.03
    end
    return false
end

-- Styled beam tracer helper (supports Flat, Classic, Lightning, Laser, Energy, Strand)
local function spawn_styled_beam(origin, destination, c1, c2, style, lifetime)
    if typeof(origin) ~= "Vector3" or typeof(destination) ~= "Vector3" then return end
    local vfx = workspace:FindFirstChild("VFX")
    local nc = workspace:FindFirstChild("NoCollision")
    local parent = (vfx and vfx:FindFirstChild("VMs")) or nc or workspace

    local a = Instance.new("Part")
    local b = Instance.new("Part")
    local a0 = Instance.new("Attachment", a)
    local a1 = Instance.new("Attachment", b)
    for _, p in ipairs({ a, b }) do
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.Transparency = 1
        p.Size = Vector3.one * 0.05
        p.Parent = parent
    end
    a.Position = origin
    b.Position = destination

    local colSeq = ColorSequence.new({
        ColorSequenceKeypoint.new(0, c1 or Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(1, c2 or c1 or Color3.new(1, 1, 1)),
    })
    local beam = Instance.new("Beam", a)
    beam.Brightness = 5
    beam.Color = colSeq
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.Attachment0 = a0
    beam.Attachment1 = a1
    beam.FaceCamera = true
    beam.TextureSpeed = 10
    beam.Transparency = NumberSequence.new(0)

    if style == "Flat" then
        beam.Texture = ""; beam.TextureLength = 1; beam.TextureMode = Enum.TextureMode.Stretch
        beam.Width0 = 0.1; beam.Width1 = 0.1
    elseif style == "Classic" then
        beam.Texture = "http://www.roblox.com/asset/?id=446111271"; beam.TextureLength = 12
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.5; beam.Width1 = 0.5; beam.ZOffset = -1
    elseif style == "Lightning" then
        beam.Texture = "rbxassetid://7151778302"; beam.TextureLength = 3
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.5; beam.Width1 = 0.5
    elseif style == "Laser" then
        beam.Texture = "rbxassetid://18654087326"; beam.TextureLength = 1
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.2; beam.Width1 = 0.2
    elseif style == "Energy" then
        beam.Texture = "rbxassetid://13832105797"; beam.TextureLength = 1
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.25; beam.Width1 = 0.25
    elseif style == "Strand" then
        beam.Texture = "rbxassetid://119094363918228"; beam.TextureLength = 5
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.2; beam.Width1 = 0.2
    else
        beam.Texture = ""; beam.TextureLength = 1; beam.TextureMode = Enum.TextureMode.Stretch
        beam.Width0 = 0.1; beam.Width1 = 0.1
    end

    local ts = game:GetService("TweenService")
    ts:Create(beam, TweenInfo.new(5, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { TextureSpeed = 2 }):Play()
    task.delay(lifetime or 1, function()
        if not beam or not beam.Parent then return end
        local fade = ts:Create(beam, TweenInfo.new(0.5, Enum.EasingStyle.Quint), {
            Width0 = 0, Width1 = 0, TextureSpeed = 1, Brightness = 0,
        })
        fade:Play()
        fade.Completed:Connect(function()
            if a and a.Parent then a:Destroy() end
            if b and b.Parent then b:Destroy() end
        end)
    end)
end

-- Manipulation / shot-validation helpers: the corner scan treats cover inside the
-- current ammo's ArmorPen budget as clear, chains a second hop around thick cover,
-- and builds intercept solutions the server trajectory can actually land.
local manip_exit_params = RaycastParams.new()
manip_exit_params.FilterType = Enum.RaycastFilterType.Include
manip_exit_params.IgnoreWater = true
manip_exit_params.CollisionGroup = "WeaponRay"

local manip_feas_params = RaycastParams.new()
manip_feas_params.FilterType = Enum.RaycastFilterType.Exclude
manip_feas_params.IgnoreWater = true
manip_feas_params.CollisionGroup = "WeaponRay"

local manip_claim_params = RaycastParams.new()
manip_claim_params.FilterType = Enum.RaycastFilterType.Include
manip_claim_params.IgnoreWater = true

-- internal-validation raycast params (feasibility sim, entry claim, scans, etc.):
-- registered here as each params object is declared, and checked by the __namecall
-- raycast hook so internal raycasts are never fabricated into target hits
local manip_internal_rparams = {
    [manip_exit_params] = true, [manip_feas_params] = true, [manip_claim_params] = true,
}

local manip_ballistics  = nil
local manip_pen_power   = 0
local manip_ball_speed  = 1000
local manip_ball_drop   = 0
local manip_ball_drag   = 0
local manip_inflight_til = 0
local manip_pen_cache_t = 0
local manip_deep_next   = 0
local manip_scan_next   = 0
local manip_feas_next   = 0
local manip_last_scan_sig    = nil
local manip_last_scan_failed = false
local manip_pen_checks      = 0
local manip_last_vel_t      = 0
local manip_last_vel_target = nil
local manip_candidates  = {}

local function manip_get_ballistics()
    if manip_ballistics == nil then
        manip_ballistics = false
        local ok, ut = pcall(function()
            return require(ReplicatedStorage.Modules.UniversalTables).UniversalTable
        end)
        if ok and ut then
            manip_ballistics = ut.MaterialBallistics or false
        end
    end
    return manip_ballistics
end

local function manip_refresh_pen_power()
    if tick() - manip_pen_cache_t < 0.25 then return manip_pen_power end
    local ok, speed, drag, cfg = pcall(get_bullet_pen_stats)
    if ok and cfg then
        manip_pen_cache_t = tick()
    else
        manip_pen_cache_t = tick() - 0.15 -- retry in ~0.1s, don't cache the fallback
    end
    manip_pen_power  = (ok and cfg and tonumber(cfg:GetAttribute("ArmorPen"))) or 0
    manip_ball_speed = (ok and tonumber(speed)) or 1000
    manip_stats_reading = true
    local _drop_val = ok and cfg and tonumber(cfg:GetAttribute("ProjectileDrop"))
    manip_stats_reading = false
    manip_ball_drop  = _drop_val or 0
    manip_ball_drag  = (ok and tonumber(drag)) or 0
    manip_get_ballistics()
    return manip_pen_power
end

local function manip_can_shoot_through(hit, dir, power)
    -- per-frame budget: pen checks are 2 raycasts each, don't let scans spam them
    manip_pen_checks = manip_pen_checks + 1
    if manip_pen_checks > 10 then return false end
    if power <= 0 or not manip_ballistics then return false end
    local inst = hit.Instance
    if inst:GetAttribute("NoPen") then return false end
    manip_exit_params.FilterDescendantsInstances = { inst }
    local exitRes = workspace:Raycast(hit.Position + dir * 5, -dir * 5, manip_exit_params)
    if not exitRes then return false end
    local mat = manip_ballistics[exitRes.Material.Name]
    if not mat then return false end
    local thickness = (exitRes.Position - hit.Position).Magnitude * 1.1
    local strength = tonumber(inst:GetAttribute("PenResistance") or mat.StrengthPerStud)
    if not strength then return false end
    return power - strength * thickness > power * 0.15
end

-- target velocity for lead prediction
local function manip_get_root_velocity(model)
    if not model then return Vector3.zero end
    local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not root then
        for _, p in ipairs(model:GetChildren()) do
            if p:IsA("BasePart") then root = p break end
        end
    end
    local v = root and root.AssemblyLinearVelocity
    if typeof(v) == "Vector3" then return v end
    return Vector3.zero
end

-- intercept: lead the target by velocity and compensate drop over the real flight
-- time, iterated so lead and drop converge
local function manip_travel_time(dist)
    local sp = (manip_ball_speed > 0) and manip_ball_speed or 1000
    local dr = manip_ball_drag
    local t
    if dr and dr > 0 then
        -- exponential-decay flight: t = (e^(drag*dist) - 1) / (drag * v0)
        local x = math.min(dr * dist, 3.0)
        t = (math.exp(x) - 1) / (dr * sp)
    else
        t = dist / sp
    end
    if t ~= t or t < 0 then t = dist / sp end
    if t > 2.0 then t = 2.0 end
    return t
end

local function manip_aim_solution(origin, target_pos, target_vel)
    local aim = target_pos
    for _ = 1, 3 do
        local t = manip_travel_time((aim - origin).Magnitude)
        if t ~= t or t <= 0 or t > 4 then break end
        aim = target_pos + target_vel * t
        local drop = math.abs(manip_ball_drop or 0) * t * t
        if drop ~= drop then drop = 0 end
        if drop > 6 then drop = 6 end
        aim = aim + Vector3.new(0, drop, 0)
    end
    return aim
end

local function manip_set_feas_filter()
    local filter = {}
    if LocalPlayer.Character then filter[#filter + 1] = LocalPlayer.Character end
    if Camera then filter[#filter + 1] = Camera end
    local nc = workspace:FindFirstChild("NoCollision")
    if nc then filter[#filter + 1] = nc end
    manip_feas_params.FilterDescendantsInstances = filter
end

-- does the REAL server trajectory (origin -> aim point) actually reach the target,
-- clear or penetrable within the current ammo budget? prevents impossible claims
coincide._manip_is_other_character = function(inst, target_model)
    local o = inst and inst.Parent
    for _ = 1, 5 do
        if not o then break end
        if o == target_model then return false end
        if o:IsA("Model") and o:FindFirstChildOfClass("Humanoid") then return true end
        o = o.Parent
    end
    return false
end

local function manip_shot_feasible(origin, aim_pos, target_model)
    local dir = aim_pos - origin
    local dist = dir.Magnitude
    if dist <= 0 then return false end
    dir = dir / dist
    manip_set_feas_filter()
    local pos = origin
    local budget = manip_pen_power
    local power = budget
    for _ = 1, 6 do
        local remaining = dist - (pos - origin).Magnitude
        if remaining <= 0 then return true end
        local hit = workspace:Raycast(pos, dir * remaining, manip_feas_params)
        if not hit then return true end
        if hit.Instance and hit.Instance:IsDescendantOf(target_model) then return true end
        if coincide._manip_is_other_character(hit.Instance, target_model) then return false end
        if power <= 0 or not manip_ballistics then return false end
        if hit.Instance:GetAttribute("NoPen") then return false end
        manip_exit_params.FilterDescendantsInstances = { hit.Instance }
        local exitRes = workspace:Raycast(hit.Position + dir * 5, -dir * 5, manip_exit_params)
        if not exitRes then return false end
        local mat = manip_ballistics[exitRes.Material.Name]
        if not mat then return false end
        local thickness = (exitRes.Position - hit.Position).Magnitude * 1.1
        local strength = tonumber(hit.Instance:GetAttribute("PenResistance") or mat.StrengthPerStud)
        if not strength then return false end
        power = power - strength * thickness
        -- 25% reserve: the server's pen sim is stricter than the raw table, and
        -- borderline layers are exactly what gets claims invalidated
        if power <= budget * (0.35 + math.min(0.15, dist / 2000)) then return false end
        pos = exitRes.Position + dir * 0.03
    end
    return false
end

-- same multi-layer walk as the feasibility sim, but returns the pen power LEFT
-- after all layers (-1 = blocked). used to score candidate aim parts by route
-- safety: the highest remaining margin is the least likely to invalid.
local function manip_pen_remaining(origin, aim_pos, target_model)
    local dir = aim_pos - origin
    local dist = dir.Magnitude
    if dist <= 0 then return -1 end
    dir = dir / dist
    manip_set_feas_filter()
    local pos = origin
    local budget = manip_pen_power
    local power = budget
    for _ = 1, 6 do
        local remaining = dist - (pos - origin).Magnitude
        if remaining <= 0 then return power end
        local hit = workspace:Raycast(pos, dir * remaining, manip_feas_params)
        if not hit then return power end
        if hit.Instance and hit.Instance:IsDescendantOf(target_model) then return power end
        if coincide._manip_is_other_character(hit.Instance, target_model) then return -1 end
        if power <= 0 or not manip_ballistics then return -1 end
        if hit.Instance:GetAttribute("NoPen") then return -1 end
        manip_exit_params.FilterDescendantsInstances = { hit.Instance }
        local exitRes = workspace:Raycast(hit.Position + dir * 5, -dir * 5, manip_exit_params)
        if not exitRes then return -1 end
        local mat = manip_ballistics[exitRes.Material.Name]
        if not mat then return -1 end
        local thickness = (exitRes.Position - hit.Position).Magnitude * 1.1
        local strength = tonumber(hit.Instance:GetAttribute("PenResistance") or mat.StrengthPerStud)
        if not strength then return -1 end
        power = power - strength * thickness
        if power <= budget * (0.35 + math.min(0.15, dist / 2000)) then return -1 end
        pos = exitRes.Position + dir * 0.03
    end
    return -1
end


-- parts a damage claim is accepted on (helis included)
local manip_body_parts = {
    Head = true, FaceHitBox = true, HeadTopHitbox = true,
    UpperTorso = true, LowerTorso = true, HumanoidRootPart = true,
    LeftFoot = true, LeftLowerLeg = true, LeftUpperLeg = true,
    LeftHand = true, LeftLowerArm = true, LeftUpperArm = true,
    RightFoot = true, RightLowerLeg = true, RightUpperLeg = true,
    RightHand = true, RightLowerArm = true, RightUpperArm = true,
    Torso = true, ["Left Arm"] = true, ["Right Arm"] = true,
    ["Left Leg"] = true, ["Right Leg"] = true,
    CollisionPilot = true, Mi24_Prop_M = true,
}

-- fire-result feedback: pending claims are resolved against real HP drops;
-- consecutive silent rejects trigger a backoff that blocks non-visible claims
local manip_fire_log   = nil
-- assigned once silent_aim exists; called on rejected claims so the cached
-- feasibility verdict is dropped and the next shot must re-verify
local manip_on_reject = nil
local manip_invalid_ct = 0
local manip_ok_streak  = 0
local manip_backoff_til = 0
local manip_last_backoff_t = 0

-- probe gating: the FIRST non-visible shot on a new route (aim part + 5-stud
-- origin cell) is a probe. full-auto only continues once that probe lands;
-- a rejected probe blacklists the route for 6s. caps invalids at 1 per route
-- instead of a stream of them while a bad angle is being sprayed down
coincide._manip_probe_routes = setmetatable({}, { __mode = "k" })
-- returns 0 = hold fire, 1 = fire as probe (+key), 2 = route validated (+key)
coincide._manip_probe_gate = function(hum, part_name, origin)
    if not hum or not origin then return 2, nil end
    local st = coincide._manip_probe_routes[hum]
    if not st then st = {}; coincide._manip_probe_routes[hum] = st end
    local _c = 5
    local key = part_name .. "|" .. math.floor(origin.X / _c) .. "," .. math.floor(origin.Y / _c) .. "," .. math.floor(origin.Z / _c)
    if st.bad_key == key and tick() < (st.bad_until or 0) then return 0, key end
    if st.pending_key == key then
        if tick() < (st.pending_until or 0) then return 0, key end
        st.pending_key = nil -- probe window expired unresolved: allow a fresh probe
    end
    if st.ok_key == key then return 2, key end
    return 1, key
end
coincide._manip_probe_mark = function(hum, key, until_t)
    if not hum or not key then return end
    local st = coincide._manip_probe_routes[hum]
    if not st then st = {}; coincide._manip_probe_routes[hum] = st end
    st.pending_key = key
    st.pending_until = until_t
end

local function manip_is_backoff()
    return tick() < manip_backoff_til
end

local function manip_check_fire_result()
    local f = manip_fire_log
    if not f then return end
    local hum = f.hum
    if not (hum and hum.Parent) then
        if f.probe and f.hum then local st = coincide._manip_probe_routes[f.hum]; if st then st.pending_key = nil end end
        manip_fire_log = nil return
    end
    local hp = hum.Parent:GetAttribute("Health") or hum.Health
    if hp < f.hp then
        -- landed
        manip_invalid_ct = 0
        manip_ok_streak = manip_ok_streak + 1
        if f.hum then
            local st = coincide._manip_probe_routes[f.hum]
            if st and (f.probe or st.pending_key) then
                st.ok_key = f.route_key or st.pending_key
                st.pending_key = nil
            end
        end
        manip_fire_log = nil
        return
    end
    if tick() - f.tick > (f.window or 0.9) then
        -- claim never registered on the server (window covers HP replication lag,
        -- otherwise landed shots false-reject and backoff stops us firing)
        manip_invalid_ct = manip_invalid_ct + 1
        manip_ok_streak = 0
        if manip_on_reject then manip_on_reject() end
        if manip_invalid_ct >= 2 then
            local _bdur = (tick() - manip_last_backoff_t < 10) and 4 or 2
            manip_last_backoff_t = tick()
            manip_backoff_til = tick() + _bdur
            manip_invalid_ct = 0
        end
        if f.probe and f.route_key and f.hum then
            local st = coincide._manip_probe_routes[f.hum]
            if st then st.bad_key = f.route_key; st.bad_until = tick() + 6; st.pending_key = nil end
        end
        manip_fire_log = nil
    end
end


-- Resolve desync
local resolve_desync   = false

-- Anti-aim
local aa_enabled              = false
local aa_mode                 = "Reverse"
local aa_yaw_offset           = 0
local aa_pitch_value          = 0
local fake_lag_enabled        = false
local fake_lag_interval       = 0.4
local visualize_server_pos    = false
local visualize_color         = Color3.fromRGB(255,50,50)
local visualize_transparency  = 0
local aa_custom_offset        = false
local aa_custom_offset_radius = 0.5
local aa_floor_clip           = false
local aa_floor_clip_depth     = 3
local _aa_up_v3               = Vector3.new(0,0.2,0)
local _aa_floor_v3            = Vector3.new(0,-3,0)
local _aa_custom_rp           = RaycastParams.new()
manip_internal_rparams[_aa_custom_rp] = true
local _aa_custom_filter       = {nil, nil}
_aa_custom_rp.FilterType      = Enum.RaycastFilterType.Exclude
_aa_custom_rp.IgnoreWater     = true
_aa_custom_filter[2]          = Camera
local ug_resolver_enabled     = false
local ug_resolver_holding     = false
local ug_resolver_depth       = 30
local ug_resolver_entry_cf    = nil  -- real above-ground CFrame when X was pressed

-- TP Kill state
local tpkill_enabled      = false
local tpkill_height       = 200
local _tpkill_h_v3        = Vector3.new(0,200,0)
local _tpkill_plat_v3     = Vector3.new(0,-3.5,0)
local tpkill_start_time   = 0
local tpkill_last_used    = 0
local tpkill_original_cf  = nil
local current_tp_target   = nil
local fake_platform       = nil
local tpkill_show_bar     = false
local tpkill_autolook     = false
local tpkill_autotbot     = false

-- Hit logs
cheat.hitlogs_enabled     = false
cheat.hitlogs_valid_color = Color3.fromRGB(0,200,100)
cheat.hitlogs_invalid_color=Color3.fromRGB(200,80,80)
cheat.hitlogs_font        = 2
cheat.hitlogs_size        = 14
cheat.hitlogs_y           = 400
cheat.hitlogs_list        = {}
cheat.hitlogs             = { pending = {}, active = {} }

-- Volume accessors used in __namecall
cheat._gun_sounds_volume = function()
    return Library and Library.Flags.snd_gs_vol or 100
end
cheat._hitmarker_sounds_volume = function()
    return Library and Library.Flags.snd_hs_vol or 100
end

-- World globals (shared with __newindex hook)
local globals = {
    EnableTime    = false,
    Time          = 12,
    noshadows     = false,
    gradientenabled = false,
    fov_enabled   = false,
    zoom_enabled  = false,
}

-- Flying/TP state tracker
cheat.is_dead_or_respawning = false
cheat.last_fly_or_tp_time   = 0
cheat.real_CFrame           = nil
cheat.is_flying_or_tp = function()
    local tp_active  = Library.Flags.tpkill_on
    local fly_active = Library.Flags.fly_on
    if tp_active or fly_active then
        cheat.last_fly_or_tp_time = tick()
        cheat.real_CFrame = nil
        return true
    elseif cheat.last_fly_or_tp_time > 0 and (tick()-cheat.last_fly_or_tp_time < 1.2) then
        cheat.real_CFrame = nil
        return true
    end
    return false
end


-- UG Resolver — position is driven by the AA heartbeat via ug_resolver_holding flag
local function UGRESOLVER() end

local vischeck_params = RaycastParams.new()
vischeck_params.FilterType = Enum.RaycastFilterType.Exclude
manip_internal_rparams[vischeck_params] = true

local function is_pos_visible(posfrom, posto, target)
    local target_part = silent_aim and silent_aim.target_part
    if not (target and target_part) then return false end
    local char = LocalPlayer.Character
    local nc   = workspace:FindFirstChild("NoCollision")
    vischeck_params.FilterDescendantsInstances = { nc, Camera, char }
    local castresults = workspace:Raycast(posfrom, posto-posfrom, vischeck_params)
    return (
        castresults and castresults.Instance and castresults.Instance:IsDescendantOf(target) or
        not (castresults and castresults.Instance)
    )
end

local function predict_velocity(Origin, Destination, DestinationVelocity, ProjectileSpeed)
    local Distance  = (Destination-Origin).Magnitude
    local TimeToHit = Distance/ProjectileSpeed
    local Predicted = Destination + DestinationVelocity*TimeToHit
    local Delta     = (Predicted-Origin).Magnitude/ProjectileSpeed
    TimeToHit       = TimeToHit + Delta/ProjectileSpeed
    local Actual    = Destination + DestinationVelocity*TimeToHit
    return Actual
end

local function predict_drop(Origin, Destination, ProjectileSpeed, ProjectileDrop)
    if ProjectileDrop==0 then return 0 end
    local Distance  = (Destination-Origin).Magnitude
    local TimeToHit = Distance/ProjectileSpeed
    local DropTime  = ProjectileDrop * TimeToHit^2
    if DropTime ~= DropTime or Distance<=100 then return 0 end
    return DropTime
end

local silent_aim = {
    enabled          = false,
    triggerbot       = false,
    target_ai        = false,
    target_npc       = false,
    target_heli      = false,
    testwallbang     = false,
    part             = "Head",
    random_part      = false,
    fov              = false,
    fov_show         = false,
    fov_color        = Color3.new(1,1,1),
    fov_outline      = false,
    fov_size         = 100,
    fov_glow_intensity= 1,
    indicator        = false,
    indicator_text   = "",
    nospread         = false,
    instant          = false,
    corner_shoot     = false,
    corner_shoot_dist= 12.5,
    crosshair_status = false,
    manipulated             = false,
    manipulated_origin      = nil,
    manip_hop               = nil,   -- first-hop point when deep (2-hop) manipulation is active

    target_part             = nil,
    is_npc           = false,
    isvisible        = false,
    tracer           = false,
    tracer_style     = "Tracer 1",
    tracer_color     = Color3.new(1,1,1),
    tracer_color2    = Color3.new(0,0.5,1),
    tracer_thickness = 0.5,
    tracer_lifetime  = 1,
    tipanel_x        = 20,
    tipanel_y        = 350,
    target_line      = false,
    triggerbot_manipulation = false,
}
manip_on_reject = function()
    silent_aim.manip_shot_ok = false
end

-- reusable raycast params/filter for is_triggerable — avoids a RaycastParams +
-- filter-table allocation on every triggerbot candidate
local _gct_trig_rp = RaycastParams.new()
_gct_trig_rp.FilterType = Enum.RaycastFilterType.Exclude
manip_internal_rparams[_gct_trig_rp] = true
local _gct_trig_filter = {nil, nil, nil}
local function get_closest_target(usefov, fov_size, aimpart, npc, target_heli, require_triggerable, allow_manip, manip_origin)
    local is_visible_fn = cheat.utility.is_visible
    aimpart   = aimpart or silent_aim.part or "Head"
    usefov    = usefov ~= nil and usefov or silent_aim.fov
    fov_size  = fov_size or silent_aim.fov_size or 100
    npc       = npc ~= nil and npc or silent_aim.target_npc
    local heli = target_heli ~= nil and target_heli or silent_aim.target_heli
    allow_manip  = allow_manip ~= nil and allow_manip or silent_aim.corner_shoot
    manip_origin = manip_origin ~= nil and manip_origin or silent_aim.manipulated_origin

    local ermm_part, isnpc = nil, false
    local maximum_distance = usefov and fov_size or math.huge
    local mousepos = Vector2.new(Mouse.X, Mouse.Y)

    local function is_triggerable(parent, part)
        if is_visible_fn(Camera.CFrame, parent, part) then return true end
        if allow_manip and manip_origin then
            _gct_trig_filter[1] = LocalPlayer.Character
            _gct_trig_filter[2] = Camera
            _gct_trig_filter[3] = workspace:FindFirstChild("NoCollision")
            _gct_trig_rp.FilterDescendantsInstances = _gct_trig_filter
            local res = workspace:Raycast(manip_origin, part.Position-manip_origin, _gct_trig_rp)
            if not res or (res.Instance and res.Instance:IsDescendantOf(parent)) then return true end
        end
        return false
    end

    LPH_NO_VIRTUALIZE(function()
        if npc then
            local aiZones = workspace:FindFirstChild("AiZones")
            if aiZones then
                for _, zone in pairs(aiZones:GetChildren()) do
                    for _, npcs in pairs(zone:GetChildren()) do
                        local part = npcs:FindFirstChild(aimpart)
                        local is_heli = false
                        if heli and (npcs.Name=="MI24V" or npcs.Name=="BTR80") then
                            is_heli = true
                            part = npcs:FindFirstChild("CollisionPilot",true) or npcs:FindFirstChild("Mi24_Prop_M",true)
                        end
                        if not is_heli and (npcs.Name=="MI24V" or npcs.Name=="BTR80") then continue end
                        local humanoid = npcs:FindFirstChildOfClass("Humanoid")
                        if part and (is_heli or (humanoid and humanoid.Health>0)) then
                            if (Camera.CFrame.p-part.Position).Magnitude < 2500 then
                                local position, onscreen = Camera:WorldToViewportPoint(part.Position)
                                local distance = (Vector2.new(position.X,position.Y-GuiInset.Y)-mousepos).Magnitude
                                if (usefov and onscreen or not usefov) and distance < maximum_distance then
                                    if require_triggerable then
                                        if is_triggerable(npcs, part) then
                                            ermm_part = part; maximum_distance = distance; isnpc = true
                                        end
                                    else
                                        ermm_part = part; maximum_distance = distance; isnpc = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        for _, plr in Players:GetPlayers() do
            if coincide.team_check and LocalPlayer.Team ~= nil and plr.Team ~= nil and plr.Team == LocalPlayer.Team then
                continue
            end
            local character = plr.Character
            if plr~=LocalPlayer and character then
                local part = character:FindFirstChild(aimpart)
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                if part and humanoid and humanoid.Health>0 then
                    local position, onscreen = Camera:WorldToViewportPoint(part.Position)
                    local distance = (Vector2.new(position.X,position.Y-GuiInset.Y)-mousepos).Magnitude
                    if (usefov and onscreen or not usefov) and distance<=maximum_distance then
                        if require_triggerable then
                            if is_triggerable(character, part) then
                                ermm_part=part; maximum_distance=distance; isnpc=false
                            end
                        else
                            ermm_part=part; maximum_distance=distance; isnpc=false
                        end
                    end
                end
            end
        end
    end)()
    return ermm_part, isnpc
end

local function make_beam(Origin, Position, Color, Thickness)
    local part1 = Instance.new("Part", workspace.NoCollision)
    local part2 = Instance.new("Part", workspace.NoCollision)
    part1.Position=Origin;   part2.Position=Position
    part1.Transparency=1;    part2.Transparency=1
    part1.CanCollide=false;  part2.CanCollide=false
    part1.Size=Vector3.zero; part2.Size=Vector3.zero
    part1.Anchored=true;     part2.Anchored=true
    local oa = Instance.new("Attachment",part1)
    local pa = Instance.new("Attachment",part2)
    local Beam = Instance.new("Beam", workspace.NoCollision)
    Beam.Name="Beam"
    Beam.Color=ColorSequence.new{ColorSequenceKeypoint.new(0,Color),ColorSequenceKeypoint.new(1,Color)}
    Beam.LightEmission=1; Beam.LightInfluence=1
    Beam.TextureMode=Enum.TextureMode.Static; Beam.TextureSpeed=0
    Beam.Texture="http://www.roblox.com/asset/?id=446111271"
    Beam.Transparency=NumberSequence.new(0)
    Beam.Attachment0=oa; Beam.Attachment1=pa
    Beam.FaceCamera=true; Beam.Segments=1
    Beam.Width0=Thickness or 0.25; Beam.Width1=Thickness or 0.25
    return Beam, part1, part2
end

-- curved tracer: one smooth quadratic-bezier arc split into 8 short segments so it
-- reads as a real curve, half in the tracer color and half in the pulse color,
-- fading out as one piece. Via=nil draws a straight single-segment beam.
local function draw_arc_tracer(From, Via, Dest, col1, col2, thickness)
    local fade_set = {}
    local pts
    local segs
    if Via then
        -- Catmull-Rom spline THROUGH the verified peek point: the curve passes
        -- exactly through Via (free space with line-of-sight to the target) and
        -- bows AWAY from the direct chord, i.e. away from the cover. no bulge
        -- offset is applied, so nothing ever pushes the arc into the wall.
        local chain = { From, Via, Dest }
        local per = 6
        pts = table.create(per * 2 + 1)
        local idx = 1
        for i = 1, 2 do
            local p0 = chain[math.max(i - 1, 1)]
            local p1 = chain[i]
            local p2v = chain[i + 1]
            local p3 = chain[math.min(i + 2, 3)]
            for s = 0, per - 1 do
                local t = s / per
                local t2 = t * t
                local t3 = t2 * t
                pts[idx] = 0.5 * ((p1 * 2) + (p2v - p0) * t + (p0 * 2 - p1 * 5 + p2v * 4 - p3) * t2 + (p0 * -1 + p1 * 3 - p2v * 3 + p3) * t3)
                idx = idx + 1
            end
        end
        pts[idx] = Dest
        segs = #pts - 1
    else
        pts = { From, Dest }
        segs = 1
    end
    for s = 1, segs do
        local col = (s <= segs * 0.5) and col1 or col2
        local b, ba, bb = make_beam(pts[s], pts[s + 1], col, thickness or 0.25)
        fade_set[#fade_set + 1] = { b, ba, bb }
    end
    local wtf = -1
    local conn
    conn = cheat.utility.new_renderstepped(function(delta)
        wtf = wtf + delta
        local tr = math.clamp(wtf, 0, 1)
        for _, b in ipairs(fade_set) do
            b[1].Transparency = NumberSequence.new(tr)
        end
        if wtf >= 1 then
            for _, b in ipairs(fade_set) do b[1]:Destroy(); b[2]:Destroy(); b[3]:Destroy() end
            conn:Disconnect()
        end
    end)
end

local function create_advanced_tracer(Origin, Position, Color1, Color2, Thickness)
    local part1 = Instance.new("Part", workspace.NoCollision)
    local part2 = Instance.new("Part", workspace.NoCollision)
    part1.Position=Origin;   part2.Position=Position
    part1.Transparency=1;    part2.Transparency=1
    part1.CanCollide=false;  part2.CanCollide=false
    part1.Size=Vector3.zero; part2.Size=Vector3.zero
    part1.Anchored=true;     part2.Anchored=true
    local oa = Instance.new("Attachment",part1)
    local pa = Instance.new("Attachment",part2)
    local colorSeq = ColorSequence.new{ColorSequenceKeypoint.new(0,Color1),ColorSequenceKeypoint.new(0.3,Color2),ColorSequenceKeypoint.new(1,Color2)}
    local CoreBeam = Instance.new("Beam", workspace.NoCollision)
    CoreBeam.Name="CoreBeam"; CoreBeam.Color=colorSeq; CoreBeam.Width0=Thickness; CoreBeam.Width1=Thickness
    CoreBeam.Texture=""; CoreBeam.TextureSpeed=0; CoreBeam.LightEmission=1; CoreBeam.LightInfluence=0
    CoreBeam.TextureMode=Enum.TextureMode.Stretch; CoreBeam.Attachment0=oa; CoreBeam.Attachment1=pa
    CoreBeam.FaceCamera=true; CoreBeam.Segments=1; CoreBeam.Transparency=NumberSequence.new(0)
    local PulseBeam = Instance.new("Beam", workspace.NoCollision)
    PulseBeam.Name="PulseBeam"; PulseBeam.Color=colorSeq
    PulseBeam.Width0=Thickness*0.5; PulseBeam.Width1=Thickness*0.5
    PulseBeam.Texture="rbxassetid://446111271"; PulseBeam.TextureSpeed=0; PulseBeam.LightEmission=1; PulseBeam.LightInfluence=0
    PulseBeam.TextureMode=Enum.TextureMode.Stretch; PulseBeam.Attachment0=oa; PulseBeam.Attachment1=pa
    PulseBeam.FaceCamera=true; PulseBeam.Segments=1; PulseBeam.Transparency=NumberSequence.new(0)
    return {CoreBeam, PulseBeam}, part1, part2
end


task.spawn(function() pcall(function()
do
    task.wait()
    local ignorelist = require(ReplicatedStorage.Modules.UniversalTables).ReturnTable("GlobalIgnoreListProjectile")
    local function get_local_weapon()
        local Player = ReplicatedStorage.Players:FindFirstChild(LocalPlayer.Name)
        if Player and Player:FindFirstChild("Status") and Player.Status:FindFirstChild("GameplayVariables")
            and Player.Status.GameplayVariables:FindFirstChild("EquippedTool")
            and Player.Status.GameplayVariables.EquippedTool.Value then
            return tostring(Player.Status.GameplayVariables.EquippedTool.Value.Name)
        end
        return "None"
    end
    local shoot_debounce = tick()
    local rpplrs         = ReplicatedStorage.Players
    task.wait()
    local bulletmodule   = require(ReplicatedStorage.Modules.FPS.Bullet)
    local CreateBullet   = bulletmodule.CreateBullet
    local ProjectileInflict = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("ProjectileInflict", 10)
    local FireProjectile    = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("FireProjectile", 10)

    function cheat.shoot_weapon(speedmult)
        speedmult = speedmult or shootspeed
        local weapon    = get_local_weapon()
        local rpinv     = rpplrs[LocalPlayer.Name] and rpplrs[LocalPlayer.Name].Inventory
        local aimpart   = Camera and Camera:FindFirstChild("ViewModel") and Camera.ViewModel:FindFirstChild("AimPart")
        local inv_weapon= rpinv and rpinv:FindFirstChild(weapon)
        local charweapon= LocalPlayer.Character and LocalPlayer.Character:FindFirstChild(weapon)
        local magazine  = inv_weapon and inv_weapon:FindFirstChild("Attachments") and inv_weapon.Attachments:FindFirstChild("Magazine") and inv_weapon.Attachments.Magazine:FindFirstChildOfClass("StringValue")
        local loadedammo= magazine and magazine.ItemProperties:FindFirstChild("LoadedAmmo") and magazine.ItemProperties.LoadedAmmo:FindFirstChildOfClass("Folder")
        if weapon~="None" and rpinv and aimpart and inv_weapon and inv_weapon:FindFirstChild("SettingsModule") and charweapon and loadedammo then
            local weapon_settings = require(inv_weapon:FindFirstChild("SettingsModule"))
            if rawget(weapon_settings,"FireRate") and shoot_debounce<=tick() then
                local bullet_type = loadedammo:GetAttribute("AmmoType")
                CreateBullet(bulletmodule, inv_weapon, LocalPlayer.Character:FindFirstChild(weapon),
                    Camera:FindFirstChild("ViewModel"), "Idle", bullet_type, 0, 1,
                    Camera.ViewModel:FindFirstChild("AimPart"))
                shoot_debounce = tick() + (rawget(weapon_settings,"FireRate") * speedmult)
            end
        end
    end

    function cheat.shoot_weapon_packet(isvis, speedmult, prediction, hitscan, hitscanwalls)
        speedmult = speedmult or shootspeed
        -- never claim a shot that can't land: need a live target that is visible or
        -- manipulation-verified, otherwise the server just logs an invalid
        local _fire_part = silent_aim.target_part
        if not (_fire_part and _fire_part.Parent) then return end
        local fire_char = _fire_part.Parent
        local fire_hum = fire_char and fire_char:FindFirstChildOfClass("Humanoid")
        if fire_hum and fire_hum.Health <= 0 then return end
        if not (isvis or silent_aim.manipulated) then return end
        local weapon    = get_local_weapon()
        local rpinv     = rpplrs:FindFirstChild(LocalPlayer.Name) and rpplrs[LocalPlayer.Name].Inventory
        local inv_weapon= rpinv and weapon and rpinv:FindFirstChild(weapon)
        local aimpart   = Camera and Camera:FindFirstChild("ViewModel") and Camera.ViewModel:FindFirstChild("AimPart")
        if inv_weapon and inv_weapon:FindFirstChild("SettingsModule") then
            local weapon_settings = require(inv_weapon:FindFirstChild("SettingsModule"))
            if rawget(weapon_settings,"FireRate") and shoot_debounce<=tick() then
                -- the server simulates the projectile from its own muzzle, so direction and
                -- timing must match the real trajectory; the manipulated origin only gates
                -- whether a shot through cover is possible, it never steers the bullet
                manip_refresh_pen_power()
                -- the server spawns the projectile at the weapon's AimPart, so run
                -- feasibility + direction from there, not the camera: simulating
                -- from the camera passes shots the real muzzle trajectory clips
                local real_orig = (aimpart and aimpart.Position) or Camera.CFrame.p
                if cheat.freecam_enabled then
                    local char = LocalPlayer.Character
                    if char and char:FindFirstChild("Head") then real_orig=char.Head.Position end
                end
                local _fire_pos = _fire_part.Position
                local aim_vel = prediction and (silent_aim.aim_vel or manip_get_root_velocity(fire_char)) or Vector3.zero
                -- confidence gates: no non-visible claims during invalid backoff,
                -- no claims at nonsense target velocities
                if tick() < manip_backoff_til and not isvis then return end
                -- a previous claim is still awaiting its InvokeServer reply: firing
                -- more now just queues them server-side and registers seconds late
                if tick() < manip_inflight_til then return end
                local aim_pos = nil
                if isvis or (silent_aim.manipulated and silent_aim.manip_shot_ok ~= false) then
                    aim_pos = manip_aim_solution(real_orig, _fire_pos, aim_vel)
                    local _vel_cap = isvis and 100 or 45
                    if aim_vel.Magnitude > _vel_cap then aim_pos = nil end
                    -- non-visible claims must survive the server's penetration sim on the real path
                    if aim_pos and not isvis and not manip_shot_feasible(real_orig, aim_pos, fire_char) then
                        aim_pos = nil
                    end
                end
                -- no verified straight/penetrable path -> do not fire. the server
                -- simulates the projectile STRAIGHT from its own muzzle, so bending the
                -- fire direction around cover just slams the server-side bullet into the
                -- wall and voids the claim. curl stays visual-only on the tracer.
                if not aim_pos then return end
                -- claim the exact surface point + part the trajectory enters first, matching
                -- what the server's own simulation would produce for this projectile
                local claim_part = _fire_part
                local claim_cf   = _fire_part.CFrame:ToObjectSpace(CFrame.new(0,0.0001,0))
                manip_claim_params.FilterDescendantsInstances = { fire_char }
                local entry_from = real_orig
                local entry_to   = aim_pos
                local entry = workspace:Raycast(entry_from, (entry_to - entry_from) * 1.05, manip_claim_params)
                if entry and entry.Instance and entry.Instance:IsDescendantOf(fire_char) then
                    claim_part = entry.Instance
                    claim_cf   = claim_part.CFrame:ToObjectSpace(entry.Position)
                elseif aim_vel.Magnitude > 14 then
                    -- visible shot, but the lead-directed ray missed the (moving)
                    -- target entirely: a blind center claim here is a coin-flip
                    -- invalid, hold fire until the entry ray connects again
                    return
                elseif not isvis then
                    -- non-visible shot with no real surface entry on the validated
                    -- path: claiming the part center blind is what turns into an
                    -- invalid. hold fire instead of gambling the fight on it.
                    return
                end
                -- only claim damageable body parts
                if not manip_body_parts[claim_part.Name] then return end
                local travel_time = manip_travel_time((aim_pos - real_orig).Magnitude)
                local _probe_key = nil
                if not isvis then
                    local _phum = fire_char:FindFirstChildOfClass("Humanoid")
                    local _gate, _rkey = coincide._manip_probe_gate(_phum, claim_part.Name, silent_aim.manipulated_origin)
                    if _gate == 0 then return end
                    if _gate == 1 then
                        _probe_key = _rkey
                        coincide._manip_probe_mark(_phum, _rkey, tick() + travel_time + 1.25)
                    end
                end
                local autoshootdelay = tick() - travel_time
                local rnd = math.random(-10000,10000)
                if silent_aim then silent_aim._exact_fire_tick=tick() end
                local as_dir = (aim_pos - real_orig).Unit
                -- flag: the __namecall hook must not re-aim this claim; direction and
                -- timing below are already validated against the real server trajectory
                silent_aim._packet_claim = true
                -- reserve the fire slot BEFORE invoking: InvokeServer yields for a
                -- full ping round-trip, and without this every heartbeat in that
                -- window fires another claim into the server queue
                manip_inflight_til = tick() + 0.6
                shoot_debounce = tick() + (rawget(weapon_settings,"FireRate") * speedmult) + 0.01
                local ok_fire = FireProjectile:InvokeServer(as_dir, rnd, autoshootdelay)
                silent_aim._packet_claim = nil
                manip_inflight_til = 0
                if ok_fire then
                    ProjectileInflict:FireServer(
                        claim_part,
                        claim_cf,
                        rnd, tick()
                    )
                    -- fire-result feedback: unresolved claims feed the backoff
                    local fire_hum2 = fire_char:FindFirstChildOfClass("Humanoid")
                    if fire_hum2 then
                        manip_fire_log = { tick = tick(), hum = fire_hum2, hp = fire_char:GetAttribute("Health") or fire_hum2.Health, window = 0.5 + travel_time, probe = _probe_key ~= nil, route_key = _probe_key }
                    end
                    -- tracer: drawn by the __namecall hook for every fired bullet
                    -- (auto claims and manual shots alike), so nothing double-draws
                end
            end
        end
    end

    -- GC hook loop: norecoil, nobob, CreateBullet, updateClient
    local got_that = false
    task.spawn(function() repeat LPH_JIT_MAX(function()
        local gc_list = getgc(true)
        for i = 1, #gc_list do
            local gc = gc_list[i]
            if type(gc)=="table" then
                if rawget(gc,"shove") and rawget(gc,"update") then
                    local shove,update = gc.shove, gc.update
                    cheat.utility.new_hook(shove, function(old,...) return norecoil or old(...) end, true)
                    cheat.utility.new_hook(update, function(old,...) return nobob and Vector3.zero or old(...) end, true)
                end
                if type(rawget(gc,"create"))=="function" and debug.getinfo(gc.create).short_src=="ReplicatedStorage.Modules.SpringV2" then
                    local old_create = gc.create
                    cheat.utility.new_hook(old_create, function(old,...)
                        local returns = old(...)
                        local shove,update = returns.shove, returns.update
                        if shove then
                            returns.shove = function(...)
                                if norecoil then return end
                                pcall(shove, ...)
                            end
                        end
                        if update then
                            returns.update = function(...)
                                if nobob then return Vector3.zero end
                                local ok, res = pcall(update, ...)
                                return ok and res or Vector3.zero
                            end
                        end
                        return returns
                    end, true)
                end
                if rawget(gc,"CreateBullet") then
                    local old_bullet = gc.CreateBullet
                    cheat.utility.new_hook(old_bullet, LPH_JIT_MAX(function(old, self, ...)
                        local args      = {...}
                        local argCount  = select("#",...)
                        if silent_aim.enabled or coincide.ragebot then
                            local loadedammo, aimpart_index
                            for i,v in args do
                                if typeof(v)=="Instance" and v.Name=="AimPart" then aimpart_index=i end
                                if type(v)=="string" then
                                    local tmp = ReplicatedStorage.AmmoTypes:FindFirstChild(v)
                                    if tmp then loadedammo=tmp end
                                end
                            end
                            if not (loadedammo and aimpart_index) then return old(self, unpack(args,1,argCount)) end
                            -- Tracer
                            if silent_aim.tracer then
                                if silent_aim.tracer_style=="Tracer 2" then
                                    local t_orig = silent_aim.manipulated_origin or args[aimpart_index].Position
                                    local beams,d1,d2 = create_advanced_tracer(t_orig, silent_aim.target_part and silent_aim.target_part.Position or args[aimpart_index].CFrame.LookVector*10000, silent_aim.tracer_color, silent_aim.tracer_color2, silent_aim.tracer_thickness)
                                    local lifetime = silent_aim.tracer_lifetime; local t=0
                                    local conn; conn=cheat.utility.new_renderstepped(function(delta)
                                        t=t+delta
                                        local trans=math.clamp((t/lifetime)^2,0,1)
                                        local pulse=(math.sin(t*20)+1)/2
                                        for _,b in pairs(beams) do
                                            b.Transparency=NumberSequence.new(trans)
                                            if b.Name=="PulseBeam" then b.Width0=silent_aim.tracer_thickness*(0.5+pulse); b.Width1=silent_aim.tracer_thickness*(0.5+pulse) end
                                        end
                                        if t>=lifetime then for _,b in pairs(beams) do b:Destroy() end; d1:Destroy();d2:Destroy();conn:Disconnect() end
                                    end)
                                elseif silent_aim.tracer_style=="Flat" or silent_aim.tracer_style=="Classic" or silent_aim.tracer_style=="Lightning" or silent_aim.tracer_style=="Laser" or silent_aim.tracer_style=="Energy" or silent_aim.tracer_style=="Strand" then
                                    local t_orig = (silent_aim.corner_shoot and silent_aim.manipulated_origin) or args[aimpart_index].Position
                                    local t_dest = silent_aim.target_part and silent_aim.target_part.Position or (args[aimpart_index].Position + args[aimpart_index].CFrame.LookVector * 3000)
                                    spawn_styled_beam(t_orig, t_dest, silent_aim.tracer_color, silent_aim.tracer_color2, silent_aim.tracer_style, silent_aim.tracer_lifetime)
                                else
                                    local real_orig = Camera.CFrame.p
                                    if silent_aim.corner_shoot and silent_aim.manipulated_origin then real_orig=silent_aim.manipulated_origin
                                    elseif cheat.freecam_enabled then local char=LocalPlayer.Character; if char and char:FindFirstChild("Head") then real_orig=char.Head.Position end end
                                    local t_orig = (silent_aim.corner_shoot and silent_aim.manipulated_origin) and real_orig or args[aimpart_index].Position
                                    local drawing,dm1,dm2 = make_beam(t_orig, silent_aim.target_part and silent_aim.target_part.Position or args[aimpart_index].CFrame.LookVector*10000, silent_aim.tracer_color, silent_aim.tracer_thickness)
                                    local wtf=-1
                                    local conn; conn=cheat.utility.new_renderstepped(function(delta)
                                        wtf=wtf+delta; drawing.Transparency=NumberSequence.new(math.clamp(wtf,0,1))
                                        if wtf>=1 then drawing:Destroy();dm1:Destroy();dm2:Destroy();conn:Disconnect() end
                                    end)
                                end
                            end
                            if not silent_aim.target_part then return old(self, unpack(args,1,argCount)) end
                            local real_aimpart = args[aimpart_index]
                            local old_cf       = real_aimpart.CFrame
                            -- fire from the real muzzle (freecam: character head); the server
                            -- simulates its projectile from its own origin, so the sent direction
                            -- must match the real trajectory or the claim never lands
                            local fire_origin = real_aimpart.Position
                            if cheat.freecam_enabled then
                                local char = LocalPlayer.Character
                                fire_origin = char and char:FindFirstChild("Head") and char.Head.Position or real_aimpart.Position
                            end
                            -- aim at the predicted intercept (velocity lead + drop), not raw position
                            manip_refresh_pen_power()
                            local aim_pos = manip_aim_solution(fire_origin, silent_aim.target_part.Position, manip_get_root_velocity(silent_aim.target_part.Parent))
                            if (aim_pos - fire_origin).Magnitude > 0.001 then
                                real_aimpart.CFrame = CFrame.new(fire_origin, aim_pos)
                            end
                            local ret = old(self, unpack(args,1,argCount))
                            real_aimpart.CFrame = old_cf
                            return ret
                        end
                        return old(self, unpack(args,1,argCount))
                    end), true)
                end
                if rawget(gc,"fireMode") and type(gc.fireMode) == "function" then
                    local old_fm = gc.fireMode
                    cheat.utility.new_hook(old_fm, LPH_NO_VIRTUALIZE(function(old, ...)
                        local args = {...}
                        if forceauto and args[1] then
                            args[1].Firemodes = { "Auto" }
                            args[1].FireMode = "Auto"
                        end
                        return old(unpack(args, 1, select("#", ...)))
                    end), true)
                end
                if rawget(gc,"updateClient") then
                    local old_update = gc.updateClient
                    local okEnv, envFn = pcall(getfenv, old_update)
                    local useTypes = okEnv and envFn and rawget(envFn, "useTypes")
                    if type(useTypes) == "table" and type(rawget(useTypes, "RangedWeaponDefault")) == "function" then
                        coincide.ranged_weapon_default = rawget(useTypes, "RangedWeaponDefault")
                    end
                    cheat.utility.new_hook(old_update, LPH_JIT_MAX(function(old,...)
                        local args = {...}; local argCount = select("#",...)
                        local w = args[1]
                        if w then
                            local springs = w.springs
                            if springs then
                                if coincide.remove_move_anim then
                                    if springs.walkCycle then springs.walkCycle.Position = Vector3.zero; springs.walkCycle.Velocity = Vector3.zero end
                                    if springs.sprintCycle then springs.sprintCycle.Position = Vector3.zero; springs.sprintCycle.Velocity = Vector3.zero end
                                end
                                if coincide.remove_sway then
                                    if springs.sway then springs.sway.Position = Vector3.zero; springs.sway.Velocity = Vector3.zero end
                                    if springs.gunSway then springs.gunSway.Position = Vector3.zero; springs.gunSway.Velocity = Vector3.zero end
                                end
                                if coincide.remove_tilt then
                                    if springs.strafeTilt then springs.strafeTilt.Position = Vector3.zero; springs.strafeTilt.Velocity = Vector3.zero end
                                    if springs.jumpTilt then springs.jumpTilt.Position = Vector3.zero; springs.jumpTilt.Velocity = Vector3.zero end
                                    if springs.jumpCameraTilt then springs.jumpCameraTilt.Position = Vector3.zero; springs.jumpCameraTilt.Velocity = Vector3.zero end
                                end
                            end
                            if coincide.remove_occlusions then
                                w.TouchWallPosY = 0; w.TouchWallPosZ = 0
                                w.TouchWallRotX = 0; w.TouchWallRotY = 0
                            end
                            if instantaim then w.AimInSpeed=0; w.AimOutSpeed=0 end
                            if forceauto  then w.FireMode="Auto" end
                            if rapid_fire then w.FireRate=rapid_fire_delay end
                            if coincide.ragebot and silent_aim.target_part and coincide.ranged_weapon_default and w.FireRate and (w.Bullets or 0) > 0 and not w.reloading then
                                local char = LocalPlayer.Character
                                local head = char and char:FindFirstChild("Head")
                                local aimp = w.aimPart
                                local orig = (silent_aim.corner_shoot and silent_aim.manipulated_origin)
                                    or (aimp and aimp.Parent and aimp.Position)
                                    or (head and head.Position)
                                    or (Camera and Camera.CFrame.Position)
                                if orig and can_penetrate(orig, silent_aim.target_part, coincide.autowall) then
                                    coincide.ranged_weapon_default(w)
                                end
                            end
                        end
                        return old(unpack(args,1,argCount))
                    end), true)
                    got_that=true
                end
            end
            if i % 300 == 0 then task.wait() end
        end
    end)() if not got_that then task.wait(1) end until got_that end)

    -- CharacterController AC scanner (Coincide PD.ACBypass)
do
    local function ac_scan()
        if type(getgc) ~= "function" or type(hookfunction) ~= "function" then return false end
        local found = false
        for _, fn in ipairs(getgc(true)) do
            if type(fn) ~= "function" or coincide.ac_hooked[fn] then continue end
            if type(islclosure) == "function" and not islclosure(fn) then continue end
            if type(isexecutorclosure) == "function" and isexecutorclosure(fn) then continue end
            local okInfo, info = pcall(debug.getinfo, fn)
            if okInfo and type(info) == "table" and type(info.source) == "string" and info.source:find("CharacterController") then
                local okConst, constants = pcall(debug.getconstants, fn)
                if okConst and type(constants) == "table" then
                    local fires_remote = false
                    for _, c in ipairs(constants) do
                        if c == "FireServer" then fires_remote = true; break end
                    end
                    if fires_remote and constants[1] == "PrimaryPart" then
                        coincide.ac_hooked[fn] = true
                        found = true
                        hookfunction(fn, function()
                            return coroutine.yield()
                        end)
                    end
                end
            end
        end
        return found
    end
    task.spawn(function()
        pcall(ac_scan)
        Library:Connect(LocalPlayer.CharacterAdded, function()
            for _ = 1, 20 do
                if pcall(ac_scan) and ac_scan() then break end
                task.wait(0.25)
            end
        end)
    end)
end

-- Autowall / Material penetration helper (Coincide CanPenetrate)
local function get_bullet_pen_stats()
    local rp = ReplicatedStorage:FindFirstChild("Players")
    local folder = rp and rp:FindFirstChild(LocalPlayer.Name)
    local status = folder and folder:FindFirstChild("Status")
    local vars = status and status:FindFirstChild("GameplayVariables")
    local eq = vars and vars:FindFirstChild("EquippedTool")
    local tool = eq and eq.Value
    if not tool then return coincide.current_bullet_velocity, 0.013, nil end
    local ammo
    for _, obj in ipairs(tool:GetDescendants()) do
        if obj.Name == "LoadedAmmo" then
            ammo = obj:GetChildren()[1]
            if ammo then break end
        end
    end
    local ammoType = ammo and ammo:GetAttribute("AmmoType")
    local ammoTypes = ReplicatedStorage:FindFirstChild("AmmoTypes")
    local cfg = ammoType and ammoTypes and ammoTypes:FindFirstChild(ammoType)
    local speed = cfg and cfg:GetAttribute("MuzzleVelocity") or coincide.current_bullet_velocity
    manip_stats_reading = true
    local drag = cfg and cfg:GetAttribute("Drag") or 0.013
    manip_stats_reading = false
    return tonumber(speed) or 1000, tonumber(drag) or 0.013, cfg
end

local function can_penetrate(origin, part, autowall)
    if not part or not part.Parent then return false end
    if autowall and coincide.material_ballistics == nil then
        local ok, ut = pcall(function()
            return require(ReplicatedStorage.Modules.UniversalTables).UniversalTable
        end)
        coincide.material_ballistics = (ok and ut and ut.MaterialBallistics) or false
        coincide.projectile_ignore = ok and ut and ut.GlobalIgnoreListProjectile
    end
    local power = 0
    if autowall and coincide.material_ballistics then
        local _, _, bstats = get_bullet_pen_stats()
        power = bstats and tonumber(bstats:GetAttribute("ArmorPen")) or 0
    end
    local character = part.Parent
    local dir = part.Position - origin
    if dir.Magnitude <= 0 then return false end
    dir = dir.Unit

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.CollisionGroup = "WeaponRay"
    local filter = {}
    if LocalPlayer.Character then filter[#filter + 1] = LocalPlayer.Character end
    if Camera then filter[#filter + 1] = Camera end
    if type(coincide.projectile_ignore) == "table" then
        for _, obj in ipairs(coincide.projectile_ignore) do
            if typeof(obj) == "Instance" then filter[#filter + 1] = obj end
        end
    else
        local nc = workspace:FindFirstChild("NoCollision")
        if nc then filter[#filter + 1] = nc end
    end
    params.FilterDescendantsInstances = filter

    local exitParams = RaycastParams.new()
    exitParams.FilterType = Enum.RaycastFilterType.Include
    exitParams.IgnoreWater = true
    exitParams.CollisionGroup = "WeaponRay"

    for _ = 1, 40 do
        local remaining = (part.Position - origin).Magnitude + part.Size.Magnitude
        local res = workspace:Raycast(origin, dir * remaining, params)
        if not res then return false end
        if res.Instance:IsDescendantOf(character) then return true end
        if not autowall or power <= 0 or not coincide.material_ballistics or res.Instance:GetAttribute("NoPen") then
            return false
        end
        exitParams.FilterDescendantsInstances = { res.Instance }
        local exitRes = workspace:Raycast(res.Position + dir * 5, -dir * 5, exitParams)
        if not exitRes then return false end
        local mat = coincide.material_ballistics[exitRes.Material.Name]
        if not mat then return false end
        local thickness = (exitRes.Position - res.Position).Magnitude
        local resistance = res.Instance:GetAttribute("PenResistance")
        local strength = tonumber(resistance or mat.StrengthPerStud)
        if not strength then return false end
        power -= strength * thickness
        if power <= 0 then return false end
        origin = exitRes.Position + dir * 0.03
    end
    return false
end

-- Styled beam tracer helper (supports Flat, Classic, Lightning, Laser, Energy, Strand)
local function spawn_styled_beam(origin, destination, c1, c2, style, lifetime)
    if typeof(origin) ~= "Vector3" or typeof(destination) ~= "Vector3" then return end
    local vfx = workspace:FindFirstChild("VFX")
    local nc = workspace:FindFirstChild("NoCollision")
    local parent = (vfx and vfx:FindFirstChild("VMs")) or nc or workspace

    local a = Instance.new("Part")
    local b = Instance.new("Part")
    local a0 = Instance.new("Attachment", a)
    local a1 = Instance.new("Attachment", b)
    for _, p in ipairs({ a, b }) do
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.Transparency = 1
        p.Size = Vector3.one * 0.05
        p.Parent = parent
    end
    a.Position = origin
    b.Position = destination

    local colSeq = ColorSequence.new({
        ColorSequenceKeypoint.new(0, c1 or Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(1, c2 or c1 or Color3.new(1, 1, 1)),
    })
    local beam = Instance.new("Beam", a)
    beam.Brightness = 5
    beam.Color = colSeq
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.Attachment0 = a0
    beam.Attachment1 = a1
    beam.FaceCamera = true
    beam.TextureSpeed = 10
    beam.Transparency = NumberSequence.new(0)

    if style == "Flat" then
        beam.Texture = ""; beam.TextureLength = 1; beam.TextureMode = Enum.TextureMode.Stretch
        beam.Width0 = 0.1; beam.Width1 = 0.1
    elseif style == "Classic" then
        beam.Texture = "http://www.roblox.com/asset/?id=446111271"; beam.TextureLength = 12
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.5; beam.Width1 = 0.5; beam.ZOffset = -1
    elseif style == "Lightning" then
        beam.Texture = "rbxassetid://7151778302"; beam.TextureLength = 3
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.5; beam.Width1 = 0.5
    elseif style == "Laser" then
        beam.Texture = "rbxassetid://18654087326"; beam.TextureLength = 1
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.2; beam.Width1 = 0.2
    elseif style == "Energy" then
        beam.Texture = "rbxassetid://13832105797"; beam.TextureLength = 1
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.25; beam.Width1 = 0.25
    elseif style == "Strand" then
        beam.Texture = "rbxassetid://119094363918228"; beam.TextureLength = 5
        beam.TextureMode = Enum.TextureMode.Static; beam.Width0 = 0.2; beam.Width1 = 0.2
    else
        beam.Texture = ""; beam.TextureLength = 1; beam.TextureMode = Enum.TextureMode.Stretch
        beam.Width0 = 0.1; beam.Width1 = 0.1
    end

    local ts = game:GetService("TweenService")
    ts:Create(beam, TweenInfo.new(5, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { TextureSpeed = 2 }):Play()
    task.delay(lifetime or 1, function()
        if not beam or not beam.Parent then return end
        local fade = ts:Create(beam, TweenInfo.new(0.5, Enum.EasingStyle.Quint), {
            Width0 = 0, Width1 = 0, TextureSpeed = 1, Brightness = 0,
        })
        fade:Play()
        fade.Completed:Connect(function()
            if a and a.Parent then a:Destroy() end
            if b and b.Parent then b:Destroy() end
        end)
    end)
end

-- Resolve desync renderstepped
    local rep_players = ReplicatedStorage:WaitForChild("Players", 10)
    cheat.utility.new_renderstepped(function()
        if resolve_desync then
            for _,player in ipairs(Players:GetPlayers()) do
                if player~=LocalPlayer then
                    local character = player.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    if root then
                        local p_folder = rep_players:FindFirstChild(player.Name)
                        local status   = p_folder and p_folder:FindFirstChild("Status")
                        local uac      = status and status:FindFirstChild("UAC")
                        if uac then
                            local lastpos = uac:GetAttribute("LastVerifiedPos")
                            if lastpos then root.CFrame = (root.CFrame-root.Position)+lastpos end
                        end
                    end
                end
            end
        end
    end)
end
end) end) -- end pcall for game-specific bullet hook

do
    local game_TweenService = game:GetService("TweenService")
    local get_local_weapon_mm = function()
        local Player = ReplicatedStorage.Players:FindFirstChild(LocalPlayer.Name)
        if Player and Player:FindFirstChild("Status") and Player.Status:FindFirstChild("GameplayVariables")
            and Player.Status.GameplayVariables:FindFirstChild("EquippedTool")
            and Player.Status.GameplayVariables.EquippedTool.Value then
            return tostring(Player.Status.GameplayVariables.EquippedTool.Value.Name)
        end
        return "None"
    end

    local __index; __index = hookmetamethod(game, "__index", newcclosure(LPH_NO_VIRTUALIZE(function(self,k)
        if checkcaller() then return __index(self,k) end
        if k~="Trail" and k~="Handle" and k~="CFrame" and k~="Position" then return __index(self,k) end
        if k=="Trail" and typeof(self)=="Instance" and self.Name=="VisualTracer" then
            local rt = self:FindFirstChild("Trail"); return rt or Instance.new("Trail")
        end
        if k=="Handle" and typeof(self)=="Instance" and self:IsA("Accessory") then
            local handle = self:FindFirstChild("Handle")
            if handle then return handle end
            local dummy=Instance.new("Part"); dummy.Name="Handle"; dummy.Transparency=1; return dummy
        end
        if (k=="CFrame" or k=="Position") and cheat.real_CFrame and not cheat.is_dead_or_respawning and not cheat.is_flying_or_tp() then
            local char = LocalPlayer.Character
            if char and typeof(self)=="Instance" and self==char:FindFirstChild("HumanoidRootPart") then
                if k=="CFrame"   then return cheat.real_CFrame end
                if k=="Position" then return cheat.real_CFrame.Position end
            end
        end
        return __index(self,k)
    end)))

    local __newindex; __newindex = hookmetamethod(game, "__newindex", newcclosure(LPH_NO_VIRTUALIZE(function(self,k,v)
        if checkcaller() then return __newindex(self,k,v) end
        if self~=Lighting and self~=Camera then return __newindex(self,k,v) end
        if self==Lighting then
            if k=="ClockTime"     and globals.EnableTime       then return end
            if k=="GlobalShadows" and globals.noshadows        then return end
            if k=="Ambient"       and globals.gradientenabled  then return end
            if k=="OutdoorAmbient"and globals.gradientenabled  then return end
            if k=="ExposureCompensation" or k=="Brightness"   then return end
        end
        if self==Camera then
            if k=="FieldOfView" and (globals.fov_enabled or globals.zoom_enabled) then return end
        end
        return __newindex(self,k,v)
    end)))

    -- raycasts using OUR params objects are internal validation (feasibility sim,
    -- entry claim, scans): never fabricate them into target hits, even if the
    -- executor's checkcaller is unreliable. the game's own bullet raycast never
    -- uses these objects, so silent-aim redirection is unaffected.
    local __namecall; __namecall = hookmetamethod(game, "__namecall", newcclosure(LPH_NO_VIRTUALIZE(function(self,...)
        if checkcaller() then return __namecall(self,...) end
        local method   = getnamecallmethod()
        local methodstr= tostring(method)
        -- fast path: avoid {…} table alloc for the vast majority of calls we never touch
        if methodstr~="InvokeServer" and methodstr~="invokeServer"
           and methodstr~="FireServer" and methodstr~="fireServer"
           and methodstr~="Create" and methodstr~="Play"
           and methodstr~="GetAttribute" and methodstr~="Raycast" then
            return __namecall(self,...)
        end
        local args     = {...}
        local argCount = select("#",...)

        if methodstr=="InvokeServer" or methodstr=="invokeServer" or methodstr=="FireServer" or methodstr=="fireServer" then
            local success,rname = pcall(function() return self.Name end)
            if success and rname=="Drowning" and coincide.anti_drown then
                return
            end
            if success and rname=="ChangeSkin" then
                local weaponObj=args[1]; local skinName=args[2]
                if weaponObj then
                    if tostring(skinName)=="Default" then pcall(function() weaponObj:SetAttribute("SpoofedSkin","") end)
                    else pcall(function() weaponObj:SetAttribute("SpoofedSkin",tostring(skinName)) end) end
                    return true
                end
            end
            if success and rname=="ProjectileInflict" then
                if args[2] == CFrame.new(1, 1, 1) or args[2] == Vector3.new(-1, -1, -1) or (typeof(args[1]) == "Instance" and args[1].Name == "HumanoidRootPart") then
                    task.defer(function()
                        Library:Notification("Blocked AC report " .. tostring(args[3]), 3, Color3.fromRGB(255, 80, 80))
                    end)
                    return coroutine.yield()
                end
                if args[1] and typeof(args[1])=="Instance" and args[1]:IsA("BasePart") then
                    local target_part = args[1]
                    local target_char = target_part.Parent
                    local hit_pos = target_part.Position
                    if Library.Flags.fx_hiteffect then
                        local fc = Library.Flags.fx_hiteffect_col
                        task.defer(cheat.utility.spawn_hit_effect, hit_pos, Library.Flags.fx_hiteffect_style or "Sparks", (fc and fc.Color) or Window.Theme.Accent, Library.Flags.fx_hiteffect_life or 1.5)
                    end
                    if Library.Flags.fx_impact then
                        local ic = Library.Flags.fx_impact_col
                        task.defer(cheat.utility.spawn_impact_point, hit_pos, (ic and ic.Color) or Window.Theme.Accent, (Library.Flags.fx_impact_size or 4) / 10, Library.Flags.fx_impact_life or 1.5)
                    end
                    if Library.Flags.fx_hitchams and target_char then
                        local hc = Library.Flags.fx_hitchams_col
                        task.defer(cheat.utility.spawn_hit_chams, target_char, (hc and hc.Color) or Window.Theme.Accent, Library.Flags.fx_hitchams_life or 1.2)
                    end
                    if Library.Flags.fx_hitmarker then
                        task.defer(cheat.utility.trigger_hitmarker, hit_pos)
                    end
                end
                if cheat.hitlogs_enabled and args[1] and typeof(args[1])=="Instance" then
                    local target_part = args[1]
                    local target_char = target_part.Parent
                    local target_name = target_char and target_char.Name or "Unknown"
                    local hum = target_char and target_char:FindFirstChild("Humanoid")
                    if target_name ~= "Unknown" and hum and Camera then
                        local dist = math.floor((target_part.Position - Camera.CFrame.p).Magnitude / 2.8)
                        table.insert(cheat.hitlogs.pending, {
                            name = target_name,
                            part = target_part.Name,
                            dist = dist,
                            tick = os.clock(),
                            hum = hum,
                            window = 0.4 + manip_travel_time((target_part.Position - Camera.CFrame.p).Magnitude),
                            start_hp = target_char:GetAttribute("Health") or hum.Health
                        })
                    end
                end
            end
        end
        if self==game_TweenService and method=="Create" and args[1]==Camera and rawget(args[3],"FieldOfView") and (globals.fov_enabled or globals.zoom_enabled) then
            args[3]={}; setnamecallmethod(methodstr); return __namecall(self, unpack(args,1,argCount))
        end
        if method=="Play" and typeof(self)=="Instance" and self.ClassName=="Sound" then
            local sname = self.Name
            local is_gun = sname=="FireSound" or sname=="FireFarSound" or sname=="FireSoundSupressed"
            local is_local_sound = is_gun and (self:IsDescendantOf(Camera) or (Players.LocalPlayer.Character and self:IsDescendantOf(Players.LocalPlayer.Character)))
            if is_local_sound then
                local cgs_on = cheat._custom_gs_enabled
                if cgs_on then
                    self.SoundId = cheat._custom_gs_id or self.SoundId
                    self.Volume  = cheat._custom_gs_vol or self.Volume
                else
                    local gun_vol = cheat._gun_sounds_volume and cheat._gun_sounds_volume() or 100
                    if gun_vol<100 then
                        if gun_vol==0 then return end
                        if not self:GetAttribute("OriginalVolume") then self:SetAttribute("OriginalVolume",self.Volume) end
                        self.Volume = self:GetAttribute("OriginalVolume") * (gun_vol/100)
                    end
                end
            elseif is_gun then
                -- not our sound, skip custom gs but still allow volume scaling
                local gun_vol = cheat._gun_sounds_volume and cheat._gun_sounds_volume() or 100
                if gun_vol<100 then
                    if gun_vol==0 then return end
                    if not self:GetAttribute("OriginalVolume") then self:SetAttribute("OriginalVolume",self.Volume) end
                    self.Volume = self:GetAttribute("OriginalVolume") * (gun_vol/100)
                end
            end
            local hit_vol = cheat._hitmarker_sounds_volume and cheat._hitmarker_sounds_volume() or 100
            if hit_vol<100 then
                if sname=="Helmet" or sname=="BodyArmor" or sname=="Bodyshot" or sname=="Headshot" or sname=="Kill" or sname=="BarbedWire" or sname=="Vehicle" or sname=="Burn" or self.SoundId=="rbxassetid://4581728529" then
                    if hit_vol==0 then return end
                    if not self:GetAttribute("OriginalVolume") then self:SetAttribute("OriginalVolume",self.Volume) end
                    self.Volume = self:GetAttribute("OriginalVolume") * (hit_vol/100)
                end
            end
        end
        if method=="GetAttribute" then
            local attribute = args[1]
            if attribute=="MuzzleVelocity" then
                local res = __namecall(self, unpack(args,1,argCount))
                if type(res) == "number" then coincide.current_bullet_velocity = res end
                return res
            end
            if silent_aim.nospread and attribute=="AccuracyDeviation" then return 0 end
            if coincide.resolve_pitch and attribute=="UpAngle" then return 0 end
            if coincide.force_ads and attribute=="BlockADS" then return false end
            if coincide.remove_weight and (attribute=="MovementModifer" or attribute=="GearWeight") then return 0 end
            if norecoil and (attribute=="Recoil" or attribute=="HRecoilMod" or attribute=="VRecoilMod") then return 0 end
            if silent_aim.enabled and not manip_stats_reading then
                if attribute=="ProjectileDrop" then return 0 end
                if attribute=="Drag"           then return 0 end
            end
        end
        if method=="InvokeServer" and self.Name=="FireProjectile" then
            if silent_aim then silent_aim._exact_fire_tick=tick() end
            local is_empty   = false
            local weapon_name= get_local_weapon_mm()
            if weapon_name~="None" then
                local rpplrs_mm = ReplicatedStorage:FindFirstChild("Players")
                local rpinv_mm  = rpplrs_mm and rpplrs_mm:FindFirstChild(LocalPlayer.Name) and rpplrs_mm[LocalPlayer.Name]:FindFirstChild("Inventory")
                local inv_weapon= rpinv_mm and rpinv_mm:FindFirstChild(weapon_name)
                if inv_weapon and inv_weapon:FindFirstChild("SettingsModule") then
                    local magazine  = inv_weapon:FindFirstChild("Attachments") and inv_weapon.Attachments:FindFirstChild("Magazine") and inv_weapon.Attachments.Magazine:FindFirstChildOfClass("StringValue")
                    local loadedammo= magazine and magazine:FindFirstChild("ItemProperties") and magazine.ItemProperties:FindFirstChild("LoadedAmmo")
                    local ammo_count= 0
                    if loadedammo then
                        if loadedammo:IsA("Folder") then ammo_count=#loadedammo:GetChildren()
                        else ammo_count=loadedammo:GetAttribute("LoadedAmmo") or loadedammo:GetAttribute("Ammo") or 0 end
                    end
                    if not magazine or ammo_count<=0 then is_empty=true end
                end
            end
            if is_empty then return end
            -- packet claims carry their own validated direction/timing; the hook must
            -- not re-aim them, that mismatch is what produced invalid claims
            local _packet_claim = silent_aim._packet_claim
            silent_aim._packet_claim = nil
            local real_orig     = Camera.CFrame.p
            local origin_spoofed= false
            if not _packet_claim and silent_aim.corner_shoot and silent_aim.manipulated_origin then
                real_orig=silent_aim.manipulated_origin; origin_spoofed=true
            elseif cheat.freecam_enabled then
                local char=LocalPlayer.Character; if char and char:FindFirstChild("Head") then real_orig=char.Head.Position; origin_spoofed=true end
            end
            if not _packet_claim and origin_spoofed and (silent_aim.enabled or coincide.ragebot) and silent_aim.target_part and silent_aim.target_part.Parent and manip_shot_feasible(real_orig, silent_aim.target_part.Position, silent_aim.target_part.Parent) then
                local _aim_part = silent_aim.target_part
                args[1] = (_aim_part.Position - real_orig).Unit
            elseif not _packet_claim and origin_spoofed and cheat.freecam_enabled then
                local hit_pos = Mouse.Hit.Position
                args[1] = (hit_pos - real_orig).Unit
            end
            if not _packet_claim and (silent_aim.enabled or coincide.ragebot) and silent_aim.instant and silent_aim.target_part then
                -- drag-aware travel time at the weapon's real muzzle velocity; a
                -- hardcoded/underestimated speed makes the claimed fire time wrong
                -- and the server applies the hit late
                local dist=(silent_aim.target_part.Position-real_orig).Magnitude
                args[3]=tick()-manip_travel_time(dist)
            end
            -- tracer for EVERY fired bullet, auto or manual. manipulated shots draw a
            -- smooth curved arc through the peek origin so the bend is visible.
            if silent_aim.tracer and (silent_aim.enabled or coincide.ragebot) and silent_aim.target_part and silent_aim.target_part.Parent then
                local _vp = Camera and Camera:FindFirstChild("ViewModel") and Camera.ViewModel:FindFirstChild("AimPart")
                local t_from = _vp and _vp.Position or real_orig
                local t_dest = silent_aim.target_part.Position
                local via = (silent_aim.manipulated and silent_aim.manipulated_origin) and silent_aim.manipulated_origin or nil
                draw_arc_tracer(t_from, via, t_dest, silent_aim.tracer_color, silent_aim.tracer_color2 or silent_aim.tracer_color, silent_aim.tracer_thickness)
            end
            setnamecallmethod(methodstr); return __namecall(self, unpack(args,1,argCount))
        end
        if method=="Raycast" then
            if args[3] and manip_internal_rparams[args[3]] then
                setnamecallmethod(methodstr); return __namecall(self, unpack(args,1,argCount))
            end
            local origin=args[1]
            if typeof(origin)=="Vector3" then
                if cheat.freecam_enabled then
                    local char=LocalPlayer.Character; if char and char:FindFirstChild("Head") then origin=char.Head.Position; args[1]=origin end
                end
                if (silent_aim.enabled or coincide.ragebot) and silent_aim.target_part then
                    local hitpart = silent_aim.target_part
                    if hitpart and hitpart.Parent then
                        if silent_aim.corner_shoot and silent_aim.manipulated_origin then origin=silent_aim.manipulated_origin; args[1]=origin end
                        local direction=hitpart.Position-origin; args[2]=direction
                        return { Instance=hitpart, Position=hitpart.Position, Normal=direction.Unit*-1, Material=hitpart.Material, Distance=direction.Magnitude }
                    end
                end
            end
        end
        setnamecallmethod(methodstr); return __namecall(self, unpack(args,1,argCount))
    end)))
end

do
    local current_jitter_offset= Vector3.zero
    local fake_lag_CFrame       = nil
    local last_fake_lag_time    = 0

    if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
        and LocalPlayer.Character.Humanoid.Health<=0 then
        cheat.is_dead_or_respawning = true
    end
    Library:Connect(LocalPlayer.CharacterAdded, function()
        cheat.is_dead_or_respawning=true
        task.delay(0.5, function() cheat.is_dead_or_respawning=false end)
    end)

    task.wait()
    pcall(RunService.UnbindFromRenderStep, RunService, "AADesyncRestore"); RunService:BindToRenderStep("AADesyncRestore", 0, function()
        if (not aa_enabled and not fake_lag_enabled and not silent_aim.corner_shoot) or cheat.is_dead_or_respawning then return end
        if cheat.is_flying_or_tp() then return end
        local char=LocalPlayer.Character; if not char then return end
        local hrp=char:FindFirstChild("HumanoidRootPart")
        if hrp and cheat.real_CFrame then
            local lv=hrp.AssemblyLinearVelocity; local av=hrp.AssemblyAngularVelocity
            hrp.CFrame=cheat.real_CFrame; hrp.AssemblyLinearVelocity=lv; hrp.AssemblyAngularVelocity=av
        end
    end)

    cheat.utility.new_heartbeat(function()
        if (not aa_enabled and not fake_lag_enabled and not silent_aim.corner_shoot) or cheat.is_dead_or_respawning then return end
        if cheat.is_flying_or_tp() then return end
        local char=LocalPlayer.Character; if not char then return end
        local hum=char:FindFirstChild("Humanoid"); local hrp=char:FindFirstChild("HumanoidRootPart")
        if not hum or not hrp then return end
        if hum.Health<=0 then cheat.is_dead_or_respawning=true; fake_lag_CFrame=nil; return end
        pcall(function()
            if aa_enabled then
                hum.AutoRotate=false
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
                hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            end
            cheat.real_CFrame = hrp.CFrame
            if fake_lag_enabled then
                local _now_fl = tick()
                if _now_fl-last_fake_lag_time >= fake_lag_interval then
                    last_fake_lag_time = _now_fl
                    fake_lag_CFrame    = hrp.CFrame
                    if visualize_server_pos then
                        task.spawn(function()
                            local oldA=char.Archivable; char.Archivable=true; local ghost=char:Clone(); char.Archivable=oldA
                            if ghost then
                                ghost.Name="FakeLagGhost_ESP_IGNORE"
                                for _,v in pairs(ghost:GetDescendants()) do
                                    if v:IsA("BasePart") then v.Material=Enum.Material.ForceField;v.Color=visualize_color;v.CanCollide=false;v.CanTouch=false;v.CanQuery=false;v.Massless=true;v.Anchored=true;v.Transparency=visualize_transparency
                                    elseif v:IsA("Decal") or v:IsA("Texture") or v:IsA("Clothing") or v:IsA("Accessory") or v:IsA("Script") or v:IsA("LocalScript") or v:IsA("SurfaceAppearance") then v:Destroy() end
                                end
                                local gHrp=ghost:FindFirstChild("HumanoidRootPart"); local gHum=ghost:FindFirstChildOfClass("Humanoid"); if gHum then gHum:Destroy() end
                                ghost.Parent=workspace.Terrain; if gHrp then ghost:PivotTo(fake_lag_CFrame) end
                                local fade=0.5; local TweenService=game:GetService("TweenService"); local tweenInfo=TweenInfo.new(fade, Enum.EasingStyle.Linear)
                                for _,v in pairs(ghost:GetDescendants()) do if v:IsA("BasePart") then TweenService:Create(v,tweenInfo,{Transparency=1}):Play() end end
                                task.delay(fade, function() if ghost then ghost:Destroy() end end)
                            end
                        end)
                    end
                end
            else
                fake_lag_CFrame=nil
            end
            local Angle = -math.atan2(Camera.CFrame.LookVector.Z, Camera.CFrame.LookVector.X) + math.rad(-90)
            if aa_mode=="Random"     then Angle=-math.atan2(Camera.CFrame.LookVector.Z,Camera.CFrame.LookVector.X)+math.rad(90)+math.rad(math.random(-120,120))
            elseif aa_mode=="FlatRandom" then Angle=math.rad(math.random(0,360))
            elseif aa_mode=="Spin"   then Angle=-math.atan2(Camera.CFrame.LookVector.Z,Camera.CFrame.LookVector.X)+tick()*100%360
            elseif aa_mode=="Reverse"then Angle=-math.atan2(Camera.CFrame.LookVector.Z,Camera.CFrame.LookVector.X)+math.rad(90) end
            local Offset  = math.rad(aa_yaw_offset)
            local Angled  = CFrame.new(hrp.Position) * CFrame.Angles(0, Angle+Offset, 0)
            if (aa_mode=="Reverse" or aa_mode=="Random") and silent_aim and silent_aim.target_part then
                local ao=aa_mode=="Random" and math.rad(math.random(-120,120)) or 0
                Angled=CFrame.new(hrp.Position, silent_aim.target_part.Position)*CFrame.Angles(0,math.rad(180)+Offset+ao,0)
            end
            local pos_offset = aa_floor_clip and _aa_floor_v3 or _aa_up_v3
            do
            if aa_custom_offset then
                local rx,ry,rz=math.random()-0.5,math.random()-0.5,math.random()-0.5
                local rand_dir=Vector3.new(rx,ry,rz)
                if rand_dir.Magnitude>0 then
                    _aa_custom_filter[1]=char
                    _aa_custom_rp.FilterDescendantsInstances=_aa_custom_filter
                    local dist_v=math.random()*aa_custom_offset_radius
                    local rayResult=workspace:Raycast(hrp.Position, rand_dir.Unit*dist_v, _aa_custom_rp)
                    if rayResult then pos_offset=pos_offset+(rand_dir.Unit*math.max(0,(rayResult.Position-hrp.Position).Magnitude-0.5))
                    else pos_offset=pos_offset+(rand_dir.Unit*dist_v) end
                end
            end
            local recently_shot = silent_aim and silent_aim._exact_fire_tick and (tick()-silent_aim._exact_fire_tick<0.08)
            local base_hrp_pos = (cheat.real_CFrame and cheat.real_CFrame.Position) or hrp.Position
            local spoof_pos
            if recently_shot and silent_aim and silent_aim.manipulated_origin then
                spoof_pos = base_hrp_pos + (silent_aim.manipulated_origin - Camera.CFrame.Position)
            elseif fake_lag_enabled and fake_lag_CFrame then
                spoof_pos = fake_lag_CFrame.Position + pos_offset
            else spoof_pos = base_hrp_pos + pos_offset end
            if recently_shot and silent_aim and silent_aim.manipulated_origin then
                hrp.CFrame=CFrame.new(spoof_pos)*CFrame.Angles(0,select(2,hrp.CFrame:ToOrientation()),0)
            elseif aa_enabled then
                local _X,Y,_Z=Angled:ToOrientation()
                if aa_mode=="FlatRandom" then hrp.CFrame=CFrame.new(spoof_pos)*CFrame.Angles(0,Y,0)*CFrame.Angles(math.rad(90),0,0)
                else hrp.CFrame=CFrame.new(spoof_pos)*CFrame.Angles(0,Y,0) end
            elseif fake_lag_enabled and fake_lag_CFrame then
                hrp.CFrame=fake_lag_CFrame
            elseif fake_lag_enabled then
                hrp.CFrame=CFrame.new(spoof_pos)*CFrame.Angles(0,select(2,hrp.CFrame:ToOrientation()),0)
            end
            local pitch_to_send = aa_pitch_value
            if aa_mode=="FlatRandom" then
                pitch_to_send = 250
            elseif coincide.aa_pitch_mode == "Down" then
                pitch_to_send = -1
            elseif coincide.aa_pitch_mode == "Up" then
                pitch_to_send = 1
            elseif coincide.aa_pitch_mode == "Nod" then
                pitch_to_send = math.sin(tick() * 2)
            elseif coincide.aa_pitch_mode == "Random" then
                pitch_to_send = (math.random() * 2 - 1) * 0.5
            end
            local waist = char:FindFirstChild("Waist", true)
            if waist and waist:IsA("Motor6D") then
                if waist:GetAttribute("VantaWaistC0") == nil then waist:SetAttribute("VantaWaistC0", waist.C0) end
                local origC0 = waist:GetAttribute("VantaWaistC0")
                if aa_enabled and coincide.aa_visualize_pitch then
                    waist.C0 = origC0 * CFrame.Angles(math.clamp(pitch_to_send, -1, 1), 0, 0)
                else
                    waist.C0 = origC0
                end
            end
            ReplicatedStorage.Remotes.UpdateTilt:FireServer(pitch_to_send)
            end -- do
        end)
    end)
end

local function Notify(txt, duration, color)
    Library:Notification(txt, duration or 3, color or Color3.fromRGB(63, 201, 176))
end



local CombatTab   = Window:AddTab("Combat")
local VisualsTab  = Window:AddTab("Visuals")
local MiscTab     = Window:AddTab("Misc")
local SettingsTab = Window:AddTab("Settings")

local function wrapSection(sec)
	local api = {}
	function api:Toggle(opts)
		local t = sec:AddToggle({
			Flag = opts.Flag,
			Title = opts.Name or opts.Title or "Toggle",
			Default = opts.Default,
			LabelColor = opts.LabelColor,
			Callback = opts.Callback,
		})
		local wrap = {}
		function wrap:Colorpicker(cpOpts)
			return t:AddColorPicker(cpOpts)
		end
		function wrap:Keybind(kbOpts)
			return t:AddKeybind(kbOpts)
		end
		return wrap
	end
	function api:Slider(opts)
		return sec:AddSlider({
			Flag = opts.Flag,
			Title = opts.Name or opts.Title or "Slider",
			Min = opts.Min,
			Max = opts.Max,
			Default = opts.Default,
			Step = opts.Increment or opts.Step or 1,
			Decimals = opts.Decimals,
			Suffix = opts.Suffix,
			Callback = opts.Callback,
		})
	end
	function api:Dropdown(opts)
		return sec:AddDropdown({
			Flag = opts.Flag,
			Title = opts.Name or opts.Title,
			Values = opts.Options or opts.Values or {},
			Default = opts.Default,
			Multi = opts.Multi,
			Callback = opts.Callback,
		})
	end
	function api:Button(opts)
		return sec:AddButton(opts.Name or opts.Title or "Button", opts.Callback)
	end
	function api:Label(text, color)
		local l = sec:AddLabel(text, color)
		local wrap = {}
		function wrap:Colorpicker(cpOpts)
			return l:AddColorPicker(cpOpts)
		end
		return wrap
	end
	return api
end

local function wrapPage(tab, forceSide)
	local page = {}
	function page:Section(opts)
		local sideNum = forceSide or opts.Side or 1
		local side = (sideNum == 2) and "Right" or "Left"
		return wrapSection(tab:AddSection(side, opts.Name or "Section"))
	end
	return page
end

local CombatPage  = wrapPage(CombatTab)
local VisualsPage = wrapPage(VisualsTab)
local MiscPage    = wrapPage(MiscTab)

local AimbotCat     = CombatPage
local TrigBotCat    = CombatPage
local GunModCat     = CombatPage
local AntiAimCat    = CombatPage
local TPKillCat     = CombatPage
local PlrESPCat     = VisualsPage
local CrpESPCat     = VisualsPage
local OtherCat      = VisualsPage
local CrossCat      = MiscPage
local WorldCat      = wrapPage(MiscTab, 2)
local CamEffectCat  = MiscPage
local ViewMdCat     = wrapPage(MiscTab, 2)
local FreecamCat    = MiscPage
local InvCat        = MiscPage
local MoveCat       = MiscPage
local FlyCat        = MiscPage
local SoundCat      = wrapPage(MiscTab, 2)
local DetectCat     = wrapPage(MiscTab, 2)
local HitLogCat     = MiscPage

-- Settings Tab
do
	local MenuSettings = SettingsTab:AddSection("Left", "Menu")
	local MenuBind = MenuSettings:AddToggle({ Flag = "Settings_MenuKeyToggle", Title = "Menu Keybind", Default = true })
	MenuBind:AddKeybind({
		Flag = "MenuKeybind",
		Default = Window.ToggleKey,
		SyncToggle = false,
		ChangedCallback = function(newKey)
			if typeof(newKey) == "EnumItem" and (newKey :: EnumItem).EnumType == Enum.KeyCode then
				Window.ToggleKey = newKey :: Enum.KeyCode
			end
		end,
	})
	local AccentToggle = MenuSettings:AddToggle({ Flag = "Settings_AccentToggle", Title = "Accent Color", Default = true })
	AccentToggle:AddColorPicker({
		Flag = "Settings_AccentColor",
		Default = Window.Theme.Accent,
		Callback = function(c)
			Window:SetThemeColor("Accent", c)
			Library.Theme.Accent = c
		end,
	})
	MenuSettings:AddButton("Unload Menu", function()
		Window:Unload()
	end)

	local ConfigSection = SettingsTab:AddSection("Right", "Configs")
	local savedConfigs = {}
	local hasFS = (type(isfolder) == "function" and type(makefolder) == "function" and type(writefile) == "function" and type(readfile) == "function" and type(listfiles) == "function")
	local cfgFolder = "vanta.wtf/Configs"
	if hasFS then
		pcall(function()
			if not isfolder("vanta.wtf") then makefolder("vanta.wtf") end
			if not isfolder(cfgFolder) then makefolder(cfgFolder) end
		end)
	end
	local ConfigNameBox = ConfigSection:AddTextbox({ Flag = "Config_Name", Title = "Config Name", Default = "default", Placeholder = "Enter name..." })
	local ConfigSelect = ConfigSection:AddDropdown({ Flag = "Config_Selected", Title = "Saved Configs", Values = { "default" }, Default = "default" })
	local function refreshConfigs()
		local names = {}
		if hasFS then
			pcall(function()
				for _, path in ipairs(listfiles(cfgFolder)) do
					local base = path:match("([^/\\]+)%.json$")
					if base then table.insert(names, base) end
				end
			end)
		else
			for k in pairs(savedConfigs) do table.insert(names, k) end
		end
		table.sort(names)
		if #names == 0 then names = { "default" } end
		ConfigSelect:SetValues(names)
	end
	refreshConfigs()
	ConfigSection:AddButton("Save Config", function()
		local name = ConfigNameBox:Get()
		if name == "" then name = "default" end
		local data = Window:ExportConfig()
		if hasFS then
			pcall(writefile, cfgFolder .. "/" .. name .. ".json", data)
		else
			savedConfigs[name] = data
		end
		refreshConfigs()
		ConfigSelect:Set(name)
		Notify("Saved config: " .. name, 2.5)
	end)
	ConfigSection:AddButton("Load Config", function()
		local name = ConfigSelect:Get()
		local raw = savedConfigs[name]
		if hasFS then
			pcall(function()
				local p = cfgFolder .. "/" .. name .. ".json"
				if isfile(p) then raw = readfile(p) end
			end)
		end
		if raw then
			Window:ImportConfig(raw)
			Notify("Loaded config: " .. name, 2.5)
		end
	end)
	ConfigSection:AddButton("Print JSON Config", function()
		print("[vanta.wtf Config]", Window:ExportConfig())
	end)
end
do
    local AimL = AimbotCat:Section({ Name = "Silent Aim", Side = 1 })
    local AimR = AimbotCat:Section({ Name = "Options",    Side = 2 })

    AimL:Toggle({ Name="Silent Aim",           Flag="sa_enabled",        Callback=function(v) silent_aim.enabled=v end })
    AimL:Dropdown({ Name="Aim Part",           Flag="sa_hitreg",          Default="Head", Options={"Head","FaceHitBox","HeadTopHitbox","UpperTorso","LowerTorso","HumanoidRootPart","LeftFoot","LeftLowerLeg","LeftUpperLeg","LeftHand","LeftLowerArm","LeftUpperArm","RightFoot","RightLowerLeg","RightUpperLeg","RightHand","RightLowerArm","RightUpperArm"}, Callback=function(v) silent_aim.part=v end })
    AimL:Toggle({ Name="Randomize Hit Part",   Flag="sa_random_part",     Callback=function(v) silent_aim.random_part=v end })
    AimL:Toggle({ Name="Instant Hit",          Flag="sa_instant",         Callback=function(v) silent_aim.instant=v end })
    AimL:Toggle({ Name="Wallbang",             Flag="sa_wallbang",        Callback=function(v) silent_aim.testwallbang=v end })
    AimL:Toggle({ Name="Manipulation",         Flag="sa_corner",          Callback=function(v) silent_aim.corner_shoot=v end })
    AimL:Slider({ Name="Manipulation Distance",Flag="sa_corner_dist",     Min=1,Max=10,Increment=0.5,Decimals=1,Default=10, Callback=function(v) silent_aim.corner_shoot_dist=v end })
    AimL:Toggle({ Name="Underground Scan",     Flag="sa_ug_manip",        Callback=function(v) coincide.ug_manip=v; coincide.ug_manip_dirty=true end })
    AimL:Toggle({ Name="Team Check",           Flag="sa_teamcheck",       Callback=function(v) coincide.team_check=v end })
    AimL:Toggle({ Name="Crosshair Status",     Flag="sa_crosshairstat",   Callback=function(v) silent_aim.crosshair_status=v end })
    AimL:Toggle({ Name="Target Indicator",     Flag="sa_target_ind",      Callback=function(v) silent_aim.indicator=v end }):Colorpicker({ Flag="sa_target_ind_col", Default=Color3.fromRGB(139,77,255), Callback=function() end })
    AimL:Toggle({ Name="Target AI",            Flag="sa_npcaim",          Callback=function(v) silent_aim.target_npc=v end })
    AimL:Toggle({ Name="Target Heli",          Flag="sa_heliaim",         Callback=function(v) silent_aim.target_heli=v end })
    AimL:Toggle({ Name="Use FOV",              Flag="sa_fov",             Callback=function(v) silent_aim.fov=v end })
    AimL:Toggle({ Name="Show FOV Circle",      Flag="sa_fov_show",        Callback=function(v) silent_aim.fov_show=v end }):Colorpicker({ Flag="sa_fov_color",       Default=Color3.new(1,1,1), Alpha=0, Callback=function(v) silent_aim.fov_color=v end })
    AimL:Toggle({ Name="FOV Rainbow",          Flag="sa_fov_rainbow",     Callback=function() end })
    AimL:Toggle({ Name="FOV Outline Glow",     Flag="sa_fov_outline",     Callback=function(v) silent_aim.fov_outline=v end })
    AimL:Slider({ Name="FOV Size",             Flag="sa_fov_size",        Min=10,Max=1000,Increment=1, Default=100, Callback=function(v) silent_aim.fov_size=v end })
    AimL:Slider({ Name="FOV Glow Intensity",   Flag="sa_fov_glow",        Min=1,Max=100,Increment=1, Default=10, Callback=function(v) silent_aim.fov_glow_intensity=v/10 end })
    AimL:Toggle({ Name="Snapline",             Flag="sa_snapline",        Callback=function(v) silent_aim.target_line=v end }):Colorpicker({ Flag="sa_snapline_col",   Default=Color3.new(1,1,1), Callback=function() end })
    AimL:Dropdown({ Name="Snapline Origin",    Flag="sa_snapline_orig",   Default="Mouse", Options={"Mouse","Center"}, Callback=function() end })

    AimR:Toggle({ Name="Bullet Tracer",        Flag="sa_tracer",          Callback=function(v) silent_aim.tracer=v end }):Colorpicker({ Flag="sa_tracer_color",    Default=Color3.new(1,1,1), Alpha=0, Callback=function(v) silent_aim.tracer_color=v end })
    AimR:Label("Tracer Pulse"):Colorpicker({ Flag="sa_tracer_color2",   Default=Color3.fromRGB(0,128,255), Alpha=0, Callback=function(v) silent_aim.tracer_color2=v end })
    AimR:Toggle({ Name="Enemy Tracers",        Flag="sa_enemy_tracers",   Callback=function(v) coincide.enemy_tracers=v end })
    AimR:Dropdown({ Name="Tracer Style",       Flag="sa_tracer_style",    Options={"Tracer 1","Tracer 2","Flat","Classic","Lightning","Laser","Energy","Strand"}, Callback=function(v) silent_aim.tracer_style=v end })
    AimR:Slider({ Name="Tracer Thickness",     Flag="sa_tracer_thick",    Min=1,Max=100,Increment=1, Default=5, Callback=function(v) silent_aim.tracer_thickness=v/10 end })
    AimR:Slider({ Name="Tracer Lifetime",      Flag="sa_tracer_life",     Min=1,Max=50,Increment=1, Default=10, Callback=function(v) silent_aim.tracer_lifetime=v/10 end })
    AimR:Toggle({ Name="Instant Equip",        Flag="instant_equip",      Callback=function(v) instant_equip=v end })
    Library:Connect(Camera.ChildAdded, function(child)
        if not instant_equip then return end
        if child.Name == Players.LocalPlayer.Name then return end
        if not child:IsA("Model") then return end
        task.spawn(function()
            local iters = 0
            while child.Parent and iters < 500 do
                iters += 1
                local hum = child:FindFirstChildOfClass("Humanoid")
                if hum and hum.Animator then
                    for _, track in ipairs(hum.Animator:GetPlayingAnimationTracks()) do
                        if track.Animation.Name == "Equip" then
                            pcall(function()
                                track:AdjustSpeed(15)
                                track.TimePosition = track.Length - 0.01
                            end)
                            return
                        end
                    end
                end
                task.wait(0.001)
            end
        end)
    end)
    AimR:Toggle({ Name="Auto Shoot Packet",    Flag="autoshoot_packet",   Callback=function(v) packetautoshoot=v end })
    AimR:Toggle({ Name="Packet Prediction",    Flag="packetpred_tog",     Callback=function(v) packetpred=v end })
    AimR:Toggle({ Name="Hitscan",              Flag="packetscan_tog",     Callback=function(v) packetscan=v end })
    AimR:Toggle({ Name="Hitscan Walls",        Flag="packetthruscan_tog", Callback=function(v) packetthruscan=v end })
    AimR:Slider({ Name="Shoot Speed Mult",     Flag="shootspeed_slider",  Min=1,Max=30,Increment=1, Default=10, Callback=function(v) shootspeed=v/10 end })

    -- FOV circle, Snapline & 2D Hitmarker drawings
    local CircleInline  = cheat.utility.new_drawing("Circle", {Transparency=0, Thickness=1, ZIndex=2, Visible=false, Filled=false, NumSides=64})
    local SnapLine      = cheat.utility.new_drawing("Line",   {Transparency=1, Thickness=1, ZIndex=2, Visible=false})
    local CSText        = cheat.utility.new_drawing("Text",   {Center=true, Outline=true, Size=16, ZIndex=3, Visible=false})
    local fov_glow      = {}
    for i=1,20 do fov_glow[i]=cheat.utility.new_drawing("Circle",{Thickness=1,ZIndex=1,Visible=false}) end
    local hm_arms = {}
    for i=1,4 do hm_arms[i] = cheat.utility.new_drawing("Line", {Thickness=1.5, ZIndex=5, Visible=false}) end
    local _gi = cloneref(game:GetService("GuiService")):GetGuiInset()
    local _mc = Players.LocalPlayer:GetMouse()
    local _fov_glow_was_visible = false
    local _fov_hue = 0
    Library:Connect(RunService.RenderStepped, LPH_NO_VIRTUALIZE(function(dt)
        local pos = Vector2.new(_mc.X, _mc.Y + _gi.Y)
        local fov_active = silent_aim.fov_show == true
        local fov_col = silent_aim.fov_color
        if Library.Flags.sa_fov_rainbow then
            _fov_hue = (_fov_hue + (dt or 0.016) * 0.35) % 1
            fov_col = Color3.fromHSV(_fov_hue, 0.85, 1)
        end
        CircleInline.Position    = pos
        CircleInline.Transparency = 0
        CircleInline.Radius   = silent_aim.fov_size
        CircleInline.Color    = fov_col
        CircleInline.Visible  = fov_active
        local gv = fov_active and silent_aim.fov_outline == true
        if gv then
            local intensity = silent_aim.fov_glow_intensity
            local th = 1 + (intensity * 0.5)
            for i = 1, 10 do
                local oc = fov_glow[i]
                oc.Position    = pos
                oc.Radius      = silent_aim.fov_size + (i * (intensity * 0.5))
                oc.Color       = fov_col
                oc.Transparency= 0.2 - (i * 0.02)
                oc.Thickness   = th
                oc.Visible     = true
                local ic = fov_glow[i + 10]
                ic.Position    = pos
                ic.Radius      = math.max(0, silent_aim.fov_size - (i * (intensity * 0.5)))
                ic.Color       = fov_col
                ic.Transparency= 0.2 - (i * 0.02)
                ic.Thickness   = th
                ic.Visible     = true
            end
            _fov_glow_was_visible = true
        elseif _fov_glow_was_visible then
            for i = 1, 20 do fov_glow[i].Visible = false end
            _fov_glow_was_visible = false
        end
        if silent_aim.target_line and silent_aim.target_part and silent_aim.target_part.Parent then
            local sp, onScr = Camera:WorldToViewportPoint(silent_aim.target_part.Position)
            if onScr and sp.Z > 0 then
                local origPt = (Library.Flags.sa_snapline_orig == "Center") and (Camera.ViewportSize * 0.5) or pos
                local sc = Library.Flags.sa_snapline_col
                SnapLine.From = origPt
                SnapLine.To = Vector2.new(sp.X, sp.Y)
                SnapLine.Color = (sc and sc.Color) or Color3.new(1, 1, 1)
                SnapLine.Visible = true
            else
                SnapLine.Visible = false
            end
        else
            SnapLine.Visible = false
        end
        if Library.Flags.fx_hitmarker and #cheat.utility._hitmarker_events > 0 then
            local latest = cheat.utility._hitmarker_events[#cheat.utility._hitmarker_events]
            local life = Library.Flags.fx_hitmarker_life or 0.8
            local age = tick() - latest.created
            if age <= life then
                local alpha = 1 - (age / life)
                local sz = Library.Flags.fx_hitmarker_size or 10
                local gap = 4
                local center = Camera.ViewportSize * 0.5
                if Library.Flags.fx_hitmarker_pos == "Target" and latest.pos then
                    local sp, onScr = Camera:WorldToViewportPoint(latest.pos)
                    if onScr and sp.Z > 0 then center = Vector2.new(sp.X, sp.Y) end
                end
                local hc = Library.Flags.fx_hitmarker_col
                local hcol = (hc and hc.Color) or Color3.new(1, 1, 1)
                local dirs = { Vector2.new(-1,-1), Vector2.new(1,-1), Vector2.new(-1,1), Vector2.new(1,1) }
                for i = 1, 4 do
                    hm_arms[i].From = center + dirs[i] * gap
                    hm_arms[i].To = center + dirs[i] * (gap + sz)
                    hm_arms[i].Color = hcol
                    hm_arms[i].Transparency = alpha
                    hm_arms[i].Visible = true
                end
            else
                table.clear(cheat.utility._hitmarker_events)
                for i = 1, 4 do hm_arms[i].Visible = false end
            end
        else
            for i = 1, 4 do hm_arms[i].Visible = false end
        end
        if silent_aim.crosshair_status and silent_aim.target_part then
            CSText.Visible  = true
            CSText.Position = pos + Vector2.new(0, (silent_aim.fov and silent_aim.fov_show) and (silent_aim.fov_size + 5) or 20)
            if silent_aim.manipulated then
                CSText.Text = "manipulated"; CSText.Color = Color3.new(1,1,0)
            elseif silent_aim.isvisible then
                CSText.Text = silent_aim.is_npc and "ai visible" or "visible"; CSText.Color = Color3.new(0.3,1,0.45)
            elseif silent_aim.is_npc then
                CSText.Text = "ai hidden"; CSText.Color = Color3.new(0.5,0.7,1)
            else
                CSText.Text = "hidden"; CSText.Color = Color3.new(1,0.3,0.3)
            end
        else
            CSText.Visible = false
        end
    end))
    do
        local rems = ReplicatedStorage:FindFirstChild("Remotes")
        local projRep = rems and rems:FindFirstChild("ProjectileReplicate")
        if projRep and projRep:IsA("RemoteEvent") then
            Library:Connect(projRep.OnClientEvent, function(origin, direction)
                if silent_aim.tracer and coincide.enemy_tracers and typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                    spawn_styled_beam(origin, origin + direction * 3500, silent_aim.tracer_color, silent_aim.tracer_color2, silent_aim.tracer_style, silent_aim.tracer_lifetime)
                end
            end)
        end

        local indGui = Instance.new("ScreenGui", Window.ScreenGui.Parent)
        indGui.Name = "VantaTargetIndicator"
        indGui.IgnoreGuiInset = true
        indGui.DisplayOrder = 4
        coincide.target_hud_gui = indGui

        local indHolder = Instance.new("Frame", indGui)
        indHolder.AnchorPoint = Vector2.new(0.5, 0.5)
        indHolder.Position = UDim2.new(0.5, 0, 0.5, 70)
        indHolder.Size = UDim2.fromOffset(180, 36)
        indHolder.BackgroundTransparency = 1
        indHolder.Visible = false

        local indBrand = Instance.new("TextLabel", indHolder)
        indBrand.BackgroundTransparency = 1
        indBrand.Position = UDim2.new(0, 0, 0, 2)
        indBrand.Size = UDim2.new(1, 0, 0, 14)
        indBrand.Font = Enum.Font.GothamBold
        indBrand.TextSize = 11
        indBrand.TextStrokeTransparency = 0
        indBrand.RichText = true

        local indStatus = Instance.new("TextLabel", indHolder)
        indStatus.BackgroundTransparency = 1
        indStatus.Position = UDim2.new(0, 0, 0, 17)
        indStatus.Size = UDim2.new(1, 0, 0, 14)
        indStatus.Font = Enum.Font.Gotham
        indStatus.TextSize = 11
        indStatus.TextStrokeTransparency = 0
        indStatus.RichText = true

        local function richCol(c)
            return string.format("rgb(%d,%d,%d)", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
        end

        cheat.utility.new_renderstepped(function()
            if not silent_aim.indicator or not silent_aim.target_part then
                indHolder.Visible = false
                return
            end
            indHolder.Visible = true
            local colFlag = Library.Flags.sa_target_ind_col
            local accent = (colFlag and colFlag.Color) or Window.Theme.Accent
            indBrand.Text = string.format('<font color="rgb(220,220,228)">vanta.</font><font color="%s">wtf</font>', richCol(accent))
            local stateLabel, stateCol
            if tpkill_enabled then
                stateLabel, stateCol = "Magic Bullet", Color3.fromRGB(255, 70, 90)
            elseif silent_aim.manipulated then
                stateLabel, stateCol = "Manipulated", Color3.fromRGB(255, 165, 50)
            elseif silent_aim.isvisible then
                stateLabel, stateCol = "Visible", Color3.fromRGB(80, 255, 120)
            else
                stateLabel, stateCol = "Hidden", Color3.fromRGB(255, 80, 80)
            end
            local targetName = silent_aim.target_part.Parent and silent_aim.target_part.Parent.Name or ""
            if stateLabel then
                indStatus.Text = string.format('<font color="%s">%s</font> <font color="rgb(140,140,150)">- %s (%s)</font>', richCol(stateCol), stateLabel, targetName, silent_aim.target_part.Name)
            else
                indStatus.Text = string.format('<font color="rgb(140,140,150)">%s (%s)</font>', targetName, silent_aim.target_part.Name)
            end
        end)
    end
end

do
    local TrigL = TrigBotCat:Section({ Name = "Triggerbot", Side = 1 })
    TrigL:Toggle({ Name="Enabled",              Flag="triggerbot_on",    Callback=function(v) silent_aim.triggerbot=v end }):Keybind({ Flag="triggerbot_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["triggerbot_on"] then Library.SetFlags["triggerbot_on"](v) end end })
    TrigL:Toggle({ Name="Shoot On Manipulated",  Flag="triggerbot_manip", Callback=function(v) silent_aim.triggerbot_manipulation=v end })
end

do
    local KAL = AimbotCat:Section({ Name = "Kill Aura", Side = 1 })
    KAL:Toggle({ Name="Kill Aura", Flag="ka_enabled", Callback=function(v) coincide.killaura = v end }):Keybind({ Flag="ka_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["ka_enabled"] then Library.SetFlags["ka_enabled"](v) end end })
    KAL:Slider({ Name="Distance",  Flag="ka_dist",    Min=1, Max=30, Increment=1, Default=8, Suffix="m", Callback=function(v) coincide.killaura_dist = v end })

    local RBL = AimbotCat:Section({ Name = "Ragebot", Side = 1 })
    RBL:Toggle({ Name="Enabled",  Flag="rb_enabled", Callback=function(v) coincide.ragebot = v end }):Keybind({ Flag="rb_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["rb_enabled"] then Library.SetFlags["rb_enabled"](v) end end })
    RBL:Toggle({ Name="Autowall", Flag="rb_autowall", Callback=function(v) coincide.autowall = v end })
end

do
    local GML = GunModCat:Section({ Name = "Gun Mods", Side = 1 })

    GML:Toggle({ Name="No Spread",         Flag="gm_nospread",        Callback=function(v) silent_aim.nospread=v end })
    GML:Toggle({ Name="No Gun Bob",        Flag="gm_nobob",           Callback=function(v) nobob=v end })
    GML:Toggle({ Name="Instant Aim",       Flag="gm_instantaim",      Callback=function(v) instantaim=v end })
    GML:Toggle({ Name="Force Auto",        Flag="gm_forceauto",       Callback=function(v) forceauto=v end })
    GML:Toggle({ Name="Rapid Fire",        Flag="gm_rapidfire",       Callback=function(v) rapid_fire=v end })
    GML:Slider({ Name="Rapid Fire Delay",  Flag="gm_rapidfire_delay", Min=1,Max=50,Increment=1, Default=5, Callback=function(v) rapid_fire_delay=v/100 end })
    GML:Toggle({ Name="Instant Mosin (R7)",Flag="gm_rapidr7",         Callback=function(v)
        if v then
            for _,a in pairs(ReplicatedStorage.AmmoTypes:GetChildren()) do
                if not original_recoils[a] then original_recoils[a]=a:GetAttribute("RecoilStrength") end
                a:SetAttribute("RecoilStrength",1)
            end
        else
            for _,a in pairs(ReplicatedStorage.AmmoTypes:GetChildren()) do
                if original_recoils[a] then a:SetAttribute("RecoilStrength",original_recoils[a]) end
            end
        end
    end })
    GML:Toggle({ Name="No Recoil",             Flag="gm_norecoil",        Callback=function(v) norecoil=v end })
    GML:Toggle({ Name="Remove Sway",           Flag="gm_nosway",          Callback=function(v) coincide.remove_sway=v end })
    GML:Toggle({ Name="Remove Tilt",           Flag="gm_notilt",          Callback=function(v) coincide.remove_tilt=v end })
    GML:Toggle({ Name="Remove Movement Anims", Flag="gm_nomoveanim",      Callback=function(v) coincide.remove_move_anim=v end })
    GML:Toggle({ Name="Remove Occlusions",     Flag="gm_noocc",           Callback=function(v) coincide.remove_occlusions=v end })
    GML:Toggle({ Name="Force ADS",             Flag="gm_forceads",        Callback=function(v) coincide.force_ads=v end })
    GML:Toggle({ Name="Remove Weight",         Flag="gm_noweight",        Callback=function(v) coincide.remove_weight=v end })
end


do
    local AAL = AntiAimCat:Section({ Name = "Anti Aim", Side = 1 })
    local AAR = AntiAimCat:Section({ Name = "Options",  Side = 2 })

    AAL:Toggle({ Name="Enabled",  Flag="aa_enabled",  Callback=function(v)
        aa_enabled = v
        if not v then
            local c=Players.LocalPlayer.Character
            if c and c:FindFirstChildOfClass("Humanoid") then
                c.Humanoid.AutoRotate=true
            end
        end
    end })
    AAL:Dropdown({ Name="Mode",      Flag="aa_mode",      Options={"Reverse","Spin","Random","FlatRandom","None"}, Callback=function(v) aa_mode=v end })
    AAL:Slider({ Name="Yaw Offset",  Flag="aa_yaw",       Min=-360,Max=360,Increment=1, Default=0, Callback=function(v) aa_yaw_offset=v end })
    AAL:Dropdown({ Name="Pitch Mode",Flag="aa_pitch_mode",Options={"None","Down","Up","Nod","Random"}, Default="None", Callback=function(v) coincide.aa_pitch_mode=v end })
    AAL:Slider({ Name="Pitch Tilt",  Flag="aa_pitch",     Min=-250,Max=250,Increment=1, Default=0, Callback=function(v) aa_pitch_value=v end })
    AAL:Toggle({ Name="Visualize Pitch",Flag="aa_vispitch",Callback=function(v) coincide.aa_visualize_pitch=v end })
    AAL:Toggle({ Name="Resolve Pitch",  Flag="resolve_pitch_tog", Callback=function(v) coincide.resolve_pitch=v end })
    AAL:Toggle({ Name="Fake Lag",    Flag="fakelag_on",   Callback=function(v) fake_lag_enabled=v end }):Keybind({ Flag="fakelag_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["fakelag_on"] then Library.SetFlags["fakelag_on"](v) end end })
    AAL:Slider({ Name="Fake Lag Interval",Flag="fakelag_int",Min=1,Max=7,Increment=1, Default=4, Callback=function(v) fake_lag_interval=v/10 end })
    AAL:Toggle({ Name="Resolve Desync",   Flag="resolve_desync_tog", Callback=function(v) resolve_desync=v end }):Keybind({ Flag="resolve_desync_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["resolve_desync_tog"] then Library.SetFlags["resolve_desync_tog"](v) end end })

    AAR:Toggle({ Name="Visualize Server Pos",   Flag="vis_server_pos",   Callback=function(v) visualize_server_pos=v end }):Colorpicker({ Flag="vis_server_color", Default=Color3.fromRGB(255,50,50), Alpha=0, Callback=function(v) visualize_color=v end })
    AAR:Slider({ Name="Visualize Transparency", Flag="vis_server_trans", Min=0,Max=100,Increment=1, Default=0, Callback=function(v) visualize_transparency=v/100 end })
    AAR:Toggle({ Name="Custom Offset",          Flag="aa_cust_offset",   Callback=function(v) aa_custom_offset=v end })
    AAR:Slider({ Name="Offset Radius",          Flag="aa_cust_rad",      Min=1,Max=50,Increment=1, Default=5, Callback=function(v) aa_custom_offset_radius=v/10 end })
    AAR:Toggle({ Name="Floor Clip",             Flag="aa_floor_clip",    Callback=function(v) aa_floor_clip=v end })
    AAR:Slider({ Name="Floor Clip Depth",       Flag="aa_floor_depth",   Min=0,Max=50,Increment=1, Default=30, Callback=function(v) aa_floor_clip_depth=v/10; _aa_floor_v3=Vector3.new(0,-aa_floor_clip_depth,0) end })
    AAR:Toggle({ Name="UG Resolver (Hold X)",   Flag="ug_resolver_tog",  Callback=function(v) ug_resolver_enabled=v; if not v then ug_resolver_holding=false end end })
    AAR:Slider({ Name="UG Resolver Depth",      Flag="ug_resolver_d",    Min=5,Max=100,Increment=1, Default=30, Callback=function(v) ug_resolver_depth=v end })
end

do
    local TPL = TPKillCat:Section({ Name = "TP Kill", Side = 1 })
    local TPR = TPKillCat:Section({ Name = "Options", Side = 2 })

    TPL:Toggle({ Name="TP Kill",       Flag="tpkill_on",       Callback=function(v)
        tpkill_enabled = v
        local char=Players.LocalPlayer.Character
        local hrp=char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        if v then
            if tick()-tpkill_last_used < 5 then
                Library.SetFlags["tpkill_on"](false)
                Notify("TP Kill on cooldown!")
                return
            end
            local tp = silent_aim and silent_aim.target_part
            if tp then
                current_tp_target   = tp
                tpkill_original_cf  = hrp.CFrame
                tpkill_start_time   = tick()
                fake_platform       = Instance.new("Part")
                fake_platform.Size           = Vector3.new(10,1,10)
                fake_platform.Anchored       = true
                fake_platform.CanCollide     = true
                fake_platform.Transparency   = 1
                fake_platform.Name           = "TPKillPlatform"
                fake_platform.Parent         = workspace
                hrp.CFrame = CFrame.new(current_tp_target.Position + _tpkill_h_v3) * hrp.CFrame.Rotation
                Notify("TP Kill: Teleported!")
            else
                current_tp_target = nil
                Library.SetFlags["tpkill_on"](false)
                Notify("TP Kill: No target")
            end
        else
            if tpkill_original_cf then tpkill_last_used = tick() end
            if tpkill_original_cf and hrp then
                hrp.CFrame = tpkill_original_cf + Vector3.new(0,2,0)
                if cheat.real_CFrame then cheat.real_CFrame = hrp.CFrame end
                hrp.AssemblyLinearVelocity = Vector3.new(0,0,0)
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then hum:ChangeState(Enum.HumanoidStateType.Landed) end
                tpkill_original_cf = nil
                current_tp_target  = nil
                Notify("TP Kill: Returned")
                if fake_platform then fake_platform:Destroy(); fake_platform=nil end
            end
        end
    end }):Keybind({ Flag="tpkill_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["tpkill_on"] then Library.SetFlags["tpkill_on"](v) end end })
    TPL:Toggle({ Name="Show Charge Bar",   Flag="tpkill_bar",       Default=false, Callback=function(v) tpkill_show_bar=v end })
    TPR:Slider({ Name="Height Offset",     Flag="tpkill_h",         Min=5,Max=300,Increment=1, Default=200, Callback=function(v)
        tpkill_height=v; _tpkill_h_v3=Vector3.new(0,v,0)
        if tpkill_enabled then
            local char=Players.LocalPlayer.Character
            local hrp=char and char:FindFirstChild("HumanoidRootPart")
            if hrp and current_tp_target and current_tp_target.Parent then
                hrp.CFrame=CFrame.new(current_tp_target.Position+_tpkill_h_v3)*hrp.CFrame.Rotation
            end
        end
    end })
    TPR:Toggle({ Name="Auto Look At Target",Flag="tpkill_autolook", Callback=function(v) tpkill_autolook=v end })
    TPR:Toggle({ Name="Auto Triggerbot",   Flag="tpkill_autotbot",  Callback=function(v) tpkill_autotbot=v end })

    -- TP Kill charge bar
    local _tpbar_ready    = Color3.fromRGB(80,210,80)
    local _tpbar_cooldown = Color3.fromRGB(120,120,120)

    local tpk_gui = Instance.new("ScreenGui", Window.ScreenGui.Parent)
    cheat.tpk_gui = tpk_gui
    tpk_gui.Name = "TPKillBarGUI"; tpk_gui.DisplayOrder=1000; tpk_gui.IgnoreGuiInset=true

    -- two-layer glow: inner tight, outer soft falloff
    local tpk_glow = Instance.new("Frame", tpk_gui)
    tpk_glow.BackgroundTransparency=0.87; tpk_glow.BorderSizePixel=0; tpk_glow.ZIndex=0; tpk_glow.Visible=false
    Instance.new("UICorner", tpk_glow).CornerRadius=UDim.new(0,7)
    local tpk_glow2 = Instance.new("Frame", tpk_gui)
    tpk_glow2.BackgroundTransparency=0.94; tpk_glow2.BorderSizePixel=0; tpk_glow2.ZIndex=0; tpk_glow2.Visible=false
    Instance.new("UICorner", tpk_glow2).CornerRadius=UDim.new(0,11)

    -- main bar: grey background, accent stroke
    local tpk_outer = Instance.new("Frame", tpk_gui)
    tpk_outer.BorderSizePixel=0; tpk_outer.Visible=false; tpk_outer.ZIndex=1
    Instance.new("UICorner", tpk_outer).CornerRadius=UDim.new(0,4)
    local _os = Instance.new("UIStroke", tpk_outer); _os.Thickness=1; _os.ApplyStrokeMode=Enum.ApplyStrokeMode.Border

    local tpk_label = Instance.new("TextLabel", tpk_gui)
    tpk_label.BackgroundTransparency=1; tpk_label.ZIndex=2
    tpk_label.Font=Enum.Font.GothamBold; tpk_label.TextSize=10; tpk_label.TextXAlignment=Enum.TextXAlignment.Center
    tpk_label.TextStrokeTransparency=0.35; tpk_label.TextStrokeColor3=Color3.new(0,0,0)
    tpk_label.Size=UDim2.new(0,140,0,14)

    local _bar_cached_accent, _bar_cached_bg
    cheat.utility.new_heartbeat(function()
        local now        = tick()
        local is_active  = tpkill_enabled
        local time_since = now - tpkill_last_used
        local progress
        if is_active then
            progress = math.clamp(1-((now-tpkill_start_time)/5),0,1)
        else
            progress = math.clamp(time_since/5,0,1)
        end
        local accent = Library.Theme["Accent"]
        local bg     = Library.Theme["Background 1"]
        if accent ~= _bar_cached_accent or bg ~= _bar_cached_bg then
            _bar_cached_accent = accent
            _bar_cached_bg     = bg
            tpk_outer.BackgroundColor3 = bg
            _os.Color                  = accent
            tpk_glow.BackgroundColor3  = accent
            tpk_glow2.BackgroundColor3 = accent
        end
        if tpkill_show_bar then
            local vp     = Camera.ViewportSize
            local bw, bh = 140, 5
            local bx     = vp.X/2 - bw/2
            local by     = vp.Y/2 + 22
            tpk_outer.Visible  = true
            tpk_outer.Size     = UDim2.new(0,bw,0,bh)
            tpk_outer.Position = UDim2.new(0,bx,0,by)
            tpk_label.Position = UDim2.new(0,bx,0,by+bh+4)

            local text_col, label_txt
            if is_active then
                text_col  = accent
                label_txt = "ACTIVE  "..math.ceil(5*(1-progress)).."s"
            elseif progress >= 1 then
                text_col  = _tpbar_ready
                label_txt = "READY"
            else
                text_col  = _tpbar_cooldown
                label_txt = "COOLDOWN  "..math.ceil(5*(1-progress)).."s"
            end
            tpk_label.Text       = label_txt
            tpk_label.TextColor3 = text_col

            tpk_glow.Visible           = true
            tpk_glow.Size              = UDim2.new(0, bw+6,  0, bh+6)
            tpk_glow.Position          = UDim2.new(0, bx-3,  0, by-3)
            tpk_glow2.Visible          = true
            tpk_glow2.Size             = UDim2.new(0, bw+14, 0, bh+14)
            tpk_glow2.Position         = UDim2.new(0, bx-7,  0, by-7)
        else
            tpk_outer.Visible  = false
            tpk_glow.Visible   = false
            tpk_glow2.Visible  = false
            tpk_label.Text     = ""
        end
        if not tpkill_enabled then return end
        if now - tpkill_start_time >= 5 then Library.SetFlags["tpkill_on"](false); return end
        local char = Players.LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and current_tp_target and current_tp_target.Parent then
            local frozen = current_tp_target.Position + _tpkill_h_v3
            hrp.CFrame   = CFrame.new(frozen) * hrp.CFrame.Rotation
            if fake_platform then fake_platform.CFrame = CFrame.new(frozen + _tpkill_plat_v3) end
        end
    end)

    pcall(RunService.UnbindFromRenderStep, RunService, "TPKillAutoLook"); RunService:BindToRenderStep("TPKillAutoLook",201,function()
        if tpkill_enabled and tpkill_autolook and current_tp_target and current_tp_target.Parent then
            Camera.CFrame = CFrame.new(Camera.CFrame.Position, current_tp_target.Position)
        end
    end)

    Library:Connect(Players.LocalPlayer.CharacterRemoving, function()
        if fake_platform then fake_platform:Destroy(); fake_platform = nil end
        if tpkill_enabled and Library.SetFlags["tpkill_on"] then
            Library.SetFlags["tpkill_on"](false)
        end
        current_tp_target  = nil
        tpkill_original_cf = nil
    end)
end

do
    local es    = cheat.EspLibrary.settings.enemy
    local ESPL  = PlrESPCat:Section({ Name = "Player ESP", Side = 1 })
    local ESPR  = PlrESPCat:Section({ Name = "Options",    Side = 2 })

    ESPL:Dropdown({ Name="Font",            Flag="esp_font",         Options={"UI","System","Plex","Monospace"}, Callback=function(v) cheat.EspLibrary.main_settings.textFont=Drawing.Fonts[v]; cheat.EspLibrary.icaca() end })
    ESPL:Slider({ Name="Font Size",         Flag="esp_fontsize",     Min=1,Max=30,Increment=1,Default=14, Callback=function(v) cheat.EspLibrary.main_settings.textSize=v; cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Force Render All",  Flag="ov_forcerender",Callback=function(v)
        if v then task.spawn(function()
            local last_req={}
            while Library.Flags.ov_forcerender do
                task.wait(0.5)
                pcall(function()
                    local rp  = ReplicatedStorage:FindFirstChild("Players")
                    local mc  = Players.LocalPlayer.Character
                    local mp  = mc and mc:FindFirstChild("HumanoidRootPart") and mc.HumanoidRootPart.Position
                    if rp and mp then
                        for _,p in pairs(Players:GetPlayers()) do
                            if p~=Players.LocalPlayer and (not p.Character or not p.Character:FindFirstChild("HumanoidRootPart")) then
                                local rpp = rp:FindFirstChild(p.Name)
                                local st  = rpp and rpp:FindFirstChild("Status")
                                local uac = st and st:FindFirstChild("UAC")
                                local pos = uac and uac:GetAttribute("LastVerifiedPos")
                                if pos and typeof(pos)=="Vector3" and (pos-mp).Magnitude<=12000 then
                                    local now = tick()
                                    if not last_req[p] or now-last_req[p]>1.5 then
                                        last_req[p]=now
                                        task.spawn(function() pcall(function() Players.LocalPlayer:RequestStreamAroundAsync(pos,0.5) end) end)
                                        task.wait(0.2)
                                    end
                                end
                            end
                        end
                    end
                end)
            end
        end) end
    end }):Keybind({ Flag="ov_forcerender_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["ov_forcerender"] then Library.SetFlags["ov_forcerender"](v) end end })
    ESPL:Toggle({ Name="Infinite Range",    Flag="esp_infinite",     Callback=function(v) cheat.EspLibrary.main_settings.infiniterange=v; cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Enable ESP",        Flag="esp_on",           Callback=function(v) es.enabled=v; cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Box ESP",              Flag="esp_box",          Callback=function(v) es.box=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_boxcol",         Default=Color3.new(1,1,1), Alpha=1,   Callback=function(v) local f=Library.Flags.esp_boxcol;         es.box_color[1]=v;             es.box_color[2]=(f and f.Alpha or 1);             cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Box Fill",             Flag="esp_boxfill",      Callback=function(v) es.box_fill=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_boxfillcol",     Default=Color3.new(1,1,1), Alpha=0.5, Callback=function(v) local f=Library.Flags.esp_boxfillcol;     es.box_fill_color[1]=v;        es.box_fill_color[2]=(f and f.Alpha or 0.5);       cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Name ESP",             Flag="esp_name",         Callback=function(v) es.realname=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_namecol",        Default=Color3.new(1,1,1), Alpha=1,   Callback=function(v) local f=Library.Flags.esp_namecol;        es.realname_color[1]=v;        es.realname_color[2]=(f and f.Alpha or 1);         cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Health Bar",           Flag="esp_health",       Callback=function(v) es.health=v; cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Distance",             Flag="esp_dist",         Callback=function(v) es.dist=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_distcol",        Default=Color3.new(1,1,1), Alpha=1,   Callback=function(v) local f=Library.Flags.esp_distcol;        es.dist_color[1]=v;            es.dist_color[2]=(f and f.Alpha or 1);             cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Text Outline",         Flag="esp_dist_outline", Callback=function(v) es.dist_outline=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_dist_outcol",   Default=Color3.new(0,0,0), Alpha=1,   Callback=function(v) es.dist_outline_color=v;     cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Weapon ESP",           Flag="esp_weapon",       Callback=function(v) es.weapon=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_wpcol",         Default=Color3.new(1,1,1), Alpha=1,   Callback=function(v) local f=Library.Flags.esp_wpcol;         es.weapon_color[1]=v;          es.weapon_color[2]=(f and f.Alpha or 1);           cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Skeleton",             Flag="esp_skeleton",     Callback=function(v) es.skeleton=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_skelcol",       Default=Color3.new(1,1,1), Alpha=1,   Callback=function(v) local f=Library.Flags.esp_skelcol;       es.skeleton_color[1]=v;        es.skeleton_color[2]=(f and f.Alpha or 1);         cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Chams",                Flag="esp_chams",        Callback=function(v) es.chams=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_chamscol",    Default=Color3.fromRGB(255,255,255), Alpha=0.7, Callback=function(v) local f=Library.Flags.esp_chamscol;    es.chams_fill_color[1]=v;   es.chams_fill_color[2]=(f and f.Alpha or 0.7); cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Chams Outline",        Flag="esp_chams_outline", Callback=function(v) es.chams_outline=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_chamsoutcol", Default=Color3.fromRGB(255,255,255), Alpha=0, Callback=function(v) local f=Library.Flags.esp_chamsoutcol; es.chamsoutline_color[1]=v; es.chamsoutline_color[2]=(f and f.Alpha or 0); cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Chams Visible Only",   Flag="esp_chams_vis",    Callback=function(v) es.chams_visible_only=v; cheat.EspLibrary.icaca() end })
    ESPL:Dropdown({ Name="Chams Material",     Flag="esp_chams_mat",    Options={"Neon","ForceField","Glass","SmoothPlastic","Wireframe"}, Callback=function(v) es.chams_material=v; cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Rainbow Chams",        Flag="esp_chams_rainbow", Callback=function(v) es.chams_rainbow=v end })
    ESPL:Toggle({ Name="Pulse Chams",          Flag="esp_chams_pulse",   Callback=function(v) es.chams_pulse=v end })
    ESPL:Toggle({ Name="Visible Split Chams",  Flag="esp_chams_split",   Callback=function(v) es.chams_visible_split=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="esp_chams_occ_col", Default=Color3.fromRGB(255,50,50), Alpha=0.5, Callback=function(v) local f=Library.Flags.esp_chams_occ_col; es.chams_occluded_color[1]=v; es.chams_occluded_color[2]=(f and f.Alpha or 0.5); cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Health Color Chams",   Flag="esp_chams_health",  Callback=function(v) es.chams_health_reactive=v; cheat.EspLibrary.icaca() end })
    ESPL:Toggle({ Name="Outline Pulse Chams",  Flag="esp_chams_outpulse",Callback=function(v) es.chams_outline_pulse=v end })
    ESPL:Toggle({ Name="Strobe Chams",         Flag="esp_chams_strobe",  Callback=function(v) es.chams_strobe=v end })
    ESPL:Toggle({ Name="Team Color Chams",     Flag="esp_chams_team",    Callback=function(v) es.chams_team_color=v; cheat.EspLibrary.icaca() end })
    ESPL:Slider({ Name="Chams Intensity (0=solid, 0.5=default, 1=fade)", Flag="esp_chams_intensity", Min=0, Max=1, Increment=0.01, Default=0.5, Callback=function(v) es.chams_intensity=v; cheat.EspLibrary.icaca() end })
    ESPL:Slider({ Name="Chams Saturation",     Flag="esp_chams_sat",      Min=0,Max=1,Increment=0.01,Default=1, Callback=function(v) es.chams_saturation=v end })

    ESPR:Label("Health Top"):Colorpicker({ Flag="esp_htop",    Default=Color3.new(0,1,0), Alpha=1, Callback=function(v) es.health_color_top=v;    cheat.EspLibrary.icaca() end })
    ESPR:Label("Health Bottom"):Colorpicker({ Flag="esp_hbottom", Default=Color3.new(1,0,0), Alpha=1, Callback=function(v) es.health_color_bottom=v; cheat.EspLibrary.icaca() end })
    ESPR:Slider({ Name="Health Bar Thickness", Flag="esp_hthick",    Min=1,Max=10,Increment=1, Default=2, Callback=function(v) es.health_thickness=v;   cheat.EspLibrary.icaca() end })
    ESPR:Slider({ Name="Health Glow Size",     Flag="esp_hglowsize", Min=1,Max=20,Increment=1, Default=5, Callback=function(v) es.health_glow_size=v;   cheat.EspLibrary.icaca() end })
end

do
    local es  = cheat.EspLibrary.settings.corpse
    local CrpL= CrpESPCat:Section({ Name = "Corpse ESP", Side = 1 })
    CrpL:Toggle({ Name="Enable",          Flag="cesp_on",       Callback=function(v) es.enabled=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="cesp_col",      Default=Color3.fromRGB(0,255,0), Alpha=0, Callback=function(v) es.color=v; cheat.EspLibrary.icaca() end })
    CrpL:Toggle({ Name="Show Name",       Flag="cesp_name",     Default=true, Callback=function(v) es.name=v; cheat.EspLibrary.icaca() end })
    CrpL:Toggle({ Name="Show Distance",   Flag="cesp_dist",     Callback=function(v) es.distance=v; cheat.EspLibrary.icaca() end })
    CrpL:Toggle({ Name="Outline",         Flag="cesp_outline",  Callback=function(v) es.outline=v; cheat.EspLibrary.icaca() end }):Colorpicker({ Flag="cesp_outcol", Default=Color3.new(0,0,0), Alpha=0, Callback=function(v) es.outline_color=v; cheat.EspLibrary.icaca() end })
end

do
    local cursor = {
        Enabled=false, Speed=0.5, Radius=25, Color=Color3.fromRGB(180,50,255),
        Thickness=1.7, Outline=false, Resize=false, Dot=false, Gap=10, TheGap=false,
        Font=Drawing.Fonts.Monospace, rainbow=false, sussy=false,
        Text = {
            Logo=false, LogoColor=Color3.new(1,1,1),
            Name=false,  NameColor=Color3.new(1,1,1),
            LogoFadingOffset=0,
        }
    }
    local CrL = CrossCat:Section({ Name = "Crosshair", Side = 1 })
    CrL:Toggle({ Name="Enable",    Flag="ch_on",      Callback=function(v) cursor.Enabled=v end }):Colorpicker({ Flag="ch_col",     Default=Color3.new(1,1,1), Alpha=0, Callback=function(v) cursor.Color=v end })
    CrL:Toggle({ Name="Spin",      Flag="ch_spin",    Callback=function(v) cursor.sussy=v end })
    CrL:Toggle({ Name="Rainbow",   Flag="ch_rainbow", Callback=function(v) cursor.rainbow=v end })
    CrL:Toggle({ Name="Outline",   Flag="ch_outline", Callback=function(v) cursor.Outline=v end })
    CrL:Toggle({ Name="Center Dot",Flag="ch_dot",     Callback=function(v) cursor.Dot=v end })
    CrL:Toggle({ Name="Show Logo", Flag="ch_logo",    Callback=function(v) cursor.Text.Logo=v end })
    CrL:Slider({ Name="Speed",     Flag="ch_speed",   Min=1,Max=150,Increment=1, Default=30, Callback=function(v) cursor.Speed=v/100 end })
    CrL:Slider({ Name="Radius",    Flag="ch_radius",  Min=1,Max=100,Increment=1, Default=25, Callback=function(v) cursor.Radius=v end })
    CrL:Slider({ Name="Thickness", Flag="ch_thick",   Min=1,Max=100,Increment=1, Default=15, Callback=function(v) cursor.Thickness=v/10 end })
    CrL:Slider({ Name="Gap",       Flag="ch_gap",     Min=0,Max=50,Increment=1, Default=10, Callback=function(v) cursor.Gap=v end })

    local lines = {}
    local outline    = cheat.utility.new_drawing("Square",{Visible=true,Size=Vector2.new(4,4),Color=Color3.fromRGB(0,0,0),Filled=true,ZIndex=1,Transparency=1})
    local dot        = cheat.utility.new_drawing("Square",{Visible=true,Size=Vector2.new(2,2),Color=cursor.Color,Filled=true,ZIndex=2,Transparency=1})
    local logotext   = cheat.utility.new_drawing("Text",{Visible=false,Font=Drawing.Fonts.Plex,Size=13,Color=Color3.fromRGB(138,128,255),ZIndex=3,Transparency=1,Text="vanta.wtf",Center=true,Outline=true})
    local nametext   = cheat.utility.new_drawing("Text",{Visible=false,Font=Drawing.Fonts.Plex,Size=13,Color=Color3.new(1,1,1),ZIndex=3,Transparency=1,Text=Players.LocalPlayer.Name,Center=true,Outline=true})
    for i=1,4 do
        lines[i] = {
            cheat.utility.new_drawing("Line",{Visible=true,From=Vector2.new(0,0),To=Vector2.new(0,0),Color=cursor.Color,Thickness=cursor.Thickness,ZIndex=2,Transparency=1}),
            cheat.utility.new_drawing("Line",{Visible=true,From=Vector2.new(0,0),To=Vector2.new(0,0),Color=Color3.new(0,0,0),Thickness=cursor.Thickness+2.5,ZIndex=1,Transparency=1}),
        }
    end
    local _rb,_rot = 0,0
    local _transp,_reverse = 0,false
    local _cgi     = cloneref(game:GetService("GuiService")):GetGuiInset()
    local _cmc     = Players.LocalPlayer:GetMouse()
    cheat.utility.new_renderstepped(LPH_NO_VIRTUALIZE(function(delta)
        if not cursor.Enabled then
            for i=1,4 do lines[i][1].Visible=false; lines[i][2].Visible=false end
            dot.Visible=false; logotext.Visible=false; nametext.Visible=false; return
        end
        local pos = Vector2.new(_cmc.X, _cmc.Y + _cgi.Y)
        local col = cursor.Color
        if cursor.rainbow then _rb=(_rb+delta*0.3)%1; col=Color3.fromHSV(_rb,1,1) end
        local gap = cursor.TheGap and cursor.Radius/(cursor.Gap==0 and 1 or cursor.Gap) or cursor.Gap
        local r,th= cursor.Radius, cursor.Thickness
        if cursor.sussy then _rot=(_rot+delta*90)%360 end
        local rad = math.rad(_rot)
        -- Fading text logic
        local logoOffset = cursor.Text.LogoFadingOffset or 0
        if not _reverse then
            _transp = _transp + (cursor.Speed * 10) * delta
            if _transp >= 1.5 + logoOffset then _reverse = true end
        else
            _transp = _transp - (cursor.Speed * 10) * delta
            if _transp <= 0 - logoOffset then _reverse = false end
        end
        local logoPos = Vector2.new(pos.X, pos.Y + r + 5)
        logotext.Position = logoPos
        logotext.Transparency = math.clamp(_transp, 0, 1)
        logotext.Visible = cursor.Text.Logo
        logotext.Color = cursor.Text.LogoColor
        logotext.Font = cursor.Font
        nametext.Position = Vector2.new(pos.X, pos.Y - r - 15)
        nametext.Visible = cursor.Text.Name
        nametext.Color = cursor.Text.NameColor
        nametext.Font = cursor.Font
        local rg, rg8 = r+gap, r+gap+8
        local a1,b1, a2,b2, a3,b3, a4,b4
        if cursor.sussy then
            local cr,sr = math.cos(rad), math.sin(rad)
            a1=Vector2.new( cr*rg, sr*rg);  b1=Vector2.new( cr*rg8, sr*rg8)
            a2=Vector2.new(-cr*rg,-sr*rg);  b2=Vector2.new(-cr*rg8,-sr*rg8)
            a3=Vector2.new(-sr*rg, cr*rg);  b3=Vector2.new(-sr*rg8, cr*rg8)
            a4=Vector2.new( sr*rg,-cr*rg);  b4=Vector2.new( sr*rg8,-cr*rg8)
        else
            a1=Vector2.new(0,-rg);  b1=Vector2.new(0,-rg8)
            a2=Vector2.new(0, rg);  b2=Vector2.new(0, rg8)
            a3=Vector2.new(-rg,0);  b3=Vector2.new(-rg8,0)
            a4=Vector2.new( rg,0);  b4=Vector2.new( rg8,0)
        end
        lines[1][1].From=pos+a1; lines[1][1].To=pos+b1; lines[1][1].Color=col; lines[1][1].Thickness=th; lines[1][1].Visible=true
        lines[2][1].From=pos+a2; lines[2][1].To=pos+b2; lines[2][1].Color=col; lines[2][1].Thickness=th; lines[2][1].Visible=true
        lines[3][1].From=pos+a3; lines[3][1].To=pos+b3; lines[3][1].Color=col; lines[3][1].Thickness=th; lines[3][1].Visible=true
        lines[4][1].From=pos+a4; lines[4][1].To=pos+b4; lines[4][1].Color=col; lines[4][1].Thickness=th; lines[4][1].Visible=true
        local outline_on = cursor.Outline
        lines[1][2].From=pos+a1; lines[1][2].To=pos+b1; lines[1][2].Thickness=th+2; lines[1][2].Visible=outline_on
        lines[2][2].From=pos+a2; lines[2][2].To=pos+b2; lines[2][2].Thickness=th+2; lines[2][2].Visible=outline_on
        lines[3][2].From=pos+a3; lines[3][2].To=pos+b3; lines[3][2].Thickness=th+2; lines[3][2].Visible=outline_on
        lines[4][2].From=pos+a4; lines[4][2].To=pos+b4; lines[4][2].Thickness=th+2; lines[4][2].Visible=outline_on
        if cursor.Dot then
            dot.Color=col; dot.Position=pos-Vector2.new(1,1); dot.Visible=true
            outline.Position=pos-Vector2.new(2,2); outline.Visible=true
        else dot.Visible=false; outline.Visible=false end
    end))
end

;(function() -- inventory/item-finder UI: IIFE so its locals get a fresh register frame
    local InvL = InvCat:Section({ Name = "Inventory",   Side = 1 })
    local InvR = InvCat:Section({ Name = "Item Finder", Side = 2 })

    InvL:Toggle({ Name="Inventory Checker",    Flag="inv_on",       Callback=function() end })
    InvL:Toggle({ Name="Show Full Inventory",  Flag="inv_full",     Callback=function() end })
    InvL:Toggle({ Name="Show Value",           Flag="inv_value",    Callback=function() end })
    InvL:Toggle({ Name="Check Corpse",         Flag="inv_corpse",   Callback=function() end })
    InvL:Toggle({ Name="Enable Dragging",      Flag="inv_drag",     Default=true, Callback=function() end })
    InvL:Slider({ Name="Size",                 Flag="inv_scale",    Min=25,Max=150,Increment=1,Default=100, Callback=function() end })

    local item_list = {}
    pcall(function()
        local il = ReplicatedStorage:FindFirstChild("ItemsList")
        if il then
            for _,it in pairs(il:GetChildren()) do
                local p = it:FindFirstChild("ItemProperties")
                if it.Name ~= "Lighter" and not (p and p:GetAttribute("ItemType")=="Melee") then
                    table.insert(item_list, it.Name)
                end
            end
        end
    end)
    table.sort(item_list, function(a,b) return string.lower(a)<string.lower(b) end)
    local inv_finder_glow_size = 5
    local inv_finder_glow_color = Color3.fromRGB(120,110,180)
    InvR:Dropdown({ Name="Items To Find",      Flag="inv_finder_item", Options=item_list, Multi=true, Callback=function() end })
    InvR:Toggle({ Name="Enable Item Finder",   Flag="inv_finder_on",   Callback=function() end }):Colorpicker({ Flag="inv_finder_col",  Default=Color3.fromRGB(120,110,180), Alpha=0, Callback=function(v) inv_finder_glow_color=v end })
    InvR:Slider({ Name="Glow Size",            Flag="inv_finder_glow", Min=1,Max=15,Increment=1,Default=5, Callback=function(v) inv_finder_glow_size=v end })
    InvR:Slider({ Name="Finder X Position",    Flag="inv_finder_x",    Min=0,Max=3000,Increment=1, Default=math.floor(workspace.CurrentCamera.ViewportSize.X-250), Callback=function() end })
    InvR:Slider({ Name="Finder Y Position",    Flag="inv_finder_y",    Min=0,Max=3000,Increment=1, Default=50, Callback=function() end })

    -- Item finder panel drawings
    local inv_finder_panel = {}
    inv_finder_panel.pos = Vector2.new(Library.Flags.inv_finder_x or workspace.CurrentCamera.ViewportSize.X-250, Library.Flags.inv_finder_y or 50)
    inv_finder_panel.width = 200
    inv_finder_panel.dragging = false
    inv_finder_panel.dragoffset = Vector2.new(0,0)
    inv_finder_panel.bg     = cheat.utility.new_drawing("Square",{Visible=false,Filled=true,Color=Color3.fromRGB(20,20,20),ZIndex=100})
    inv_finder_panel.border = cheat.utility.new_drawing("Square",{Visible=false,Filled=false,Color=Color3.fromRGB(45,45,45),Thickness=1,ZIndex=101})
    inv_finder_panel.title  = cheat.utility.new_drawing("Text",  {Visible=false,Text="Item Finder",Size=16,Center=true,Color=Color3.new(1,1,1),Outline=true,ZIndex=102})
    inv_finder_panel.glow = {}
    for i=1,6 do inv_finder_panel.glow[i]=cheat.utility.new_drawing("Square",{Visible=false,Filled=false,Thickness=1,ZIndex=99}) end
    inv_finder_panel.labels = {}
    for i=1,30 do inv_finder_panel.labels[i]=cheat.utility.new_drawing("Text",{Visible=false,Text="",Size=14,Center=true,Color=Color3.fromRGB(200,200,200),Outline=true,ZIndex=102}) end

    local last_inv_finder_scan = 0
    local inv_finder_cache = {}
    local _inv_finder_shown = false
    cheat.utility.new_heartbeat(LPH_NO_VIRTUALIZE(function()
        local enabled = Library.Flags.inv_finder_on
        if not enabled then
            -- only pay the ~37 Drawing writes on the frame it turns off, not every idle frame
            if _inv_finder_shown then
                inv_finder_panel.bg.Visible=false; inv_finder_panel.border.Visible=false; inv_finder_panel.title.Visible=false
                for i=1,6 do inv_finder_panel.glow[i].Visible=false end
                for i=1,30 do inv_finder_panel.labels[i].Visible=false end
                _inv_finder_shown = false
            end
            return
        end
        _inv_finder_shown = true
        local found_players
        local now3 = tick()
        if now3 - last_inv_finder_scan < 1 then
            found_players = inv_finder_cache
        else
            last_inv_finder_scan = now3
            local selected_items = Library.Flags.inv_finder_item or {}
            found_players = {}
            for _,player in ipairs(Players:GetPlayers()) do
                if player~=LocalPlayer then
                    local p_inv = ReplicatedStorage:FindFirstChild("Players") and ReplicatedStorage.Players:FindFirstChild(player.Name) and ReplicatedStorage.Players[player.Name]:FindFirstChild("Inventory")
                    if p_inv then
                        local found_for_player = {}
                        local function check_item(item)
                            if type(selected_items) == "table" and (selected_items[item.Name] or table.find(selected_items, item.Name) ~= nil) and not found_for_player[item.Name] then
                                found_for_player[item.Name]=true
                                table.insert(found_players, player.Name.." ("..item.Name..")")
                            end
                            local sub_inv=item:FindFirstChild("Inventory")
                            if sub_inv then for _,si in ipairs(sub_inv:GetChildren()) do check_item(si) end end
                            local atts=item:FindFirstChild("Attachments")
                            if atts then for _,at in ipairs(atts:GetChildren()) do check_item(at) end end
                        end
                        for _,item in ipairs(p_inv:GetChildren()) do check_item(item) end
                    end
                end
            end
            inv_finder_cache = found_players
        end
        if #found_players>0 then
            inv_finder_panel.bg.Visible=true; inv_finder_panel.border.Visible=true; inv_finder_panel.title.Visible=true
            local max_display=math.min(#found_players,30)
            local h=45+(max_display*16)
            local p=inv_finder_panel.pos
            local size=Vector2.new(inv_finder_panel.width,h)
            local mousepos=Vector2.new(Mouse.X,Mouse.Y+GuiInset.Y)
            if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                local in_bounds=mousepos.X>=p.X and mousepos.X<=p.X+size.X and mousepos.Y>=p.Y and mousepos.Y<=p.Y+size.Y
                if in_bounds or inv_finder_panel.dragging then
                    if not inv_finder_panel.dragging then inv_finder_panel.dragging=true; inv_finder_panel.dragoffset=p-mousepos end
                    inv_finder_panel.pos=mousepos+inv_finder_panel.dragoffset; p=inv_finder_panel.pos
                end
            else inv_finder_panel.dragging=false end
            inv_finder_panel.bg.Position=p; inv_finder_panel.bg.Size=size
            inv_finder_panel.border.Position=p; inv_finder_panel.border.Size=size
            inv_finder_panel.title.Position=p+Vector2.new(inv_finder_panel.width/2,5)
            local g_color=inv_finder_glow_color; local g_size=inv_finder_glow_size
            for i=1,6 do
                local th=(i/6)*g_size
                inv_finder_panel.glow[i].Visible=true; inv_finder_panel.glow[i].Color=g_color
                inv_finder_panel.glow[i].Thickness=math.max(1,th); inv_finder_panel.glow[i].Transparency=0.3-(i*0.04)
                inv_finder_panel.glow[i].Size=size+Vector2.new(th*2,th*2); inv_finder_panel.glow[i].Position=p-Vector2.new(th,th)
            end
            for i=1,30 do
                if i<=max_display then inv_finder_panel.labels[i].Visible=true; inv_finder_panel.labels[i].Text=found_players[i]; inv_finder_panel.labels[i].Position=p+Vector2.new(inv_finder_panel.width/2,25+(i*15))
                else inv_finder_panel.labels[i].Visible=false end
            end
        else
            inv_finder_panel.bg.Visible=false; inv_finder_panel.border.Visible=false; inv_finder_panel.title.Visible=false
            for i=1,6 do inv_finder_panel.glow[i].Visible=false end
            for i=1,30 do inv_finder_panel.labels[i].Visible=false end
        end
    end))

    -- Inventory ScreenGui
    local r52_0 = Instance.new("ScreenGui", Window.ScreenGui.Parent)
    r52_0.Name = "EliteInventory"; r52_0.Enabled = false; r52_0.DisplayOrder = 999
    cheat.inv_gui = r52_0

    local MainFrame = Instance.new("Frame", r52_0)
    MainFrame.BackgroundColor3 = Color3.fromRGB(20,20,20); MainFrame.BorderSizePixel=0
    MainFrame.Size=UDim2.new(0,410,0,800); MainFrame.Position=UDim2.new(0,200,0,200)
    local _mfstroke = Instance.new("UIStroke", MainFrame)
    _mfstroke.Color=Color3.fromRGB(50,50,50); _mfstroke.Thickness=1; _mfstroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    local MainScale = Instance.new("UIScale", MainFrame); MainScale.Name="MainScale"
    local AccentBar = Instance.new("Frame", MainFrame)
    AccentBar.BackgroundColor3=Library.Theme.Accent; AccentBar.BorderSizePixel=0
    AccentBar.Size=UDim2.new(1,0,0,2); AccentBar.Position=UDim2.new(0,0,0,0); AccentBar.ZIndex=3
    local InvGlow = Instance.new("ImageLabel", AccentBar)
    InvGlow.ImageColor3=Library.Theme.Accent; InvGlow.ScaleType=Enum.ScaleType.Slice
    InvGlow.ImageTransparency=0.5; InvGlow.BackgroundTransparency=1
    InvGlow.Size=UDim2.new(1,0,1,8); InvGlow.AnchorPoint=Vector2.new(0.5,0.5)
    InvGlow.Position=UDim2.new(0.5,0,0.5,0); InvGlow.Image="rbxassetid://18245826428"
    InvGlow.ZIndex=4; InvGlow.SliceCenter=Rect.new(Vector2.new(21,21),Vector2.new(79,79))
    local _invg = Instance.new("UIGradient", InvGlow)
    _invg.Rotation=90; _invg.Transparency=NumberSequence.new{NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(1,1)}
    -- header area
    local HeaderBg = Instance.new("Frame", MainFrame)
    HeaderBg.BackgroundColor3=Color3.fromRGB(22,22,22); HeaderBg.BorderSizePixel=0
    HeaderBg.Size=UDim2.new(1,0,0,68); HeaderBg.Position=UDim2.new(0,0,0,2)
    local TopHeader=Instance.new("TextLabel", HeaderBg); TopHeader.BackgroundTransparency=1
    TopHeader.Position=UDim2.new(0,12,0,10); TopHeader.Size=UDim2.new(1,-24,0,18)
    TopHeader.Font=Enum.Font.GothamMedium; TopHeader.TextSize=14; TopHeader.TextColor3=Color3.fromRGB(255,255,255)
    TopHeader.TextXAlignment=Enum.TextXAlignment.Left; TopHeader.Text="Inventory Viewer"
    local TargetNameHeader=Instance.new("TextLabel", HeaderBg); TargetNameHeader.BackgroundTransparency=1
    TargetNameHeader.Position=UDim2.new(0,12,0,32); TargetNameHeader.Size=UDim2.new(1,-24,0,16)
    TargetNameHeader.Font=Enum.Font.Gotham; TargetNameHeader.TextSize=13; TargetNameHeader.TextColor3=Color3.fromRGB(185,185,185)
    TargetNameHeader.TextXAlignment=Enum.TextXAlignment.Left; TargetNameHeader.Text=""
    local Divider=Instance.new("Frame", MainFrame); Divider.BackgroundColor3=Color3.fromRGB(50,50,50)
    Divider.BorderSizePixel=0; Divider.Position=UDim2.new(0,0,0,70); Divider.Size=UDim2.new(1,0,0,1)
    local SubHeader=Instance.new("TextLabel", MainFrame); SubHeader.BackgroundTransparency=1
    SubHeader.Position=UDim2.new(0,12,0,78); SubHeader.Size=UDim2.new(1,-24,0,16)
    SubHeader.Font=Enum.Font.GothamMedium; SubHeader.TextSize=13; SubHeader.TextColor3=Color3.fromRGB(185,185,185)
    SubHeader.TextXAlignment=Enum.TextXAlignment.Left; SubHeader.Text="Items"
    local GridContainer=Instance.new("ScrollingFrame", MainFrame); GridContainer.BackgroundTransparency=1
    GridContainer.Position=UDim2.new(0,12,0,100); GridContainer.Size=UDim2.new(1,-24,1,-108)
    GridContainer.CanvasSize=UDim2.new(0,0,0,0); GridContainer.ScrollBarThickness=3
    GridContainer.ScrollBarImageColor3=Color3.fromRGB(50,50,50); GridContainer.BorderSizePixel=0
    local GridLayout=Instance.new("UIGridLayout", GridContainer)
    GridLayout.CellSize=UDim2.new(0,88,0,88); GridLayout.CellPadding=UDim2.new(0,8,0,8); GridLayout.SortOrder=Enum.SortOrder.LayoutOrder
    local inv_Dragging = false; local inv_StartPos, inv_StartMouse
    HeaderBg.InputBegan:Connect(function(input)
        if not Library.Flags.inv_drag then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            inv_Dragging = true
            inv_StartPos = MainFrame.Position
            inv_StartMouse = UserInputService:GetMouseLocation()
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then inv_Dragging = false end
            end)
        end
    end)
    Library:Connect(UserInputService.InputChanged, function(input)
        if not inv_Dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local delta = UserInputService:GetMouseLocation() - inv_StartMouse
        local parentS = r52_0.AbsoluteSize
        local guiS = MainFrame.AbsoluteSize
        local newOffX = math.clamp(inv_StartPos.X.Offset + delta.X, -inv_StartPos.X.Scale * parentS.X, parentS.X - guiS.X - inv_StartPos.X.Scale * parentS.X)
        local newOffY = math.clamp(inv_StartPos.Y.Offset + delta.Y, -inv_StartPos.Y.Scale * parentS.Y, parentS.Y - guiS.Y - inv_StartPos.Y.Scale * parentS.Y)
        MainFrame.Position = UDim2.new(inv_StartPos.X.Scale, newOffX, inv_StartPos.Y.Scale, newOffY)
        Library.Flags.inv_x = newOffX; Library.Flags.inv_y = newOffY
    end)

    local inventory = {}
    function inventory:refresh() end
    local LastTargetInventory = nil
    local function formatMoney(amount)
        local formatted=tostring(amount)
        while true do formatted,k=string.gsub(formatted,"^(-?%d+)(%d%d%d)",'%1,%2'); if k==0 then break end end
        return formatted
    end
    local _inv_last_accent = nil
    function inventory:update(__obj)
        if not __obj then r52_0.Enabled=false; return end
        r52_0.Enabled=Library.Flags.inv_on
        local _cur_accent = Library.Theme.Accent
        if _cur_accent ~= _inv_last_accent then
            _inv_last_accent = _cur_accent
            AccentBar.BackgroundColor3=_cur_accent; InvGlow.ImageColor3=_cur_accent
        end
        local ix=Library.Flags.inv_x or 200; local iy=Library.Flags.inv_y or 200
        if not inv_Dragging then MainFrame.Position=UDim2.new(0,ix,0,iy) end
        local inv=__obj:FindFirstChild("Inventory")
        if not inv then
            local rp=ReplicatedStorage:FindFirstChild("Players"); local rpp=rp and rp:FindFirstChild(__obj.Name)
            inv=rpp and rpp:FindFirstChild("Inventory")
        end
        if inv or not (LastTargetInventory==__obj) then
            local existing_cards={}
            for _,child in pairs(GridContainer:GetChildren()) do if child:IsA("Frame") then child.Visible=false; table.insert(existing_cards,child) end end
            local ItemsList=ReplicatedStorage:FindFirstChild("ItemsList")
            local itemCount=0; local val=0
            if inv and ItemsList then
                local function process_item(item_folder,hidden)
                    local n=string.lower(item_folder.Name)
                    if n:find("dagr") or n:find("keychain") or n:find("map") or n:find("lighter") or n:find("radio") or n:find("compass") or n:find("pathfinder") or n:find("dv%-2") or n:find("dv2") then return end
                    local item_ref=ItemsList:FindFirstChild(item_folder.Name)
                    if item_ref and item_ref:FindFirstChild("ItemProperties") and item_ref.ItemProperties:FindFirstChild("ItemIcon") then
                        local itype=item_ref.ItemProperties:GetAttribute("ItemType")
                        if itype=="Melee" or itype=="MeleeWeapon" then return end
                        if item_folder.Name~="Rubles" then
                            local price=item_ref.ItemProperties:GetAttribute("Price") or 1
                            if price>=10 then
                                if itype=="Extra" then price=price*0.4
                                elseif itype=="Ammo" then price=price*(item_folder:GetAttribute("Amount") or 1)*0.7
                                elseif itype=="Clothing" then price=price*0.35
                                elseif itype=="Medical" then price=price*0.75
                                elseif itype=="Barter" then price=price*0.4 end
                            end
                            val=val+price
                        else val=val+(item_folder:GetAttribute("Amount") or 1) end
                        if hidden then return end
                        itemCount=itemCount+1
                        local card=existing_cards[itemCount]
                        if not card then
                            card=Instance.new("Frame",GridContainer); card.BackgroundColor3=Color3.fromRGB(28,28,28)
                            card.BorderSizePixel=0
                            local _cs=Instance.new("UIStroke",card); _cs.Color=Color3.fromRGB(50,50,50); _cs.Thickness=1; _cs.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
                            local icon=Instance.new("ImageLabel",card); icon.BackgroundTransparency=1
                            icon.Size=UDim2.new(0.8,0,0.8,0); icon.Position=UDim2.new(0.1,0,0.05,0); icon.ScaleType=Enum.ScaleType.Fit
                            local label=Instance.new("TextLabel",card); label.BackgroundTransparency=1
                            label.Position=UDim2.new(0,4,1,-15); label.Size=UDim2.new(1,-8,0,15)
                            label.Font=Enum.Font.Gotham; label.TextSize=11; label.TextColor3=Color3.fromRGB(185,185,185)
                            label.TextXAlignment=Enum.TextXAlignment.Center
                        end
                        card.LayoutOrder=itemCount; card.Visible=true
                        card:FindFirstChildOfClass("ImageLabel").Image=item_ref.ItemProperties.ItemIcon.Image
                        local itemName=item_folder.Name:upper(); if #itemName>12 then itemName=itemName:sub(1,10).."..." end
                        card:FindFirstChildOfClass("TextLabel").Text=itemName
                    end
                end
                for _,slot in pairs(inv:GetChildren()) do
                    process_item(slot,false)
                    local slot_attr=slot:GetAttribute("Slot")
                    if slot_attr and slot_attr:find("Clothing") and slot:FindFirstChild("Inventory") then
                        if Library.Flags.inv_full then for _,si in pairs(slot.Inventory:GetChildren()) do process_item(si,false) end end
                    elseif slot:FindFirstChild("Attachments") then
                        for _,att in pairs(slot.Attachments:GetChildren()) do process_item(att,true) end
                    end
                end
            end
            val=math.floor(val)
            TopHeader.Text="INVENTORY VIEWER - "..itemCount.." ITEMS"..(Library.Flags.inv_value and (", $"..formatMoney(val)) or "")
            TargetNameHeader.Text=__obj.Name:upper(); SubHeader.Text="ITEMS ("..itemCount..")"
            local rows=math.ceil(itemCount/4)
            GridContainer.CanvasSize=UDim2.new(0,0,0,rows*96)
            MainFrame.Size=UDim2.new(0,410,0,math.clamp(130+rows*96,300,900))
        end
        LastTargetInventory=__obj
    end

    local inv_FrameTimer = tick()
    cheat.utility.new_renderstepped(LPH_NO_VIRTUALIZE(function()
        local _inv_sc = MainScale
        if _inv_sc then
            local _inv_target = (Library.Flags.inv_scale or 100) / 100
            _inv_sc.Scale = _inv_sc.Scale + (_inv_target - _inv_sc.Scale) * 0.15
        end
        if (tick()-inv_FrameTimer) >= math.max(0.05,(Library.Flags.inv_delay or 10)/100) then
            inv_FrameTimer=tick()
            if Library.Flags.inv_on then
                local target=nil; local dist=math.huge
                if silent_aim and silent_aim.target_part and silent_aim.target_part.Parent then
                    target=silent_aim.target_part.Parent
                end
                if not target then
                    local vp = Camera.ViewportSize
                    local vp_cx, vp_cy = vp.X/2, vp.Y/2
                    for _,p in ipairs(Players:GetPlayers()) do
                        if p~=LocalPlayer and p.Character and p.Character:FindFirstChild("Head") then
                            local sp,ov=Camera:WorldToViewportPoint(p.Character.Head.Position)
                            if ov then
                                local dx,dy=sp.X-vp_cx,sp.Y-vp_cy
                                local mag=math.sqrt(dx*dx+dy*dy)
                                if mag<dist then dist=mag; target=p.Character end
                            end
                        end
                    end
                    if Library.Flags.inv_corpse then
                        local dropped=workspace:FindFirstChild("DroppedItems")
                        if dropped then for _,item in ipairs(dropped:GetChildren()) do
                            if item:FindFirstChild("Humanoid") and item:FindFirstChild("Head") then
                                local sp,ov=Camera:WorldToViewportPoint(item.Head.Position)
                                if ov then
                                    local dx,dy=sp.X-vp_cx,sp.Y-vp_cy
                                    local mag=math.sqrt(dx*dx+dy*dy)
                                    if mag<dist then dist=mag; target=item end
                                end
                            end
                        end end
                    end
                end
                if target then inventory:update(target) else inventory:refresh(); inventory:update(nil) end
            else
                if r52_0.Enabled then r52_0.Enabled = false end
            end
        end
    end))
end)()

;(function() -- lighting/world UI: IIFE so its locals get a fresh register frame
    local WL = WorldCat:Section({ Name = "Lighting", Side = 1 })
    local world_globals = { EnableTime=false, Time=12, noshadows=false, gradientenabled=false }
    local grad_col1, grad_col2 = Color3.fromRGB(90,90,90), Color3.fromRGB(150,150,150)
    local extreme_potato_mode = false
    local original_fog_end    = Lighting.FogEnd
    local SkyBoxes = {
        ["Default"] = {
            SkyboxLf = "rbxassetid://148943339", SkyboxBk = "rbxassetid://148943390",
            SkyboxDn = "rbxassetid://148943362", SkyboxFt = "rbxassetid://148943404",
            SkyboxRt = "rbxassetid://148943379", SkyboxUp = "rbxassetid://148943410"
        },
        ["Nebula"] = {
            SkyboxLf = "rbxassetid://159454286", SkyboxBk = "rbxassetid://159454299",
            SkyboxDn = "rbxassetid://159454296", SkyboxFt = "rbxassetid://159454293",
            SkyboxRt = "rbxassetid://159454300", SkyboxUp = "rbxassetid://159454288"
        },
        ["Blue Nebula"] = {
            SkyboxBk = "rbxassetid://79187608916257",  SkyboxDn = "rbxassetid://79187608916257",
            SkyboxFt = "rbxassetid://135345543970829", SkyboxLf = "rbxassetid://130684897818024",
            SkyboxRt = "rbxassetid://134117814265945", SkyboxUp = "rbxassetid://128019898265074"
        },
        ["Setting Hills"] = {
            SkyboxLf = "rbxassetid://264909758", SkyboxBk = "rbxassetid://264908339",
            SkyboxDn = "rbxassetid://264907909", SkyboxFt = "rbxassetid://264909420",
            SkyboxRt = "rbxassetid://264908886", SkyboxUp = "rbxassetid://264907379"
        },
        ["Blue Aurora"] = {
            SkyboxBk = "rbxassetid://12064107", SkyboxDn = "rbxassetid://12064152",
            SkyboxFt = "rbxassetid://12064121", SkyboxLf = "rbxassetid://12063984",
            SkyboxRt = "rbxassetid://12064115", SkyboxUp = "rbxassetid://12064131"
        },
        ["Red Aurora"] = {
            SkyboxBk = "rbxassetid://401664839", SkyboxDn = "rbxassetid://401664862",
            SkyboxFt = "rbxassetid://401664960", SkyboxLf = "rbxassetid://401664881",
            SkyboxRt = "rbxassetid://401664901", SkyboxUp = "rbxassetid://401664936"
        },
        ["Pink Vision"] = {
            SkyboxBk = "rbxassetid://6593929026", SkyboxDn = "rbxassetid://6593930140",
            SkyboxFt = "rbxassetid://6593931249", SkyboxLf = "rbxassetid://6593932587",
            SkyboxRt = "rbxassetid://6593933789", SkyboxUp = "rbxassetid://6593935319"
        },
        ["Twilight"] = {
            SkyboxBk = "rbxassetid://570557514", SkyboxDn = "rbxassetid://570557775",
            SkyboxFt = "rbxassetid://570557559", SkyboxLf = "rbxassetid://570557620",
            SkyboxRt = "rbxassetid://570557672", SkyboxUp = "rbxassetid://570557727"
        },
        ["Distopia"] = {
            SkyboxBk = "rbxassetid://2240134413", SkyboxDn = "rbxassetid://2240136039",
            SkyboxFt = "rbxassetid://2240130790", SkyboxLf = "rbxassetid://2240133550",
            SkyboxRt = "rbxassetid://2240132643", SkyboxUp = "rbxassetid://2240135222"
        },
        ["Peaceful"] = {
            SkyboxBk = "rbxassetid://73252679982122",  SkyboxDn = "rbxassetid://101074061181553",
            SkyboxFt = "rbxassetid://112572775732134", SkyboxLf = "rbxassetid://126931573973019",
            SkyboxRt = "rbxassetid://135908172504233", SkyboxUp = "rbxassetid://124514468649717"
        },
    }
    local function applySkybox(name)
        local assets = SkyBoxes[name]
        if not assets then return end
        local sky = Lighting:FindFirstChildOfClass("Sky")
        if not sky then sky = Instance.new("Sky"); sky.Parent = Lighting end
        for prop, id in next, assets do
            pcall(function() sky[prop] = id end)
        end
    end
    local _last_skybox = nil
    local original_clock_time = Lighting.ClockTime
    local original_ambient    = Lighting.Ambient
    local original_outdoor    = Lighting.OutdoorAmbient

    WL:Toggle({ Name="Time Changer",  Flag="w_timeon",    Callback=function(v) world_globals.EnableTime=v; globals.EnableTime=v; if not v then Lighting.ClockTime=original_clock_time end end })
    WL:Slider({ Name="Time",          Flag="w_time",      Min=0,Max=240,Increment=1, Default=120, Callback=function(v) world_globals.Time=v/10; globals.Time=v/10 end })
    WL:Toggle({ Name="Ambient",       Flag="w_ambient",   Callback=function(v) world_globals.gradientenabled=v; globals.gradientenabled=v; if not v then Lighting.Ambient=original_ambient; Lighting.OutdoorAmbient=original_outdoor end end }):Colorpicker({ Flag="w_ambcol1",   Default=Color3.new(1,1,1), Alpha=0, Callback=function(v) grad_col1=v; grad_col2=v end })
    WL:Toggle({ Name="No Fog",        Flag="w_nofog",     Callback=function(v) if not v then Lighting.FogEnd = original_fog_end end end })
    WL:Toggle({ Name="No Grass",      Flag="w_nograss",   Callback=function(v) pcall(function() sethiddenproperty(workspace:FindFirstChildOfClass("Terrain"),"Decoration",not v) end) end })
    local _noclouds_orig = nil
    WL:Toggle({ Name="No Clouds", Flag="w_noclouds", Callback=function(v)
        local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
        if not clouds then return end
        if v then
            if _noclouds_orig == nil then _noclouds_orig = clouds.Enabled end
            clouds.Enabled = false
        elseif _noclouds_orig ~= nil then
            clouds.Enabled = _noclouds_orig
            _noclouds_orig = nil
        end
    end })
    WL:Dropdown({ Name="Custom Skybox", Flag="w_skybox", Options={"None","Default","Nebula","Blue Nebula","Setting Hills","Blue Aurora","Red Aurora","Pink Vision","Twilight","Distopia","Peaceful"}, Callback=function(v) _last_skybox=nil end })
    WL:Toggle({ Name="No Shadows",    Flag="w_noshadow",  Callback=function(v) world_globals.noshadows=v; globals.noshadows=v end })
    WL:Toggle({ Name="No Leafs",      Flag="w_noleafs",   Callback=function(v)
        local function applyLeafs()
            local zones=workspace:FindFirstChild("SpawnerZones")
            local foliage=zones and zones:FindFirstChild("Foliage")
            if foliage then for _,f in pairs(foliage:GetDescendants()) do if f:FindFirstChildOfClass("SurfaceAppearance") then f.Transparency = v and 1 or 0 end end end
        end
        applyLeafs()
        if v then task.spawn(function() while Library.Flags.w_noleafs do task.wait(10); applyLeafs() end end) end
    end })
    WL:Toggle({ Name="Extreme Potato Mode",   Flag="ov_potato",    Callback=function(v)
        extreme_potato_mode = v
        if v then
            pcall(function()
                workspace.Terrain.Decoration=false
                workspace.Terrain.WaterWaveSize=0; workspace.Terrain.WaterWaveSpeed=0
                workspace.Terrain.WaterReflectance=0; workspace.Terrain.WaterTransparency=0
                Lighting.GlobalShadows=false; Lighting.FogEnd=9e9
                for _,o in pairs(Lighting:GetChildren()) do
                    if o:IsA("PostEffect") or o:IsA("Atmosphere") or o:IsA("Sky") or o:IsA("Clouds") then o.Enabled=false end
                end
            end)
            for _,obj in pairs(workspace:GetDescendants()) do
                if obj:IsA("BasePart") and not (obj.Parent and obj.Parent:FindFirstChild("Humanoid")) then
                    obj.Material=Enum.Material.SmoothPlastic; obj.Reflectance=0; obj.CastShadow=false
                elseif obj:IsA("Decal") or obj:IsA("Texture") then
                    obj.Transparency=1
                end
            end
        end
    end })
    Library:Connect(workspace.DescendantAdded, function(obj)
        if extreme_potato_mode then
            if obj:IsA("BasePart") and not (obj.Parent and obj.Parent:FindFirstChild("Humanoid")) then
                obj.Material=Enum.Material.SmoothPlastic; obj.Reflectance=0; obj.CastShadow=false
            elseif obj:IsA("Decal") or obj:IsA("Texture") then
                obj.Transparency=1
            end
        end
    end)

    local _lg_amb, _lg_outamb, _lg_time
    cheat.utility.new_heartbeat(function()
        local _sky = Library.Flags.w_skybox
        if _sky and _sky ~= "None" and _sky ~= _last_skybox then _last_skybox = _sky; applySkybox(_sky) end
        if Library.Flags.w_nofog then if Lighting.FogEnd < 9e5 then Lighting.FogEnd = 9e9 end end
        if world_globals.noshadows and Lighting.GlobalShadows then Lighting.GlobalShadows=false elseif not world_globals.noshadows and not Lighting.GlobalShadows then Lighting.GlobalShadows=true end
        if world_globals.gradientenabled then
            if grad_col1 ~= _lg_amb then _lg_amb=grad_col1; Lighting.Ambient=grad_col1 end
            if grad_col2 ~= _lg_outamb then _lg_outamb=grad_col2; Lighting.OutdoorAmbient=grad_col2 end
        end
        if world_globals.EnableTime then
            if world_globals.Time ~= _lg_time then _lg_time=world_globals.Time; Lighting.ClockTime=world_globals.Time end
        end
    end)

    local WR = VisualsPage:Section({ Name = "Objects", Side = 2 })

    local extract_enabled = false
    local extract_highlights = {}
    local extract_labels     = {}
    local extract_watch_conn = nil

    local extract_color = Color3.fromRGB(0, 255, 80)

    local function get_extract_part(obj)
        if obj:IsA("BasePart") then return obj end
        if obj:IsA("Model") then return obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart") end
        if obj:IsA("Folder") then return obj:FindFirstChildOfClass("BasePart") end
    end

    local function add_extraction(obj)
        if extract_highlights[obj] then return end
        local part = get_extract_part(obj)
        if not part then return end
        local hl = Instance.new("Highlight")
        hl.FillColor           = extract_color
        hl.OutlineColor        = extract_color
        hl.FillTransparency    = 0.45
        hl.OutlineTransparency = 0
        hl.Adornee = obj
        hl.Parent  = part
        extract_highlights[obj] = hl
        local name_draw = cheat.utility.new_drawing("Text", {
            Visible = false,
            Text    = "Extraction",
            Color   = extract_color,
            Size    = cheat.EspLibrary.main_settings.textSize,
            Font    = cheat.EspLibrary.main_settings.textFont,
            Center  = true,
            Outline = true,
            OutlineColor = Color3.new(0,0,0),
            ZIndex  = 5,
        })
        local dist_draw = cheat.utility.new_drawing("Text", {
            Visible = false,
            Text    = "",
            Color   = Color3.new(1,1,1),
            Size    = cheat.EspLibrary.main_settings.textSize,
            Font    = cheat.EspLibrary.main_settings.textFont,
            Center  = true,
            Outline = true,
            OutlineColor = Color3.new(0,0,0),
            ZIndex  = 5,
        })
        extract_labels[obj] = {part=part, name=name_draw, dist=dist_draw}
    end

    local function clear_extractions()
        for _, hl in pairs(extract_highlights) do pcall(function() hl:Destroy() end) end
        for _, t  in pairs(extract_labels) do
            pcall(function() t.name:Remove() end)
            pcall(function() t.dist:Remove() end)
        end
        extract_highlights = {}
        extract_labels     = {}
    end

    local function scan_extractions()
        local nc   = workspace:FindFirstChild("NoCollision")
        local exits = nc and nc:FindFirstChild("ExitLocations")
        if exits then
            for _, obj in ipairs(exits:GetChildren()) do pcall(add_extraction, obj) end
        end
        local az = workspace:FindFirstChild("AiZones")
        if az then
            for _, obj in ipairs(az:GetChildren()) do
                if obj.Name:lower():find("exit") then pcall(add_extraction, obj) end
            end
        end
    end

    cheat.utility.new_heartbeat(function()
        if not extract_enabled then return end
        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local cam  = workspace.CurrentCamera
        if not hrp or not cam then return end
        local ms = cheat.EspLibrary.main_settings
        for _, t in pairs(extract_labels) do
            pcall(function()
                if not (t.part and t.part.Parent) then
                    t.name.Visible = false; t.dist.Visible = false; return
                end
                local top_pos = t.part.Position + Vector3.new(0, t.part.Size.Y / 2 + 0.3, 0)
                local screen, vis = cam:WorldToViewportPoint(top_pos)
                if not vis or screen.Z <= 0 then
                    t.name.Visible = false; t.dist.Visible = false; return
                end
                local sz = ms.textSize
                local fn = ms.textFont
                local sx, sy = screen.X, screen.Y
                t.name.Position    = Vector2.new(sx, sy)
                t.name.Size        = sz
                t.name.Font        = fn
                t.name.Visible     = true
                local dist = math.floor((t.part.Position - hrp.Position).Magnitude)
                t.dist.Text        = dist .. "m"
                t.dist.Position    = Vector2.new(sx, sy + sz + 1)
                t.dist.Size        = sz
                t.dist.Font        = fn
                t.dist.Visible     = true
            end)
        end
    end)

    WR:Toggle({ Name="Show Extractions", Flag="w_extractions", Callback=function(v)
        extract_enabled = v
        if v then
            scan_extractions()
        else
            if extract_watch_conn then extract_watch_conn:Disconnect(); extract_watch_conn=nil end
            clear_extractions()
        end
    end })

    -- Car ESP
    local car_esp_enabled = false
    local car_esp_color   = Color3.fromRGB(255, 165, 0)
    local car_esp_objs    = {}  -- [model] = {part, name, dist}

    local function car_esp_add(model)
        if car_esp_objs[model] then return end
        local part = model.PrimaryPart or model:FindFirstChildOfClass("BasePart")
        if not part then return end
        local nd = cheat.utility.new_drawing("Text", {
            Visible=false, Text="Car", Color=car_esp_color,
            Size=cheat.EspLibrary.main_settings.textSize,
            Font=cheat.EspLibrary.main_settings.textFont,
            Center=true, Outline=true, OutlineColor=Color3.new(0,0,0), ZIndex=5,
        })
        local dd = cheat.utility.new_drawing("Text", {
            Visible=false, Color=Color3.new(1,1,1),
            Size=cheat.EspLibrary.main_settings.textSize-2,
            Font=cheat.EspLibrary.main_settings.textFont,
            Center=true, Outline=true, OutlineColor=Color3.new(0,0,0), ZIndex=5,
        })
        car_esp_objs[model] = {part=part, name=nd, dist=dd}
    end

    local function car_esp_clear()
        for _, t in pairs(car_esp_objs) do
            pcall(function() t.name:Remove() end)
            pcall(function() t.dist:Remove() end)
        end
        car_esp_objs = {}
    end

    local function car_esp_scan()
        local veh = workspace:FindFirstChild("Vehicles")
        if not veh then return end
        for _, v in ipairs(veh:GetChildren()) do
            if v:IsA("Model") then pcall(car_esp_add, v) end
        end
    end

    local car_esp_watch = nil
    WR:Toggle({ Name="Show Cars", Flag="w_caresp", Callback=function(v)
        car_esp_enabled = v
        if v then
            car_esp_scan()
            local veh = workspace:FindFirstChild("Vehicles")
            if veh then
                car_esp_watch = veh.ChildAdded:Connect(function(c)
                    if c:IsA("Model") then pcall(car_esp_add, c) end
                end)
            end
        else
            if car_esp_watch then car_esp_watch:Disconnect(); car_esp_watch=nil end
            car_esp_clear()
        end
    end })

    cheat.utility.new_heartbeat(function()
        if not car_esp_enabled then return end
        local cam = workspace.CurrentCamera
        if not cam then return end
        local lp_char = Players.LocalPlayer.Character
        local lp_hrp  = lp_char and lp_char:FindFirstChild("HumanoidRootPart")
        local lp_pos  = lp_hrp and lp_hrp.Position or cam.CFrame.Position
        local fs = cheat.EspLibrary.main_settings.textSize
        local fn = cheat.EspLibrary.main_settings.textFont
        for model, t in pairs(car_esp_objs) do
            pcall(function()
                if not model or not model.Parent then
                    t.name:Remove(); t.dist:Remove()
                    car_esp_objs[model] = nil
                    return
                end
                local part = t.part
                if not part or not part.Parent then return end
                local pos3 = part.Position
                local screen, vis = cam:WorldToViewportPoint(pos3)
                if not vis or screen.Z <= 0 then
                    t.name.Visible = false
                    t.dist.Visible = false
                    return
                end
                local d = math.floor((pos3 - lp_pos).Magnitude / 2.8)
                t.name.Position = Vector2.new(screen.X, screen.Y - 20)
                t.name.Text     = "Car"
                t.name.Size     = fs
                t.name.Font     = fn
                t.name.Visible  = true
                t.dist.Position = Vector2.new(screen.X, screen.Y - 6)
                t.dist.Text     = d .. "m"
                t.dist.Size     = fs - 2
                t.dist.Font     = fn
                t.dist.Visible  = true
            end)
        end
    end)

    local dropped_on = false
    local dropped_col = Color3.fromRGB(255, 220, 120)
    local world_max_dist = 5000
    WR:Toggle({ Name="Show Dropped Items", Flag="w_dropped_items", Callback=function(v)
        dropped_on = v
        if not v then
            for _, g in pairs(coincide.dropped_world) do pcall(function() g:Destroy() end) end
            table.clear(coincide.dropped_world)
        end
    end }):Colorpicker({ Flag="w_dropped_col", Default=dropped_col, Callback=function(v) dropped_col = v end })
    WR:Slider({ Name="World Distance", Flag="w_world_dist", Min=100, Max=20000, Increment=100, Default=5000, Suffix="m", Callback=function(v)
        world_max_dist = v
        for _, g in pairs(coincide.dropped_world) do
            if g and g.Parent then g.MaxDistance = v end
        end
    end })

    local _last_drop_scan = 0
    cheat.utility.new_heartbeat(function()
        if not dropped_on then return end
        local now = tick()
        if now - _last_drop_scan < 0.75 then return end
        _last_drop_scan = now
        for obj, gui in pairs(coincide.dropped_world) do
            if not obj or not obj.Parent then
                pcall(function() gui:Destroy() end)
                coincide.dropped_world[obj] = nil
            end
        end
        local dropped = workspace:FindFirstChild("DroppedItems")
        if dropped then
            for _, obj in ipairs(dropped:GetChildren()) do
                if not coincide.dropped_world[obj] then
                    local adornee = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart", true)
                    if adornee then
                        local bg = Instance.new("BillboardGui")
                        bg.Name = "VantaWorldItem"
                        bg.Adornee = adornee
                        bg.AlwaysOnTop = true
                        bg.Size = UDim2.fromOffset(180, 20)
                        bg.StudsOffset = Vector3.new(0, 1.5, 0)
                        bg.MaxDistance = world_max_dist
                        bg.Parent = Window.ScreenGui.Parent
                        local lbl = Instance.new("TextLabel", bg)
                        lbl.BackgroundTransparency = 1
                        lbl.Size = UDim2.fromScale(1, 1)
                        lbl.Font = Enum.Font.Gotham
                        lbl.TextSize = 11
                        lbl.TextStrokeTransparency = 0
                        lbl.TextColor3 = dropped_col
                        lbl.Text = obj.Name
                        coincide.dropped_world[obj] = bg
                    end
                elseif coincide.dropped_world[obj] then
                    local lbl = coincide.dropped_world[obj]:FindFirstChildOfClass("TextLabel")
                    if lbl then lbl.TextColor3 = dropped_col end
                end
            end
        end
    end)
end)()

;(function()
    local RemL = PlrESPCat:Section({ Name = "Screen Removals", Side = 1 })
    RemL:Toggle({ Name="Enable Removals", Flag="rem_enabled", Callback=function() end })
    RemL:Dropdown({ Name="Removals", Flag="rem_list", Multi=true, Options={"Visor","Flashbang","Parallax","WeaponInfo","ServerInfo","NightVision"}, Callback=function() end })

    local OL  = CamEffectCat:Section({ Name = "Camera/Effects", Side = 2 })
    local OHR = HitLogCat:Section({ Name = "Hit Logs",      Side = 1 })
    local zoom_size_ov=10; local fov_size_ov=70

    OL:Toggle({ Name="FOV Override",          Flag="ov_fov",       Callback=function(v) globals.fov_enabled=v end })
    OL:Slider({ Name="FOV Size",              Flag="ov_fovsize",   Min=10,Max=120,Increment=1,Default=70, Callback=function(v) fov_size_ov=v end })
    OL:Toggle({ Name="Zoom",                  Flag="ov_zoom",      Callback=function(v) globals.zoom_enabled=v end }):Keybind({ Flag="ov_zoomkey", Mode="Toggle", Callback=function(v) if Library.SetFlags["ov_zoom"] then Library.SetFlags["ov_zoom"](v) end end })
    OL:Slider({ Name="Zoom Size",             Flag="ov_zoomsize",  Min=1,Max=90,Increment=1,Default=10, Callback=function(v) zoom_size_ov=v end })
    OL:Toggle({ Name="No Screen Effects",     Flag="ov_noscreenfx",Callback=function() end })
    OL:Toggle({ Name="Remove Muzzle Flash",   Flag="ov_nomuzzle",  Callback=function() end })
    OL:Toggle({ Name="Hit/Kill Effect",       Flag="killeffect",        Callback=function() end })
    OL:Slider({ Name="Hit Effect Stars",      Flag="killeffect_amount", Min=50,Max=200,Increment=1,Default=100, Callback=function() end })
    OL:Toggle({ Name="Hit Effects",           Flag="fx_hiteffect",      Callback=function() end }):Colorpicker({ Flag="fx_hiteffect_col", Default=Color3.fromRGB(139,77,255), Callback=function() end })
    OL:Dropdown({ Name="Hit Effect Style",    Flag="fx_hiteffect_style",Default="Sparks", Options={"Sparks","Dots","Catalyst","Mist","Chiral"}, Callback=function() end })
    OL:Slider({ Name="Hit Effect Lifetime",   Flag="fx_hiteffect_life", Min=0.5,Max=5,Increment=0.5,Decimals=1,Default=1.5, Callback=function() end })
    OL:Toggle({ Name="Impact Points",         Flag="fx_impact",         Callback=function() end }):Colorpicker({ Flag="fx_impact_col", Default=Color3.fromRGB(139,77,255), Callback=function() end })
    OL:Slider({ Name="Impact Size",           Flag="fx_impact_size",    Min=1,Max=20,Increment=1,Default=4, Callback=function() end })
    OL:Slider({ Name="Impact Lifetime",       Flag="fx_impact_life",    Min=0.5,Max=5,Increment=0.5,Decimals=1,Default=1.5, Callback=function() end })
    OL:Toggle({ Name="Hit Chams",             Flag="fx_hitchams",       Callback=function() end }):Colorpicker({ Flag="fx_hitchams_col", Default=Color3.fromRGB(139,77,255), Callback=function() end })
    OL:Slider({ Name="Hit Chams Lifetime",    Flag="fx_hitchams_life",  Min=0.2,Max=5,Increment=0.2,Decimals=1,Default=1.2, Callback=function() end })
    OL:Toggle({ Name="Hitmarkers",            Flag="fx_hitmarker",      Callback=function() end }):Colorpicker({ Flag="fx_hitmarker_col", Default=Color3.new(1,1,1), Callback=function() end })
    OL:Dropdown({ Name="Hitmarker Pos",       Flag="fx_hitmarker_pos",  Default="Center", Options={"Center","Target"}, Callback=function() end })
    OL:Slider({ Name="Hitmarker Size",        Flag="fx_hitmarker_size", Min=4,Max=30,Increment=1,Default=10, Callback=function() end })
    OL:Slider({ Name="Hitmarker Lifetime",    Flag="fx_hitmarker_life", Min=0.2,Max=3,Increment=0.2,Decimals=1,Default=0.8, Callback=function() end })
    local _last_fov
    cheat.utility.new_renderstepped(function()
        local zoom = Library.Flags.ov_zoom
        local fov  = Library.Flags.ov_fov
        local target_fov = zoom and zoom_size_ov or fov and fov_size_ov
        if target_fov then
            if target_fov ~= _last_fov then
                _last_fov = target_fov
                Camera.FieldOfView = target_fov
            end
        elseif _last_fov then
            _last_fov = nil
            Camera.FieldOfView = 70
        end
    end)
    local function remove_muzzle(v)
        if Library.Flags.ov_nomuzzle then
            if v:IsA("ParticleEmitter") or v:IsA("Light") or v:IsA("Beam") then
                local n,pn=v.Name:lower(),(v.Parent and v.Parent.Name:lower() or "")
                if n:find("flash") or n:find("muzzle") or pn:find("muzzle") or pn:find("aimpart") then
                    v.Enabled=false
                    if v:IsA("ParticleEmitter") then v:Clear(); v.Transparency=NumberSequence.new(1) end
                end
            end
        end
    end
    Library:Connect(Camera.DescendantAdded, remove_muzzle)
    local last_nomuzzle_scan = 0
    local _se_cache = nil
    local function _find_se()
        local pg = Players.LocalPlayer.PlayerGui
        local ni = pg and pg:FindFirstChild("NoInsetGui")
        local mf = ni and ni:FindFirstChild("MainFrame")
        return mf and mf:FindFirstChild("ScreenEffects")
    end
    Library:Connect(Players.LocalPlayer.PlayerGui.DescendantAdded, function(d)
        if d.Name == "ScreenEffects" then _se_cache = d end
    end)
    _se_cache = _find_se()
    cheat.utility.new_heartbeat(function()
        if Library.Flags.ov_nomuzzle then
            local now2 = tick()
            if now2 - last_nomuzzle_scan >= 0.1 then
                last_nomuzzle_scan = now2
                for _,v in Camera:GetDescendants() do remove_muzzle(v) end
            end
        end
        if not _se_cache or not _se_cache.Parent then _se_cache = _find_se() end
        if _se_cache then
            if Library.Flags.ov_noscreenfx then
                _se_cache.Visible = false
            else
                _se_cache.Visible = true
                if Library.Flags.rem_enabled then
                    local rems = Library.Flags.rem_list or {}
                    local function has_rem(name)
                        return type(rems) == "table" and (rems[name] == true or table.find(rems, name) ~= nil)
                    end
                    if has_rem("Flashbang") then
                        local inst = _se_cache:FindFirstChild("Flashbang")
                        if inst and inst.Visible then inst.Visible = false end
                    end
                    if has_rem("Parallax") then
                        local inst = _se_cache:FindFirstChild("Parallax")
                        if inst and inst.Visible then inst.Visible = false end
                    end
                    if has_rem("NightVision") then
                        local inst = _se_cache:FindFirstChild("NightVisionTube")
                        if inst and inst.ImageTransparency ~= 1 then inst.ImageTransparency = 1 end
                    end
                    if has_rem("Visor") then
                        for _, vn in ipairs({"Visor","HelmetMask","Mask"}) do
                            local inst = _se_cache:FindFirstChild(vn)
                            if inst and inst.Visible then inst.Visible = false end
                        end
                    end
                    local pg = Players.LocalPlayer.PlayerGui
                    if pg and has_rem("ServerInfo") then
                        local si = pg:FindFirstChild("ServerInfo")
                        if si and si:IsA("ScreenGui") and si.Enabled then si.Enabled = false end
                    end
                    if pg and has_rem("WeaponInfo") then
                        local mg = pg:FindFirstChild("MainGui")
                        local mf = mg and mg:FindFirstChild("MainFrame")
                        local ifr = mf and mf:FindFirstChild("InteractionFrame")
                        local fm = ifr and ifr:FindFirstChild("FireMode")
                        if fm and fm.Visible then fm.Visible = false end
                    end
                end
            end
        end
    end)

    OHR:Toggle({ Name="Hit Logs",         Flag="hl_on",      Callback=function(v) cheat.hitlogs_enabled=v end }):Colorpicker({ Flag="hl_valcol",  Default=cheat.hitlogs_valid_color,   Callback=function(v) cheat.hitlogs_valid_color=v end })
    OHR:Label("Invalid Color"):Colorpicker({ Flag="hl_invcol", Default=cheat.hitlogs_invalid_color, Callback=function(v) cheat.hitlogs_invalid_color=v end })
    OHR:Dropdown({ Name="Font",           Flag="hl_font",    Options={"UI","System","Plex","Monospace"}, Callback=function(v) local fm={UI=0,System=1,Plex=2,Monospace=3}; cheat.hitlogs_font=fm[v] or 2 end })
    OHR:Slider({ Name="Text Size",        Flag="hl_size",    Min=10,Max=30,Increment=1, Default=14, Callback=function(v) cheat.hitlogs_size=v end })
    OHR:Slider({ Name="Y Position",       Flag="hl_y",       Min=0,Max=1500,Increment=1, Default=400, Callback=function(v) cheat.hitlogs_y=v end })
end)()

;(function() -- viewmodel/chams UI: IIFE so its locals get a fresh register frame
    local VML  = ViewMdCat:Section({ Name = "Viewmodel", Side = 1 })
    local VML2 = OtherCat:Section({ Name = "Chams",      Side = 2 })

    VML:Slider({ Name="X Offset",Flag="vm_x",Min=-50,Max=50,Increment=1,Default=0,Callback=function() end })
    VML:Slider({ Name="Y Offset",Flag="vm_y",Min=-50,Max=50,Increment=1,Default=0,Callback=function() end })
    VML:Slider({ Name="Z Offset",Flag="vm_z",Min=-50,Max=50,Increment=1,Default=0,Callback=function() end })

    VML2:Toggle({ Name="Arm Chams",       Flag="vm_armchams",  Callback=function() end }):Colorpicker({ Flag="vm_armcol",    Default=Color3.new(1,1,1), Alpha=0, Callback=function() end })
    VML2:Dropdown({ Name="Arm Material",  Flag="vm_armmat",    Options={"SmoothPlastic","ForceField","Neon","Plastic","Glass"}, Callback=function() end })
    VML2:Toggle({ Name="Gun Chams",       Flag="vm_gunchams",  Callback=function() end }):Colorpicker({ Flag="vm_guncol",    Default=Color3.new(1,1,1), Alpha=0, Callback=function() end })
    VML2:Dropdown({ Name="Gun Material",  Flag="vm_gunmat",    Options={"SmoothPlastic","ForceField","Neon","Plastic","Glass"}, Callback=function() end })
    VML2:Toggle({ Name="Shirt Chams",     Flag="vm_shirtchams",Callback=function() end }):Colorpicker({ Flag="vm_shirtcol",  Default=Color3.fromRGB(180,180,180), Alpha=0, Callback=function() end })
    VML2:Dropdown({ Name="Shirt Material",Flag="vm_shirtmat",  Options={"SmoothPlastic","ForceField","Neon","Plastic","Glass"}, Callback=function() end })
    VML2:Toggle({ Name="Gloves Chams",    Flag="vm_glovechams",Callback=function() end }):Colorpicker({ Flag="vm_glovecol",  Default=Color3.fromRGB(120,120,120), Alpha=0, Callback=function() end })
    VML2:Dropdown({ Name="Gloves Material",Flag="vm_glovemat", Options={"SmoothPlastic","ForceField","Neon","Plastic","Glass"}, Callback=function() end })
    VML2:Toggle({ Name="Remove VM Clothing", Flag="vm_remclothing", Callback=function() end })
    VML2:Toggle({ Name="Hide VM In Combat",  Flag="vm_combathide",  Callback=function() end })
    local unlock_all_skins_enabled = false
    VML2:Toggle({ Name="Unlock All Skins", Flag="vm_unlockskins", Callback=function(v)
        unlock_all_skins_enabled = v
    end })

    task.spawn(function()
        pcall(function()
            local fl = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FunctionLibraryExtension"))
            if fl and fl.IsItemAccessibleToPlayer then
                local old_IsItemAccessible = fl.IsItemAccessibleToPlayer
                fl.IsItemAccessibleToPlayer = function(self, ...)
                    if unlock_all_skins_enabled then return true end
                    return old_IsItemAccessible(self, ...)
                end
            end
            if fl and fl.UpdateSkin then
                local old_UpdateSkin = fl.UpdateSkin
                fl.UpdateSkin = function(self, p140, p141, p142)
                    if p140 and typeof(p140) == "Instance" and p140:IsA("ObjectValue") then
                        local rep = ReplicatedStorage
                        local p_inv = rep:FindFirstChild("Players") and rep.Players:FindFirstChild(LocalPlayer.Name) and rep.Players[LocalPlayer.Name]:FindFirstChild("Inventory")
                        if p_inv then
                            for _, item in ipairs(p_inv:GetChildren()) do
                                if item:IsA("ObjectValue") and item.Value == p140.Value then
                                    local forced = item:GetAttribute("Skin")
                                    if forced ~= nil then
                                        p142 = (forced == "" and nil or forced)
                                    end
                                    break
                                end
                            end
                        end
                    end
                    return old_UpdateSkin(self, p140, p141, p142)
                end

                if fl.FindDeepAncestor then
                    fl.FindDeepAncestor = function(self, p92, p93, p94)
                        local v95 = 0
                        if not p92 or typeof(p92) ~= "Instance" then return p92 end
                        while p92 and p92.Parent and p92.Parent.ClassName == p93 do
                            if p92.Parent.Parent and p92.Parent.Parent.Parent and p92.Parent.Parent.Parent.Name == "Attachments" then
                                p92 = p92.Parent.Parent.Parent
                            else
                                p92 = p92.Parent
                            end
                            v95 = v95 + 1
                            if p94 and typeof(p94) == "table" and p94.SearchForInteraction then
                                if p92:GetAttribute(p94.SearchForInteraction) then break end
                            end
                            if v95 > 10 or p92:FindFirstChild("DeepAncestorBreak") or p92:FindFirstChild("Moving") then
                                break
                            end
                        end
                        return p92
                    end
                end
            end
        end)
    end)

    task.spawn(function()
        local rep = ReplicatedStorage
        while task.wait(2) do
            if unlock_all_skins_enabled then
                pcall(function()
                    local p_purchases = rep:FindFirstChild("Players") and rep.Players:FindFirstChild(LocalPlayer.Name) and rep.Players[LocalPlayer.Name]:FindFirstChild("Status") and rep.Players[LocalPlayer.Name].Status:FindFirstChild("Purchases")
                    if p_purchases then
                        if not p_purchases:FindFirstChild("Skins") then
                            local s = Instance.new("Folder")
                            s.Name = "Skins"
                            s.Parent = p_purchases
                        end
                        local p_skins = p_purchases.Skins

                        local function unlock_from(folder_name)
                            local f = rep:FindFirstChild(folder_name)
                            if f then
                                for _, weapon_skins in pairs(f:GetChildren()) do
                                    local p_weapon = p_skins:FindFirstChild(weapon_skins.Name)
                                    if not p_weapon then
                                        p_weapon = Instance.new("Folder")
                                        p_weapon.Name = weapon_skins.Name
                                        p_weapon.Parent = p_skins
                                    end
                                    for _, skin in pairs(weapon_skins:GetChildren()) do
                                        if not p_weapon:FindFirstChild(skin.Name) then
                                            local mock = Instance.new("Folder")
                                            mock.Name = skin.Name
                                            mock.Parent = p_weapon
                                        end
                                    end
                                end
                            end
                        end
                        unlock_from("Skins")
                        unlock_from("SkinPacks")
                    end
                end)
            end
        end
    end)

    task.spawn(function()
        local rep = ReplicatedStorage
        local _fl_cache = nil
        while task.wait(0.1) do
            pcall(function()
                local p_inv = rep:FindFirstChild("Players") and rep.Players:FindFirstChild(LocalPlayer.Name) and rep.Players[LocalPlayer.Name]:FindFirstChild("Inventory")
                local p_holding = rep:FindFirstChild("Players") and rep.Players:FindFirstChild(LocalPlayer.Name) and rep.Players[LocalPlayer.Name]:FindFirstChild("Holding")
                if p_inv and p_holding and p_holding.Value and p_holding.Value:IsA("ObjectValue") then
                    local active_weapon = p_holding.Value
                    local weapon_name = active_weapon.Value and active_weapon.Value.Name
                    for _, item in ipairs(p_inv:GetChildren()) do
                        if item:IsA("ObjectValue") and item.Value == active_weapon.Value then
                            local forced_skin = item:GetAttribute("SpoofedSkin")
                            if forced_skin ~= nil then
                                local target_skin = (forced_skin == "" and nil or forced_skin)
                                if active_weapon:GetAttribute("Skin") ~= target_skin then
                                    active_weapon:SetAttribute("Skin", target_skin)
                                end

                                if target_skin and weapon_name then
                                    if not _fl_cache then _fl_cache = require(rep:WaitForChild("Modules"):WaitForChild("FunctionLibraryExtension")) end
                                    local fl = _fl_cache
                                    local function paint_model(parent)
                                        if not parent then return end
                                        local w_model = parent:FindFirstChild(weapon_name)
                                        if w_model and w_model:IsA("Model") and w_model:GetAttribute("SpoofSkinApplied") ~= target_skin then
                                            pcall(function()
                                                fl:UpdateSkin(nil, w_model, target_skin)
                                                w_model:SetAttribute("SpoofSkinApplied", target_skin)
                                            end)
                                        end
                                    end
                                    paint_model(LocalPlayer.Character)
                                    local cam = workspace.CurrentCamera
                                    if cam then
                                        for _, child in ipairs(cam:GetChildren()) do
                                            if child:GetAttribute("Temp") or child.Name == LocalPlayer.Name then
                                                paint_model(child)
                                            end
                                        end
                                    end
                                end
                            end
                            break
                        end
                    end
                end
            end)
        end
    end)

    -- Viewmodel offset + chams
    local last_vm_item = nil
    local last_vm_update = 0
    local is_chamming = false
    local last_char_chams = 0
    local cached_vm = Camera:FindFirstChildOfClass("Model")

    local function vmpos(vm)
        if not vm then return end
        local vm_x_v = Library.Flags.vm_x or 0
        local vm_y_v = Library.Flags.vm_y or 0
        local vm_z_v = Library.Flags.vm_z or 0
        local hrp = vm:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local isZero = (vm_x_v == 0 and vm_y_v == 0 and vm_z_v == 0)
        local vec = Vector3.new(vm_x_v/10, vm_y_v/10, vm_z_v/10)
        local function apply_joint(name)
            local joint = hrp:FindFirstChild(name)
            if joint and joint:IsA("Motor6D") then
                local orig = joint:GetAttribute("OriginalC0")
                if isZero then
                    if orig then
                        joint.C0 = orig
                        joint:SetAttribute("OriginalC0", nil)
                    end
                else
                    if not orig then orig = joint.C0; joint:SetAttribute("OriginalC0", orig) end
                    joint.C0 = orig + vec
                end
            end
        end
        apply_joint("LeftUpperArm"); apply_joint("RightUpperArm")
        apply_joint("ItemRoot");     apply_joint("Motor6D")
    end

    local function vmchams(force) LPH_JIT_MAX(function()
        if is_chamming then return end
        local vm = cached_vm
        if not vm then return end
        local ItemView = vm:FindFirstChild("Item")
        if not force and ItemView == last_vm_item and tick() - last_vm_update < 0.5 then return end
        last_vm_item = ItemView
        last_vm_update = tick()
        is_chamming = true
        task.spawn(function()
            if not vm.Parent then is_chamming = false; return end
            local gun_on   = Library.Flags.vm_gunchams
            local arm_on   = Library.Flags.vm_armchams
            local shirt_on = Library.Flags.vm_shirtchams
            local glove_on = Library.Flags.vm_glovechams
            local rem_cloth = Library.Flags.vm_remclothing
            local hide_vm   = Library.Flags.vm_combathide
            local _guncf   = Library.Flags.vm_guncol
            local gun_col  = (_guncf and _guncf.Color) or Color3.new(1,1,1)
            local gun_mat  = Library.Flags.vm_gunmat or "SmoothPlastic"
            local _armcf   = Library.Flags.vm_armcol
            local arm_col  = (_armcf and _armcf.Color) or Color3.new(1,1,1)
            local arm_mat  = Library.Flags.vm_armmat or "SmoothPlastic"
            local _shcf    = Library.Flags.vm_shirtcol
            local sh_col   = (_shcf and _shcf.Color) or Color3.fromRGB(180,180,180)
            local sh_mat   = Library.Flags.vm_shirtmat or "SmoothPlastic"
            local _glcf    = Library.Flags.vm_glovecol
            local gl_col   = (_glcf and _glcf.Color) or Color3.fromRGB(120,120,120)
            local gl_mat   = Library.Flags.vm_glovemat or "SmoothPlastic"
            for _, v in pairs(vm:GetDescendants()) do
                if v:IsA("BasePart") then
                    if v.Name == "HumanoidRootPart" or v.Name == "Root" or v.Name == "Motor6D" or v.Name == "ItemRoot" then
                        continue
                    end
                    local isCloth = v:FindFirstAncestor("CamoShirt") or v:FindFirstAncestor("CivilianShirt") or v:FindFirstAncestor("GhillieShirt") or v:FindFirstAncestor("GorkaShirt") or v:FindFirstAncestor("WastelandShirt") or v:FindFirstAncestor("LiquidatorSuitUpper")
                    local isGlove = v:FindFirstAncestor("CombatGloves") or v:FindFirstAncestor("HandWraps")
                    if hide_vm then
                        v:SetAttribute("VantaVMHidden", true)
                        v.LocalTransparencyModifier = 1
                        continue
                    elseif v:GetAttribute("VantaVMHidden") then
                        v:SetAttribute("VantaVMHidden", nil)
                        v.LocalTransparencyModifier = 0
                    end
                    if rem_cloth and isCloth then
                        v.LocalTransparencyModifier = 1
                        continue
                    elseif isCloth then
                        v.LocalTransparencyModifier = 0
                    end
                    if shirt_on and isCloth then
                        v.Material = Enum.Material[sh_mat] or Enum.Material.SmoothPlastic
                        v.Color = sh_col
                        local sa = v:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
                    elseif glove_on and isGlove then
                        v.Material = Enum.Material[gl_mat] or Enum.Material.SmoothPlastic
                        v.Color = gl_col
                        local sa = v:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
                    end
                end
            end
            if ItemView and gun_on then
                for _, v in pairs(ItemView:GetDescendants()) do
                    if (v:IsA("MeshPart") or v:IsA("BasePart")) and v.Transparency < 1
                        and v.Name ~= "Muzzle" and v.Name ~= "SightMark" and v.Name ~= "AimPart"
                        and v.Name ~= "SmokePart" and v.Name ~= "FirePoint" and v.Name ~= "Flash" and v.Name ~= "Flame" then
                        v.Material = Enum.Material[gun_mat] or Enum.Material.SmoothPlastic
                        v.Color = gun_col
                        local sa = v:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
                    end
                end
            end
            if arm_on then
                for _, vm_item in pairs(vm:GetChildren()) do
                    if vm_item:IsA("MeshPart") then
                        if vm_item.Name:find("Hand") or vm_item.Name:find("Arm") then
                            vm_item.Material = Enum.Material[arm_mat] or Enum.Material.SmoothPlastic
                            vm_item.Color = arm_col
                        end
                    elseif vm_item:IsA("Model") and (vm_item:FindFirstChild("LL") or vm_item:FindFirstChild("LH")) then
                        for _, shirt_item in pairs(vm_item:GetChildren()) do
                            local sa = shirt_item:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
                            shirt_item.Material = Enum.Material[arm_mat] or Enum.Material.SmoothPlastic
                            shirt_item.Color = arm_col
                        end
                    end
                end
            end
            is_chamming = false
        end)
    end)() end

    Library:Connect(Camera.ChildAdded, function(child)
        if child:IsA("Model") then
            cached_vm = child
            task.spawn(function()
                child:WaitForChild("HumanoidRootPart", 1)
                task.wait()
                vmpos(child)
            end)
            vmchams(true)
        end
    end)
    Library:Connect(Camera.ChildRemoved, function(child)
        if child == cached_vm then cached_vm = Camera:FindFirstChildOfClass("Model") end
    end)
    local _vm_debounce = false
    Library:Connect(Camera.DescendantAdded, function(d)
        if not cached_vm then return end
        local item = cached_vm:FindFirstChild("Item")
        if not item then return end
        if d ~= item and not d:IsDescendantOf(item) then return end
        if _vm_debounce then return end
        _vm_debounce = true
        task.delay(0.15, function()
            _vm_debounce = false
            vmchams(true)
        end)
    end)

    local function _strip_clothing(v)
        if v:IsA("Shirt") then v.ShirtTemplate = ""
        elseif v:IsA("Pants") then v.PantsTemplate = ""
        elseif v:IsA("ShirtGraphic") then v.Graphic = "" end
    end
    local function _connect_clothing_strip(char)
        for _, v in char:GetChildren() do _strip_clothing(v) end
        char.ChildAdded:Connect(_strip_clothing)
    end
    Library:Connect(Players.LocalPlayer.CharacterAdded, _connect_clothing_strip)
    local _cc = Players.LocalPlayer.Character
    if _cc then _connect_clothing_strip(_cc) end

    cheat.utility.new_heartbeat(LPH_NO_VIRTUALIZE(function()
        if cached_vm then vmpos(cached_vm) end
        local now = tick()
        if now - last_char_chams < 0.5 then return end
        last_char_chams = now
        local char = Players.LocalPlayer.Character
        if char then
            local gun_on  = Library.Flags.vm_gunchams
            local arm_on  = Library.Flags.vm_armchams
            if gun_on or arm_on then
                local _guncf  = Library.Flags.vm_guncol
                local gun_col = (_guncf and _guncf.Color) or Color3.new(1,1,1)
                local gun_mat = Library.Flags.vm_gunmat or "SmoothPlastic"
                local _armcf  = Library.Flags.vm_armcol
                local arm_col = (_armcf and _armcf.Color) or Color3.new(1,1,1)
                local arm_mat = Library.Flags.vm_armmat or "SmoothPlastic"
                for _, v in pairs(char:GetDescendants()) do
                    if v:IsA("BasePart") or v:IsA("MeshPart") then
                        local is_weapon = v:FindFirstAncestor("Item") or v:FindFirstAncestor("Weapon") or v.Name:find("Gun") or v.Name:find("Handle")
                        if gun_on and is_weapon then
                            if v.Color ~= gun_col or v.Material ~= (Enum.Material[gun_mat] or Enum.Material.SmoothPlastic) or (v:IsA("MeshPart") and v.TextureID ~= "") then
                                v.Material = Enum.Material[gun_mat] or Enum.Material.SmoothPlastic
                                v.Color = gun_col
                                if v:IsA("MeshPart") then v.TextureID = "" end
                                local sa = v:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
                            end
                        elseif arm_on then
                            if v.Color ~= arm_col or v.Material ~= (Enum.Material[arm_mat] or Enum.Material.SmoothPlastic) or (v:IsA("MeshPart") and v.TextureID ~= "") then
                                v.Material = Enum.Material[arm_mat] or Enum.Material.SmoothPlastic
                                v.Color = arm_col
                                if v:IsA("MeshPart") then v.TextureID = "" end
                                local sa = v:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
                            end
                        end
                    end
                end
            end
        end
        vmchams()
    end))
end)()

;(function() -- freecam UI: IIFE so its locals get a fresh register frame
    local FCL  = FreecamCat:Section({ Name = "Freecam", Side = 1 })
    cheat.freecam_enabled = false

    local freecam_speed = 50
    local fc_pos, fc_pitch, fc_yaw = nil, 0, 0

    FCL:Toggle({ Name="Freecam", Flag="fc_on", Callback=function(v)
        cheat.freecam_enabled = v
        if v then
            Camera.CameraType = Enum.CameraType.Scriptable
            fc_pos = Camera.CFrame.Position
            fc_pitch, fc_yaw = Camera.CFrame:ToOrientation()
        else
            Camera.CameraType = Enum.CameraType.Custom
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            fc_pos = nil
            local char = Players.LocalPlayer.Character
            local hrp = char and _FindFirstChild(char, "HumanoidRootPart")
            if hrp then hrp.Anchored = false end
        end
    end }):Keybind({ Flag="fc_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["fc_on"] then Library.SetFlags["fc_on"](v) end end })
    FCL:Slider({ Name="Speed", Flag="fc_speed", Min=10, Max=575, Increment=1, Default=50, Callback=function(v) freecam_speed=v end })

    task.spawn(function()
        while task.wait(1/5) do
            local closest, distance = nil, math.huge
            if cheat.freecam_enabled and fc_pos then
                LPH_NO_VIRTUALIZE(function()
                    for _, plr in ipairs(Players:GetPlayers()) do
                        local char = plr.Character
                        if not char then continue end
                        local hrp = char:FindFirstChild("HumanoidRootPart")
                        if not hrp then continue end
                        local d = (fc_pos - hrp.Position).Magnitude
                        if d < distance then closest, distance = hrp, d end
                    end
                end)()
            end
            Players.LocalPlayer.ReplicationFocus = closest
        end
    end)

    Library:Connect(RunService.RenderStepped, LPH_NO_VIRTUALIZE(function(delta)
        local character = Players.LocalPlayer.Character
        local hrp = character and _FindFirstChild(character, "HumanoidRootPart")

        if not cheat.freecam_enabled then
            if hrp then hrp.Anchored = false end
            return
        end
        if not fc_pos then
            fc_pos = Camera.CFrame.Position
            fc_pitch, fc_yaw = Camera.CFrame:ToOrientation()
        end

        -- always lock and rotate with mouse
        UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
        local md = UserInputService:GetMouseDelta()
        fc_pitch = math.clamp(fc_pitch - md.Y * 0.005, -math.pi/2 + 0.01, math.pi/2 - 0.01)
        fc_yaw   = fc_yaw - md.X * 0.005

        local rot      = CFrame.Angles(0, fc_yaw, 0) * CFrame.Angles(fc_pitch, 0, 0)
        local forward  = rot.LookVector
        local right    = rot.RightVector

        local direction = _Vector3new(0, 0, 0)
        direction = _IsKeyDown(UserInputService, Enum.KeyCode.W)           and direction + forward      or direction
        direction = _IsKeyDown(UserInputService, Enum.KeyCode.S)           and direction - forward      or direction
        direction = _IsKeyDown(UserInputService, Enum.KeyCode.D)           and direction + right        or direction
        direction = _IsKeyDown(UserInputService, Enum.KeyCode.A)           and direction - right        or direction
        direction = _IsKeyDown(UserInputService, Enum.KeyCode.Space)       and direction + Vector3.yAxis or direction
        direction = _IsKeyDown(UserInputService, Enum.KeyCode.LeftControl) and direction - Vector3.yAxis or direction

        if direction.Magnitude > 0 then direction = direction.Unit end
        local speed = _IsKeyDown(UserInputService, Enum.KeyCode.LeftShift) and freecam_speed / 10 or freecam_speed
        fc_pos = fc_pos + direction * delta * speed

        Camera.CFrame = CFrame.new(fc_pos) * rot
        if hrp then hrp.Anchored = true end
    end))
end)()


;(function() -- movement UI: IIFE so its locals get a fresh register frame
    local MovL  = MoveCat:Section({ Name = "Character", Side = 1 })
    local speed_enabled=false; local speed_mv=18.2
    local tp_enabled=false; local tp_dist_mv=10
    local no_fall=false

    MovL:Toggle({ Name="Speedhack",           Flag="mv_speed",      LabelColor=Color3.fromRGB(255, 70, 70), Callback=function(v) speed_enabled=v end })
    MovL:Slider({ Name="Speed",               Flag="mv_speedval",   Min=100,Max=220,Increment=1,Default=182, Callback=function(v) speed_mv=v/10 end })
    MovL:Toggle({ Name="Third Person",        Flag="mv_thirdperson",Callback=function(v) tp_enabled=v; if not v then Players.LocalPlayer.CameraMaxZoomDistance=0.5;Players.LocalPlayer.CameraMinZoomDistance=0.5;Players.LocalPlayer.CameraMode=Enum.CameraMode.LockFirstPerson end end }):Keybind({ Flag="mv_tp_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["mv_thirdperson"] then Library.SetFlags["mv_thirdperson"](v) end end })
    MovL:Slider({ Name="3P Distance",         Flag="mv_tpdist",     Min=0,Max=50,Increment=1,Default=10, Callback=function(v) tp_dist_mv=v end })
    MovL:Toggle({ Name="No Fall Damage",      Flag="mv_nofall",     Callback=function(v) no_fall=v end })
    MovL:Toggle({ Name="Spider-Man",          Flag="mv_spiderman",  Callback=function(v) coincide.spiderman=v end }):Keybind({ Flag="mv_spiderman_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["mv_spiderman"] then Library.SetFlags["mv_spiderman"](v) end end })
    MovL:Slider({ Name="Climb Speed",         Flag="mv_spiderspd",  Min=1,Max=25,Increment=0.5,Decimals=1,Default=15, Callback=function(v) coincide.spiderman_speed=v end })
    MovL:Toggle({ Name="Anti Drown",          Flag="mv_antidrown",  Callback=function(v) coincide.anti_drown=v end })
    local run_on_water = false
    local water_platform = nil
    local water_ray_params = RaycastParams.new()
    water_ray_params.FilterType = Enum.RaycastFilterType.Exclude
    MovL:Toggle({ Name="Run On Water",        Flag="mv_water",      Callback=function(v)
        run_on_water = v
        if not v and water_platform and water_platform.Parent then
            water_platform:Destroy(); water_platform = nil
        end
    end })
    local mine_remover_conn = nil
    local function get_mine_folder()
        local az = workspace:FindFirstChild("AiZones")
        return az and az:FindFirstChild("OutpostLandmines")
    end
    local function remove_mines_in_workspace()
        local folder = get_mine_folder()
        if folder then
            for _, obj in ipairs(folder:GetChildren()) do pcall(function() obj:Destroy() end) end
        end
    end
    MovL:Toggle({ Name="Remove Mines",        Flag="mv_removemines", Callback=function(v)
        if v then
            remove_mines_in_workspace()
            local folder = get_mine_folder()
            if folder then
                mine_remover_conn = folder.ChildAdded:Connect(function(obj)
                    pcall(function() obj:Destroy() end)
                end)
            end
        else
            if mine_remover_conn then mine_remover_conn:Disconnect(); mine_remover_conn=nil end
        end
    end })


    local _tp_vm_hidden = nil  -- tracks last vm we hid so we can unhide on toggle-off
    cheat.utility.new_renderstepped(LPH_NO_VIRTUALIZE(function()
        local c   = Players.LocalPlayer.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        if hum then
            if speed_enabled then hum.WalkSpeed=speed_mv end
            if coincide.spiderman and hrp then
                hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, coincide.spiderman_speed or 15, hrp.AssemblyLinearVelocity.Z)
                hum:ChangeState(Enum.HumanoidStateType.Climbing)
            end
        end
        if coincide.killaura and hrp then
            local rems = ReplicatedStorage:FindFirstChild("Remotes")
            local melee = rems and rems:FindFirstChild("MeleeInflict")
            if melee then
                local now = tick()
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer and plr.Character then
                        local tRoot = plr.Character:FindFirstChild("HumanoidRootPart")
                        local tHead = plr.Character:FindFirstChild("Head")
                        local lastHit = coincide.aura_times[plr] or 0
                        if tRoot and tHead and (now - lastHit > 0.7) and (tRoot.Position - hrp.Position).Magnitude <= (coincide.killaura_dist or 8) then
                            coincide.aura_times[plr] = now
                            melee:FireServer(plr.Character, tHead, "NormalAttack")
                        end
                    end
                end
            end
        end
        if tp_enabled then
            Players.LocalPlayer.CameraMode = Enum.CameraMode.Classic
            Players.LocalPlayer.CameraMaxZoomDistance = tp_dist_mv
            Players.LocalPlayer.CameraMinZoomDistance = tp_dist_mv
            if not Window.IsOpen then
                UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
                if hrp then
                    local look = Camera.CFrame.LookVector
                    hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + Vector3.new(look.X, 0, look.Z))
                end
            end
            if cached_vm and cached_vm ~= _tp_vm_hidden then
                for _, p in ipairs(cached_vm:GetDescendants()) do
                    if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 end
                end
                _tp_vm_hidden = cached_vm
            end
        else
            if _tp_vm_hidden then
                for _, p in ipairs(_tp_vm_hidden:GetDescendants()) do
                    if p:IsA("BasePart") then p.LocalTransparencyModifier = 0 end
                end
                _tp_vm_hidden = nil
            end
        end
    end))
    cheat.utility.new_heartbeat(function(delta)
        if not no_fall then return end
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChild("Humanoid")
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hum and hrp then
            if hum:GetState() == Enum.HumanoidStateType.Freefall then
                if hrp.AssemblyLinearVelocity.Y < -12.5 then
                    hum:ChangeState(Enum.HumanoidStateType.Landed)
                end
            end
        end
    end)
    cheat.utility.new_heartbeat(function(delta)
        if not run_on_water then return end
        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local filter = {char}
        if water_platform and water_platform.Parent then filter[2] = water_platform end
        water_ray_params.FilterDescendantsInstances = filter
        local result = workspace:Raycast(hrp.Position + Vector3.new(0, 2, 0), Vector3.new(0, -10, 0), water_ray_params)
        local over_water = result and result.Instance == workspace.Terrain and result.Material == Enum.Material.Water
        if over_water then
            if not water_platform or not water_platform.Parent then
                water_platform = Instance.new("Part")
                water_platform.Size = Vector3.new(14, 0.2, 14)
                water_platform.Anchored = true
                water_platform.CanCollide = true
                water_platform.Transparency = 1
                water_platform.CanTouch = false
                water_platform.Name = "_tbwaterplat"
                water_platform.Parent = workspace
            end
            water_platform.CFrame = CFrame.new(hrp.Position.X, result.Position.Y, hrp.Position.Z)
        else
            if water_platform and water_platform.Parent then
                water_platform:Destroy(); water_platform = nil
            end
        end
    end)
    -- UG Resolver RenderStep: runs last every frame, pins HRP underground while X held
    pcall(RunService.UnbindFromRenderStep, RunService, "UGResolverRS"); RunService:BindToRenderStep("UGResolverRS", Enum.RenderPriority.Last.Value + 1, function()
        if not ug_resolver_holding then return end
        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local baseY = ug_resolver_entry_cf and ug_resolver_entry_cf.Position.Y or hrp.Position.Y
        -- allow XZ movement but lock Y underground
        local targetPos = Vector3.new(hrp.Position.X, baseY - ug_resolver_depth, hrp.Position.Z)
        pcall(function() hrp.CFrame = CFrame.new(targetPos) * CFrame.Angles(0, select(2, hrp.CFrame:ToOrientation()), 0) end)
    end)

    Library:Connect(UserInputService.InputBegan, function(input,gp)
        if gp then return end
        if input.KeyCode==Enum.KeyCode.X and ug_resolver_enabled then
            local hrp2 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            ug_resolver_entry_cf = hrp2 and hrp2.CFrame or nil
            ug_resolver_holding  = true
        end
    end)
    Library:Connect(UserInputService.InputEnded, function(input)
        if input.KeyCode==Enum.KeyCode.X then
            ug_resolver_holding = false
            local hrp2 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hrp2 and ug_resolver_entry_cf then
                -- restore Y back to original surface height, keep current XZ
                local restorePos = Vector3.new(hrp2.Position.X, ug_resolver_entry_cf.Position.Y, hrp2.Position.Z)
                pcall(function() hrp2.CFrame = CFrame.new(restorePos) * CFrame.Angles(0, select(2, hrp2.CFrame:ToOrientation()), 0) end)
            end
            ug_resolver_entry_cf = nil
        end
    end)
end)()

;(function() -- fly/vehicle UI: IIFE so its locals get a fresh register frame
    local FlyL = FlyCat:Section({ Name = "Fly Hack", Side = 1 })
    local fly_enabled=false; local fly_speed_f=10; local fly_yspeed_f=10

    FlyL:Toggle({ Name="Fly Hack",  Flag="fly_on",     Callback=function(v) fly_enabled=v end }):Keybind({ Flag="fly_key", Mode="Toggle", Callback=function(v) if Library.SetFlags["fly_on"] then Library.SetFlags["fly_on"](v) end end })
    FlyL:Slider({ Name="Speed",     Flag="fly_speed",  Min=1,Max=50,Increment=1, Default=10, Callback=function(v) fly_speed_f=v end })
    FlyL:Slider({ Name="Y Speed",   Flag="fly_yspeed", Min=1,Max=50,Increment=1, Default=10, Callback=function(v) fly_yspeed_f=v end })

    local _fly_parts = {}
    local _fly_parts_char = nil
    local function _rebuild_fly_parts(char)
        _fly_parts = {}
        for _, p in char:GetDescendants() do
            if p:IsA("BasePart") then _fly_parts[#_fly_parts+1] = p end
        end
        _fly_parts_char = char
    end
    Library:Connect(Players.LocalPlayer.CharacterAdded, function(char)
        _fly_parts = {}; _fly_parts_char = nil
        char.DescendantAdded:Connect(function(d) if d:IsA("BasePart") then _fly_parts[#_fly_parts+1]=d end end)
        char.DescendantRemoving:Connect(function(d)
            if d:IsA("BasePart") then
                for i=#_fly_parts,1,-1 do if _fly_parts[i]==d then table.remove(_fly_parts,i); break end end
            end
        end)
        _rebuild_fly_parts(char)
    end)
    local _init_char = Players.LocalPlayer.Character
    if _init_char then
        _init_char.DescendantAdded:Connect(function(d) if d:IsA("BasePart") then _fly_parts[#_fly_parts+1]=d end end)
        _init_char.DescendantRemoving:Connect(function(d)
            if d:IsA("BasePart") then
                for i=#_fly_parts,1,-1 do if _fly_parts[i]==d then table.remove(_fly_parts,i); break end end
            end
        end)
        _rebuild_fly_parts(_init_char)
    end

    cheat.utility.new_heartbeat(LPH_JIT_MAX(function(delta)
        local c   = Players.LocalPlayer.Character
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        if fly_enabled and hrp then
            local cl  = Camera.CFrame.LookVector
            cl = Vector3.new(cl.X,0,cl.Z)
            local dir = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir=dir+cl end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir=dir-cl end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir=dir+Vector3.new(-cl.Z,0,cl.X) end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir=dir+Vector3.new(cl.Z,0,-cl.X) end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space)       then dir=dir+Vector3.yAxis end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir=dir-Vector3.yAxis end
            if dir~=Vector3.zero then dir=dir.Unit end
            local ccf = cheat.real_CFrame or hrp.CFrame
            local ncf = ccf
                + Vector3.new(dir.X,0,dir.Z)*(fly_speed_f*delta)
                + Vector3.yAxis*(dir.Y*fly_yspeed_f*delta)
            hrp.CFrame = ncf
            if cheat.real_CFrame then cheat.real_CFrame=ncf end
            if c ~= _fly_parts_char then _rebuild_fly_parts(c) end
            for _i=1,#_fly_parts do _fly_parts[_i].AssemblyLinearVelocity=Vector3.zero end
        end
    end))
end)()

;(function() -- sounds UI: IIFE so its locals get a fresh register frame
    local SndL = SoundCat:Section({ Name = "Custom Sounds", Side = 1 })
    local hitsound_options = {"never lose","rust","gamesense","fatalety","fahhhh","csgo kill","csgo headshot","minecraft bow","fortnite headshot","arsenal headshot","fallen headshot","mogged","moan","mommy asmr"}
    local hitsound_ids = {
        ["never lose"]        ="rbxassetid://6607204501",
        ["rust"]              ="rbxassetid://4764109000",
        ["gamesense"]         ="rbxassetid://4817809188",
        ["fatalety"]          ="rbxassetid://94204395881101",
        ["fahhhh"]            ="rbxassetid://134512042804789",
        ["csgo kill"]         ="rbxassetid://7269900245",
        ["csgo headshot"]     ="rbxassetid://6937353691",
        ["minecraft bow"]     ="rbxassetid://1053296915",
        ["fortnite headshot"] ="rbxassetid://2513174484",
        ["arsenal headshot"]  ="rbxassetid://8522515167",
        ["fallen headshot"]   ="rbxassetid://988593556",
        ["mogged"]            ="rbxassetid://130607335183129",
        ["moan"]              ="rbxassetid://7606020137",
        ["mommy asmr"]        ="rbxassetid://111500468013640",
    }
    local gunsound_options = {"minecraft bow","oof","fart","hee hee","this is sparta","godzilla","roger that"}
    local gunsound_ids = {
        ["minecraft bow"]  ="rbxassetid://3442683707",
        ["oof"]            ="rbxassetid://3060494212",
        ["fart"]           ="rbxassetid://3068648094",
        ["hee hee"]        ="rbxassetid://3048623108",
        ["this is sparta"] ="rbxassetid://130781067",
        ["godzilla"]       ="rbxassetid://130783046",
        ["roger that"]     ="rbxassetid://135308704",
    }
    local MOAN_ID = "rbxassetid://7606020137"
    local custom_hs_enabled=false; local custom_hs_id=hitsound_ids["never lose"]; local custom_hs_vol=1
    local custom_gs_enabled=false; local custom_gs_id=gunsound_ids["oof"];        local custom_gs_vol=1
    cheat._custom_gs_enabled=false; cheat._custom_gs_id=gunsound_ids["oof"]; cheat._custom_gs_vol=1

    SndL:Toggle({ Name="Custom Hit Sound",  Flag="snd_hs_on",   Callback=function(v) custom_hs_enabled=v end })
    SndL:Dropdown({ Name="Hit Sound",       Flag="snd_hs_pick", Options=hitsound_options, Callback=function(v) custom_hs_id=hitsound_ids[v] or custom_hs_id end })
    SndL:Slider({ Name="Hit Volume",        Flag="snd_hs_vol",  Min=1,Max=500,Increment=1, Default=100, Callback=function(v) custom_hs_vol=v/100 end })
    SndL:Button({ Name="Test Hit Sound",    Flag="snd_hs_test", Callback=function() local s=Instance.new("Sound");s.SoundId=custom_hs_id;s.Volume=custom_hs_vol;if custom_hs_id==MOAN_ID then s.TimePosition=2 end;s.Parent=game:GetService("SoundService");s:Play();if custom_hs_id==MOAN_ID then task.delay(0.9,function() if s and s.Parent then s:Stop() end end) end;game:GetService("Debris"):AddItem(s,5) end })
    SndL:Toggle({ Name="Custom Gun Sound",  Flag="snd_gs_on",   Callback=function(v) custom_gs_enabled=v; cheat._custom_gs_enabled=v end })
    SndL:Dropdown({ Name="Gun Sound",       Flag="snd_gs_pick", Options=gunsound_options, Callback=function(v) custom_gs_id=gunsound_ids[v] or custom_gs_id; cheat._custom_gs_id=custom_gs_id end })
    SndL:Slider({ Name="Gun Volume",        Flag="snd_gs_vol",  Min=1,Max=500,Increment=1, Default=100, Callback=function(v) custom_gs_vol=v/100; cheat._custom_gs_vol=custom_gs_vol end })
    SndL:Button({ Name="Test Gun Sound",    Flag="snd_gs_test", Callback=function() local s=Instance.new("Sound");s.SoundId=custom_gs_id;s.Volume=custom_gs_vol;s.Parent=game:GetService("SoundService");s:Play();game:GetService("Debris"):AddItem(s,5) end })

    local hitsound_detect = {["rbxassetid://4585382589"]=true,["rbxassetid://4585351098"]=true,["rbxassetid://4585382046"]=true,["rbxassetid://4585364605"]=true}
    local function apply_custom_hitsound(sound)
        if sound:IsA("Sound") and custom_hs_enabled and hitsound_detect[sound.SoundId] then
            sound.SoundId = custom_hs_id
            sound.Volume  = custom_hs_vol
            if custom_hs_id == MOAN_ID then
                sound.TimePosition = 2
                task.delay(0.9, function() if sound and sound.Parent then sound:Stop() end end)
            end
        end
    end
    local pg = Players.LocalPlayer:WaitForChild("PlayerGui", 10)
    Library:Connect(pg.ChildAdded, function(child)
        if child.Name=="MainGui" then
            child.ChildAdded:Connect(apply_custom_hitsound)
        end
    end)
    local existing_maingui = pg:FindFirstChild("MainGui")
    if existing_maingui then
        existing_maingui.ChildAdded:Connect(apply_custom_hitsound)
    end

    local gun_sound_names_set = {FireSound=true, FireFarSound=true, FireSoundSupressed=true}
    local function apply_custom_gunsound(inst)
        if not (inst:IsA("Sound") and gun_sound_names_set[inst.Name] and custom_gs_enabled) then return end
        if not (inst:IsDescendantOf(Camera) or (Players.LocalPlayer.Character and inst:IsDescendantOf(Players.LocalPlayer.Character))) then return end
        inst.SoundId = custom_gs_id
        inst.Volume  = custom_gs_vol
    end
    Library:Connect(Camera.DescendantAdded, apply_custom_gunsound)
    Library:Connect(Players.LocalPlayer.CharacterAdded, function(char)
        char.DescendantAdded:Connect(apply_custom_gunsound)
    end)
    local char = Players.LocalPlayer.Character
    if char then
        char.DescendantAdded:Connect(apply_custom_gunsound)
        for _, d in ipairs(char:GetDescendants()) do apply_custom_gunsound(d) end
    end
    for _, d in ipairs(Camera:GetDescendants()) do apply_custom_gunsound(d) end
end)()

;(function() -- detection UI: IIFE so its locals get a fresh register frame
    local DetL = DetectCat:Section({ Name = "Detection", Side = 1 })
    local mod_detector=false; local cheat_detector=false; local mod_alerted={}; local cheater_alerted={}

    DetL:Toggle({ Name="Mod Detector",    Flag="det_mod",   Callback=function(v) mod_detector=v; if v then Notify("Mod Detector enabled",3) end end })
    DetL:Toggle({ Name="Cheater Detector",Flag="det_cheat", Callback=function(v) cheat_detector=v; if v then Notify("Cheater Detector enabled",3) end end })

    task.spawn(function()
        while true do
            task.wait(3)
            pcall(function()
                for _,plr in ipairs(Players:GetPlayers()) do
                    if plr~=Players.LocalPlayer then
                        if cheat_detector and not cheater_alerted[plr.Name] then
                            local rsp = ReplicatedStorage:FindFirstChild("Players") and ReplicatedStorage.Players:FindFirstChild(plr.Name)
                            if rsp then
                                local st=rsp:FindFirstChild("Status"); local j=st and st:FindFirstChild("Journey"); local w=j and j:FindFirstChild("WipeStatistics")
                                if w then
                                    local d=w:GetAttribute("Deaths") or 1; if d==0 then d=1 end
                                    local k=w:GetAttribute("Kills") or 0; local kdr=math.floor(k/d*10)/10
                                    if k>=15 and kdr>=5 then cheater_alerted[plr.Name]=true; Notify("Suspected cheater: "..plr.Name.." KDR:"..kdr,10,Color3.fromRGB(255,100,0)) end
                                end
                            end
                        end
                        if mod_detector and plr.Character and not mod_alerted[plr.Name] then
                            local rsp = ReplicatedStorage:FindFirstChild("Players") and ReplicatedStorage.Players:FindFirstChild(plr.Name)
                            if rsp then
                                local st=rsp:FindFirstChild("Status")
                                if st and st:FindFirstChild("GameplayVariables") then
                                    local pl=st.GameplayVariables:GetAttribute("PremiumLevel")
                                    if pl and pl>=4 then mod_alerted[plr.Name]=true; Notify("Mod detected: "..plr.Name,10,Color3.fromRGB(255,50,50)) end
                                end
                            end
                        end
                    end
                end
            end)
        end
    end)
end)()


local _hl_last_size, _hl_last_font
cheat.utility.new_renderstepped(LPH_NO_VIRTUALIZE(function()
    if not cheat.hitlogs_enabled then
        for _, log in ipairs(cheat.hitlogs.active) do
            if log.drawing then log.drawing:Remove() end
            if log.bg then log.bg:Remove() end
            if log.line then log.line:Remove() end
        end
        cheat.hitlogs.active = {}
        cheat.hitlogs.pending = {}
        return
    end

    local current_time = os.clock()
    for i = #cheat.hitlogs.pending, 1, -1 do
        local pending = cheat.hitlogs.pending[i]
        local is_valid = false
        local is_resolved = false

        local current_hp = 0
        if pending.hum and pending.hum.Parent then
            current_hp = pending.hum.Parent:GetAttribute("Health") or pending.hum.Health
        else
            is_valid = true
            is_resolved = true
        end

        if not is_resolved and current_hp < pending.start_hp then
            is_valid = true
            is_resolved = true
        end

        if not is_resolved and current_time - pending.tick > (pending.window or 0.4) then
            is_valid = false
            is_resolved = true
        end

        if is_resolved then
            local str = string.format("%s hit %s on %dm", pending.name, pending.part, pending.dist)
            local log_color = is_valid and cheat.hitlogs_valid_color or cheat.hitlogs_invalid_color

            local bg = cheat.utility.new_drawing("Square", {
                Size = _Vector2new(0, 0), Position = _Vector2new(-300, cheat.hitlogs_y),
                Color = Color3.fromRGB(20, 20, 20), Filled = true, Transparency = 1,
                Visible = true, ZIndex = 98
            })
            local line = cheat.utility.new_drawing("Square", {
                Size = _Vector2new(3, 0), Position = _Vector2new(-300, cheat.hitlogs_y),
                Color = log_color, Filled = true, Transparency = 1,
                Visible = true, ZIndex = 99
            })
            local text = cheat.utility.new_drawing("Text", {
                Text = str, Size = cheat.hitlogs_size, Font = cheat.hitlogs_font,
                Center = false, Outline = true, Color = Color3.new(1, 1, 1),
                Position = _Vector2new(-300, cheat.hitlogs_y), Visible = true, ZIndex = 100
            })
            table.insert(cheat.hitlogs.active, 1, {
                drawing = text, bg = bg, line = line, str = str, spawn_tick = current_time,
                target_y = cheat.hitlogs_y, current_x = -300
            })
            table.remove(cheat.hitlogs.pending, i)
        end
    end

    local base_y = cheat.hitlogs_y
    for i = #cheat.hitlogs.active, 1, -1 do
        local log = cheat.hitlogs.active[i]
        local age = current_time - log.spawn_tick
        if age > 5 then
            if log.drawing then log.drawing:Remove() end
            if log.bg then log.bg:Remove() end
            if log.line then log.line:Remove() end
            table.remove(cheat.hitlogs.active, i)
        else
            if log.current_x < 20 then
                log.current_x = log.current_x + (20 - log.current_x) * 0.15
            end

            local text_bounds = log.drawing.TextBounds
            local box_height = text_bounds.Y + 8
            local box_width = text_bounds.X + 16

            log.target_y = base_y + ((i - 1) * (box_height + 4))
            local current_y = log.drawing.Position.Y
            local new_y = current_y + (log.target_y - current_y) * 0.2
            local alpha = 1
            if age > 4 then alpha = 1 - (age - 4) end

            log.drawing.Position = _Vector2new(log.current_x + 8, new_y + 4)
            log.drawing.Transparency = alpha
            if cheat.hitlogs_size ~= _hl_last_size then _hl_last_size=cheat.hitlogs_size; log.drawing.Size=cheat.hitlogs_size end
            if cheat.hitlogs_font ~= _hl_last_font then _hl_last_font=cheat.hitlogs_font; log.drawing.Font=cheat.hitlogs_font end

            log.bg.Position = _Vector2new(log.current_x, new_y)
            log.bg.Size = _Vector2new(box_width, box_height)
            log.bg.Transparency = alpha

            log.line.Position = _Vector2new(log.current_x, new_y)
            log.line.Size = _Vector2new(3, box_height)
            log.line.Transparency = alpha
        end
    end
end))

local random_part_timer = tick()
local available_random_parts = {"Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerArm", "RightLowerArm"}
local manip_fallback_parts = {"UpperTorso", "HumanoidRootPart", "RightUpperArm", "LeftUpperArm", "LowerTorso"}
local corner_shoot_params = RaycastParams.new()
manip_internal_rparams[corner_shoot_params] = true
corner_shoot_params.FilterType = Enum.RaycastFilterType.Exclude
corner_shoot_params.CollisionGroup = "WeaponRay"
corner_shoot_params.IgnoreWater = true
local corner_shoot_filter = {nil, nil, nil}
local _cached_dirs    = nil
local _cached_dir_cf  = nil
local _cached_to_dir  = nil
local _cached_nocollision = workspace:FindFirstChild("NoCollision")

cheat.utility.new_heartbeat(LPH_JIT_MAX(function(delta)
    if silent_aim.random_part and tick() - random_part_timer > (1 / 50) then
        random_part_timer = tick()
        silent_aim.part = available_random_parts[math.random(1, #available_random_parts)]
    end

    -- Only scan for a target when something actually consumes one. When idle
    -- (aim/triggerbot/tpkill/packet-shoot/inv-viewer/crosshair-status all off and
    -- AA isn't facing a target) this skips a full per-frame players+NPC scan with a
    -- WorldToViewportPoint per candidate — the biggest idle-CPU cost in the loop.
    local need_target = silent_aim.enabled
        or coincide.ragebot
        or silent_aim.triggerbot
        or silent_aim.corner_shoot
        or packetautoshoot
        or tpkill_enabled
        or silent_aim.crosshair_status
        or silent_aim.indicator
        or silent_aim.target_line
        or Library.Flags.inv_on
        or (aa_enabled and (aa_mode == "Reverse" or aa_mode == "Random"))
    if not need_target then
        silent_aim.target_part      = nil
        silent_aim.is_npc           = false
        silent_aim.isvisible        = false
        silent_aim.manipulated      = false
        silent_aim.manipulated_origin = nil
        return
    end

    -- resolve pending fire claims against real HP drops (invalid feedback / backoff)
    manip_check_fire_result()

    local indtxt = ""
    silent_aim.target_part, silent_aim.is_npc = get_closest_target(silent_aim.fov, silent_aim.fov_size, silent_aim.part, silent_aim.target_npc, silent_aim.target_heli)
    -- velocity lead refresh: only when the target changes or every 0.15s
    if silent_aim.target_part ~= manip_last_vel_target or tick() - manip_last_vel_t > 0.15 then
        manip_last_vel_target = silent_aim.target_part
        manip_last_vel_t = tick()
        silent_aim.aim_vel = manip_get_root_velocity(silent_aim.target_part and silent_aim.target_part.Parent)
    end

    silent_aim.manipulated = false
    local old_origin = silent_aim.manipulated_origin
    local old_hop = silent_aim.manip_hop
    silent_aim.manipulated_origin = nil
    silent_aim.manip_hop = nil
    if silent_aim.target_part then
        local tp_active = tpkill_enabled
        if silent_aim.corner_shoot and not tp_active then
            local hitpart = silent_aim.target_part
            local camera = workspace.CurrentCamera
            if camera then
                local base_pos = camera.CFrame.Position
                local target_pos = hitpart.Position
                local char_model = hitpart.Parent
                table.clear(manip_candidates)
                manip_refresh_pen_power()
                manip_pen_checks = 0
                table.clear(corner_shoot_filter)
                if LocalPlayer.Character then corner_shoot_filter[#corner_shoot_filter + 1] = LocalPlayer.Character end
                corner_shoot_filter[#corner_shoot_filter + 1] = camera
                _cached_nocollision = _cached_nocollision or workspace:FindFirstChild("NoCollision")
                if _cached_nocollision then corner_shoot_filter[#corner_shoot_filter + 1] = _cached_nocollision end
                corner_shoot_params.FilterDescendantsInstances = corner_shoot_filter

                local function has_clear_los(origin, dest_part, model)
                    local los_dir = dest_part.Position - origin
                    local res = workspace:Raycast(origin, los_dir, corner_shoot_params)
                    if not res then return true end
                    if res.Instance and res.Instance:IsDescendantOf(model) then return true end
                    -- first blocker penetrable? then the WHOLE line must survive the
                    -- multi-layer feasibility walk (second walls included), not just
                    -- a single-layer check
                    if manip_pen_power > 0 and los_dir.Magnitude > 0 then
                        if not manip_can_shoot_through(res, los_dir.Unit, manip_pen_power) then return false end
                        return manip_shot_feasible(origin, dest_part.Position, model)
                    end
                    return false
                end

                local function pick_best_part(origin, current_part, model)
                    local best_part, best_margin = current_part, -1
                    local cands = { hitpart }
                    for _, fb_name in ipairs(manip_fallback_parts) do
                        if fb_name ~= hitpart.Name then
                            local fb = model and model:FindFirstChild(fb_name)
                            if fb and fb:IsA("BasePart") then cands[#cands + 1] = fb end
                        end
                    end
                    for _, part in ipairs(cands) do
                        if part and part:IsA("BasePart") and has_clear_los(origin, part, model) then
                            local m = manip_pen_remaining(base_pos, part.Position, model)
                            if m >= 0 and (part.Name == "Torso" or part.Name == "UpperTorso" or part.Name == "LowerTorso" or part.Name == "HumanoidRootPart") then
                                m = m + math.max(manip_pen_power, 1) * 0.05
                            end
                            if m > best_margin then
                                best_part, best_margin = part, m
                            end
                        end
                    end
                    return best_part
                end

                if has_clear_los(base_pos, hitpart, char_model) then
                    silent_aim.isvisible = true
                else
                    silent_aim.isvisible = false
                    local found_origin, found_hop = nil, nil
                    local resolved_part = hitpart
                    local max_dist = math.max(1, silent_aim.corner_shoot_dist or 10)

                    -- Verify cached origin every frame (2-3 fast raycasts; never fire through fresh cover)
                    if old_origin and old_hop then
                        -- deep (2-hop) origin: base->hop and hop->origin must both stay clear
                        local h1 = old_hop - base_pos
                        local h2 = old_origin - old_hop
                        if h1.Magnitude > 0.05 and h1.Magnitude <= max_dist + 0.1
                            and h2.Magnitude > 0.05 and h2.Magnitude <= max_dist + 0.1
                            and (target_pos - old_origin).Magnitude < 600
                            and not workspace:Raycast(base_pos, h1, corner_shoot_params)
                            and not workspace:Raycast(old_hop, h2, corner_shoot_params) then
                            if has_clear_los(old_origin, hitpart, char_model) then
                                found_origin, found_hop = old_origin, old_hop
                            else
                                for _, fb_name in ipairs(manip_fallback_parts) do
                                    local fb = char_model and char_model:FindFirstChild(fb_name)
                                    if fb and fb:IsA("BasePart") and has_clear_los(old_origin, fb, char_model) then
                                        found_origin, found_hop = old_origin, old_hop
                                        resolved_part = fb
                                        break
                                    end
                                end
                            end
                        end
                    elseif old_origin then
                        local offset = old_origin - base_pos
                        local omag = offset.Magnitude
                        if omag > 0.05 and omag <= max_dist + 0.1 and (target_pos - old_origin).Magnitude < 600 then
                            local cam_res = workspace:Raycast(base_pos, offset, corner_shoot_params)
                            local cam_clear = not cam_res
                                or (manip_pen_power > 0
                                    and manip_can_shoot_through(cam_res, offset.Unit, manip_pen_power))
                            if cam_clear then
                                if has_clear_los(old_origin, hitpart, char_model) then
                                    found_origin = old_origin
                                else
                                    for _, fb_name in ipairs(manip_fallback_parts) do
                                        local fb = char_model and char_model:FindFirstChild(fb_name)
                                        if fb and fb:IsA("BasePart") and has_clear_los(old_origin, fb, char_model) then
                                            found_origin = old_origin
                                            resolved_part = fb
                                            break
                                        end
                                    end
                                end
                            end
                        end
                    end

                    if not found_origin and tick() >= manip_scan_next then
                        -- full rescan is expensive; throttle to 10 Hz and skip entirely while
                        -- the camera and target haven't moved since the last failed scan
                        local scan_sig = base_pos.X..","..base_pos.Y..","..base_pos.Z.."|"..target_pos.X..","..target_pos.Y..","..target_pos.Z
                        if manip_last_scan_failed and scan_sig == manip_last_scan_sig then
                            -- nothing moved since the last failed scan: zero raycasts this frame
                        else
                        manip_scan_next = tick() + 0.1
                        -- Build ~26-direction 3D corner-peek sphere, re-sorted when camera or target shifts >5 deg
                        local cam_cf = camera.CFrame
                        local to_target_dir = (target_pos - base_pos).Unit
                        if not _cached_dirs or not _cached_dir_cf or not _cached_to_dir
                            or coincide.ug_manip_dirty
                            or math.abs(_cached_dir_cf.RightVector:Dot(cam_cf.RightVector)) < 0.996
                            or _cached_to_dir:Dot(to_target_dir) < 0.996 then
                            coincide.ug_manip_dirty = false
                            local right = cam_cf.RightVector
                            local up    = cam_cf.UpVector
                            local fwd   = to_target_dir
                            _cached_dirs = {
                                right, -right, up, -up,
                                (right + up).Unit,  (-right + up).Unit,
                                (right - up).Unit,  (-right - up).Unit,
                                (right + fwd * 0.65).Unit, (-right + fwd * 0.65).Unit,
                                (right - fwd * 0.35).Unit, (-right - fwd * 0.35).Unit,
                                (up + fwd * 0.65).Unit,    (-up + fwd * 0.5).Unit,
                                (right + up * 0.6 + fwd * 0.5).Unit,  (-right + up * 0.6 + fwd * 0.5).Unit,
                                (right - up * 0.4 + fwd * 0.5).Unit,  (-right - up * 0.4 + fwd * 0.5).Unit,
                                (right * 0.4 + fwd * 0.9).Unit,       (-right * 0.4 + fwd * 0.9).Unit,
                                (up * 0.45 + fwd * 0.85).Unit,        (right * 0.7 + up * 0.7 + fwd * 0.35).Unit,
                                -- lateral-heavy set: slides along wall faces where thick cover blocks the direct line
                                (right * 1.4 + up * 0.35).Unit,       (-right * 1.4 + up * 0.35).Unit,
                                (right * 1.4 - up * 0.35).Unit,       (-right * 1.4 - up * 0.35).Unit,
                            }
                            if coincide.ug_manip then
                                local down = -up
                                table.insert(_cached_dirs, (right * 0.6 + down * 0.8).Unit)
                                table.insert(_cached_dirs, (-right * 0.6 + down * 0.8).Unit)
                                table.insert(_cached_dirs, (down + fwd * 0.5).Unit)
                                table.insert(_cached_dirs, (down * 0.9 + right * 0.3).Unit)
                                table.insert(_cached_dirs, (down * 0.9 - right * 0.3).Unit)
                            end
                            table.sort(_cached_dirs, function(a, b)
                                return a:Dot(to_target_dir) > b:Dot(to_target_dir)
                            end)
                            _cached_dir_cf = cam_cf
                            _cached_to_dir = to_target_dir
                        end

                        local raw_dirs = _cached_dirs
                        local n_dirs = #raw_dirs
                        local scan_steps = {}
                        local step_list = { 0.5, 1.0, 1.75, 2.5, 3.5, 5.0, 7.0, 9.0, max_dist }
                        for _, sd in ipairs(step_list) do
                            if sd <= max_dist then
                                scan_steps[#scan_steps + 1] = sd
                            end
                        end
                        if scan_steps[#scan_steps] ~= max_dist then
                            scan_steps[#scan_steps + 1] = max_dist
                        end

                        local function scan_part(dest_part, steps_to_use)
                            for _, d in ipairs(steps_to_use) do
                                for _di = 1, n_dirs do
                                    local dir    = raw_dirs[_di]
                                    local offset = dir * d
                                    local origin = base_pos + offset
                                    local cam_res = workspace:Raycast(base_pos, offset, corner_shoot_params)
                                    -- straight path from camera must be clear, or penetrable with Manip Autowall
                                    local cam_clear = not cam_res
                                        or (manip_pen_power > 0
                                            and manip_can_shoot_through(cam_res, dir, manip_pen_power))
                                    if cam_clear then
                                        local los_ok = has_clear_los(origin, dest_part, char_model)
                                        if not los_ok and #manip_candidates < 10 then
                                            manip_candidates[#manip_candidates + 1] = origin
                                        end
                                        if los_ok then
                                            local buf_d = math.min(d + 0.75, max_dist)
                                            if buf_d > d then
                                                local buf_offset = dir * buf_d
                                                local buf_origin = base_pos + buf_offset
                                                local buf_res = workspace:Raycast(base_pos, buf_offset, corner_shoot_params)
                                                local buf_clear = not buf_res
                                                    or (manip_pen_power > 0
                                                        and manip_can_shoot_through(buf_res, dir, manip_pen_power))
                                                if buf_clear and has_clear_los(buf_origin, dest_part, char_model) then
                                                    return buf_origin
                                                end
                                            end
                                            return origin
                                        end
                                    end
                                end
                            end
                            return nil
                        end

                        found_origin = scan_part(hitpart, scan_steps)
                        if not found_origin and char_model then
                            local fb_steps = { math.min(2.5, max_dist), math.min(6.0, max_dist), math.min(9.5, max_dist), max_dist }
                            for _, fb_name in ipairs(manip_fallback_parts) do
                                if fb_name ~= hitpart.Name then
                                    local fb = char_model:FindFirstChild(fb_name)
                                    if fb and fb:IsA("BasePart") then
                                        local fb_origin = scan_part(fb, fb_steps)
                                        if fb_origin then
                                            found_origin = fb_origin
                                            resolved_part = fb
                                            break
                                        end
                                    end
                                end
                            end
                        end

                        -- Deep (2-hop) manipulation: chain a second offset from a reachable
                        -- first-hop point to peek around cover thicker than a single offset
                        -- can clear. Throttled; result persists through the verify path.
                        if not found_origin and #manip_candidates > 0 and tick() >= manip_deep_next then
                            manip_deep_next = tick() + 0.25
                            local deep_steps = { 1.0, 2.0, 3.5, 5.0 }
                            local deep_dirs = math.min(n_dirs, 14)
                            for ci = 1, math.min(#manip_candidates, 6) do
                                local hop = manip_candidates[ci]
                                local done = false
                                for _, d in ipairs(deep_steps) do
                                    for _di = 1, deep_dirs do
                                        local dir = raw_dirs[_di]
                                        local off = dir * d
                                        local hop_res = workspace:Raycast(hop, off, corner_shoot_params)
                                        local hop_clear = not hop_res
                                            or (manip_pen_power > 0 and manip_can_shoot_through(hop_res, dir, manip_pen_power))
                                        if hop_clear then
                                            local p2 = hop + off
                                            if has_clear_los(p2, hitpart, char_model) then
                                                found_origin, found_hop = p2, hop
                                                done = true
                                            else
                                                for _, fb_name in ipairs(manip_fallback_parts) do
                                                    local fb = char_model and char_model:FindFirstChild(fb_name)
                                                    if fb and fb:IsA("BasePart") and has_clear_los(p2, fb, char_model) then
                                                        found_origin, found_hop, resolved_part = p2, hop, fb
                                                        done = true
                                                        break
                                                    end
                                                end
                                            end
                                        end
                                        if done then break end
                                    end
                                    if done then break end
                                end
                                if done then break end
                            end
                        end
                        if found_origin then
                            resolved_part = pick_best_part(found_origin, resolved_part, char_model)
                        end
                        manip_last_scan_sig = scan_sig
                        manip_last_scan_failed = (found_origin == nil)
                        end
                    end

                    if found_origin then
                        silent_aim.manipulated = true
                        silent_aim.manipulated_origin = found_origin
                        silent_aim.manip_hop = found_hop
                        silent_aim.target_part = resolved_part
                        -- keep shooting only through cover the REAL server trajectory can pen;
                        -- re-validated at 5 Hz or whenever the origin changes
                        if old_origin ~= found_origin or tick() >= manip_feas_next then
                            manip_feas_next = tick() + 0.2
                            resolved_part = pick_best_part(found_origin, resolved_part, char_model)
                            silent_aim.target_part = resolved_part
                            silent_aim.manip_shot_ok = manip_shot_feasible(base_pos, resolved_part.Position, char_model)
                        end
                    else
                        silent_aim.manipulated_origin = nil
                        silent_aim.manip_hop = nil
                        silent_aim.manip_shot_ok = nil
                    end
                end
            end
        else
            silent_aim.isvisible = cheat.utility.is_visible(Camera.CFrame, silent_aim.target_part.Parent, silent_aim.target_part) or false
        end
    else
        silent_aim.isvisible = false
    end


    if silent_aim.crosshair_status then
        if silent_aim.target_part then
            local _tag = silent_aim.manipulated and " (manipulated)" or (silent_aim.is_npc and " (ai)" or "")
            silent_aim.indicator_text = silent_aim.target_part.Parent.Name.._tag
        else
            silent_aim.indicator_text = ""
        end
    end

    if packetautoshoot then
        cheat.shoot_weapon_packet(silent_aim.isvisible, shootspeed, packetpred, packetscan, packetthruscan)
    end

    local triggerable = silent_aim.isvisible
    if silent_aim.triggerbot_manipulation and silent_aim.manipulated_origin ~= nil and silent_aim.manip_shot_ok ~= false then
        triggerable = true
    end
    if silent_aim.triggerbot and not triggerable then
        local alt_part, alt_npc = get_closest_target(silent_aim.fov, silent_aim.fov_size, silent_aim.part, silent_aim.target_npc, silent_aim.target_heli, true, silent_aim.triggerbot_manipulation, silent_aim.manipulated_origin)
        if alt_part then
            silent_aim.target_part = alt_part
            silent_aim.is_npc = alt_npc
            triggerable = true
        end
    end

    local tp_tbot = tpkill_enabled and tpkill_autotbot
    if (silent_aim.triggerbot or tp_tbot) and silent_aim.target_part and triggerable then
        if not silent_aim._trigger_held then
            silent_aim._trigger_held = true
            if mouse1press then mouse1press() end
        end
    else
        if silent_aim._trigger_held then
            silent_aim._trigger_held = false
            if mouse1release then mouse1release() end
        end
    end
end))


Window:OnUnload(function()
	pcall(RunService.UnbindFromRenderStep, RunService, "CrazyChamsRS")
	pcall(RunService.UnbindFromRenderStep, RunService, "AADesyncRestore")
	pcall(RunService.UnbindFromRenderStep, RunService, "TPKillAutoLook")
	pcall(RunService.UnbindFromRenderStep, RunService, "UGResolverRS")
	pcall(function() if cheat.EspLibrary and cheat.EspLibrary.__loaded then cheat.EspLibrary.unload() end end)
	pcall(function() if cheat.EspLibrary and cheat.EspLibrary.container then cheat.EspLibrary.container:Destroy() end end)
	pcall(function() if cheat.tpk_gui then cheat.tpk_gui:Destroy() end end)
	pcall(function() if cheat.inv_gui then cheat.inv_gui:Destroy() end end)
	pcall(function() if coincide.target_hud_gui then coincide.target_hud_gui:Destroy() end end)
	pcall(function()
		for _, g in pairs(coincide.dropped_world) do if g then g:Destroy() end end
		table.clear(coincide.dropped_world)
	end)
	pcall(function()
		local c = Players.LocalPlayer.Character
		local w = c and c:FindFirstChild("Waist", true)
		if w and w:IsA("Motor6D") and w:GetAttribute("VantaWaistC0") then
			w.C0 = w:GetAttribute("VantaWaistC0")
		end
	end)
	pcall(function() if fake_platform then fake_platform:Destroy() end end)
	pcall(function() if cheat.utility and cheat.utility.unload then cheat.utility.unload() end end)
end)

pcall(function() cheat.EspLibrary.load() end)
Window:Notify("vanta.wtf loaded.", 4)

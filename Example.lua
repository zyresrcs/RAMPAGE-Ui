-- RAMPAGEUILIBRARY example: demonstrates every element and API.
-- Set LIBRARY_URL to the raw link of RAMPAGEUILIBRARYv3_1.lua.

-- Library loader
local LIBRARY_URL = "https://raw.githubusercontent.com/zyresrcs/RAMPAGEUilibrary/refs/heads/main/RAMPAGEUILIBRARYv3_1.lua"

local okGet, source = pcall(game.HttpGet, game, LIBRARY_URL)
assert(okGet and type(source) == "string" and #source > 1000, "[Example] Could not download the library: " .. tostring(source) .. "\nCheck LIBRARY_URL")
local compiled, compileError = loadstring(source)
assert(compiled, "[Example] Library compile error: " .. tostring(compileError) .. "\n(First characters received: " .. string.sub(source, 1, 60) .. ")")
local Library = compiled()
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

-- Window and watermark
local Window = Library:CreateWindow({
	Name = "RAMPAGE",
	Title = "RAMPAGE",
	Icon = "zap",
	Cursor = true,
	CursorStyle = "Arrow",
	Theme = "Default",
	ToggleKey = Enum.KeyCode.RightShift,
	Size = UDim2.fromOffset(700, 420),
	Resizable = true,
	ConfigFolder = "RAMPAGEUILIBRARY",
})

local Watermark
if typeof(Library.CreateWatermark) == "function" then
	Watermark = Library:CreateWatermark({ Text = "RAMPAGE", Icon = "zap", Draggable = true })
else
	warn("[Example] Library.CreateWatermark is missing in the loaded version; watermark disabled.")
	Watermark = { SetText = function() end, SetVisible = function() end, Destroy = function() end }
end

-- Settings tab
local Settings = Window:AddTab("Settings", { Icon = "settings" })

local Audio = Settings:AddPage("Audio", { Columns = 2 })
local sounds = Audio:AddSection("Audio", { Column = 1, Icon = "volume-2" })
sounds:AddSegmented({
	Name = "Weapon Sounds",
	Options = { "All", "Self", "None" },
	Default = "All",
	Flag = "weapon_sounds",
	Tooltip = "Choose whose weapon sounds you hear",
	Callback = function(value)
		print("Weapon sounds:", value)
	end,
})
sounds:AddToggle({ Name = "Hit Sounds", Icon = "music", Default = true, Flag = "hit_sounds", Keybind = Enum.KeyCode.H })
sounds:AddToggle({ Name = "Kill Sounds", Default = true, Flag = "kill_sounds" })
sounds:AddToggle({ Name = "Ambient Sounds", Default = true, Flag = "ambient_sounds" })
sounds:AddToggle({ Name = "Menu Music", Default = true, Flag = "menu_music" })
sounds:AddSlider({ Name = "Volume", Min = 0, Max = 100, Default = 50, Increment = 5, Suffix = "%", Flag = "volume" })
sounds:AddDropdown({
	Name = "Hit Sound Preset",
	Options = { "Default", "Bell", "Pop", "Click", "Bubble", "Metal", "Coin", "Laser" },
	Default = "Default",
	Search = true,
	Flag = "hit_preset",
})

local rays = Audio:AddSection("Ray", { Column = 2, Icon = "crosshair" })
rays:AddToggle({ Name = "Neon Rays", Default = true, Flag = "neon_rays" })
rays:AddSegmented({ Name = "Ray Style", Options = { "New", "Old" }, Default = "New", Flag = "ray_style" })
rays:AddSegmented({ Name = "Ray Duration", Options = { "Short", "Long" }, Default = "Short", Flag = "ray_duration" })
rays:AddSegmented({ Name = "Ray Visibility", Options = { "All", "Self", "None" }, Default = "All", Flag = "ray_visibility" })
rays:AddColorPicker({
	Name = "Ray Color",
	Default = Color3.fromRGB(0, 255, 200),
	Flag = "ray_color",
	Callback = function(color)
		print("Ray color:", color)
	end,
})

local Interface = Settings:AddPage("Interface")
local hud = Interface:AddSection("HUD", { Collapsible = true, Icon = "monitor" })
hud:AddToggle({ Name = "Show HUD", Default = true, Flag = "show_hud" })
hud:AddToggle({ Name = "Show Crosshair", Default = true, Flag = "show_crosshair" })
hud:AddSlider({ Name = "HUD Scale", Min = 0.5, Max = 2, Default = 1, Increment = 0.05, Flag = "hud_scale" })
hud:AddTextBox({ Name = "Crosshair Text", Default = "+", Placeholder = "Symbol", Flag = "crosshair_text" })

local extras = Interface:AddSection("Extras", { Collapsible = true, Collapsed = true })
extras:AddToggle({
	Name = "Show Watermark",
	Default = true,
	Callback = function(state)
		Watermark:SetVisible(state)
	end,
})
extras:AddToggle({ Name = "Compact Mode", Default = false })

-- Components tab
local Components = Window:AddTab("Components", { Icon = "layout-grid" })

local Inputs = Components:AddPage("Inputs", { Columns = 2 })
local toggles = Inputs:AddSection("Toggles & Sliders", { Column = 1 })
toggles:AddToggle({ Name = "Master Switch", Default = false, Tooltip = "Hover tooltips work on every element" })
toggles:AddSlider({ Name = "Whole Number", Min = 0, Max = 10, Default = 3 })
toggles:AddSlider({ Name = "Decimal", Min = 0, Max = 1, Default = 0.25, Increment = 0.01 })
toggles:AddSlider({ Name = "Field Of View", Min = 40, Max = 120, Default = 70, Suffix = " deg", Flag = "fov" })
local downloadBar = toggles:AddProgressBar({ Name = "Download", Default = 35 })
toggles:AddButton({
	Name = "Action Button",
	Text = "Run",
	Callback = function()
		task.spawn(function()
			for i = 0, 100, 5 do
				downloadBar:Set(i)
				task.wait(0.03)
			end
		end)
		Library:Notify({ Title = "Button", Content = "The button was pressed.", Type = "info" })
	end,
})

local text = Inputs:AddSection("Text Input", { Column = 2 })
text:AddTextBox({ Name = "Username", Placeholder = "Type here", Flag = "username" })
text:AddTextBox({ Name = "Amount", Numeric = true, Min = 0, Max = 999, Default = 10, Flag = "amount" })
text:AddTextBox({
	Name = "Search",
	Placeholder = "Press Enter",
	ClearOnFocus = true,
	Callback = function(value, enterPressed)
		if enterPressed then
			print("Searching for:", value)
		end
	end,
})

local keys = Inputs:AddSection("Keybinds", { Column = 2 })
keys:AddKeybind({
	Name = "Press Mode",
	Default = Enum.KeyCode.R,
	Mode = "Press",
	Callback = function()
		print("Pressed")
	end,
})
keys:AddKeybind({
	Name = "Hold Mode",
	Default = Enum.KeyCode.F,
	Mode = "Hold",
	Callback = function(held)
		print("Held:", held)
	end,
})
keys:AddKeybind({
	Name = "Toggle Mode",
	Default = Enum.KeyCode.G,
	Mode = "Toggle",
	Flag = "toggle_key",
	Callback = function(active)
		print("Active:", active)
	end,
	OnChanged = function(newKey)
		print("Keybind changed to:", newKey)
	end,
})
keys:AddKeybind({ Name = "Mouse Bind", Default = Enum.UserInputType.MouseButton2, Mode = "Press" })

local Choices = Components:AddPage("Choices", { Columns = 2 })
local drops = Choices:AddSection("Dropdowns", { Column = 1 })
drops:AddDropdown({
	Name = "Target Part",
	Options = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" },
	Default = "Head",
	Flag = "target_part",
	Callback = function(value)
		print("Target:", value)
	end,
})
drops:AddDropdown({
	Name = "Hitboxes (multi)",
	Options = { "Head", "Torso", "Arms", "Legs", "Feet" },
	Default = { "Head", "Torso" },
	Multi = true,
	Flag = "hitboxes",
	Callback = function(list)
		print("Hitboxes:", table.concat(list, ", "))
	end,
})
drops:AddDropdown({
	Name = "Players (search)",
	Options = (function()
		local names = {}
		for _, player in ipairs(Players:GetPlayers()) do
			table.insert(names, player.Name)
		end
		return names
	end)(),
	Search = true,
	MaxVisible = 5,
})
drops:AddSegmented({ Name = "Mode", Options = { "Easy", "Normal", "Hard" }, Default = "Normal", Flag = "mode" })

local lists = Choices:AddSection("Lists", { Column = 2 })
lists:AddList({
	Name = "Weapons",
	Items = { "Pistol", "Rifle", "Shotgun", "Sniper", "SMG", "Knife", "Grenade", "Rocket" },
	Default = "Rifle",
	Height = 90,
	Flag = "weapon",
	Callback = function(value)
		print("Weapon:", value)
	end,
})
lists:AddList({
	Name = "Enabled Maps (multi)",
	Items = { "Arena", "Docks", "Factory", "Rooftop", "Desert", "Temple" },
	Default = { "Arena", "Docks" },
	Multi = true,
	Height = 90,
	Flag = "maps",
})

local Display = Components:AddPage("Display", { Columns = 2 })
local info = Display:AddSection("Information", { Column = 1 })
info:AddLabel("A simple dim label line.")
info:AddDivider()
info:AddParagraph({
	Title = "Paragraph",
	Content = "Wrapped text that supports <b>rich text</b>, <font color=\"#22a046\">colors</font> and multiple lines.",
})
info:AddDivider("Image")
info:AddImage({ Image = "rbxassetid://6031094678", Height = 70 })
local statusLabel = info:AddLabel("Status: waiting...")

local live = Display:AddSection("Live Data", { Column = 2 })
local pingGraph = live:AddGraph({ Name = "Ping", Height = 100, MaxPoints = 40, Suffix = " ms" })
local loadBar = live:AddProgressBar({ Name = "Load", Default = 0 })
local fpsGraph = live:AddGraph({ Name = "FPS", Height = 80, MaxPoints = 30, Min = 0, Max = 120 })

-- 3D view tab
local Preview = Window:AddTab("3D View", { Icon = "box" })
local PreviewPage = Preview:AddPage("Preview", { Columns = 2 })
local viewSection = PreviewPage:AddSection("Model", { Column = 1 })
local controls = PreviewPage:AddSection("Controls", { Column = 2 })

local function buildDummy()
	local model = Instance.new("Model")
	local function part(name, size, position, color)
		local item = Instance.new("Part")
		item.Name = name
		item.Size = size
		item.Position = position
		item.Color = color
		item.Material = Enum.Material.SmoothPlastic
		item.Anchored = true
		item.Parent = model
	end
	local body = Color3.fromRGB(35, 40, 45)
	local glow = Color3.fromRGB(0, 230, 190)
	part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), body)
	part("Core", Vector3.new(0.6, 0.6, 0.1), Vector3.new(0, 3.2, -0.55), glow)
	part("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), body)
	part("Visor", Vector3.new(1, 0.25, 0.1), Vector3.new(0, 4.65, -0.65), glow)
	part("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), body)
	part("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), body)
	part("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), body)
	part("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), body)
	return model
end

local viewer = viewSection:AddViewport({ Height = 230, Model = buildDummy(), Spin = true, SpinSpeed = 30, FieldOfView = 45 })

controls:AddToggle({
	Name = "Auto Spin",
	Default = true,
	Callback = function(state)
		viewer:SetSpin(state)
	end,
})
controls:AddSlider({
	Name = "Spin Speed",
	Min = 0,
	Max = 180,
	Default = 30,
	Increment = 5,
	Callback = function(value)
		viewer:SetSpinSpeed(value)
	end,
})
controls:AddSlider({
	Name = "Field Of View",
	Min = 20,
	Max = 90,
	Default = 45,
	Callback = function(value)
		viewer:SetFieldOfView(value)
	end,
})
controls:AddDivider("Load Model")
controls:AddButton({
	Name = "Demo Dummy",
	Text = "Load",
	Callback = function()
		viewer:SetModel(buildDummy())
	end,
})
controls:AddButton({
	Name = "My Character",
	Text = "Load",
	Callback = function()
		if not viewer:LoadPlayer(Players.LocalPlayer) then
			Library:Notify({ Title = "3D View", Content = "Your character is not loaded yet.", Type = "warning" })
		end
	end,
})
controls:AddTextBox({ Name = "User Id", Numeric = true, Default = 1, Flag = "viewer_userid" })
controls:AddButton({
	Name = "Load By User Id",
	Text = "Load",
	Callback = function()
		local userId = Window.Flags.viewer_userid:Get()
		task.spawn(function()
			if not viewer:LoadUserId(userId) then
				Library:Notify({ Title = "3D View", Content = "Could not build that avatar here.", Type = "error" })
			end
		end)
	end,
})
controls:AddButton({
	Name = "Clear Viewport",
	Text = "Clear",
	Callback = function()
		viewer:Clear()
	end,
})
controls:AddParagraph({
	Title = "Tips",
	Content = "Drag to rotate the model.\nUse the mouse wheel to zoom.",
})

-- Alerts tab
local Alerts = Window:AddTab("Alerts", { Icon = "bell" })
local alerts = Alerts:AddSection("Notifications")
alerts:AddButton({
	Name = "Info",
	Text = "Show",
	Callback = function()
		Library:Notify({ Title = "Information", Content = "Something worth knowing happened.", Type = "info" })
	end,
})
alerts:AddButton({
	Name = "Success",
	Text = "Show",
	Callback = function()
		Library:Notify({ Title = "Success", Content = "The operation completed.", Type = "success" })
	end,
})
alerts:AddButton({
	Name = "Warning",
	Text = "Show",
	Callback = function()
		Library:Notify({ Title = "Warning", Content = "Check your settings before continuing.", Type = "warning", Duration = 6 })
	end,
})
alerts:AddButton({
	Name = "Error",
	Text = "Show",
	Callback = function()
		Library:Notify({ Title = "Error", Content = "Something went wrong.", Type = "error" })
	end,
})

local dialogs = Alerts:AddSection("Dialogs")
dialogs:AddButton({
	Name = "Confirm Dialog",
	Text = "Open",
	Callback = function()
		Library:Dialog({
			Title = "Reset settings?",
			Content = "This will restore every option to its default value.",
			Buttons = {
				{ Text = "Cancel" },
				{
					Text = "Reset",
					Callback = function()
						Library:Notify({ Title = "Reset", Content = "Settings were reset.", Type = "success" })
					end,
				},
			},
		})
	end,
})

-- Control tab
local Control = Window:AddTab("Control", { Icon = "sliders-horizontal" })
local winPage = Control:AddPage("Window", { Columns = 2 })

local winSec = winPage:AddSection("Window", { Column = 1 })
winSec:AddTextBox({
	Name = "Window Title",
	Placeholder = "New title",
	Callback = function(value, enterPressed)
		if enterPressed and value ~= "" then
			Window:SetTitle(value)
		end
	end,
})
winSec:AddTextBox({
	Name = "Watermark Text",
	Placeholder = "New text",
	Callback = function(value, enterPressed)
		if enterPressed and value ~= "" then
			Watermark:SetText(value)
		end
	end,
})
winSec:AddButton({
	Name = "Go To Components",
	Text = "Select",
	Callback = function()
		Window:SelectTab("Components")
	end,
})
winSec:AddButton({
	Name = "Hide Window (2s)",
	Text = "Hide",
	Callback = function()
		Window:SetVisible(false)
		task.delay(2, function()
			Window:SetVisible(true)
		end)
	end,
})

local cfgSec = winPage:AddSection("Config API", { Column = 1 })
cfgSec:AddButton({
	Name = "Save Config 'demo'",
	Text = "Save",
	Callback = function()
		Window:SaveConfig("demo")
		Library:Notify({ Title = "Config", Content = "Saved 'demo'.", Type = "success" })
	end,
})
cfgSec:AddButton({
	Name = "Load Config 'demo'",
	Text = "Load",
	Callback = function()
		Window:LoadConfig("demo")
		Library:Notify({ Title = "Config", Content = "Loaded 'demo'.", Type = "info" })
	end,
})
cfgSec:AddButton({
	Name = "List Configs",
	Text = "Print",
	Callback = function()
		local list = Window:ListConfigs()
		Library:Notify({
			Title = "Configs",
			Content = (#list > 0) and table.concat(list, ", ") or "No saved configs.",
			Type = "info",
		})
	end,
})
cfgSec:AddButton({
	Name = "Delete Config 'demo'",
	Text = "Delete",
	Callback = function()
		Window:DeleteConfig("demo")
		Library:Notify({ Title = "Config", Content = "Deleted 'demo'.", Type = "warning" })
	end,
})
cfgSec:AddButton({
	Name = "GetConfig -> ApplyConfig",
	Text = "Run",
	Callback = function()
		local snapshot = Window:GetConfig()
		Window:ApplyConfig(snapshot)
		Library:Notify({ Title = "Config", Content = "Snapshot re-applied.", Type = "success" })
	end,
})

local elemSec = winPage:AddSection("Element methods", { Column = 2 })
local demoToggle = elemSec:AddToggle({ Name = "Demo Toggle", Default = false })
local demoSlider = elemSec:AddSlider({ Name = "Demo Slider", Min = 0, Max = 100, Default = 10, Increment = 1 })
local demoBox = elemSec:AddTextBox({ Name = "Demo TextBox", Default = "hello" })
elemSec:AddButton({
	Name = "Set values",
	Text = "Set",
	Callback = function()
		demoToggle:Set(true)
		demoSlider:Set(75)
		demoBox:Set("changed")
	end,
})
elemSec:AddButton({
	Name = "Read values (Get)",
	Text = "Get",
	Callback = function()
		Library:Notify({
			Title = "Get()",
			Content = string.format("toggle=%s slider=%s box=%s", tostring(demoToggle:Get()), tostring(demoSlider:Get()), tostring(demoBox:Get())),
			Type = "info",
		})
	end,
})
elemSec:AddButton({
	Name = "Hide/Show slider",
	Text = "Toggle",
	Callback = function()
		demoSlider:SetVisible(not demoSlider.Visible)
	end,
})
elemSec:AddButton({
	Name = "Destroy demo textbox",
	Text = "Destroy",
	Callback = function()
		demoBox:Destroy()
	end,
})

local dangerSec = winPage:AddSection("Danger zone", { Column = 2, Collapsible = true, Collapsed = true })
dangerSec:AddButton({
	Name = "Unload Library",
	Text = "Unload",
	Callback = function()
		Library:Dialog({
			Title = "Unload?",
			Content = "This destroys every window, notification, dialog and watermark.",
			Buttons = {
				{ Text = "Cancel" },
				{
					Text = "Unload",
					Callback = function()
						Library:Unload()
					end,
				},
			},
		})
	end,
})

-- Child windows tab
local Panels = Window:AddTab("Panels", { Icon = "app-window" })
local childSection = Panels:AddSection("Child Windows", { Icon = "layers" })

childSection:AddChildWindow({
	Name = "Radar", Icon = "radar", Title = "RADAR", WindowIcon = "radar", Follow = true,
	Size = UDim2.fromOffset(320, 230),
	Build = function(child)
		local tab = child:AddTab("Radar", { Icon = "radar" })
		local sec = tab:AddSection("Radar", { Icon = "crosshair" })
		sec:AddToggle({ Name = "Show enemies", Default = true })
		sec:AddSlider({ Name = "Range", Min = 50, Max = 500, Default = 200, Suffix = " st" })
	end,
})
childSection:AddChildWindow({
	Name = "Stats (stays when menu hides)", Icon = "activity", Title = "STATS", Follow = false,
	Size = UDim2.fromOffset(300, 200),
	Build = function(child)
		local tab = child:AddTab("Stats", { Icon = "activity" })
		local sec = tab:AddSection("Info", { Icon = "info" })
		sec:AddLabel("This window stays visible while the menu is hidden")
	end,
})

local panelCount = 0
childSection:AddButton({
	Name = "New Panel", Text = "Create", Icon = "plus",
	Callback = function()
		panelCount += 1
		local child = Window:CreateChild({ Title = "PANEL " .. panelCount, Size = UDim2.fromOffset(300, 200), FollowParent = true })
		local tab = child:AddTab("Panel", { Icon = "layout-dashboard" })
		local sec = tab:AddSection("Options", { Icon = "sliders-horizontal" })
		sec:AddToggle({ Name = "Follow Menu", Default = true, Callback = function(v) child:SetFollowParent(v) end })
		sec:AddButton({ Name = "Close Panel", Text = "Destroy", Callback = function() child:Destroy() end })
	end,
})

-- Theme and config tabs
Window:AddThemeTab("Theme")

Window:BindKey(Enum.KeyCode.F6, function()
	Library:Notify({ Title = "Hotkey", Content = "F6 pressed", Type = "info" })
end)

Window:AddConfigTab("Config")

Library:Notify({ Title = "RAMPAGE", Content = "Interface loaded. Press RightShift to hide it.", Type = "success" })

-- Live data
task.spawn(function()
	local t = 0
	while Window.Gui.Parent do
		t += 0.2
		pingGraph:Push(60 + math.sin(t) * 20 + math.random(-5, 5))
		fpsGraph:Push(60 + math.cos(t / 2) * 25 + math.random(-4, 4))
		loadBar:Set((math.sin(t / 2) + 1) / 2 * 100)
		statusLabel:Set("Status: running (" .. string.format("%.1f", t) .. "s)")
		task.wait(0.2)
	end
end)

-- Watermark FPS / ping
task.spawn(function()
	local frames, last = 0, os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		frames += 1
	end)
	while Window.Gui.Parent do
		task.wait(1)
		local now = os.clock()
		local fps = math.floor(frames / (now - last) + 0.5)
		frames, last = 0, now
		local ping = 0
		pcall(function()
			ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
		end)
		Watermark:SetText(string.format("RAMPAGE | %d fps | %d ms", fps, ping))
	end
	conn:Disconnect()
end)

--- made by : l8z4
--- [zyresrcs.github.io/procard/](https://zyresrcs.github.io/procard/)
--- https://discord.gg/cs7Jhuqaxd

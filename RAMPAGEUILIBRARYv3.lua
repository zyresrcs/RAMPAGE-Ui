--[[
	RAMPAGEUILIBRARY
	Dark translucent UI library for Roblox (Luau).

	Hierarchy:
		Library -> Window -> Tab -> Page (sub-tab) -> Section -> Elements

	Quick start:
		local Library = loadstring(game:HttpGet("URL_RAW"))()
		local Window  = Library:CreateWindow({ Name = "RAMPAGE", Title = "RAMPAGE", Theme = "Default" })
		local Tab     = Window:AddTab("Settings", { Icon = "rbxassetid://0" })
		local Page    = Tab:AddPage("Audio", { Columns = 2 })
		local Section = Page:AddSection("Ray", { Column = 1, Collapsible = true })

	Library:
		CreateWindow(opts)        opts: Name, Title, Size, ToggleKey, Theme (name or table), Resizable, ConfigFolder
		Notify(opts)              opts: Title, Content, Duration, Type ("info"|"success"|"warning"|"error")
		Dialog(opts)              opts: Title, Content, Buttons = { { Text, Callback } }
		CreateWatermark(opts)     opts: Text -> { SetText, SetVisible, Destroy }
		Unload()                  Destroys every window, notification, dialog and watermark
		Themes / Theme            Preset table (Default, Crimson, Ocean, Violet, Amber) / the active theme table

	Window: AddTab, AddConfigTab, SelectTab, SetTitle, SetVisible, Destroy,
	        GetConfig, ApplyConfig, SaveConfig, LoadConfig, DeleteConfig, ListConfigs
	Tab:    AddPage(name, { Columns }), AddSection(title, opts)   (shortcut that uses a default "MAIN" page)
	Page:   AddSection(title, { Column, Collapsible, Collapsed })

	Elements (created from a Section). Every element accepts: Name, Flag (config key), Tooltip, Callback.
		AddLabel(text)                 AddParagraph({ Title, Content })     AddDivider(text)
		AddToggle({ Default })         AddSegmented({ Options, Default })   AddSlider({ Min, Max, Default, Increment, Suffix })
		AddButton({ Text })            AddKeybind({ Default, Mode, OnChanged })
		AddDropdown({ Options, Default, Multi, Search, MaxVisible })        AddList({ Items, Default, Multi, Height })
		AddTextBox({ Default, Placeholder, Numeric, Min, Max, ClearOnFocus })
		AddColorPicker({ Default })    AddProgressBar({ Min, Max, Default, Text })
		AddImage({ Image, Height })    AddViewport({ Height, Model, Spin, SpinSpeed, FieldOfView })
		AddGraph({ Height, MaxPoints, Min, Max, Suffix })
	All elements return an object with :Set / :Get (where relevant), :SetVisible(bool) and :Destroy().

	What is new in 3.0:
		- Icons: any `Icon = "..."` option accepts a Lucide name ("settings"), "lucide:settings", an rbxassetid or a number.
		  Works on tabs, sections, every element row, the window title and notifications/dialogs/watermark.
		  Lucide is fetched lazily with HttpGet (Library.IconPackUrl); set Library.IconProvider or Library.Icons to use your own.
		- Animations: window open/close (fade + scale), sliding tab indicator, page transitions, animated collapsible sections,
		  popup pop-in, hover/press feedback, toast slide + collapse, dialog pop, watermark fade.
		- Custom menu cursor: CreateWindow({ Cursor = true, CursorStyle = "Arrow" | "Dot" }). Window:SetCursor(bool).
		- Watermark: draggable (Draggable = false to lock), Icon, Position, SetIcon, GetPosition/SetPosition, animated show/hide.

	What is new in 3.1:
		- Window:AddThemeTab(name): pickers for every UI color (live recolor), presets and window opacity. Library:SetThemeColor / ApplyTheme.
		- Child windows: Window:CreateChild(opts) / Section:AddChildWindow({ Name, Build(child), Follow }). FollowParent = hides with the parent,
		  otherwise it stays visible while the parent is hidden. Window:SetFollowParent(bool), Window:OnVisible(fn).
		- Mouse stays free in first person / shift-lock while a window is open (CreateWindow({ UnlockMouse = false }) to disable).
		- Mouse wheel over the UI no longer zooms the game camera.
		- Windows have a minimum size (MinSize option) that also grows to fit the tabs, and shrink to fit small screens.
		- Toggles accept Keybind = Enum.KeyCode.X (rebindable inline). Window:SetToggleKey, Window:BindKey; Config tab has a "Menu Key" keybind.
		- Watermark drag fixed (dedicated drag handle).

	What is new in 3.1.3:
		- Theme engine rewrite: color properties remember which theme key they came from and are compared with a tolerance,
		  so two keys with the same color never get mixed up and picker (HSV) colors keep updating.
		- Selected / OnSelected are editable theme keys. Library:SetOpacity() applies to every window, child windows included.
		- Theme pickers stay in sync across windows; Reset also restores the opacity.

	What is new in 3.2.0:
		- Section:AddTree({ Name, Height, RowHeight, Indent, OnClick, OnRightClick, OnToggle }): tree view element. The owner passes a flat node list
		  with :SetNodes({ { Id, Text, Depth, HasChildren, Expanded, Selected, Primary, Muted, Bold } }); :Reveal(id) scrolls a node into view.
		- Library:ContextMenu({ Title, Position, Items }): themed right-click menu with sub menus, separators, headers, icons, danger and disabled items.
		  Library:CloseContextMenu(), Library:PointInContextMenu(position).
		- Library:Dialog accepts Input = { Default, Placeholder } (a text box; button callbacks receive the text). Library:Prompt(opts) wraps it.

	Notes:
		- Elements with a Flag are stored in Window.Flags[flag] and saved/loaded by the config system.
		- Keybind modes: "Press" -> Callback(), "Hold" -> Callback(held), "Toggle" -> Callback(active).
		- Config files use writefile/readfile when the executor provides them; otherwise configs live in memory
		  for the current session.
]]

-- ARCHITECTURE OVERVIEW
-- Every UI object is built through the new() helper and parented under a ScreenGui (one ScreenGui per window).
-- Classes (Library, Window, Tab, Page, Section) are plain tables with __index pointing to themselves; objects are
-- created with setmetatable({}, Class). Element state lives in closures (upvalues) inside each Add* function, never
-- in the Instances. Every user callback goes through safe() (pcall) so a faulty callback cannot break the UI.
-- Services
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local HttpService      = game:GetService("HttpService")

-- Library: global state.
--   Windows : every live window (parents and children); used by the theme, cursor/guard and Unload logic
--   Extras  : open dialogs, watermarks, the notification host and the in-memory config store
local Library = { Windows = {}, Extras = { Dialogs = {}, Watermarks = {}, Memory = {} }, Version = "3.2.0" }
Library.__index = Library

-- Icon system (see "Icons" below). Library.Icons lets you register your own names:
--   Library.Icons["my-icon"] = "rbxassetid://123"  or  { Image = "rbxassetid://123", RectSize = Vector2.new(48,48), RectOffset = Vector2.new(0,0) }
Library.Icons = {}
Library.IconPackUrl = "https://raw.githubusercontent.com/Footagesus/Icons/main/Main.lua" -- Lucide pack (loaded lazily, needs HttpGet)
Library.IconProvider = nil -- optional: function(name) -> string | { Image, RectSize, RectOffset }
Library.IconAliases = {
	["circle-check"] = { "check-circle" }, ["check-circle"] = { "circle-check" },
	["triangle-alert"] = { "alert-triangle" }, ["alert-triangle"] = { "triangle-alert" },
	["circle-x"] = { "x-circle" }, ["x-circle"] = { "circle-x" },
	["mouse-pointer-2"] = { "mouse-pointer" },
}

-- Theme presets. CreateWindow({ Theme = "Crimson" }) copies a preset into the active Theme table.
Library.Themes = {
	Default = {
		Background = Color3.fromRGB(18, 20, 22), Row = Color3.fromRGB(28, 31, 34), RowAlt = Color3.fromRGB(36, 40, 44),
		Stroke = Color3.fromRGB(70, 75, 80), Text = Color3.fromRGB(235, 235, 235), TextDim = Color3.fromRGB(140, 145, 150),
		Accent = Color3.fromRGB(34, 160, 70), Off = Color3.fromRGB(45, 48, 52),
		Selected = Color3.fromRGB(255, 255, 255), OnSelected = Color3.fromRGB(0, 0, 0),
	},
	Crimson = {
		Background = Color3.fromRGB(20, 16, 17), Row = Color3.fromRGB(32, 26, 28), RowAlt = Color3.fromRGB(44, 34, 37),
		Stroke = Color3.fromRGB(90, 65, 70), Text = Color3.fromRGB(240, 235, 236), TextDim = Color3.fromRGB(155, 140, 143),
		Accent = Color3.fromRGB(200, 40, 60), Off = Color3.fromRGB(52, 40, 43),
		Selected = Color3.fromRGB(255, 255, 255), OnSelected = Color3.fromRGB(0, 0, 0),
	},
	Ocean = {
		Background = Color3.fromRGB(14, 19, 26), Row = Color3.fromRGB(22, 30, 40), RowAlt = Color3.fromRGB(30, 42, 56),
		Stroke = Color3.fromRGB(60, 80, 100), Text = Color3.fromRGB(230, 238, 245), TextDim = Color3.fromRGB(130, 148, 165),
		Accent = Color3.fromRGB(40, 140, 230), Off = Color3.fromRGB(36, 48, 62),
		Selected = Color3.fromRGB(255, 255, 255), OnSelected = Color3.fromRGB(0, 0, 0),
	},
	Violet = {
		Background = Color3.fromRGB(19, 16, 26), Row = Color3.fromRGB(30, 25, 42), RowAlt = Color3.fromRGB(41, 34, 58),
		Stroke = Color3.fromRGB(80, 68, 105), Text = Color3.fromRGB(238, 234, 246), TextDim = Color3.fromRGB(148, 140, 165),
		Accent = Color3.fromRGB(140, 90, 230), Off = Color3.fromRGB(46, 40, 62),
		Selected = Color3.fromRGB(255, 255, 255), OnSelected = Color3.fromRGB(0, 0, 0),
	},
	Amber = {
		Background = Color3.fromRGB(22, 19, 14), Row = Color3.fromRGB(34, 30, 22), RowAlt = Color3.fromRGB(46, 40, 28),
		Stroke = Color3.fromRGB(95, 82, 55), Text = Color3.fromRGB(242, 238, 228), TextDim = Color3.fromRGB(158, 150, 130),
		Accent = Color3.fromRGB(235, 160, 30), Off = Color3.fromRGB(52, 46, 34),
		Selected = Color3.fromRGB(255, 255, 255), OnSelected = Color3.fromRGB(0, 0, 0),
	},
}

-- Active theme (shared by every element). Reset to Default, then a preset/table is layered on top.
-- Theme: the single shared table every element reads when it is built. Live recoloring (Library:SetThemeColor)
-- rewrites the colors of already-built instances afterwards.
local Theme = { Font = Enum.Font.GothamBold }
-- applyTheme: resets Theme to the Default preset, then layers a preset (name or table) on top. Only used when a main window is created.
local function applyTheme(preset)
	for key, value in pairs(Library.Themes.Default) do
		Theme[key] = value
	end
	if typeof(preset) == "string" then
		preset = Library.Themes[preset]
	end
	if typeof(preset) == "table" then
		for key, value in pairs(preset) do
			Theme[key] = value
		end
	end
end
applyTheme()
Library.Theme = Theme

-- ====================================================================
-- Helpers
-- ====================================================================

-- Editable theme keys (order = priority when two colors coincide).
Library.ThemeKeys = { "Accent", "Background", "Row", "RowAlt", "Stroke", "Text", "TextDim", "Off", "Selected", "OnSelected" }
Library.Opacity = 85 -- window background opacity % shared by ALL windows (children included)

-- Color properties remember which theme key they came from (avoids mixups if two keys become equal).
local themeTags = setmetatable({}, { __mode = "k" })
local TAG_PROPS = {
	BackgroundColor3 = true, TextColor3 = true, PlaceholderColor3 = true, ImageColor3 = true, Color = true,
	ScrollBarImageColor3 = true,
}

-- Tolerant color equality.
local function sameColor(a, b)
	return typeof(a) == "Color3" and typeof(b) == "Color3"
		and math.abs(a.R - b.R) < 0.0015 and math.abs(a.G - b.G) < 0.0015 and math.abs(a.B - b.B) < 0.0015
end

-- Creates an Instance, applies the property table, then parents it last.
-- new(): creates an Instance, assigns every property, then parents it LAST (avoids re-layout/replication on each property).
-- Special key NoTheme = true marks fixed-color parts that the live theme recolor must skip.
-- Color properties created from a theme color are also tagged (themeTags) with the theme key they came from.
local function new(class, props, parent)
	local inst = Instance.new(class)
	local noTheme = false
	for property, value in pairs(props or {}) do
		if property == "NoTheme" then
			-- Fixed-color parts (picker gradient, knobs, user color swatches) are skipped by the live theme recolor.
			noTheme = true
			inst:SetAttribute("RampageNoTheme", true)
		else
			inst[property] = value
		end
	end
	-- Tagging pass: for each color property whose value equals a theme color, remember the key.
	-- flushTheme() uses this tag to resolve ambiguity when two theme keys end up with the same color.
	if not noTheme then
		for property, value in pairs(props or {}) do
			if TAG_PROPS[property] and typeof(value) == "Color3" then
				for _, key in ipairs(Library.ThemeKeys) do
					if sameColor(Theme[key], value) then
						local tags = themeTags[inst]
						if not tags then
							tags = {}
							themeTags[inst] = tags
						end
						tags[property] = key
						break
					end
				end
			end
		end
	end
	if class == "ScreenGui" then
		-- IgnoreGuiInset alone is not honored everywhere (CoreGui/gethui); ScreenInsets = None is.
		pcall(function()
			inst.ScreenInsets = Enum.ScreenInsets.None
		end)
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

-- colorTweens: instance -> property -> running color tween, so a live theme change can retarget it.
local colorTweens = setmetatable({}, { __mode = "k" })
local function trackTween(inst, props, t)
	for property, value in pairs(props) do
		if typeof(value) == "Color3" then
			local list = colorTweens[inst]
			if not list then
				list = {}
				colorTweens[inst] = list
			end
			local record = { tween = t, goal = value, props = props }
			list[property] = record
			t.Completed:Once(function()
				if list[property] == record then
					list[property] = nil
					if next(list) == nil and colorTweens[inst] == list then
						colorTweens[inst] = nil
					end
				end
			end)
		end
	end
end

-- Short Quad-out tween (default 0.15s).
local function tween(inst, props, duration)
	local t = TweenService:Create(
		inst,
		TweenInfo.new(duration or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		props
	)
	trackTween(inst, props, t)
	t:Play()
	return t
end

-- corner / stroke / padding: tiny factories that attach a UICorner / UIStroke / UIPadding to `inst` and return the new object.
local function corner(inst, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, inst)
end

local function stroke(inst, color, transparency)
	return new("UIStroke", {
		Color = color or Theme.Stroke,
		Transparency = transparency or 0.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, inst)
end

local function padding(inst, left, right, top, bottom)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, left or 0), PaddingRight = UDim.new(0, right or 0),
		PaddingTop = UDim.new(0, top or 0), PaddingBottom = UDim.new(0, bottom or 0),
	}, inst)
end

-- Calls a user callback inside pcall so an error in user code never breaks the UI.
local function safe(callback, ...)
	if typeof(callback) == "function" then
		local ok, err = pcall(callback, ...)
		if not ok then
			warn("[RAMPAGEUILIBRARY] Callback error: " .. tostring(err))
		end
	end
end

-- gethui() if available, otherwise PlayerGui, otherwise CoreGui.
local function getGuiParent()
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and hui then
		return hui
	end
	local player = Players.LocalPlayer
	return player and player:WaitForChild("PlayerGui") or game:GetService("CoreGui")
end

-- True when a screen position is inside a GuiObject.
local function inside(guiObject, position)
	if not guiObject or not guiObject.Parent then
		return false
	end
	local p, s = guiObject.AbsolutePosition, guiObject.AbsoluteSize
	return position.X >= p.X and position.X <= p.X + s.X and position.Y >= p.Y and position.Y <= p.Y + s.Y
end

local GuiService = game:GetService("GuiService")
-- guiOffsets: weak cache (ScreenGui -> Vector2) of the offset between raw mouse coordinates and the ScreenGui origin.
-- Some containers (gethui/CoreGui) keep the top inset, which would shift every mouse-based calculation.
local guiOffsets = setmetatable({}, { __mode = "k" })

-- Offset between the raw screen and a ScreenGui's origin (non-zero when the gui still respects the top inset).
local function guiOffset(gui)
	local known = gui and guiOffsets[gui]
	if known then
		return known
	end
	local camera = workspace.CurrentCamera
	if not gui or not gui.Parent or not camera then
		return Vector2.zero
	end
	local diff = camera.ViewportSize - gui.AbsoluteSize
	return Vector2.new((diff.X > 0 and diff.X < 100) and diff.X or 0, (diff.Y > 0 and diff.Y < 100) and diff.Y or 0)
end

-- Mouse position in the coordinate space of `gui` (use this with AbsolutePosition/AbsoluteSize math).
local function mouseIn(gui)
	return UserInputService:GetMouseLocation() - guiOffset(gui)
end

-- Called while the pointer is known (by the engine) to be over `object`: learns the real offset of its ScreenGui.
local function calibrate(object)
	local gui = object and object:FindFirstAncestorOfClass("ScreenGui")
	if not gui then
		return
	end
	local raw = UserInputService:GetMouseLocation()
	local inset = (GuiService:GetGuiInset()).Y
	local p, size = object.AbsolutePosition, object.AbsoluteSize
	local function hits(offsetY)
		local y = raw.Y - offsetY
		return y >= p.Y and y <= p.Y + size.Y
	end
	local plain, shifted = hits(0), hits(inset)
	local base = guiOffset(gui)
	if plain and not shifted then
		guiOffsets[gui] = Vector2.new(base.X, 0)
	elseif shifted and not plain then
		guiOffsets[gui] = Vector2.new(base.X, inset)
	end
end

-- isPointerDown / isPointerMove: treat Touch like the mouse so every drag interaction also works on mobile.
local function isPointerDown(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isPointerMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- Tween with a custom easing style/direction (default Quint-out, smoother than Quad for movement).
local function tweenEx(inst, props, duration, style, direction)
	local t = TweenService:Create(
		inst,
		TweenInfo.new(duration or 0.25, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out),
		props
	)
	trackTween(inst, props, t)
	t:Play()
	return t
end

-- Press feedback: the button shrinks slightly while held.
local function pressable(button, amount)
	local scale = new("UIScale", { Scale = 1 }, button)
	amount = amount or 0.94
	button.MouseButton1Down:Connect(function()
		tweenEx(scale, { Scale = amount }, 0.08, Enum.EasingStyle.Quad)
	end)
	local function release()
		tweenEx(scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	return scale
end

-- ====================================================================
-- Icons (Lucide or any image)
-- ====================================================================
-- iconCache   : name -> resolved info (false = lookup failed, so it is never retried)
-- iconLoading : lock so concurrent callers wait for ONE HttpGet of the Lucide pack
-- remotePack  : the loaded pack table, or false when loading failed
local iconCache, iconLoading, remotePack = {}, false, nil

-- toImageInfo: normalizes numbers / strings / tables into { Image, RectSize, RectOffset } (spritesheet icons need the rect fields).
local function toImageInfo(value)
	if typeof(value) == "number" then
		return { Image = "rbxassetid://" .. value }
	elseif typeof(value) == "string" then
		if tonumber(value) then
			return { Image = "rbxassetid://" .. value }
		end
		return { Image = value }
	elseif typeof(value) == "table" then
		local image = value.Image or value.Url or value.URL or value.Id or value.id or value[1]
		if typeof(image) == "number" then
			image = "rbxassetid://" .. image
		end
		if typeof(image) ~= "string" then
			return nil
		end
		return {
			Image = image,
			RectSize = value.RectSize or value.ImageRectSize or value.Size,
			RectOffset = value.RectOffset or value.ImageRectOffset or value.ImageRectPosition or value.Position,
		}
	end
	return nil
end

-- Looks the name up in: Library.Icons -> Library.IconProvider -> the remote Lucide pack. Yields (HttpGet).
local function lookupIcon(name)
	if Library.Icons[name] then
		return toImageInfo(Library.Icons[name])
	end
	if typeof(Library.IconProvider) == "function" then
		local ok, result = pcall(Library.IconProvider, name)
		local info = ok and toImageInfo(result)
		if info then
			return info
		end
	end
	if remotePack == nil then
		if iconLoading then
			while iconLoading do
				task.wait()
			end
		else
			iconLoading = true
			local ok, pack = pcall(function()
				return loadstring(game:HttpGet(Library.IconPackUrl))()
			end)
			remotePack = (ok and pack) or false
			iconLoading = false
		end
	end
	if remotePack then
		for _, method in ipairs({ "GetAsset", "Icon", "GetIcon", "Get" }) do
			local fn = typeof(remotePack) == "table" and remotePack[method]
			if typeof(fn) == "function" then
				for _, withSelf in ipairs({ false, true }) do
					local ok, result = pcall(function()
						if withSelf then
							return fn(remotePack, name)
						end
						return fn(name)
					end)
					local info = ok and toImageInfo(result)
					if info then
						return info
					end
				end
			end
		end
	end
	return nil
end

-- resolveIcon: strips a "lucide:" prefix, checks the cache, treats numbers / rbxasset / http values as direct images,
-- otherwise looks the name up (then its aliases). Results, including failures, are cached.
local function resolveIcon(raw)
	if raw == nil or raw == "" then
		return nil
	end
	local key = string.lower(tostring(raw))
	key = string.gsub(key, "^lucide[:%-]", "")
	if iconCache[key] ~= nil then
		return iconCache[key] or nil
	end
	local info
	if typeof(raw) == "number" or tonumber(key) or string.find(key, "rbxasset", 1, true) or string.find(key, "http", 1, true) then
		info = toImageInfo(typeof(raw) == "string" and raw or tostring(raw))
	else
		info = lookupIcon(key)
		if not info then
			for _, alias in ipairs(Library.IconAliases[key] or {}) do
				info = lookupIcon(alias)
				if info then
					break
				end
			end
		end
	end
	iconCache[key] = info or false
	return info
end

-- applyIconInfo: writes Image and, for spritesheet icons, ImageRectSize / ImageRectOffset.
local function applyIconInfo(label, info)
	label.Image = info.Image
	if info.RectSize then
		label.ImageRectSize = info.RectSize
		label.ImageRectOffset = info.RectOffset or Vector2.zero
	end
end

-- Creates an ImageLabel and fills it in the background. onLoaded(ok) runs when the icon is ready (or failed).
local function icon(parent, name, props, onLoaded)
	props = props or {}
	props.BackgroundTransparency = 1
	props.Size = props.Size or UDim2.fromOffset(14, 14)
	local label = new("ImageLabel", props, parent)
	if name == nil or name == "" then
		return label
	end
	-- Deferred so callbacks never run before the caller has stored the returned label.
	task.defer(function()
		local info = resolveIcon(name)
		if info and label.Parent then
			applyIconInfo(label, info)
		end
		if onLoaded then
			onLoaded(info ~= nil)
		end
	end)
	return label
end

-- Public: Library:ApplyIcon(imageLabel, "settings") -> fills any ImageLabel with a Lucide/asset icon.
function Library:ApplyIcon(imageLabel, name, onLoaded)
	task.defer(function()
		local info = resolveIcon(name)
		if info and imageLabel.Parent then
			applyIconInfo(imageLabel, info)
		end
		if onLoaded then
			onLoaded(info ~= nil)
		end
	end)
end

-- Base row shared by most elements: dark background, border, hover glow and a left-aligned uppercase name.
-- nameWidth = fraction of the row reserved for the name (default 0.5). iconName = optional Lucide/asset icon.
local function baseRow(parent, name, nameWidth, iconName)
	local row = new("Frame", {
		Size = UDim2.new(1, -8, 0, 24), BackgroundColor3 = Theme.Row, BackgroundTransparency = 0.25, BorderSizePixel = 0,
	}, parent)
	local border = stroke(row, Theme.Stroke, 0.7)
	local x = 8
	if iconName and iconName ~= "" then
		icon(row, iconName, {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(13, 13),
			ImageColor3 = Theme.TextDim,
		})
		x = 26
	end
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, x, 0, 0), Size = UDim2.new(nameWidth or 0.5, -(x - 8), 1, 0),
		Font = Theme.Font, Text = string.upper(name or ""), TextSize = 11, TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	row.MouseEnter:Connect(function()
		calibrate(row)
		tween(row, { BackgroundTransparency = 0.1 }, 0.15)
		tween(border, { Transparency = 0.4 }, 0.15)
	end)
	row.MouseLeave:Connect(function()
		tween(row, { BackgroundTransparency = 0.25 }, 0.2)
		tween(border, { Transparency = 0.7 }, 0.2)
	end)
	return row
end

-- Places a popup under (or above, if there is no room) an anchor GuiObject, inside the ScreenGui.
-- Everything is computed relative to the ScreenGui's own origin so it stays correct whatever the inset/scale.
local function placePopup(window, popup, anchor, width, height, alignRight)
	local gui = window.Gui
	local origin = gui.AbsolutePosition
	local screen = gui.AbsoluteSize
	if screen.X < 50 or screen.Y < 50 then
		local camera = workspace.CurrentCamera
		screen = camera and camera.ViewportSize or Vector2.new(1280, 720)
	end
	local pos, size = anchor.AbsolutePosition - origin, anchor.AbsoluteSize
	local x = alignRight and (pos.X + size.X - width) or pos.X
	x = math.clamp(x, 4, math.max(screen.X - width - 4, 4))
	local y = pos.Y + size.Y + 2
	if y + height > screen.Y - 4 then
		y = pos.Y - height - 2
	end
	y = math.clamp(y, 4, math.max(screen.Y - height - 4, 4))
	popup.AnchorPoint = Vector2.zero
	popup.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
	popup.Size = UDim2.fromOffset(width, height)
end

-- ====================================================================
-- Class tables (methods are filled in below)
-- ====================================================================
-- Class tables are declared up front so every method below can be attached with function Class:Method().
local Section = {}
Section.__index = Section
local Page = {}
Page.__index = Page
local Tab = {}
Tab.__index = Tab
local Window = {}
Window.__index = Window

-- Registers the shared behaviour of an element: Flag storage, tooltip, :SetVisible and :Destroy.
local function register(section, api, row, opts)
	local window = section.Window
	opts = opts or {}
	api.Row = row
	api.Visible = true
	function api:SetVisible(visible)
		api.Visible = visible and true or false
		row.Visible = api.Visible
	end
	function api:Destroy()
		if api._cleanup then
			api._cleanup()
		end
		if opts.Flag and window.Flags[opts.Flag] == api then
			window.Flags[opts.Flag] = nil
		end
		row:Destroy()
	end
	if opts.Flag then
		window.Flags[opts.Flag] = api
	end
	if opts.Tooltip then
		window:_tooltip(row, opts.Tooltip)
	end
	return api
end

-- ====================================================================
-- Input guard + custom menu cursor + live theme
-- ====================================================================
-- While a window/dialog is open the guard (1) keeps the mouse free even in first person / shift-lock,
-- (2) swallows the mouse wheel over the UI so the game camera does not zoom, (3) draws a custom cursor.
local ContextActionService = game:GetService("ContextActionService")
-- Cursor: state of the custom menu cursor (ScreenGui and its parts, shown flag, the previous MouseIconEnabled value, connections to clean up).
local Cursor = { Gui = nil, Holder = nil, Shown = false, PrevIcon = nil, Style = "Arrow", Connections = {} }
-- Guard: state of the input guard (render-step binding, wheel / right-click sink, camera-drag flag, connections).
local Guard = { Running = false, SinkBound = false, CameraDrag = false, Connections = {} }
local GUARD_STEP, SINK_ACTION = "RAMPAGEUILIBRARY_Guard", "RAMPAGEUILIBRARY_WheelSink"

-- buildCursor: lazily creates the cursor ScreenGui once. It holds a Lucide arrow (preferred) and a ring+dot fallback; Cursor:_style picks one.
local function buildCursor()
	if Cursor.Gui and Cursor.Gui.Parent then
		return
	end
	local gui = new("ScreenGui", {
		Name = "RAMPAGEUILIBRARY_Cursor", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	local holder = new("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, gui)
	local ring = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Visible = false,
	}, holder)
	corner(ring, 10)
	local ringStroke = new("UIStroke", { Color = Theme.Accent, Thickness = 1.5, Transparency = 0.15 }, ring)
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = Theme.Text, BorderSizePixel = 0,
	}, ring)
	corner(dot, 3)
	-- Lucide's pointer tip sits near the top-left of the image, so the anchor puts the tip on the real mouse position.
	local arrow = icon(holder, "mouse-pointer-2", {
		AnchorPoint = Vector2.new(0.17, 0.17), Size = UDim2.fromOffset(22, 22), ImageColor3 = Theme.Text, Visible = false,
		ZIndex = 2,
	}, function(ok)
		Cursor.ArrowOk = ok
		Cursor:_style()
	end)
	local arrowScale = new("UIScale", { Scale = 1 }, arrow)
	Cursor.Gui, Cursor.Holder, Cursor.Ring, Cursor.RingStroke, Cursor.Dot, Cursor.Arrow, Cursor.ArrowScale =
		gui, holder, ring, ringStroke, dot, arrow, arrowScale
end

-- _style: shows the arrow when the Lucide icon loaded and Style is "Arrow", otherwise the ring; re-applies the current theme colors.
function Cursor:_style()
	if not self.Gui then
		return
	end
	local useArrow = self.Style == "Arrow" and self.ArrowOk == true
	self.Arrow.Visible = useArrow
	self.Ring.Visible = not useArrow
	self.Arrow.ImageColor3 = Theme.Text
	self.RingStroke.Color = Theme.Accent
	self.Dot.BackgroundColor3 = Theme.Text
end

-- A window counts as active when it is open and (for children) its parent is open too.
local function windowActive(window)
	if not window.Open then
		return false
	end
	local parent = window.ParentWindow
	return parent == nil or windowActive(parent)
end

-- wantsGuard: true while any active window wants the mouse kept free (or a dialog is open).
local function wantsGuard()
	for _, window in ipairs(Library.Windows) do
		if windowActive(window) and window.UnlockMouse then
			return true
		end
	end
	return #Library.Extras.Dialogs > 0 and Library.Extras.GuardWanted == true
end

-- wantsCursor: true while any active window (or dialog) wants the custom cursor drawn.
local function wantsCursor()
	for _, window in ipairs(Library.Windows) do
		if windowActive(window) and window.CursorEnabled then
			return true
		end
	end
	return #Library.Extras.Dialogs > 0 and Library.Extras.CursorWanted == true
end

-- pointerOverUI: hit-tests the mouse against every active window and its open popup; decides whether wheel / right click must be swallowed.
local function pointerOverUI()
	if #Library.Extras.Dialogs > 0 then
		return true
	end
	for _, window in ipairs(Library.Windows) do
		if windowActive(window) then
			local mouse = mouseIn(window.Gui)
			if inside(window.Main, mouse) or (window.Popup and inside(window.Popup.Frame, mouse)) then
				return true
			end
		end
	end
	return false
end

-- setSink: binds / unbinds a high-priority ContextAction that sinks MouseWheel and MouseButton2 so the game camera ignores them over the UI.
local function setSink(state)
	if state == Guard.SinkBound then
		return
	end
	Guard.SinkBound = state
	if state then
		ContextActionService:BindActionAtPriority(SINK_ACTION, function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 1, Enum.UserInputType.MouseWheel, Enum.UserInputType.MouseButton2)
	else
		ContextActionService:UnbindAction(SINK_ACTION)
	end
end

-- ripple: click feedback, an expanding ring that fades out and destroys itself.
local function ripple()
	if not Cursor.Holder then
		return
	end
	local wave = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 1,
	}, Cursor.Holder)
	corner(wave, 30)
	local waveStroke = new("UIStroke", { Color = Theme.Accent, Thickness = 2, Transparency = 0.1 }, wave)
	tweenEx(wave, { Size = UDim2.fromOffset(38, 38) }, 0.4)
	tweenEx(waveStroke, { Transparency = 1 }, 0.4, Enum.EasingStyle.Quad)
	task.delay(0.42, function()
		wave:Destroy()
	end)
end

-- hideCursor: disconnects cursor input listeners, restores the real mouse icon and disables the cursor ScreenGui.
local function hideCursor()
	for _, connection in ipairs(Cursor.Connections) do
		connection:Disconnect()
	end
	Cursor.Connections = {}
	if Cursor.Shown and Cursor.PrevIcon ~= nil then
		UserInputService.MouseIconEnabled = Cursor.PrevIcon
	end
	Cursor.Shown, Cursor.PrevIcon = false, nil
	if Cursor.Gui then
		Cursor.Gui.Enabled = false
	end
end

-- stopGuard: unbinds the render step, disconnects guard listeners and releases the input sink.
local function stopGuard()
	if Guard.Running then
		Guard.Running = false
		pcall(function()
			RunService:UnbindFromRenderStep(GUARD_STEP)
		end)
	end
	for _, connection in ipairs(Guard.Connections) do
		connection:Disconnect()
	end
	Guard.Connections = {}
	Guard.CameraDrag = false
	setSink(false)
end

-- destroyCursor: full teardown used by Library:Unload.
local function destroyCursor()
	hideCursor()
	stopGuard()
	if Cursor.Gui then
		Cursor.Gui:Destroy()
	end
	Cursor.Gui = nil
end

-- Re-evaluates what the guard/cursor should be doing. Called whenever a window or dialog opens/closes.
function Library:_refreshCursor()
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return
	end
	local guard = wantsGuard()
	local showCursor = guard and wantsCursor()

	if showCursor and not Cursor.Shown then
		buildCursor()
		Cursor.Shown = true
		Cursor.PrevIcon = UserInputService.MouseIconEnabled
		Cursor.Gui.Enabled = true
		Cursor:_style()
		local mouse = mouseIn(Cursor.Gui)
		Cursor.Holder.Position = UDim2.fromOffset(mouse.X, mouse.Y)
		table.insert(Cursor.Connections, UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				tweenEx(Cursor.ArrowScale, { Scale = 0.8 }, 0.08, Enum.EasingStyle.Quad)
				tweenEx(Cursor.Ring, { Size = UDim2.fromOffset(14, 14) }, 0.08, Enum.EasingStyle.Quad)
				ripple()
			end
		end))
		table.insert(Cursor.Connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				tweenEx(Cursor.ArrowScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
				tweenEx(Cursor.Ring, { Size = UDim2.fromOffset(20, 20) }, 0.3, Enum.EasingStyle.Back)
			end
		end))
	elseif not showCursor and Cursor.Shown then
		hideCursor()
	end

	if guard and not Guard.Running then
		Guard.Running = true
		-- Right mouse button: pressed over the UI it is swallowed (no camera move); pressed outside, the game's camera
		-- drag works normally until the button is released (we stop forcing the mouse behavior meanwhile).
		table.insert(Guard.Connections, UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 and not pointerOverUI() then
				Guard.CameraDrag = true
				if Cursor.Gui then
					Cursor.Gui.Enabled = false
				end
			end
		end))
		table.insert(Guard.Connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 and Guard.CameraDrag then
				Guard.CameraDrag = false
				if Cursor.Gui and Cursor.Shown then
					Cursor.Gui.Enabled = true
				end
			end
		end))
		-- Runs after the camera scripts (priority Last + 1), so it wins against the game re-locking the mouse.
		RunService:BindToRenderStep(GUARD_STEP, Enum.RenderPriority.Last.Value + 1, function()
			if not Guard.CameraDrag then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				if Cursor.Shown and Cursor.Holder then
					UserInputService.MouseIconEnabled = false
					local position = mouseIn(Cursor.Gui)
					Cursor.Holder.Position = UDim2.fromOffset(position.X, position.Y)
				end
			end
			setSink(pointerOverUI())
		end)
	elseif not guard and Guard.Running then
		stopGuard()
	end
end

-- --------------------------------------------------------------------
-- Live theme: changing a Theme color recolors every existing instance that still uses the old value.
-- --------------------------------------------------------------------
-- themePending : key -> color BEFORE the first change this frame (coalesces many SetThemeColor calls into a single flush)
-- themeScheduled: guards the deferred flush so it is queued only once
local themePending, themeScheduled = {}, false

-- themeRoots: every ScreenGui that can contain themed instances (windows incl. children, watermarks, dialogs, toasts, cursor).
local function themeRoots()
	local roots = {}
	for _, window in ipairs(Library.Windows) do -- child windows are listed in Library.Windows too
		table.insert(roots, window.Gui)
	end
	for _, gui in ipairs(Library.Extras.Watermarks) do
		table.insert(roots, gui)
	end
	for _, gui in ipairs(Library.Extras.Dialogs) do
		table.insert(roots, gui)
	end
	if Library.Extras.NotifyGui then
		table.insert(roots, Library.Extras.NotifyGui)
	end
	if Cursor.Gui then
		table.insert(roots, Cursor.Gui)
	end
	return roots
end

-- flushTheme: runs once per frame after theme changes. Builds the old->new color map, then walks each root and rewrites every
-- color property that still holds an old theme value (tolerant compare). Hover/selected states are covered because they are
-- also theme colors. Parts marked NoTheme are skipped.
local function flushTheme()
	themeScheduled = false
	local changed, any = {}, false
	for key, old in pairs(themePending) do
		if not sameColor(Theme[key], old) then
			changed[key] = old
			any = true
		end
	end
	themePending = {}
	if not any then
		return
	end
	-- Snapshot of the PREVIOUS value of every key (keys that did not change keep their current value).
	local oldOf = {}
	for _, key in ipairs(Library.ThemeKeys) do
		oldOf[key] = changed[key] or Theme[key]
	end

	-- Decides which theme key a property color belongs to: its stored tag wins, otherwise the first key whose old value matches.
	local function handle(inst, prop)
		-- While a color is animating, its goal (not the in-between value) says which theme key it is.
		local running = colorTweens[inst]
		local record = running and running[prop]
		local current = record and record.goal or inst[prop]
		if record then
			for key in pairs(changed) do
				if sameColor(Theme[key], current) then
					return -- already heading to the new color
				end
			end
		end
		local tags = themeTags[inst]
		local tagged = tags and tags[prop]
		local found
		for _, key in ipairs(Library.ThemeKeys) do
			if sameColor(oldOf[key], current) then
				if key == tagged then
					found = key
					break
				end
				found = found or key
			end
		end
		if not found then
			return
		end
		if changed[found] then
			if record then
				record.tween:Cancel()
				for property, value in pairs(record.props) do
					inst[property] = value
				end
			end
			inst[prop] = Theme[found]
		end
		if not tags then
			tags = {}
			themeTags[inst] = tags
		end
		tags[prop] = found
	end

	local function fix(inst)
		if inst:GetAttribute("RampageNoTheme") then
			return
		end
		if inst:IsA("GuiObject") then
			handle(inst, "BackgroundColor3")
		end
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			handle(inst, "TextColor3")
			if inst:IsA("TextBox") then
				handle(inst, "PlaceholderColor3")
			end
		elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			handle(inst, "ImageColor3")
		elseif inst:IsA("UIStroke") then
			handle(inst, "Color")
		end
		if inst:IsA("ScrollingFrame") then
			handle(inst, "ScrollBarImageColor3")
		end
	end
	for _, root in ipairs(themeRoots()) do
		fix(root)
		for _, descendant in ipairs(root:GetDescendants()) do
			fix(descendant)
		end
	end
	Cursor:_style()
end

-- Keeps the Theme-tab pickers of ALL windows in sync (the picker being dragged is skipped because its color already matches).
local function syncPickers(key)
	for _, window in ipairs(Library.Windows) do
		local picker = window._themePickers and window._themePickers[key]
		if picker and not sameColor(picker:Get(), Theme[key]) then
			picker:Set(Theme[key], true)
		end
	end
end

-- Changes one theme color (Accent, Background, Row, RowAlt, Stroke, Text, TextDim, Off, Selected, OnSelected) everywhere, live.
function Library:SetThemeColor(key, color)
	local old = Theme[key]
	if old == nil or typeof(color) ~= "Color3" or sameColor(old, color) then
		return
	end
	if themePending[key] == nil then
		themePending[key] = old
	end
	Theme[key] = color
	syncPickers(key)
	if not themeScheduled then
		themeScheduled = true
		task.defer(flushTheme)
	end
end

-- Applies a preset name or a color table to the live UI and syncs the Theme tab pickers.
function Library:ApplyTheme(preset)
	if typeof(preset) == "string" then
		preset = Library.Themes[preset]
	end
	if typeof(preset) ~= "table" then
		return
	end
	for _, key in ipairs(Library.ThemeKeys) do
		Library:SetThemeColor(key, preset[key] or Library.Themes.Default[key])
	end
end

-- Sets the background opacity (0-100) of ALL windows: the main one, existing children and windows created later.
function Library:SetOpacity(percent)
	percent = math.clamp(tonumber(percent) or 85, 0, 100)
	Library.Opacity = percent
	for _, window in ipairs(Library.Windows) do
		if window.Main and window.Main.Parent then
			window.Main.BackgroundTransparency = 1 - percent / 100
		end
	end
end

-- ====================================================================
-- Window infrastructure: connections, popups, tooltips
-- ====================================================================

-- Connects a signal and remembers the connection so Window:Destroy() can disconnect it.
function Window:_connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(self.Connections, connection)
	return connection
end

-- Closes the currently open popup (dropdown list, color picker...), if any.
function Window:ClosePopup()
	local popup = self.Popup
	if popup then
		self.Popup = nil
		safe(popup.Close)
	end
end

-- Registers a popup as the open one. Clicking outside of it and its anchor closes it.
function Window:_openPopup(frame, anchor, close)
	self:ClosePopup()
	self.Popup = { Frame = frame, Anchor = anchor, Close = close }
	-- Soft slide-in, run after the caller has positioned the popup (no UIScale: it can skew hit-testing).
	task.defer(function()
		if self.Popup and self.Popup.Frame == frame then
			local target = frame.Position
			frame.Position = target - UDim2.fromOffset(0, 6)
			tweenEx(frame, { Position = target }, 0.18)
		end
	end)
end

-- Shows `text` in a floating tooltip while the pointer hovers `object`.
function Window:_tooltip(object, text)
	if typeof(text) ~= "string" or text == "" then
		return
	end
	local tip, label = self.Tip, self.TipLabel
	object.MouseEnter:Connect(function()
		label.Text = text
		tip.Visible = true
	end)
	object.MouseMoved:Connect(function(x, y)
		local offset = guiOffset(self.Gui)
		x, y = x - offset.X, y - offset.Y
		local screen = self.Gui.AbsoluteSize
		local size = tip.AbsoluteSize
		tip.Position = UDim2.fromOffset(
			math.clamp(x + 14, 4, math.max(screen.X - size.X - 4, 4)),
			math.clamp(y + 14, 4, math.max(screen.Y - size.Y - 4, 4))
		)
	end)
	object.MouseLeave:Connect(function()
		tip.Visible = false
	end)
end

-- ====================================================================
-- Elements
-- ====================================================================

-- Static, dim text line. Returns :Set(text).
function Section:AddLabel(text)
	local label = new("TextLabel", {
		Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = tostring(text or ""),
		TextSize = 11, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, self.Container)
	local api = {}
	function api:Set(newText)
		label.Text = tostring(newText)
	end
	function api:Get()
		return label.Text
	end
	return register(self, api, label, {})
end

-- Wrapped text block with an optional title. Supports rich text (<b>, <font color="...">).
-- opts: Title, Content
function Section:AddParagraph(opts)
	opts = opts or {}
	local box = new("Frame", {
		Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Row,
		BackgroundTransparency = 0.25, BorderSizePixel = 0,
	}, self.Container)
	stroke(box, Theme.Stroke, 0.7)
	padding(box, 8, 8, 6, 6)
	new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, box)
	local title = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(opts.Title or ""), TextSize = 11, TextColor3 = Theme.Text, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0, Visible = (opts.Title ~= nil and opts.Title ~= ""),
	}, box)
	local content = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = Enum.Font.Gotham,
		Text = tostring(opts.Content or ""), RichText = true, TextSize = 11, TextColor3 = Theme.TextDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 1,
	}, box)
	local api = {}
	function api:Set(newContent)
		content.Text = tostring(newContent)
	end
	function api:SetTitle(newTitle)
		title.Text = string.upper(tostring(newTitle or ""))
		title.Visible = newTitle ~= nil and newTitle ~= ""
	end
	function api:Get()
		return content.Text
	end
	return register(self, api, box, opts)
end

-- Thin separator line with an optional caption on the left.
function Section:AddDivider(text)
	local holder = new("Frame", { Size = UDim2.new(1, -8, 0, 14), BackgroundTransparency = 1 }, self.Container)
	local line = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Theme.Stroke, BackgroundTransparency = 0.5, BorderSizePixel = 0,
	}, holder)
	line.Size = UDim2.new(1, 0, 0, 1)
	if text and text ~= "" then
		local label = new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), BackgroundTransparency = 1, Font = Theme.Font,
			Text = string.upper(text), TextSize = 9, TextColor3 = Theme.TextDim,
		}, holder)
		local function fit()
			line.Size = UDim2.new(1, -(label.AbsoluteSize.X + 6), 0, 1)
		end
		label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	end
	local api = {}
	return register(self, api, holder, {})
end

-- On/off switch. opts: Name, Default, Callback(state)
function Section:AddToggle(opts)
	opts = opts or {}
	local state = opts.Default == true
	local row = baseRow(self.Container, opts.Name, nil, opts.Icon)

	local pill = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(40, 16),
		BackgroundColor3 = state and Theme.Accent or Theme.Off, Text = "", AutoButtonColor = false,
	}, row)
	corner(pill, 8)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = state and UDim2.new(1, -15, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Color3.new(1, 1, 1), NoTheme = true,
	}, pill)
	corner(knob, 7)

	local api = {}
	local function render()
		-- Pill color tweens between Accent/Off; the knob slides with Back easing for a small overshoot.
		tween(pill, { BackgroundColor3 = state and Theme.Accent or Theme.Off })
		tweenEx(knob, { Position = state and UDim2.new(1, -15, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) }, 0.3, Enum.EasingStyle.Back)
	end
	-- silent = true skips the callback.
	function api:Set(value, silent)
		state = value and true or false
		render()
		if not silent then
			safe(opts.Callback, state)
		end
	end
	function api:Get()
		return state
	end
	-- Optional inline keybind: AddToggle({ Keybind = Enum.KeyCode.F }) (or Keybind = true for "unbound").
	local keyEnabled = opts.Keybind ~= nil and opts.Keybind ~= false
	local boundKey = typeof(opts.Keybind) == "EnumItem" and opts.Keybind or nil
	function api:Serialize()
		if keyEnabled then
			return { State = state, Key = boundKey and boundKey.Name or nil }
		end
		return state
	end
	function api:Deserialize(v)
		if typeof(v) == "table" then
			if v.Key and api.SetKey then
				local ok, key = pcall(function()
					return Enum.KeyCode[v.Key]
				end)
				if ok then
					api:SetKey(key)
				end
			end
			api:Set(v.State == true)
		else
			api:Set(v == true)
		end
	end
	function api:GetKey()
		return boundKey
	end
	pressable(pill, 0.92)
	if keyEnabled then
		local window = self.Window
		local listening = false
		local bind = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -52, 0.5, 0), Size = UDim2.fromOffset(50, 16),
			BackgroundColor3 = Theme.Off, Font = Theme.Font, TextSize = 9, TextColor3 = Theme.TextDim, AutoButtonColor = false,
			Text = "",
		}, row)
		corner(bind, 8)
		local function refreshKey()
			bind.Text = listening and "..." or (boundKey and string.upper(string.sub(boundKey.Name, 1, 7)) or "NONE")
			bind.TextColor3 = listening and Theme.Accent or Theme.TextDim
		end
		refreshKey()
		function api:SetKey(key)
			boundKey = (typeof(key) == "EnumItem" and key ~= Enum.KeyCode.Unknown) and key or nil
			refreshKey()
		end
		bind.MouseButton1Click:Connect(function()
			listening = true
			window.Listening = true
			refreshKey()
		end)
		window:_connect(UserInputService.InputBegan, function(input, processed)
			if listening then
				if input.UserInputType == Enum.UserInputType.Keyboard then
					listening = false
					window.Listening = false
					api:SetKey(input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode or nil)
				end
				return
			end
			if processed or window.Listening then
				return
			end
			if boundKey and input.KeyCode == boundKey then
				api:Set(not state)
			end
		end)
	end
	pill.MouseButton1Click:Connect(function()
		api:Set(not state)
	end)
	return register(self, api, row, opts)
end

-- Single-choice selector shown as a row of pill buttons. opts: Name, Options, Default, Callback(option)
function Section:AddSegmented(opts)
	opts = opts or {}
	local options = opts.Options or { "ON", "OFF" }
	local current = opts.Default or options[1]
	local row = baseRow(self.Container, opts.Name, 0.36, opts.Icon)

	local longest = 0
	for _, name in ipairs(options) do
		longest = math.max(longest, #tostring(name))
	end
	local itemWidth = math.max(42, longest * 7 + 12)

	local holder = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(#options * itemWidth, 18),
		BackgroundColor3 = Theme.Off,
	}, row)
	corner(holder, 9)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, holder)

	local buttons = {}
	local api = {}
	local function render()
		for name, button in pairs(buttons) do
			local selected = name == current
			tween(button, {
				BackgroundColor3 = selected and Theme.Selected or Theme.Off,
				TextColor3 = selected and Theme.OnSelected or Theme.Text,
			})
		end
	end
	function api:Set(value, silent)
		if not buttons[value] then
			return
		end
		current = value
		render()
		if not silent then
			safe(opts.Callback, current)
		end
	end
	function api:Get()
		return current
	end
	function api:Serialize()
		return current
	end
	function api:Deserialize(v)
		api:Set(v)
	end
	for _, name in ipairs(options) do
		local button = new("TextButton", {
			Size = UDim2.fromOffset(itemWidth, 18), BackgroundColor3 = Theme.Off, Font = Theme.Font, Text = string.upper(name),
			TextSize = 9, TextColor3 = Theme.Text, AutoButtonColor = false,
		}, holder)
		corner(button, 9)
		buttons[name] = button
		button.MouseButton1Click:Connect(function()
			api:Set(name)
		end)
	end
	render()
	return register(self, api, row, opts)
end

-- Draggable numeric slider; the value box is editable by typing.
-- opts: Name, Min, Max, Default, Increment, Suffix, Callback(value)
function Section:AddSlider(opts)
	opts = opts or {}
	local window = self.Window
	local min, max = opts.Min or 0, opts.Max or 100
	local increment = opts.Increment or 1
	local value = math.clamp(opts.Default or min, min, max)
	local row = baseRow(self.Container, opts.Name, 0.36, opts.Icon)

	local valueBox = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(46, 16),
		BackgroundTransparency = 1, Font = Theme.Font, TextSize = 11, TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Right, ClearTextOnFocus = true,
	}, row)

	-- Transparent hit area (taller than the track so it is easy to grab).
	local hit = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -56, 0.5, 0), Size = UDim2.new(0.34, 0, 0, 16),
		BackgroundTransparency = 1,
	}, row)
	local track = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = Theme.Off,
	}, hit)
	corner(track, 3)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.Accent }, track)
	corner(fill, 3)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.new(1, 1, 1), NoTheme = true,
	}, track)
	corner(knob, 5)
	-- The knob grows while hovered or dragged.
	local sliderHover, sliderDrag = false, false
	local function knobSize()
		local big = sliderHover or sliderDrag
		tweenEx(knob, { Size = big and UDim2.fromOffset(14, 14) or UDim2.fromOffset(10, 10) }, 0.15, Enum.EasingStyle.Back)
	end
	hit.MouseEnter:Connect(function()
		sliderHover = true
		knobSize()
	end)
	hit.MouseLeave:Connect(function()
		sliderHover = false
		knobSize()
	end)

	local api = {}
	local function render()
		local alpha = (max > min) and (value - min) / (max - min) or 0
		tweenEx(fill, { Size = UDim2.new(alpha, 0, 1, 0) }, 0.1, Enum.EasingStyle.Quad)
		tweenEx(knob, { Position = UDim2.new(alpha, 0, 0.5, 0) }, 0.1, Enum.EasingStyle.Quad)
		valueBox.Text = tostring(value) .. (opts.Suffix or "")
	end
	-- Snaps to Increment, clamps to [Min, Max]. silent = true skips the callback.
	function api:Set(newValue, silent)
		newValue = math.clamp(math.round(newValue / increment) * increment, min, max)
		value = tonumber(string.format("%.4f", newValue)) -- hides floating-point noise
		render()
		if not silent then
			safe(opts.Callback, value)
		end
	end
	function api:Get()
		return value
	end
	function api:Serialize()
		return value
	end
	function api:Deserialize(v)
		if tonumber(v) then
			api:Set(tonumber(v))
		end
	end

	local dragging = false
	-- Converts the mouse X (ScreenGui space) into a 0..1 alpha along the track, maps it to [Min, Max] and lets Set() snap it to Increment.
	local function updateFromMouse()
		local x = mouseIn(window.Gui).X
		local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		api:Set(min + (max - min) * alpha)
	end
	hit.InputBegan:Connect(function(input)
		if isPointerDown(input) then
			dragging = true
			sliderDrag = true
			knobSize()
			updateFromMouse()
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragging and isPointerMove(input) then
			updateFromMouse()
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if isPointerDown(input) then
			dragging = false
			sliderDrag = false
			knobSize()
		end
	end)

	-- Typing a value: strip the suffix, accept the first number found, then commit.
	valueBox.FocusLost:Connect(function()
		local typed = tonumber(string.match(valueBox.Text, "-?%d+%.?%d*"))
		if typed then
			api:Set(typed)
		else
			render()
		end
	end)

	render()
	return register(self, api, row, opts)
end

-- Button. opts: Name, Text, Callback()
function Section:AddButton(opts)
	opts = opts or {}
	local row = baseRow(self.Container, opts.Name, nil, opts.Icon)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(64, 18),
		BackgroundColor3 = Theme.Off, Font = Theme.Font, Text = string.upper(opts.Text or "CLICK"), TextSize = 9,
		TextColor3 = Theme.Text, AutoButtonColor = false,
	}, row)
	corner(button, 9)
	pressable(button)
	button.MouseEnter:Connect(function()
		tween(button, { BackgroundColor3 = Theme.RowAlt })
	end)
	button.MouseLeave:Connect(function()
		tween(button, { BackgroundColor3 = Theme.Off })
	end)
	button.MouseButton1Click:Connect(function()
		safe(opts.Callback)
	end)
	local api = {}
	function api:SetText(text)
		button.Text = string.upper(tostring(text))
	end
	function api:Fire()
		safe(opts.Callback)
	end
	return register(self, api, row, opts)
end

-- Rebindable key or mouse button. Click the button, then press a key (Escape clears) or a mouse button.
-- opts: Name, Default (Enum.KeyCode or Enum.UserInputType.MouseButton1/2/3), Mode ("Press"|"Hold"|"Toggle"),
--       Callback, OnChanged(newBind)
-- Callback: Press -> Callback(), Hold -> Callback(held: boolean), Toggle -> Callback(active: boolean)
function Section:AddKeybind(opts)
	opts = opts or {}
	local window = self.Window
	local mode = string.lower(opts.Mode or "Press")
	local bind = opts.Default or Enum.KeyCode.Unknown
	local state = false
	local listening = false
	local row = baseRow(self.Container, opts.Name, nil, opts.Icon)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(72, 18),
		BackgroundColor3 = Theme.Off, Font = Theme.Font, TextSize = 9, TextColor3 = Theme.Text, AutoButtonColor = false,
		Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	corner(button, 9)

	local api = {}
	local function label()
		if listening then
			return "..."
		end
		if bind == Enum.KeyCode.Unknown then
			return "NONE"
		end
		return string.upper((string.gsub(bind.Name, "MouseButton", "MB")))
	end
	-- matches: keyboard binds compare KeyCode, mouse binds compare UserInputType.
	local function matches(input)
		if bind == Enum.KeyCode.Unknown then
			return false
		end
		if bind.EnumType == Enum.KeyCode then
			return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == bind
		end
		return input.UserInputType == bind
	end

	-- Accepts an Enum.KeyCode / Enum.UserInputType, or its name as a string.
	function api:Set(value, silent)
		if typeof(value) == "string" then
			local ok, found = pcall(function()
				return Enum.KeyCode[value]
			end)
			if not ok or not found then
				ok, found = pcall(function()
					return Enum.UserInputType[value]
				end)
			end
			value = ok and found or Enum.KeyCode.Unknown
		end
		if typeof(value) ~= "EnumItem" then
			return
		end
		bind = value
		state = false
		button.Text = label()
		if not silent then
			safe(opts.OnChanged, bind)
		end
	end
	function api:Get()
		return bind
	end
	function api:GetState()
		return state
	end
	function api:Serialize()
		return { Type = bind.EnumType == Enum.KeyCode and "KeyCode" or "UserInputType", Name = bind.Name }
	end
	function api:Deserialize(v)
		if typeof(v) == "table" and v.Type and v.Name then
			local ok, found = pcall(function()
				return Enum[v.Type][v.Name]
			end)
			if ok and found then
				api:Set(found)
			end
		end
	end

	button.MouseButton1Click:Connect(function()
		listening = true
		window.Listening = true
		button.Text = label()
	end)

	window:_connect(UserInputService.InputBegan, function(input, processed)
		if listening then
			local newBind
			if input.UserInputType == Enum.UserInputType.Keyboard then
				newBind = input.KeyCode == Enum.KeyCode.Escape and Enum.KeyCode.Unknown or input.KeyCode
			elseif input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.MouseButton3 then
				newBind = input.UserInputType
			end
			if newBind then
				listening = false
				task.defer(function()
					window.Listening = false
				end)
				api:Set(newBind)
			end
			return
		end
		if processed or not matches(input) then
			return
		end
		if mode == "hold" then
			state = true
			safe(opts.Callback, true)
		elseif mode == "toggle" then
			state = not state
			safe(opts.Callback, state)
		else
			safe(opts.Callback)
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if mode == "hold" and state and matches(input) then
			state = false
			safe(opts.Callback, false)
		end
	end)

	button.Text = label()
	return register(self, api, row, opts)
end

-- Text input. opts: Name, Default, Placeholder, Numeric, Min, Max, ClearOnFocus, Callback(value, enterPressed)
-- The callback fires whenever the box loses focus. With Numeric = true the value is a number.
function Section:AddTextBox(opts)
	opts = opts or {}
	local numeric = opts.Numeric == true
	local min, max = opts.Min, opts.Max
	local row = baseRow(self.Container, opts.Name, 0.36, opts.Icon)

	local function clampNumber(n)
		if min then
			n = math.max(n, min)
		end
		if max then
			n = math.min(n, max)
		end
		return n
	end

	local value
	if numeric then
		value = clampNumber(tonumber(opts.Default) or min or 0)
	else
		value = tostring(opts.Default or "")
	end

	local box = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.new(0.5, 0, 0, 18),
		BackgroundColor3 = Theme.Off, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = Theme.Text,
		PlaceholderText = opts.Placeholder or "", PlaceholderColor3 = Theme.TextDim, Text = tostring(value),
		ClearTextOnFocus = opts.ClearOnFocus == true, TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	corner(box, 9)
	padding(box, 8, 8)

	local api = {}
	-- silent = true skips the callback.
	function api:Set(newValue, silent)
		if numeric then
			local n = tonumber(newValue)
			if not n then
				return
			end
			value = clampNumber(n)
		else
			value = tostring(newValue or "")
		end
		box.Text = tostring(value)
		if not silent then
			safe(opts.Callback, value, false)
		end
	end
	function api:Get()
		return value
	end
	function api:Serialize()
		return value
	end
	function api:Deserialize(v)
		api:Set(v)
	end

	box.FocusLost:Connect(function(enterPressed)
		if numeric then
			local n = tonumber(box.Text)
			if n then
				value = clampNumber(n)
			end
			box.Text = tostring(value)
		else
			value = box.Text
		end
		safe(opts.Callback, value, enterPressed)
	end)
	return register(self, api, row, opts)
end

-- Dropdown (single or multi select) with optional search box. The list is a popup parented to the
-- ScreenGui so it is never clipped by the scrolling page.
-- opts: Name, Options, Default (string, or array when Multi), Multi, Search, MaxVisible, Callback(value)
-- Callback receives a string (single) or an array of strings (Multi).
function Section:AddDropdown(opts)
	opts = opts or {}
	local window = self.Window
	local multi = opts.Multi == true
	local options = opts.Options or {}
	local maxVisible = opts.MaxVisible or 6
	local itemHeight = 20
	local selected, current = {}, nil
	if multi then
		for _, name in ipairs(opts.Default or {}) do
			selected[name] = true
		end
	else
		current = opts.Default
	end

	local row = baseRow(self.Container, opts.Name, 0.36, opts.Icon)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.new(0.5, 0, 0, 18),
		BackgroundColor3 = Theme.Off, Font = Theme.Font, TextSize = 9, TextColor3 = Theme.Text, AutoButtonColor = false,
		Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	corner(button, 9)
	padding(button, 8, 20)
	local chevronFallback = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 16, 0.5, 0), Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1, Font = Theme.Font, Text = "v", TextSize = 9, TextColor3 = Theme.TextDim, Visible = false,
	}, button)
	local chevron = icon(button, "chevron-down", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 16, 0.5, 0), Size = UDim2.fromOffset(12, 12),
		ImageColor3 = Theme.TextDim,
	}, function(ok)
		chevronFallback.Visible = not ok
	end)
	local function spinChevron(open)
		tweenEx(chevron, { Rotation = open and 180 or 0 }, 0.22)
	end

	local popup = new("Frame", {
		Visible = false, ZIndex = 50, BackgroundColor3 = Theme.Background, BorderSizePixel = 0, Size = UDim2.fromOffset(140, 60),
	}, window.Gui)
	corner(popup, 4)
	stroke(popup, Theme.Stroke, 0.3)
	local searchBox
	if opts.Search then
		searchBox = new("TextBox", {
			Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 18), BackgroundColor3 = Theme.Off, Font = Enum.Font.Gotham,
			PlaceholderText = "Search...", PlaceholderColor3 = Theme.TextDim, Text = "", TextSize = 10, TextColor3 = Theme.Text,
			ClearTextOnFocus = false,
		}, popup)
		corner(searchBox, 4)
	end
	local listFrame = new("ScrollingFrame", {
		Position = UDim2.fromOffset(2, searchBox and 26 or 2), Size = UDim2.new(1, -4, 1, searchBox and -28 or -4),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = Theme.Stroke,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, popup)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)

	local api = {}
	local items = {} -- [name] = TextButton
	local isOpen = false

	local function isSelected(name)
		if multi then
			return selected[name] == true
		end
		return current == name
	end
	local function describe()
		if multi then
			local names = {}
			for _, name in ipairs(options) do
				if selected[name] then
					table.insert(names, name)
				end
			end
			return #names > 0 and table.concat(names, ", ") or "None"
		end
		return current or "None"
	end
	local function value()
		if multi then
			local list = {}
			for _, name in ipairs(options) do
				if selected[name] then
					table.insert(list, name)
				end
			end
			return list
		end
		return current
	end
	local function render()
		button.Text = string.upper(describe())
	end
	-- Recolors the existing items to match the selection.
	local function paint()
		for name, item in pairs(items) do
			local on = isSelected(name)
			item.BackgroundTransparency = on and 0 or 1
			item.BackgroundColor3 = Theme.Selected
			item.TextColor3 = on and Theme.OnSelected or Theme.Text
		end
	end
	local function close()
		isOpen = false
		spinChevron(false)
		popup.Visible = false
		if window.Popup and window.Popup.Frame == popup then
			window.Popup = nil
		end
	end
	local function pick(name)
		if multi then
			selected[name] = (not selected[name]) or nil
			paint()
		else
			current = name
			close()
		end
		render()
		safe(opts.Callback, value())
	end
	-- Rebuilds the visible items (applies the search filter), resizes and places the popup.
	-- layout: destroys and rebuilds the item buttons (applies the search filter), sizes the popup to min(count, MaxVisible) rows and places it under the button.
	local function layout()
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		items = {}
		local filter = searchBox and string.lower(searchBox.Text) or ""
		local count = 0
		for index, name in ipairs(options) do
			if filter == "" or string.find(string.lower(name), filter, 1, true) then
				count += 1
				local item = new("TextButton", {
					Size = UDim2.new(1, -2, 0, itemHeight), LayoutOrder = index, BackgroundColor3 = Theme.Selected,
					BackgroundTransparency = 1, Font = Theme.Font, Text = name, TextSize = 10, TextColor3 = Theme.Text,
					TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, BorderSizePixel = 0,
				}, listFrame)
				padding(item, 6, 6)
				items[name] = item
				item.MouseEnter:Connect(function()
					calibrate(item)
					if not isSelected(name) then
						item.BackgroundColor3 = Theme.RowAlt
						item.BackgroundTransparency = 0
					end
				end)
				item.MouseLeave:Connect(function()
					if not isSelected(name) then
						item.BackgroundTransparency = 1
					end
				end)
				item.MouseButton1Click:Connect(function()
					pick(name)
				end)
			end
		end
		paint()
		local visible = math.max(math.min(count, maxVisible), 1)
		local height = visible * itemHeight + (searchBox and 28 or 4)
		placePopup(window, popup, button, math.max(button.AbsoluteSize.X, 120), height, true)
	end
	-- open: registers the popup with the window (so outside clicks and scrolling close it), rotates the chevron and shows the list.
	local function open()
		window:_openPopup(popup, button, close)
		isOpen = true
		spinChevron(true)
		if searchBox then
			searchBox.Text = ""
		end
		layout()
		popup.Visible = true
	end

	if searchBox then
		searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			if isOpen then
				layout()
			end
		end)
	end
	button.MouseButton1Click:Connect(function()
		if isOpen then
			close()
		else
			open()
		end
	end)

	-- Single: a string. Multi: an array of strings (or one string). silent = true skips the callback.
	function api:Set(newValue, silent)
		if multi then
			selected = {}
			for _, name in ipairs(typeof(newValue) == "table" and newValue or { newValue }) do
				selected[name] = true
			end
		else
			current = newValue
		end
		render()
		if isOpen then
			paint()
		end
		if not silent then
			safe(opts.Callback, value())
		end
	end
	function api:Get()
		return value()
	end
	-- Replaces the option list. Selections that no longer exist are dropped.
	function api:SetOptions(list)
		options = list or {}
		local valid = {}
		for _, name in ipairs(options) do
			valid[name] = true
		end
		if multi then
			for name in pairs(selected) do
				if not valid[name] then
					selected[name] = nil
				end
			end
		elseif current ~= nil and not valid[current] then
			current = nil
		end
		render()
		if isOpen then
			layout()
		end
	end
	function api:Serialize()
		return value()
	end
	function api:Deserialize(v)
		api:Set(v)
	end
	api._cleanup = function()
		close()
		popup:Destroy()
	end

	render()
	return register(self, api, row, opts)
end

-- Always-visible list box (single or multi select).
-- opts: Name, Items, Default (string, or array when Multi), Multi, Height, Callback(value)
function Section:AddList(opts)
	opts = opts or {}
	local multi = opts.Multi == true
	local itemsList = opts.Items or {}
	local itemHeight = 20
	local selected, current = {}, nil
	if multi then
		for _, name in ipairs(opts.Default or {}) do
			selected[name] = true
		end
	else
		current = opts.Default
	end

	local frame = new("Frame", {
		Size = UDim2.new(1, -8, 0, (opts.Height or 100) + 20), BackgroundColor3 = Theme.Row, BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, self.Container)
	stroke(frame, Theme.Stroke, 0.7)
	new("TextLabel", {
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, 20), BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(opts.Name or ""), TextSize = 11, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, frame)
	local listFrame = new("ScrollingFrame", {
		Position = UDim2.fromOffset(4, 22), Size = UDim2.new(1, -8, 1, -26), BackgroundColor3 = Theme.Background,
		BackgroundTransparency = 0.4, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, frame)
	corner(listFrame, 3)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)

	local api = {}
	local buttons = {}
	local function isSelected(name)
		if multi then
			return selected[name] == true
		end
		return current == name
	end
	local function value()
		if multi then
			local list = {}
			for _, name in ipairs(itemsList) do
				if selected[name] then
					table.insert(list, name)
				end
			end
			return list
		end
		return current
	end
	local function paint()
		for name, item in pairs(buttons) do
			local on = isSelected(name)
			item.BackgroundColor3 = Theme.Selected
			item.BackgroundTransparency = on and 0 or 1
			item.TextColor3 = on and Theme.OnSelected or Theme.Text
		end
	end
	local function build()
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		buttons = {}
		for index, name in ipairs(itemsList) do
			local item = new("TextButton", {
				Size = UDim2.new(1, 0, 0, itemHeight), LayoutOrder = index, BackgroundColor3 = Theme.Selected,
				BackgroundTransparency = 1, Font = Theme.Font, Text = name, TextSize = 10, TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, BorderSizePixel = 0,
			}, listFrame)
			padding(item, 8, 8)
			buttons[name] = item
			item.MouseEnter:Connect(function()
				if not isSelected(name) then
					item.BackgroundColor3 = Theme.RowAlt
					item.BackgroundTransparency = 0
				end
			end)
			item.MouseLeave:Connect(function()
				if not isSelected(name) then
					item.BackgroundTransparency = 1
				end
			end)
			item.MouseButton1Click:Connect(function()
				if multi then
					selected[name] = (not selected[name]) or nil
				else
					current = name
				end
				paint()
				safe(opts.Callback, value())
			end)
		end
		paint()
	end

	function api:Set(newValue, silent)
		if multi then
			selected = {}
			for _, name in ipairs(typeof(newValue) == "table" and newValue or { newValue }) do
				selected[name] = true
			end
		else
			current = newValue
		end
		paint()
		if not silent then
			safe(opts.Callback, value())
		end
	end
	function api:Get()
		return value()
	end
	function api:SetItems(list)
		itemsList = list or {}
		local valid = {}
		for _, name in ipairs(itemsList) do
			valid[name] = true
		end
		if multi then
			for name in pairs(selected) do
				if not valid[name] then
					selected[name] = nil
				end
			end
		elseif current ~= nil and not valid[current] then
			current = nil
		end
		build()
	end
	function api:Serialize()
		return value()
	end
	function api:Deserialize(v)
		api:Set(v)
	end

	build()
	return register(self, api, frame, opts)
end

-- Tree view: scrollable list of nodes with indentation, expand arrows, selection highlight and right click.
-- opts: Name (optional title), Height (default 200), RowHeight (default 20), Indent (default 12), Empty (text shown when there are no nodes),
--       OnClick(id, info), OnRightClick(id, position, info), OnToggle(id, expanded)
--       info = { Ctrl = bool, Shift = bool }; position = raw mouse position (hand it to Library:ContextMenu).
-- A node is { Id, Text, Depth, HasChildren, Expanded, Selected, Primary, Muted, Bold }.
-- The element only draws what it is given: the owner keeps the data and calls :SetNodes(list) after every change.
-- Returns :SetNodes(list), :Reveal(id), :GetCanvasPosition(), :SetHeight(pixels)
function Section:AddTree(opts)
	opts = opts or {}
	local rowHeight = opts.RowHeight or 20
	local indent = opts.Indent or 12
	local titleHeight = (opts.Name and opts.Name ~= "") and 20 or 0
	local frame = new("Frame", {
		Size = UDim2.new(1, -8, 0, (opts.Height or 200) + titleHeight + 6), BackgroundColor3 = Theme.Row, BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, self.Container)
	stroke(frame, Theme.Stroke, 0.7)
	if titleHeight > 0 then
		new("TextLabel", {
			Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, 20), BackgroundTransparency = 1, Font = Theme.Font,
			Text = string.upper(opts.Name), TextSize = 11, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, frame)
	end
	local listFrame = new("ScrollingFrame", {
		Position = UDim2.fromOffset(4, titleHeight + 3), Size = UDim2.new(1, -8, 1, -(titleHeight + 6)), BackgroundColor3 = Theme.Background,
		BackgroundTransparency = 0.4, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, frame)
	corner(listFrame, 3)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)

	local api = {}
	local nodes = {}
	local indexOf = {} -- [id] = position in nodes

	local function modifiers()
		local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
		local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		return { Ctrl = ctrl, Shift = shift }
	end

	local function build()
		local savedCanvas = listFrame.CanvasPosition
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		indexOf = {}
		if #nodes == 0 then
			new("TextLabel", {
				Size = UDim2.new(1, 0, 0, rowHeight), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = opts.Empty or "Nothing to show.",
				TextSize = 10, TextColor3 = Theme.TextDim, LayoutOrder = 1,
			}, listFrame)
		end
		for index, node in ipairs(nodes) do
			indexOf[node.Id] = index
			local primary = node.Primary == true
			local marked = primary or node.Selected == true
			local depth = node.Depth or 0
			local textColor = primary and Theme.OnSelected or (node.Muted and Theme.TextDim or Theme.Text)
			local row = new("TextButton", {
				Size = UDim2.new(1, 0, 0, rowHeight), LayoutOrder = index, BackgroundColor3 = primary and Theme.Selected or Theme.Accent,
				BackgroundTransparency = marked and (primary and 0 or 0.45) or 1, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
			}, listFrame)
			local left = 3 + depth * indent
			if node.HasChildren then
				local arrow = new("TextButton", {
					Position = UDim2.fromOffset(left, 0), Size = UDim2.fromOffset(14, rowHeight), BackgroundTransparency = 1,
					Font = Theme.Font, Text = node.Expanded and "v" or ">", TextSize = 10, AutoButtonColor = false,
					TextColor3 = primary and Theme.OnSelected or Theme.TextDim,
				}, row)
				arrow.MouseButton1Click:Connect(function()
					safe(opts.OnToggle, node.Id, not node.Expanded)
				end)
			end
			new("TextLabel", {
				Position = UDim2.fromOffset(left + 16, 0), Size = UDim2.new(1, -(left + 20), 1, 0), BackgroundTransparency = 1,
				Font = node.Bold and Theme.Font or Enum.Font.Gotham, Text = tostring(node.Text or ""), TextSize = 10, TextColor3 = textColor,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			row.MouseEnter:Connect(function()
				calibrate(row)
				if not marked then
					row.BackgroundColor3 = Theme.RowAlt
					row.BackgroundTransparency = 0
				end
			end)
			row.MouseLeave:Connect(function()
				if not marked then
					row.BackgroundTransparency = 1
				end
			end)
			row.MouseButton1Click:Connect(function()
				safe(opts.OnClick, node.Id, modifiers())
			end)
			row.MouseButton2Click:Connect(function()
				safe(opts.OnRightClick, node.Id, UserInputService:GetMouseLocation(), modifiers())
			end)
		end
		task.delay(0.03, function()
			if listFrame.Parent then
				listFrame.CanvasPosition = savedCanvas
			end
		end)
	end

	-- Replaces every node. The scroll position is kept.
	function api:SetNodes(list)
		nodes = list or {}
		build()
	end
	-- Scrolls so that the node with this id is visible (centered when it was out of view).
	function api:Reveal(id)
		local index = indexOf[id]
		if not index then
			return
		end
		task.delay(0.05, function()
			if not listFrame.Parent then
				return
			end
			local top = (index - 1) * rowHeight
			local view = listFrame.AbsoluteWindowSize.Y
			local current = listFrame.CanvasPosition.Y
			if top < current or top + rowHeight > current + view then
				listFrame.CanvasPosition = Vector2.new(0, math.max(0, top - view * 0.5 + rowHeight * 0.5))
			end
		end)
	end
	function api:GetCanvasPosition()
		return listFrame.CanvasPosition
	end
	function api:SetHeight(pixels)
		frame.Size = UDim2.new(1, -8, 0, pixels + titleHeight + 6)
	end

	build()
	return register(self, api, frame, opts)
end

-- Color picker: swatch on the row, saturation/value square + hue bar + hex box in a popup.
-- opts: Name, Default (Color3), Callback(color)
function Section:AddColorPicker(opts)
	opts = opts or {}
	local window = self.Window
	local h, s, v = (opts.Default or Color3.new(1, 1, 1)):ToHSV()
	local color = Color3.fromHSV(h, s, v)
	local row = baseRow(self.Container, opts.Name, nil, opts.Icon)

	local function toHex(c)
		return string.format("#%02X%02X%02X", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
	end
	local function fromHex(text)
		local clean = string.gsub(tostring(text), "[#%s]", "")
		if #clean == 6 then
			local r, g, b = tonumber(clean:sub(1, 2), 16), tonumber(clean:sub(3, 4), 16), tonumber(clean:sub(5, 6), 16)
			if r and g and b then
				return Color3.fromRGB(r, g, b)
			end
		end
		return nil
	end

	local swatch = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(34, 16),
		BackgroundColor3 = color, Text = "", AutoButtonColor = false, NoTheme = true,
	}, row)
	corner(swatch, 8)
	stroke(swatch, Color3.new(1, 1, 1), 0.7):SetAttribute("RampageNoTheme", true)

	local popup = new("Frame", {
		Visible = false, ZIndex = 50, BackgroundColor3 = Theme.Background, BorderSizePixel = 0, Size = UDim2.fromOffset(176, 164),
	}, window.Gui)
	corner(popup, 4)
	stroke(popup, Theme.Stroke, 0.3)

	-- Saturation (x) / value (y) square: hue-colored base + white gradient + black gradient.
	local sv = new("Frame", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(160, 100), BackgroundColor3 = Color3.fromHSV(h, 1, 1), NoTheme = true,
		BorderSizePixel = 0,
	}, popup)
	corner(sv, 3)
	local white = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, NoTheme = true }, sv)
	corner(white, 3)
	new("UIGradient", { Transparency = NumberSequence.new(0, 1) }, white)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, NoTheme = true }, sv)
	corner(black, 3)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }, black)
	local svCursor = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, BorderSizePixel = 0,
	}, sv)
	corner(svCursor, 4)
	local svStroke = stroke(svCursor, Color3.new(1, 1, 1), 0)
	svStroke.Thickness = 2
	svStroke:SetAttribute("RampageNoTheme", true)

	-- Hue bar.
	local hueBar = new("Frame", {
		Position = UDim2.fromOffset(8, 114), Size = UDim2.fromOffset(160, 10), BackgroundColor3 = Color3.new(1, 1, 1), NoTheme = true,
		BorderSizePixel = 0,
	}, popup)
	corner(hueBar, 3)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
			ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)), ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
			ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)), ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1)),
		}),
	}, hueBar)
	local hueCursor = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 14), BackgroundColor3 = Color3.new(1, 1, 1), NoTheme = true, BorderSizePixel = 0,
	}, hueBar)
	corner(hueCursor, 1)
	stroke(hueCursor, Color3.new(0, 0, 0), 0.5):SetAttribute("RampageNoTheme", true)

	local hexBox = new("TextBox", {
		Position = UDim2.fromOffset(8, 134), Size = UDim2.fromOffset(160, 20), BackgroundColor3 = Theme.Off, Font = Enum.Font.Gotham,
		TextSize = 10, TextColor3 = Theme.Text, Text = "", ClearTextOnFocus = false, PlaceholderText = "#RRGGBB",
		PlaceholderColor3 = Theme.TextDim,
	}, popup)
	corner(hexBox, 4)

	local api = {}
	local isOpen = false
	local function render()
		-- HSV (h, s, v) is the source of truth; `color` is derived from it so dragging never loses the hue at zero saturation.
		color = Color3.fromHSV(h, s, v)
		swatch.BackgroundColor3 = color
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svCursor.Position = UDim2.fromScale(s, 1 - v)
		hueCursor.Position = UDim2.fromScale(h, 0.5)
		hexBox.Text = toHex(color)
	end
	local function close()
		isOpen = false
		popup.Visible = false
		if window.Popup and window.Popup.Frame == popup then
			window.Popup = nil
		end
	end

	-- silent = true skips the callback.
	function api:Set(newColor, silent)
		if typeof(newColor) ~= "Color3" then
			return
		end
		h, s, v = newColor:ToHSV()
		render()
		if not silent then
			safe(opts.Callback, color)
		end
	end
	function api:Get()
		return color
	end
	function api:Serialize()
		return toHex(color)
	end
	function api:Deserialize(value)
		if typeof(value) == "string" then
			local parsed = fromHex(value)
			if parsed then
				api:Set(parsed)
			end
		elseif typeof(value) == "table" and value.R and value.G and value.B then
			api:Set(Color3.new(value.R, value.G, value.B))
		end
	end
	api._cleanup = function()
		close()
		popup:Destroy()
	end

	-- Dragging on the square / hue bar.
	local dragMode = nil
	local function update()
		local m = mouseIn(window.Gui)
		if dragMode == "sv" then
			s = math.clamp((m.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
			v = 1 - math.clamp((m.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
		elseif dragMode == "hue" then
			h = math.clamp((m.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 0.999)
		else
			return
		end
		render()
		safe(opts.Callback, color)
	end
	sv.InputBegan:Connect(function(input)
		if isPointerDown(input) then
			dragMode = "sv"
			update()
		end
	end)
	hueBar.InputBegan:Connect(function(input)
		if isPointerDown(input) then
			dragMode = "hue"
			update()
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragMode and isPointerMove(input) then
			update()
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if isPointerDown(input) then
			dragMode = nil
		end
	end)
	hexBox.FocusLost:Connect(function()
		local parsed = fromHex(hexBox.Text)
		if parsed then
			api:Set(parsed)
		else
			hexBox.Text = toHex(color)
		end
	end)

	swatch.MouseButton1Click:Connect(function()
		if isOpen then
			close()
			return
		end
		window:_openPopup(popup, swatch, close)
		isOpen = true
		placePopup(window, popup, swatch, 176, 164, true)
		popup.Visible = true
	end)

	render()
	return register(self, api, row, opts)
end

-- Progress bar. opts: Name, Min, Max, Default, Text (fixed caption; otherwise shows the percentage)
function Section:AddProgressBar(opts)
	opts = opts or {}
	local min, max = opts.Min or 0, opts.Max or 100
	local value = math.clamp(opts.Default or min, min, max)
	local caption = opts.Text
	local row = baseRow(self.Container, opts.Name, 0.3, opts.Icon)

	local track = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.new(0.62, 0, 0, 14),
		BackgroundColor3 = Theme.Off, BorderSizePixel = 0, ClipsDescendants = true,
	}, row)
	corner(track, 7)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0 }, track)
	corner(fill, 7)
	local label = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Theme.Font, TextSize = 9, TextColor3 = Theme.Text,
		ZIndex = 2,
	}, track)

	local api = {}
	local function render()
		local alpha = (max > min) and (value - min) / (max - min) or 0
		tween(fill, { Size = UDim2.new(alpha, 0, 1, 0) }, 0.12)
		label.Text = caption or (string.format("%d%%", math.round(alpha * 100)))
	end
	function api:Set(newValue)
		value = math.clamp(tonumber(newValue) or value, min, max)
		render()
	end
	function api:Get()
		return value
	end
	function api:SetText(text)
		caption = text
		render()
	end
	render()
	return register(self, api, row, opts)
end

-- Static image. opts: Image (asset id), Height
function Section:AddImage(opts)
	opts = opts or {}
	local frame = new("Frame", {
		Size = UDim2.new(1, -8, 0, opts.Height or 80), BackgroundColor3 = Theme.Row, BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, self.Container)
	stroke(frame, Theme.Stroke, 0.7)
	padding(frame, 4, 4, 4, 4)
	local image = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = opts.Image or "", ScaleType = Enum.ScaleType.Fit,
	}, frame)
	local api = {}
	function api:Set(newImage)
		image.Image = newImage or ""
	end
	function api:Get()
		return image.Image
	end
	return register(self, api, frame, opts)
end

-- 3D viewport: orbit camera around a cloned Model/BasePart. Drag to rotate, mouse wheel to zoom.
-- opts: Height, Model (Instance), Spin (boolean), SpinSpeed (deg/sec), FieldOfView, Yaw, Pitch
-- Methods: SetModel(instance), LoadPlayer(player), LoadUserId(userId), Clear(), SetSpin(bool),
--          SetSpinSpeed(n), SetFieldOfView(n), GetViewport(), GetCamera()
function Section:AddViewport(opts)
	opts = opts or {}
	local window = self.Window
	local scroll = self.Scroll
	local fov = opts.FieldOfView or 50
	local yaw, pitch = opts.Yaw or 25, opts.Pitch or 12
	local spinning = opts.Spin ~= false
	local spinSpeed = opts.SpinSpeed or 30
	local center, radius, distance = Vector3.zero, 4, 10
	local baseDistance, zoom = 10, 1
	local current = nil
	local dragging = false

	local frame = new("Frame", {
		Size = UDim2.new(1, -8, 0, opts.Height or 160), BackgroundColor3 = Theme.Row, BackgroundTransparency = 0.25,
		BorderSizePixel = 0, ClipsDescendants = true,
	}, self.Container)
	stroke(frame, Theme.Stroke, 0.7)
	local viewport = new("ViewportFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 150, 150),
		LightColor = Color3.fromRGB(255, 255, 255), LightDirection = Vector3.new(-1, -1, -1),
	}, frame)
	local camera = new("Camera", { FieldOfView = fov }, viewport)
	viewport.CurrentCamera = camera

	-- Camera sits on a sphere around `center`; yaw rotates around Y, pitch tilts up/down.
	local function updateCamera()
		local rotation = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-pitch), 0, 0)
		camera.CFrame = CFrame.new(center) * rotation * CFrame.new(0, 0, distance)
	end
	-- recalcDistance: fits the bounding radius into the field of view (distance = radius / tan(fov / 2)) with a 15% margin, scaled by the zoom factor.
	local function recalcDistance()
		baseDistance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.15
		distance = baseDistance * zoom
	end

	local api = {}
	function api:Clear()
		if current then
			current:Destroy()
			current = nil
		end
	end
	-- Clones the instance into the viewport (scripts are stripped) and frames the camera on it.
	function api:SetModel(instance)
		api:Clear()
		if not instance then
			return false
		end
		local wasArchivable = instance.Archivable
		instance.Archivable = true
		local clone = instance:Clone()
		instance.Archivable = wasArchivable
		if not clone then
			return false
		end
		for _, descendant in ipairs(clone:GetDescendants()) do
			if descendant:IsA("LuaSourceContainer") then
				descendant:Destroy()
			end
		end
		local cframe, size
		if clone:IsA("Model") then
			cframe, size = clone:GetBoundingBox()
		elseif clone:IsA("BasePart") then
			cframe, size = clone.CFrame, clone.Size
		else
			clone:Destroy()
			return false
		end
		clone.Parent = viewport
		current = clone
		center = cframe.Position
		radius = size.Magnitude / 2
		zoom = 1
		recalcDistance()
		updateCamera()
		return true
	end
	function api:LoadPlayer(player)
		local character = player and player.Character
		return character ~= nil and api:SetModel(character)
	end
	-- Builds an avatar from a UserId (yields; may be unavailable on the client, returns false then).
	function api:LoadUserId(userId)
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromUserId(userId)
		end)
		if ok and model then
			local loaded = api:SetModel(model)
			model:Destroy()
			return loaded
		end
		return false
	end
	function api:SetSpin(state)
		spinning = state and true or false
	end
	function api:SetSpinSpeed(speed)
		spinSpeed = tonumber(speed) or spinSpeed
	end
	function api:SetFieldOfView(newFov)
		camera.FieldOfView = math.clamp(tonumber(newFov) or camera.FieldOfView, 1, 120)
		recalcDistance()
		updateCamera()
	end
	function api:GetViewport()
		return viewport
	end
	function api:GetCamera()
		return camera
	end
	api._cleanup = function()
		if scroll then
			scroll.ScrollingEnabled = true
		end
		api:Clear()
	end

	-- Drag to orbit.
	local lastPosition
	frame.InputBegan:Connect(function(input)
		if isPointerDown(input) then
			dragging = true
			lastPosition = input.Position
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragging and isPointerMove(input) then
			local delta = input.Position - lastPosition
			lastPosition = input.Position
			yaw -= delta.X * 0.5
			pitch = math.clamp(pitch + delta.Y * 0.5, -80, 80)
			updateCamera()
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if isPointerDown(input) then
			dragging = false
		end
	end)
	-- Wheel zoom; the page scroll is paused while the pointer is over the viewport.
	frame.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom * (1 - input.Position.Z * 0.1), 0.3, 3)
			distance = baseDistance * zoom
			updateCamera()
		end
	end)
	frame.MouseEnter:Connect(function()
		if scroll then
			scroll.ScrollingEnabled = false
		end
	end)
	frame.MouseLeave:Connect(function()
		if scroll then
			scroll.ScrollingEnabled = true
		end
	end)
	-- Auto spin.
	window:_connect(RunService.RenderStepped, function(dt)
		if spinning and not dragging and current then
			yaw += spinSpeed * dt
			updateCamera()
		end
	end)

	recalcDistance()
	updateCamera()
	if opts.Model then
		api:SetModel(opts.Model)
	end
	return register(self, api, frame, opts)
end

-- Line graph that keeps the last MaxPoints values. Min/Max fix the Y range; otherwise it auto-scales.
-- opts: Name, Height, MaxPoints, Min, Max, Suffix
-- Methods: Push(value), SetData(array), Clear()
function Section:AddGraph(opts)
	opts = opts or {}
	local maxPoints = math.max(opts.MaxPoints or 40, 2)
	local fixedMin, fixedMax = opts.Min, opts.Max
	local suffix = opts.Suffix or ""
	local data = {}

	local frame = new("Frame", {
		Size = UDim2.new(1, -8, 0, opts.Height or 80), BackgroundColor3 = Theme.Row, BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, self.Container)
	stroke(frame, Theme.Stroke, 0.7)
	new("TextLabel", {
		Position = UDim2.fromOffset(8, 2), Size = UDim2.new(0.6, 0, 0, 16), BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(opts.Name or ""), TextSize = 11, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, frame)
	local valueLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 2), Size = UDim2.new(0.4, 0, 0, 16),
		BackgroundTransparency = 1, Font = Theme.Font, Text = "-", TextSize = 11, TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, frame)
	local plot = new("Frame", {
		Position = UDim2.fromOffset(8, 20), Size = UDim2.new(1, -16, 1, -26), BackgroundTransparency = 1, ClipsDescendants = true,
	}, frame)
	for i = 1, 3 do
		new("Frame", {
			Position = UDim2.new(0, 0, i / 4, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke,
			BackgroundTransparency = 0.8, BorderSizePixel = 0,
		}, plot)
	end
	local maxLabel = new("TextLabel", {
		Size = UDim2.fromOffset(60, 10), BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "", TextSize = 8,
		TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
	}, plot)
	local minLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(60, 10),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "", TextSize = 8, TextColor3 = Theme.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
	}, plot)

	local segments = {}
	local function fmt(n)
		return tostring(math.round(n * 10) / 10)
	end
	local function render()
		-- Redraw: auto-scales Y when Min/Max are not fixed, then lays one rotated 2px Frame between every pair of consecutive points.
		local count = #data
		if count == 0 then
			valueLabel.Text = "-"
		else
			valueLabel.Text = fmt(data[count]) .. suffix
		end
		local w, h = plot.AbsoluteSize.X, plot.AbsoluteSize.Y
		local lo, hi = fixedMin, fixedMax
		if count > 0 and (lo == nil or hi == nil) then
			local dmin, dmax = math.huge, -math.huge
			for _, n in ipairs(data) do
				dmin, dmax = math.min(dmin, n), math.max(dmax, n)
			end
			local pad = math.max((dmax - dmin) * 0.1, 1)
			lo = lo or (dmin - pad)
			hi = hi or (dmax + pad)
		end
		lo, hi = lo or 0, hi or 1
		if hi <= lo then
			hi = lo + 1
		end
		maxLabel.Text = fmt(hi) .. suffix
		minLabel.Text = fmt(lo) .. suffix

		if w <= 0 or h <= 0 or count < 2 then
			for _, seg in ipairs(segments) do
				seg.Visible = false
			end
			return
		end
		local stepX = w / (maxPoints - 1)
		local function point(i)
			local x = w - (count - i) * stepX
			local y = h - math.clamp((data[i] - lo) / (hi - lo), 0, 1) * h
			return Vector2.new(x, y)
		end
		for i = 1, count - 1 do
			local seg = segments[i]
			if not seg then
				seg = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, ZIndex = 2,
				}, plot)
				segments[i] = seg
			end
			local p1, p2 = point(i), point(i + 1)
			local delta = p2 - p1
			local mid = (p1 + p2) / 2
			seg.Size = UDim2.fromOffset(delta.Magnitude + 1, 2)
			seg.Position = UDim2.fromOffset(mid.X, mid.Y)
			seg.Rotation = math.deg(math.atan2(delta.Y, delta.X))
			seg.Visible = true
		end
		for i = count, #segments do
			segments[i].Visible = false
		end
	end
	plot:GetPropertyChangedSignal("AbsoluteSize"):Connect(render)

	local api = {}
	function api:Push(newValue)
		newValue = tonumber(newValue)
		if not newValue then
			return
		end
		table.insert(data, newValue)
		while #data > maxPoints do
			table.remove(data, 1)
		end
		render()
	end
	function api:SetData(list)
		data = {}
		for _, n in ipairs(list or {}) do
			if tonumber(n) then
				table.insert(data, tonumber(n))
			end
		end
		while #data > maxPoints do
			table.remove(data, 1)
		end
		render()
	end
	function api:Clear()
		data = {}
		render()
	end
	function api:Get()
		return data[#data]
	end
	render()
	return register(self, api, frame, opts)
end

-- ====================================================================
-- Page (sub-tab)
-- ====================================================================

-- Adds a titled group of elements. opts: Column (1..Columns), Collapsible, Collapsed, Icon. A number is read as Column.
-- Collapsible sections animate open/closed. The returned section also has :SetCollapsed(bool).
function Page:AddSection(title, opts)
	if typeof(opts) == "number" then
		opts = { Column = opts }
	end
	opts = opts or {}
	local section = setmetatable({}, Section)
	local column = self.Columns[math.clamp(opts.Column or 1, 1, #self.Columns)]

	-- outer = header + clip, clip (animated height) holds content, content = frame elements are parented to.
	local outer = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, column)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, outer)
	local clip = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1,
	}, outer)
	local content = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, clip)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, content)

	local function noop() end
	section.SetCollapsed = noop

	if title then
		local collapsible = opts.Collapsible == true
		local header = new(collapsible and "TextButton" or "Frame", {
			Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, LayoutOrder = 0,
		}, outer)
		local x = 0
		if opts.Icon and opts.Icon ~= "" then
			icon(header, opts.Icon, {
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(12, 12),
				ImageColor3 = Theme.Accent,
			})
			x = 17
		end
		new("TextLabel", {
			Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 18), 1, 0), BackgroundTransparency = 1,
			Font = Theme.Font, TextSize = 11, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.upper(title), TextTruncate = Enum.TextTruncate.AtEnd,
		}, header)

		if collapsible then
			header.AutoButtonColor = false
			header.Text = ""
			local collapsed = opts.Collapsed == true
			local chevronFallback = new("TextLabel", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(18, 14),
				BackgroundTransparency = 1, Font = Theme.Font, TextSize = 10, TextColor3 = Theme.TextDim, Visible = false,
				Text = collapsed and "+" or "-",
			}, header)
			local chevron = icon(header, "chevron-down", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(13, 13),
				ImageColor3 = Theme.TextDim, Rotation = collapsed and -90 or 0,
			}, function(ok)
				chevronFallback.Visible = not ok
			end)
			local token = 0
			-- setCollapsed: animates `clip` between 0 and the content height. AutomaticSize is disabled during the tween (a fixed pixel height
			-- is required) and restored afterwards; `token` invalidates stale delayed callbacks when the header is clicked quickly.
			local function setCollapsed(state, instant)
				collapsed = state and true or false
				token += 1
				local id = token
				chevronFallback.Text = collapsed and "+" or "-"
				tweenEx(chevron, { Rotation = collapsed and -90 or 0 }, instant and 0 or 0.25)
				if instant then
					clip.AutomaticSize = Enum.AutomaticSize.None
					clip.Size = UDim2.new(1, 0, 0, 0)
					clip.ClipsDescendants = true
					clip.Visible = true -- stays laid out (clipped to 0 height) so its height is known on expand
					if not collapsed then
						clip.AutomaticSize = Enum.AutomaticSize.Y
						clip.ClipsDescendants = false
					end
					return
				end
				clip.Visible = true
				clip.ClipsDescendants = true
				if collapsed then
					clip.AutomaticSize = Enum.AutomaticSize.None
					clip.Size = UDim2.new(1, 0, 0, content.AbsoluteSize.Y)
					tweenEx(clip, { Size = UDim2.new(1, 0, 0, 0) }, 0.25)
					task.delay(0.27, function()
						if id == token then
							clip.Visible = false
						end
					end)
				else
					clip.AutomaticSize = Enum.AutomaticSize.None
					clip.Size = UDim2.new(1, 0, 0, 0)
					tweenEx(clip, { Size = UDim2.new(1, 0, 0, content.AbsoluteSize.Y) }, 0.3)
					task.delay(0.32, function()
						if id == token then
							clip.AutomaticSize = Enum.AutomaticSize.Y
							clip.ClipsDescendants = false
						end
					end)
				end
			end
			header.MouseButton1Click:Connect(function()
				setCollapsed(not collapsed)
			end)
			section.SetCollapsed = function(_, state)
				setCollapsed(state)
			end
			if collapsed then
				setCollapsed(true, true)
			end
		end
	end

	section.Container = content
	section.Outer = outer
	section.Window = self.Window
	section.Scroll = self.Scroll
	return section
end

-- ====================================================================
-- Tab (top-bar tab)
-- ====================================================================

-- Creates a sub-tab. opts: Columns (default 1). The first page added is selected automatically.
function Tab:AddPage(name, opts)
	opts = opts or {}
	local page = setmetatable({}, Page)
	page.Name = name
	page.Window = self.Window

	local scroll = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Stroke, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	}, self.Body)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }, scroll)
	page.Scroll = scroll
	-- Popups are positioned in screen space, so they close when the page scrolls.
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self.Window:ClosePopup()
	end)

	-- Column holder: one list for 1 column, side-by-side frames for 2+ columns.
	local columns = math.max(opts.Columns or 1, 1)
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, scroll)
	page.Columns = {}
	if columns == 1 then
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		page.Columns[1] = holder
	else
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}, holder)
		for i = 1, columns do
			local column = new("Frame", {
				Size = UDim2.new(1 / columns, -math.ceil(6 * (columns - 1) / columns), 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1, LayoutOrder = i,
			}, holder)
			new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, column)
			page.Columns[i] = column
		end
	end

	-- Sub-tab button; width fits the text.
	local button = new("TextButton", {
		Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(name), TextSize = 10, TextColor3 = Theme.TextDim, LayoutOrder = #self.Pages + 1,
	}, self.SubBar)
	padding(button, 8, 8)
	local underline = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0, 0, 0, 2),
		BackgroundColor3 = Theme.Selected, BackgroundTransparency = 1, BorderSizePixel = 0,
	}, button)

	button.MouseEnter:Connect(function()
		if self.CurrentPage ~= page then
			tween(button, { TextColor3 = Theme.Text }, 0.12)
		end
	end)
	button.MouseLeave:Connect(function()
		if self.CurrentPage ~= page then
			tween(button, { TextColor3 = Theme.TextDim }, 0.15)
		end
	end)
	page.Button, page.Line = button, underline
	table.insert(self.Pages, page)
	button.MouseButton1Click:Connect(function()
		self:SelectPage(page)
	end)
	if #self.Pages == 1 then
		self:SelectPage(page)
	end
	self:_layout()
	return page
end

-- Shows the given page and hides the rest of the tab's pages (slide-in + soft fade, underline grows).
function Tab:SelectPage(page, replay)
	if typeof(page) == "string" then
		for _, other in ipairs(self.Pages) do
			if other.Name == page then
				page = other
				break
			end
		end
	end
	local changed = self.CurrentPage ~= page or replay == true
	self.CurrentPage = page
	for _, other in ipairs(self.Pages) do
		local selected = other == page
		if selected and changed then
			other.Scroll.Position = UDim2.fromOffset(0, 14)
			tweenEx(other.Scroll, { Position = UDim2.fromOffset(0, 0) }, 0.35)
		end
		other.Scroll.Visible = selected
		tween(other.Line, {
			Size = selected and UDim2.new(1, -16, 0, 2) or UDim2.new(0, 0, 0, 2), BackgroundTransparency = selected and 0 or 1,
		}, 0.25)
		tween(other.Button, { TextColor3 = selected and Theme.Text or Theme.TextDim })
	end
	if changed then
		self.Window:_flash(0.4, 0.28)
	end
	self.Window:ClosePopup()
end

-- The sub-tab bar is only shown when the tab has more than one page.
function Tab:_layout()
	local multi = #self.Pages > 1
	self.SubBar.Visible = self.Selected == true and multi
	self.Body.Position = UDim2.fromOffset(0, multi and 28 or 4)
	self.Body.Size = UDim2.new(1, 0, 1, multi and -28 or -4)
end

-- Shortcut: adds a section directly to the tab. A default page named "MAIN" is created on first use.
function Tab:AddSection(title, opts)
	if not self.DefaultPage then
		self.DefaultPage = self:AddPage("MAIN")
	end
	return self.DefaultPage:AddSection(title, opts)
end

-- ====================================================================
-- Window
-- ====================================================================

-- Creates a top-bar tab with its sub-tab bar and content body. opts: Icon (Lucide name or asset id)
-- The first tab added to a window is selected automatically.
function Window:AddTab(name, opts)
	opts = opts or {}
	local tab = setmetatable({ Pages = {}, Name = name, Window = self }, Tab)

	local hasIcon = opts.Icon ~= nil and opts.Icon ~= ""
	local button = new("TextButton", {
		Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(name), TextSize = 13, TextColor3 = Theme.TextDim, LayoutOrder = #self.Tabs + 1,
		AutoButtonColor = false,
	}, self.TopBar)
	-- Room for the icon is only reserved once the icon has really loaded, so the underline stays centered.
	local tabPadding = padding(button, 14, 14)
	if hasIcon then
		tab.Icon = icon(button, opts.Icon, {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -22, 0.5, 0), Size = UDim2.fromOffset(16, 16),
			ImageColor3 = Theme.TextDim,
		}, function(ok)
			if ok then
				tabPadding.PaddingLeft = UDim.new(0, 34)
			end
		end)
	end
	button.MouseEnter:Connect(function()
		if not tab.Selected then
			tween(button, { TextColor3 = Theme.Text }, 0.12)
			if tab.Icon then
				tween(tab.Icon, { ImageColor3 = Theme.Text }, 0.12)
			end
		end
	end)
	button.MouseLeave:Connect(function()
		if not tab.Selected then
			tween(button, { TextColor3 = Theme.TextDim }, 0.15)
			if tab.Icon then
				tween(tab.Icon, { ImageColor3 = Theme.TextDim }, 0.15)
			end
		end
	end)
	-- Keep the sliding indicator glued to the selected tab when layout changes.
	local function resnap()
		if tab.Selected then
			self:_moveIndicator(tab, true)
		end
	end
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(resnap)
	button:GetPropertyChangedSignal("AbsolutePosition"):Connect(resnap)

	tab.SubBar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = Theme.Background, BackgroundTransparency = 0.3, BorderSizePixel = 0,
		Visible = false,
	}, self.Content)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tab.SubBar)

	tab.Body = new("Frame", {
		Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -4), BackgroundTransparency = 1, Visible = false,
	}, self.Content)
	padding(tab.Body, 10, 10, 4, 0)

	tab.Button = button
	table.insert(self.Tabs, tab)
	self:_queueFit()
	button.MouseButton1Click:Connect(function()
		self:SelectTab(tab)
	end)
	if #self.Tabs == 1 then
		self:SelectTab(tab)
	end
	return tab
end

-- Slides the underline under the given tab's button.
function Window:_moveIndicator(tab, instant)
	local indicator, top = self.Indicator, self.Top
	if not indicator or not tab or not tab.Button.Parent then
		return
	end
	local button = tab.Button
	if button.AbsoluteSize.X <= 0 then
		return
	end
	local ui = self.UIScale and self.UIScale.Scale or 1
	local props = {
		Position = UDim2.fromOffset((button.AbsolutePosition.X - top.AbsolutePosition.X) / ui + 10, 38),
		Size = UDim2.fromOffset(button.AbsoluteSize.X / ui - 20, 2),
	}
	if self._indicatorTween then
		self._indicatorTween:Cancel()
	end
	if instant then
		indicator.Position, indicator.Size = props.Position, props.Size
	else
		self._indicatorTween = tweenEx(indicator, props, 0.35)
	end
	indicator.Visible = true
end

-- Brief fade-in of the content area (a cover that goes from `start` transparency to fully clear).
function Window:_flash(start, duration)
	local cover = self.Cover
	if cover then
		cover.BackgroundTransparency = start or 0.4
		tweenEx(cover, { BackgroundTransparency = 1 }, duration or 0.3, Enum.EasingStyle.Quad)
	end
end

-- Shows the given tab (object or name) and hides the rest.
function Window:SelectTab(tab)
	if typeof(tab) == "string" then
		for _, other in ipairs(self.Tabs) do
			if other.Name == tab then
				tab = other
				break
			end
		end
	end
	self:ClosePopup()
	local changed = self.CurrentTab ~= tab
	self.CurrentTab = tab
	for _, other in ipairs(self.Tabs) do
		local selected = other == tab
		other.Selected = selected
		other.Body.Visible = selected
		other:_layout()
		tween(other.Button, { TextColor3 = selected and Theme.Text or Theme.TextDim })
		if other.Icon then
			tween(other.Icon, { ImageColor3 = selected and Theme.Accent or Theme.TextDim })
		end
	end
	self:_moveIndicator(tab, not changed)
	if changed and tab.CurrentPage then
		tab:SelectPage(tab.CurrentPage, true)
	end
end

function Window:SetTitle(text)
	self.TitleLabel.Text = string.upper(tostring(text or ""))
	self:_queueFit()
end

-- A window is shown when it is wanted AND (it has no parent, or it does not follow the parent, or the parent is shown).
function Window:_effectiveOpen()
	if not self.Wanted then
		return false
	end
	local parent = self.ParentWindow
	if parent and self.FollowParent and not parent.Open then
		return false
	end
	return true
end

-- Applies the effective visibility with the fade + scale animation, then updates children.
function Window:_apply()
	local visible = self:_effectiveOpen()
	if self.Open ~= visible then
		self.Open = visible
		self._anim = (self._anim or 0) + 1
		local id = self._anim
		local main, scale = self.Main, self.UIScale
		if visible then
			main.Visible = true
			tweenEx(main, { GroupTransparency = 0 }, 0.25, Enum.EasingStyle.Quad)
			tweenEx(scale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
		else
			self:ClosePopup()
			self.Tip.Visible = false
			tweenEx(main, { GroupTransparency = 1 }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			tweenEx(scale, { Scale = 0.92 }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.21, function()
				if self._anim == id and main.Parent then
					main.Visible = false
				end
			end)
		end
	end
	for _, child in ipairs(self.Children) do
		child:_apply()
	end
	self:_refreshCursor()
end

-- Shows or hides the window. Child windows that follow it are shown/hidden with it.
function Window:SetVisible(visible)
	visible = visible and true or false
	if self.Wanted ~= visible then
		self.Wanted = visible
		for _, listener in ipairs(self._listeners) do
			safe(listener, visible)
		end
	end
	self:_apply()
end

function Window:IsVisible()
	return self.Wanted
end

-- fn(visible) runs whenever the window is shown/hidden by the user or by code.
function Window:OnVisible(fn)
	table.insert(self._listeners, fn)
end

-- true = hides/shows together with the parent window; false = stays as it is when the parent is hidden.
function Window:SetFollowParent(state)
	self.FollowParent = state and true or false
	self:_apply()
end

-- Creates a window that belongs to this one. opts are the same as CreateWindow (plus FollowParent, Visible, Position).
function Window:CreateChild(opts)
	opts = opts or {}
	opts.Parent = self
	return Library:CreateWindow(opts)
end

function Window:GetChildren()
	return table.clone(self.Children)
end

function Window:SetToggleKey(key)
	if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
		self.ToggleKey = key
	else
		self.ToggleKey = Enum.KeyCode.Unknown
	end
end

-- Global hotkey while the UI exists: Window:BindKey(Enum.KeyCode.F, function() ... end) -> RBXScriptConnection
function Window:BindKey(key, callback)
	return self:_connect(UserInputService.InputBegan, function(input, processed)
		if processed or self.Listening then
			return
		end
		if input.KeyCode == key then
			safe(callback)
		end
	end)
end

-- Smallest size that keeps title, tabs and close button from overlapping.
function Window:_minSize()
	local ui = math.max(self.UIScale and self.UIScale.Scale or 1, 0.01)
	local list = self.TopBar:FindFirstChildOfClass("UIListLayout")
	local tabsWidth = list and list.AbsoluteContentSize.X / ui or 0
	local side = math.max(self.TitleLabel.Position.X.Offset + math.min(self.TitleLabel.TextBounds.X, 140) + 12, 48)
	return math.max(self.MinSize.X, tabsWidth + side * 2 + 8), self.MinSize.Y
end

-- Clamps the window between its minimum size and the screen size.
function Window:_fit()
	local main = self.Main
	if not main.Parent then
		return
	end
	local screen = self.Gui.AbsoluteSize
	if screen.X < 50 or screen.Y < 50 then
		return
	end
	local ui = math.max(self.UIScale.Scale, 0.01)
	local size = main.AbsoluteSize / ui
	if size.X < 1 or size.Y < 1 then
		return
	end
	local minW, minH = self:_minSize()
	local maxW, maxH = math.max(screen.X - 16, 200), math.max(screen.Y - 16, 150)
	minW, minH = math.min(minW, maxW), math.min(minH, maxH)
	local width, height = math.clamp(size.X, minW, maxW), math.clamp(size.Y, minH, maxH)
	if math.abs(width - size.X) > 0.5 or math.abs(height - size.Y) > 0.5 then
		main.Size = UDim2.fromOffset(math.floor(width + 0.5), math.floor(height + 0.5))
	end
end

-- _queueFit: coalesces many layout changes into a single deferred _fit() call per frame.
function Window:_queueFit()
	if self._fitQueued then
		return
	end
	self._fitQueued = true
	task.defer(function()
		self._fitQueued = false
		if self.Gui and self.Gui.Parent then
			self:_fit()
		end
	end)
end

-- Enables/disables the custom menu cursor for this window.
function Window:SetCursor(enabled)
	self.CursorEnabled = enabled and true or false
	self:_refreshCursor()
end

function Window:_refreshCursor()
	Library:_refreshCursor()
end

-- Destroys child windows, disconnects every window-level connection and removes the ScreenGui (short fade-out first).
function Window:Destroy()
	for _, child in ipairs(table.clone(self.Children)) do
		child:Destroy()
	end
	self.Children = {}
	if self.ParentWindow then
		local at = table.find(self.ParentWindow.Children, self)
		if at then
			table.remove(self.ParentWindow.Children, at)
		end
	end
	for _, connection in ipairs(self.Connections) do
		connection:Disconnect()
	end
	self.Connections = {}
	local index = table.find(Library.Windows, self)
	if index then
		table.remove(Library.Windows, index)
	end
	self.Open, self.Wanted = false, false
	Library:_refreshCursor()
	local gui = self.Gui
	if self.Main and self.Main.Parent and self.Main.Visible then
		tweenEx(self.Main, { GroupTransparency = 1 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tweenEx(self.UIScale, { Scale = 0.92 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.2, function()
			gui:Destroy()
		end)
	else
		gui:Destroy()
	end
end

-- ====================================================================
-- Config system
-- ====================================================================

-- cleanName: strips unsafe characters (config names become file names) and trims whitespace; returns nil when nothing is left.
local function cleanName(name)
	local clean = string.gsub(tostring(name or ""), "[^%w%-_ ]", "")
	clean = string.match(clean, "^%s*(.-)%s*$")
	return clean ~= "" and clean or nil
end

-- hasFiles: true when the executor exposes writefile/readfile; otherwise configs live in Library.Extras.Memory for the session.
local function hasFiles()
	return typeof(writefile) == "function" and typeof(readfile) == "function"
end

-- Returns { [flag] = serialized value } for every element that has a Flag.
function Window:GetConfig()
	local config = {}
	for flag, element in pairs(self.Flags) do
		if typeof(element.Serialize) == "function" then
			local ok, value = pcall(element.Serialize, element)
			if ok then
				config[flag] = value
			end
		end
	end
	return config
end

-- Applies a table produced by GetConfig (callbacks fire so features update).
function Window:ApplyConfig(config)
	for flag, value in pairs(config or {}) do
		local element = self.Flags[flag]
		if element and typeof(element.Deserialize) == "function" then
			local ok, err = pcall(element.Deserialize, element, value)
			if not ok then
				warn("[RAMPAGEUILIBRARY] Could not apply '" .. tostring(flag) .. "': " .. tostring(err))
			end
		end
	end
end

-- Saves the current flags as <ConfigFolder>/<name>.json (or in memory when the executor has no file API).
function Window:SaveConfig(name)
	local clean = cleanName(name)
	if not clean then
		return false, "Invalid config name"
	end
	local json = HttpService:JSONEncode(self:GetConfig())
	if hasFiles() then
		return pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(self.ConfigFolder) then
				makefolder(self.ConfigFolder)
			end
			writefile(self.ConfigFolder .. "/" .. clean .. ".json", json)
		end)
	end
	local store = Library.Extras.Memory[self.ConfigFolder] or {}
	Library.Extras.Memory[self.ConfigFolder] = store
	store[clean] = json
	return true
end

function Window:LoadConfig(name)
	local clean = cleanName(name)
	if not clean then
		return false, "Invalid config name"
	end
	local json
	if hasFiles() then
		local path = self.ConfigFolder .. "/" .. clean .. ".json"
		local ok, content = pcall(function()
			if typeof(isfile) == "function" and not isfile(path) then
				return nil
			end
			return readfile(path)
		end)
		json = ok and content or nil
	else
		local store = Library.Extras.Memory[self.ConfigFolder]
		json = store and store[clean]
	end
	if not json then
		return false, "Config not found"
	end
	local ok, config = pcall(function()
		return HttpService:JSONDecode(json)
	end)
	if not ok or typeof(config) ~= "table" then
		return false, "Config file is corrupted"
	end
	self:ApplyConfig(config)
	return true
end

function Window:DeleteConfig(name)
	local clean = cleanName(name)
	if not clean then
		return false, "Invalid config name"
	end
	if hasFiles() and typeof(delfile) == "function" then
		return pcall(function()
			delfile(self.ConfigFolder .. "/" .. clean .. ".json")
		end)
	end
	local store = Library.Extras.Memory[self.ConfigFolder]
	if store and store[clean] then
		store[clean] = nil
		return true
	end
	return false, "Config not found"
end

-- Returns a sorted array of saved config names.
function Window:ListConfigs()
	local names = {}
	if hasFiles() and typeof(listfiles) == "function" then
		pcall(function()
			if typeof(isfolder) == "function" and not isfolder(self.ConfigFolder) then
				return
			end
			for _, path in ipairs(listfiles(self.ConfigFolder)) do
				local found = string.match(path, "([^/\\]+)%.json$")
				if found then
					table.insert(names, found)
				end
			end
		end)
	else
		for name in pairs(Library.Extras.Memory[self.ConfigFolder] or {}) do
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

-- Adds a ready-made tab to save, load and delete configs, rebind the menu key and unload the UI.
function Window:AddConfigTab(name)
	local tab = self:AddTab(name or "Config", { Icon = "save" })
	local page = tab:AddPage("Configs", { Columns = 2 })

	local cfg = page:AddSection("Configs", { Column = 1 })
	local nameBox = cfg:AddTextBox({ Name = "Config Name", Placeholder = "my config" })
	local dropdown = cfg:AddDropdown({ Name = "Saved Configs", Options = self:ListConfigs(), Search = true, MaxVisible = 5 })
	local function refresh()
		dropdown:SetOptions(self:ListConfigs())
	end
	-- The typed name wins; otherwise the selected one.
	local function target()
		local typed = nameBox:Get()
		if typed ~= "" then
			return typed
		end
		return dropdown:Get()
	end
	local function report(ok, err, okMessage)
		Library:Notify({
			Title = "Config",
			Content = ok and okMessage or tostring(err or "Something went wrong."),
			Type = ok and "success" or "error",
		})
	end

	cfg:AddButton({ Name = "Save", Text = "Save", Callback = function()
		local chosen = target()
		if not chosen then
			Library:Notify({ Title = "Config", Content = "Type a name or select a config first.", Type = "warning" })
			return
		end
		local ok, err = self:SaveConfig(chosen)
		report(ok, err, "Saved '" .. chosen .. "'.")
		refresh()
	end })
	cfg:AddButton({ Name = "Load", Text = "Load", Callback = function()
		local chosen = target()
		if not chosen then
			Library:Notify({ Title = "Config", Content = "Type a name or select a config first.", Type = "warning" })
			return
		end
		local ok, err = self:LoadConfig(chosen)
		report(ok, err, "Loaded '" .. chosen .. "'.")
	end })
	cfg:AddButton({ Name = "Delete", Text = "Delete", Callback = function()
		local chosen = target()
		if not chosen then
			Library:Notify({ Title = "Config", Content = "Type a name or select a config first.", Type = "warning" })
			return
		end
		Library:Dialog({
			Title = "Delete config?",
			Content = "'" .. chosen .. "' will be permanently removed.",
			Buttons = {
				{ Text = "Cancel" },
				{ Text = "Delete", Callback = function()
					local ok, err = self:DeleteConfig(chosen)
					report(ok, err, "Deleted '" .. chosen .. "'.")
					dropdown:Set(nil, true)
					refresh()
				end },
			},
		})
	end })
	cfg:AddButton({ Name = "Refresh List", Text = "Refresh", Callback = refresh })

	local ui = page:AddSection("Interface", { Column = 2 })
	local menuKey
	menuKey = ui:AddKeybind({
		Name = "Menu Key",
		Default = self.ToggleKey,
		Mode = "Press",
		Flag = "menu_key",
		Tooltip = "Key that shows/hides this window",
		OnChanged = function(bind)
			if bind.EnumType == Enum.KeyCode and bind ~= Enum.KeyCode.Unknown then
				self.ToggleKey = bind
			else
				menuKey:Set(self.ToggleKey, true) -- only keyboard keys can open the menu
			end
		end,
	})
	ui:AddButton({ Name = "Unload UI", Text = "Unload", Callback = function()
		Library:Dialog({
			Title = "Unload interface?",
			Content = "This removes the whole interface until you execute the script again.",
			Buttons = {
				{ Text = "Cancel" },
				{ Text = "Unload", Callback = function()
					Library:Unload()
				end },
			},
		})
	end })
	ui:AddParagraph({
		Title = "Storage",
		Content = hasFiles() and ("Configs are saved in the <b>" .. self.ConfigFolder .. "</b> folder.")
			or "Your executor has no file API, so configs only last for this session.",
	})
	return tab
end

-- ====================================================================
-- Theme tab (user-selectable UI colors)
-- ====================================================================

-- Adds a tab with a color picker per UI color (applied live), a preset dropdown and the window opacity.
-- Every picker has a Flag ("theme_accent", ...), so colors are saved/loaded with the configs.
function Window:AddThemeTab(name)
	local tab = self:AddTab(name or "Theme", { Icon = "palette" })
	local page = tab:AddPage("Colors", { Columns = 2 })
	local colors = page:AddSection("UI Colors", { Column = 1, Icon = "palette" })
	self._themePickers = {}
	for _, key in ipairs(Library.ThemeKeys) do
		self._themePickers[key] = colors:AddColorPicker({
			Name = (string.gsub(key, "(%l)(%u)", "%1 %2")), Default = Theme[key], Flag = "theme_" .. string.lower(key),
			Callback = function(color)
				Library:SetThemeColor(key, color)
			end,
		})
	end

	local presets = page:AddSection("Presets", { Column = 2, Icon = "swatch-book" })
	local names = {}
	for presetName in pairs(Library.Themes) do
		table.insert(names, presetName)
	end
	table.sort(names)
	presets:AddDropdown({
		Name = "Preset", Options = names,
		Callback = function(value)
			Library:ApplyTheme(value)
		end,
	})
	local opacity
	presets:AddButton({
		Name = "Default colors", Text = "Reset",
		Callback = function()
			Library:ApplyTheme("Default")
			Library:SetOpacity(85)
			if opacity then
				opacity:Set(85, true)
			end
		end,
	})
	-- Applies to every window (main window + child panels).
	opacity = presets:AddSlider({
		Name = "Window Opacity", Min = 40, Max = 100, Default = Library.Opacity, Increment = 1, Suffix = "%", Flag = "theme_opacity",
		Callback = function(value)
			Library:SetOpacity(value)
		end,
	})
	presets:AddParagraph({
		Title = "Info",
		Content = "Colors and opacity apply to the main window and to every child panel.",
	})
	self._themeOpacity = opacity

	-- Saved (custom) themes: stored as <ConfigFolder>/themes/<name>.json, or in memory without a file API.
	local saved = page:AddSection("Saved Themes", { Column = 2, Icon = "save" })
	local nameBox = saved:AddTextBox({ Name = "Theme Name", Placeholder = "my theme" })
	local list = saved:AddDropdown({ Name = "My Themes", Options = self:ListThemes(), Search = true, MaxVisible = 5 })
	local function refreshThemes()
		list:SetOptions(self:ListThemes())
	end
	-- The typed name wins; otherwise the selected one.
	local function chosen()
		local typed = cleanName(nameBox:Get())
		if typed then
			return typed
		end
		return list:Get()
	end
	local function report(ok, err, okMessage)
		Library:Notify({
			Title = "Theme",
			Content = ok and okMessage or tostring(err or "Something went wrong."),
			Type = ok and "success" or "error",
		})
	end
	local function needName()
		Library:Notify({ Title = "Theme", Content = "Type a name or select a theme first.", Type = "warning" })
	end
	saved:AddButton({ Name = "Save Theme", Text = "Save", Callback = function()
		local target = chosen()
		if not target then
			needName()
			return
		end
		local ok, err = self:SaveTheme(target)
		report(ok, err, "Saved theme '" .. target .. "'.")
		refreshThemes()
		if ok then
			list:Set(target, true)
		end
	end })
	saved:AddButton({ Name = "Load Theme", Text = "Load", Callback = function()
		local target = chosen()
		if not target then
			needName()
			return
		end
		local ok, err = self:LoadTheme(target)
		report(ok, err, "Loaded theme '" .. target .. "'.")
	end })
	saved:AddButton({ Name = "Delete Theme", Text = "Delete", Callback = function()
		local target = chosen()
		if not target then
			needName()
			return
		end
		Library:Dialog({
			Title = "Delete theme?",
			Content = "'" .. target .. "' will be permanently removed.",
			Buttons = {
				{ Text = "Cancel" },
				{ Text = "Delete", Callback = function()
					local ok, err = self:DeleteTheme(target)
					report(ok, err, "Deleted theme '" .. target .. "'.")
					list:Set(nil, true)
					refreshThemes()
				end },
			},
		})
	end })
	saved:AddButton({ Name = "Refresh List", Text = "Refresh", Callback = refreshThemes })
	return tab
end

-- ---- Saved themes API ------------------------------------------------
local function themeFolder(window)
	return window.ConfigFolder .. "/themes"
end

local function colorToHex(c)
	return string.format("#%02X%02X%02X", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

local function hexToColor(text)
	local clean = string.gsub(tostring(text), "[#%s]", "")
	if #clean == 6 then
		local r, g, b = tonumber(clean:sub(1, 2), 16), tonumber(clean:sub(3, 4), 16), tonumber(clean:sub(5, 6), 16)
		if r and g and b then
			return Color3.fromRGB(r, g, b)
		end
	end
	return nil
end

-- Returns { Colors = { Accent = "#RRGGBB", ... }, Opacity = n } for the active theme.
function Window:GetTheme()
	local data = { Colors = {}, Opacity = Library.Opacity }
	for _, key in ipairs(Library.ThemeKeys) do
		data.Colors[key] = colorToHex(Theme[key])
	end
	return data
end

-- Applies a table produced by GetTheme (missing keys keep their current color).
function Window:ApplyThemeData(data)
	if typeof(data) ~= "table" then
		return false
	end
	local colors = {}
	for _, key in ipairs(Library.ThemeKeys) do
		local parsed = typeof(data.Colors) == "table" and hexToColor(data.Colors[key])
		colors[key] = parsed or Theme[key]
	end
	Library:ApplyTheme(colors)
	if tonumber(data.Opacity) then
		Library:SetOpacity(data.Opacity)
		if self._themeOpacity then
			self._themeOpacity:Set(Library.Opacity, true)
		end
	end
	return true
end

function Window:SaveTheme(name)
	local clean = cleanName(name)
	if not clean then
		return false, "Invalid theme name"
	end
	local json = HttpService:JSONEncode(self:GetTheme())
	if hasFiles() then
		return pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" then
				if not isfolder(self.ConfigFolder) then
					makefolder(self.ConfigFolder)
				end
				if not isfolder(themeFolder(self)) then
					makefolder(themeFolder(self))
				end
			end
			writefile(themeFolder(self) .. "/" .. clean .. ".json", json)
		end)
	end
	local store = Library.Extras.Memory[themeFolder(self)] or {}
	Library.Extras.Memory[themeFolder(self)] = store
	store[clean] = json
	return true
end

function Window:LoadTheme(name)
	local clean = cleanName(name)
	if not clean then
		return false, "Invalid theme name"
	end
	local json
	if hasFiles() then
		local path = themeFolder(self) .. "/" .. clean .. ".json"
		local ok, content = pcall(function()
			if typeof(isfile) == "function" and not isfile(path) then
				return nil
			end
			return readfile(path)
		end)
		json = ok and content or nil
	else
		local store = Library.Extras.Memory[themeFolder(self)]
		json = store and store[clean]
	end
	if not json then
		return false, "Theme not found"
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(json)
	end)
	if not ok or typeof(data) ~= "table" then
		return false, "Theme file is corrupted"
	end
	self:ApplyThemeData(data)
	return true
end

function Window:DeleteTheme(name)
	local clean = cleanName(name)
	if not clean then
		return false, "Invalid theme name"
	end
	if hasFiles() and typeof(delfile) == "function" then
		return pcall(function()
			delfile(themeFolder(self) .. "/" .. clean .. ".json")
		end)
	end
	local store = Library.Extras.Memory[themeFolder(self)]
	if store and store[clean] then
		store[clean] = nil
		return true
	end
	return false, "Theme not found"
end

-- Sorted array of saved theme names.
function Window:ListThemes()
	local names = {}
	if hasFiles() and typeof(listfiles) == "function" then
		pcall(function()
			if typeof(isfolder) == "function" and not isfolder(themeFolder(self)) then
				return
			end
			for _, path in ipairs(listfiles(themeFolder(self))) do
				local found = string.match(path, "([^/\\]+)%.json$")
				if found then
					table.insert(names, found)
				end
			end
		end)
	else
		for name in pairs(Library.Extras.Memory[themeFolder(self)] or {}) do
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

-- ====================================================================
-- Child windows as elements
-- ====================================================================

-- Adds a toggle that opens/closes a child window (created on first use) plus a "Hide with menu" toggle.
-- opts: Name, Title, Size, Position, Icon (row icon), WindowIcon, Follow (default true), Flag, Tooltip,
--       Build(childWindow) -> fill the child with tabs/sections.
-- Returns { GetWindow, Open, Close, Toggle, SetFollow, Destroy }.
function Section:AddChildWindow(opts)
	opts = opts or {}
	local parentWindow = self.Window
	local child, toggle
	local follow = opts.Follow ~= false

	local function ensure()
		if child and child.Gui and child.Gui.Parent then
			return child
		end
		child = parentWindow:CreateChild({
			Name = opts.Name, Title = opts.Title or opts.Name, Size = opts.Size, Position = opts.Position,
			Icon = opts.WindowIcon, FollowParent = follow, Visible = false,
		})
		child:OnVisible(function(state)
			if toggle then
				toggle:Set(state, true)
			end
		end)
		safe(opts.Build, child)
		return child
	end

	toggle = self:AddToggle({
		Name = opts.Name or "Window", Icon = opts.Icon, Tooltip = opts.Tooltip, Flag = opts.Flag, Default = false,
		Callback = function(state)
			ensure():SetVisible(state)
		end,
	})
	local followToggle = self:AddToggle({
		Name = "Hide with menu", Default = follow, Tooltip = "On: closes together with the menu. Off: stays on screen when the menu is hidden.",
		Flag = opts.Flag and (opts.Flag .. "_follow") or nil,
		Callback = function(state)
			follow = state
			if child then
				child:SetFollowParent(state)
			end
		end,
	})

	local api = {}
	function api:GetWindow()
		return child
	end
	function api:Open()
		ensure():SetVisible(true)
	end
	function api:Close()
		if child then
			child:SetVisible(false)
		end
	end
	function api:Toggle()
		ensure():SetVisible(not child.Wanted)
	end
	function api:SetFollow(state)
		followToggle:Set(state)
	end
	function api:Destroy()
		if child then
			child:Destroy()
			child = nil
		end
		toggle:Destroy()
		followToggle:Destroy()
	end
	return api
end

-- ====================================================================
-- Library-level API
-- ====================================================================

-- Creates the main window.
-- opts: Name (ScreenGui name), Title (text on the top-left), Size (UDim2, default 640x360),
--       ToggleKey (Enum.KeyCode, default RightShift), Theme (preset name or color table),
--       Resizable (default true), ConfigFolder (default "RAMPAGEUILIBRARY")
function Library:CreateWindow(opts)
	opts = opts or {}

	-- Apply the theme before any element is built (child windows keep the live theme).
	if not opts.Parent then
		applyTheme(opts.Theme)
	end

	-- Window state: Tabs (ordered), Connections (disconnected on Destroy), Flags (flag -> element, used by configs), Popup (open dropdown/picker),
	-- Listening (a keybind is capturing input), Wanted/Open (requested vs effective visibility), Children/ParentWindow (child window tree).
	local window = setmetatable({
		Tabs = {}, Connections = {}, Flags = {}, Popup = nil, Listening = false,
		Children = {}, ParentWindow = opts.Parent, FollowParent = opts.FollowParent ~= false, Wanted = false,
		_listeners = {}, UnlockMouse = opts.UnlockMouse ~= false,
		MinSize = opts.MinSize or (opts.Parent and Vector2.new(260, 180) or Vector2.new(460, 280)),
		ToggleKey = opts.ToggleKey or (opts.Parent and Enum.KeyCode.Unknown or Enum.KeyCode.RightShift),
		ConfigFolder = opts.ConfigFolder or "RAMPAGEUILIBRARY",
	}, Window)

	local gui = new("ScreenGui", {
		Name = opts.Name or "RAMPAGEUILIBRARY", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true,
		DisplayOrder = opts.Parent and (opts.Parent.Gui.DisplayOrder + 1) or 0,
	}, getGuiParent())
	window.Gui = gui

	-- CanvasGroup lets the whole window fade (GroupTransparency) during the open/close animation.
	local main = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = opts.Position or UDim2.fromScale(0.5, 0.5),
		Size = opts.Size or (opts.Parent and UDim2.fromOffset(340, 260) or UDim2.fromOffset(640, 360)),
		BackgroundColor3 = Theme.Background, BackgroundTransparency = 1 - Library.Opacity / 100, BorderSizePixel = 0, GroupTransparency = 1,
		Visible = false,
	}, gui)
	corner(main, 4)
	stroke(main, Theme.Stroke, 0.4)
	window.Main = main
	window.UIScale = new("UIScale", { Scale = 0.92 }, main)
	window.Open = false
	window.CursorEnabled = opts.Cursor ~= false
	if opts.CursorStyle then
		Cursor.Style = opts.CursorStyle
	end
	if window.CursorEnabled then
		Library.Extras.CursorWanted = true
	end
	if window.UnlockMouse then
		Library.Extras.GuardWanted = true
	end
	if opts.Parent then
		table.insert(opts.Parent.Children, window)
	end

	-- Tooltip (shared by every element of this window).
	window.Tip = new("Frame", {
		Visible = false, ZIndex = 300, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Theme.Background, BorderSizePixel = 0,
	}, gui)
	corner(window.Tip, 4)
	stroke(window.Tip, Theme.Stroke, 0.3)
	padding(window.Tip, 6, 6, 4, 4)
	window.TipLabel = new("TextLabel", {
		AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
		Text = "", TextSize = 10, TextColor3 = Theme.Text, ZIndex = 300,
	}, window.Tip)

	-- Top bar: title (left), tabs (center), close button (right). Also the drag handle.
	local top = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, main)
	window.Top = top
	local titleX = 12
	if opts.Icon and opts.Icon ~= "" then
		icon(top, opts.Icon, {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(16, 16),
			ImageColor3 = Theme.Accent,
		})
		titleX = 34
	end
	window.TitleLabel = new("TextLabel", {
		Position = UDim2.fromOffset(titleX, 0), Size = UDim2.new(0.2, 0, 1, 0), BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(opts.Title or ""), TextSize = 12, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, top)
	local tabHolder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	}, top)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabHolder)
	window.TopBar = tabHolder
	window:_connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		window:_queueFit()
	end)
	window:_connect(tabHolder:FindFirstChildOfClass("UIListLayout"):GetPropertyChangedSignal("AbsoluteContentSize"), function()
		window:_queueFit()
	end)
	-- Sliding underline that follows the selected tab.
	window.Indicator = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(0, 38), Size = UDim2.fromOffset(0, 2),
		BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Visible = false, ZIndex = 2,
	}, top)
	corner(window.Indicator, 1)
	new("Frame", {
		Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, top)
	local close = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1,
		Font = Theme.Font, Text = "X", TextSize = 11, TextColor3 = Theme.TextDim, AutoButtonColor = false, ZIndex = 3,
	}, top)
	local closeIcon = icon(close, "x", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14),
		ImageColor3 = Theme.TextDim, ZIndex = 3,
	}, function(ok)
		if ok then
			close.Text = ""
		end
	end)
	pressable(close, 0.85)
	close.MouseEnter:Connect(function()
		tween(close, { TextColor3 = Color3.fromRGB(230, 70, 70) })
		tween(closeIcon, { ImageColor3 = Color3.fromRGB(230, 70, 70) })
		tweenEx(closeIcon, { Rotation = 90 }, 0.25, Enum.EasingStyle.Back)
	end)
	close.MouseLeave:Connect(function()
		tween(close, { TextColor3 = Theme.TextDim })
		tween(closeIcon, { ImageColor3 = Theme.TextDim })
		tweenEx(closeIcon, { Rotation = 0 }, 0.25)
	end)
	close.MouseButton1Click:Connect(function()
		window:SetVisible(false)
	end)

	window.Content = new("Frame", {
		Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1,
	}, main)
	-- Transparent cover used for the page/tab fade-in effect (never blocks input).
	window.Cover = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Background, BackgroundTransparency = 1, BorderSizePixel = 0,
		ZIndex = 50,
	}, window.Content)

	-- Window dragging.
	local dragging, dragStart, startPosition
	window:_connect(top.InputBegan, function(input)
		if isPointerDown(input) then
			dragging, dragStart, startPosition = true, input.Position, main.Position
			window:ClosePopup()
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragging and isPointerMove(input) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(
				startPosition.X.Scale, startPosition.X.Offset + delta.X,
				startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
			)
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if isPointerDown(input) then
			dragging = false
		end
	end)

	-- Resize grip (bottom-right corner).
	if opts.Resizable ~= false then
		local grip = new("TextButton", {
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5,
		}, main)
		for _, dot in ipairs({ { 12, 12 }, { 8, 12 }, { 12, 8 } }) do
			new("Frame", {
				Position = UDim2.fromOffset(dot[1], dot[2]), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.TextDim,
				BorderSizePixel = 0, ZIndex = 5,
			}, grip)
		end
		local resizing, startMouse, startSize, startPos
		grip.InputBegan:Connect(function(input)
			if isPointerDown(input) then
				resizing = true
				startMouse = UserInputService:GetMouseLocation()
				startSize, startPos = main.AbsoluteSize, main.Position
				window:ClosePopup()
			end
		end)
		window:_connect(UserInputService.InputChanged, function(input)
			if resizing and isPointerMove(input) then
				local delta = UserInputService:GetMouseLocation() - startMouse
				local minW, minH = window:_minSize()
				local screen = gui.AbsoluteSize
				local width = math.clamp(startSize.X + delta.X, minW, math.max(minW, screen.X - 16))
				local height = math.clamp(startSize.Y + delta.Y, minH, math.max(minH, screen.Y - 16))
				main.Size = UDim2.fromOffset(width, height)
				-- The window is center-anchored, so shift it to keep the top-left corner fixed.
				main.Position = UDim2.new(
					startPos.X.Scale, startPos.X.Offset + (width - startSize.X) / 2,
					startPos.Y.Scale, startPos.Y.Offset + (height - startSize.Y) / 2
				)
			end
		end)
		window:_connect(UserInputService.InputEnded, function(input)
			if isPointerDown(input) then
				resizing = false
			end
		end)
	end

	-- Clicking outside the open popup (and its anchor) closes it.
	window:_connect(UserInputService.InputBegan, function(input)
		if isPointerDown(input) and window.Popup then
			local position = mouseIn(window.Gui)
			if not inside(window.Popup.Frame, position) and not inside(window.Popup.Anchor, position) then
				window:ClosePopup()
			end
		end
	end)

	-- Show/hide hotkey (ignored while typing in a TextBox/chat or while a keybind is listening).
	window:_connect(UserInputService.InputBegan, function(input, processed)
		if processed or window.Listening then
			return
		end
		if window.ToggleKey ~= Enum.KeyCode.Unknown and input.KeyCode == window.ToggleKey then
			window:SetVisible(not window.Wanted)
		end
	end)

	table.insert(Library.Windows, window)
	-- Opening animation (deferred one frame so tabs added right after CreateWindow are laid out first).
	window:_queueFit()
	if opts.Visible ~= false then
		task.defer(function()
			if gui.Parent then
				window:SetVisible(true)
			end
		end)
	end
	return window
end

-- ====================================================================
-- Notifications
-- ====================================================================
-- notifyCounter: increasing LayoutOrder so newer toasts stack below older ones.
local notifyCounter = 0

-- getNotifyHost: lazily creates the shared ScreenGui + bottom-anchored list that holds every toast.
local function getNotifyHost()
	local host = Library.Extras.NotifyHost
	if host and host.Parent then
		return host
	end
	local notifyGui = new("ScreenGui", {
		Name = "RAMPAGEUILIBRARY_Notifications", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	host = new("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(260, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, notifyGui)
	new("UIListLayout", {
		Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom,
	}, host)
	Library.Extras.NotifyGui = notifyGui
	Library.Extras.NotifyHost = host
	return host
end

-- Shows a toast in the bottom-right corner. Click it to dismiss.
-- opts: Title, Content, Duration (seconds, default 4), Type ("info"|"success"|"warning"|"error")
function Library:Notify(opts)
	opts = opts or {}
	local host = getNotifyHost()
	local colors = {
		info = Color3.fromRGB(80, 150, 255), success = Color3.fromRGB(34, 190, 90),
		warning = Color3.fromRGB(240, 180, 40), error = Color3.fromRGB(230, 70, 70),
	}
	local icons = { info = "info", success = "circle-check", warning = "triangle-alert", error = "circle-x" }
	local kind = colors[string.lower(opts.Type or "info")] and string.lower(opts.Type or "info") or "info"
	local accent = colors[kind]
	local duration = opts.Duration or 4
	notifyCounter += 1

	local wrapper = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = notifyCounter,
	}, host)
	local card = new("Frame", {
		Position = UDim2.fromOffset(280, 0), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Background, BackgroundTransparency = 0.08, BorderSizePixel = 0,
	}, wrapper)
	corner(card, 4)
	stroke(card, Theme.Stroke, 0.4)
	local bar = new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = accent, BorderSizePixel = 0 }, card)
	corner(bar, 2)
	local body = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, card)
	padding(body, 14, 8, 6, 10)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, body)
	local titleRow = new("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = 0 }, body)
	local titleLabel = new("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Font = Theme.Font, Text = string.upper(opts.Title or "Notice"),
		TextSize = 11, TextColor3 = accent, TextXAlignment = Enum.TextXAlignment.Left,
	}, titleRow)
	local titleIcon
	titleIcon = icon(titleRow, opts.Icon or icons[kind], {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(13, 13),
		ImageColor3 = accent, Visible = false,
	}, function(ok)
		-- Make room for the icon only when it actually loaded.
		titleIcon.Visible = ok
		if ok then
			titleLabel.Position = UDim2.fromOffset(18, 0)
			titleLabel.Size = UDim2.new(1, -18, 1, 0)
		end
	end)
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = Enum.Font.Gotham,
		Text = tostring(opts.Content or ""), RichText = true, TextSize = 11, TextColor3 = Theme.Text, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 1,
	}, body)
	local timer = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = accent, BackgroundTransparency = 0.4, BorderSizePixel = 0,
	}, card)
	local click = new("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5,
	}, card)

	local closed = false
	local function dismiss()
		if closed then
			return
		end
		closed = true
		local slide = tweenEx(card, { Position = UDim2.fromOffset(300, 0) }, 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		slide.Completed:Connect(function()
			-- Collapse the slot so the notifications above slide down smoothly.
			wrapper.AutomaticSize = Enum.AutomaticSize.None
			wrapper.ClipsDescendants = true
			wrapper.Size = UDim2.new(1, 0, 0, wrapper.AbsoluteSize.Y)
			local collapse = tweenEx(wrapper, { Size = UDim2.new(1, 0, 0, 0) }, 0.2)
			collapse.Completed:Connect(function()
				wrapper:Destroy()
			end)
		end)
	end
	click.MouseButton1Click:Connect(dismiss)

	tweenEx(card, { Position = UDim2.fromOffset(0, 0) }, 0.45, Enum.EasingStyle.Back)
	tween(timer, { Size = UDim2.new(0, 0, 0, 2) }, duration).Completed:Connect(dismiss)
	return { Dismiss = dismiss }
end

-- ====================================================================
-- Dialog
-- ====================================================================

-- Modal dialog with buttons. Every button closes the dialog, then runs its Callback.
-- opts: Title, Content, Buttons = { { Text, Callback } }  (default: a single "OK")
function Library:Dialog(opts)
	opts = opts or {}
	local dialogGui = new("ScreenGui", {
		Name = "RAMPAGEUILIBRARY_Dialog", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	table.insert(Library.Extras.Dialogs, dialogGui)
	Library.Extras.CursorWanted = Library.Extras.CursorWanted or #Library.Windows > 0
	Library:_refreshCursor()

	-- Full-screen dimmer that also swallows clicks so the UI behind cannot be used.
	local dim = new("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, Active = true, NoTheme = true,
	}, dialogGui)
	tween(dim, { BackgroundTransparency = 0.5 }, 0.2)

	local box = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(320, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Background, BorderSizePixel = 0,
	}, dialogGui)
	corner(box, 4)
	stroke(box, Theme.Stroke, 0.3)
	padding(box, 14, 14, 12, 12)
	local boxScale = new("UIScale", { Scale = 0.85 }, box)
	tweenEx(boxScale, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
	Library.Extras.CursorWanted = Library.Extras.CursorWanted or #Library.Windows > 0
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, box)
	local dialogTitleRow = new("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = 1 }, box)
	local dialogIcon
	dialogIcon = icon(dialogTitleRow, opts.Icon, {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(15, 15),
		ImageColor3 = Theme.Accent, Visible = false,
	}, function(ok)
		dialogIcon.Visible = ok
	end)
	local dialogTitle = new("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Font = Theme.Font, Text = string.upper(opts.Title or "Dialog"),
		TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
	}, dialogTitleRow)
	if opts.Icon and opts.Icon ~= "" then
		dialogTitle.Position = UDim2.fromOffset(20, 0)
		dialogTitle.Size = UDim2.new(1, -20, 1, 0)
	end
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = Enum.Font.Gotham,
		Text = tostring(opts.Content or ""), RichText = true, TextSize = 11, TextColor3 = Theme.TextDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2,
	}, box)
	-- Optional text input (opts.Input = { Default, Placeholder }). Button callbacks receive its text.
	local inputBox, confirmAction
	if typeof(opts.Input) == "table" then
		inputBox = new("TextBox", {
			Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = Theme.Off, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Theme.Text,
			PlaceholderText = opts.Input.Placeholder or "", PlaceholderColor3 = Theme.TextDim, Text = tostring(opts.Input.Default or ""),
			ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3,
		}, box)
		corner(inputBox, 4)
		padding(inputBox, 8, 8)
		inputBox.FocusLost:Connect(function(enterPressed)
			if enterPressed and confirmAction then
				confirmAction()
			end
		end)
		task.defer(function()
			if inputBox.Parent then
				inputBox:CaptureFocus()
			end
		end)
	end
	local buttonRow = new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 4 }, box)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
	}, buttonRow)

	local api = {}
	function api:Close()
		local index = table.find(Library.Extras.Dialogs, dialogGui)
		if not index then
			return
		end
		table.remove(Library.Extras.Dialogs, index)
		Library:_refreshCursor()
		tweenEx(dim, { BackgroundTransparency = 1 }, 0.18, Enum.EasingStyle.Quad)
		tweenEx(boxScale, { Scale = 0.88 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.2, function()
			dialogGui:Destroy()
		end)
	end

	local buttons = opts.Buttons
	if typeof(buttons) ~= "table" or #buttons == 0 then
		buttons = { { Text = "OK" } }
	end
	for index, info in ipairs(buttons) do
		local primary = index == #buttons
		local text = tostring(info.Text or "OK")
		local button = new("TextButton", {
			Size = UDim2.fromOffset(math.max(64, #text * 8 + 22), 22), BackgroundColor3 = primary and Theme.Selected or Theme.Off,
			Font = Theme.Font, Text = string.upper(text), TextSize = 9, TextColor3 = primary and Theme.OnSelected or Theme.Text,
			AutoButtonColor = false, LayoutOrder = index,
		}, buttonRow)
		corner(button, 11)
		pressable(button)
		button.MouseEnter:Connect(function()
			tween(button, { BackgroundColor3 = primary and Theme.Accent or Theme.RowAlt })
		end)
		button.MouseLeave:Connect(function()
			tween(button, { BackgroundColor3 = primary and Theme.Selected or Theme.Off })
		end)
		local function activate()
			api:Close()
			safe(info.Callback, inputBox and inputBox.Text or nil)
		end
		if primary then
			confirmAction = activate
		end
		button.MouseButton1Click:Connect(activate)
	end
	api.Box = inputBox
	return api
end

-- Text prompt: a dialog with one text box. opts: Title, Content, Default, Placeholder, ConfirmText, CancelText, Icon, Callback(text)
function Library:Prompt(opts)
	opts = opts or {}
	return Library:Dialog({
		Title = opts.Title, Content = opts.Content or "", Icon = opts.Icon,
		Input = { Default = opts.Default, Placeholder = opts.Placeholder },
		Buttons = {
			{ Text = opts.CancelText or "Cancel" },
			{ Text = opts.ConfirmText or "OK", Callback = function(text)
				safe(opts.Callback, text)
			end },
		},
	})
end

-- ====================================================================
-- Context menu
-- ====================================================================
-- closeMenu: destroys the open context menu (if any) and its connections. Only one menu is open at a time.
local function closeMenu()
	local menu = Library.Extras.Menu
	if not menu then
		return
	end
	Library.Extras.Menu = nil
	for _, connection in ipairs(menu.Connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	if menu.Gui then
		pcall(function()
			menu.Gui:Destroy()
		end)
	end
end

function Library:CloseContextMenu()
	closeMenu()
end

-- True when a raw screen position (e.g. UserInputService:GetMouseLocation()) is over the open context menu.
function Library:PointInContextMenu(position)
	local menu = Library.Extras.Menu
	return menu ~= nil and menu.Contains(position)
end

-- Right-click menu at a screen position. opts:
--   Title      optional header line
--   Position   Vector2 (raw mouse position, default = current mouse position)
--   Items      array of { Text, Icon, Callback, Danger, Disabled, Items = { sub menu } }
--              or { Separator = true } or { Header = "text" }
-- Clicking outside or pressing Escape closes it. Returns { Close, Contains }.
function Library:ContextMenu(opts)
	opts = opts or {}
	closeMenu()
	local gui = new("ScreenGui", {
		Name = "RAMPAGEUILIBRARY_Menu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 220,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	local menu = { Gui = gui, Connections = {} }
	Library.Extras.Menu = menu

	local ROW, SEP, HEAD = 22, 7, 18
	local DANGER = Color3.fromRGB(235, 90, 90)
	local levels = {}

	local function screenSize()
		local size = gui.AbsoluteSize
		if size.X < 50 or size.Y < 50 then
			local camera = workspace.CurrentCamera
			size = camera and camera.ViewportSize or Vector2.new(1280, 720)
		end
		return size
	end

	local function closeFrom(level)
		for i = #levels, level, -1 do
			local frame = levels[i]
			levels[i] = nil
			if frame then
				frame:Destroy()
			end
		end
	end

	local build
	-- build: draws one menu level at (x, y) in ScreenGui space. altX = x to use instead when it would not fit on the right.
	build = function(items, x, y, level, altX, title)
		closeFrom(level)
		local list = {}
		if title and title ~= "" then
			table.insert(list, { Header = title })
		end
		for _, item in ipairs(items) do
			table.insert(list, item)
		end
		local width, height = 150, 6
		for _, item in ipairs(list) do
			if item.Separator then
				height += SEP
			elseif item.Header then
				height += HEAD
				width = math.max(width, #tostring(item.Header) * 6.6 + 24)
			else
				height += ROW
				width = math.max(width, #tostring(item.Text or "") * 6.2 + (item.Icon and 54 or 38) + (item.Items and 12 or 0))
			end
		end
		width = math.min(width, 280)
		local size = screenSize()
		if altX and x + width > size.X - 4 then
			x = altX - width
		end
		x = math.clamp(x, 4, math.max(size.X - width - 4, 4))
		y = math.clamp(y, 4, math.max(size.Y - height - 4, 4))

		local frame = new("Frame", {
			Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5)), Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = Theme.Background, BorderSizePixel = 0, ZIndex = level,
		}, gui)
		corner(frame, 4)
		stroke(frame, Theme.Stroke, 0.3)
		padding(frame, 3, 3, 3, 3)
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, frame)
		levels[level] = frame

		local hovered
		for index, item in ipairs(list) do
			if item.Separator then
				local holder = new("Frame", { Size = UDim2.new(1, 0, 0, SEP), BackgroundTransparency = 1, LayoutOrder = index, ZIndex = level }, frame)
				new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.new(1, -8, 0, 1),
					BackgroundColor3 = Theme.Stroke, BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = level,
				}, holder)
			elseif item.Header then
				local headLabel = new("TextLabel", {
					Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 1, Font = Theme.Font, Text = string.upper(tostring(item.Header)),
					TextSize = 10, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = index, ZIndex = level,
				}, frame)
				padding(headLabel, 6, 6)
			else
				local disabled = item.Disabled == true
				local row = new("TextButton", {
					Size = UDim2.new(1, 0, 0, ROW), LayoutOrder = index, BackgroundColor3 = Theme.RowAlt, BackgroundTransparency = 1,
					Text = "", AutoButtonColor = false, BorderSizePixel = 0, Active = not disabled, ZIndex = level,
				}, frame)
				corner(row, 3)
				local textX = 8
				local textColor = item.Danger and DANGER or (disabled and Theme.TextDim or Theme.Text)
				if item.Icon and item.Icon ~= "" then
					icon(row, item.Icon, {
						AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(12, 12),
						ImageColor3 = item.Danger and DANGER or Theme.TextDim, ZIndex = level,
					})
					textX = 24
				end
				new("TextLabel", {
					Position = UDim2.fromOffset(textX, 0), Size = UDim2.new(1, -(textX + (item.Items and 18 or 6)), 1, 0), BackgroundTransparency = 1,
					Font = Enum.Font.GothamMedium, Text = tostring(item.Text or ""), TextSize = 11, TextColor3 = textColor,
					TextTransparency = disabled and 0.4 or 0, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = level,
				}, row)
				if item.Items then
					new("TextLabel", {
						AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 0), Size = UDim2.fromOffset(10, ROW), BackgroundTransparency = 1,
						Font = Theme.Font, Text = ">", TextSize = 10, TextColor3 = Theme.TextDim, ZIndex = level,
					}, row)
				end
				local function openSub()
					local rowPos = row.AbsolutePosition - gui.AbsolutePosition
					build(item.Items, frame.AbsolutePosition.X - gui.AbsolutePosition.X + frame.AbsoluteSize.X - 2, rowPos.Y - 3, level + 1,
						frame.AbsolutePosition.X - gui.AbsolutePosition.X + 2)
				end
				row.MouseEnter:Connect(function()
					calibrate(row)
					if disabled then
						return
					end
					if hovered and hovered ~= row then
						hovered.BackgroundTransparency = 1
					end
					hovered = row
					row.BackgroundTransparency = 0
					if item.Items then
						openSub()
					else
						closeFrom(level + 1)
					end
				end)
				row.MouseButton1Click:Connect(function()
					if disabled then
						return
					end
					if item.Items then
						openSub()
					else
						closeMenu()
						safe(item.Callback)
					end
				end)
			end
		end
	end

	local origin = opts.Position or UserInputService:GetMouseLocation()
	origin = origin - guiOffset(gui)
	build(opts.Items or {}, origin.X + 2, origin.Y + 2, 1, nil, opts.Title)

	function menu.Contains(position)
		local local_ = position - guiOffset(gui)
		for _, frame in ipairs(levels) do
			if inside(frame, local_) then
				return true
			end
		end
		return false
	end

	-- Connected one frame later so the click that opened the menu does not close it right away.
	task.defer(function()
		if Library.Extras.Menu ~= menu then
			return
		end
		table.insert(menu.Connections, UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Escape then
				closeMenu()
				return
			end
			if isPointerDown(input) or input.UserInputType == Enum.UserInputType.MouseButton2 then
				if not menu.Contains(UserInputService:GetMouseLocation()) then
					closeMenu()
				end
			end
		end))
	end)

	return { Close = closeMenu, Contains = menu.Contains }
end

-- ====================================================================
-- Watermark
-- ====================================================================

-- Draggable badge (top-left by default) with an optional icon. Fades/slides in and out.
-- opts: Text, Icon (Lucide name/asset, default "zap"), Position (UDim2), Draggable (default true)
-- Returns { SetText, SetIcon, SetVisible, SetPosition, GetPosition, SetDraggable, Destroy }.
-- Dragging needs a free mouse, i.e. while the menu is open (the menu unlocks the mouse in first person).
function Library:CreateWatermark(opts)
	opts = opts or {}
	local markGui = new("ScreenGui", {
		Name = "RAMPAGEUILIBRARY_Watermark", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 90,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	table.insert(Library.Extras.Watermarks, markGui)

	local home = opts.Position or UDim2.fromOffset(10, 10)
	local frame = new("CanvasGroup", {
		Position = home + UDim2.fromOffset(0, -12), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.Background, BackgroundTransparency = 0.15, BorderSizePixel = 0, GroupTransparency = 1,
	}, markGui)
	corner(frame, 4)
	local border = stroke(frame, Theme.Accent, 0.3)
	local inner = new("Frame", {
		Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1,
	}, frame)
	padding(inner, 8, 8, 4, 4)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
	}, inner)
	local iconLabel
	iconLabel = icon(inner, opts.Icon or "zap", {
		Size = UDim2.fromOffset(14, 14), ImageColor3 = Theme.Accent, LayoutOrder = 0, Visible = false,
	}, function(ok)
		iconLabel.Visible = ok
	end)
	local label = new("TextLabel", {
		Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1, Font = Theme.Font,
		Text = tostring(opts.Text or ""), TextSize = 12, TextColor3 = Theme.Text, LayoutOrder = 1,
	}, inner)
	-- Invisible button on top: it receives the drag input (an Active button always gets it, a plain frame may not).
	local handle = new("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 10,
	}, frame)

	local api = {}
	local visible, alive, draggable = true, true, opts.Draggable ~= false
	local connections = {}

	local function show()
		markGui.Enabled = true
		tweenEx(frame, { GroupTransparency = 0 }, 0.3, Enum.EasingStyle.Quad)
		tweenEx(frame, { Position = home }, 0.45, Enum.EasingStyle.Back)
	end
	local function hide(after)
		tweenEx(frame, { GroupTransparency = 1 }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tweenEx(frame, { Position = home + UDim2.fromOffset(0, -12) }, 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.delay(0.26, function()
			if alive and not visible then
				markGui.Enabled = false
			end
			if after then
				after()
			end
		end)
	end

	local dragging, startMouse, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if draggable and isPointerDown(input) then
			dragging = true
			startMouse = UserInputService:GetMouseLocation()
			startPos = frame.AbsolutePosition - markGui.AbsolutePosition
			tween(border, { Transparency = 0 }, 0.12)
		end
	end)
	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if dragging and isPointerMove(input) then
			local delta = UserInputService:GetMouseLocation() - startMouse
			local screen, size = markGui.AbsoluteSize, frame.AbsoluteSize
			local x = math.clamp(startPos.X + delta.X, 0, math.max(screen.X - size.X, 0))
			local y = math.clamp(startPos.Y + delta.Y, 0, math.max(screen.Y - size.Y, 0))
			home = UDim2.fromOffset(x, y)
			frame.Position = home
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if dragging and isPointerDown(input) then
			dragging = false
			tween(border, { Transparency = 0.3 }, 0.2)
		end
	end))
	markGui.Destroying:Connect(function()
		alive = false
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		connections = {}
	end)

	function api:SetText(text)
		label.Text = tostring(text)
	end
	function api:SetIcon(name)
		Library:ApplyIcon(iconLabel, name, function(ok)
			iconLabel.Visible = ok
		end)
	end
	function api:SetDraggable(state)
		draggable = state and true or false
	end
	function api:SetVisible(state)
		state = state and true or false
		if state == visible then
			return
		end
		visible = state
		if state then
			show()
		else
			hide()
		end
	end
	function api:SetPosition(position)
		home = position
		tweenEx(frame, { Position = home }, 0.3)
	end
	function api:GetPosition()
		return home
	end
	function api:Destroy()
		local index = table.find(Library.Extras.Watermarks, markGui)
		if index then
			table.remove(Library.Extras.Watermarks, index)
		end
		visible = false
		hide(function()
			markGui:Destroy()
		end)
	end

	show()
	return api
end

-- ====================================================================
-- Unload
-- ====================================================================

-- Destroys every window, notification, dialog and watermark created by the library.
function Library:Unload()
	closeMenu()
	for _, window in ipairs(table.clone(self.Windows)) do
		pcall(function()
			window:Destroy()
		end)
	end
	for _, dialogGui in ipairs(table.clone(self.Extras.Dialogs)) do
		pcall(function()
			dialogGui:Destroy()
		end)
	end
	for _, markGui in ipairs(table.clone(self.Extras.Watermarks)) do
		pcall(function()
			markGui:Destroy()
		end)
	end
	self.Extras.Dialogs, self.Extras.Watermarks = {}, {}
	destroyCursor()
	if self.Extras.NotifyGui then
		pcall(function()
			self.Extras.NotifyGui:Destroy()
		end)
		self.Extras.NotifyGui, self.Extras.NotifyHost = nil, nil
	end
end

return Library

--- made by : l8z4
--- https://zyresrcs.github.io/procard/
--- https://discord.gg/cs7Jhuqaxd

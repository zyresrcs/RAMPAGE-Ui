
-- ====================================================================
-- Library-level API
-- ====================================================================

-- Creates the main window.
-- opts: Name (ScreenGui name), Title (text on the top-left), Size (UDim2, default 640x360),
--       ToggleKey (Enum.KeyCode, default RightShift), Theme (preset name or color table),
--       Resizable (default true), ConfigFolder (default "RAMPAGEUILIBRARY")
function Library:CreateWindow(opts)
	opts = opts or {}

	-- Apply the theme before any element is built.
	local preset = opts.Theme
	if typeof(preset) == "string" then
		preset = Library.Themes[preset]
	end
	if typeof(preset) == "table" then
		for key, value in pairs(preset) do
			Theme[key] = value
		end
	end

	local window = setmetatable({
		Tabs = {}, Connections = {}, Flags = {}, Popup = nil,
		ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift,
		ConfigFolder = opts.ConfigFolder or "RAMPAGEUILIBRARY",
	}, Window)

	local gui = new("ScreenGui", {
		Name = opts.Name or "RAMPAGEUILIBRARY", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true,
	}, getGuiParent())
	window.Gui = gui

	local main = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = opts.Size or UDim2.fromOffset(640, 360),
		BackgroundColor3 = Theme.Background, BackgroundTransparency = 0.15, BorderSizePixel = 0,
	}, gui)
	corner(main, 4)
	stroke(main, Theme.Stroke, 0.4)
	window.Main = main

	-- Top bar: title (left), tabs (center), close button (right). Also the drag handle.
	local top = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, main)
	window.TitleLabel = new("TextLabel", {
		Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.2, 0, 1, 0), BackgroundTransparency = 1, Font = Theme.Font,
		Text = string.upper(opts.Title or ""), TextSize = 12, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, top)
	local tabHolder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	}, top)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, tabHolder)
	window.TopBar = tabHolder
	new("Frame", {
		Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, top)
	local close = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1,
		Font = Theme.Font, Text = "X", TextSize = 11, TextColor3 = Theme.TextDim, AutoButtonColor = false,
	}, top)
	close.MouseEnter:Connect(function()
		tween(close, { TextColor3 = Theme.Text })
	end)
	close.MouseLeave:Connect(function()
		tween(close, { TextColor3 = Theme.TextDim })
	end)
	close.MouseButton1Click:Connect(function()
		window:SetVisible(false)
	end)

	window.Content = new("Frame", {
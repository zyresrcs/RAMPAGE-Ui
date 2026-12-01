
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

	local row = baseRow(self.Container, opts.Name, 0.36)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.new(0.5, 0, 0, 18),
		BackgroundColor3 = Theme.Off, Font = Theme.Font, TextSize = 9, TextColor3 = Theme.Text, AutoButtonColor = false,
		Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	corner(button, 9)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, button)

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
	local function render()
		button.Text = string.upper(describe())
	end
	-- Rebuilds the visible items (applies the search filter) and resizes the popup.
	local function refreshItems()
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local filter = searchBox and string.lower(searchBox.Text) or ""
		local count = 0
		for index, name in ipairs(options) do
			if filter == "" or string.find(string.lower(name), filter, 1, true) then

-- ====================================================================
-- Page (sub-tab)
-- ====================================================================
local Page = {}
Page.__index = Page

-- Adds a titled group of elements. opts: Column (1..Columns), Collapsible, Collapsed. A number is read as Column.
function Page:AddSection(title, opts)
	if typeof(opts) == "number" then
		opts = { Column = opts }
	end
	opts = opts or {}
	local section = setmetatable({}, Section)
	local column = self.Columns[math.clamp(opts.Column or 1, 1, #self.Columns)]

	-- outer = header + content, content = the frame elements are parented to.
	local outer = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, column)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, outer)
	local content = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1,
	}, outer)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, content)

	if title then
		local headerProps = {
			Size = UDim2.new(1, -8, 0, 16), BackgroundTransparency = 1, Font = Theme.Font, TextSize = 11,
			TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0, Text = string.upper(title),
		}
		if opts.Collapsible then
			local collapsed = opts.Collapsed == true
			headerProps.AutoButtonColor = false
			local header = new("TextButton", headerProps, outer)
			local function update()
				content.Visible = not collapsed
				header.Text = string.upper(title) .. (collapsed and "  [+]" or "  [-]")
			end
			header.MouseButton1Click:Connect(function()
				collapsed = not collapsed
				update()
			end)
			update()
		else
			new("TextLabel", headerProps, outer)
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
local Tab = {}
Tab.__index = Tab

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

	-- Column holder: one list for 1 column, side-by-side frames for 2+ columns.
	local columns = math.max(opts.Columns or 1, 1)
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, scroll)
	page.Columns = {}
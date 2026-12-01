
-- Draggable numeric slider; the value box is editable by typing.
-- opts: Name, Min, Max, Default, Increment, Suffix, Callback(value)
function Section:AddSlider(opts)
	opts = opts or {}
	local window = self.Window
	local min, max = opts.Min or 0, opts.Max or 100
	local increment = opts.Increment or 1
	local value = math.clamp(opts.Default or min, min, max)
	local row = baseRow(self.Container, opts.Name, 0.36)

	-- Editable value box (far right).
	local valueBox = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(46, 16),
		BackgroundTransparency = 1, Font = Theme.Font, TextSize = 11, TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Right, ClearTextOnFocus = true,
	}, row)

	-- Transparent hit area (taller than the visible track so it is easy to grab).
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
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.new(1, 1, 1),
	}, track)
	corner(knob, 5)

	local api = {}
	local function render()
		local alpha = (value - min) / (max - min)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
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
	local function updateFromMouse()
		local x = UserInputService:GetMouseLocation().X
		local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		api:Set(min + (max - min) * alpha)
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			updateFromMouse()
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromMouse()
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
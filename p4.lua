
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
		distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.15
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
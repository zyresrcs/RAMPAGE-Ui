if not game:IsLoaded() then
	game.Loaded:Wait()
end

local LIBRARY_URL = "https://raw.githubusercontent.com/zyresrcs/RAMPAGE-Ui/refs/heads/main/RAMPAGEUILIBRARYv3.lua"

local okGet, source = pcall(game.HttpGet, game, LIBRARY_URL)
assert(okGet and type(source) == "string" and #source > 1000, "[LZZMODS] Could not download library: " .. tostring(source))
local compiled, compileError = loadstring(source)
assert(compiled, "[LZZMODS] Library compile error: " .. tostring(compileError))
local Library = compiled()
assert(
	type(Library.ContextMenu) == "function" and type(Library.Prompt) == "function",
	"[LZZMODS] Update RAMPAGEUILIBRARYv3.lua to v3.2.0 (needs AddTree / ContextMenu / Prompt) and re-upload it to LIBRARY_URL."
)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")

local localPlayer = Players.LocalPlayer
while not localPlayer do
	task.wait()
	localPlayer = Players.LocalPlayer
end

local LZZMODS = {
	Name = "LZZMODS",
	_cleanupHooks = {},
	SharedRainbow = {
		Sync = true,
		Speed = 1.5,
	},
	ImageExtensions = { png = true, jpg = true, jpeg = true, webp = true, bmp = true, gif = true, tga = true },
	AudioExtensions = { wav = true, mp3 = true, ogg = true, flac = true, m4a = true },
	AllowedWeapons = {
		["AK-47"] = true,
		["Remington 870"] = true,
		["Shotgun"] = true,
		["M4A1"] = true,
		["MP5"] = true,
		["FAL"] = true,
		["M9"] = true,
		["Revolver"] = true,
		["M700"] = true,
	},
}

function LZZMODS:OnUnload(fn)
	if type(fn) == "function" then
		table.insert(self._cleanupHooks, fn)
	end
end

function LZZMODS:GetRainbowColor(speed, sat, val)
	local spd = speed or self.SharedRainbow.Speed or 1.5
	local hue = (os.clock() * spd * 0.25) % 1
	return Color3.fromHSV(hue, sat or 0.9, val or 1)
end

function LZZMODS:ListWorkspaceFiles(kind)
	local extMap = (kind == "audio") and self.AudioExtensions or self.ImageExtensions
	local results = {}
	if typeof(listfiles) ~= "function" then
		return results
	end
	local seen = {}
	local function scan(dir, depth)
		if depth > 3 or #results >= 300 then
			return
		end
		local ok, entries = pcall(listfiles, dir)
		if not ok or type(entries) ~= "table" then
			return
		end
		for _, rawPath in ipairs(entries) do
			if #results >= 300 then
				break
			end
			local norm = string.gsub(tostring(rawPath), "\\", "/")
			norm = string.gsub(norm, "^%./", "")
			local isDir = false
			if typeof(isfolder) == "function" then
				local okDir, d = pcall(isfolder, rawPath)
				if okDir and d then
					isDir = true
				end
			end
			if isDir then
				scan(rawPath, depth + 1)
			else
				local ext = string.lower(string.match(norm, "%.([^%./]+)$") or "")
				if extMap[ext] and not seen[norm] and not string.find(norm, "sky_color_", 1, true) then
					seen[norm] = true
					table.insert(results, norm)
				end
			end
		end
	end
	scan("", 0)
	if #results == 0 then
		scan(".", 0)
	end
	table.sort(results, function(a, b)
		return string.lower(a) < string.lower(b)
	end)
	return results
end

function LZZMODS:ResolveCustomAsset(filePath)
	if not filePath or filePath == "" or filePath == "None" then
		return ""
	end
	local fn = (typeof(getcustomasset) == "function" and getcustomasset)
		or (typeof(getcustomassetasync) == "function" and getcustomassetasync)
		or (typeof(getsynasset) == "function" and getsynasset)
	if not fn then
		return ""
	end
	local candidates = { filePath }
	local stripped = string.gsub(filePath, "^workspace[/\\]+", "")
	if stripped ~= filePath then
		table.insert(candidates, stripped)
	end
	for _, cand in ipairs(candidates) do
		local ok, res = pcall(fn, cand)
		if ok and type(res) == "string" and res ~= "" then
			return res
		end
	end
	return ""
end

local function getGuiContainer()
	if typeof(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then
			return hui
		end
	end
	return localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 5)
end

local function makeInst(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	inst:SetAttribute("RampageNoTheme", true)
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function normalizeSoundId(value)
	local text = tostring(value or "")
	text = string.gsub(text, "%s", "")
	if text == "" then
		return ""
	end
	if tonumber(text) then
		return "rbxassetid://" .. text
	end
	return text
end

local CrosshairSystem = {
	Config = {
		Enabled = true,
		HideRobloxCursor = true,
		Style = "Dot",
		Size = 8,
		Thickness = 2,
		CornerRadius = 100,
		Rotation = 0,
		Outline = true,
		OutlineSize = 1,
		Color = Library.Theme.Accent or Color3.fromRGB(34, 160, 70),
		OutlineColor = Color3.fromRGB(0, 0, 0),
		Transparency = 0,

		OnlyMyShots = true,
		MyShotRange = 8,
		HitTolerance = 1.5,
		HitMatchWindow = 0.35,
		HeadshotDetection = true,
		AdaptiveTolerance = true,
		MaxExtraTolerance = 6,
		PendingMatch = true,
		PendingWindow = 0.25,

		HitmarkerEnabled = true,
		HitmarkerFollowCursor = true,
		HitLength = 9,
		HitGap = 4,
		HitThickness = 2,
		HitOutline = true,
		KillRing = true,
		MarkerDuration = 0.22,
		HitColor = Color3.fromRGB(240, 240, 245),
		HeadColor = Color3.fromRGB(255, 160, 40),
		KillColor = Color3.fromRGB(255, 65, 95),

		DamagemarkerEnabled = true,
		DamageStacking = true,
		DamageStackWindow = 0.6,
		DamageTextSize = 16,
		DamageHoldTime = 0.3,
		DamageFloatTime = 0.85,
		DamageRise = 38,
		MaxDamagePopups = 14,
		DmgNormalColor = Color3.fromRGB(255, 205, 75),
		DmgHighColor = Color3.fromRGB(255, 85, 85),

		HitSoundEnabled = false,
		HitSoundMode = "Asset ID",
		HitSoundId = "",
		HitSoundFile = "None",
		KillSoundMode = "Asset ID",
		KillSoundId = "",
		KillSoundFile = "None",
		HitSoundVolume = 0.6,
	},
	_unloaded = false,
	_sounds = {},
	_connections = {},
	Views = {},
}
local Cfg = CrosshairSystem.Config

local guiParent = getGuiContainer()
if not guiParent then
	return
end

for _, oldName in ipairs({ "LZZ_ThirdPersonCursor", "LZZMODS_Markers" }) do
	local old = guiParent:FindFirstChild(oldName)
	if old then
		old:Destroy()
	end
end

CrosshairSystem.CursorGui = makeInst("ScreenGui", {
	Name = "LZZ_ThirdPersonCursor",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 1500,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)

CrosshairSystem.CursorHolder = makeInst("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(120, 120),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
}, CrosshairSystem.CursorGui)

local function makeCurPart(parent)
	local f = makeInst("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		Visible = false,
	}, parent)
	local st = makeInst("UIStroke", {
		Thickness = 1,
		Transparency = 0,
	}, f)
	return f, st
end

CrosshairSystem.Dot, CrosshairSystem.DotStroke = makeCurPart(CrosshairSystem.CursorHolder)
makeInst("UICorner", { CornerRadius = UDim.new(1, 0) }, CrosshairSystem.Dot)

CrosshairSystem.Ring = makeInst("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
}, CrosshairSystem.CursorHolder)
makeInst("UICorner", { CornerRadius = UDim.new(1, 0) }, CrosshairSystem.Ring)
CrosshairSystem.RingStroke = makeInst("UIStroke", { Thickness = 2 }, CrosshairSystem.Ring)

CrosshairSystem.Box = makeInst("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
}, CrosshairSystem.CursorHolder)
CrosshairSystem.BoxCorner = makeInst("UICorner", { CornerRadius = UDim.new(0, 2) }, CrosshairSystem.Box)
CrosshairSystem.BoxStroke = makeInst("UIStroke", { Thickness = 2 }, CrosshairSystem.Box)

CrosshairSystem.Bars = {}
CrosshairSystem.BarStrokes = {}
for i = 1, 6 do
	local b, st = makeCurPart(CrosshairSystem.CursorHolder)
	CrosshairSystem.Bars[i] = b
	CrosshairSystem.BarStrokes[i] = st
end

CrosshairSystem.MarkerGui = makeInst("ScreenGui", {
	Name = "LZZMODS_Markers",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 1510,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)

local function newMarkerView(parent, opts)
	local view = {
		Destroyed = false,
		_hitToken = 0,
		_hitTweens = {},
		_popups = {},
		_list = {},
		_popupCount = 0,
	}
	local getCursor = opts.Cursor
	local getPoint = opts.Point

	view.HitHolder = makeInst("Frame", {
		Name = "Hitmarker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = getCursor(),
		Size = UDim2.fromOffset(80, 80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	}, parent)
	view.HitScale = makeInst("UIScale", { Scale = 1 }, view.HitHolder)

	view.HitTicks = {}
	for i, angle in ipairs({ 45, 135, 225, 315 }) do
		local rad = math.rad(angle)
		local frame = makeInst("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
		}, view.HitHolder)
		local st = makeInst("UIStroke", {
			Color = Color3.new(0, 0, 0),
			Thickness = 1,
			Transparency = 1,
		}, frame)
		view.HitTicks[i] = { Frame = frame, Stroke = st, Angle = angle, DX = math.sin(rad), DY = -math.cos(rad) }
	end

	function view:_tickPosition(tick, extra)
		local len = math.max(2, Cfg.HitLength)
		local dist = Cfg.HitGap + len / 2 + (extra or 0)
		return UDim2.new(0.5, math.round(tick.DX * dist), 0.5, math.round(tick.DY * dist))
	end

	function view:Layout(extra)
		local len = math.max(2, Cfg.HitLength)
		local thick = math.max(1, Cfg.HitThickness)
		for _, tick in ipairs(self.HitTicks) do
			tick.Frame.Size = UDim2.fromOffset(thick, len)
			tick.Frame.Rotation = tick.Angle
			tick.Frame.Position = self:_tickPosition(tick, extra)
			tick.Stroke.Enabled = Cfg.HitOutline
		end
	end
	view:Layout(0)

	function view:Tick()
		if not self.Destroyed and self.HitHolder.Visible then
			self.HitHolder.Position = getCursor()
		end
	end

	function view:Hit(isKill, isHead)
		if self.Destroyed or not Cfg.HitmarkerEnabled then
			return
		end

		self._hitToken += 1
		local token = self._hitToken
		for _, tw in ipairs(self._hitTweens) do
			tw:Cancel()
		end
		table.clear(self._hitTweens)

		local col = isKill and Cfg.KillColor or (isHead and Cfg.HeadColor or Cfg.HitColor)
		local peak = isKill and 1.6 or 1.35
		local rest = isKill and 1.25 or 1
		local hold = isKill and (Cfg.MarkerDuration * 1.6) or Cfg.MarkerDuration

		self:Layout(0)
		self.HitHolder.Position = getCursor()
		self.HitHolder.Visible = true
		self.HitScale.Scale = peak
		for _, tick in ipairs(self.HitTicks) do
			tick.Frame.BackgroundColor3 = col
			tick.Frame.BackgroundTransparency = 0
			tick.Stroke.Transparency = 0
		end

		local pop = TweenService:Create(
			self.HitScale,
			TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = rest }
		)
		pop:Play()
		table.insert(self._hitTweens, pop)

		if isKill and Cfg.KillRing then
			local ring = makeInst("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(14, 14),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
			}, self.HitHolder)
			makeInst("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
			local ringStroke = makeInst("UIStroke", { Color = col, Thickness = 2, Transparency = 0.1 }, ring)
			local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(ring, info, { Size = UDim2.fromOffset(64, 64) }):Play()
			TweenService:Create(ringStroke, info, { Transparency = 1 }):Play()
			task.delay(0.4, function()
				ring:Destroy()
			end)
		end

		task.delay(hold, function()
			if self.Destroyed or token ~= self._hitToken then
				return
			end
			local info = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local last
			for _, tick in ipairs(self.HitTicks) do
				local move = TweenService:Create(tick.Frame, info, {
					BackgroundTransparency = 1,
					Position = self:_tickPosition(tick, 4),
				})
				local fade = TweenService:Create(tick.Stroke, info, { Transparency = 1 })
				move:Play()
				fade:Play()
				table.insert(self._hitTweens, move)
				table.insert(self._hitTweens, fade)
				last = move
			end
			if last then
				last.Completed:Connect(function()
					if not self.Destroyed and token == self._hitToken then
						self.HitHolder.Visible = false
					end
				end)
			end
		end)
	end

	local function popupText(p)
		if p.kill then
			return "KILL"
		end
		local text = string.format("-%d", p.total)
		if p.head then
			text = text .. " HEAD"
		end
		if p.hits > 1 then
			text = text .. " x" .. p.hits
		end
		return text
	end

	local function paintPopup(p)
		local t = math.clamp(p.total / 100, 0, 1)
		local color
		if p.kill then
			color = Cfg.KillColor
		elseif p.head then
			color = Cfg.HeadColor
		else
			color = Cfg.DmgNormalColor:Lerp(Cfg.DmgHighColor, t)
		end
		p.label.Text = popupText(p)
		p.label.TextColor3 = color
		if p.kill then
			p.label.TextSize = Cfg.DamageTextSize + 5
		else
			p.label.TextSize = math.floor(Cfg.DamageTextSize + t * 6)
		end
	end

	function view:_killPopup(p)
		if p.dead then
			return
		end
		p.dead = true
		if p.key ~= nil and self._popups[p.key] == p then
			self._popups[p.key] = nil
		end
		self._popupCount = math.max(0, self._popupCount - 1)
		local at = table.find(self._list, p)
		if at then
			table.remove(self._list, at)
		end
		if p.label then
			p.label:Destroy()
		end
	end

	function view:_playPopup(p)
		p.token += 1
		local token = p.token
		for _, tw in ipairs(p.tweens) do
			tw:Cancel()
		end
		table.clear(p.tweens)
		p.last = os.clock()

		local label = p.label
		label.Position = UDim2.fromOffset(p.x, p.y)
		label.TextTransparency = 0
		p.stroke.Transparency = 0.25
		p.scale.Scale = p.kill and 1.9 or 1.5

		local pop = TweenService:Create(
			p.scale,
			TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		pop:Play()
		table.insert(p.tweens, pop)

		task.delay(Cfg.DamageHoldTime, function()
			if self.Destroyed or p.dead or p.token ~= token or not label.Parent then
				return
			end
			local info = TweenInfo.new(Cfg.DamageFloatTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local move = TweenService:Create(label, info, {
				Position = UDim2.fromOffset(p.x + p.drift, p.y - Cfg.DamageRise),
				TextTransparency = 1,
			})
			local fade = TweenService:Create(p.stroke, info, { Transparency = 1 })
			move:Play()
			fade:Play()
			table.insert(p.tweens, move)
			table.insert(p.tweens, fade)
			move.Completed:Connect(function()
				if p.token == token then
					self:_killPopup(p)
				end
			end)
		end)
	end

	function view:Damage(worldPos, damage, isKill, info)
		if self.Destroyed or not Cfg.DamagemarkerEnabled then
			return
		end
		info = info or {}
		local key = info.key
		local isHead = info.head == true
		local point = getPoint(worldPos)

		local p = key ~= nil and self._popups[key] or nil
		if p and not p.dead and Cfg.DamageStacking and (os.clock() - p.last) <= Cfg.DamageStackWindow then
			p.total += damage
			p.hits += 1
			p.kill = p.kill or isKill
			p.head = p.head or isHead
			p.x, p.y = point.X + p.jitter, point.Y
		else
			local stale = Cfg.DamageHoldTime + Cfg.DamageFloatTime + 1.5
			local nowClock = os.clock()
			for i = #self._list, 1, -1 do
				local old = self._list[i]
				if old and (old.dead or not old.label.Parent or (nowClock - old.last) > stale) then
					self:_killPopup(old)
				end
			end
			local guard = 0
			while self._popupCount >= Cfg.MaxDamagePopups and self._list[1] and guard < 64 do
				guard += 1
				self:_killPopup(self._list[1])
			end
			local jitter = math.random(-18, 18)
			local label = makeInst("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(point.X + jitter, point.Y),
				Size = UDim2.fromOffset(0, 24),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = "",
				TextSize = Cfg.DamageTextSize,
				TextColor3 = Cfg.DmgNormalColor,
				ZIndex = 2,
			}, parent)
			local stroke = makeInst("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.25 }, label)
			local scale = makeInst("UIScale", { Scale = 1 }, label)
			p = {
				key = key,
				label = label,
				stroke = stroke,
				scale = scale,
				total = damage,
				hits = 1,
				kill = isKill,
				head = isHead,
				jitter = jitter,
				drift = math.random(-12, 12),
				x = point.X + jitter,
				y = point.Y,
				token = 0,
				last = os.clock(),
				tweens = {},
				dead = false,
			}
			self._popupCount += 1
			table.insert(self._list, p)
			if key ~= nil then
				self._popups[key] = p
			end
		end

		paintPopup(p)
		self:_playPopup(p)
	end

	function view:Destroy()
		if self.Destroyed then
			return
		end
		self.Destroyed = true
		for _, tw in ipairs(self._hitTweens) do
			pcall(function()
				tw:Cancel()
			end)
		end
		table.clear(self._hitTweens)
		if self.HitHolder then
			self.HitHolder:Destroy()
		end
		for _, p in ipairs(table.clone(self._list)) do
			if p.label then
				p.label:Destroy()
			end
		end
		table.clear(self._list)
		table.clear(self._popups)
		local at = table.find(CrosshairSystem.Views, self)
		if at then
			table.remove(CrosshairSystem.Views, at)
		end
	end

	table.insert(CrosshairSystem.Views, view)
	return view
end

CrosshairSystem.Main = newMarkerView(CrosshairSystem.MarkerGui, {
	Cursor = function()
		if Cfg.HitmarkerFollowCursor then
			local m = UserInputService:GetMouseLocation()
			return UDim2.fromOffset(m.X, m.Y)
		end
		return UDim2.fromScale(0.5, 0.5)
	end,
	Point = function(worldPos)
		local cam = workspace.CurrentCamera
		if cam and worldPos then
			local pt, onScreen = cam:WorldToViewportPoint(worldPos + Vector3.new(0, 1.6, 0))
			if onScreen and pt.Z > 0 then
				return Vector2.new(pt.X, pt.Y)
			end
		end
		local m = UserInputService:GetMouseLocation()
		return Vector2.new(m.X, m.Y - 36)
	end,
})

function CrosshairSystem:LayoutHitmarker()
	for _, view in ipairs(self.Views) do
		view:Layout(0)
	end
end

function CrosshairSystem:TriggerHitmarker(isKill, isHead)
	if not self._unloaded and self.Main then
		self.Main:Hit(isKill, isHead)
	end
end

function CrosshairSystem:SpawnDamagemarker(worldPos, damage, isKill, info)
	if not self._unloaded and self.Main then
		self.Main:Damage(worldPos, damage, isKill, info)
	end
end

local function setCurBar(idx, visible, w, h, px, py, rot)
	local b = CrosshairSystem.Bars[idx]
	local st = CrosshairSystem.BarStrokes[idx]
	b.Visible = visible
	if not visible then
		return
	end
	b.Size = UDim2.fromOffset(math.max(1, math.round(w)), math.max(1, math.round(h)))
	b.Position = UDim2.new(0.5, math.round(px), 0.5, math.round(py))
	b.Rotation = (rot or 0) + Cfg.Rotation
	b.BackgroundColor3 = Cfg.Color
	b.BackgroundTransparency = Cfg.Transparency
	st.Enabled = Cfg.Outline
	st.Color = Cfg.OutlineColor
	st.Thickness = Cfg.OutlineSize
	st.Transparency = Cfg.Transparency
end

function CrosshairSystem:RestoreRobloxCursor()
	pcall(function()
		UserInputService.MouseIconEnabled = true
	end)
end

function CrosshairSystem:TrackConn(conn)
	if conn then
		table.insert(self._connections, conn)
	end
	return conn
end

function CrosshairSystem:Unload()
	if self._unloaded then
		return
	end
	self._unloaded = true
	Cfg.Enabled = false
	Cfg.HideRobloxCursor = false

	for _, conn in ipairs(self._connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(self._connections)

	self:RestoreRobloxCursor()

	for _, sound in pairs(self._sounds) do
		pcall(function()
			sound:Destroy()
		end)
	end
	table.clear(self._sounds)

	for _, view in ipairs(table.clone(self.Views)) do
		pcall(function()
			view:Destroy()
		end)
	end
	self.Main = nil

	if self.CursorGui then
		self.CursorGui:Destroy()
		self.CursorGui = nil
	end
	if self.MarkerGui then
		self.MarkerGui:Destroy()
		self.MarkerGui = nil
	end

	for _, fn in ipairs(LZZMODS._cleanupHooks) do
		pcall(fn)
	end
	table.clear(LZZMODS._cleanupHooks)
end

function CrosshairSystem:Apply()
	if self._unloaded or not self.CursorGui or not self.CursorGui.Parent then
		self:RestoreRobloxCursor()
		return
	end

	local cfg = Cfg
	local active = cfg.Enabled and true or false
	self.CursorHolder.Visible = active
	self.CursorHolder.Rotation = cfg.Rotation

	self.Dot.Visible = false
	self.Ring.Visible = false
	self.Box.Visible = false
	self.Box.Rotation = 0
	self.BoxCorner.CornerRadius = UDim.new(0, math.clamp(cfg.CornerRadius, 0, 24))
	for i = 1, 6 do
		setCurBar(i, false, 1, 1, 0, 0, 0)
	end

	local style = cfg.Style
	local sz = math.max(2, cfg.Size)
	local thick = (style == "Plus Thin") and 1 or math.max(1, cfg.Thickness)

	if style == "Dot" then
		self.Dot.Visible = true
		self.Dot.Position = UDim2.fromScale(0.5, 0.5)
		self.Dot.Size = UDim2.fromOffset(sz, sz)
		self.Dot.BackgroundColor3 = cfg.Color
		self.Dot.BackgroundTransparency = cfg.Transparency
		self.DotStroke.Enabled = cfg.Outline
		self.DotStroke.Color = cfg.OutlineColor
		self.DotStroke.Thickness = cfg.OutlineSize
		self.DotStroke.Transparency = cfg.Transparency

	elseif style == "Ring" then
		self.Ring.Visible = true
		self.Ring.Size = UDim2.fromOffset(sz * 2, sz * 2)
		self.RingStroke.Enabled = true
		self.RingStroke.Color = cfg.Color
		self.RingStroke.Thickness = thick
		self.RingStroke.Transparency = cfg.Transparency

	elseif style == "Cross" or style == "Plus Thin" then
		local arm = math.max(4, sz)
		local gap = math.max(2, math.floor(sz * 0.45))
		setCurBar(1, true, thick, arm, 0, -(gap + arm / 2), 0)
		setCurBar(2, true, thick, arm, 0, gap + arm / 2, 0)
		setCurBar(3, true, arm, thick, -(gap + arm / 2), 0, 0)
		setCurBar(4, true, arm, thick, gap + arm / 2, 0, 0)

	elseif style == "X-Shape" then
		local arm = math.max(4, sz)
		local off = math.max(3, math.floor(sz * 0.7))
		setCurBar(1, true, thick, arm, -off, -off, -45)
		setCurBar(2, true, thick, arm, off, off, -45)
		setCurBar(3, true, thick, arm, -off, off, 45)
		setCurBar(4, true, thick, arm, off, -off, 45)

	elseif style == "Diamond" then
		self.Box.Visible = true
		self.Box.Rotation = 45
		self.BoxCorner.CornerRadius = UDim.new(0, 1)
		self.Box.Size = UDim2.fromOffset(sz * 1.6, sz * 1.6)
		self.BoxStroke.Enabled = true
		self.BoxStroke.Color = cfg.Color
		self.BoxStroke.Thickness = thick
		self.BoxStroke.Transparency = cfg.Transparency

	elseif style == "Square" then
		self.Box.Visible = true
		self.Box.Size = UDim2.fromOffset(sz * 2, sz * 2)
		self.BoxStroke.Enabled = true
		self.BoxStroke.Color = cfg.Color
		self.BoxStroke.Thickness = thick
		self.BoxStroke.Transparency = cfg.Transparency

	elseif style == "Target" then
		self.Dot.Visible = true
		self.Dot.Position = UDim2.fromScale(0.5, 0.5)
		self.Dot.Size = UDim2.fromOffset(math.max(2, math.floor(sz * 0.4)), math.max(2, math.floor(sz * 0.4)))
		self.Dot.BackgroundColor3 = cfg.Color
		self.Dot.BackgroundTransparency = cfg.Transparency
		self.DotStroke.Enabled = cfg.Outline
		self.DotStroke.Color = cfg.OutlineColor
		self.DotStroke.Thickness = cfg.OutlineSize

		self.Ring.Visible = true
		self.Ring.Size = UDim2.fromOffset(sz * 2.2, sz * 2.2)
		self.RingStroke.Enabled = true
		self.RingStroke.Color = cfg.Color
		self.RingStroke.Thickness = thick
		self.RingStroke.Transparency = cfg.Transparency

	elseif style == "Chevron" then
		local arm = math.max(5, sz)
		local off = math.max(4, math.floor(sz * 0.6))
		setCurBar(1, true, thick, arm, -off, 0, -35)
		setCurBar(2, true, thick, arm, off, 0, 35)

	elseif style == "Brackets" then
		local hLen = math.max(5, sz)
		local leg = math.max(3, math.floor(sz * 0.55))
		local xOff = math.max(5, math.floor(sz * 0.75))
		local yOff = math.max(4, math.floor(sz * 0.65))
		setCurBar(1, true, thick, hLen, -xOff, 0, 0)
		setCurBar(2, true, thick, hLen, xOff, 0, 0)
		setCurBar(3, true, leg, thick, -xOff + leg / 2, -yOff, 0)
		setCurBar(4, true, leg, thick, -xOff + leg / 2, yOff, 0)
		setCurBar(5, true, leg, thick, xOff - leg / 2, -yOff, 0)
		setCurBar(6, true, leg, thick, xOff - leg / 2, yOff, 0)
	end

	if active and cfg.HideRobloxCursor and not (LZZMODS.PlPos and LZZMODS.PlPos.EditMode) then
		pcall(function()
			UserInputService.MouseIconEnabled = false
		end)
	else
		self:RestoreRobloxCursor()
	end
end

function CrosshairSystem:ResolveSlotSound(isKill)
	if isKill then
		if Cfg.KillSoundMode == "Workspace" then
			local resolved = LZZMODS:ResolveCustomAsset(Cfg.KillSoundFile)
			if resolved ~= "" then
				return resolved
			end
		elseif Cfg.KillSoundId ~= "" then
			return Cfg.KillSoundId
		end
	end
	if Cfg.HitSoundMode == "Workspace" then
		return LZZMODS:ResolveCustomAsset(Cfg.HitSoundFile)
	end
	return Cfg.HitSoundId
end

function CrosshairSystem:PlayHitSound(isKill)
	if self._unloaded or not Cfg.HitSoundEnabled then
		return
	end
	local id = self:ResolveSlotSound(isKill)
	if id == "" then
		return
	end
	local slot = isKill and "kill" or "hit"
	local sound = self._sounds[slot]
	if not sound or not sound.Parent then
		sound = makeInst("Sound", { Name = "LZZMODS_" .. slot }, SoundService)
		self._sounds[slot] = sound
	end
	if sound.SoundId ~= id then
		sound.SoundId = id
	end
	sound.Volume = Cfg.HitSoundVolume
	sound.TimePosition = 0
	sound:Play()
end

CrosshairSystem:TrackConn(RunService.RenderStepped:Connect(function()
	if CrosshairSystem._unloaded or not CrosshairSystem.CursorGui or not CrosshairSystem.CursorGui.Parent then
		CrosshairSystem:Unload()
		return
	end

	if CrosshairSystem.Main then
		CrosshairSystem.Main:Tick()
	end

	local active = Cfg.Enabled
	CrosshairSystem.CursorHolder.Visible = active
	if not active then
		if not UserInputService.MouseIconEnabled then
			CrosshairSystem:RestoreRobloxCursor()
		end
		return
	end

	local pos = UserInputService:GetMouseLocation()
	CrosshairSystem.CursorHolder.Position = UDim2.fromOffset(pos.X, pos.Y)

	if Cfg.HideRobloxCursor and not (LZZMODS.PlPos and LZZMODS.PlPos.EditMode) then
		if UserInputService.MouseIconEnabled then
			pcall(function()
				UserInputService.MouseIconEnabled = false
			end)
		end
	elseif not UserInputService.MouseIconEnabled then
		CrosshairSystem:RestoreRobloxCursor()
	end
end))

CrosshairSystem:Apply()

local hitMarks = {}
local lastKnownHp = {}
local lastHitDmg = {}
local recentKillStamp = {}

local function markersEnabled()
	return not CrosshairSystem._unloaded and (Cfg.HitmarkerEnabled or Cfg.DamagemarkerEnabled)
end

local function hasAllowedWeaponEquipped()
	local char = localPlayer.Character
	if not char then
		return false
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") and LZZMODS.AllowedWeapons[child.Name] then
			return true
		end
	end
	return false
end

local function canHitPlayer(targetPlayer)
	if not targetPlayer or targetPlayer == localPlayer then
		return false
	end
	if targetPlayer.Team and localPlayer.Team and targetPlayer.Team == localPlayer.Team then
		return false
	end
	local char = targetPlayer.Character
	if not char then
		return false
	end
	local guardsTeam = Teams:FindFirstChild("Guards")
	local inmatesTeam = Teams:FindFirstChild("Inmates")
	if guardsTeam and inmatesTeam and localPlayer.Team == guardsTeam and targetPlayer.Team == inmatesTeam and not char:GetAttribute("Hostile") then
		return false
	end
	if char:FindFirstChildOfClass("ForceField") then
		return false
	end
	return true
end

local function myReferencePoints()
	local points = {}
	local char = localPlayer.Character
	if not char then
		return points
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		table.insert(points, root.Position)
	end
	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		table.insert(points, head.Position)
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") and LZZMODS.AllowedWeapons[child.Name] then
			local handle = child:FindFirstChild("Handle") or child:FindFirstChildWhichIsA("BasePart")
			if handle then
				table.insert(points, handle.Position)
			end
		end
	end
	return points
end

local function nearestDistance(points, position)
	local best = math.huge
	for _, point in ipairs(points) do
		best = math.min(best, (point - position).Magnitude)
	end
	return best
end

local function distanceToPart(part, point)
	local rel = part.CFrame:PointToObjectSpace(point)
	local half = part.Size * 0.5
	local dx = math.max(math.abs(rel.X) - half.X, 0)
	local dy = math.max(math.abs(rel.Y) - half.Y, 0)
	local dz = math.max(math.abs(rel.Z) - half.Z, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function currentPing()
	local ping = 0
	pcall(function()
		ping = localPlayer:GetNetworkPing()
	end)
	return ping
end

local function matchWindow()
	return math.max(Cfg.HitMatchWindow, currentPing() * 2 + 0.2)
end

local function toleranceFor(char)
	local tol = Cfg.HitTolerance
	if Cfg.AdaptiveTolerance then
		local root = char:FindFirstChild("HumanoidRootPart")
		local speed = 0
		if root and root:IsA("BasePart") then
			local ok, v = pcall(function()
				return root.AssemblyLinearVelocity.Magnitude
			end)
			if ok then
				speed = v
			end
		end
		tol += math.min(speed * (currentPing() + 0.12), Cfg.MaxExtraTolerance)
	end
	return tol
end

local killClaims = {}

local function findPlayerByName(name)
	local handle = string.match(name, "@([%w_]+)")
	local lower = string.lower(handle or name)
	for _, plr in ipairs(Players:GetPlayers()) do
		if string.lower(plr.Name) == lower or string.lower(plr.DisplayName) == lower then
			return plr
		end
	end
	return nil
end

local function claimKill(player, name)
	local now = os.clock()
	if player then
		local claim = killClaims[player]
		if claim and claim.char == player.Character and (now - claim.t) < 8 then
			return false
		end
		killClaims[player] = { char = player.Character, t = now }
		return true
	end
	local key = string.lower(tostring(name or ""))
	local stamp = recentKillStamp[key]
	if stamp and (now - stamp) < 3 then
		return false
	end
	recentKillStamp[key] = now
	return true
end

local function onDamageConfirmed(damage, remainingHp, isKillFeed, worldPos, victim, isHead)
	if not markersEnabled() then
		return
	end
	local dmg = math.max(1, math.floor((damage or 0) + 0.5))
	local isKill = (remainingHp ~= nil and remainingHp <= 0) or (isKillFeed == true)
	CrosshairSystem:TriggerHitmarker(isKill, isHead)
	CrosshairSystem:SpawnDamagemarker(worldPos, dmg, isKill, { key = victim, head = isHead })
	CrosshairSystem:PlayHitSound(isKill)
end

local function reportDamage(player, dmg, newHealth, isHead)
	if newHealth <= 0 and not claimKill(player, player.Name) then
		return
	end
	local character = player.Character
	local root = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	local worldPos = root and root:IsA("BasePart") and root.Position or nil
	onDamageConfirmed(dmg, newHealth, false, worldPos, player, isHead == true)
end

local pendingDamage = {}

local function onTracerAdded(tracer)
	if not markersEnabled() or not hasAllowedWeaponEquipped() then
		return
	end

	local halfLen = tracer.Size.Z * 0.5
	local endA = (tracer.CFrame * CFrame.new(0, 0, -halfLen)).Position
	local endB = (tracer.CFrame * CFrame.new(0, 0, halfLen)).Position
	local hitPos = endA

	if Cfg.OnlyMyShots then
		local mine = myReferencePoints()
		if #mine == 0 then
			return
		end
		local dA = nearestDistance(mine, endA)
		local dB = nearestDistance(mine, endB)
		if math.min(dA, dB) > Cfg.MyShotRange then
			return
		end
		hitPos = (dA <= dB) and endB or endA
	end

	local bestPlayer, bestPart = nil, nil
	local bestDist = math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if canHitPlayer(plr) then
			local char = plr.Character
			local tol = toleranceFor(char)
			local root = char:FindFirstChild("HumanoidRootPart")
			if not root or (root.Position - hitPos).Magnitude <= 14 + tol then
				for _, part in ipairs(char:GetChildren()) do
					if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
						local dist = distanceToPart(part, hitPos)
						if dist <= tol and dist < bestDist then
							bestDist = dist
							bestPlayer = plr
							bestPart = part
						end
					end
				end
			end
		end
	end

	if not bestPlayer then
		return
	end

	local isHead = Cfg.HeadshotDetection and bestPart.Name == "Head"
	local now = os.clock()

	local pend = pendingDamage[bestPlayer]
	if pend then
		while #pend > 0 and (now - pend[1].t) > Cfg.PendingWindow do
			table.remove(pend, 1)
		end
		if #pend > 0 then
			local entry = table.remove(pend, 1)
			if #pend == 0 then
				pendingDamage[bestPlayer] = nil
			end
			reportDamage(bestPlayer, entry.dmg, entry.hp, isHead == true)
			return
		end
		pendingDamage[bestPlayer] = nil
	end

	local mark = hitMarks[bestPlayer]
	if not mark or now > mark.expire then
		mark = { expire = 0, queue = {} }
		hitMarks[bestPlayer] = mark
	end
	mark.expire = now + matchWindow()
	table.insert(mark.queue, isHead == true)
end

local tracerConn = nil

local function hookCameraTracers()
	if tracerConn then
		tracerConn:Disconnect()
		tracerConn = nil
	end
	if CrosshairSystem._unloaded then
		return
	end

	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	tracerConn = cam.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") and child.Name == "RayPart" then
			task.defer(function()
				local ok, err = pcall(onTracerAdded, child)
				if not ok then
					warn("[LZZMODS] tracer error: " .. tostring(err))
				end
			end)
		end
	end)
	CrosshairSystem:TrackConn(tracerConn)
end

hookCameraTracers()
CrosshairSystem:TrackConn(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCameraTracers))

local function consumeTracerHit(player)
	local mark = hitMarks[player]
	if mark and os.clock() <= mark.expire and #mark.queue > 0 then
		local isHead = table.remove(mark.queue, 1)
		if #mark.queue == 0 then
			hitMarks[player] = nil
		end
		return true, isHead == true
	end
	return false, false
end

local function parseKillfeedName(rawName)
	local victimAndWeapon = rawName:match("killed%s+(.+)$")
	if not victimAndWeapon then
		return nil
	end

	local victimName, weaponName = victimAndWeapon:match("^(.-)%s+with%s+(.+)$")
	if not victimName then
		victimName = victimAndWeapon
		weaponName = nil
	end

	local isMeKiller = false
	local myHandle = "@" .. localPlayer.Name
	if rawName:find(myHandle, 1, true) or rawName:find("(" .. localPlayer.Name .. ")", 1, true) then
		isMeKiller = true
	else
		local beforeKilled = rawName:match("^(.-)%s+killed%s+")
		if beforeKilled and beforeKilled:find(localPlayer.Name, 1, true) then
			isMeKiller = true
		end
	end

	return {
		isMeKiller = isMeKiller,
		victimName = victimName and victimName:match("^%s*(.-)%s*$") or "",
		weaponName = weaponName and weaponName:match("^%s*(.-)%s*$") or nil,
	}
end

local function onKillfeedEntryAdded(entry)
	if not markersEnabled() then
		return
	end
	local parsed = parseKillfeedName(entry.Name)
	if not parsed or not parsed.isMeKiller or parsed.victimName == "" then
		return
	end
	if parsed.weaponName and not LZZMODS.AllowedWeapons[parsed.weaponName] then
		return
	end

	local victimPlayer = findPlayerByName(parsed.victimName)
	if not claimKill(victimPlayer, parsed.victimName) then
		return
	end
	local lastHp = victimPlayer and lastKnownHp[victimPlayer] or nil
	local maxHp = 100
	local worldPos = nil

	if victimPlayer and victimPlayer.Character then
		local hum = victimPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			maxHp = hum.MaxHealth
		end
		local root = victimPlayer.Character:FindFirstChild("Head") or victimPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			worldPos = root.Position
		end
	end

	local finalDmg
	if lastHp and lastHp > 0 then
		finalDmg = math.floor(lastHp + 0.5)
	else
		finalDmg = victimPlayer and lastHitDmg[victimPlayer] or maxHp
	end
	onDamageConfirmed(finalDmg, 0, true, worldPos, victimPlayer, false)
end

local killfeedFolder = ReplicatedStorage:FindFirstChild("Killfeed")
if killfeedFolder then
	CrosshairSystem:TrackConn(killfeedFolder.ChildAdded:Connect(onKillfeedEntryAdded))
else
	CrosshairSystem:TrackConn(ReplicatedStorage.ChildAdded:Connect(function(child)
		if child.Name == "Killfeed" then
			CrosshairSystem:TrackConn(child.ChildAdded:Connect(onKillfeedEntryAdded))
		end
	end))
end

local function watchPlayerCharacter(player, character)
	if player == localPlayer then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	local lastHealth = humanoid.Health
	lastKnownHp[player] = lastHealth

	CrosshairSystem:TrackConn(humanoid.HealthChanged:Connect(function(newHealth)
		if newHealth < lastHealth then
			local dmg = math.floor((lastHealth - newHealth) + 0.5)
			if dmg > 0 then
				lastHitDmg[player] = dmg
			end
			if dmg > 0 and hasAllowedWeaponEquipped() then
				local matched, isHead = consumeTracerHit(player)
				if matched then
					reportDamage(player, dmg, newHealth, isHead)
				elseif Cfg.PendingMatch then
					local list = pendingDamage[player]
					if not list then
						list = {}
						pendingDamage[player] = list
					end
					table.insert(list, { dmg = dmg, hp = newHealth, t = os.clock() })
					while #list > 8 do
						table.remove(list, 1)
					end
				end
			end
		end
		lastHealth = newHealth
		lastKnownHp[player] = newHealth
	end))
end

local function setupPlayer(player)
	if player == localPlayer then
		return
	end
	if player.Character then
		task.spawn(watchPlayerCharacter, player, player.Character)
	end
	CrosshairSystem:TrackConn(player.CharacterAdded:Connect(function(char)
		task.spawn(watchPlayerCharacter, player, char)
	end))
end

for _, p in ipairs(Players:GetPlayers()) do
	setupPlayer(p)
end
CrosshairSystem:TrackConn(Players.PlayerAdded:Connect(setupPlayer))
CrosshairSystem:TrackConn(Players.PlayerRemoving:Connect(function(p)
	hitMarks[p] = nil
	pendingDamage[p] = nil
	lastKnownHp[p] = nil
	lastHitDmg[p] = nil
	recentKillStamp[string.lower(p.Name)] = nil
	killClaims[p] = nil
end))

local function forceStandOnHumanoid(humanoid)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if humanoid.Sit then
		humanoid.Sit = false
	end
	if humanoid.SeatPart then
		humanoid.SeatPart = nil
	end
end

local function restoreSeatedState(humanoid)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	pcall(function()
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	end)
	if humanoid.SeatPart and not humanoid.Sit then
		humanoid.Sit = true
	end
end

local function hasSpawnShield()
	local char = localPlayer.Character
	return char and (char:FindFirstChildOfClass("ForceField") ~= nil) or false
end

local function waitShieldAndSitReady(timeout, notifyShield)
	if hasSpawnShield() and notifyShield then
		Library:Notify({
			Title = "LZZGUNS",
			Content = "Info: waiting for Roblox spawn shield to expire before grabbing.",
			Type = "info",
			Duration = 3,
		})
	end

	local deadline = os.clock() + (timeout or 8)
	while os.clock() < deadline do
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local shielded = char and (char:FindFirstChildOfClass("ForceField") ~= nil)
		local unseated = hum and (hum.Health > 0) and (not hum.Sit) and (hum.SeatPart == nil)
		if char and hum and (not shielded) and unseated then
			return true
		end
		if hum and hum.Sit then
			forceStandOnHumanoid(hum)
		end
		task.wait(0.1)
	end
	return false
end

local function confirmAction(title, content, onConfirm)
	Library:Dialog({
		Title = title or "Confirm",
		Content = content or "Proceed?",
		Buttons = {
			{ Text = "Cancel" },
			{ Text = "Confirm", Callback = onConfirm },
		},
	})
end

local GunGrabber = {
	Config = {
		BurstDuration = 0.16,
		BurstInterval = 0,
		ShotsPerStep = 4,
		WaitAfterBurst = 0,
		AutoGrab = false,
		Armor = "None",
		RiotShield = false,
		PrimaryWeapon1 = "None",
		PrimaryWeapon2 = "None",
		SecondaryWeapon1 = "None",
		SecondaryWeapon2 = "None",
	},
	Busy = false,
	Sections = {
		{
			title = "PRISON",
			items = {
				{
					name = "M4A1",
					toolName = "M4A1",
					isPrisonWeapon = true,
					pos = Vector3.new(847, 92, 2228),
					getTarget = function()
						return workspace.Prison_ITEMS.giver.M4A1:GetChildren()[2]
					end,
				},
				{
					name = "SWAT Armor",
					isArmor = true,
					allowedTeams = { "Guards" },
					pos = Vector3.new(847, 92, 2228),
					getTarget = function()
						return workspace.Prison_ITEMS.clothes["Riot Police"]["Right Arm"]
					end,
				},
				{
					name = "Riot Shield",
					toolName = "Riot Shield",
					isPrisonWeapon = true,
					pos = Vector3.new(847, 92, 2228),
					getTarget = function()
						return workspace.Prison_ITEMS.giver["Riot Shield"].ITEMPICKUP
					end,
				},
				{
					name = "M700 (Sniper)",
					toolName = "M700",
					isPrisonWeapon = true,
					pos = Vector3.new(831, 93, 2230),
					getTarget = function()
						return workspace.Prison_ITEMS.giver:GetChildren()[11]:GetChildren()[5]
					end,
				},
				{
					name = "Revolver",
					toolName = "Revolver",
					isPrisonWeapon = true,
					pos = Vector3.new(831, 96, 2230),
					getTarget = function()
						return workspace.Prison_ITEMS.giver:GetChildren()[13]:GetChildren()[2]
					end,
				},
				{
					name = "Sniper Armor (Inmates & Guards)",
					isArmor = true,
					allowedTeams = { "Inmates", "Guards" },
					pos = Vector3.new(831, 96, 2230),
					getTarget = function()
						return workspace.Prison_ITEMS.clothes["Light Vest"].Torso
					end,
				},
				{
					name = "Remington 870",
					toolName = "Remington 870",
					isPrisonWeapon = true,
					pos = Vector3.new(816, 93, 2229),
					getTarget = function()
						return workspace.Prison_ITEMS.giver["Remington 870"]:GetChildren()[2]
					end,
				},
				{
					name = "MP5",
					toolName = "MP5",
					isPrisonWeapon = true,
					pos = Vector3.new(816, 93, 2229),
					getTarget = function()
						return workspace.Prison_ITEMS.giver.MP5:GetChildren()[2]
					end,
				},
			},
		},
		{
			title = "Criminals",
			items = {
				{
					name = "Remington 870",
					toolName = "Remington 870",
					isCriminalItem = true,
					pos = Vector3.new(-936, 90, 2037),
					getTarget = function()
						return workspace.Prison_ITEMS.giver:GetChildren()[4]["Meshes/r870_2"]
					end,
				},
				{
					name = "AK-47",
					toolName = "AK-47",
					isCriminalItem = true,
					pos = Vector3.new(-936, 90, 2037),
					getTarget = function()
						return workspace.Prison_ITEMS.giver["AK-47"]["Meshes/AK47_7"]
					end,
				},
				{
					name = "M700",
					toolName = "M700",
					isCriminalItem = true,
					pos = Vector3.new(-916, 90, 2037),
					getTarget = function()
						return workspace.Prison_ITEMS.giver.M700:GetChildren()[3]
					end,
				},
				{
					name = "Revolver",
					toolName = "Revolver",
					isCriminalItem = true,
					pos = Vector3.new(-916, 90, 2037),
					getTarget = function()
						return workspace.Prison_ITEMS.giver.Revolver:GetChildren()[2]
					end,
				},
				{
					name = "FAL",
					toolName = "FAL",
					isCriminalItem = true,
					pos = Vector3.new(-900, 90, 2046),
					getTarget = function()
						return workspace.Prison_ITEMS.giver:GetChildren()[7]:GetChildren()[16]
					end,
				},
				{
					name = "C4 Explosive",
					toolName = "C4 Explosive",
					isCriminalItem = true,
					pos = Vector3.new(-900, 90, 2046),
					getTarget = function()
						return workspace.Prison_ITEMS.giver["C4 Explosive"].Explosive
					end,
				},
				{
					name = "MAFIA ARMOR",
					isArmor = true,
					isCriminalItem = true,
					allowedTeams = { "Criminals" },
					pos = Vector3.new(-900, 90, 2046),
					getTarget = function()
						return workspace.Prison_ITEMS.clothes.Mafia["Meshes/vest (7)"]
					end,
				},
{
	name = "SNIPER ARMOR (Criminals)",
	isArmor = true,
	isCriminalItem = true,
	allowedTeams = { "Criminals" },
	pos = Vector3.new(-911, 87, 2035),
	getTarget = function()
		return workspace.Prison_ITEMS.clothes:GetChildren()[4].Torso
	end,
},
			},
		},
	},
}

local ArmorOptions = {
	"None",
	"SWAT Armor",
	"Sniper Armor",
	"MAFIA ARMOR",
}
local PrimaryOptions = { "None" }
local SecondaryOptions = { "None" }
local ItemLookup = {}
local PrisonLookup = {}
local CriminalLookup = {}

do
	local seenPrimary, seenSecondary = {}, {}
	local primaryList = {
		["M4A1"] = true,
		["AK-47"] = true,
		["Remington 870"] = true,
		["MP5"] = true,
		["FAL"] = true,
		["M700"] = true,
		["M700 (Sniper)"] = true,
	}
	local secondaryList = {
		["Revolver"] = true,
		["M9"] = true,
		["C4 Explosive"] = true,
	}

	for _, item in ipairs(GunGrabber.Sections[1].items) do
		PrisonLookup[item.name] = item
		if not ItemLookup[item.name] then
			ItemLookup[item.name] = item
		end
	end
	for _, item in ipairs(GunGrabber.Sections[2].items) do
		CriminalLookup[item.name] = item
		if not ItemLookup[item.name] then
			ItemLookup[item.name] = item
		end
	end

	for _, sec in ipairs(GunGrabber.Sections) do
		for _, item in ipairs(sec.items) do
			if primaryList[item.name] and not seenPrimary[item.name] then
				seenPrimary[item.name] = true
				table.insert(PrimaryOptions, item.name)
			elseif secondaryList[item.name] and not seenSecondary[item.name] then
				seenSecondary[item.name] = true
				table.insert(SecondaryOptions, item.name)
			end
		end
	end
end

local function getInteractRemote()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("InteractWithItem")
end

function GunGrabber:IsInTeam(teamNames)
	local currentTeam = localPlayer.Team
	if not currentTeam or type(teamNames) ~= "table" then
		return false
	end
	for _, tName in ipairs(teamNames) do
		local teamObj = Teams:FindFirstChild(tName)
		if teamObj and currentTeam == teamObj then
			return true
		end
	end
	return false
end

function GunGrabber:IsGuard()
	return self:IsInTeam({ "Guards" })
end

function GunGrabber:IsInmate()
	return self:IsInTeam({ "Inmates" })
end

function GunGrabber:IsCriminal()
	return self:IsInTeam({ "Criminals" })
end

function GunGrabber:ResolveTeamItem(choiceName)
	if not choiceName or choiceName == "None" then
		return nil
	end

	if choiceName == "Sniper Armor" then
		if self:IsCriminal() then
			return CriminalLookup["SNIPER ARMOR (Criminals)"]
		elseif self:IsInmate() or self:IsGuard() then
			return PrisonLookup["Sniper Armor (Inmates & Guards)"]
		end
		return nil
	end

	if choiceName == "Remington 870" or choiceName == "Revolver" then
		if self:IsCriminal() then
			return CriminalLookup[choiceName] or PrisonLookup[choiceName]
		elseif self:IsInmate() or self:IsGuard() then
			return PrisonLookup[choiceName] or CriminalLookup[choiceName]
		end
	end

	return ItemLookup[choiceName]
end

function GunGrabber:IsInInventory(item)
	if not item then
		return false
	end
	local targetName = item.toolName
	if not targetName and not item.isArmor then
		targetName = item.name
	end
	if not targetName then
		return false
	end
	local backpack = localPlayer:FindFirstChildOfClass("Backpack")
	if backpack and backpack:FindFirstChild(targetName) then
		return true
	end
	local character = localPlayer.Character
	if character and character:FindFirstChild(targetName) then
		return true
	end
	return false
end

function GunGrabber:RequestGrab(item, silent, bypassConfirm)
	if not item then
		return
	end
	if self:IsInmate() and item.isCriminalItem and not bypassConfirm then
		confirmAction(
			"Criminal Item Warning",
			"You are an Inmate. Grab " .. item.name .. " anyway?",
			function()
				task.spawn(function()
					self:Grab(item, silent, true)
				end)
			end
		)
		return
	end
	task.spawn(function()
		self:Grab(item, silent, bypassConfirm)
	end)
end

function GunGrabber:Grab(item, silent, bypassConfirm)
	if not item or CrosshairSystem._unloaded or self.Busy then
		return false
	end

	if self:IsInInventory(item) then
		if not silent then
			Library:Notify({
				Title = "LZZGUNS",
				Content = item.name .. " is already in your inventory.",
				Type = "info",
				Duration = 2,
			})
		end
		return true
	end

	if item.isArmor and item.allowedTeams and not self:IsInTeam(item.allowedTeams) then
		if not silent then
			local teamName = localPlayer.Team and localPlayer.Team.Name or "None"
			Library:Notify({
				Title = "LZZGUNS",
				Content = "Error: " .. item.name .. " is not allowed for team " .. teamName .. ".",
				Type = "error",
				Duration = 3,
			})
		end
		return false
	end

	if self:IsInmate() and item.isCriminalItem and not bypassConfirm then
		confirmAction(
			"Criminal Item Warning",
			"You are an Inmate. Grab " .. item.name .. " anyway?",
			function()
				task.spawn(function()
					self:Grab(item, silent, true)
				end)
			end
		)
		return false
	end

	if item.isPrisonWeapon or hasSpawnShield() then
		waitShieldAndSitReady(8, not silent)
	end

	local interactEvent = getInteractRemote()
	if not interactEvent then
		if not silent then
			Library:Notify({ Title = "LZZGUNS", Content = "InteractWithItem remote not found.", Type = "error", Duration = 2.5 })
		end
		return false
	end

	local character = localPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not hrp then
		if not silent then
			Library:Notify({ Title = "LZZGUNS", Content = "Character not found.", Type = "error", Duration = 2.5 })
		end
		return false
	end

	self.Busy = true
	local gCfg = self.Config

	forceStandOnHumanoid(humanoid)

	local originalCFrame = hrp.CFrame
	local targetCFrame = CFrame.new(item.pos)
	local prevCamType = camera and camera.CameraType
	local prevCamSubject = camera and camera.CameraSubject
	local prevCamCFrame = camera and camera.CFrame

	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = prevCamCFrame
	end

	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
	bv.Velocity = Vector3.zero
	bv.P = 1e5
	bv.Parent = hrp

	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(targetCFrame)

	local function lockToTarget()
		if humanoid and humanoid.Parent then
			forceStandOnHumanoid(humanoid)
		end
		if hrp and hrp.Parent and character and character.Parent then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			character:PivotTo(targetCFrame)
		end
	end

	local pinHeartbeat = RunService.Heartbeat:Connect(lockToTarget)
	local pinRender = RunService.RenderStepped:Connect(lockToTarget)

	local foundTarget = false
	local lastResultText = "Grabbed: " .. item.name
	local okResult = false

	local okFlow, errFlow = pcall(function()
		local deadline = os.clock() + math.max(0.02, gCfg.BurstDuration)
		while os.clock() < deadline do
			local okTarget, target = pcall(item.getTarget)
			if okTarget and target then
				foundTarget = true
				for _ = 1, math.max(1, math.round(gCfg.ShotsPerStep)) do
					task.spawn(function()
						local okInvoke, result = pcall(function()
							return table.pack(interactEvent:InvokeServer(target))
						end)
						if okInvoke and result and result[1] then
							okResult = true
							lastResultText = tostring(result[1])
						end
					end)
				end
			end
			if gCfg.BurstInterval > 0 then
				task.wait(gCfg.BurstInterval)
			else
				RunService.Heartbeat:Wait()
			end
		end

		if gCfg.WaitAfterBurst > 0 then
			task.wait(gCfg.WaitAfterBurst)
		end
	end)

	if pinHeartbeat then
		pinHeartbeat:Disconnect()
	end
	if pinRender then
		pinRender:Disconnect()
	end
	if bv and bv.Parent then
		bv:Destroy()
	end

	if hrp and hrp.Parent and character and character.Parent then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(originalCFrame)
	end

	if humanoid and humanoid.Parent then
		restoreSeatedState(humanoid)
	end

	if camera then
		camera.CameraType = prevCamType or Enum.CameraType.Custom
		if prevCamSubject then
			camera.CameraSubject = prevCamSubject
		end
	end

	if not silent then
		if not okFlow then
			Library:Notify({ Title = "LZZGUNS", Content = "Error: " .. tostring(errFlow), Type = "error", Duration = 2.5 })
		elseif not foundTarget then
			Library:Notify({ Title = "LZZGUNS", Content = "Not found: " .. item.name, Type = "warning", Duration = 2 })
		else
			Library:Notify({
				Title = "LZZGUNS",
				Content = okResult and lastResultText or ("Sent: " .. item.name),
				Type = "success",
				Duration = 1.8,
			})
		end
	end

	self.Busy = false
	return okFlow and foundTarget
end

function GunGrabber:RunAutoGrab(bypassConfirm)
	if CrosshairSystem._unloaded or self.Busy then
		return
	end

	if hasSpawnShield() then
		waitShieldAndSitReady(8, true)
	end

	local gCfg = self.Config

	local orderedChoices = {
		{ kind = "armor", value = gCfg.Armor },
		{ kind = "riot", value = gCfg.RiotShield },
		{ kind = "weapon", value = gCfg.PrimaryWeapon1 },
		{ kind = "weapon", value = gCfg.PrimaryWeapon2 },
		{ kind = "weapon", value = gCfg.SecondaryWeapon1 },
		{ kind = "weapon", value = gCfg.SecondaryWeapon2 },
	}

	local queue = {}
	local added = {}

	local function pushItem(item)
		if item and not added[item.name] then
			added[item.name] = true
			table.insert(queue, item)
		end
	end

	for _, entry in ipairs(orderedChoices) do
		if entry.kind == "armor" then
			if entry.value == "Sniper Armor" then
				local resolved = self:ResolveTeamItem("Sniper Armor")
				if not resolved then
					Library:Notify({
						Title = "LZZGUNS",
						Content = "Could not detect your team for Sniper Armor.",
						Type = "warning",
						Duration = 2.5,
					})
				else
					pushItem(resolved)
				end
			elseif entry.value and entry.value ~= "None" then
				pushItem(self:ResolveTeamItem(entry.value))
			end
		elseif entry.kind == "riot" and entry.value then
			if self:IsGuard() then
				pushItem(ItemLookup["Riot Shield"])
			else
				Library:Notify({
					Title = "LZZGUNS",
					Content = "Error: Riot Shield is only for Guards.",
					Type = "error",
					Duration = 2.5,
				})
			end
		elseif entry.kind == "weapon" and entry.value and entry.value ~= "None" then
			pushItem(self:ResolveTeamItem(entry.value))
		end
	end

	for _, item in ipairs(queue) do
		if CrosshairSystem._unloaded then
			break
		end
		if not self:IsInInventory(item) then
			if self:IsInmate() and item.isCriminalItem and not bypassConfirm then
				confirmAction(
					"Criminal Item Warning",
					"You are an Inmate. Grab " .. item.name .. " anyway?",
					function()
						task.spawn(function()
							self:RunAutoGrab(true)
						end)
					end
				)
				return
			end
			while self.Busy and not CrosshairSystem._unloaded do
				task.wait(0.05)
			end
			self:Grab(item, false, true)
			task.wait(0.08)
		end
	end
end

CrosshairSystem:TrackConn(localPlayer.CharacterAdded:Connect(function()
	if GunGrabber.Config.AutoGrab and not CrosshairSystem._unloaded then
		if hasSpawnShield() then
			Library:Notify({
				Title = "LZZGUNS",
				Content = "Info: waiting for Roblox spawn shield after respawn before Auto Grab.",
				Type = "info",
				Duration = 3.5,
			})
			waitShieldAndSitReady(8, false)
		else
			task.wait(0.5)
		end
		GunGrabber:RunAutoGrab(false)
	end
end))

local Window = Library:CreateWindow({
	Name = "LZZMODS",
	Title = "LZZMODS",
	Icon = "crosshair",
	Cursor = false,
	Theme = "Default",
	ToggleKey = Enum.KeyCode.RightShift,
	Size = UDim2.fromOffset(660, 420),
	Resizable = true,
	ConfigFolder = "LZZMODS",
})

local CrosshairTab = Window:AddTab("CROSSHAIR", { Icon = "crosshair" })
local curPage = CrosshairTab:AddPage("CROSSHAIRS", { Columns = 2 })

local curSec = curPage:AddSection("Cursor", { Column = 1, Icon = "mouse-pointer" })
curSec:AddToggle({
	Name = "Custom Cursor",
	Default = Cfg.Enabled,
	Flag = "lzz_cur_enabled",
	Callback = function(v)
		Cfg.Enabled = v
		CrosshairSystem:Apply()
	end,
})
curSec:AddToggle({
	Name = "Hide Roblox Cursor",
	Default = Cfg.HideRobloxCursor,
	Flag = "lzz_cur_hide_rbx",
	Callback = function(v)
		Cfg.HideRobloxCursor = v
		CrosshairSystem:Apply()
	end,
})
curSec:AddDropdown({
	Name = "Cursor Style",
	Options = {
		"Dot", "Ring", "Cross", "X-Shape", "Diamond",
		"Square", "Plus Thin", "Target", "Chevron", "Brackets",
	},
	Default = Cfg.Style,
	Search = true,
	MaxVisible = 7,
	Flag = "lzz_cur_style",
	Callback = function(v)
		Cfg.Style = v
		CrosshairSystem:Apply()
	end,
})
curSec:AddSlider({
	Name = "Cursor Size",
	Min = 2,
	Max = 24,
	Default = Cfg.Size,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_cur_size",
	Callback = function(v)
		Cfg.Size = v
		CrosshairSystem:Apply()
	end,
})
curSec:AddSlider({
	Name = "Cursor Thickness",
	Min = 1,
	Max = 5,
	Default = Cfg.Thickness,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_cur_thick",
	Callback = function(v)
		Cfg.Thickness = v
		CrosshairSystem:Apply()
	end,
})
curSec:AddSlider({
	Name = "Corner Radius",
	Min = 0,
	Max = 24,
	Default = Cfg.CornerRadius,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_cur_radius",
	Callback = function(v)
		Cfg.CornerRadius = v
		CrosshairSystem:Apply()
	end,
})
curSec:AddSlider({
	Name = "Rotation",
	Min = -180,
	Max = 180,
	Default = Cfg.Rotation,
	Increment = 5,
	Suffix = "°",
	Flag = "lzz_cur_rot",
	Callback = function(v)
		Cfg.Rotation = v
		CrosshairSystem:Apply()
	end,
})

local lookSec = curPage:AddSection("Cursor Look", { Column = 2, Icon = "palette" })
lookSec:AddSlider({
	Name = "Transparency",
	Min = 0,
	Max = 0.9,
	Default = Cfg.Transparency,
	Increment = 0.05,
	Flag = "lzz_cur_transp",
	Callback = function(v)
		Cfg.Transparency = v
		CrosshairSystem:Apply()
	end,
})
lookSec:AddToggle({
	Name = "Cursor Outline",
	Default = Cfg.Outline,
	Flag = "lzz_cur_outline",
	Callback = function(v)
		Cfg.Outline = v
		CrosshairSystem:Apply()
	end,
})
lookSec:AddSlider({
	Name = "Outline Size",
	Min = 1,
	Max = 4,
	Default = Cfg.OutlineSize,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_cur_out_sz",
	Callback = function(v)
		Cfg.OutlineSize = v
		CrosshairSystem:Apply()
	end,
})
lookSec:AddColorPicker({
	Name = "Cursor Color",
	Default = Cfg.Color,
	Flag = "lzz_cur_color",
	Callback = function(c)
		Cfg.Color = c
		CrosshairSystem:Apply()
	end,
})
lookSec:AddColorPicker({
	Name = "Outline Color",
	Default = Cfg.OutlineColor,
	Flag = "lzz_cur_out_col",
	Callback = function(c)
		Cfg.OutlineColor = c
		CrosshairSystem:Apply()
	end,
})

local mkPage = CrosshairTab:AddPage("Markers", { Columns = 2 })

local function testPoint()
	local cam = workspace.CurrentCamera
	return cam and (cam.CFrame * CFrame.new(0, 0, -14)).Position or nil
end

local previewSteps = {
	function(v, pos)
		v:Hit(false, false)
		v:Damage(pos, 28, false, { key = "demo_hit" })
		if v == CrosshairSystem.Main then
			CrosshairSystem:PlayHitSound(false)
		end
	end,
	function(v, pos)
		v:Hit(false, true)
		v:Damage(pos, 55, false, { key = "demo_head", head = true })
		if v == CrosshairSystem.Main then
			CrosshairSystem:PlayHitSound(false)
		end
	end,
	function(v, pos)
		for _ = 1, 5 do
			v:Hit(false, false)
			v:Damage(pos, 12, false, { key = "demo_combo" })
			if v == CrosshairSystem.Main then
				CrosshairSystem:PlayHitSound(false)
			end
			task.wait(0.08)
		end
	end,
	function(v, pos)
		v:Hit(true, false)
		v:Damage(pos, 100, true, { key = "demo_kill" })
		if v == CrosshairSystem.Main then
			CrosshairSystem:PlayHitSound(true)
		end
	end,
}

local previewChild, previewToggle
local previewAuto = true

local function buildPreview()
	if previewChild and previewChild.Gui and previewChild.Gui.Parent then
		return previewChild
	end

	local cam = workspace.CurrentCamera
	local screenX = cam and cam.ViewportSize.X or 1280
	local offsetX = 330 + 150 + 12
	if screenX / 2 < offsetX + 150 then
		offsetX = math.max(screenX / 2 - 160, 0)
	end

	previewChild = Window:CreateChild({
		Title = "PREVIEW",
		Icon = "eye",
		Size = UDim2.fromOffset(300, 330),
		Position = UDim2.new(0.5, offsetX, 0.5, 0),
		FollowParent = true,
		Cursor = false,
		Visible = false,
	})
	previewChild:OnVisible(function(state)
		if previewToggle then
			previewToggle:Set(state, true)
		end
	end)

	local tab = previewChild:AddTab("Shots", { Icon = "crosshair" })
	local sec = tab:AddSection("Live Preview", { Icon = "eye" })

	local holder = makeInst("Frame", {
		Size = UDim2.new(1, -8, 0, 190),
		BackgroundColor3 = Color3.fromRGB(14, 16, 18),
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, sec.Container)
	makeInst("UICorner", { CornerRadius = UDim.new(0, 4) }, holder)
	makeInst("UIStroke", { Color = Color3.fromRGB(70, 75, 80), Transparency = 0.5 }, holder)

	local dummyColor = Color3.fromRGB(48, 52, 58)
	local body = makeInst("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.62, 0),
		Size = UDim2.fromOffset(42, 64),
		BackgroundColor3 = dummyColor,
		BorderSizePixel = 0,
	}, holder)
	makeInst("UICorner", { CornerRadius = UDim.new(0, 6) }, body)
	local head = makeInst("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.62, -50),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = dummyColor,
		BorderSizePixel = 0,
	}, holder)
	makeInst("UICorner", { CornerRadius = UDim.new(1, 0) }, head)
	local dot = makeInst("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, holder)
	makeInst("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)

	local aimHead = false
	local view = newMarkerView(holder, {
		Cursor = function()
			return UDim2.new(0.5, 0, 0.62, aimHead and -50 or 0)
		end,
		Point = function()
			return Vector2.new(holder.AbsoluteSize.X * 0.5, holder.AbsoluteSize.Y * 0.62 - 76)
		end,
	})

	sec:AddToggle({
		Name = "Auto Play",
		Default = true,
		Tooltip = "Loops hit, headshot, combo and kill.",
		Callback = function(state)
			previewAuto = state
		end,
	})
	sec:AddParagraph({
		Title = "Info",
		Content = "The preview uses the same settings as the real screen. Change something and you will see it on the next shot.",
	})

	task.spawn(function()
		local index = 0
		while not view.Destroyed and holder.Parent do
			if previewAuto and previewChild and previewChild.Open then
				index = index % #previewSteps + 1
				aimHead = index == 2
				dot.Position = UDim2.new(0.5, 0, 0.62, aimHead and -50 or 0)
				previewSteps[index](view, nil)
			end
			task.wait(1.3)
		end
	end)

	return previewChild
end

local hitSec = mkPage:AddSection("Hitmarker", { Column = 1, Icon = "crosshair" })
hitSec:AddToggle({
	Name = "Hitmarker",
	Default = Cfg.HitmarkerEnabled,
	Flag = "lzz_hm_enabled",
	Callback = function(v)
		Cfg.HitmarkerEnabled = v
	end,
})
hitSec:AddToggle({
	Name = "Follow Cursor",
	Default = Cfg.HitmarkerFollowCursor,
	Flag = "lzz_hm_follow",
	Tooltip = "On: appears over the cursor. Off: screen center.",
	Callback = function(v)
		Cfg.HitmarkerFollowCursor = v
	end,
})
hitSec:AddSlider({
	Name = "Hitmarker Time",
	Min = 0.10,
	Max = 0.60,
	Default = Cfg.MarkerDuration,
	Increment = 0.02,
	Suffix = "s",
	Flag = "lzz_hm_dur",
	Callback = function(v)
		Cfg.MarkerDuration = v
	end,
})
hitSec:AddSlider({
	Name = "Tick Length",
	Min = 3,
	Max = 20,
	Default = Cfg.HitLength,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_hm_len",
	Callback = function(v)
		Cfg.HitLength = v
		CrosshairSystem:LayoutHitmarker()
	end,
})
hitSec:AddSlider({
	Name = "Center Gap",
	Min = 0,
	Max = 14,
	Default = Cfg.HitGap,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_hm_gap",
	Callback = function(v)
		Cfg.HitGap = v
		CrosshairSystem:LayoutHitmarker()
	end,
})
hitSec:AddSlider({
	Name = "Tick Thickness",
	Min = 1,
	Max = 5,
	Default = Cfg.HitThickness,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_hm_thick",
	Callback = function(v)
		Cfg.HitThickness = v
		CrosshairSystem:LayoutHitmarker()
	end,
})
hitSec:AddToggle({
	Name = "Hitmarker Outline",
	Default = Cfg.HitOutline,
	Flag = "lzz_hm_outline",
	Callback = function(v)
		Cfg.HitOutline = v
		CrosshairSystem:LayoutHitmarker()
	end,
})
hitSec:AddToggle({
	Name = "Kill Ring",
	Default = Cfg.KillRing,
	Flag = "lzz_hm_ring",
	Callback = function(v)
		Cfg.KillRing = v
	end,
})
hitSec:AddColorPicker({
	Name = "Hitmarker Color",
	Default = Cfg.HitColor,
	Flag = "lzz_hm_color",
	Callback = function(c)
		Cfg.HitColor = c
	end,
})
hitSec:AddColorPicker({
	Name = "Headshot Color",
	Default = Cfg.HeadColor,
	Flag = "lzz_head_color",
	Callback = function(c)
		Cfg.HeadColor = c
	end,
})
hitSec:AddColorPicker({
	Name = "Kill Color",
	Default = Cfg.KillColor,
	Flag = "lzz_kill_color",
	Callback = function(c)
		Cfg.KillColor = c
	end,
})

local prevSec = mkPage:AddSection("Preview", { Column = 1, Icon = "eye" })
previewToggle = prevSec:AddToggle({
	Name = "Shot Preview",
	Default = false,
	Tooltip = "Window next to the menu showing live shots.",
	Callback = function(state)
		buildPreview():SetVisible(state)
	end,
})
prevSec:AddToggle({
	Name = "Hide With Menu",
	Default = true,
	Tooltip = "On: hides together with the menu. Off: stays on screen.",
	Callback = function(state)
		if previewChild then
			previewChild:SetFollowParent(state)
		end
	end,
})
prevSec:AddButton({
	Name = "Test On Screen",
	Text = "Run",
	Tooltip = "Runs the sequence on the real screen to check the final position.",
	Callback = function()
		local pos = testPoint()
		task.spawn(function()
			for _, step in ipairs(previewSteps) do
				if CrosshairSystem._unloaded or not CrosshairSystem.Main then
					return
				end
				step(CrosshairSystem.Main, pos)
				task.wait(0.9)
			end
		end)
	end,
})

local dmgSec = mkPage:AddSection("Damagemarker", { Column = 2, Icon = "zap" })
dmgSec:AddToggle({
	Name = "Damagemarker",
	Default = Cfg.DamagemarkerEnabled,
	Flag = "lzz_dm_enabled",
	Callback = function(v)
		Cfg.DamagemarkerEnabled = v
	end,
})
dmgSec:AddToggle({
	Name = "Stack Damage",
	Default = Cfg.DamageStacking,
	Flag = "lzz_dm_stack",
	Tooltip = "Consecutive hits on the same victim add up into one number (shotgun, bursts).",
	Callback = function(v)
		Cfg.DamageStacking = v
	end,
})
dmgSec:AddSlider({
	Name = "Stack Window",
	Min = 0.2,
	Max = 1.5,
	Default = Cfg.DamageStackWindow,
	Increment = 0.05,
	Suffix = "s",
	Flag = "lzz_dm_stack_win",
	Callback = function(v)
		Cfg.DamageStackWindow = v
	end,
})
dmgSec:AddSlider({
	Name = "Text Size",
	Min = 10,
	Max = 28,
	Default = Cfg.DamageTextSize,
	Increment = 1,
	Suffix = "px",
	Flag = "lzz_dm_size",
	Callback = function(v)
		Cfg.DamageTextSize = v
	end,
})
dmgSec:AddSlider({
	Name = "Hold Time",
	Min = 0,
	Max = 1,
	Default = Cfg.DamageHoldTime,
	Increment = 0.05,
	Suffix = "s",
	Flag = "lzz_dm_hold",
	Callback = function(v)
		Cfg.DamageHoldTime = v
	end,
})
dmgSec:AddSlider({
	Name = "Damage Float Time",
	Min = 0.35,
	Max = 1.60,
	Default = Cfg.DamageFloatTime,
	Increment = 0.05,
	Suffix = "s",
	Flag = "lzz_dm_float",
	Callback = function(v)
		Cfg.DamageFloatTime = v
	end,
})
dmgSec:AddSlider({
	Name = "Rise Distance",
	Min = 10,
	Max = 120,
	Default = Cfg.DamageRise,
	Increment = 2,
	Suffix = "px",
	Flag = "lzz_dm_rise",
	Callback = function(v)
		Cfg.DamageRise = v
	end,
})
dmgSec:AddColorPicker({
	Name = "Damage Color",
	Default = Cfg.DmgNormalColor,
	Flag = "lzz_dmg_color",
	Callback = function(c)
		Cfg.DmgNormalColor = c
	end,
})
dmgSec:AddColorPicker({
	Name = "High Damage Color",
	Default = Cfg.DmgHighColor,
	Flag = "lzz_dmg_high_color",
	Callback = function(c)
		Cfg.DmgHighColor = c
	end,
})

local detSec = mkPage:AddSection("Detection", { Column = 2, Icon = "shield-check" })
detSec:AddToggle({
	Name = "Only My Shots",
	Default = Cfg.OnlyMyShots,
	Flag = "lzz_only_mine",
	Tooltip = "The tracer must come from your weapon. Ignores other players' shots.",
	Callback = function(v)
		Cfg.OnlyMyShots = v
	end,
})
detSec:AddSlider({
	Name = "My Shot Range",
	Min = 3,
	Max = 20,
	Default = Cfg.MyShotRange,
	Increment = 1,
	Suffix = "st",
	Flag = "lzz_my_range",
	Tooltip = "Max distance from the tracer origin to your character/weapon. Raise it if your shots are not counted.",
	Callback = function(v)
		Cfg.MyShotRange = v
	end,
})
detSec:AddSlider({
	Name = "Hit Tolerance",
	Min = 0.5,
	Max = 4,
	Default = Cfg.HitTolerance,
	Increment = 0.1,
	Suffix = "st",
	Flag = "lzz_hit_tol",
	Tooltip = "How close to the body the bullet must end. Lower = stricter (rejects walls).",
	Callback = function(v)
		Cfg.HitTolerance = v
	end,
})
detSec:AddToggle({
	Name = "Adaptive Tolerance",
	Default = Cfg.AdaptiveTolerance,
	Flag = "lzz_adaptive_tol",
	Tooltip = "Widens tolerance with the target's speed and your ping. Improves detection against running players.",
	Callback = function(v)
		Cfg.AdaptiveTolerance = v
	end,
})
detSec:AddToggle({
	Name = "Late Damage Match",
	Default = Cfg.PendingMatch,
	Flag = "lzz_pending_match",
	Tooltip = "If damage arrives slightly before the tracer (lag), it is still shown.",
	Callback = function(v)
		Cfg.PendingMatch = v
	end,
})
detSec:AddToggle({
	Name = "Headshot Detection",
	Default = Cfg.HeadshotDetection,
	Flag = "lzz_head_detect",
	Tooltip = "Headshot if the bullet ends on the head.",
	Callback = function(v)
		Cfg.HeadshotDetection = v
	end,
})

LZZMODS.SoundsTab = Window:AddTab("SOUNDS", { Icon = "volume-2" })
local sndSec = LZZMODS.SoundsTab:AddPage("Hit & Kill", { Columns = 1 }):AddSection("Hit & Kill Sounds", { Column = 1, Icon = "volume-2" })
local function getAudioOptions()
	local opts = { "None" }
	for _, f in ipairs(LZZMODS:ListWorkspaceFiles("audio")) do
		table.insert(opts, f)
	end
	return opts
end

sndSec:AddToggle({
	Name = "Hit Sounds",
	Default = Cfg.HitSoundEnabled,
	Flag = "lzz_snd_enabled",
	Callback = function(v)
		Cfg.HitSoundEnabled = v
	end,
})
sndSec:AddDropdown({
	Name = "Hit Sound Source",
	Options = { "Asset ID", "Workspace" },
	Default = Cfg.HitSoundMode,
	Flag = "lzz_snd_hit_mode",
	Callback = function(v)
		Cfg.HitSoundMode = v
	end,
})
sndSec:AddTextBox({
	Name = "Hit Sound ID",
	Placeholder = "asset id",
	Default = "",
	Flag = "lzz_snd_hit",
	Callback = function(v)
		Cfg.HitSoundId = normalizeSoundId(v)
	end,
})
local hitFileDropdown = sndSec:AddDropdown({
	Name = "Hit Sound (Workspace)",
	Options = getAudioOptions(),
	Default = Cfg.HitSoundFile,
	Search = true,
	MaxVisible = 6,
	Flag = "lzz_snd_hit_file",
	Callback = function(v)
		Cfg.HitSoundFile = v or "None"
	end,
})
sndSec:AddDropdown({
	Name = "Kill Sound Source",
	Options = { "Asset ID", "Workspace" },
	Default = Cfg.KillSoundMode,
	Flag = "lzz_snd_kill_mode",
	Callback = function(v)
		Cfg.KillSoundMode = v
	end,
})
sndSec:AddTextBox({
	Name = "Kill Sound ID",
	Placeholder = "asset id (optional)",
	Default = "",
	Flag = "lzz_snd_kill",
	Callback = function(v)
		Cfg.KillSoundId = normalizeSoundId(v)
	end,
})
local killFileDropdown = sndSec:AddDropdown({
	Name = "Kill Sound (Workspace)",
	Options = getAudioOptions(),
	Default = Cfg.KillSoundFile,
	Search = true,
	MaxVisible = 6,
	Flag = "lzz_snd_kill_file",
	Callback = function(v)
		Cfg.KillSoundFile = v or "None"
	end,
})
sndSec:AddButton({
	Name = "Refresh Audio List",
	Text = "Refresh",
	Callback = function()
		local opts = getAudioOptions()
		hitFileDropdown:SetOptions(opts)
		killFileDropdown:SetOptions(opts)
	end,
})
sndSec:AddSlider({
	Name = "Volume",
	Min = 0,
	Max = 1,
	Default = Cfg.HitSoundVolume,
	Increment = 0.05,
	Flag = "lzz_snd_vol",
	Callback = function(v)
		Cfg.HitSoundVolume = v
	end,
})

local GunsTab = Window:AddTab("GUNS", { Icon = "swords" })
local grabPage = GunsTab:AddPage("GRAB", { Columns = 2 })
local autoGrabPage = GunsTab:AddPage("AUTO GRAB", { Columns = 1 })

local prisonSec = grabPage:AddSection("PRISON", { Column = 1, Icon = "shield" })
for _, item in ipairs(GunGrabber.Sections[1].items) do
	local currentItem = item
	prisonSec:AddButton({
		Name = currentItem.name,
		Text = "Grab",
		Callback = function()
			GunGrabber:RequestGrab(currentItem, false, false)
		end,
	})
end

local crimSec = grabPage:AddSection("Criminals", { Column = 2, Icon = "flame" })
for _, item in ipairs(GunGrabber.Sections[2].items) do
	local currentItem = item
	crimSec:AddButton({
		Name = currentItem.name,
		Text = "Grab",
		Callback = function()
			GunGrabber:RequestGrab(currentItem, false, false)
		end,
	})
end

local burstSec = grabPage:AddSection("Burst Settings", { Column = 2, Icon = "sliders", Collapsible = true, Collapsed = true })
burstSec:AddSlider({
	Name = "Burst Duration",
	Min = 0.05,
	Max = 0.60,
	Default = GunGrabber.Config.BurstDuration,
	Increment = 0.02,
	Suffix = "s",
	Flag = "lzz_gun_dur",
	Callback = function(v)
		GunGrabber.Config.BurstDuration = v
	end,
})
burstSec:AddSlider({
	Name = "Shots Per Step",
	Min = 1,
	Max = 10,
	Default = GunGrabber.Config.ShotsPerStep,
	Increment = 1,
	Suffix = "x",
	Flag = "lzz_gun_shots",
	Callback = function(v)
		GunGrabber.Config.ShotsPerStep = v
	end,
})
burstSec:AddSlider({
	Name = "Burst Interval",
	Min = 0,
	Max = 0.15,
	Default = GunGrabber.Config.BurstInterval,
	Increment = 0.01,
	Suffix = "s",
	Flag = "lzz_gun_int",
	Callback = function(v)
		GunGrabber.Config.BurstInterval = v
	end,
})
burstSec:AddSlider({
	Name = "Wait After Burst",
	Min = 0,
	Max = 0.50,
	Default = GunGrabber.Config.WaitAfterBurst,
	Increment = 0.02,
	Suffix = "s",
	Flag = "lzz_gun_wait",
	Callback = function(v)
		GunGrabber.Config.WaitAfterBurst = v
	end,
})

local autoGrabSec = autoGrabPage:AddSection("Auto Grab", { Column = 1, Icon = "package" })
if autoGrabSec.Holder and autoGrabSec.Holder:IsA("GuiObject") then
	autoGrabSec.Holder.Size = UDim2.new(1, 0, 0, autoGrabSec.Holder.Size.Y.Offset)
end

autoGrabSec:AddToggle({
	Name = "Auto Grab",
	Default = GunGrabber.Config.AutoGrab,
	Flag = "lzz_auto_grab",
	Callback = function(v)
		GunGrabber.Config.AutoGrab = v
		if v then
			task.spawn(function()
				GunGrabber:RunAutoGrab(false)
			end)
		end
	end,
})
autoGrabSec:AddDropdown({
	Name = "Armor",
	Options = ArmorOptions,
	Default = GunGrabber.Config.Armor,
	Flag = "lzz_grab_armor",
	Callback = function(v)
		GunGrabber.Config.Armor = v
	end,
})
autoGrabSec:AddToggle({
	Name = "Riot (Only Guards)",
	Default = GunGrabber.Config.RiotShield,
	Flag = "lzz_grab_riot",
	Callback = function(v)
		GunGrabber.Config.RiotShield = v
	end,
})
autoGrabSec:AddDropdown({
	Name = "Primary Weapon 1",
	Options = PrimaryOptions,
	Default = GunGrabber.Config.PrimaryWeapon1,
	Flag = "lzz_grab_pri1",
	Callback = function(v)
		GunGrabber.Config.PrimaryWeapon1 = v
	end,
})
autoGrabSec:AddDropdown({
	Name = "Primary Weapon 2",
	Options = PrimaryOptions,
	Default = GunGrabber.Config.PrimaryWeapon2,
	Flag = "lzz_grab_pri2",
	Callback = function(v)
		GunGrabber.Config.PrimaryWeapon2 = v
	end,
})
autoGrabSec:AddDropdown({
	Name = "Secondary Weapon 1",
	Options = SecondaryOptions,
	Default = GunGrabber.Config.SecondaryWeapon1,
	Flag = "lzz_grab_sec1",
	Callback = function(v)
		GunGrabber.Config.SecondaryWeapon1 = v
	end,
})
autoGrabSec:AddDropdown({
	Name = "Secondary Weapon 2",
	Options = SecondaryOptions,
	Default = GunGrabber.Config.SecondaryWeapon2,
	Flag = "lzz_grab_sec2",
	Callback = function(v)
		GunGrabber.Config.SecondaryWeapon2 = v
	end,
})
autoGrabSec:AddButton({
	Name = "Grab Loadout",
	Text = "Grab",
	Callback = function()
		task.spawn(function()
			GunGrabber:RunAutoGrab(false)
		end)
	end,
})

do
	local World = {
		Config = {
			SkyEnabled = false,
			SkyMethod = "Model ID",
			SkyId = "15876671760",
			SkyDecals = {},
			SkyFiles = {},
			SkyColor = Color3.fromRGB(20, 20, 30),
			TimeEnabled = false,
			ClockTime = 14.0,

			FovValue = 70,
			FovActive = false,

			NightFullbright = false,
			NightFullbrightStrength = 0.35,

			SaturationEnabled = false,
			Saturation = 0.40,
			Contrast = 0.0,
			Brightness = 0.0,

			MotionBlurEnabled = false,
			MotionBlurIntensity = 1.0,
			MotionBlurMax = 12,
			MotionBlurThreshold = 2.5,

			AntiFling = false,
			AntiSit = false,
			NoFog = false,
			NoChat = false,
		},
	}
	LZZMODS.World = World
	local WCfg = World.Config

	local skyCache = {}
	local savedOriginalSkies = nil
	local originalClockTime = nil

	local function destroyOldFx(name)
		local old = Lighting:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	destroyOldFx("LZZ_SaturationFX")
	destroyOldFx("LZZ_MotionBlur")
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") and string.sub(child.Name, 1, 18) == "LZZ_LockedSkybox_" then
			child:Destroy()
		end
	end

	local function findSkyInObjects(objs)
		if type(objs) ~= "table" then
			return nil
		end
		for _, item in ipairs(objs) do
			if typeof(item) == "Instance" then
				if item:IsA("Sky") then
					return item
				end
				for _, d in ipairs(item:GetDescendants()) do
					if d:IsA("Sky") then
						return d
					end
				end
			end
		end
		return nil
	end

	local function parseSkyDigits(rawId)
		return string.match(tostring(rawId or ""), "%d+")
	end

	local function resolveSkyTemplate(rawId)
		local digits = parseSkyDigits(rawId)
		if not digits or digits == "" then
			return nil, nil
		end
		if skyCache[digits] then
			return skyCache[digits]:Clone(), digits
		end

		local assetUrl = "rbxassetid://" .. digits
		local skyName = "LZZ_LockedSkybox_" .. digits

		if type(game.GetObjects) == "function" then
			local ok, objs = pcall(function()
				return game:GetObjects(assetUrl)
			end)
			if ok and type(objs) == "table" then
				local found = findSkyInObjects(objs)
				if found then
					local cloned = found:Clone()
					cloned.Name = skyName
					skyCache[digits] = cloned
				end
				for _, o in ipairs(objs) do
					if typeof(o) == "Instance" then
						pcall(function()
							o:Destroy()
						end)
					end
				end
				if skyCache[digits] then
					return skyCache[digits]:Clone(), digits
				end
			end
		end

		local sky = Instance.new("Sky")
		sky.Name = skyName
		sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt = assetUrl, assetUrl, assetUrl
		sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = assetUrl, assetUrl, assetUrl
		sky.StarCount = 0
		sky.CelestialBodiesShown = false
		skyCache[digits] = sky
		return sky:Clone(), digits
	end

	local function snapshotOriginalSkies()
		if savedOriginalSkies then
			return
		end
		savedOriginalSkies = {}
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("Sky") and string.sub(obj.Name, 1, 18) ~= "LZZ_LockedSkybox_" then
				table.insert(savedOriginalSkies, obj:Clone())
			end
		end
	end

	-- The game changes things by time of day that cover or overwrite the skybox. These locks hold ours.
	local skyConns, hazeConns = {}, {}
	local hazeSaved = {}
	local hazeActive = false

	local function disconnectList(list)
		for _, c in ipairs(list) do
			c:Disconnect()
		end
		table.clear(list)
	end

	-- Forces a property to a value, remembering what the game wanted so it can be restored.
	local function holdProperty(inst, prop, value)
		local saved = hazeSaved[inst]
		if not saved then
			saved = {}
			hazeSaved[inst] = saved
		end
		local function enforce()
			if inst[prop] ~= value then
				saved[prop] = inst[prop]
				inst[prop] = value
			end
		end
		enforce()
		table.insert(hazeConns, inst:GetPropertyChangedSignal(prop):Connect(enforce))
	end

	local function hideHazeObject(inst)
		if inst:IsA("Atmosphere") then
			holdProperty(inst, "Density", 0)
			holdProperty(inst, "Haze", 0)
			holdProperty(inst, "Glare", 0)
		elseif inst:IsA("Clouds") then
			holdProperty(inst, "Enabled", false)
		end
	end

	local function releaseHaze()
		hazeActive = false
		disconnectList(hazeConns)
		for inst, saved in pairs(hazeSaved) do
			for prop, value in pairs(saved) do
				pcall(function()
					inst[prop] = value
				end)
			end
		end
		table.clear(hazeSaved)
	end

	local function hideHaze()
		if hazeActive then
			return
		end
		hazeActive = true
		for _, parent in ipairs({ Lighting, workspace.Terrain }) do
			for _, child in ipairs(parent:GetChildren()) do
				hideHazeObject(child)
			end
			table.insert(hazeConns, parent.ChildAdded:Connect(hideHazeObject))
		end
	end

	-- Reverts any script that edits the textures of our sky.
	local function guardSky(sky)
		disconnectList(skyConns)
		for _, prop in ipairs({ "SkyboxUp", "SkyboxDn", "SkyboxLf", "SkyboxRt", "SkyboxFt", "SkyboxBk", "CelestialBodiesShown", "StarCount" }) do
			local wanted = sky[prop]
			table.insert(skyConns, sky:GetPropertyChangedSignal(prop):Connect(function()
				if sky[prop] ~= wanted then
					sky[prop] = wanted
				end
			end))
		end
	end

	local function releaseSkyLocks()
		disconnectList(skyConns)
		releaseHaze()
	end

	local function restoreOriginalSkies()
		releaseSkyLocks()
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("Sky") and string.sub(obj.Name, 1, 18) == "LZZ_LockedSkybox_" then
				obj:Destroy()
			end
		end
		if savedOriginalSkies then
			local hasAnySky = false
			for _, obj in ipairs(Lighting:GetChildren()) do
				if obj:IsA("Sky") then
					hasAnySky = true
					break
				end
			end
			if not hasAnySky then
				for _, skyClone in ipairs(savedOriginalSkies) do
					skyClone:Clone().Parent = Lighting
				end
			end
			for _, skyClone in ipairs(savedOriginalSkies) do
				pcall(function()
					skyClone:Destroy()
				end)
			end
			savedOriginalSkies = nil
		end
	end

	local SKY_FACES = { "Up", "Dn", "Lf", "Rt", "Ft", "Bk" }
	local activeSky, skyTemplate = nil, nil
	local skyToken = 0
	local decalCache = {}
	local colorFiles = {}

	local function newFaceSky()
		local sky = Instance.new("Sky")
		sky.StarCount = 0
		sky.CelestialBodiesShown = false
		return sky
	end

	-- A Decal ID is not a texture ID, so load the decal and read its Texture.
	local function resolveDecal(raw)
		local digits = parseSkyDigits(raw)
		if not digits then
			return nil
		end
		if decalCache[digits] then
			return decalCache[digits]
		end
		local texture = nil
		local ok, objs = pcall(function()
			return game:GetObjects("rbxassetid://" .. digits)
		end)
		if ok and type(objs) == "table" then
			for _, o in ipairs(objs) do
				if typeof(o) == "Instance" then
					if o:IsA("Decal") and o.Texture ~= "" then
						texture = o.Texture
					end
					o:Destroy()
				end
			end
		end
		if texture then
			decalCache[digits] = texture
			return texture
		end
		return "rbxthumb://type=Asset&id=" .. digits .. "&w=420&h=420"
	end

	local function buildFromFaces(values, resolve)
		local sky = newFaceSky()
		local count = 0
		for _, face in ipairs(SKY_FACES) do
			local value = values[face]
			local texture = value and value ~= "" and value ~= "None" and resolve(value)
			if texture and texture ~= "" then
				sky["Skybox" .. face] = texture
				count += 1
			end
		end
		if count == 0 then
			sky:Destroy()
			return nil
		end
		return sky
	end

	-- Sky has no color property, so a tiny solid PNG is written and used on all 6 faces.
	local function solidPng(color)
		local function u32(n)
			return string.pack(">I4", n)
		end
		local function crc32(data)
			local c = 0xFFFFFFFF
			for i = 1, #data do
				c = bit32.bxor(c, string.byte(data, i))
				for _ = 1, 8 do
					local low = bit32.band(c, 1)
					c = bit32.rshift(c, 1)
					if low == 1 then
						c = bit32.bxor(c, 0xEDB88320)
					end
				end
			end
			return bit32.bxor(c, 0xFFFFFFFF)
		end
		local function chunk(kind, data)
			return u32(#data) .. kind .. data .. u32(crc32(kind .. data))
		end

		local size = 16
		local pixel = string.char(math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255))
		local raw = string.rep("\0" .. string.rep(pixel, size), size)
		local a, b = 1, 0
		for i = 1, #raw do
			a = (a + string.byte(raw, i)) % 65521
			b = (b + a) % 65521
		end
		local zlib = "\120\1\1" .. string.pack("<I2I2", #raw, 65535 - #raw) .. raw .. u32(b * 65536 + a)

		return "\137PNG\r\n\26\n"
			.. chunk("IHDR", u32(size) .. u32(size) .. "\8\2\0\0\0")
			.. chunk("IDAT", zlib)
			.. chunk("IEND", "")
	end

	local function buildColorSky(color)
		if typeof(writefile) ~= "function" then
			return nil
		end
		local path = string.format(
			"LZZMODS/sky_color_%02X%02X%02X.png",
			math.round(color.R * 255),
			math.round(color.G * 255),
			math.round(color.B * 255)
		)
		local ok = pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder("LZZMODS") then
				makefolder("LZZMODS")
			end
			writefile(path, solidPng(color))
		end)
		if not ok then
			return nil
		end
		-- Keeps only the last two generated files.
		if not table.find(colorFiles, path) then
			table.insert(colorFiles, path)
			if #colorFiles > 2 then
				local old = table.remove(colorFiles, 1)
				if typeof(delfile) == "function" then
					pcall(delfile, old)
				end
			end
		end
		local asset = LZZMODS:ResolveCustomAsset(path)
		if asset == "" then
			return nil
		end
		local sky = newFaceSky()
		for _, face in ipairs(SKY_FACES) do
			sky["Skybox" .. face] = asset
		end
		return sky
	end

	local function buildSky()
		local method = WCfg.SkyMethod
		if method == "Decal IDs" then
			return buildFromFaces(WCfg.SkyDecals, resolveDecal)
		elseif method == "Custom Asset" then
			return buildFromFaces(WCfg.SkyFiles, function(path)
				return LZZMODS:ResolveCustomAsset(path)
			end)
		elseif method == "Color" then
			return buildColorSky(WCfg.SkyColor)
		end
		return (resolveSkyTemplate(WCfg.SkyId))
	end

	-- Puts our sky in Lighting and removes any other one.
	local function enforceSky()
		if not skyTemplate or not WCfg.SkyEnabled or CrosshairSystem._unloaded then
			return
		end
		if not activeSky or activeSky.Parent ~= Lighting then
			activeSky = skyTemplate:Clone()
			guardSky(activeSky)
			activeSky.Parent = Lighting
		end
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("Sky") and obj ~= activeSky then
				obj:Destroy()
			end
		end
	end

	-- Many settings change at once (config load, color dragging): only the last request is built.
	function World:ApplySkybox()
		if CrosshairSystem._unloaded then
			return
		end
		skyToken += 1
		local token = skyToken
		if not WCfg.SkyEnabled then
			activeSky, skyTemplate = nil, nil
			restoreOriginalSkies()
			return
		end

		task.delay(0.15, function()
			if token ~= skyToken then
				return
			end
			local ok, sky = pcall(buildSky)
			if token ~= skyToken or not WCfg.SkyEnabled or CrosshairSystem._unloaded then
				return
			end
			if not ok or not sky then
				local hint = WCfg.SkyMethod == "Color" and "Color needs writefile and getcustomasset support."
					or "Set a valid ID or file for the selected method."
				Library:Notify({ Title = "Skybox", Content = hint, Type = "warning", Duration = 3 })
				return
			end
			snapshotOriginalSkies()
			sky.Name = "LZZ_LockedSkybox_" .. token
			skyTemplate = sky
			local old = activeSky
			activeSky = nil
			enforceSky()
			if old then
				old:Destroy()
			end
			if WCfg.SkyMethod == "Color" then
				hideHaze()
			else
				releaseHaze()
			end
		end)
	end

	CrosshairSystem:TrackConn(Lighting.ChildAdded:Connect(function(c)
		if WCfg.SkyEnabled and skyTemplate and c:IsA("Sky") and c ~= activeSky then
			task.defer(enforceSky)
		end
	end))

	CrosshairSystem:TrackConn(Lighting.ChildRemoved:Connect(function(c)
		if WCfg.SkyEnabled and skyTemplate and c == activeSky then
			task.defer(enforceSky)
		end
	end))

	function World:ApplyTime()
		if CrosshairSystem._unloaded then
			return
		end
		if WCfg.TimeEnabled then
			if originalClockTime == nil then
				originalClockTime = Lighting.ClockTime
			end
			if math.abs(Lighting.ClockTime - WCfg.ClockTime) > 0.001 then
				Lighting.ClockTime = WCfg.ClockTime
			end
		elseif originalClockTime ~= nil then
			Lighting.ClockTime = originalClockTime
			originalClockTime = nil
		end
	end

	CrosshairSystem:TrackConn(Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
		if WCfg.TimeEnabled and not CrosshairSystem._unloaded then
			if math.abs(Lighting.ClockTime - WCfg.ClockTime) > 0.001 then
				Lighting.ClockTime = WCfg.ClockTime
			end
		end
	end))

	local nightApplied = false
	local savedNightLighting = nil

	local function isNightTime(clockTime)
		return clockTime >= 17.75 or clockTime <= 6.25
	end

	local function liftColor(baseColor, minColor)
		return Color3.new(
			math.max(baseColor.R, minColor.R),
			math.max(baseColor.G, minColor.G),
			math.max(baseColor.B, minColor.B)
		)
	end

	local function restoreNightLighting()
		if not nightApplied then
			return
		end
		nightApplied = false
		if savedNightLighting then
			Lighting.Ambient = savedNightLighting.Ambient
			Lighting.OutdoorAmbient = savedNightLighting.OutdoorAmbient
			Lighting.Brightness = savedNightLighting.Brightness
			Lighting.ExposureCompensation = savedNightLighting.ExposureCompensation
			savedNightLighting = nil
		end
	end

	local function updateNightFullbright()
		local shouldApply = WCfg.NightFullbright and isNightTime(Lighting.ClockTime)
		if not shouldApply then
			restoreNightLighting()
			return
		end

		if not nightApplied then
			savedNightLighting = {
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				Brightness = Lighting.Brightness,
				ExposureCompensation = Lighting.ExposureCompensation,
			}
			nightApplied = true
		end

		local s = math.clamp(WCfg.NightFullbrightStrength, 0.05, 1)
		local minAmbient = Color3.fromRGB(math.round(45 + 75 * s), math.round(50 + 80 * s), math.round(62 + 88 * s))
		local minOutdoor = Color3.fromRGB(math.round(60 + 85 * s), math.round(66 + 90 * s), math.round(80 + 95 * s))
		local minBrightness = 0.55 + 0.85 * s
		local minExposure = -0.10 + 0.55 * s

		local base = savedNightLighting
		Lighting.Ambient = liftColor(base.Ambient, minAmbient)
		Lighting.OutdoorAmbient = liftColor(base.OutdoorAmbient, minOutdoor)
		Lighting.Brightness = math.max(base.Brightness, minBrightness)
		Lighting.ExposureCompensation = math.max(base.ExposureCompensation, minExposure)
	end

	function World:ApplyNightFullbright()
		updateNightFullbright()
	end

	local satEffect = Instance.new("ColorCorrectionEffect")
	satEffect.Name = "LZZ_SaturationFX"
	satEffect.Enabled = true

	function World:ApplySaturation()
		if CrosshairSystem._unloaded then
			return
		end
		satEffect.Saturation = WCfg.Saturation
		satEffect.Contrast = WCfg.Contrast
		satEffect.Brightness = WCfg.Brightness
		satEffect.Parent = WCfg.SaturationEnabled and Lighting or nil
	end

	local blurEffect = Instance.new("BlurEffect")
	blurEffect.Name = "LZZ_MotionBlur"
	blurEffect.Size = 0
	local prevLook = nil
	local currentBlur = 0

	function World:ApplyMotionBlurState()
		if CrosshairSystem._unloaded then
			return
		end
		if WCfg.MotionBlurEnabled then
			blurEffect.Parent = Lighting
		else
			currentBlur = 0
			blurEffect.Size = 0
			blurEffect.Parent = nil
			prevLook = nil
		end
	end

	local carBackups = setmetatable({}, { __mode = "k" })
	local carContainerConns = {}
	local carWatched = setmetatable({}, { __mode = "k" })

	local function disableCarPart(part)
		if not part or not part:IsA("BasePart") or carWatched[part] then
			return
		end
		carWatched[part] = true
		if not carBackups[part] then
			carBackups[part] = {
				CanCollide = part.CanCollide,
				CanTouch = part.CanTouch,
			}
		end
		local function enforce()
			if WCfg.AntiFling then
				if part.CanCollide then
					part.CanCollide = false
				end
				if part.CanTouch then
					part.CanTouch = false
				end
			end
		end
		enforce()
		table.insert(carContainerConns, part:GetPropertyChangedSignal("CanCollide"):Connect(enforce))
		table.insert(carContainerConns, part:GetPropertyChangedSignal("CanTouch"):Connect(enforce))
	end

	local function clearCarContainerConns()
		for _, c in ipairs(carContainerConns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(carContainerConns)
		table.clear(carWatched)
	end

	local function hookCarContainer(container)
		clearCarContainerConns()
		if not container then
			return
		end
		for _, desc in ipairs(container:GetDescendants()) do
			disableCarPart(desc)
		end
		table.insert(carContainerConns, container.DescendantAdded:Connect(function(desc)
			if WCfg.AntiFling then
				disableCarPart(desc)
			end
		end))
	end

	function World:ApplyAntiFling()
		if WCfg.AntiFling then
			hookCarContainer(workspace:FindFirstChild("CarContainer"))
		else
			clearCarContainerConns()
			for part, saved in pairs(carBackups) do
				if typeof(part) == "Instance" and part.Parent then
					pcall(function()
						part.CanCollide = saved.CanCollide
						part.CanTouch = saved.CanTouch
					end)
				end
				carBackups[part] = nil
			end
		end
	end

	CrosshairSystem:TrackConn(workspace.ChildAdded:Connect(function(child)
		if WCfg.AntiFling and child.Name == "CarContainer" then
			hookCarContainer(child)
		end
	end))

	local antiSitConns = {}
	local antiSitHumanoid = nil

	local function releaseAntiSit()
		for _, c in ipairs(antiSitConns) do
			c:Disconnect()
		end
		table.clear(antiSitConns)
		if antiSitHumanoid and antiSitHumanoid.Parent then
			antiSitHumanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
		end
		antiSitHumanoid = nil
	end

	function World:ApplyAntiSit()
		releaseAntiSit()
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not WCfg.AntiSit or not hum then
			return
		end
		antiSitHumanoid = hum

		local function standUp()
			if WCfg.AntiSit and hum.Sit then
				hum.Sit = false
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		table.insert(antiSitConns, hum:GetPropertyChangedSignal("Sit"):Connect(standUp))
		table.insert(antiSitConns, hum.Seated:Connect(function(seated)
			if seated then
				task.defer(standUp)
			end
		end))
		-- Keeps the seated state off if something else turns it back on.
		table.insert(antiSitConns, hum.StateEnabledChanged:Connect(function(state, enabled)
			if state == Enum.HumanoidStateType.Seated and enabled then
				task.defer(function()
					if WCfg.AntiSit and antiSitHumanoid == hum then
						hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
					end
				end)
			end
		end))
		standUp()
	end

	CrosshairSystem:TrackConn(localPlayer.CharacterAdded:Connect(function(char)
		if WCfg.AntiSit and char:WaitForChild("Humanoid", 10) then
			World:ApplyAntiSit()
		end
	end))

	local fogConns = {}
	local fogSaved = {}

	local function holdFog(inst, prop, value)
		local saved = fogSaved[inst]
		if not saved then
			saved = {}
			fogSaved[inst] = saved
		end
		local function enforce()
			if WCfg.NoFog and inst[prop] ~= value then
				saved[prop] = inst[prop]
				inst[prop] = value
			end
		end
		enforce()
		table.insert(fogConns, inst:GetPropertyChangedSignal(prop):Connect(enforce))
	end

	local function clearAtmosphere(inst)
		if inst:IsA("Atmosphere") then
			holdFog(inst, "Density", 0)
			holdFog(inst, "Haze", 0)
		end
	end

	function World:ApplyNoFog()
		for _, c in ipairs(fogConns) do
			c:Disconnect()
		end
		table.clear(fogConns)

		if not WCfg.NoFog then
			for inst, saved in pairs(fogSaved) do
				for prop, value in pairs(saved) do
					pcall(function()
						inst[prop] = value
					end)
				end
			end
			table.clear(fogSaved)
			return
		end

		holdFog(Lighting, "FogStart", 100000)
		holdFog(Lighting, "FogEnd", 100000)
		for _, child in ipairs(Lighting:GetChildren()) do
			clearAtmosphere(child)
		end
		table.insert(fogConns, Lighting.ChildAdded:Connect(clearAtmosphere))
	end

	local lastNightCheck = 0
	CrosshairSystem:TrackConn(RunService.RenderStepped:Connect(function(dt)
		if CrosshairSystem._unloaded then
			return
		end

		local cam = workspace.CurrentCamera
		if cam then
			if WCfg.FovActive then
				pcall(function()
					cam.FieldOfView = WCfg.FovValue
				end)
			end

			if WCfg.MotionBlurEnabled then
				local look = cam.CFrame.LookVector
				if prevLook then
					local dot = math.clamp(prevLook:Dot(look), -1, 1)
					local angle = math.acos(dot)
					local angVel = angle / math.max(dt, 1 / 240)
					local target = math.clamp((angVel - WCfg.MotionBlurThreshold) * WCfg.MotionBlurIntensity * 1.4, 0, WCfg.MotionBlurMax)
					local alpha = math.clamp(dt * 18, 0, 1)
					currentBlur = currentBlur + (target - currentBlur) * alpha
					blurEffect.Enabled = currentBlur > 0.15
					blurEffect.Size = currentBlur
				end
				prevLook = look
			end
		end

		local now = os.clock()
		if now - lastNightCheck >= 0.25 then
			lastNightCheck = now
			if WCfg.NightFullbright or nightApplied then
				updateNightFullbright()
			end
		end
	end))

	local noChatBridge = nil
	function World:BindNoChatToggle(t)
		noChatBridge = t
	end

	function World:ApplyNoChat()
		local hide = WCfg.NoChat == true
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not hide)
		end)
		if noChatBridge and noChatBridge:Get() ~= hide then
			noChatBridge:Set(hide, true)
		end
	end

	local lastChatCheck = 0
	CrosshairSystem:TrackConn(RunService.Heartbeat:Connect(function()
		if CrosshairSystem._unloaded or not WCfg.NoChat then
			return
		end
		local now = os.clock()
		if now - lastChatCheck < 1 then
			return
		end
		lastChatCheck = now
		pcall(function()
			if StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat) then
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
			end
		end)
	end))

	LZZMODS:OnUnload(function()
		WCfg.SkyEnabled = false
		WCfg.TimeEnabled = false
		WCfg.FovActive = false
		WCfg.NightFullbright = false
		WCfg.SaturationEnabled = false
		WCfg.MotionBlurEnabled = false
		WCfg.AntiFling = false
		WCfg.AntiSit = false
		World:ApplyAntiSit()
		WCfg.NoFog = false
		World:ApplyNoFog()
		if WCfg.NoChat then
			WCfg.NoChat = false
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
		end

		restoreOriginalSkies()
		if originalClockTime ~= nil then
			Lighting.ClockTime = originalClockTime
			originalClockTime = nil
		end
		restoreNightLighting()
		pcall(function()
			satEffect:Destroy()
		end)
		pcall(function()
			blurEffect:Destroy()
		end)
		if workspace.CurrentCamera then
			pcall(function()
				workspace.CurrentCamera.FieldOfView = 70
			end)
		end
		World:ApplyAntiFling()
	end)
end

do
	local Weapons = {
		Config = {
			Enabled = false,
			Color = Color3.fromRGB(0, 0, 0),
			Material = "SmoothPlastic",
			KeepHandleDark = false,
			Rainbow = false,
			RainbowSpeed = 1.5,
		},
	}
	LZZMODS.Weapons = Weapons
	local WepCfg = Weapons.Config

	local partBackups = setmetatable({}, { __mode = "k" })
	local texBackups = setmetatable({}, { __mode = "k" })
	local surfaceBackups = setmetatable({}, { __mode = "k" })
	local toolConns = {}
	local containerConns = {}

	local materialMap = {
		SmoothPlastic = Enum.Material.SmoothPlastic,
		Plastic = Enum.Material.Plastic,
		Metal = Enum.Material.Metal,
		Neon = Enum.Material.Neon,
		ForceField = Enum.Material.ForceField,
		Glass = Enum.Material.Glass,
		Foil = Enum.Material.Foil,
	}

	local function clearToolConns()
		for _, c in ipairs(toolConns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(toolConns)
	end

	local function clearContainerConns()
		for _, c in ipairs(containerConns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(containerConns)
	end

	local function getAllPlayerTools()
		local list = {}
		local bp = localPlayer:FindFirstChildOfClass("Backpack")
		if bp then
			for _, item in ipairs(bp:GetChildren()) do
				if item:IsA("Tool") then
					table.insert(list, item)
				end
			end
		end
		local char = localPlayer.Character
		if char then
			for _, item in ipairs(char:GetChildren()) do
				if item:IsA("Tool") then
					table.insert(list, item)
				end
			end
		end
		return list
	end

	local function paintTool(tool, activeColor)
		if not tool or not tool:IsA("Tool") then
			return
		end
		local mat = materialMap[WepCfg.Material] or Enum.Material.SmoothPlastic
		local targetColor = activeColor or WepCfg.Color

		for _, desc in ipairs(tool:GetDescendants()) do
			if desc:IsA("BasePart") or desc:IsA("MeshPart") or desc:IsA("UnionOperation") then
				if not partBackups[desc] then
					partBackups[desc] = {
						Color = desc.Color,
						Material = desc.Material,
						TextureID = desc:IsA("MeshPart") and desc.TextureID or nil,
					}
				end

				local isSubHandle = WepCfg.KeepHandleDark and desc.Name:lower() == "handle" and desc.Parent ~= tool
				if isSubHandle then
					desc.Material = Enum.Material.SmoothPlastic
					desc.Color = Color3.fromRGB(25, 25, 25)
				else
					desc.Material = mat
					desc.Color = targetColor
				end

				if desc:IsA("MeshPart") and desc.TextureID ~= "" then
					desc.TextureID = ""
				end

				for _, child in ipairs(desc:GetChildren()) do
					if child:IsA("Texture") or child:IsA("Decal") then
						if texBackups[child] == nil then
							texBackups[child] = child.Transparency
						end
						child.Transparency = 1
					elseif child:IsA("SurfaceAppearance") then
						local list = surfaceBackups[desc]
						if not list then
							list = {}
							surfaceBackups[desc] = list
						end
						table.insert(list, child)
						child.Parent = nil
					end
				end
			end
		end
	end

	function Weapons:RestoreAll()
		for desc, saved in pairs(partBackups) do
			if typeof(desc) == "Instance" and desc.Parent then
				pcall(function()
					desc.Color = saved.Color
					desc.Material = saved.Material
					if saved.TextureID ~= nil and desc:IsA("MeshPart") then
						desc.TextureID = saved.TextureID
					end
				end)
				local saList = surfaceBackups[desc]
				if saList then
					for _, sa in ipairs(saList) do
						pcall(function()
							if sa and sa.Parent == nil then
								sa.Parent = desc
							end
						end)
					end
					surfaceBackups[desc] = nil
				end
			end
			partBackups[desc] = nil
		end

		for tex, origTransp in pairs(texBackups) do
			if typeof(tex) == "Instance" and tex.Parent then
				pcall(function()
					tex.Transparency = origTransp
				end)
			end
			texBackups[tex] = nil
		end
		table.clear(surfaceBackups)
	end

	function Weapons:ApplyAll(overrideColor)
		if CrosshairSystem._unloaded then
			return
		end
		if not WepCfg.Enabled then
			self:RestoreAll()
			return
		end
		for _, tool in ipairs(getAllPlayerTools()) do
			paintTool(tool, overrideColor)
		end
	end

	-- Rainbow only needs the color: reuse the parts already painted instead of rescanning every tool.
	function Weapons:Recolor(color)
		local bp = localPlayer:FindFirstChildOfClass("Backpack")
		local char = localPlayer.Character
		for part in pairs(partBackups) do
			if (bp and part:IsDescendantOf(bp)) or (char and part:IsDescendantOf(char)) then
				local darkHandle = WepCfg.KeepHandleDark and string.lower(part.Name) == "handle" and not part.Parent:IsA("Tool")
				if not darkHandle then
					part.Color = color
				end
			end
		end
	end

	local function hookContainer(container)
		if not container then
			return
		end
		table.insert(containerConns, container.ChildAdded:Connect(function(child)
			if WepCfg.Enabled and child:IsA("Tool") and not CrosshairSystem._unloaded then
				task.delay(0.08, function()
					if WepCfg.Enabled and child.Parent and not CrosshairSystem._unloaded then
						paintTool(child)
					end
				end)
			end
		end))
	end

	local function refreshWeaponHooks()
		clearContainerConns()
		local bp = localPlayer:FindFirstChildOfClass("Backpack")
		if bp then
			hookContainer(bp)
		end
		local char = localPlayer.Character
		if char then
			hookContainer(char)
		end
		if WepCfg.Enabled then
			Weapons:ApplyAll()
		end
	end

	refreshWeaponHooks()
	CrosshairSystem:TrackConn(localPlayer.CharacterAdded:Connect(function()
		task.wait(0.25)
		if not CrosshairSystem._unloaded then
			refreshWeaponHooks()
		end
	end))
	CrosshairSystem:TrackConn(localPlayer.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") and not CrosshairSystem._unloaded then
			refreshWeaponHooks()
		end
	end))

	local lastRainbow = 0
	CrosshairSystem:TrackConn(RunService.Heartbeat:Connect(function()
		if CrosshairSystem._unloaded or not WepCfg.Enabled or not WepCfg.Rainbow then
			return
		end
		local nowClock = os.clock()
		if nowClock - lastRainbow < 0.04 then
			return
		end
		lastRainbow = nowClock
		local spd = LZZMODS.SharedRainbow.Sync and LZZMODS.SharedRainbow.Speed or WepCfg.RainbowSpeed
		Weapons:Recolor(LZZMODS:GetRainbowColor(spd, 0.9, 1))
	end))

	LZZMODS:OnUnload(function()
		WepCfg.Enabled = false
		clearToolConns()
		clearContainerConns()
		Weapons:RestoreAll()
	end)
end

do
	local Tracers = {
		Config = {
			Enabled = false,
			GunsEnabled = true,
			GunsColor = Color3.fromRGB(0, 0, 0),
			SniperEnabled = true,
			SniperColor = Color3.fromRGB(0, 0, 0),
			TaserEnabled = true,
			TaserColor = Color3.fromRGB(0, 0, 0),
			Rainbow = false,
			RainbowSpeed = 1.0,
		},
	}
	LZZMODS.Tracers = Tracers
	local TCfg = Tracers.Config
	local camTracerConn = nil

	local function onTracerPart(obj)
		if not TCfg.Enabled or CrosshairSystem._unloaded then
			return
		end
		if not obj:IsA("BasePart") or obj.Name ~= "RayPart" then
			return
		end

		local thickness = math.round(obj.Size.X * 100) / 100
		local targetColor = nil
		if thickness <= 0.11 and TCfg.GunsEnabled then
			targetColor = TCfg.GunsColor
		elseif thickness >= 0.16 and thickness <= 0.18 and TCfg.SniperEnabled then
			targetColor = TCfg.SniperColor
		elseif thickness >= 0.19 and thickness <= 0.21 and TCfg.TaserEnabled then
			targetColor = TCfg.TaserColor
		else
			return
		end

		if not TCfg.Rainbow then
			obj.Color = targetColor
			return
		end

		task.spawn(function()
			while obj.Parent and TCfg.Enabled and TCfg.Rainbow and not CrosshairSystem._unloaded do
				local spd = LZZMODS.SharedRainbow.Sync and LZZMODS.SharedRainbow.Speed or TCfg.RainbowSpeed
				obj.Color = LZZMODS:GetRainbowColor(spd, 0.9, 1)
				task.wait(0.03)
			end
		end)
	end

	local function hookTracerCam()
		if camTracerConn then
			camTracerConn:Disconnect()
			camTracerConn = nil
		end
		if CrosshairSystem._unloaded then
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		camTracerConn = cam.ChildAdded:Connect(onTracerPart)
	end

	hookTracerCam()
	CrosshairSystem:TrackConn(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookTracerCam))

	LZZMODS:OnUnload(function()
		TCfg.Enabled = false
		if camTracerConn then
			camTracerConn:Disconnect()
			camTracerConn = nil
		end
	end)
end

do
	local ShotSound = {
		Config = {
			Enabled = false,
			Mode = "Workspace",
			AssetId = "",
			WorkspaceFile = "fire.wav",
			Volume = 0.7,
			OnlyMyWeapons = false,
		},
	}
	LZZMODS.ShotSound = ShotSound
	local SCfg = ShotSound.Config

	local soundBackups = setmetatable({}, { __mode = "k" })
	local descConn = nil

	local function resolveShotSoundId()
		if SCfg.Mode == "Workspace" then
			return LZZMODS:ResolveCustomAsset(SCfg.WorkspaceFile)
		end
		return normalizeSoundId(SCfg.AssetId)
	end

	local function isMyWeaponSound(snd)
		if not SCfg.OnlyMyWeapons then
			return true
		end
		local char = localPlayer.Character
		local bp = localPlayer:FindFirstChildOfClass("Backpack")
		return (char and snd:IsDescendantOf(char)) or (bp and snd:IsDescendantOf(bp)) or false
	end

	local function applyToSound(snd, resolvedId)
		if not snd or not snd:IsA("Sound") or snd.Name ~= "ShootSound" then
			return
		end
		if not isMyWeaponSound(snd) then
			return
		end
		if not soundBackups[snd] then
			soundBackups[snd] = { SoundId = snd.SoundId, Volume = snd.Volume }
		end
		if resolvedId ~= "" then
			snd.SoundId = resolvedId
		end
		snd.Volume = SCfg.Volume
	end

	local function scanRoot(root, resolvedId)
		if not root then
			return
		end
		for _, obj in ipairs(root:GetDescendants()) do
			if obj:IsA("Sound") and obj.Name == "ShootSound" then
				applyToSound(obj, resolvedId)
			end
		end
	end

	function ShotSound:RestoreAll()
		for snd, saved in pairs(soundBackups) do
			if typeof(snd) == "Instance" and snd.Parent then
				pcall(function()
					snd.SoundId = saved.SoundId
					snd.Volume = saved.Volume
				end)
			end
			soundBackups[snd] = nil
		end
	end

	function ShotSound:ApplyAll()
		if CrosshairSystem._unloaded then
			return
		end
		if not SCfg.Enabled then
			self:RestoreAll()
			return
		end
		local resolved = resolveShotSoundId()
		scanRoot(workspace, resolved)
		scanRoot(Players, resolved)
		scanRoot(ReplicatedStorage, resolved)
		scanRoot(SoundService, resolved)
	end

	descConn = game.DescendantAdded:Connect(function(obj)
		if SCfg.Enabled and not CrosshairSystem._unloaded and obj:IsA("Sound") and obj.Name == "ShootSound" then
			local resolved = resolveShotSoundId()
			applyToSound(obj, resolved)
		end
	end)

	LZZMODS:OnUnload(function()
		SCfg.Enabled = false
		if descConn then
			descConn:Disconnect()
			descConn = nil
		end
		ShotSound:RestoreAll()
	end)
end

do
	local Killfeed = {
		Config = {
			Enabled = true,
			Mode = "Killfeed HUD",
			Position = "Top Right",
			OnlyMyKills = false,
			HighlightMine = true,
			ShowWeapon = true,
			Duration = 4.5,
			MaxItems = 6,
			TextSize = 12,
		},
	}
	LZZMODS.Killfeed = Killfeed
	local KCfg = Killfeed.Config

	local oldKf = guiParent:FindFirstChild("LZZ_KillfeedGui")
	if oldKf then
		oldKf:Destroy()
	end

	local kfGui = makeInst("ScreenGui", {
		Name = "LZZ_KillfeedGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 40,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, guiParent)

	local kfListFrame = makeInst("Frame", {
		Name = "KillfeedStack",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(360, 320),
	}, kfGui)

	local kfLayout = makeInst("UIListLayout", {
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, kfListFrame)

	local kfOrder = 0
	local activeRows = {}

	function Killfeed:UpdateLayout()
		if not kfGui or not kfGui.Parent then
			return
		end
		local posMode = KCfg.Position
		if posMode == "Top Left" then
			kfListFrame.AnchorPoint = Vector2.new(0, 0)
			kfListFrame.Position = UDim2.new(0, 14, 0, 54)
			kfLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			kfLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		elseif posMode == "Bottom Right" then
			kfListFrame.AnchorPoint = Vector2.new(1, 1)
			kfListFrame.Position = UDim2.new(1, -14, 1, -18)
			kfLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			kfLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		else
			kfListFrame.AnchorPoint = Vector2.new(1, 0)
			kfListFrame.Position = UDim2.new(1, -14, 0, 54)
			kfLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			kfLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		end
	end
	Killfeed:UpdateLayout()

	local function trimText(s)
		return (tostring(s or ""):match("^%s*(.-)%s*$")) or ""
	end

	local function resolvePlayerFromKillfeed(rawSegment)
		local clean = trimText(rawSegment)
		local handle = clean:match("@([%w_]+)")
		local display = trimText(clean:gsub("%s*%(@[^%)]+%)", ""))
		for _, plr in ipairs(Players:GetPlayers()) do
			if handle and string.lower(plr.Name) == string.lower(handle) then
				return plr, display ~= "" and display or plr.DisplayName
			end
			if string.lower(plr.Name) == string.lower(clean) or string.lower(plr.DisplayName) == string.lower(clean) then
				return plr, plr.DisplayName
			end
		end
		return nil, (display ~= "" and display or clean)
	end

	local function parseEntryText(rawName)
		local killerRaw, rest = tostring(rawName or ""):match("^(.-)%s+killed%s+(.+)$")
		if not killerRaw or not rest then
			return nil
		end
		local victimRaw, weaponRaw = rest:match("^(.-)%s+with%s+(.+)$")
		if not victimRaw then
			victimRaw = rest
			weaponRaw = nil
		end
		local killerPlr, killerLabel = resolvePlayerFromKillfeed(killerRaw)
		local victimPlr, victimLabel = resolvePlayerFromKillfeed(victimRaw)
		return {
			killerPlr = killerPlr,
			killerName = killerLabel,
			victimPlr = victimPlr,
			victimName = victimLabel,
			weapon = weaponRaw and trimText(weaponRaw) or nil,
			isMeKiller = killerPlr == localPlayer,
			isMeVictim = victimPlr == localPlayer,
		}
	end

	local function escapeRich(text)
		return tostring(text or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	end

	local function rgbHex(c)
		return string.format("#%02X%02X%02X", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
	end

	local function getSideColor(plr)
		return plr and plr.TeamColor and plr.TeamColor.Color or nil
	end

	local rowData = setmetatable({}, { __mode = "k" })
	local DEATH_COLOR = Color3.fromRGB(235, 75, 85)

	local function paintRow(row)
		local data = rowData[row]
		if not data or not row.Parent then
			return
		end
		local theme = Library.Theme
		local parsed = data.parsed
		local kColor = parsed.isMeKiller and theme.Accent or data.killerColor or theme.Text
		local vColor = parsed.isMeVictim and DEATH_COLOR or data.victimColor or theme.Text
		local middle = data.weapon and ("[" .. escapeRich(data.weapon) .. "]") or "→"

		row.BackgroundColor3 = theme.Background
		data.stroke.Color = (data.mine and (parsed.isMeKiller and theme.Accent or DEATH_COLOR)) or theme.Stroke
		data.label.TextColor3 = theme.Text
		data.label.Text = string.format(
			'<font color="%s"><b>%s</b></font>  <font color="%s">%s</font>  <font color="%s"><b>%s</b></font>',
			rgbHex(kColor),
			escapeRich(parsed.killerName),
			rgbHex(theme.TextDim),
			middle,
			rgbHex(vColor),
			escapeRich(parsed.victimName)
		)
	end

	-- The library only recolors its own windows, so repaint the killfeed on every theme change.
	local origSetThemeColor = Library.SetThemeColor
	local repaintQueued = false
	Library.SetThemeColor = function(lib, key, color)
		origSetThemeColor(lib, key, color)
		if not repaintQueued then
			repaintQueued = true
			task.defer(function()
				repaintQueued = false
				for _, row in ipairs(activeRows) do
					paintRow(row)
				end
			end)
		end
	end

	local function removeRow(row)
		local idx = table.find(activeRows, row)
		if idx then
			table.remove(activeRows, idx)
		end
		if row and row.Parent then
			row:Destroy()
		end
	end

	function Killfeed:Push(parsed)
		if not KCfg.Enabled or CrosshairSystem._unloaded or not parsed then
			return
		end
		if KCfg.OnlyMyKills and not parsed.isMeKiller then
			return
		end

		if KCfg.Mode == "Notifications" then
			local weaponStr = (KCfg.ShowWeapon and parsed.weapon) and (" [" .. parsed.weapon .. "]") or ""
			local nType = parsed.isMeKiller and "success" or (parsed.isMeVictim and "error" or "info")
			Library:Notify({
				Title = "KILLFEED",
				Content = string.format("%s killed %s%s", parsed.killerName, parsed.victimName, weaponStr),
				Type = nType,
				Duration = KCfg.Duration,
			})
			return
		end

		while #activeRows >= KCfg.MaxItems and activeRows[1] do
			removeRow(activeRows[1])
		end

		kfOrder += 1
		local mine = KCfg.HighlightMine and (parsed.isMeKiller or parsed.isMeVictim)
		local row = makeInst("Frame", {
			Size = UDim2.fromOffset(0, KCfg.TextSize + 14),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = mine and 0.12 or 0.24,
			BorderSizePixel = 0,
			LayoutOrder = kfOrder,
		}, kfListFrame)
		makeInst("UICorner", { CornerRadius = UDim.new(0, 6) }, row)
		local rowStroke = makeInst("UIStroke", { Thickness = mine and 1.4 or 1, Transparency = mine and 0.15 or 0.55 }, row)
		makeInst("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
		}, row)

		local lbl = makeInst("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			RichText = true,
			TextSize = KCfg.TextSize,
		}, row)

		rowData[row] = {
			parsed = parsed,
			mine = mine,
			stroke = rowStroke,
			label = lbl,
			weapon = KCfg.ShowWeapon and parsed.weapon or nil,
			killerColor = getSideColor(parsed.killerPlr),
			victimColor = getSideColor(parsed.victimPlr),
		}
		paintRow(row)

		local scale = makeInst("UIScale", { Scale = 0.88 }, row)
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		table.insert(activeRows, row)

		task.delay(KCfg.Duration, function()
			if not row or not row.Parent then
				return
			end
			TweenService:Create(row, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(lbl, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
			task.wait(0.26)
			removeRow(row)
		end)
	end

	function Killfeed:Test()
		self:Push({
			killerPlr = localPlayer,
			killerName = localPlayer.DisplayName,
			victimPlr = nil,
			victimName = "Guard_Demo",
			weapon = "M9",
			isMeKiller = true,
			isMeVictim = false,
		})
	end

	local function hookKfFolder(folder)
		CrosshairSystem:TrackConn(folder.ChildAdded:Connect(function(child)
			if KCfg.Enabled and not CrosshairSystem._unloaded then
				local parsed = parseEntryText(child.Name)
				if parsed then
					Killfeed:Push(parsed)
				end
			end
		end))
	end

	local existingKf = ReplicatedStorage:FindFirstChild("Killfeed")
	if existingKf then
		hookKfFolder(existingKf)
	else
		CrosshairSystem:TrackConn(ReplicatedStorage.ChildAdded:Connect(function(child)
			if child.Name == "Killfeed" then
				hookKfFolder(child)
			end
		end))
	end

	LZZMODS:OnUnload(function()
		KCfg.Enabled = false
		Library.SetThemeColor = origSetThemeColor
		table.clear(activeRows)
		if kfGui then
			kfGui:Destroy()
			kfGui = nil
		end
	end)
end

-- Holds back changes to the game's GUIs until a team was picked and the character spawned.
do
	local Spawn = { Ready = false }
	LZZMODS.Spawn = Spawn
	local queue, conns = {}, {}
	local scheduled, lastWarn = false, -10

	local function canUnlock()
		local team = localPlayer.Team
		if not team or localPlayer.Neutral or team.Name == "Neutral" then
			return false
		end
		local char = localPlayer.Character
		return char ~= nil and char:FindFirstChildOfClass("Humanoid") ~= nil
	end

	local function disconnectAll()
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
	end

	-- Once unlocked it stays unlocked: later team changes (or Neutral) do not matter.
	local function unlock()
		Spawn.Ready = true
		disconnectAll()
		for _, fn in ipairs(queue) do
			task.spawn(fn)
		end
		table.clear(queue)
	end

	local function check()
		if Spawn.Ready or scheduled or not canUnlock() then
			return
		end
		scheduled = true
		task.delay(1, function() -- gives the game time to build its HUD
			scheduled = false
			if not Spawn.Ready and not CrosshairSystem._unloaded and canUnlock() then
				unlock()
			end
		end)
	end

	function Spawn:OnReady(fn)
		if self.Ready then
			task.spawn(fn)
		else
			table.insert(queue, fn)
		end
	end

	function Spawn:Warn()
		if self.Ready or os.clock() - lastWarn < 3 then
			return
		end
		lastWarn = os.clock()
		Library:Notify({
			Title = "GUIS",
			Content = "Choose a team first (Guards or Inmates). Your GUIs will load automatically after you spawn.",
			Type = "warning",
			Duration = 6,
		})
	end

	if canUnlock() then
		Spawn.Ready = true -- executed while already playing
	else
		table.insert(conns, localPlayer:GetPropertyChangedSignal("Team"):Connect(check))
		table.insert(conns, localPlayer:GetPropertyChangedSignal("Neutral"):Connect(check))
		table.insert(conns, localPlayer.CharacterAdded:Connect(function(char)
			char:WaitForChild("Humanoid", 10)
			check()
		end))
	end

	LZZMODS:OnUnload(function()
		disconnectAll()
		table.clear(queue)
	end)
end

do
	local PlColor = {
		Config = {
			Enabled = false,
			Preset = "Clean White",
			BackgroundColor = Color3.fromRGB(255, 255, 255),
			ButtonColor = Color3.fromRGB(242, 244, 248),
			TextColor = Color3.fromRGB(96, 96, 96),
			ButtonTextColor = Color3.fromRGB(64, 64, 64),
			RemoveBorders = true,
			TintImages = false,
			ImageTintColor = Color3.fromRGB(255, 255, 255),
			ExcludeRobloxChat = true,
		},
		Presets = {
			["Clean White"] = {
				BackgroundColor = Color3.fromRGB(255, 255, 255),
				ButtonColor = Color3.fromRGB(240, 242, 246),
				TextColor = Color3.fromRGB(96, 96, 96),
				ButtonTextColor = Color3.fromRGB(60, 60, 66),
			},
			["Midnight Dark"] = {
				BackgroundColor = Color3.fromRGB(22, 24, 30),
				ButtonColor = Color3.fromRGB(34, 38, 48),
				TextColor = Color3.fromRGB(228, 232, 242),
				ButtonTextColor = Color3.fromRGB(245, 247, 255),
			},
			["Slate Blue"] = {
				BackgroundColor = Color3.fromRGB(24, 32, 46),
				ButtonColor = Color3.fromRGB(38, 52, 74),
				TextColor = Color3.fromRGB(215, 228, 248),
				ButtonTextColor = Color3.fromRGB(240, 246, 255),
			},
			["Crimson"] = {
				BackgroundColor = Color3.fromRGB(28, 18, 22),
				ButtonColor = Color3.fromRGB(58, 26, 34),
				TextColor = Color3.fromRGB(242, 218, 224),
				ButtonTextColor = Color3.fromRGB(255, 238, 242),
			},
		},
	}
	LZZMODS.PlColor = PlColor
	local PCfg = PlColor.Config

	local colorBackups = setmetatable({}, { __mode = "k" })
	local propConns = setmetatable({}, { __mode = "k" })
	local isPainting = setmetatable({}, { __mode = "k" })

	local function isIgnoredScreenGui(sg)
		if not sg or not sg:IsA("ScreenGui") then
			return true
		end
		if Window and sg == Window.Gui then
			return true
		end
		local n = sg.Name
		if string.sub(n, 1, 4) == "LZZ_" or string.sub(n, 1, 7) == "LZZMODS" or string.sub(n, 1, 16) == "RAMPAGEUILIBRARY" then
			return true
		end
		if PCfg.ExcludeRobloxChat and (n == "Chat" or n == "BubbleChat" or n == "Freecam") then
			return true
		end
		return false
	end

	local function shouldStyleObj(obj)
		if not obj or not obj:IsA("GuiObject") then
			return false
		end
		local sg = obj:FindFirstAncestorWhichIsA("ScreenGui")
		if not sg or isIgnoredScreenGui(sg) then
			return false
		end
		return true
	end

	local function paintGuiObject(obj)
		if not PCfg.Enabled or not LZZMODS.Spawn.Ready or CrosshairSystem._unloaded or isPainting[obj] then
			return
		end
		if not shouldStyleObj(obj) then
			return
		end

		if not colorBackups[obj] then
			local snap = {
				BackgroundColor3 = obj.BackgroundColor3,
				BorderSizePixel = obj.BorderSizePixel,
			}
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				snap.TextColor3 = obj.TextColor3
			end
			if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
				snap.ImageColor3 = obj.ImageColor3
			end
			colorBackups[obj] = snap
		end

		isPainting[obj] = true
		pcall(function()
			local isBtn = obj:IsA("GuiButton")
			obj.BackgroundColor3 = isBtn and PCfg.ButtonColor or PCfg.BackgroundColor
			if PCfg.RemoveBorders then
				obj.BorderSizePixel = 0
			elseif colorBackups[obj] then
				obj.BorderSizePixel = colorBackups[obj].BorderSizePixel
			end

			if obj:IsA("TextButton") then
				obj.TextColor3 = PCfg.ButtonTextColor
			elseif obj:IsA("TextLabel") or obj:IsA("TextBox") then
				obj.TextColor3 = PCfg.TextColor
			end

			if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
				if PCfg.TintImages then
					obj.ImageColor3 = PCfg.ImageTintColor
				elseif colorBackups[obj] and colorBackups[obj].ImageColor3 then
					obj.ImageColor3 = colorBackups[obj].ImageColor3
				end
			end
		end)
		isPainting[obj] = nil

		if not propConns[obj] then
			local list = {}
			table.insert(list, obj:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
				if PCfg.Enabled and not isPainting[obj] then
					paintGuiObject(obj)
				end
			end))
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				table.insert(list, obj:GetPropertyChangedSignal("TextColor3"):Connect(function()
					if PCfg.Enabled and not isPainting[obj] then
						paintGuiObject(obj)
					end
				end))
			end
			propConns[obj] = list
		end
	end

	local function clearAllColorLocks()
		for obj, list in pairs(propConns) do
			for _, c in ipairs(list) do
				pcall(function()
					c:Disconnect()
				end)
			end
			propConns[obj] = nil
		end
	end

	function PlColor:RestoreAll()
		clearAllColorLocks()
		for obj, snap in pairs(colorBackups) do
			if typeof(obj) == "Instance" and obj.Parent then
				isPainting[obj] = true
				pcall(function()
					obj.BackgroundColor3 = snap.BackgroundColor3
					obj.BorderSizePixel = snap.BorderSizePixel
					if snap.TextColor3 and (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then
						obj.TextColor3 = snap.TextColor3
					end
					if snap.ImageColor3 and (obj:IsA("ImageLabel") or obj:IsA("ImageButton")) then
						obj.ImageColor3 = snap.ImageColor3
					end
				end)
				isPainting[obj] = nil
			end
			colorBackups[obj] = nil
		end
	end

	function PlColor:ApplyAll()
		if CrosshairSystem._unloaded then
			return
		end
		if not PCfg.Enabled then
			self:RestoreAll()
			return
		end
		if not LZZMODS.Spawn.Ready then
			LZZMODS.Spawn:Warn()
			return
		end
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		for _, desc in ipairs(pg:GetDescendants()) do
			if desc:IsA("GuiObject") then
				paintGuiObject(desc)
			end
		end
	end

	-- Coalesces many changes (color picker dragging) into one repaint.
	local refreshQueued = false
	function PlColor:Refresh()
		if refreshQueued then
			return
		end
		refreshQueued = true
		task.delay(0.05, function()
			refreshQueued = false
			if PCfg.Enabled then
				PlColor:ApplyAll()
			end
		end)
	end

	LZZMODS.Spawn:OnReady(function()
		if PCfg.Enabled then
			PlColor:ApplyAll()
		end
	end)

	local pg = localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 5)
	if pg then
		CrosshairSystem:TrackConn(pg.DescendantAdded:Connect(function(desc)
			if PCfg.Enabled and LZZMODS.Spawn.Ready and desc:IsA("GuiObject") and not CrosshairSystem._unloaded then
				task.defer(function()
					paintGuiObject(desc)
				end)
			end
		end))
	end

	LZZMODS:OnUnload(function()
		PCfg.Enabled = false
		PlColor:RestoreAll()
	end)
end

local function __buildPlPos()
	local PlPos = {
		Config = {
			Snap = true,
			SnapSize = 5,
			LockPositions = false,
			ExcludeRobloxChat = true,
			PickMode = "Smart",
		},
		EditMode = false,
	}
	LZZMODS.PlPos = PlPos
	local PosCfg = PlPos.Config

	local originalState = setmetatable({}, { __mode = "k" })
	local unpackedLayouts = {}
	local deletedItems = {}
	local customImageFiles = {}
	local savedStore = { positions = {}, unpacked = {}, props = {} }
	local selectedList = {}
	local selectedSet = {}
	local undoStack = {}
	local posLocks = setmetatable({}, { __mode = "k" })
	local isSettingPos = setmetatable({}, { __mode = "k" })

	local editorGui = nil
	local highlightPool = {}
	local hoverBox = nil
	local marqueeBox = nil
	local guideX = nil
	local guideY = nil

	local ui = {
		Expanded = setmetatable({}, { __mode = "k" }),
		Filter = "",
		Sources = { PlayerGui = true, gethui = true, CoreGui = false, Library = false, OnlyEnabled = true },
		propEls = {},
		live = {},
		SelectedSg = nil,
	}
	local editorConns = {}
	local inspConns = {}

	for _, oldName in ipairs({ "LZZ_PlGuiEditor", "LZZ_PlGuiIsland", "LZZ_PlGuiTree", "LZZ_PlGuiInspector", "LZZ_PlGuiLayoutHold", "LZZ_PlGuiDeletedHold" }) do
		local old = guiParent:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	local layoutHoldFolder = makeInst("Folder", { Name = "LZZ_PlGuiLayoutHold" }, guiParent)
	local deletedHoldFolder = makeInst("Folder", { Name = "LZZ_PlGuiDeletedHold" }, guiParent)

	local function isIgnoredScreenGui(sg)
		if not sg or not sg:IsA("ScreenGui") then
			return true
		end
		if Window and sg == Window.Gui then
			return true
		end
		local n = sg.Name
		if string.sub(n, 1, 4) == "LZZ_" or string.sub(n, 1, 7) == "LZZMODS" or string.sub(n, 1, 16) == "RAMPAGEUILIBRARY" then
			return true
		end
		if PosCfg.ExcludeRobloxChat and (n == "Chat" or n == "BubbleChat" or n == "Freecam") then
			return true
		end
		return false
	end

	local function getGuiPath(obj)
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg or not obj or not obj:IsDescendantOf(pg) then
			return nil
		end
		local segments = {}
		local cur = obj
		while cur and cur ~= pg do
			local parent = cur.Parent
			local sameCount = 0
			local myIdx = 1
			if parent then
				for _, child in ipairs(parent:GetChildren()) do
					if child.Name == cur.Name then
						sameCount += 1
						if child == cur then
							myIdx = sameCount
						end
					end
				end
			end
			local seg = cur.Name
			if sameCount > 1 then
				seg = seg .. "#" .. tostring(myIdx)
			end
			table.insert(segments, 1, seg)
			cur = parent
		end
		return table.concat(segments, "/")
	end

	local function findByGuiPath(pathStr)
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg or type(pathStr) ~= "string" or pathStr == "" then
			return nil
		end
		local cur = pg
		for seg in string.gmatch(pathStr, "[^/]+") do
			local base, idxStr = string.match(seg, "^(.-)#(%d+)$")
			if base and idxStr then
				local targetIdx = tonumber(idxStr)
				local count = 0
				local found = nil
				for _, child in ipairs(cur:GetChildren()) do
					if child.Name == base then
						count += 1
						if count == targetIdx then
							found = child
							break
						end
					end
				end
				cur = found
			else
				cur = cur:FindFirstChild(seg)
			end
			if not cur then
				return nil
			end
		end
		return cur
	end

	local function ensureOriginal(obj)
		if obj and obj:IsA("GuiObject") and not originalState[obj] then
			local snap = {
				Position = obj.Position,
				Size = obj.Size,
				BackgroundTransparency = obj.BackgroundTransparency,
				BackgroundColor3 = obj.BackgroundColor3,
				Visible = obj.Visible,
				Parent = obj.Parent,
				Rotation = obj.Rotation,
				ZIndex = obj.ZIndex,
			}
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				snap.TextTransparency = obj.TextTransparency
				snap.TextColor3 = obj.TextColor3
				snap.Text = obj.Text
				snap.TextSize = obj.TextSize
				snap.Font = obj.Font
			end
			if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
				snap.ImageTransparency = obj.ImageTransparency
				snap.ImageColor3 = obj.ImageColor3
				snap.Image = obj.Image
				snap.ScaleType = obj.ScaleType
			end
			originalState[obj] = snap
		end
	end

	local function colorToHex(c)
		return string.format("#%02X%02X%02X", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
	end

	local function hexToColor(text)
		local clean = string.gsub(tostring(text or ""), "[#%s]", "")
		if #clean == 6 then
			local r, g, b = tonumber(clean:sub(1, 2), 16), tonumber(clean:sub(3, 4), 16), tonumber(clean:sub(5, 6), 16)
			if r and g and b then
				return Color3.fromRGB(r, g, b)
			end
		end
		return nil
	end

	local function isTextObj(obj)
		return obj and (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox"))
	end

	local function isImageObj(obj)
		return obj and (obj:IsA("ImageLabel") or obj:IsA("ImageButton"))
	end

	local function getCumulativeScale(obj)
		local s = 1
		local cur = obj and obj.Parent
		while cur do
			local uiScale = cur:FindFirstChildOfClass("UIScale")
			if uiScale then
				s *= uiScale.Scale
			end
			if cur:IsA("ScreenGui") then
				break
			end
			cur = cur.Parent
		end
		return math.max(s, 0.05)
	end

	local function getScreenRect(obj)
		local sg = obj:FindFirstAncestorWhichIsA("ScreenGui")
		local inset = GuiService:GetGuiInset()
		local offset = (sg and not sg.IgnoreGuiInset) and inset or Vector2.zero
		return obj.AbsolutePosition + offset, obj.AbsoluteSize
	end

	local function isFullScreenWrapper(obj)
		if not obj:IsA("GuiObject") then
			return false
		end
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local sz = obj.AbsoluteSize
		return sz.X >= vp.X * 0.90 and sz.Y >= vp.Y * 0.90 and obj.BackgroundTransparency >= 0.95
	end

	local function isVisibleInTree(obj)
		local cur = obj
		while cur do
			if cur:IsA("ScreenGui") then
				return cur.Enabled
			elseif cur:IsA("GuiObject") then
				if not cur.Visible then
					return false
				end
			end
			cur = cur.Parent
		end
		return true
	end

	local function findParentLayout(obj)
		local parent = obj and obj.Parent
		if not parent then
			return nil
		end
		return parent:FindFirstChildOfClass("UIListLayout")
			or parent:FindFirstChildOfClass("UIGridLayout")
			or parent:FindFirstChildOfClass("UIPageLayout")
			or parent:FindFirstChildOfClass("UITableLayout")
	end

	local function unpackParentGroup(parentObj)
		if not parentObj or not parentObj:IsA("GuiObject") then
			return false
		end
		local layout = parentObj:FindFirstChildOfClass("UIListLayout")
			or parentObj:FindFirstChildOfClass("UIGridLayout")
			or parentObj:FindFirstChildOfClass("UIPageLayout")
			or parentObj:FindFirstChildOfClass("UITableLayout")
		if not layout then
			return false
		end

		local parentRectPos = select(1, getScreenRect(parentObj))
		local parentScale = getCumulativeScale(parentObj:FindFirstChildOfClass("GuiObject") or parentObj)

		local childSnapshots = {}
		for _, child in ipairs(parentObj:GetChildren()) do
			if child:IsA("GuiObject") then
				ensureOriginal(child)
				local cPos, cSize = getScreenRect(child)
				local cScale = getCumulativeScale(child)
				table.insert(childSnapshots, {
					child = child,
					relX = (cPos.X - parentRectPos.X) / parentScale,
					relY = (cPos.Y - parentRectPos.Y) / parentScale,
					w = cSize.X / cScale,
					h = cSize.Y / cScale,
				})
			end
		end

		unpackedLayouts[parentObj] = { layout = layout, origParent = parentObj }
		layout.Parent = layoutHoldFolder

		for _, snap in ipairs(childSnapshots) do
			isSettingPos[snap.child] = true
			snap.child.Position = UDim2.fromOffset(math.round(snap.relX), math.round(snap.relY))
			snap.child.Size = UDim2.fromOffset(math.round(snap.w), math.round(snap.h))
			isSettingPos[snap.child] = nil
		end
		return true
	end

	local function repackParentGroup(parentObj)
		local entry = unpackedLayouts[parentObj]
		if not entry then
			return
		end
		if entry.layout and entry.origParent and entry.origParent.Parent then
			entry.layout.Parent = entry.origParent
		end
		unpackedLayouts[parentObj] = nil
	end

	local function getCandidatesAt(mousePos)
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return {}
		end
		local hits = {}
		for _, sg in ipairs(pg:GetChildren()) do
			if sg:IsA("ScreenGui") and sg.Enabled and not isIgnoredScreenGui(sg) then
				for _, desc in ipairs(sg:GetDescendants()) do
					if desc:IsA("GuiObject") and isVisibleInTree(desc) then
						local p, s = getScreenRect(desc)
						if s.X >= 6 and s.Y >= 6
							and mousePos.X >= p.X and mousePos.X <= p.X + s.X
							and mousePos.Y >= p.Y and mousePos.Y <= p.Y + s.Y
						then
							local area = s.X * s.Y
							local depth = 0
							local c = desc
							while c and c ~= sg do
								depth += 1
								c = c.Parent
							end
							table.insert(hits, {
								obj = desc,
								depth = depth,
								area = area,
								fullscreen = isFullScreenWrapper(desc),
							})
						end
					end
				end
			end
		end
		table.sort(hits, function(a, b)
			if a.depth ~= b.depth then
				return a.depth > b.depth
			end
			return a.area < b.area
		end)
		return hits
	end

	local function pickCandidate(hits)
		local nonFull = {}
		for _, h in ipairs(hits) do
			if not h.fullscreen then
				table.insert(nonFull, h)
			end
		end
		if #nonFull == 0 then
			return nil
		end
		if PosCfg.PickMode == "Deep" then
			return nonFull[1].obj
		elseif PosCfg.PickMode == "Panel" then
			return nonFull[#nonFull].obj
		else

			local chosen = nonFull[#nonFull].obj

			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			if #nonFull > 1 and nonFull[#nonFull].area > (vp.X * vp.Y * 0.45) then
				for i = #nonFull - 1, 1, -1 do
					if nonFull[i].area <= (vp.X * vp.Y * 0.45) then
						chosen = nonFull[i].obj
						break
					end
				end
			end
			return chosen
		end
	end

	local function hookPosLock(obj)
		if posLocks[obj] or not PosCfg.LockPositions then
			return
		end
		local path = getGuiPath(obj)
		if not path or not savedStore.positions[path] then
			return
		end
		posLocks[obj] = obj:GetPropertyChangedSignal("Position"):Connect(function()
			if PosCfg.LockPositions and not PlPos.EditMode and not isSettingPos[obj] then
				local pData = savedStore.positions[path]
				if pData then
					isSettingPos[obj] = true
					obj.Position = UDim2.new(pData.xs, pData.xo, pData.ys, pData.yo)
					isSettingPos[obj] = nil
				end
			end
		end)
	end

	local function clearPosLocks()
		for obj, conn in pairs(posLocks) do
			pcall(function()
				conn:Disconnect()
			end)
			posLocks[obj] = nil
		end
	end

	local function applySavedEntry(obj, entry)
		if not obj or not obj:IsA("GuiObject") or not entry then
			return
		end
		ensureOriginal(obj)
		isSettingPos[obj] = true
		obj.Position = UDim2.new(entry.xs, entry.xo, entry.ys, entry.yo)
		if entry.sx then
			obj.Size = UDim2.new(entry.sx, entry.sxo, entry.sy, entry.syo)
		end
		isSettingPos[obj] = nil
		if PosCfg.LockPositions then
			hookPosLock(obj)
		end
	end

	local function applySavedPropEntry(obj, entry)
		if not obj or not obj:IsA("GuiObject") or type(entry) ~= "table" then
			return
		end
		ensureOriginal(obj)
		pcall(function()
			if entry.deleted then
				if not deletedItems[obj] and obj.Parent ~= deletedHoldFolder then
					deletedItems[obj] = { origParent = obj.Parent, path = getGuiPath(obj) }
					obj.Parent = deletedHoldFolder
				end
				return
			end
			if entry.visible ~= nil then
				obj.Visible = entry.visible
			end
			if entry.rot ~= nil then
				obj.Rotation = entry.rot
			end
			if entry.zidx ~= nil then
				obj.ZIndex = entry.zidx
			end
			if entry.bgTransp ~= nil then
				obj.BackgroundTransparency = entry.bgTransp
			end
			if entry.bgColor then
				local c = hexToColor(entry.bgColor)
				if c then
					obj.BackgroundColor3 = c
				end
			end
			if isTextObj(obj) then
				if entry.textTransp ~= nil then
					obj.TextTransparency = entry.textTransp
				end
				if entry.textColor then
					local c = hexToColor(entry.textColor)
					if c then
						obj.TextColor3 = c
					end
				end
				if entry.text ~= nil then
					obj.Text = entry.text
				end
				if entry.textSize ~= nil then
					obj.TextSize = entry.textSize
				end
				if entry.font ~= nil and Enum.Font[entry.font] then
					obj.Font = Enum.Font[entry.font]
				end
			end
			if isImageObj(obj) then
				if entry.imgTransp ~= nil then
					obj.ImageTransparency = entry.imgTransp
				end
				if entry.imgColor then
					local c = hexToColor(entry.imgColor)
					if c then
						obj.ImageColor3 = c
					end
				end
				if entry.scaleType ~= nil and Enum.ScaleType[entry.scaleType] then
					obj.ScaleType = Enum.ScaleType[entry.scaleType]
				end
				if entry.imageFile and entry.imageFile ~= "" then
					local resolved = LZZMODS:ResolveCustomAsset(entry.imageFile)
					if resolved ~= "" then
						obj.Image = resolved
						customImageFiles[obj] = entry.imageFile
					end
				elseif entry.imageId ~= nil then
					obj.Image = entry.imageId
					customImageFiles[obj] = nil
				end
			end
		end)
	end

	local function hasSavedData()
		return next(savedStore.positions) ~= nil or next(savedStore.props) ~= nil or next(savedStore.unpacked) ~= nil
	end

	function PlPos:ApplySavedAll()
		if CrosshairSystem._unloaded or not LZZMODS.Spawn.Ready or not hasSavedData() then
			return
		end
		for parentPath, flag in pairs(savedStore.unpacked or {}) do
			if flag then
				local parentObj = findByGuiPath(parentPath)
				if parentObj and not unpackedLayouts[parentObj] then
					unpackParentGroup(parentObj)
				end
			end
		end
		for pathStr, entry in pairs(savedStore.positions or {}) do
			local obj = findByGuiPath(pathStr)
			if obj then
				applySavedEntry(obj, entry)
			end
		end
		for pathStr, pEntry in pairs(savedStore.props or {}) do
			local obj = findByGuiPath(pathStr)
			if obj then
				applySavedPropEntry(obj, pEntry)
			end
		end
	end

	function PlPos:CaptureEditsToStore()
		local nextPositions = table.clone(savedStore.positions or {})
		local nextUnpacked = table.clone(savedStore.unpacked or {})
		local nextProps = table.clone(savedStore.props or {})

		for parentObj in pairs(unpackedLayouts) do
			if typeof(parentObj) == "Instance" and parentObj.Parent then
				local pPath = getGuiPath(parentObj)
				if pPath then
					nextUnpacked[pPath] = true
				end
			end
		end

		for obj, dInfo in pairs(deletedItems) do
			if typeof(obj) == "Instance" and dInfo.path then
				nextProps[dInfo.path] = nextProps[dInfo.path] or {}
				nextProps[dInfo.path].deleted = true
			end
		end

		for obj, orig in pairs(originalState) do
			if typeof(obj) == "Instance" and obj.Parent and obj.Parent ~= deletedHoldFolder then
				local pathStr = getGuiPath(obj)
				if pathStr then
					if obj.Position ~= orig.Position or obj.Size ~= orig.Size then
						local p, s = obj.Position, obj.Size
						nextPositions[pathStr] = {
							xs = p.X.Scale,
							xo = p.X.Offset,
							ys = p.Y.Scale,
							yo = p.Y.Offset,
							sx = (s ~= orig.Size) and s.X.Scale or nil,
							sxo = (s ~= orig.Size) and s.X.Offset or nil,
							sy = (s ~= orig.Size) and s.Y.Scale or nil,
							syo = (s ~= orig.Size) and s.Y.Offset or nil,
						}
						hookPosLock(obj)
					else
						nextPositions[pathStr] = nil
					end

					local pOut = {}
					local hasProp = false
					if math.abs(obj.BackgroundTransparency - orig.BackgroundTransparency) > 0.005 then
						pOut.bgTransp = math.round(obj.BackgroundTransparency * 100) / 100
						hasProp = true
					end
					if obj.BackgroundColor3 ~= orig.BackgroundColor3 then
						pOut.bgColor = colorToHex(obj.BackgroundColor3)
						hasProp = true
					end
					if obj.Visible ~= orig.Visible then
						pOut.visible = obj.Visible
						hasProp = true
					end
					if orig.Rotation ~= nil and math.abs(obj.Rotation - orig.Rotation) > 0.01 then
						pOut.rot = math.round(obj.Rotation * 100) / 100
						hasProp = true
					end
					if orig.ZIndex ~= nil and obj.ZIndex ~= orig.ZIndex then
						pOut.zidx = obj.ZIndex
						hasProp = true
					end
					if isTextObj(obj) then
						if orig.TextTransparency and math.abs(obj.TextTransparency - orig.TextTransparency) > 0.005 then
							pOut.textTransp = math.round(obj.TextTransparency * 100) / 100
							hasProp = true
						end
						if orig.TextColor3 and obj.TextColor3 ~= orig.TextColor3 then
							pOut.textColor = colorToHex(obj.TextColor3)
							hasProp = true
						end
						if orig.Text ~= nil and obj.Text ~= orig.Text then
							pOut.text = obj.Text
							hasProp = true
						end
						if orig.TextSize ~= nil and obj.TextSize ~= orig.TextSize then
							pOut.textSize = obj.TextSize
							hasProp = true
						end
						if orig.Font ~= nil and obj.Font ~= orig.Font then
							pOut.font = obj.Font.Name
							hasProp = true
						end
					end
					if isImageObj(obj) then
						if orig.ImageTransparency and math.abs(obj.ImageTransparency - orig.ImageTransparency) > 0.005 then
							pOut.imgTransp = math.round(obj.ImageTransparency * 100) / 100
							hasProp = true
						end
						if orig.ImageColor3 and obj.ImageColor3 ~= orig.ImageColor3 then
							pOut.imgColor = colorToHex(obj.ImageColor3)
							hasProp = true
						end
						if customImageFiles[obj] then
							pOut.imageFile = customImageFiles[obj]
							hasProp = true
						elseif orig.Image ~= nil and obj.Image ~= orig.Image then
							pOut.imageId = obj.Image
							hasProp = true
						end
						if orig.ScaleType ~= nil and obj.ScaleType ~= orig.ScaleType then
							pOut.scaleType = obj.ScaleType.Name
							hasProp = true
						end
					end
					nextProps[pathStr] = hasProp and pOut or nil
				end
			end
		end

		savedStore = { positions = nextPositions, unpacked = nextUnpacked, props = nextProps }
		return savedStore
	end

	function PlPos:ExportState()
		return self:CaptureEditsToStore()
	end

	function PlPos:ImportState(data)
		if type(data) ~= "table" then
			return
		end
		savedStore = {
			positions = type(data.positions) == "table" and data.positions or {},
			unpacked = type(data.unpacked) == "table" and data.unpacked or {},
			props = type(data.props) == "table" and data.props or {},
		}
		self.Loaded = true
		if not LZZMODS.Spawn.Ready and hasSavedData() then
			LZZMODS.Spawn:Warn()
		end
		self:ApplySavedAll()
	end

	LZZMODS.Spawn:OnReady(function()
		if PlPos.Loaded and not PlPos.EditMode then
			PlPos:ApplySavedAll()
		end
	end)

	local function pushUndoSnapshot(targets)
		local snap = {}
		for _, obj in ipairs(targets) do
			if obj and obj.Parent then
				snap[obj] = obj.Position
			end
		end
		if next(snap) ~= nil then
			table.insert(undoStack, snap)
			if #undoStack > 25 then
				table.remove(undoStack, 1)
			end
		end
	end

	local function clearSelection()
		table.clear(selectedList)
		table.clear(selectedSet)
	end

	local function addSelection(obj)
		if not obj or not obj:IsA("GuiObject") or selectedSet[obj] then
			return
		end
		ensureOriginal(obj)
		selectedSet[obj] = true
		table.insert(selectedList, obj)
	end

	local function removeSelection(obj)
		if not selectedSet[obj] then
			return
		end
		selectedSet[obj] = nil
		local idx = table.find(selectedList, obj)
		if idx then
			table.remove(selectedList, idx)
		end
	end

	local function refreshIslandStatus()
		if not ui.statusLabel then
			return
		end
		local count = #selectedList
		local text, anyLayout = "None selected  (click a GUI)", false
		if count == 1 then
			anyLayout = findParentLayout(selectedList[1]) ~= nil
			text = selectedList[1].Name .. (anyLayout and "  [In Layout]" or "")
		elseif count > 1 then
			for _, item in ipairs(selectedList) do
				if findParentLayout(item) then
					anyLayout = true
					break
				end
			end
			text = tostring(count) .. " selected" .. (anyLayout and "  [In Layout]" or "")
		end
		pcall(function()
			ui.statusLabel:Set(text)
		end)
		if ui.unpackBtn then
			pcall(function()
				ui.unpackBtn:SetText(anyLayout and "Unpack*" or "Unpack")
			end)
		end
	end

	local openContextMenu
	local rebuildTreeRows
	local refreshTreeHighlight
	local refreshInspector
	local openInspector
	local closeInspector
	local rebuildProps
	local hidePanels

	local function restoreObjProps(obj)
		local orig = originalState[obj]
		if not orig then
			return
		end
		if deletedItems[obj] then
			local dInfo = deletedItems[obj]
			if dInfo.origParent and dInfo.origParent.Parent then
				obj.Parent = dInfo.origParent
			end
			deletedItems[obj] = nil
		end
		isSettingPos[obj] = true
		pcall(function()
			obj.Position = orig.Position
			obj.Size = orig.Size
			obj.BackgroundTransparency = orig.BackgroundTransparency
			obj.BackgroundColor3 = orig.BackgroundColor3
			obj.Visible = orig.Visible
			if orig.Rotation ~= nil then obj.Rotation = orig.Rotation end
			if orig.ZIndex ~= nil then obj.ZIndex = orig.ZIndex end
			if isTextObj(obj) then
				if orig.TextTransparency ~= nil then obj.TextTransparency = orig.TextTransparency end
				if orig.TextColor3 then obj.TextColor3 = orig.TextColor3 end
				if orig.Text ~= nil then obj.Text = orig.Text end
				if orig.TextSize ~= nil then obj.TextSize = orig.TextSize end
				if orig.Font ~= nil then obj.Font = orig.Font end
			end
			if isImageObj(obj) then
				if orig.ImageTransparency ~= nil then obj.ImageTransparency = orig.ImageTransparency end
				if orig.ImageColor3 then obj.ImageColor3 = orig.ImageColor3 end
				if orig.Image ~= nil then obj.Image = orig.Image end
				if orig.ScaleType ~= nil then obj.ScaleType = orig.ScaleType end
			end
		end)
		customImageFiles[obj] = nil
		isSettingPos[obj] = nil
	end

	local function autoUnpackSelected()
		local did = false
		for _, obj in ipairs(selectedList) do
			if obj and obj.Parent and obj.Parent:IsA("GuiObject") and findParentLayout(obj) then
				if unpackParentGroup(obj.Parent) then
					did = true
				end
			end
		end
		return did
	end

	local function syncHighlights()
		for _, box in ipairs(highlightPool) do
			box.Visible = false
		end
		local idx = 0
		for _, obj in ipairs(selectedList) do
			if editorGui and obj and obj.Parent and obj.Parent ~= deletedHoldFolder and isVisibleInTree(obj) then
				idx += 1
				local box = highlightPool[idx]
				if not box then
					box = makeInst("Frame", {
						BackgroundColor3 = Color3.fromRGB(60, 165, 255),
						BackgroundTransparency = 0.86,
						BorderSizePixel = 0,
						ZIndex = 10,
					}, editorGui)
					makeInst("UIStroke", { Color = Color3.fromRGB(70, 185, 255), Thickness = 2 }, box)
					highlightPool[idx] = box
				end
				local p, s = getScreenRect(obj)
				box.Visible = true
				box.Position = UDim2.fromOffset(p.X, p.Y)
				box.Size = UDim2.fromOffset(math.max(4, s.X), math.max(4, s.Y))
			end
		end
		refreshIslandStatus()
		if refreshTreeHighlight then
			refreshTreeHighlight()
		end
		if refreshInspector then
			refreshInspector()
		end
		if PlPos.OnSelectionChanged then
			pcall(PlPos.OnSelectionChanged)
		end
	end

	PlPos.OnSelectionChanged = nil
	PlPos.OpenPanel = nil
	PlPos.PointInPanel = nil

	function PlPos:GetSelected()
		return selectedList
	end

	function PlPos:IsSelected(obj)
		return selectedSet[obj] == true
	end

	function PlPos:SelectOnly(obj)
		clearSelection()
		if obj and obj:IsA("GuiObject") then
			addSelection(obj)
		end
		syncHighlights()
	end

	function PlPos:ToggleSelect(obj)
		if obj and obj:IsA("GuiObject") then
			if selectedSet[obj] then
				removeSelection(obj)
			else
				addSelection(obj)
			end
		end
		syncHighlights()
	end

	function PlPos:RefreshInspector(force)
		if refreshInspector then
			refreshInspector(force)
		end
	end

	function PlPos:ResetSelected()
		if #selectedList == 0 then
			Library:Notify({ Title = "GUIS", Content = "Select one or more elements first.", Type = "warning", Duration = 2 })
			return
		end
		pushUndoSnapshot(selectedList)
		for _, obj in ipairs(selectedList) do
			if obj and obj.Parent then
				local parentObj = obj.Parent
				if unpackedLayouts[parentObj] then
					repackParentGroup(parentObj)
					local pPath = getGuiPath(parentObj)
					if pPath and savedStore.unpacked then
						savedStore.unpacked[pPath] = nil
					end
				end
				restoreObjProps(obj)
				local pathStr = getGuiPath(obj)
				if pathStr then
					if savedStore.positions then savedStore.positions[pathStr] = nil end
					if savedStore.props then savedStore.props[pathStr] = nil end
				end
			end
		end
		syncHighlights()
		if rebuildTreeRows then
			rebuildTreeRows()
		end
		Library:Notify({ Title = "GUIS", Content = "Reset selected GUI(s).", Type = "info", Duration = 2 })
	end

	function PlPos:ResetAll()
		local allObjs = {}
		for obj in pairs(originalState) do
			if typeof(obj) == "Instance" and obj.Parent then
				table.insert(allObjs, obj)
			end
		end
		pushUndoSnapshot(allObjs)

		for parentObj in pairs(table.clone(unpackedLayouts)) do
			repackParentGroup(parentObj)
		end
		for obj in pairs(originalState) do
			if typeof(obj) == "Instance" and obj.Parent then
				restoreObjProps(obj)
			end
		end
		clearPosLocks()
		savedStore = { positions = {}, unpacked = {}, props = {} }

		syncHighlights()
		if rebuildTreeRows then
			rebuildTreeRows()
		end
		Library:Notify({ Title = "GUIS", Content = "All GUIs reset.", Type = "info", Duration = 2.5 })
	end

	local function destroyEditorUi()
		if hidePanels then
			hidePanels()
		end
		for _, c in ipairs(editorConns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(editorConns)
		table.clear(highlightPool)
		hoverBox = nil
		marqueeBox = nil
		guideX = nil
		guideY = nil
		if editorGui then
			editorGui:Destroy()
			editorGui = nil
		end
	end

	local function isPointInRectObj(pos, frame)
		if not frame or not frame.Parent or not frame.Visible then
			return false
		end
		local p, s = getScreenRect(frame)
		return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
	end

	local function isPointInIsland(pos)
		if #Library.Extras.Dialogs > 0 or Library:PointInContextMenu(pos) then
			return true
		end
		for _, w in ipairs({ ui.treeWin, ui.propsWin }) do
			if w and w.Open and w.Main and isPointInRectObj(pos, w.Main) then
				return true
			end
		end

		if Window and Window.Open then
			return true
		end
		return false
	end

	local createdItems = setmetatable({}, { __mode = "k" })
	local inspectorIds = setmetatable({}, { __mode = "k" })
	local inspectorIdCount = 0
	local function inspectorIdOf(obj)
		local id = inspectorIds[obj]
		if not id then
			inspectorIdCount += 1
			id = inspectorIdCount
			inspectorIds[obj] = id
		end
		return id
	end

	local FONT_NAMES, SCALE_NAMES = {}, {}
	for _, item in ipairs(Enum.Font:GetEnumItems()) do
		if item.Name ~= "Unknown" then
			table.insert(FONT_NAMES, item.Name)
		end
	end
	table.sort(FONT_NAMES)
	for _, item in ipairs(Enum.ScaleType:GetEnumItems()) do
		table.insert(SCALE_NAMES, item.Name)
	end
	local CREATE_CLASSES = { "Frame", "TextLabel", "TextButton", "TextBox", "ImageLabel", "ImageButton", "ScrollingFrame" }

	local function notify(text, kind)
		Library:Notify({ Title = "GUIS", Content = text, Type = kind or "info", Duration = 2 })
	end

	local function playerGui()
		return localPlayer:FindFirstChildOfClass("PlayerGui")
	end

	local function isLibraryScreenGui(sg)
		if Window and sg == Window.Gui then
			return true
		end
		local n = sg.Name
		return string.sub(n, 1, 4) == "LZZ_" or string.sub(n, 1, 7) == "LZZMODS" or string.sub(n, 1, 16) == "RAMPAGEUILIBRARY"
	end

	local function screenGuiOf(inst)
		if not inst then
			return nil
		end
		if inst:IsA("ScreenGui") then
			return inst
		end
		return inst:FindFirstAncestorWhichIsA("ScreenGui")
	end

	local function eachSelected(filter, fn)
		for _, obj in ipairs(table.clone(selectedList)) do
			if obj and obj.Parent and obj.Parent ~= deletedHoldFolder and (not filter or filter(obj)) then
				ensureOriginal(obj)
				pcall(fn, obj)
			end
		end
	end

	local function closeContextMenu()
		Library:CloseContextMenu()
	end

	local function treeRoots()
		local roots = {}
		local pg = playerGui()
		if pg and ui.Sources.PlayerGui then
			table.insert(roots, { tag = "PG", inst = pg })
		end
		if ui.Sources.gethui and typeof(gethui) == "function" then
			local ok, h = pcall(gethui)
			if ok and typeof(h) == "Instance" and h ~= pg then
				table.insert(roots, { tag = "HUI", inst = h })
			end
		end
		if ui.Sources.CoreGui then
			local ok, cg = pcall(function()
				return game:GetService("CoreGui")
			end)
			if ok and cg then
				table.insert(roots, { tag = "CG", inst = cg })
			end
		end
		return roots
	end

	local function collectScreenGuis()
		local list, seen = {}, {}
		for _, root in ipairs(treeRoots()) do
			local ok, children = pcall(function()
				return root.inst:GetChildren()
			end)
			if ok then
				for _, sg in ipairs(children) do
					if sg:IsA("ScreenGui") and not seen[sg] then
						seen[sg] = true
						if (ui.Sources.Library or not isLibraryScreenGui(sg)) and (not ui.Sources.OnlyEnabled or sg.Enabled) then
							table.insert(list, { sg = sg, tag = root.tag })
						end
					end
				end
			end
		end
		table.sort(list, function(a, b)
			if a.sg.DisplayOrder ~= b.sg.DisplayOrder then
				return a.sg.DisplayOrder > b.sg.DisplayOrder
			end
			return a.sg.Name:lower() < b.sg.Name:lower()
		end)
		return list
	end

	local function hasGuiChild(node)
		for _, ch in ipairs(node:GetChildren()) do
			if ch:IsA("GuiObject") then
				return true
			end
		end
		return false
	end

	local function subtreeMatches(node, q)
		if string.find(node.Name:lower(), q, 1, true) then
			return true
		end
		for _, d in ipairs(node:GetDescendants()) do
			if d:IsA("GuiObject") and string.find(d.Name:lower(), q, 1, true) then
				return true
			end
		end
		return false
	end

	local function isRowSelected(inst)
		return selectedSet[inst] == true or ui.SelectedSg == inst
	end

	local function isRowPrimary(inst)
		return selectedList[1] == inst or ui.SelectedSg == inst
	end

	local function addTreeChildren(nodes, node, depth, q)
		if depth > 10 then
			return
		end
		local n = 0
		for _, ch in ipairs(node:GetChildren()) do
			if ch:IsA("GuiObject") and (q == "" or subtreeMatches(ch, q)) then
				n += 1
				if n > 80 then
					table.insert(nodes, { Id = {}, Text = "... more children", Depth = depth, Muted = true })
					break
				end
				local kids = hasGuiChild(ch)
				local expanded = (q ~= "" and kids) or ui.Expanded[ch] == true
				table.insert(nodes, {
					Id = ch,
					Text = (ch.Visible and "" or "(hidden) ") .. ch.Name .. "  [" .. ch.ClassName .. "]",
					Depth = depth,
					HasChildren = kids,
					Expanded = expanded,
					Selected = isRowSelected(ch),
					Primary = isRowPrimary(ch),
					Muted = not ch.Visible,
				})
				if expanded and kids then
					addTreeChildren(nodes, ch, depth + 1, q)
				end
			end
		end
	end

	local function buildNodes()
		local nodes = {}
		local q = string.lower(string.match(ui.Filter or "", "^%s*(.-)%s*$") or "")
		for _, e in ipairs(collectScreenGuis()) do
			local sg = e.sg
			if q == "" or subtreeMatches(sg, q) then
				local kids = hasGuiChild(sg)
				local expanded = (q ~= "" and kids) or ui.Expanded[sg] == true
				table.insert(nodes, {
					Id = sg,
					Text = "[" .. e.tag .. "] " .. sg.Name .. "  #" .. tostring(sg.DisplayOrder) .. (sg.Enabled and "" or "  (off)"),
					Depth = 0,
					HasChildren = kids,
					Expanded = expanded,
					Selected = isRowSelected(sg),
					Primary = isRowPrimary(sg),
					Bold = true,
					Muted = not sg.Enabled,
				})
				if expanded and kids then
					addTreeChildren(nodes, sg, 1, q)
				end
			end
		end
		return nodes
	end

	local function refreshTree(force)
		if not ui.tree or not ui.treeWin or not ui.treeWin.Gui or not ui.treeWin.Gui.Parent then
			return
		end
		local nodes = buildNodes()
		local parts = {}
		for i, n in ipairs(nodes) do
			parts[i] = tostring(inspectorIdOf(n.Id)) .. "|" .. n.Text .. "|" .. tostring(n.Depth) .. "|" .. (n.Expanded and "e" or "c")
				.. "|" .. (n.Primary and "P" or (n.Selected and "S" or "-"))
		end
		local sig = table.concat(parts, "\n")
		if sig == ui.treeSig and not force and not ui.reveal then
			return
		end
		ui.treeSig = sig
		ui.tree:SetNodes(nodes)
		if ui.reveal then
			ui.tree:Reveal(ui.reveal)
			ui.reveal = nil
		end
	end

	local function expandAncestors(inst)
		local anc = inst and inst.Parent
		while anc do
			if anc:IsA("GuiObject") or anc:IsA("ScreenGui") then
				ui.Expanded[anc] = true
			end
			if anc:IsA("ScreenGui") then
				break
			end
			anc = anc.Parent
		end
	end

	local function selectionSignature()
		local ids = {}
		for i, o in ipairs(selectedList) do
			ids[i] = tostring(inspectorIdOf(o))
		end
		return table.concat(ids, ",") .. "|" .. (ui.SelectedSg and tostring(inspectorIdOf(ui.SelectedSg)) or "")
	end

	local function styleNewObject(obj, className)
		obj.Name = "New" .. className
		obj.BorderSizePixel = 0
		obj.AnchorPoint = Vector2.new(0.5, 0.5)
		obj.Position = UDim2.fromScale(0.5, 0.5)
		if className == "Frame" then
			obj.Size = UDim2.fromOffset(160, 100)
			obj.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
		elseif className == "TextLabel" or className == "TextButton" or className == "TextBox" then
			obj.Size = UDim2.fromOffset(160, 40)
			obj.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
			obj.TextColor3 = Color3.fromRGB(240, 240, 240)
			obj.Font = Enum.Font.GothamMedium
			obj.TextSize = 14
			if className == "TextLabel" then
				obj.Text = "Label"
			elseif className == "TextButton" then
				obj.Text = "Button"
			else
				obj.Text = ""
				obj.PlaceholderText = "Type here..."
			end
		elseif className == "ImageLabel" or className == "ImageButton" then
			obj.Size = UDim2.fromOffset(100, 100)
			obj.BackgroundTransparency = 1
			obj.ScaleType = Enum.ScaleType.Fit
		elseif className == "ScrollingFrame" then
			obj.Size = UDim2.fromOffset(220, 160)
			obj.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
			obj.CanvasSize = UDim2.fromOffset(0, 480)
			obj.ScrollBarThickness = 4
		end
	end

	local function createScreenGui()
		local pg = playerGui()
		if not pg then
			notify("PlayerGui is not available.", "error")
			return nil
		end
		local sg = Instance.new("ScreenGui")
		sg.Name = "NewScreenGui"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 20
		sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		sg.Parent = pg
		createdItems[sg] = true
		ui.LastCreatedSg = sg
		return sg
	end

	local showPanels

	local function createGui(className, parent)
		if className == "ScreenGui" then
			local sg = createScreenGui()
			if sg then
				PlPos:SelectOnly(nil)
				ui.SelectedSg = sg
				ui.reveal = sg
				refreshTree(true)
				if refreshInspector then
					refreshInspector(true)
				end
			end
			return sg
		end
		if not parent or not parent.Parent then
			return nil
		end
		local ok, obj = pcall(function()
			return Instance.new(className)
		end)
		if not ok or not obj then
			return nil
		end
		styleNewObject(obj, className)
		obj.Parent = parent
		createdItems[obj] = true
		ui.Expanded[parent] = true
		expandAncestors(obj)
		ui.SelectedSg = nil
		PlPos:SelectOnly(obj)
		ui.reveal = obj
		refreshTree(true)
		if refreshInspector then
			refreshInspector(true)
		end
		return obj
	end

	local function createFromSelection(className)
		local parent = selectedList[1]
		if not parent or not parent.Parent then
			parent = ui.SelectedSg
		end
		if not parent or not parent.Parent then
			parent = (ui.LastCreatedSg and ui.LastCreatedSg.Parent) and ui.LastCreatedSg or createScreenGui()
		end
		if parent then
			createGui(className, parent)
		end
	end

	local function duplicateSelected()
		local clones = {}
		for _, obj in ipairs(table.clone(selectedList)) do
			if obj.Parent and obj.Parent ~= deletedHoldFolder then
				local ok, c = pcall(function()
					return obj:Clone()
				end)
				if ok and c then
					c.Name = obj.Name .. "Copy"
					c.Position = obj.Position + UDim2.fromOffset(12, 12)
					c.Parent = obj.Parent
					createdItems[c] = true
					table.insert(clones, c)
				end
			end
		end
		if #clones > 0 then
			clearSelection()
			for _, c in ipairs(clones) do
				addSelection(c)
			end
			syncHighlights()
			ui.reveal = clones[1]
			expandAncestors(clones[1])
			refreshTree(true)
			notify("Duplicated " .. tostring(#clones) .. " GUI(s).", "success")
		end
	end

	local function deleteSelectedGuis()
		for _, obj in ipairs(table.clone(selectedList)) do
			if obj and obj.Parent and obj.Parent ~= deletedHoldFolder then
				if createdItems[obj] then
					createdItems[obj] = nil
					obj:Destroy()
				else
					ensureOriginal(obj)
					deletedItems[obj] = { origParent = obj.Parent, path = getGuiPath(obj) }
					obj.Parent = deletedHoldFolder
				end
			end
		end
		clearSelection()
		syncHighlights()
		refreshTree(true)
		if refreshInspector then
			refreshInspector(true)
		end
	end

	local function applyImageId(raw)
		raw = string.gsub(tostring(raw or ""), "%s+", "")
		if raw == "" then
			return false
		end
		local finalId = tonumber(raw) and ("rbxassetid://" .. raw) or raw
		eachSelected(isImageObj, function(obj)
			obj.Image = finalId
			customImageFiles[obj] = nil
		end)
		return true
	end

	local function applyWorkspaceImage(filePath)
		local resolved = LZZMODS:ResolveCustomAsset(filePath)
		if resolved == "" then
			notify("getcustomasset failed for " .. tostring(filePath), "error")
			return false
		end
		eachSelected(isImageObj, function(obj)
			obj.Image = resolved
			customImageFiles[obj] = filePath
		end)
		return true
	end

	local function restoreImage()
		eachSelected(isImageObj, function(obj)
			local orig = originalState[obj]
			if orig and orig.Image ~= nil then
				obj.Image = orig.Image
			end
			customImageFiles[obj] = nil
		end)
	end

	local function workspaceFiles()
		local now = os.clock()
		if not ui.wsCache or now - ui.wsCacheAt > 10 then
			ui.wsCache = LZZMODS:ListWorkspaceFiles("image")
			ui.wsCacheAt = now
		end
		return ui.wsCache
	end

	local function shiftZ(mode)
		eachSelected(nil, function(o)
			if mode == "front" or mode == "back" then
				local limit = o.ZIndex
				for _, sib in ipairs(o.Parent:GetChildren()) do
					if sib:IsA("GuiObject") and sib ~= o then
						limit = (mode == "front") and math.max(limit, sib.ZIndex) or math.min(limit, sib.ZIndex)
					end
				end
				o.ZIndex = (mode == "front") and (limit + 1) or (limit - 1)
			elseif mode == "up" then
				o.ZIndex += 1
			else
				o.ZIndex -= 1
			end
		end)
	end

	local function copyPathOf(inst)
		local ok, full = pcall(function()
			return inst:GetFullName()
		end)
		full = ok and full or inst.Name
		if typeof(setclipboard) == "function" then
			pcall(setclipboard, full)
			notify("Path copied.", "success")
		else
			notify("Clipboard not supported by your executor.", "warning")
		end
	end

	local function afterMenuEdit()
		refreshTree(true)
		if refreshInspector then
			refreshInspector(true)
		end
	end

	local function createItemsFor(parent)
		local items = {}
		for _, class in ipairs(CREATE_CLASSES) do
			table.insert(items, {
				Text = class,
				Callback = function()
					createGui(class, parent)
				end,
			})
		end
		return items
	end

	local function transparencyItems(prefix, setter)
		local items = {}
		for _, pct in ipairs({ 0, 25, 50, 75, 100 }) do
			table.insert(items, {
				Text = prefix .. pct .. "%",
				Callback = function()
					setter(pct / 100)
					afterMenuEdit()
				end,
			})
		end
		return items
	end

	local function selectItems(primary)
		local function selectList(list)
			if #list == 0 then
				notify("Nothing to select.", "info")
				return
			end
			clearSelection()
			ui.SelectedSg = nil
			for _, o in ipairs(list) do
				addSelection(o)
			end
			expandAncestors(list[1])
			ui.reveal = list[1]
			syncHighlights()
			refreshTree(true)
		end
		return {
			{
				Text = "Parent",
				Icon = "corner-left-up",
				Disabled = not (primary.Parent and primary.Parent:IsA("GuiObject")),
				Callback = function()
					selectList({ primary.Parent })
				end,
			},
			{
				Text = "Children",
				Icon = "corner-right-down",
				Callback = function()
					local list = {}
					for _, ch in ipairs(primary:GetChildren()) do
						if ch:IsA("GuiObject") then
							table.insert(list, ch)
						end
					end
					selectList(list)
				end,
			},
			{
				Text = "Siblings",
				Callback = function()
					local list = {}
					for _, ch in ipairs(primary.Parent and primary.Parent:GetChildren() or {}) do
						if ch:IsA("GuiObject") then
							table.insert(list, ch)
						end
					end
					selectList(list)
				end,
			},
			{
				Text = "Same class (this ScreenGui)",
				Callback = function()
					local sg = screenGuiOf(primary)
					local list = {}
					for _, d in ipairs(sg and sg:GetDescendants() or {}) do
						if d.ClassName == primary.ClassName and #list < 300 then
							table.insert(list, d)
						end
					end
					selectList(list)
				end,
			},
		}
	end

	local function guiMenuItems()
		local primary = selectedList[1]
		local anyText, anyImage, anyLayout = false, false, false
		for _, o in ipairs(selectedList) do
			anyText = anyText or isTextObj(o) == true
			anyImage = anyImage or isImageObj(o) == true
			anyLayout = anyLayout or findParentLayout(o) ~= nil
		end
		local items = {}
		local function add(item)
			table.insert(items, item)
		end
		add({
			Text = "Properties",
			Icon = "sliders-horizontal",
			Callback = function()
				showPanels(true)
			end,
		})
		add({ Separator = true })
		add({ Text = "Select", Icon = "mouse-pointer-2", Items = selectItems(primary) })
		add({
			Text = primary.Visible and "Hide" or "Show",
			Icon = primary.Visible and "eye-off" or "eye",
			Callback = function()
				local target = not primary.Visible
				eachSelected(nil, function(o)
					o.Visible = target
				end)
				syncHighlights()
				afterMenuEdit()
			end,
		})
		add({ Text = "Duplicate", Icon = "copy", Callback = duplicateSelected })
		add({
			Text = "Rename...",
			Icon = "pencil",
			Callback = function()
				Library:Prompt({
					Title = "Rename",
					Content = "New name for " .. primary.Name,
					Default = primary.Name,
					Callback = function(text)
						text = string.match(tostring(text or ""), "^%s*(.-)%s*$")
						if text ~= "" and primary.Parent then
							primary.Name = text
							afterMenuEdit()
						end
					end,
				})
			end,
		})
		add({ Text = "Create inside", Icon = "plus", Items = createItemsFor(primary) })
		add({ Separator = true })
		if anyImage then
			local wsItems = {}
			local files = workspaceFiles()
			for i = 1, math.min(#files, 16) do
				local path = files[i]
				table.insert(wsItems, {
					Text = path,
					Callback = function()
						if applyWorkspaceImage(path) then
							afterMenuEdit()
						end
					end,
				})
			end
			if #files == 0 then
				table.insert(wsItems, { Text = "No images in workspace", Disabled = true })
			elseif #files > 16 then
				table.insert(wsItems, { Separator = true })
				table.insert(wsItems, {
					Text = "More: Properties > Image",
					Callback = function()
						showPanels(true)
					end,
				})
			end
			add({
				Text = "Image",
				Icon = "image",
				Items = {
					{
						Text = "Set Asset ID...",
						Callback = function()
							Library:Prompt({
								Title = "Image Asset ID",
								Content = "Paste an asset id (123456) or a full rbxassetid:// link.",
								Default = isImageObj(primary) and primary.Image or "",
								Placeholder = "rbxassetid://",
								Callback = function(text)
									if applyImageId(text) then
										afterMenuEdit()
									end
								end,
							})
						end,
					},
					{ Text = "From Workspace", Items = wsItems },
					{
						Text = "Restore original",
						Callback = function()
							restoreImage()
							afterMenuEdit()
						end,
					},
				},
			})
		end
		if anyText then
			add({
				Text = "Edit Text...",
				Icon = "type",
				Callback = function()
					Library:Prompt({
						Title = "Edit Text",
						Content = "Text for the selected GUI(s).",
						Default = isTextObj(primary) and primary.Text or "",
						Callback = function(text)
							eachSelected(isTextObj, function(o)
								o.Text = tostring(text or "")
							end)
							afterMenuEdit()
						end,
					})
				end,
			})
		end
		add({
			Text = "Transparency",
			Icon = "blend",
			Items = transparencyItems("Background ", function(v)
				eachSelected(nil, function(o)
					o.BackgroundTransparency = v
				end)
			end),
		})
		if anyText then
			add({
				Text = "Text Transparency",
				Items = transparencyItems("Text ", function(v)
					eachSelected(isTextObj, function(o)
						o.TextTransparency = v
					end)
				end),
			})
		end
		if anyImage then
			add({
				Text = "Image Transparency",
				Items = transparencyItems("Image ", function(v)
					eachSelected(isImageObj, function(o)
						o.ImageTransparency = v
					end)
				end),
			})
		end
		add({
			Text = "Layer",
			Icon = "layers",
			Items = {
				{ Text = "Bring to front", Callback = function() shiftZ("front") afterMenuEdit() end },
				{ Text = "Forward", Callback = function() shiftZ("up") afterMenuEdit() end },
				{ Text = "Backward", Callback = function() shiftZ("down") afterMenuEdit() end },
				{ Text = "Send to back", Callback = function() shiftZ("back") afterMenuEdit() end },
			},
		})
		if anyLayout then
			add({
				Text = "Unpack layout",
				Icon = "unlock",
				Callback = function()
					if autoUnpackSelected() then
						syncHighlights()
						notify("Unpacked layout group. Items can now move freely.", "success")
					end
				end,
			})
		end
		add({ Separator = true })
		add({
			Text = "Copy path",
			Icon = "clipboard",
			Callback = function()
				copyPathOf(primary)
			end,
		})
		add({
			Text = "Reset",
			Icon = "rotate-ccw",
			Callback = function()
				PlPos:ResetSelected()
			end,
		})
		add({ Text = "Delete", Icon = "trash-2", Danger = true, Callback = deleteSelectedGuis })
		local title = (#selectedList > 1) and (tostring(#selectedList) .. " selected") or (primary.Name .. "  [" .. primary.ClassName .. "]")
		return items, title
	end

	local function screenGuiMenuItems(sg)
		local items = {
			{
				Text = "Properties",
				Icon = "sliders-horizontal",
				Callback = function()
					showPanels(true)
				end,
			},
			{ Separator = true },
			{
				Text = sg.Enabled and "Disable" or "Enable",
				Icon = sg.Enabled and "eye-off" or "eye",
				Callback = function()
					sg.Enabled = not sg.Enabled
					afterMenuEdit()
				end,
			},
			{
				Text = "Bring to front",
				Callback = function()
					local top = sg.DisplayOrder
					for _, e in ipairs(collectScreenGuis()) do
						top = math.max(top, e.sg.DisplayOrder)
					end
					sg.DisplayOrder = top + 1
					afterMenuEdit()
				end,
			},
			{
				Text = "Send to back",
				Callback = function()
					local low = sg.DisplayOrder
					for _, e in ipairs(collectScreenGuis()) do
						low = math.min(low, e.sg.DisplayOrder)
					end
					sg.DisplayOrder = low - 1
					afterMenuEdit()
				end,
			},
			{ Text = "Create inside", Icon = "plus", Items = createItemsFor(sg) },
			{
				Text = "Rename...",
				Icon = "pencil",
				Callback = function()
					Library:Prompt({
						Title = "Rename ScreenGui",
						Content = "New name for " .. sg.Name,
						Default = sg.Name,
						Callback = function(text)
							text = string.match(tostring(text or ""), "^%s*(.-)%s*$")
							if text ~= "" and sg.Parent then
								sg.Name = text
								afterMenuEdit()
							end
						end,
					})
				end,
			},
			{ Separator = true },
			{
				Text = "Copy path",
				Icon = "clipboard",
				Callback = function()
					copyPathOf(sg)
				end,
			},
		}
		if createdItems[sg] then
			table.insert(items, {
				Text = "Delete",
				Icon = "trash-2",
				Danger = true,
				Callback = function()
					createdItems[sg] = nil
					sg:Destroy()
					ui.SelectedSg = nil
					afterMenuEdit()
				end,
			})
		end
		return items, sg.Name .. "  [ScreenGui]"
	end

	openContextMenu = function(pos, sgTarget)
		closeContextMenu()
		local items, title
		if sgTarget then
			items, title = screenGuiMenuItems(sgTarget)
		else
			if #selectedList == 0 then
				return
			end
			items, title = guiMenuItems()
		end
		Library:ContextMenu({ Title = title, Position = pos, Items = items })
	end

	local function refreshLive()
		if UserInputService:GetFocusedTextBox() then
			return
		end
		for _, item in ipairs(ui.live) do
			local ok, v = pcall(item.get)
			if ok and v ~= nil then
				local okGet, cur = pcall(function()
					return item.el:Get()
				end)
				if okGet and cur ~= v then
					pcall(function()
						item.el:Set(v, true)
					end)
				end
			end
		end
	end

	local function colorOf(inst, prop, fallback)
		local ok, c = pcall(function()
			return inst[prop]
		end)
		return ok and typeof(c) == "Color3" and c or fallback
	end

	local function buildGuiObjectProps(primary)
		local sec = ui.sec
		local function track(el)
			table.insert(ui.propEls, el)
			return el
		end
		local function liveBox(name, getter, setter)
			local box = track(sec.general:AddTextBox({
				Name = name,
				Numeric = true,
				Default = getter(primary),
				Callback = function(v)
					eachSelected(nil, function(o)
						isSettingPos[o] = true
						setter(o, v)
						isSettingPos[o] = nil
					end)
					syncHighlights()
				end,
			}))
			table.insert(ui.live, {
				el = box,
				get = function()
					return getter(primary)
				end,
			})
		end

		if #selectedList > 1 then
			track(sec.general:AddLabel("Editing " .. tostring(#selectedList) .. " GUIs: changes apply to all."))
		end
		track(sec.general:AddLabel(primary.ClassName .. "  >  " .. primary.Name))
		track(sec.general:AddTextBox({
			Name = "Name",
			Default = primary.Name,
			Callback = function(v)
				v = string.match(tostring(v or ""), "^%s*(.-)%s*$")
				if v ~= "" and primary.Parent and v ~= primary.Name then
					primary.Name = v
					refreshTree(true)
				end
			end,
		}))
		track(sec.general:AddToggle({
			Name = "Visible",
			Default = primary.Visible,
			Callback = function(v)
				eachSelected(nil, function(o)
					o.Visible = v
				end)
				syncHighlights()
				refreshTree(true)
			end,
		}))
		track(sec.general:AddSlider({
			Name = "BG Transparency",
			Min = 0,
			Max = 1,
			Default = primary.BackgroundTransparency,
			Increment = 0.01,
			Callback = function(v)
				eachSelected(nil, function(o)
					o.BackgroundTransparency = v
				end)
			end,
		}))
		track(sec.general:AddColorPicker({
			Name = "BG Color",
			Default = primary.BackgroundColor3,
			Callback = function(c)
				eachSelected(nil, function(o)
					o.BackgroundColor3 = c
				end)
			end,
		}))
		track(sec.general:AddSlider({
			Name = "Rotation",
			Min = -180,
			Max = 180,
			Default = math.clamp(primary.Rotation, -180, 180),
			Increment = 1,
			Suffix = " deg",
			Callback = function(v)
				eachSelected(nil, function(o)
					o.Rotation = v
				end)
				syncHighlights()
			end,
		}))
		liveBox("ZIndex", function(o)
			return o.ZIndex
		end, function(o, v)
			o.ZIndex = math.floor(v)
		end)
		liveBox("Pos X (offset)", function(o)
			return math.floor(o.Position.X.Offset + 0.5)
		end, function(o, v)
			local p = o.Position
			o.Position = UDim2.new(p.X.Scale, v, p.Y.Scale, p.Y.Offset)
		end)
		liveBox("Pos Y (offset)", function(o)
			return math.floor(o.Position.Y.Offset + 0.5)
		end, function(o, v)
			local p = o.Position
			o.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, v)
		end)
		liveBox("Width (offset)", function(o)
			return math.floor(o.Size.X.Offset + 0.5)
		end, function(o, v)
			local s = o.Size
			o.Size = UDim2.new(s.X.Scale, v, s.Y.Scale, s.Y.Offset)
		end)
		liveBox("Height (offset)", function(o)
			return math.floor(o.Size.Y.Offset + 0.5)
		end, function(o, v)
			local s = o.Size
			o.Size = UDim2.new(s.X.Scale, s.X.Offset, s.Y.Scale, v)
		end)
		track(sec.general:AddToggle({
			Name = "Clips Descendants",
			Default = primary.ClipsDescendants,
			Callback = function(v)
				eachSelected(nil, function(o)
					o.ClipsDescendants = v
				end)
			end,
		}))
		track(sec.general:AddButton({
			Name = "Select Parent",
			Text = "Parent",
			Callback = function()
				if primary.Parent and primary.Parent:IsA("GuiObject") then
					PlPos:SelectOnly(primary.Parent)
					expandAncestors(primary.Parent)
					ui.reveal = primary.Parent
					refreshTree(true)
				end
			end,
		}))
		track(sec.general:AddButton({ Name = "Duplicate", Text = "Clone", Callback = duplicateSelected }))
		track(sec.general:AddButton({
			Name = "Copy Path",
			Text = "Copy",
			Callback = function()
				copyPathOf(primary)
			end,
		}))
		track(sec.general:AddButton({
			Name = "Reset Selected",
			Text = "Reset",
			Callback = function()
				PlPos:ResetSelected()
			end,
		}))
		track(sec.general:AddButton({ Name = "Delete Selected", Text = "Delete", Callback = deleteSelectedGuis }))

		if isTextObj(primary) then
			track(sec.text:AddTextBox({
				Name = "Text",
				Default = primary.Text,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.Text = tostring(v or "")
					end)
				end,
			}))
			track(sec.text:AddSlider({
				Name = "Text Size",
				Min = 6,
				Max = 60,
				Default = math.clamp(primary.TextSize, 6, 60),
				Increment = 1,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.TextSize = v
					end)
				end,
			}))
			track(sec.text:AddColorPicker({
				Name = "Text Color",
				Default = primary.TextColor3,
				Callback = function(c)
					eachSelected(isTextObj, function(o)
						o.TextColor3 = c
					end)
				end,
			}))
			track(sec.text:AddSlider({
				Name = "Text Transparency",
				Min = 0,
				Max = 1,
				Default = primary.TextTransparency,
				Increment = 0.01,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.TextTransparency = v
					end)
				end,
			}))
			track(sec.text:AddDropdown({
				Name = "Font",
				Options = FONT_NAMES,
				Default = primary.Font.Name,
				Search = true,
				MaxVisible = 6,
				Callback = function(v)
					local font = Enum.Font[v]
					if font then
						eachSelected(isTextObj, function(o)
							o.Font = font
						end)
					end
				end,
			}))
			track(sec.text:AddSegmented({
				Name = "X Align",
				Options = { "Left", "Center", "Right" },
				Default = primary.TextXAlignment.Name,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.TextXAlignment = Enum.TextXAlignment[v]
					end)
				end,
			}))
			track(sec.text:AddToggle({
				Name = "Rich Text",
				Default = primary.RichText,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.RichText = v
					end)
				end,
			}))
			track(sec.text:AddToggle({
				Name = "Text Wrapped",
				Default = primary.TextWrapped,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.TextWrapped = v
					end)
				end,
			}))
			track(sec.text:AddToggle({
				Name = "Text Scaled",
				Default = primary.TextScaled,
				Callback = function(v)
					eachSelected(isTextObj, function(o)
						o.TextScaled = v
					end)
				end,
			}))
		else
			track(sec.text:AddLabel("The selected GUI has no text."))
		end

		if isImageObj(primary) then
			local preview = track(sec.image:AddImage({ Image = primary.Image, Height = 80 }))
			local idBox
			local function showImage()
				pcall(function()
					preview:Set(primary.Image)
				end)
				if idBox then
					pcall(function()
						idBox:Set(primary.Image, true)
					end)
				end
			end
			idBox = track(sec.image:AddTextBox({
				Name = "Asset ID",
				Default = primary.Image,
				Placeholder = "123456 or rbxassetid://",
				Callback = function(v)
					if applyImageId(v) then
						showImage()
					end
				end,
			}))
			local files = workspaceFiles()
			if #files == 0 then
				track(sec.image:AddLabel("No images found in the workspace folder."))
			else
				track(sec.image:AddDropdown({
					Name = "Workspace Image",
					Options = files,
					Default = customImageFiles[primary],
					Search = true,
					MaxVisible = 6,
					Callback = function(v)
						if v and applyWorkspaceImage(v) then
							showImage()
						end
					end,
				}))
			end
			track(sec.image:AddButton({
				Name = "Refresh Workspace",
				Text = "Refresh",
				Callback = function()
					ui.wsCache = nil
					refreshInspector(true)
				end,
			}))
			track(sec.image:AddButton({
				Name = "Restore Original Image",
				Text = "Restore",
				Callback = function()
					restoreImage()
					showImage()
				end,
			}))
			track(sec.image:AddSlider({
				Name = "Image Transparency",
				Min = 0,
				Max = 1,
				Default = primary.ImageTransparency,
				Increment = 0.01,
				Callback = function(v)
					eachSelected(isImageObj, function(o)
						o.ImageTransparency = v
					end)
				end,
			}))
			track(sec.image:AddColorPicker({
				Name = "Image Color",
				Default = primary.ImageColor3,
				Callback = function(c)
					eachSelected(isImageObj, function(o)
						o.ImageColor3 = c
					end)
				end,
			}))
			track(sec.image:AddDropdown({
				Name = "Scale Type",
				Options = SCALE_NAMES,
				Default = primary.ScaleType.Name,
				Callback = function(v)
					local st = Enum.ScaleType[v]
					if st then
						eachSelected(isImageObj, function(o)
							o.ScaleType = st
						end)
					end
				end,
			}))
		else
			track(sec.image:AddLabel("The selected GUI has no image."))
		end

		local corner0 = primary:FindFirstChildOfClass("UICorner")
		local stroke0 = primary:FindFirstChildOfClass("UIStroke")
		track(sec.style:AddSlider({
			Name = "Corner Radius",
			Min = 0,
			Max = 60,
			Default = corner0 and math.clamp(corner0.CornerRadius.Offset, 0, 60) or 0,
			Increment = 1,
			Suffix = " px",
			Callback = function(v)
				eachSelected(nil, function(o)
					local c = o:FindFirstChildOfClass("UICorner")
					if not c and v > 0 then
						c = Instance.new("UICorner")
						c.Parent = o
					end
					if c then
						c.CornerRadius = UDim.new(0, v)
					end
				end)
			end,
		}))
		track(sec.style:AddSlider({
			Name = "Stroke Thickness",
			Min = 0,
			Max = 10,
			Default = stroke0 and math.clamp(stroke0.Thickness, 0, 10) or 0,
			Increment = 0.5,
			Callback = function(v)
				eachSelected(nil, function(o)
					local s = o:FindFirstChildOfClass("UIStroke")
					if not s and v > 0 then
						s = Instance.new("UIStroke")
						s.Color = Color3.fromRGB(255, 255, 255)
						s.Parent = o
					end
					if s then
						s.Thickness = v
					end
				end)
			end,
		}))
		track(sec.style:AddColorPicker({
			Name = "Stroke Color",
			Default = colorOf(stroke0 or primary, "Color", Color3.fromRGB(255, 255, 255)),
			Callback = function(c)
				eachSelected(nil, function(o)
					local s = o:FindFirstChildOfClass("UIStroke")
					if not s then
						s = Instance.new("UIStroke")
						s.Thickness = 1
						s.Parent = o
					end
					s.Color = c
				end)
			end,
		}))
		track(sec.style:AddLabel("Corner / Stroke last for this session only."))
	end

	local function buildScreenGuiProps(sg)
		local sec = ui.sec
		local function track(el)
			table.insert(ui.propEls, el)
			return el
		end
		track(sec.general:AddLabel("ScreenGui  >  " .. sg.Name))
		track(sec.general:AddTextBox({
			Name = "Name",
			Default = sg.Name,
			Callback = function(v)
				v = string.match(tostring(v or ""), "^%s*(.-)%s*$")
				if v ~= "" and sg.Parent and v ~= sg.Name then
					sg.Name = v
					refreshTree(true)
				end
			end,
		}))
		track(sec.general:AddToggle({
			Name = "Enabled",
			Default = sg.Enabled,
			Callback = function(v)
				sg.Enabled = v
				refreshTree(true)
			end,
		}))
		track(sec.general:AddToggle({
			Name = "Reset On Spawn",
			Default = sg.ResetOnSpawn,
			Callback = function(v)
				sg.ResetOnSpawn = v
			end,
		}))
		track(sec.general:AddToggle({
			Name = "Ignore Gui Inset",
			Default = sg.IgnoreGuiInset,
			Callback = function(v)
				sg.IgnoreGuiInset = v
			end,
		}))
		track(sec.general:AddTextBox({
			Name = "Display Order",
			Numeric = true,
			Default = sg.DisplayOrder,
			Callback = function(v)
				sg.DisplayOrder = math.floor(v)
				refreshTree(true)
			end,
		}))
		track(sec.general:AddButton({
			Name = "Bring To Front",
			Text = "Front",
			Callback = function()
				local top = sg.DisplayOrder
				for _, e in ipairs(collectScreenGuis()) do
					top = math.max(top, e.sg.DisplayOrder)
				end
				sg.DisplayOrder = top + 1
				afterMenuEdit()
			end,
		}))
		track(sec.general:AddButton({
			Name = "Send To Back",
			Text = "Back",
			Callback = function()
				local low = sg.DisplayOrder
				for _, e in ipairs(collectScreenGuis()) do
					low = math.min(low, e.sg.DisplayOrder)
				end
				sg.DisplayOrder = low - 1
				afterMenuEdit()
			end,
		}))
		track(sec.general:AddButton({
			Name = "Copy Path",
			Text = "Copy",
			Callback = function()
				copyPathOf(sg)
			end,
		}))
		if createdItems[sg] then
			track(sec.general:AddButton({
				Name = "Delete ScreenGui",
				Text = "Delete",
				Callback = function()
					createdItems[sg] = nil
					sg:Destroy()
					ui.SelectedSg = nil
					afterMenuEdit()
				end,
			}))
		end
		track(sec.text:AddLabel("A ScreenGui has no text."))
		track(sec.image:AddLabel("A ScreenGui has no image."))
		track(sec.style:AddLabel("A ScreenGui has no style. Pick a GUI inside it."))
	end

	rebuildProps = function(force)
		if not ui.propsWin or not ui.propsWin.Gui or not ui.propsWin.Gui.Parent or not ui.sec then
			return
		end
		if not ui.propsWin.Open and not force then
			ui.propsDirty = true
			return
		end
		local sig = selectionSignature()
		if not force and sig == ui.propsSig then
			return
		end
		ui.propsSig = sig
		ui.propsDirty = false
		for _, el in ipairs(ui.propEls) do
			pcall(function()
				el:Destroy()
			end)
		end
		ui.propEls = {}
		ui.live = {}

		local primary = selectedList[1]
		if primary and (not primary.Parent or primary.Parent == deletedHoldFolder) then
			primary = nil
		end
		local sgSel = (not primary) and ui.SelectedSg and ui.SelectedSg.Parent and ui.SelectedSg or nil
		if primary then
			pcall(function()
				ui.propsWin:SetTitle("PROPERTIES  >  " .. primary.Name .. (#selectedList > 1 and ("  (+" .. tostring(#selectedList - 1) .. ")") or ""))
			end)
			buildGuiObjectProps(primary)
		elseif sgSel then
			pcall(function()
				ui.propsWin:SetTitle("PROPERTIES  >  " .. sgSel.Name)
			end)
			buildScreenGuiProps(sgSel)
		else
			pcall(function()
				ui.propsWin:SetTitle("PROPERTIES")
			end)
			for _, key in ipairs({ "general", "text", "image", "style" }) do
				table.insert(ui.propEls, ui.sec[key]:AddLabel("Select a GUI in the TreeView or on screen."))
			end
		end
	end

	local function buildWindows()
		if ui.treeWin and ui.treeWin.Gui and ui.treeWin.Gui.Parent and ui.propsWin and ui.propsWin.Gui and ui.propsWin.Gui.Parent then
			return
		end
		for _, w in ipairs({ ui.treeWin, ui.propsWin }) do
			if w then
				pcall(function()
					w:Destroy()
				end)
			end
		end
		ui.propEls, ui.live = {}, {}

		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local winW = 360
		local winH = math.clamp(vp.Y - 90, 380, 620)
		local rightX = math.max(winW / 2 + 8, vp.X - winW / 2 - 10)
		local leftX = math.max(winW / 2 + 8, rightX - winW - 12)

		local treeWin = Window:CreateChild({
			Name = "LZZ_PlTree",
			Title = "GUIS TREEVIEW",
			Icon = "list-tree",
			Size = UDim2.fromOffset(winW, winH),
			Position = UDim2.fromOffset(rightX, vp.Y / 2),
			FollowParent = false,
			Visible = false,
		})
		ui.treeWin = treeWin
		treeWin:OnVisible(function(state)
			if ui.panelToggle then
				pcall(function()
					ui.panelToggle:Set(state, true)
				end)
			end
			if state then
				refreshTree(true)
			end
		end)

		local treeTab = treeWin:AddTab("Tree", { Icon = "list-tree" })
		local explorer = treeTab:AddPage("Explorer", { Columns = 1 })
		local treeSec = explorer:AddSection("TreeView", { Icon = "network" })
		treeSec:AddTextBox({
			Name = "Search",
			Placeholder = "GUI name...",
			Default = ui.Filter,
			Callback = function(v)
				ui.Filter = tostring(v or "")
				refreshTree(true)
			end,
		})
		ui.tree = treeSec:AddTree({
			Height = 250,
			Empty = "No GUIs match the current filters.",
			OnClick = function(inst, info)
				if typeof(inst) ~= "Instance" or not inst.Parent then
					return
				end
				if inst:IsA("GuiObject") then
					ui.SelectedSg = nil
					if info.Ctrl then
						PlPos:ToggleSelect(inst)
					else
						PlPos:SelectOnly(inst)
					end
				else
					PlPos:SelectOnly(nil)
					ui.SelectedSg = inst
				end
				refreshTree(true)
				rebuildProps()
			end,
			OnRightClick = function(inst, pos, info)
				if typeof(inst) ~= "Instance" or not inst.Parent then
					return
				end
				if inst:IsA("GuiObject") then
					ui.SelectedSg = nil
					if not selectedSet[inst] then
						if info.Ctrl then
							PlPos:ToggleSelect(inst)
						else
							PlPos:SelectOnly(inst)
						end
					end
					refreshTree(true)
					rebuildProps()
					openContextMenu(pos)
				else
					PlPos:SelectOnly(nil)
					ui.SelectedSg = inst
					refreshTree(true)
					rebuildProps()
					openContextMenu(pos, inst)
				end
			end,
			OnToggle = function(inst, expanded)
				if typeof(inst) == "Instance" then
					ui.Expanded[inst] = expanded
					refreshTree(true)
				end
			end,
		})

		local actions = explorer:AddSection("Actions", { Icon = "zap" })
		actions:AddButton({
			Name = "Create ScreenGui",
			Text = "Create",
			Icon = "plus",
			Callback = function()
				createGui("ScreenGui")
			end,
		})
		actions:AddButton({
			Name = "Create Frame Inside",
			Text = "Create",
			Callback = function()
				createFromSelection("Frame")
			end,
		})
		actions:AddButton({
			Name = "Refresh Tree",
			Text = "Refresh",
			Callback = function()
				refreshTree(true)
			end,
		})
		actions:AddButton({
			Name = "Collapse All",
			Text = "Collapse",
			Callback = function()
				table.clear(ui.Expanded)
				refreshTree(true)
			end,
		})
		actions:AddButton({
			Name = "Delete Selected",
			Text = "Delete",
			Callback = deleteSelectedGuis,
		})

		local filters = treeTab:AddPage("Filters", { Columns = 1 })
		local srcSec = filters:AddSection("Sources", { Icon = "filter" })
		local function currentSources()
			local list = {}
			if ui.Sources.PlayerGui then table.insert(list, "PlayerGui") end
			if ui.Sources.gethui then table.insert(list, "gethui") end
			if ui.Sources.CoreGui then table.insert(list, "CoreGui") end
			if ui.Sources.Library then table.insert(list, "Library GUIs") end
			if ui.Sources.OnlyEnabled then table.insert(list, "Only Enabled") end
			return list
		end
		srcSec:AddDropdown({
			Name = "Show",
			Options = { "PlayerGui", "gethui", "CoreGui", "Library GUIs", "Only Enabled" },
			Default = currentSources(),
			Multi = true,
			Callback = function(list)
				local on = {}
				for _, name in ipairs(list) do
					on[name] = true
				end
				ui.Sources.PlayerGui = on["PlayerGui"] == true
				ui.Sources.gethui = on["gethui"] == true
				ui.Sources.CoreGui = on["CoreGui"] == true
				ui.Sources.Library = on["Library GUIs"] == true
				ui.Sources.OnlyEnabled = on["Only Enabled"] == true
				refreshTree(true)
			end,
		})

		local editorPage = treeTab:AddPage("Editor", { Columns = 1 })
		local selSec = editorPage:AddSection("Selection", { Icon = "mouse-pointer-2" })
		ui.statusLabel = selSec:AddLabel("None selected")
		selSec:AddSegmented({
			Name = "Pick Mode",
			Options = { "Smart", "Deep", "Panel" },
			Default = PosCfg.PickMode,
			Callback = function(v)
				PosCfg.PickMode = v
			end,
		})
		selSec:AddToggle({
			Name = "Snap",
			Default = PosCfg.Snap,
			Callback = function(v)
				PosCfg.Snap = v
			end,
		})
		selSec:AddButton({
			Name = "Select Parent",
			Text = "Parent",
			Callback = function()
				local cur = selectedList[1]
				if cur and cur.Parent and cur.Parent:IsA("GuiObject") then
					clearSelection()
					addSelection(cur.Parent)
					syncHighlights()
				end
			end,
		})
		selSec:AddButton({
			Name = "Select Child",
			Text = "Child",
			Callback = function()
				local cur = selectedList[1]
				if cur then
					for _, ch in ipairs(cur:GetChildren()) do
						if ch:IsA("GuiObject") and ch.Visible then
							clearSelection()
							addSelection(ch)
							syncHighlights()
							return
						end
					end
				end
			end,
		})
		ui.unpackBtn = selSec:AddButton({
			Name = "Unpack Layout",
			Text = "Unpack",
			Callback = function()
				local did = 0
				for _, obj in ipairs(selectedList) do
					if obj and obj.Parent and obj.Parent:IsA("GuiObject") and findParentLayout(obj) then
						if unpackParentGroup(obj.Parent) then
							did += 1
						end
					end
				end
				if did > 0 then
					syncHighlights()
					notify("Unpacked layout group. Items can now move freely.", "success")
				else
					notify("Selected item is not inside a UIList/GridLayout.", "info")
				end
			end,
		})
		selSec:AddButton({
			Name = "Undo Move",
			Text = "Undo",
			Callback = function()
				local last = table.remove(undoStack)
				if not last then
					return
				end
				for obj, pos in pairs(last) do
					if obj and obj.Parent then
						isSettingPos[obj] = true
						obj.Position = pos
						isSettingPos[obj] = nil
					end
				end
				syncHighlights()
			end,
		})
		selSec:AddButton({
			Name = "Reset Selected",
			Text = "Reset",
			Callback = function()
				PlPos:ResetSelected()
			end,
		})
		selSec:AddButton({
			Name = "Reset All",
			Text = "Reset",
			Callback = function()
				confirmAction("Reset All", "Restore every edited GUI and delete the saved positions?", function()
					PlPos:ResetAll()
				end)
			end,
		})
		selSec:AddButton({
			Name = "Done (Exit Edit Mode)",
			Text = "Done",
			Callback = function()
				PlPos:SetEditMode(false)
			end,
		})
		selSec:AddParagraph({
			Title = "Controls",
			Content = "<b>Click</b> select/drag \u{2022} <b>Ctrl+Click</b> multi-select \u{2022} <b>Empty Drag</b> box-select \u{2022} <b>Right-Click</b> menu (screen or TreeView): select, hide, duplicate, rename, create, image, transparency, layer, delete \u{2022} <b>TreeView</b> pick any GUI, even inside groups \u{2022} <b>Properties</b> name, colors, transparency, text, image (Asset ID or workspace), corner/stroke, create GUIs \u{2022} <b>Arrows</b> nudge 1px (Shift = 10px).",
		})

		local propsWin = Window:CreateChild({
			Name = "LZZ_PlProps",
			Title = "PROPERTIES",
			Icon = "sliders-horizontal",
			Size = UDim2.fromOffset(winW, winH),
			Position = UDim2.fromOffset(leftX, vp.Y / 2),
			FollowParent = false,
			Visible = false,
		})
		ui.propsWin = propsWin
		propsWin:OnVisible(function(state)
			if state and ui.propsDirty then
				rebuildProps(true)
			end
		end)
		local propsTab = propsWin:AddTab("Properties", { Icon = "sliders-horizontal" })
		ui.sec = {
			general = propsTab:AddPage("General", { Columns = 1 }):AddSection("General", { Icon = "settings" }),
			text = propsTab:AddPage("Text", { Columns = 1 }):AddSection("Text", { Icon = "type" }),
			image = propsTab:AddPage("Image", { Columns = 1 }):AddSection("Image", { Icon = "image" }),
			style = propsTab:AddPage("Style", { Columns = 1 }):AddSection("Style", { Icon = "palette" }),
		}
		local createSec = propsTab:AddPage("Create", { Columns = 1 }):AddSection("Create GUI", { Icon = "plus" })
		local classDrop = createSec:AddDropdown({
			Name = "Class",
			Options = CREATE_CLASSES,
			Default = "Frame",
		})
		createSec:AddButton({
			Name = "Create Inside Selection",
			Text = "Create",
			Callback = function()
				createFromSelection(classDrop:Get() or "Frame")
			end,
		})
		createSec:AddButton({
			Name = "Create New ScreenGui",
			Text = "Create",
			Callback = function()
				createGui("ScreenGui")
			end,
		})
		createSec:AddButton({ Name = "Duplicate Selection", Text = "Clone", Callback = duplicateSelected })
		createSec:AddParagraph({
			Title = "Info",
			Content = "New GUIs live in your PlayerGui for this session. Select a GUI first to create inside it; with no selection a new ScreenGui is made for you. Then edit everything on the other pages.",
		})

		ui.propsSig = nil
		rebuildProps(true)
	end

	local function panelsOpen()
		return ui.treeWin ~= nil and ui.treeWin.Open == true
	end

	local function startLoops()
		if ui.loop then
			return
		end
		ui.loop = true
		task.spawn(function()
			while ui.loop and not CrosshairSystem._unloaded do
				task.wait(0.5)
				if panelsOpen() then
					pcall(refreshTree, false)
					pcall(refreshLive)
				end
			end
		end)
	end

	showPanels = function(state)
		if state == false then
			closeContextMenu()
			for _, w in ipairs({ ui.treeWin, ui.propsWin }) do
				if w then
					pcall(function()
						w:SetVisible(false)
					end)
				end
			end
			return
		end
		buildWindows()
		startLoops()
		ui.treeWin:SetVisible(true)
		ui.propsWin:SetVisible(true)
		refreshTree(true)
		rebuildProps(true)
	end
	hidePanels = function()
		showPanels(false)
	end

	refreshTreeHighlight = function()
		local sig = selectionSignature()
		if sig == ui.lastSelSig then
			return
		end
		ui.lastSelSig = sig
		local primary = selectedList[1]
		if primary then
			ui.SelectedSg = nil
			expandAncestors(primary)
			ui.reveal = primary
		end
		refreshTree(true)
	end
	rebuildTreeRows = function()
		refreshTree(true)
	end
	refreshInspector = function(force)
		rebuildProps(force)
	end
	openInspector = function()
		showPanels(true)
	end
	closeInspector = function() end

	function PlPos:ShowPanels(state)
		showPanels(state ~= false)
	end

	function PlPos:BindPanelToggle(t)
		ui.panelToggle = t
	end

	function PlPos:RefreshInspector(force)
		rebuildProps(force)
	end

	local function buildEditorUi()
		destroyEditorUi()

		editorGui = makeInst("ScreenGui", {
			Name = "LZZ_PlGuiEditor",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			DisplayOrder = 150,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}, guiParent)

		hoverBox = makeInst("Frame", {
			Visible = false,
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.92,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, editorGui)
		makeInst("UIStroke", { Color = Color3.fromRGB(255, 210, 80), Thickness = 1.5, Transparency = 0.2 }, hoverBox)

		marqueeBox = makeInst("Frame", {
			Visible = false,
			BackgroundColor3 = Color3.fromRGB(70, 160, 255),
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
			ZIndex = 20,
		}, editorGui)
		makeInst("UIStroke", { Color = Color3.fromRGB(90, 185, 255), Thickness = 1.5 }, marqueeBox)

		guideX = makeInst("Frame", {
			Visible = false,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = Color3.fromRGB(80, 220, 255),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = 15,
		}, editorGui)
		guideY = makeInst("Frame", {
			Visible = false,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(80, 220, 255),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = 15,
		}, editorGui)

		showPanels(true)
		refreshIslandStatus()

		local dragging = false
		local marqueeDragging = false
		local dragStartMouse = Vector2.zero
		local dragStartPos = {}
		local dragStartScreenRect = nil
		local didMoveDuringDrag = false
		local lastHoverCheck, lastHovered = 0, nil

		table.insert(editorConns, UserInputService.InputBegan:Connect(function(input)
			if not PlPos.EditMode or CrosshairSystem._unloaded then
				return
			end

			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				local mPos = UserInputService:GetMouseLocation()
				if isPointInIsland(mPos) then
					return
				end
				local target = pickCandidate(getCandidatesAt(mPos))
				if target then
					if not selectedSet[target] then
						local ctrlDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
							or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
						if not ctrlDown then
							clearSelection()
						end
						addSelection(target)
						syncHighlights()
					end
					openContextMenu(mPos)
				else
					closeContextMenu()
				end
				return
			end

			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				local mPos = UserInputService:GetMouseLocation()
				if isPointInIsland(mPos) then
					return
				end

				local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
				local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)

				if not shift then

					local clickedSelected = nil
					for i = #selectedList, 1, -1 do
						local obj = selectedList[i]
						if obj and obj.Parent and isVisibleInTree(obj) then
							local p, s = getScreenRect(obj)
							if mPos.X >= p.X and mPos.X <= p.X + s.X and mPos.Y >= p.Y and mPos.Y <= p.Y + s.Y then
								clickedSelected = obj
								break
							end
						end
					end

					if clickedSelected then
						if ctrl then
							removeSelection(clickedSelected)
							syncHighlights()
							return
						end
					else
						local hits = getCandidatesAt(mPos)
						local picked = pickCandidate(hits)
						if picked then
							if ctrl then
								addSelection(picked)
								syncHighlights()
								return
							else
								clearSelection()
								addSelection(picked)
								syncHighlights()
							end
						elseif not ctrl then
							clearSelection()
							syncHighlights()
						end
					end
				end

				local overAnySelected = false
				for _, obj in ipairs(selectedList) do
					if obj and obj.Parent and isVisibleInTree(obj) then
						local p, s = getScreenRect(obj)
						if mPos.X >= p.X and mPos.X <= p.X + s.X and mPos.Y >= p.Y and mPos.Y <= p.Y + s.Y then
							overAnySelected = true
							break
						end
					end
				end

				if overAnySelected and not shift and #selectedList > 0 then

					dragging = true
					didMoveDuringDrag = false
					dragStartMouse = mPos
					table.clear(dragStartPos)
					for _, obj in ipairs(selectedList) do
						ensureOriginal(obj)
						dragStartPos[obj] = {
							pos = obj.Position,
							scale = getCumulativeScale(obj),
						}
					end
					local p0, s0 = getScreenRect(selectedList[1])
					dragStartScreenRect = { pos = p0, size = s0 }
				else
					marqueeDragging = true
					dragStartMouse = mPos
					if marqueeBox then
						marqueeBox.Visible = true
						marqueeBox.Position = UDim2.fromOffset(mPos.X, mPos.Y)
						marqueeBox.Size = UDim2.fromOffset(0, 0)
					end
				end
			elseif input.UserInputType == Enum.UserInputType.Keyboard and #selectedList > 0 and not UserInputService:GetFocusedTextBox() then
				local step = (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)) and 10 or 1
				local dx, dy = 0, 0
				if input.KeyCode == Enum.KeyCode.Left then dx = -step
				elseif input.KeyCode == Enum.KeyCode.Right then dx = step
				elseif input.KeyCode == Enum.KeyCode.Up then dy = -step
				elseif input.KeyCode == Enum.KeyCode.Down then dy = step
				end
				if dx ~= 0 or dy ~= 0 then
					pushUndoSnapshot(selectedList)
					for _, obj in ipairs(selectedList) do
						if obj and obj.Parent then
							ensureOriginal(obj)
							local s = getCumulativeScale(obj)
							local p = obj.Position
							isSettingPos[obj] = true
							obj.Position = UDim2.new(p.X.Scale, p.X.Offset + dx / s, p.Y.Scale, p.Y.Offset + dy / s)
							isSettingPos[obj] = nil
						end
					end
					syncHighlights()
				end
			end
		end))

		table.insert(editorConns, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				if dragging then
					dragging = false
					if guideX then guideX.Visible = false end
					if guideY then guideY.Visible = false end
					if didMoveDuringDrag then

						local preSnap = {}
						for obj, info in pairs(dragStartPos) do
							preSnap[obj] = info.pos
						end
						table.insert(undoStack, preSnap)
						if #undoStack > 25 then
							table.remove(undoStack, 1)
						end
					end
				end
				if marqueeDragging then
					marqueeDragging = false
					if marqueeBox then
						marqueeBox.Visible = false
					end
					local mPos = UserInputService:GetMouseLocation()
					local minX = math.min(dragStartMouse.X, mPos.X)
					local minY = math.min(dragStartMouse.Y, mPos.Y)
					local maxX = math.max(dragStartMouse.X, mPos.X)
					local maxY = math.max(dragStartMouse.Y, mPos.Y)
					if (maxX - minX) >= 8 and (maxY - minY) >= 8 then
						local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
							or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
						if not ctrl then
							clearSelection()
						end
						local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
						if pg then
							for _, sg in ipairs(pg:GetChildren()) do
								if sg:IsA("ScreenGui") and sg.Enabled and not isIgnoredScreenGui(sg) then
									for _, desc in ipairs(sg:GetDescendants()) do
										if desc:IsA("GuiObject") and isVisibleInTree(desc) and not isFullScreenWrapper(desc) then
											local p, s = getScreenRect(desc)
											local cx, cy = p.X + s.X * 0.5, p.Y + s.Y * 0.5
											if cx >= minX and cx <= maxX and cy >= minY and cy <= maxY then

												if PosCfg.PickMode == "Deep" or not (desc.Parent and desc.Parent:IsA("GuiObject") and not isFullScreenWrapper(desc.Parent)) then
													addSelection(desc)
												end
											end
										end
									end
								end
							end
						end
						syncHighlights()
					end
				end
			end
		end))

		table.insert(editorConns, RunService.RenderStepped:Connect(function()
			if not PlPos.EditMode or CrosshairSystem._unloaded then
				return
			end
			local mPos = UserInputService:GetMouseLocation()

			if dragging and #selectedList > 0 then
				local delta = mPos - dragStartMouse
				if math.abs(delta.X) >= 1 or math.abs(delta.Y) >= 1 then
					didMoveDuringDrag = true
				end

				local dx, dy = delta.X, delta.Y
				local showGX, showGY = false, false

				if PosCfg.Snap and dragStartScreenRect then
					local grid = math.max(1, PosCfg.SnapSize)
					dx = math.round(dx / grid) * grid
					dy = math.round(dy / grid) * grid

					local cam = workspace.CurrentCamera
					local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
					local centerX = dragStartScreenRect.pos.X + dx + dragStartScreenRect.size.X * 0.5
					local centerY = dragStartScreenRect.pos.Y + dy + dragStartScreenRect.size.Y * 0.5
					if math.abs(centerX - vp.X * 0.5) <= 6 then
						dx += (vp.X * 0.5 - centerX)
						showGX = true
					end
					if math.abs(centerY - vp.Y * 0.5) <= 6 then
						dy += (vp.Y * 0.5 - centerY)
						showGY = true
					end
				end
				if guideX then guideX.Visible = showGX end
				if guideY then guideY.Visible = showGY end

				for _, obj in ipairs(selectedList) do
					local info = dragStartPos[obj]
					if obj and obj.Parent and info then
						isSettingPos[obj] = true
						obj.Position = UDim2.new(
							info.pos.X.Scale,
							info.pos.X.Offset + dx / info.scale,
							info.pos.Y.Scale,
							info.pos.Y.Offset + dy / info.scale
						)
						isSettingPos[obj] = nil
					end
				end
				syncHighlights()
				if hoverBox then
					hoverBox.Visible = false
				end
				return
			end

			if marqueeDragging and marqueeBox then
				local minX = math.min(dragStartMouse.X, mPos.X)
				local minY = math.min(dragStartMouse.Y, mPos.Y)
				local w = math.abs(mPos.X - dragStartMouse.X)
				local h = math.abs(mPos.Y - dragStartMouse.Y)
				marqueeBox.Position = UDim2.fromOffset(minX, minY)
				marqueeBox.Size = UDim2.fromOffset(w, h)
				if hoverBox then
					hoverBox.Visible = false
				end
				return
			end

			if isPointInIsland(mPos) then
				if hoverBox then hoverBox.Visible = false end
				return
			end

			local nowClock = os.clock()
			if nowClock - lastHoverCheck >= 0.06 then
				lastHoverCheck = nowClock
				lastHovered = pickCandidate(getCandidatesAt(mPos))
			end
			local hovered = lastHovered
			if hovered and (not hovered.Parent or not isVisibleInTree(hovered)) then
				hovered = nil
				lastHovered = nil
			end
			if hovered and not selectedSet[hovered] and hoverBox then
				local p, s = getScreenRect(hovered)
				hoverBox.Visible = true
				hoverBox.Position = UDim2.fromOffset(p.X, p.Y)
				hoverBox.Size = UDim2.fromOffset(s.X, s.Y)
			elseif hoverBox then
				hoverBox.Visible = false
			end
		end))

		syncHighlights()
	end

	local toggleBridge = nil
	function PlPos:BindToggle(t)
		toggleBridge = t
	end

	function PlPos:SetEditMode(state)
		local nextState = state == true
		if self.EditMode == nextState then
			return
		end
		self.EditMode = nextState
		if toggleBridge and toggleBridge:Get() ~= nextState then
			toggleBridge:Set(nextState, true)
		end

		if nextState then
			buildEditorUi()
			if PlPos.OpenPanel then
				PlPos.OpenPanel()
			end
			CrosshairSystem:RestoreRobloxCursor()
		else

			destroyEditorUi()
			clearSelection()
			syncHighlights()
			CrosshairSystem:Apply()
		end
	end

	function PlPos:SetLockPositions(state)
		PosCfg.LockPositions = state == true
		if PosCfg.LockPositions then
			self:ApplySavedAll()
		else
			clearPosLocks()
		end
	end

	local pg = localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 5)
	if pg then
		local applyPending = false
		CrosshairSystem:TrackConn(pg.DescendantAdded:Connect(function(desc)
			if PlPos.Loaded and LZZMODS.Spawn.Ready and hasSavedData() and not PlPos.EditMode and not CrosshairSystem._unloaded and desc:IsA("GuiObject") then
				if not applyPending then
					applyPending = true
					task.delay(0.15, function()
						applyPending = false
						if PlPos.Loaded and not PlPos.EditMode and not CrosshairSystem._unloaded then
							PlPos:ApplySavedAll()
						end
					end)
				end
			end
		end))
	end

	LZZMODS:OnUnload(function()
		PlPos:SetEditMode(false)
		for _, c in ipairs(inspConns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(inspConns)
		PlPos.OnSelectionChanged = nil
		PlPos.OpenPanel = nil
		PlPos.PointInPanel = nil
		ui.loop = false
		pcall(function()
			Library:CloseContextMenu()
		end)
		for _, w in ipairs({ ui.treeWin, ui.propsWin }) do
			if w then
				pcall(function()
					w:Destroy()
				end)
			end
		end
		clearPosLocks()
		for parentObj in pairs(table.clone(unpackedLayouts)) do
			repackParentGroup(parentObj)
		end
		if layoutHoldFolder then
			layoutHoldFolder:Destroy()
			layoutHoldFolder = nil
		end
	end)
end
__buildPlPos()

local function __buildVisualsGuis()
	local World = LZZMODS.World
	local WCfg = World.Config
	local Weapons = LZZMODS.Weapons
	local WepCfg = Weapons.Config
	local Tracers = LZZMODS.Tracers
	local TCfg = Tracers.Config
	local Killfeed = LZZMODS.Killfeed
	local KCfg = Killfeed.Config
	local PlColor = LZZMODS.PlColor
	local PCfg = PlColor.Config
	local PlPos = LZZMODS.PlPos
	local PosCfg = PlPos.Config

	local VisualsTab = Window:AddTab("VISUALS", { Icon = "sparkles" })
	local worldPage = VisualsTab:AddPage("World", { Columns = 2 })
	local camPage = VisualsTab:AddPage("Camera", { Columns = 2 })
	local wepPage = VisualsTab:AddPage("Weapons & Tracers", { Columns = 2 })
	local kfPage = VisualsTab:AddPage("Killfeed", { Columns = 2 })

	local skySec = worldPage:AddSection("Sky & Time", { Column = 1, Icon = "sun" })
	do
		local faces = {
			{ "Up", "Up" },
			{ "Dn", "Down" },
			{ "Lf", "Left" },
			{ "Rt", "Right" },
			{ "Ft", "Front" },
			{ "Bk", "Back" },
		}
		local rows = { ["Model ID"] = {}, ["Decal IDs"] = {}, ["Custom Asset"] = {}, ["Color"] = {} }
		local function add(method, element)
			table.insert(rows[method], element)
			return element
		end
		local function showMethod(selected)
			for method, list in pairs(rows) do
				for _, element in ipairs(list) do
					element:SetVisible(method == selected)
				end
			end
		end
		local function reapply()
			if WCfg.SkyEnabled then
				World:ApplySkybox()
			end
		end
		local function imageOptions()
			local opts = LZZMODS:ListWorkspaceFiles("image")
			table.insert(opts, 1, "None")
			return opts
		end

		skySec:AddToggle({
			Name = "Custom Skybox",
			Default = WCfg.SkyEnabled,
			Flag = "lzz_vis_sky_en",
			Callback = function(v)
				WCfg.SkyEnabled = v
				World:ApplySkybox()
			end,
		})
		skySec:AddDropdown({
			Name = "Skybox Method",
			Options = { "Model ID", "Decal IDs", "Custom Asset", "Color" },
			Default = WCfg.SkyMethod,
			Flag = "lzz_vis_sky_method",
			Callback = function(v)
				WCfg.SkyMethod = v or "Model ID"
				showMethod(WCfg.SkyMethod)
				reapply()
			end,
		})

		add("Model ID", skySec:AddTextBox({
			Name = "Skybox ID",
			Default = WCfg.SkyId,
			Placeholder = "15876671760",
			Flag = "lzz_vis_sky_id",
			Callback = function(v)
				WCfg.SkyId = tostring(v or "")
				reapply()
			end,
		}))

		local decalBoxes = {}
		add("Decal IDs", skySec:AddTextBox({
			Name = "Fill All 6",
			Placeholder = "one decal id",
			Default = "",
			Callback = function(v)
				if string.match(tostring(v), "%d+") then
					for _, box in ipairs(decalBoxes) do
						box:Set(v)
					end
				end
			end,
		}))
		for _, info in ipairs(faces) do
			local face, label = info[1], info[2]
			table.insert(decalBoxes, add("Decal IDs", skySec:AddTextBox({
				Name = "Skybox " .. label,
				Placeholder = "decal id",
				Default = "",
				Flag = "lzz_vis_sky_decal_" .. string.lower(face),
				Callback = function(v)
					WCfg.SkyDecals[face] = tostring(v or "")
					reapply()
				end,
			})))
		end

		local fileDrops = {}
		local fillDrop = add("Custom Asset", skySec:AddDropdown({
			Name = "Fill All 6",
			Options = imageOptions(),
			Search = true,
			MaxVisible = 6,
			Callback = function(v)
				if v then
					for _, drop in ipairs(fileDrops) do
						drop:Set(v)
					end
				end
			end,
		}))
		for _, info in ipairs(faces) do
			local face, label = info[1], info[2]
			table.insert(fileDrops, add("Custom Asset", skySec:AddDropdown({
				Name = "Skybox " .. label,
				Options = imageOptions(),
				Default = "None",
				Search = true,
				MaxVisible = 6,
				Flag = "lzz_vis_sky_file_" .. string.lower(face),
				Callback = function(v)
					WCfg.SkyFiles[face] = v or "None"
					reapply()
				end,
			})))
		end
		add("Custom Asset", skySec:AddButton({
			Name = "Refresh Image List",
			Text = "Refresh",
			Callback = function()
				local opts = imageOptions()
				fillDrop:SetOptions(opts)
				for _, drop in ipairs(fileDrops) do
					drop:SetOptions(opts)
				end
			end,
		}))

		add("Color", skySec:AddColorPicker({
			Name = "Skybox Color",
			Default = WCfg.SkyColor,
			Flag = "lzz_vis_sky_color",
			Callback = function(c)
				WCfg.SkyColor = c
				reapply()
			end,
		}))

		showMethod(WCfg.SkyMethod)
	end
	skySec:AddToggle({
		Name = "Lock Time",
		Default = WCfg.TimeEnabled,
		Flag = "lzz_vis_time_en",
		Callback = function(v)
			WCfg.TimeEnabled = v
			World:ApplyTime()
		end,
	})
	skySec:AddSlider({
		Name = "Clock Time",
		Min = 0,
		Max = 24,
		Default = WCfg.ClockTime,
		Increment = 0.25,
		Suffix = "h",
		Flag = "lzz_vis_clock",
		Callback = function(v)
			WCfg.ClockTime = v
			if WCfg.TimeEnabled then
				World:ApplyTime()
			end
		end,
	})

	local protSec = worldPage:AddSection("Protection", { Column = 1, Icon = "shield" })
	protSec:AddToggle({
		Name = "AntiFling (Cars)",
		Default = WCfg.AntiFling,
		Flag = "lzz_vis_antifling",
		Tooltip = "Removes collision & touch from all parts inside CarContainer so cars cannot fling your character.",
		Callback = function(v)
			WCfg.AntiFling = v
			World:ApplyAntiFling()
		end,
	})
	protSec:AddToggle({
		Name = "AntiSit",
		Default = WCfg.AntiSit,
		Flag = "lzz_vis_antisit",
		Tooltip = "Stops your character from sitting on seats and chairs.",
		Callback = function(v)
			WCfg.AntiSit = v
			World:ApplyAntiSit()
		end,
	})

	local fxSec = worldPage:AddSection("Lighting & FX", { Column = 2, Icon = "sun-moon" })
	fxSec:AddToggle({
		Name = "No Fog",
		Default = WCfg.NoFog,
		Flag = "lzz_vis_nofog",
		Tooltip = "Removes fog and atmosphere haze.",
		Callback = function(v)
			WCfg.NoFog = v
			World:ApplyNoFog()
		end,
	})
	fxSec:AddToggle({
		Name = "Night Fullbright",
		Default = WCfg.NightFullbright,
		Flag = "lzz_vis_nightfb",
		Tooltip = "Subtle visibility boost only at night to fix overly dark shadows.",
		Callback = function(v)
			WCfg.NightFullbright = v
			World:ApplyNightFullbright()
		end,
	})
	fxSec:AddSlider({
		Name = "Night Boost",
		Min = 0.1,
		Max = 1.0,
		Default = WCfg.NightFullbrightStrength,
		Increment = 0.05,
		Flag = "lzz_vis_nightfb_str",
		Callback = function(v)
			WCfg.NightFullbrightStrength = v
			World:ApplyNightFullbright()
		end,
	})
	fxSec:AddDivider()
	fxSec:AddToggle({
		Name = "Saturation / Color FX",
		Default = WCfg.SaturationEnabled,
		Flag = "lzz_vis_sat_en",
		Callback = function(v)
			WCfg.SaturationEnabled = v
			World:ApplySaturation()
		end,
	})
	fxSec:AddSlider({
		Name = "Saturation",
		Min = -1,
		Max = 2,
		Default = WCfg.Saturation,
		Increment = 0.05,
		Flag = "lzz_vis_sat_val",
		Callback = function(v)
			WCfg.Saturation = v
			World:ApplySaturation()
		end,
	})
	fxSec:AddSlider({
		Name = "Contrast",
		Min = -0.5,
		Max = 1,
		Default = WCfg.Contrast,
		Increment = 0.05,
		Flag = "lzz_vis_contrast",
		Callback = function(v)
			WCfg.Contrast = v
			World:ApplySaturation()
		end,
	})
	fxSec:AddSlider({
		Name = "Brightness",
		Min = -0.5,
		Max = 0.5,
		Default = WCfg.Brightness,
		Increment = 0.02,
		Flag = "lzz_vis_bright",
		Callback = function(v)
			WCfg.Brightness = v
			World:ApplySaturation()
		end,
	})

	local fovSec = camPage:AddSection("Field Of View", { Column = 1, Icon = "camera" })
	fovSec:AddSlider({
		Name = "FOV",
		Min = 30,
		Max = 180,
		Default = WCfg.FovValue,
		Increment = 1,
		Flag = "lzz_cam_fov",
		Callback = function(v)
			WCfg.FovValue = v
			if v == 70 then
				WCfg.FovActive = false
				if workspace.CurrentCamera then
					pcall(function()
						workspace.CurrentCamera.FieldOfView = 70
					end)
				end
			else
				WCfg.FovActive = true
			end
		end,
	})

	local blurSec = camPage:AddSection("Motion Blur", { Column = 2, Icon = "wind" })
	blurSec:AddToggle({
		Name = "Motion Blur",
		Default = WCfg.MotionBlurEnabled,
		Flag = "lzz_cam_mblur",
		Tooltip = "Adds subtle camera blur when turning fast.",
		Callback = function(v)
			WCfg.MotionBlurEnabled = v
			World:ApplyMotionBlurState()
		end,
	})
	blurSec:AddSlider({
		Name = "Blur Intensity",
		Min = 0.2,
		Max = 3.0,
		Default = WCfg.MotionBlurIntensity,
		Increment = 0.1,
		Flag = "lzz_cam_mblur_int",
		Callback = function(v)
			WCfg.MotionBlurIntensity = v
		end,
	})
	blurSec:AddSlider({
		Name = "Max Blur",
		Min = 2,
		Max = 24,
		Default = WCfg.MotionBlurMax,
		Increment = 1,
		Flag = "lzz_cam_mblur_max",
		Callback = function(v)
			WCfg.MotionBlurMax = v
		end,
	})
	blurSec:AddSlider({
		Name = "Speed Threshold",
		Min = 0,
		Max = 10,
		Default = WCfg.MotionBlurThreshold,
		Increment = 0.5,
		Flag = "lzz_cam_mblur_thr",
		Callback = function(v)
			WCfg.MotionBlurThreshold = v
		end,
	})

	local wepSec = wepPage:AddSection("Weapon Color", { Column = 1, Icon = "paintbrush" })
	wepSec:AddToggle({
		Name = "Custom Weapon Color",
		Default = WepCfg.Enabled,
		Flag = "lzz_wep_col_en",
		Callback = function(v)
			WepCfg.Enabled = v
			Weapons:ApplyAll()
		end,
	})
	wepSec:AddColorPicker({
		Name = "Weapon Color",
		Default = WepCfg.Color,
		Flag = "lzz_wep_col",
		Callback = function(c)
			WepCfg.Color = c
			if WepCfg.Enabled and not WepCfg.Rainbow then
				Weapons:ApplyAll()
			end
		end,
	})
	wepSec:AddDropdown({
		Name = "Material",
		Options = { "SmoothPlastic", "Plastic", "Metal", "Neon", "ForceField", "Glass", "Foil" },
		Default = WepCfg.Material,
		Flag = "lzz_wep_mat",
		Callback = function(v)
			WepCfg.Material = v
			if WepCfg.Enabled then
				Weapons:ApplyAll()
			end
		end,
	})
	wepSec:AddToggle({
		Name = "Keep Sub-Handle Dark",
		Default = WepCfg.KeepHandleDark,
		Flag = "lzz_wep_handle_dark",
		Callback = function(v)
			WepCfg.KeepHandleDark = v
			if WepCfg.Enabled then
				Weapons:ApplyAll()
			end
		end,
	})
	wepSec:AddToggle({
		Name = "Rainbow Weapons",
		Default = WepCfg.Rainbow,
		Flag = "lzz_wep_rainbow",
		Callback = function(v)
			WepCfg.Rainbow = v
			if WepCfg.Enabled and not v then
				Weapons:ApplyAll()
			end
		end,
	})

	local rbSec = wepPage:AddSection("Rainbow (Shared)", { Column = 1, Icon = "rainbow" })
	rbSec:AddToggle({
		Name = "Sync Weapons + Tracers",
		Default = LZZMODS.SharedRainbow.Sync,
		Flag = "lzz_rb_sync",
		Tooltip = "Weapons and tracers use the same hue at the same time.",
		Callback = function(v)
			LZZMODS.SharedRainbow.Sync = v
		end,
	})
	rbSec:AddSlider({
		Name = "Rainbow Speed",
		Min = 0.2,
		Max = 6,
		Default = LZZMODS.SharedRainbow.Speed,
		Increment = 0.1,
		Flag = "lzz_rb_speed",
		Callback = function(v)
			LZZMODS.SharedRainbow.Speed = v
			WepCfg.RainbowSpeed = v
			TCfg.RainbowSpeed = v
		end,
	})

	local trSec = wepPage:AddSection("Tracer Color", { Column = 2, Icon = "zap" })
	trSec:AddToggle({
		Name = "Custom Tracer Color",
		Default = TCfg.Enabled,
		Flag = "lzz_tr_col_en",
		Callback = function(v)
			TCfg.Enabled = v
		end,
	})
	trSec:AddToggle({
		Name = "Guns",
		Default = TCfg.GunsEnabled,
		Flag = "lzz_tr_guns_en",
		Callback = function(v)
			TCfg.GunsEnabled = v
		end,
	})
	trSec:AddColorPicker({
		Name = "Guns Color",
		Default = TCfg.GunsColor,
		Flag = "lzz_tr_guns_col",
		Callback = function(c)
			TCfg.GunsColor = c
		end,
	})
	trSec:AddToggle({
		Name = "Sniper",
		Default = TCfg.SniperEnabled,
		Flag = "lzz_tr_sniper_en",
		Callback = function(v)
			TCfg.SniperEnabled = v
		end,
	})
	trSec:AddColorPicker({
		Name = "Sniper Color",
		Default = TCfg.SniperColor,
		Flag = "lzz_tr_sniper_col",
		Callback = function(c)
			TCfg.SniperColor = c
		end,
	})
	trSec:AddToggle({
		Name = "Taser",
		Default = TCfg.TaserEnabled,
		Flag = "lzz_tr_taser_en",
		Callback = function(v)
			TCfg.TaserEnabled = v
		end,
	})
	trSec:AddColorPicker({
		Name = "Taser Color",
		Default = TCfg.TaserColor,
		Flag = "lzz_tr_taser_col",
		Callback = function(c)
			TCfg.TaserColor = c
		end,
	})
	trSec:AddToggle({
		Name = "Rainbow Tracers",
		Default = TCfg.Rainbow,
		Flag = "lzz_tr_rainbow",
		Callback = function(v)
			TCfg.Rainbow = v
		end,
	})

	local kfSec = kfPage:AddSection("Killfeed", { Column = 1, Icon = "bell" })
	kfSec:AddToggle({
		Name = "Killfeed Notifications",
		Default = KCfg.Enabled,
		Flag = "lzz_kf_en",
		Callback = function(v)
			KCfg.Enabled = v
		end,
	})
	kfSec:AddDropdown({
		Name = "Display Mode",
		Options = { "Killfeed HUD", "Notifications" },
		Default = KCfg.Mode,
		Flag = "lzz_kf_mode",
		Callback = function(v)
			KCfg.Mode = v
		end,
	})
	kfSec:AddDropdown({
		Name = "HUD Position",
		Options = { "Top Right", "Top Left", "Bottom Right" },
		Default = KCfg.Position,
		Flag = "lzz_kf_pos",
		Callback = function(v)
			KCfg.Position = v
			Killfeed:UpdateLayout()
		end,
	})
	kfSec:AddToggle({
		Name = "Only My Kills",
		Default = KCfg.OnlyMyKills,
		Flag = "lzz_kf_mine",
		Callback = function(v)
			KCfg.OnlyMyKills = v
		end,
	})
	kfSec:AddToggle({
		Name = "Highlight Mine",
		Default = KCfg.HighlightMine,
		Flag = "lzz_kf_hl",
		Callback = function(v)
			KCfg.HighlightMine = v
		end,
	})
	kfSec:AddToggle({
		Name = "Show Weapon",
		Default = KCfg.ShowWeapon,
		Flag = "lzz_kf_wep",
		Callback = function(v)
			KCfg.ShowWeapon = v
		end,
	})

	local kfLookSec = kfPage:AddSection("Appearance", { Column = 2, Icon = "sliders" })
	kfLookSec:AddSlider({
		Name = "Duration",
		Min = 2,
		Max = 10,
		Default = KCfg.Duration,
		Increment = 0.5,
		Suffix = "s",
		Flag = "lzz_kf_dur",
		Callback = function(v)
			KCfg.Duration = v
		end,
	})
	kfLookSec:AddSlider({
		Name = "Max Entries",
		Min = 3,
		Max = 10,
		Default = KCfg.MaxItems,
		Increment = 1,
		Flag = "lzz_kf_max",
		Callback = function(v)
			KCfg.MaxItems = v
		end,
	})
	kfLookSec:AddSlider({
		Name = "Text Size",
		Min = 10,
		Max = 18,
		Default = KCfg.TextSize,
		Increment = 1,
		Suffix = "px",
		Flag = "lzz_kf_sz",
		Callback = function(v)
			KCfg.TextSize = v
		end,
	})
	kfLookSec:AddButton({
		Name = "Test Killfeed",
		Text = "Test",
		Callback = function()
			Killfeed:Test()
		end,
	})

	local ShotSound = LZZMODS.ShotSound
	local SCfg = ShotSound.Config
	local sndPage = LZZMODS.SoundsTab:AddPage("Shot Sound", { Columns = 1 })

	local shotSec = sndPage:AddSection("Shot Sound", { Column = 1, Icon = "volume-2" })
	local shotFileDropdown
	shotSec:AddToggle({
		Name = "Custom Shot Sound",
		Default = SCfg.Enabled,
		Flag = "lzz_shot_en",
		Tooltip = "Replaces the ShootSound of weapons (same idea as CustomFire).",
		Callback = function(v)
			SCfg.Enabled = v
			ShotSound:ApplyAll()
		end,
	})
	shotSec:AddDropdown({
		Name = "Source",
		Options = { "Asset ID", "Workspace" },
		Default = SCfg.Mode,
		Flag = "lzz_shot_mode",
		Callback = function(v)
			SCfg.Mode = v
			if SCfg.Enabled then
				ShotSound:ApplyAll()
			end
		end,
	})
	shotSec:AddTextBox({
		Name = "Shot Sound ID",
		Placeholder = "asset id",
		Default = "",
		Flag = "lzz_shot_id",
		Callback = function(v)
			SCfg.AssetId = normalizeSoundId(v)
			if SCfg.Enabled then
				ShotSound:ApplyAll()
			end
		end,
	})
	do
		local opts = getAudioOptions()
		if SCfg.WorkspaceFile ~= "None" and not table.find(opts, SCfg.WorkspaceFile) then
			table.insert(opts, SCfg.WorkspaceFile)
		end
		shotFileDropdown = shotSec:AddDropdown({
			Name = "Shot Sound (Workspace)",
			Options = opts,
			Default = SCfg.WorkspaceFile,
			Search = true,
			MaxVisible = 6,
			Flag = "lzz_shot_file",
			Callback = function(v)
				SCfg.WorkspaceFile = v or "None"
				if SCfg.Enabled then
					ShotSound:ApplyAll()
				end
			end,
		})
	end
	shotSec:AddButton({
		Name = "Refresh Audio List",
		Text = "Refresh",
		Callback = function()
			shotFileDropdown:SetOptions(getAudioOptions())
		end,
	})
	shotSec:AddSlider({
		Name = "Volume",
		Min = 0,
		Max = 2,
		Default = SCfg.Volume,
		Increment = 0.05,
		Flag = "lzz_shot_vol",
		Callback = function(v)
			SCfg.Volume = v
			if SCfg.Enabled then
				ShotSound:ApplyAll()
			end
		end,
	})
	shotSec:AddToggle({
		Name = "Only My Weapons",
		Default = SCfg.OnlyMyWeapons,
		Flag = "lzz_shot_mine",
		Callback = function(v)
			SCfg.OnlyMyWeapons = v
			ShotSound:RestoreAll()
			if SCfg.Enabled then
				ShotSound:ApplyAll()
			end
		end,
	})

	local chatSec = worldPage:AddSection("Chat", { Column = 2, Icon = "message-square" })
	local keyOptions = { "None", "H", "J", "K", "L", "N", "M", "B", "V", "C", "X", "Z", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12", "Insert", "Delete", "Home", "End", "PageUp", "PageDown" }
	local noChatKey = "None"
	local noChatToggle
	noChatToggle = chatSec:AddToggle({
		Name = "No Chat",
		Default = WCfg.NoChat,
		Flag = "lzz_nochat",
		Tooltip = "Hides the Roblox chat (SetCoreGuiEnabled Chat).",
		Callback = function(v)
			WCfg.NoChat = v
			World:ApplyNoChat()
		end,
	})
	World:BindNoChatToggle(noChatToggle)
	chatSec:AddDropdown({
		Name = "No Chat Keybind",
		Options = keyOptions,
		Default = noChatKey,
		Flag = "lzz_nochat_key",
		Callback = function(v)
			noChatKey = v or "None"
		end,
	})
	CrosshairSystem:TrackConn(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or CrosshairSystem._unloaded or noChatKey == "None" then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode.Name == noChatKey then
			WCfg.NoChat = not WCfg.NoChat
			World:ApplyNoChat()
		end
	end))

	local PlGuisTab = Window:AddTab("GUIS", { Icon = "layout" })
	LZZMODS.GuisTab = PlGuisTab
	local plColPage = PlGuisTab:AddPage("Colors", { Columns = 2 })
	local plPosPage = PlGuisTab:AddPage("Positions", { Columns = 2 })

	local plColMain = plColPage:AddSection("GUIS Theme", { Column = 1, Icon = "palette" })
	local cpBg, cpBtn, cpTxt, cpBtnTxt
	local syncPresetLock = false

	plColMain:AddToggle({
		Name = "Custom GUIS Colors",
		Default = PCfg.Enabled,
		Flag = "lzz_plcol_en",
		Callback = function(v)
			PCfg.Enabled = v
			PlColor:ApplyAll()
		end,
	})
	plColMain:AddDropdown({
		Name = "Preset",
		Options = { "Clean White", "Midnight Dark", "Slate Blue", "Crimson", "Custom" },
		Default = PCfg.Preset,
		Flag = "lzz_plcol_preset",
		Callback = function(v)
			PCfg.Preset = v
			local p = PlColor.Presets[v]
			if p then
				syncPresetLock = true
				PCfg.BackgroundColor = p.BackgroundColor
				PCfg.ButtonColor = p.ButtonColor
				PCfg.TextColor = p.TextColor
				PCfg.ButtonTextColor = p.ButtonTextColor
				if cpBg then cpBg:Set(p.BackgroundColor, true) end
				if cpBtn then cpBtn:Set(p.ButtonColor, true) end
				if cpTxt then cpTxt:Set(p.TextColor, true) end
				if cpBtnTxt then cpBtnTxt:Set(p.ButtonTextColor, true) end
				syncPresetLock = false
				if PCfg.Enabled then
					PlColor:ApplyAll()
				end
			end
		end,
	})
	plColMain:AddToggle({
		Name = "Remove Borders",
		Default = PCfg.RemoveBorders,
		Flag = "lzz_plcol_noborder",
		Callback = function(v)
			PCfg.RemoveBorders = v
			if PCfg.Enabled then
				PlColor:ApplyAll()
			end
		end,
	})
	plColMain:AddToggle({
		Name = "Ignore Roblox Chat",
		Default = PCfg.ExcludeRobloxChat,
		Flag = "lzz_plcol_nochat",
		Callback = function(v)
			PCfg.ExcludeRobloxChat = v
			if PCfg.Enabled then
				PlColor:RestoreAll()
				PlColor:ApplyAll()
			end
		end,
	})

	local plColPal = plColPage:AddSection("Custom Palette", { Column = 2, Icon = "droplet" })
	cpBg = plColPal:AddColorPicker({
		Name = "Background Color",
		Default = PCfg.BackgroundColor,
		Flag = "lzz_plcol_bg",
		Callback = function(c)
			PCfg.BackgroundColor = c
			if not syncPresetLock and PCfg.Enabled then
				PlColor:Refresh()
			end
		end,
	})
	cpBtn = plColPal:AddColorPicker({
		Name = "Button Color",
		Default = PCfg.ButtonColor,
		Flag = "lzz_plcol_btn",
		Callback = function(c)
			PCfg.ButtonColor = c
			if not syncPresetLock and PCfg.Enabled then
				PlColor:Refresh()
			end
		end,
	})
	cpTxt = plColPal:AddColorPicker({
		Name = "Text Color",
		Default = PCfg.TextColor,
		Flag = "lzz_plcol_txt",
		Callback = function(c)
			PCfg.TextColor = c
			if not syncPresetLock and PCfg.Enabled then
				PlColor:Refresh()
			end
		end,
	})
	cpBtnTxt = plColPal:AddColorPicker({
		Name = "Button Text Color",
		Default = PCfg.ButtonTextColor,
		Flag = "lzz_plcol_btntxt",
		Callback = function(c)
			PCfg.ButtonTextColor = c
			if not syncPresetLock and PCfg.Enabled then
				PlColor:Refresh()
			end
		end,
	})
	plColPal:AddToggle({
		Name = "Tint UI Icons",
		Default = PCfg.TintImages,
		Flag = "lzz_plcol_tintimg",
		Callback = function(v)
			PCfg.TintImages = v
			if PCfg.Enabled then
				PlColor:ApplyAll()
			end
		end,
	})
	plColPal:AddColorPicker({
		Name = "Icon Tint Color",
		Default = PCfg.ImageTintColor,
		Flag = "lzz_plcol_imgcol",
		Callback = function(c)
			PCfg.ImageTintColor = c
			if PCfg.Enabled and PCfg.TintImages then
				PlColor:Refresh()
			end
		end,
	})

	local plPosEd = plPosPage:AddSection("Position Editor", { Column = 1, Icon = "move" })
	local editToggle = plPosEd:AddToggle({
		Name = "Edit Mode",
		Default = false,
		Tooltip = "Opens the TreeView + Properties windows and lets you drag/select GUIs on screen.",
		Callback = function(v)
			PlPos:SetEditMode(v)
		end,
	})
	PlPos:BindToggle(editToggle)

	local panelToggle = plPosEd:AddToggle({
		Name = "TreeView + Properties",
		Default = false,
		Tooltip = "Opens the TreeView and Properties windows without Edit Mode (select, edit, create and delete GUIs).",
		Callback = function(v)
			PlPos:ShowPanels(v)
		end,
	})
	PlPos:BindPanelToggle(panelToggle)

	plPosEd:AddDropdown({
		Name = "Pick Mode",
		Options = { "Smart", "Deep", "Panel" },
		Default = PosCfg.PickMode,
		Flag = "lzz_plpos_pick",
		Callback = function(v)
			PosCfg.PickMode = v
		end,
	})
	plPosEd:AddToggle({
		Name = "Snap to Grid / Center",
		Default = PosCfg.Snap,
		Flag = "lzz_plpos_snap",
		Callback = function(v)
			PosCfg.Snap = v
		end,
	})
	plPosEd:AddSlider({
		Name = "Grid Size",
		Min = 1,
		Max = 20,
		Default = PosCfg.SnapSize,
		Increment = 1,
		Suffix = "px",
		Flag = "lzz_plpos_grid",
		Callback = function(v)
			PosCfg.SnapSize = v
		end,
	})

	local plPosStore = plPosPage:AddSection("Storage & Behavior", { Column = 2, Icon = "save" })
	plPosStore:AddToggle({
		Name = "Lock Moved Positions",
		Default = PosCfg.LockPositions,
		Flag = "lzz_plpos_lock",
		Callback = function(v)
			PlPos:SetLockPositions(v)
		end,
	})
	plPosStore:AddToggle({
		Name = "Ignore Roblox Chat",
		Default = PosCfg.ExcludeRobloxChat,
		Flag = "lzz_plpos_nochat",
		Callback = function(v)
			PosCfg.ExcludeRobloxChat = v
		end,
	})
	plPosStore:AddButton({
		Name = "Reset All Positions",
		Text = "Reset",
		Callback = function()
			PlPos:ResetAll()
		end,
	})
	plPosStore:AddParagraph({
		Title = "Controls",
		Content = "<b>Click</b> select/drag • <b>Ctrl+Click</b> multi-select • <b>Empty Drag</b> box-select • <b>Right-Click</b> Delete / Properties • <b>TreeView</b> pick any GUI, even inside groups • <b>Unpack</b> frees UIListLayout groups • <b>Arrows</b> nudge 1px (Shift = 10px).",
	})
end
__buildVisualsGuis()

Window:AddThemeTab("Theme")
local ConfigTab = Window:AddConfigTab("Config")

do
	local PlPos = LZZMODS.PlPos
	local GUI_KEY = "__lzz_guis"
	local AUTOLOAD_FILE = "LZZMODS/autoload.txt"
	local hasFiles = typeof(writefile) == "function" and typeof(readfile) == "function"

	local origGetConfig = Window.GetConfig
	Window.GetConfig = function(self)
		local config = origGetConfig(self)
		local ok, state = pcall(PlPos.ExportState, PlPos)
		if ok then
			config[GUI_KEY] = state
		end
		return config
	end

	local origApplyConfig = Window.ApplyConfig
	Window.ApplyConfig = function(self, config)
		if type(config) ~= "table" then
			return
		end
		-- Theme colors go first, so every toggle/button is drawn with the new theme.
		local themePart, rest = {}, {}
		for flag, value in pairs(config) do
			if flag ~= GUI_KEY then
				local target = string.sub(flag, 1, 6) == "theme_" and themePart or rest
				target[flag] = value
			end
		end
		origApplyConfig(self, themePart)
		origApplyConfig(self, rest)
		if type(config[GUI_KEY]) == "table" then
			pcall(PlPos.ImportState, PlPos, config[GUI_KEY])
		end
	end

	local function readAutoload()
		if not hasFiles then
			return nil
		end
		local ok, name = pcall(function()
			if typeof(isfile) == "function" and not isfile(AUTOLOAD_FILE) then
				return nil
			end
			return readfile(AUTOLOAD_FILE)
		end)
		if ok and type(name) == "string" then
			name = string.match(name, "^%s*(.-)%s*$")
			return name ~= "" and name or nil
		end
		return nil
	end

	local function writeAutoload(name)
		if not hasFiles then
			return false
		end
		return pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder("LZZMODS") then
				makefolder("LZZMODS")
			end
			if name then
				writefile(AUTOLOAD_FILE, name)
			elseif typeof(delfile) == "function" and (typeof(isfile) ~= "function" or isfile(AUTOLOAD_FILE)) then
				delfile(AUTOLOAD_FILE)
			else
				writefile(AUTOLOAD_FILE, "")
			end
		end)
	end

	local autoSec = ConfigTab:AddPage("Autoload", { Columns = 1 }):AddSection("Autoload", { Column = 1, Icon = "rotate-cw" })
	local statusLabel = autoSec:AddLabel("Autoload: " .. (readAutoload() or "none"))
	local autoDrop = autoSec:AddDropdown({
		Name = "Config",
		Options = Window:ListConfigs(),
		Search = true,
		MaxVisible = 5,
	})
	autoSec:AddButton({
		Name = "Set Autoload",
		Text = "Set",
		Callback = function()
			local chosen = autoDrop:Get()
			if not chosen or chosen == "" then
				Library:Notify({ Title = "Autoload", Content = "Select a config first.", Type = "warning", Duration = 2 })
				return
			end
			if writeAutoload(chosen) then
				statusLabel:Set("Autoload: " .. chosen)
				Library:Notify({ Title = "Autoload", Content = "'" .. chosen .. "' loads on execute.", Type = "success", Duration = 2 })
			else
				Library:Notify({ Title = "Autoload", Content = "Your executor cannot write files.", Type = "error", Duration = 2.5 })
			end
		end,
	})
	autoSec:AddButton({
		Name = "Disable Autoload",
		Text = "Disable",
		Callback = function()
			writeAutoload(nil)
			statusLabel:Set("Autoload: none")
			Library:Notify({ Title = "Autoload", Content = "Autoload disabled.", Type = "info", Duration = 2 })
		end,
	})
	autoSec:AddButton({
		Name = "Refresh List",
		Text = "Refresh",
		Callback = function()
			autoDrop:SetOptions(Window:ListConfigs())
		end,
	})

	local autoName = readAutoload()
	if autoName then
		task.defer(function()
			if CrosshairSystem._unloaded then
				return
			end
			local ok, err = Window:LoadConfig(autoName)
			Library:Notify({
				Title = "Autoload",
				Content = ok and ("Loaded '" .. autoName .. "'.") or tostring(err),
				Type = ok and "success" or "warning",
				Duration = 2.5,
			})
		end)
	end
end

if Window.Gui then
	Window.Gui.Destroying:Connect(function()
		CrosshairSystem:Unload()
	end)
end

Library:Notify({ Title = "LZZMODS", Content = "Made by l8z4.", Type = "success", Duration = 2 })

--- made by : l8z4
--- https://zyresrcs.github.io/procard/
--- https://discord.gg/cs7Jhuqaxd
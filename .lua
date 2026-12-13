local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer

local Config = {
	FOV = {
		Visible = true,
		Radius = 150,
		Thickness = 2,
		Filled = false,
	},
	CameraLock = {
		Toggled = false,
		TargetPart = "Head",
		Smoothness = 0.25,
		DefaultPrediction = 0.12,
	},
	PredictionTable = {
		[50] = 0.08,
		[100] = 0.12,
		[150] = 0.16,
		[200] = 0.20,
	},
	Settings = {
		Keybind = Enum.KeyCode.Q,
	},
}

local CurrentTarget = nil

local function getCamera()
	return workspace.CurrentCamera
end

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 2,
		})
	end)
end

local function getGuiParent()
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Parent = coreGui
			f:Destroy()
		end)
		if testOk then
			return coreGui
		end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local guiParent = getGuiParent()

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ProjectBananaGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = guiParent

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 200, 0, 50)
button.Position = UDim2.new(0, 10, 0, 10)
button.Font = Enum.Font.Arcade
button.TextSize = 16
button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
button.Active = true
button.Parent = screenGui

local uiCorner = Instance.new("UICorner")
uiCorner.CornerRadius = UDim.new(0, 5)
uiCorner.Parent = button

local fovGui = Instance.new("ScreenGui")
fovGui.Name = "ProjectBananaFOV"
fovGui.IgnoreGuiInset = true
fovGui.ResetOnSpawn = false
fovGui.Parent = guiParent

local fovFrame = Instance.new("Frame")
fovFrame.AnchorPoint = Vector2.new(0.5, 0.5)
fovFrame.BackgroundTransparency = 1
fovFrame.Parent = fovGui

local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = fovFrame

local fovStroke = Instance.new("UIStroke")
fovStroke.Parent = fovFrame

local function isTargetValid(player)
	if not player or not player:IsDescendantOf(Players) then
		return false
	end
	local character = player.Character
	if not character then
		return false
	end
	local targetPart = character:FindFirstChild(Config.CameraLock.TargetPart)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return targetPart ~= nil and targetPart:IsA("BasePart") and humanoid ~= nil and humanoid.Health > 0
end

local function getClosestPlayer()
	local camera = getCamera()
	if not camera then
		return nil
	end

	local center = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	local closestPlayer = nil
	local shortestDistance = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and isTargetValid(player) then
			local part = player.Character[Config.CameraLock.TargetPart]
			local screenPos, onScreen = camera:WorldToViewportPoint(part.Position)
			if onScreen then
				local distance = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
				if distance < shortestDistance and distance < Config.FOV.Radius then
					shortestDistance = distance
					closestPlayer = player
				end
			end
		end
	end

	return closestPlayer
end

local function toggleLock()
	Config.CameraLock.Toggled = not Config.CameraLock.Toggled

	if Config.CameraLock.Toggled then
		CurrentTarget = getClosestPlayer()
		if CurrentTarget then
			notify("Locked On", CurrentTarget.DisplayName)
		else
			Config.CameraLock.Toggled = false
			notify("Searching", "No target in FOV")
		end
	else
		if CurrentTarget then
			notify("Unlocked", CurrentTarget.DisplayName)
		end
		CurrentTarget = nil
	end
end

local dragging = false
local dragMoved = false
local dragStartPos = Vector2.zero
local startGuiPos = UDim2.new()
local activeDragInput = nil

button.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragMoved = false
		activeDragInput = input
		dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
		startGuiPos = button.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and input == activeDragInput then
		local currentPos = Vector2.new(input.Position.X, input.Position.Y)
		local delta = currentPos - dragStartPos
		if delta.Magnitude > 6 then
			dragMoved = true
		end
		button.Position = UDim2.new(
			startGuiPos.X.Scale,
			startGuiPos.X.Offset + delta.X,
			startGuiPos.Y.Scale,
			startGuiPos.Y.Offset + delta.Y
		)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == activeDragInput then
		dragging = false
		activeDragInput = nil
	end
end)

button.MouseButton1Click:Connect(function()
	if not dragMoved then
		toggleLock()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Config.Settings.Keybind then
		toggleLock()
	end
end)

local function getPing()
	local ok, result = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and type(result) == "number" then
		return math.floor(result)
	end
	return 0
end

local function getPredictionForPing(ping)
	local predValue = Config.CameraLock.DefaultPrediction
	local minDiff = math.huge
	for threshold, value in pairs(Config.PredictionTable) do
		local diff = math.abs(ping - threshold)
		if diff < minDiff then
			minDiff = diff
			predValue = value
		end
	end
	return predValue
end

local hue = 0
RunService.RenderStepped:Connect(function(dt)
	hue = (hue + dt * 0.2) % 1
	local rainbowColor = Color3.fromHSV(hue, 0.8, 0.8)

	button.TextColor3 = rainbowColor
	button.Text = "ProjectBanana | " .. (Config.CameraLock.Toggled and "ON" or "OFF")

	local camera = getCamera()
	if camera then
		local center = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
		fovFrame.Visible = Config.FOV.Visible
		fovFrame.Position = UDim2.fromOffset(center.X, center.Y)
		fovFrame.Size = UDim2.fromOffset(Config.FOV.Radius * 2, Config.FOV.Radius * 2)
		fovFrame.BackgroundColor3 = rainbowColor
		fovFrame.BackgroundTransparency = Config.FOV.Filled and 0.8 or 1
		fovStroke.Color = rainbowColor
		fovStroke.Thickness = Config.FOV.Thickness
	end

	if Config.CameraLock.Toggled and CurrentTarget then
		if isTargetValid(CurrentTarget) and camera then
			local part = CurrentTarget.Character[Config.CameraLock.TargetPart]
			local predValue = getPredictionForPing(getPing())
			local predictedPosition = part.Position + (part.AssemblyLinearVelocity * predValue)
			local targetCFrame = CFrame.new(camera.CFrame.Position, predictedPosition)
			local clampedSmooth = math.clamp(Config.CameraLock.Smoothness, 0, 1)
			local alpha = 1 - ((1 - clampedSmooth) ^ math.clamp(dt * 60, 0, 3))
			camera.CFrame = camera.CFrame:Lerp(targetCFrame, alpha)
		else
			CurrentTarget = nil
			Config.CameraLock.Toggled = false
			notify("Untargeted", "Target is no longer valid")
		end
	end
end)

notify("ProjectBanana", "Initialized")

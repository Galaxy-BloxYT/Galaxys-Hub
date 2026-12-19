if typeof(_G.AltFarmHubCleanup) == "function" then
	pcall(_G.AltFarmHubCleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local function RunRemoteLoader(url, label)
	local ok, err = pcall(function()
		if typeof(loadstring) ~= "function" then
			error("loadstring unavailable")
		end
		local rawSource = game:HttpGet(url)
		local fn, compileErr = loadstring(rawSource)
		if not fn then
			error("compile error: " .. tostring(compileErr))
		end
		fn()
	end)
	if not ok then
		warn("[AltFarmHub Free] " .. tostring(label) .. " failed: " .. tostring(err))
	end
end

RunRemoteLoader("https://pastebin.com/raw/5VZJ7JBv", "Pastebin loader")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local SKY_HEIGHT = 10000
local PLATFORM_SIZE = 1000
local GAMEPASS_ID = 188046160
local GAMEPASS_URL = "https://www.roblox.com/game-pass/" .. tostring(GAMEPASS_ID)
local PAID_SCRIPT_URL = "https://gist.githubusercontent.com/Galaxy-BloxYT/8d844feb416a5bda825d6e65d67b373f/raw/e726fea4d3386e43bfad8717665a97a485d4de9b/PAID%20Alt%20farm"
local LEGACY_TIMER_FILE = "FreeTrialTimer.txt"
local TIMER_FILE = ".FreeTrialTimer.txt"
local TRIAL_DURATION = 604800
local SAVE_INTERVAL = 15

local AltCFrame = CFrame.new(0, SKY_HEIGHT + 3.5, 0)
local IsActive = true
local TimerRunning = true
local AltSessionId = 0
local FarmSessionId = 0
local KillsDuringFarm = 0
local ConnectionsList = {}

local function TrackConnection(conn)
	if conn then
		table.insert(ConnectionsList, conn)
	end
	return conn
end

local AltEnabled = false
local FarmEnabled = false
local TrialExpired = false
local PaidScriptLoaded = false
local TimeLeft = TRIAL_DURATION
local LastSavedTimeLeft = nil
local SecondsSinceLastSave = 0

local function ReleaseCharacterAnchor()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.Anchored = false
	end
end

local function SafeFileExists(fileName)
	local ok, exists = pcall(function()
		if typeof(isfile) == "function" then
			return isfile(fileName)
		end
		return false
	end)
	return ok and exists == true
end

local function SafeReadFile(fileName)
	local ok, data = pcall(function()
		if typeof(readfile) == "function" then
			return readfile(fileName)
		end
		return nil
	end)
	return ok and data or nil
end

local function SafeWriteFile(fileName, content)
	local textContent = tostring(content)
	local okWrite, errWrite = pcall(function()
		if typeof(writefile) ~= "function" then
			error("writefile unavailable")
		end
		writefile(fileName, textContent)
	end)

	if not okWrite then
		warn("[AltFarmHub Free] SafeWriteFile failed for " .. tostring(fileName) .. ": " .. tostring(errWrite))
		return false
	end

	if typeof(readfile) == "function" then
		local verifyData = SafeReadFile(fileName)
		if verifyData == nil or tostring(verifyData) ~= textContent then
			warn("[AltFarmHub Free] SafeWriteFile verification mismatch for " .. tostring(fileName))
			return false
		end
	end

	return true
end

local function FlushTrialTime(force)
	local clamped = math.max(0, math.floor(TimeLeft))
	if not force and SecondsSinceLastSave < SAVE_INTERVAL then
		return true
	end
	local ok = SafeWriteFile(TIMER_FILE, clamped)
	if ok then
		LastSavedTimeLeft = clamped
		SecondsSinceLastSave = 0
	end
	return ok
end

local function LoadAndMigrateTrialTime()
	if SafeFileExists(TIMER_FILE) then
		local currentData = SafeReadFile(TIMER_FILE)
		local parsedCurrent = tonumber(currentData)
		if parsedCurrent and parsedCurrent >= 0 then
			local val = math.floor(parsedCurrent)
			LastSavedTimeLeft = val
			return val
		end
	end

	if SafeFileExists(LEGACY_TIMER_FILE) then
		local legacyData = SafeReadFile(LEGACY_TIMER_FILE)
		local parsedLegacy = tonumber(legacyData)
		if parsedLegacy and parsedLegacy >= 0 then
			local migrated = math.floor(parsedLegacy)
			if SafeWriteFile(TIMER_FILE, migrated) then
				LastSavedTimeLeft = migrated
				pcall(function()
					if typeof(delfile) == "function" then
						delfile(LEGACY_TIMER_FILE)
					end
				end)
			end
			return migrated
		end
	end

	SafeWriteFile(TIMER_FILE, TRIAL_DURATION)
	LastSavedTimeLeft = TRIAL_DURATION
	return TRIAL_DURATION
end

local function CleanupAll()
	IsActive = false
	TimerRunning = false
	AltEnabled = false
	FarmEnabled = false
	AltSessionId += 1
	FarmSessionId += 1
	ReleaseCharacterAnchor()
	FlushTrialTime(true)

	for _, conn in ipairs(ConnectionsList) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(ConnectionsList)

	local oldFreeGui = PlayerGui:FindFirstChild("AltFarmHub_Free_UI")
	if oldFreeGui then
		oldFreeGui:Destroy()
	end

	local oldNotifyGui = PlayerGui:FindFirstChild("AltFarmHub_Notify_UI")
	if oldNotifyGui then
		oldNotifyGui:Destroy()
	end
end

_G.AltFarmHubCleanup = CleanupAll

local function EnsureSkyPlatform()
	local existing = Workspace:FindFirstChild("AltFarm_SkyPlatform_Free")
	if existing and existing:IsA("BasePart") then
		return existing
	end

	local part = Instance.new("Part")
	part.Name = "AltFarm_SkyPlatform_Free"
	part.Size = Vector3.new(PLATFORM_SIZE, 1, PLATFORM_SIZE)
	part.Position = Vector3.new(0, SKY_HEIGHT, 0)
	part.Anchored = true
	part.Transparency = 0.5
	part.Color = Color3.fromRGB(138, 43, 226)
	part.Material = Enum.Material.Plastic
	part.Parent = Workspace
	return part
end

EnsureSkyPlatform()

local function FormatTime(secondsValue)
	local clamped = math.max(0, math.floor(secondsValue))
	local days = math.floor(clamped / 86400)
	local hours = math.floor((clamped % 86400) / 3600)
	local minutes = math.floor((clamped % 3600) / 60)
	local secs = clamped % 60
	return string.format("%02dD %02dH %02dM %02dS", days, hours, minutes, secs)
end

local function CheckGamePassSingle()
	local ok, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(LocalPlayer.UserId, GAMEPASS_ID)
	end)
	if not ok then
		warn("[AltFarmHub Free] GamePass check error: " .. tostring(result))
		return false, false
	end
	return result == true, true
end

local function CheckGamePassWithRetry(maxAttempts, delayBetween)
	local attempts = maxAttempts or 3
	local waitSec = delayBetween or 3
	for i = 1, attempts do
		if not IsActive then
			return false, false
		end
		local owns, ok = CheckGamePassSingle()
		if ok then
			return owns, true
		end
		if i < attempts then
			task.wait(waitSec)
		end
	end
	return false, false
end

local ScreenGuiRoot = Instance.new("ScreenGui")
ScreenGuiRoot.Name = "AltFarmHub_Free_UI"
ScreenGuiRoot.ResetOnSpawn = false
ScreenGuiRoot.IgnoreGuiInset = true
ScreenGuiRoot.DisplayOrder = 999
ScreenGuiRoot.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGuiRoot.Parent = PlayerGui

local NotifyScreenGui = Instance.new("ScreenGui")
NotifyScreenGui.Name = "AltFarmHub_Notify_UI"
NotifyScreenGui.ResetOnSpawn = false
NotifyScreenGui.IgnoreGuiInset = true
NotifyScreenGui.DisplayOrder = 1000
NotifyScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
NotifyScreenGui.Parent = PlayerGui

local NotifyHolder = Instance.new("Frame")
NotifyHolder.Name = "NotifyHolder"
NotifyHolder.AnchorPoint = Vector2.new(0.5, 0)
NotifyHolder.Position = UDim2.new(0.5, 0, 0.04, 0)
NotifyHolder.Size = UDim2.new(0.92, 0, 0, 160)
NotifyHolder.BackgroundTransparency = 1
NotifyHolder.Parent = NotifyScreenGui

local NotifyLayout = Instance.new("UIListLayout")
NotifyLayout.Padding = UDim.new(0, 6)
NotifyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
NotifyLayout.VerticalAlignment = Enum.VerticalAlignment.Top
NotifyLayout.Parent = NotifyHolder

local function ShowNotification(messageText, durationSeconds)
	if not IsActive or not NotifyHolder or not NotifyHolder.Parent then
		return
	end

	local holdTime = durationSeconds or 4
	local card = Instance.new("Frame")
	card.Size = UDim2.new(0.85, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.fromRGB(18, 16, 26)
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.Parent = NotifyHolder

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(360, math.huge)
	sizeConstraint.MinSize = Vector2.new(180, 44)
	sizeConstraint.Parent = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(155, 85, 255)
	stroke.Thickness = 1.5
	stroke.Transparency = 1
	stroke.Parent = card

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = card

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.TextTransparency = 1
	label.TextColor3 = Color3.fromRGB(240, 232, 255)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.TextWrapped = true
	label.Text = tostring(messageText)
	label.Parent = card

	local inInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(card, inInfo, { BackgroundTransparency = 0.08 }):Play()
	TweenService:Create(stroke, inInfo, { Transparency = 0 }):Play()
	TweenService:Create(label, inInfo, { TextTransparency = 0 }):Play()

	task.delay(holdTime, function()
		if not card or not card.Parent then
			return
		end
		local outInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local outTween = TweenService:Create(card, outInfo, { BackgroundTransparency = 1 })
		TweenService:Create(stroke, outInfo, { Transparency = 1 }):Play()
		TweenService:Create(label, outInfo, { TextTransparency = 1 }):Play()
		outTween.Completed:Connect(function()
			if card and card.Parent then
				card:Destroy()
			end
		end)
		outTween:Play()
	end)
end
local function LoadPaidScriptOnce()
	if PaidScriptLoaded then
		return
	end
	PaidScriptLoaded = true
	RunRemoteLoader(PAID_SCRIPT_URL, "Paid loader")
end

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.Size = UDim2.new(0, 340, 0, 315)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 13, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGuiRoot

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(145, 70, 255)
MainStroke.Thickness = 1.8
MainStroke.Parent = MainFrame

local UIScaleConstraint = Instance.new("UIScale")
UIScaleConstraint.Parent = MainFrame

local function ClampFrameToViewport(targetPos)
	local viewport = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local absSize = MainFrame.AbsoluteSize
	local halfW = absSize.X * 0.5
	local halfH = absSize.Y * 0.5

	local pixelX = targetPos.X.Scale * viewport.X + targetPos.X.Offset
	local pixelY = targetPos.Y.Scale * viewport.Y + targetPos.Y.Offset

	local clampedX = math.clamp(pixelX, halfW, math.max(halfW, viewport.X - halfW))
	local clampedY = math.clamp(pixelY, halfH, math.max(halfH, viewport.Y - halfH))

	return UDim2.new(0, clampedX, 0, clampedY)
end

local function UpdateResponsiveScale()
	local viewport = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local minDim = math.min(viewport.X, viewport.Y)
	UIScaleConstraint.Scale = math.clamp(minDim / 540, 0.62, 1.15)
	MainFrame.Position = ClampFrameToViewport(MainFrame.Position)
end

UpdateResponsiveScale()
if Workspace.CurrentCamera then
	TrackConnection(Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(UpdateResponsiveScale))
end

local HeaderBar = Instance.new("Frame")
HeaderBar.Name = "HeaderBar"
HeaderBar.Size = UDim2.new(1, 0, 0, 42)
HeaderBar.BackgroundColor3 = Color3.fromRGB(24, 18, 38)
HeaderBar.BorderSizePixel = 0
HeaderBar.Parent = MainFrame

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 12)
HeaderCorner.Parent = HeaderBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -50, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.TextColor3 = Color3.fromRGB(195, 145, 255)
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 15
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Text = "ALT FARM HUB • FREE"
TitleLabel.Parent = HeaderBar

local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "MinimizeButton"
MinimizeButton.Size = UDim2.new(0, 30, 0, 30)
MinimizeButton.Position = UDim2.new(1, -37, 0.5, -15)
MinimizeButton.BackgroundColor3 = Color3.fromRGB(45, 28, 75)
MinimizeButton.TextColor3 = Color3.fromRGB(245, 240, 255)
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.TextSize = 16
MinimizeButton.Text = "-"
MinimizeButton.BorderSizePixel = 0
MinimizeButton.Parent = HeaderBar

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 8)
MinCorner.Parent = MinimizeButton

local BodyContainer = Instance.new("Frame")
BodyContainer.Name = "BodyContainer"
BodyContainer.Size = UDim2.new(1, -24, 1, -54)
BodyContainer.Position = UDim2.new(0, 12, 0, 48)
BodyContainer.BackgroundTransparency = 1
BodyContainer.Parent = MainFrame

local function CreateActionButton(textValue, yOffset, accentColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 44)
	btn.Position = UDim2.new(0, 0, 0, yOffset)
	btn.BackgroundColor3 = accentColor
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.Text = textValue
	btn.BorderSizePixel = 0
	btn.Parent = BodyContainer

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(185, 130, 255)
	stroke.Thickness = 1
	stroke.Parent = btn

	return btn
end

local AltButton = CreateActionButton("START ALT ACCOUNT", 4, Color3.fromRGB(88, 36, 168))
local FarmButton = CreateActionButton("START FARMING", 56, Color3.fromRGB(115, 42, 205))

TimeLeft = LoadAndMigrateTrialTime()

local TimerLabel = Instance.new("TextLabel")
TimerLabel.Size = UDim2.new(1, 0, 0, 28)
TimerLabel.Position = UDim2.new(0, 0, 0, 112)
TimerLabel.BackgroundColor3 = Color3.fromRGB(24, 19, 36)
TimerLabel.BackgroundTransparency = 0.25
TimerLabel.TextColor3 = Color3.fromRGB(220, 195, 255)
TimerLabel.Font = Enum.Font.GothamMedium
TimerLabel.TextSize = 13
TimerLabel.Text = "Trial Remaining: " .. FormatTime(TimeLeft)
TimerLabel.Parent = BodyContainer

local TimerCorner = Instance.new("UICorner")
TimerCorner.CornerRadius = UDim.new(0, 8)
TimerCorner.Parent = TimerLabel

local KillLabel = Instance.new("TextLabel")
KillLabel.Size = UDim2.new(1, 0, 0, 30)
KillLabel.Position = UDim2.new(0, 0, 0, 146)
KillLabel.BackgroundColor3 = Color3.fromRGB(24, 19, 36)
KillLabel.BackgroundTransparency = 0.25
KillLabel.TextColor3 = Color3.fromRGB(220, 195, 255)
KillLabel.Font = Enum.Font.GothamMedium
KillLabel.TextSize = 13
KillLabel.Text = "KILLS WHILE FARMING: 0"
KillLabel.Parent = BodyContainer

local KillCorner = Instance.new("UICorner")
KillCorner.CornerRadius = UDim.new(0, 8)
KillCorner.Parent = KillLabel

local FooterLabel = Instance.new("TextLabel")
FooterLabel.Size = UDim2.new(1, 0, 0, 22)
FooterLabel.Position = UDim2.new(0, 0, 1, -24)
FooterLabel.BackgroundTransparency = 1
FooterLabel.TextColor3 = Color3.fromRGB(165, 130, 220)
FooterLabel.Font = Enum.Font.Gotham
FooterLabel.TextSize = 11
FooterLabel.Text = "Edited by Galaxy_BloxYT"
FooterLabel.Parent = BodyContainer

local DraggingMouse = false
local ActiveDragTouch = nil
local DragStartInputPos = Vector2.zero
local DragStartFramePos = UDim2.zero

local function ApplyDragDelta(currentScreenPos)
	local delta = currentScreenPos - DragStartInputPos
	local rawPos = UDim2.new(
		DragStartFramePos.X.Scale,
		DragStartFramePos.X.Offset + delta.X,
		DragStartFramePos.Y.Scale,
		DragStartFramePos.Y.Offset + delta.Y
	)
	MainFrame.Position = ClampFrameToViewport(rawPos)
end

TrackConnection(HeaderBar.InputBegan:Connect(function(inputObject)
	if not IsActive then
		return
	end
	if inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
		if DraggingMouse or ActiveDragTouch ~= nil then
			return
		end
		DraggingMouse = true
		DragStartInputPos = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
		DragStartFramePos = MainFrame.Position
	elseif inputObject.UserInputType == Enum.UserInputType.Touch then
		if DraggingMouse or ActiveDragTouch ~= nil then
			return
		end
		ActiveDragTouch = inputObject
		DragStartInputPos = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
		DragStartFramePos = MainFrame.Position
	end
end))

TrackConnection(UserInputService.InputChanged:Connect(function(inputObject)
	if not IsActive then
		return
	end
	if DraggingMouse and inputObject.UserInputType == Enum.UserInputType.MouseMovement then
		ApplyDragDelta(Vector2.new(inputObject.Position.X, inputObject.Position.Y))
	elseif ActiveDragTouch and inputObject == ActiveDragTouch and inputObject.UserInputType == Enum.UserInputType.Touch then
		ApplyDragDelta(Vector2.new(inputObject.Position.X, inputObject.Position.Y))
	end
end))

TrackConnection(UserInputService.InputEnded:Connect(function(inputObject)
	if DraggingMouse and inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
		DraggingMouse = false
	elseif ActiveDragTouch and inputObject == ActiveDragTouch then
		ActiveDragTouch = nil
	end
end))

local IsMinimized = false
local FullFrameSize = MainFrame.Size
local MinFrameSize = UDim2.new(0, 340, 0, 42)

TrackConnection(MinimizeButton.MouseButton1Click:Connect(function()
	IsMinimized = not IsMinimized
	BodyContainer.Visible = not IsMinimized
	MainFrame.Size = IsMinimized and MinFrameSize or FullFrameSize
	MinimizeButton.Text = IsMinimized and "+" or "-"
	MainFrame.Position = ClampFrameToViewport(MainFrame.Position)
end))

local function IsTargetInFrontFree()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end

	local rayOrigin = hrp.Position
	local rayDirection = hrp.CFrame.LookVector * 15
	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {char}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local hitResult = Workspace:Raycast(rayOrigin, rayDirection, rayParams)
	if not hitResult or not hitResult.Instance then
		return false
	end

	local hitParent = hitResult.Instance.Parent
	local hitModel = hitParent and hitParent:FindFirstAncestorOfClass("Model")
	local candidate = hitModel or hitParent
	return candidate ~= nil and candidate:FindFirstChildOfClass("Humanoid") ~= nil
end

local function StopAllModes(reasonMessage)
	AltEnabled = false
	FarmEnabled = false
	AltSessionId += 1
	FarmSessionId += 1
	AltButton.Text = "START ALT ACCOUNT"
	FarmButton.Text = "START FARMING"
	ReleaseCharacterAnchor()
	FlushTrialTime(true)
	if reasonMessage then
		ShowNotification(reasonMessage, 6)
	end
end

local function RunAltLoop(myId)
	while IsActive and AltEnabled and not TrialExpired and AltSessionId == myId do
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.CFrame = AltCFrame
		end
		RunService.Heartbeat:Wait()
	end
end

local function RunFarmPositionLoop(myId)
	while IsActive and FarmEnabled and not TrialExpired and FarmSessionId == myId do
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hrp:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			if not hrp.Anchored then
				hrp.Anchored = true
			end
			local targetPos = AltCFrame.Position + AltCFrame.LookVector * 3
			hrp.CFrame = CFrame.lookAt(targetPos, AltCFrame.Position)
		end
		RunService.Heartbeat:Wait()
	end
end
local function RunFarmComboLoop(myId)
	local eventsFolder = ReplicatedStorage:FindFirstChild("Events") or ReplicatedStorage:WaitForChild("Events", 10)
	local abilityRemote = eventsFolder and (eventsFolder:FindFirstChild("Ability") or eventsFolder:WaitForChild("Ability", 10))

	while IsActive and FarmEnabled and not TrialExpired and FarmSessionId == myId do
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")

		if char and hrp and humanoid and humanoid.Health > 0 and abilityRemote then
			if IsTargetInFrontFree() then
				abilityRemote:FireServer("First")
				task.wait(8)
				if not IsActive or not FarmEnabled or TrialExpired or FarmSessionId ~= myId then break end

				if IsTargetInFrontFree() then
					abilityRemote:FireServer("Second")
				end
				task.wait(1.5)
				if not IsActive or not FarmEnabled or TrialExpired or FarmSessionId ~= myId then break end

				if IsTargetInFrontFree() then
					pcall(function()
						abilityRemote:FireServer("Fourth")
					end)
				end
				task.wait(1.5)
				if not IsActive or not FarmEnabled or TrialExpired or FarmSessionId ~= myId then break end

				if IsTargetInFrontFree() then
					abilityRemote:FireServer("Third")
				end
				task.wait(15)
			else
				task.wait(0.25)
			end
		else
			task.wait(0.5)
		end
	end

	if FarmSessionId == myId and not FarmEnabled then
		ReleaseCharacterAnchor()
	end
end

TrackConnection(AltButton.MouseButton1Click:Connect(function()
	if TrialExpired then
		ShowNotification("Free trial expired. Game Pass required.", 5)
		return
	end

	AltEnabled = not AltEnabled
	AltSessionId += 1
	AltButton.Text = AltEnabled and "STOP ALT ACCOUNT" or "START ALT ACCOUNT"

	if AltEnabled then
		ShowNotification("Alt Account mode enabled.", 2.5)
		local myId = AltSessionId
		task.spawn(function()
			RunAltLoop(myId)
		end)
	else
		ShowNotification("Alt Account mode stopped.", 2.5)
	end
end))

TrackConnection(FarmButton.MouseButton1Click:Connect(function()
	if TrialExpired then
		ShowNotification("Free trial expired. Game Pass required.", 5)
		return
	end

	FarmEnabled = not FarmEnabled
	FarmSessionId += 1
	FarmButton.Text = FarmEnabled and "STOP FARMING" or "START FARMING"

	if FarmEnabled then
		ShowNotification("Farming loop started.", 2.5)
		local myId = FarmSessionId
		task.spawn(function()
			RunFarmPositionLoop(myId)
		end)
		task.spawn(function()
			RunFarmComboLoop(myId)
		end)
	else
		ReleaseCharacterAnchor()
		ShowNotification("Farming loop stopped.", 2.5)
	end
end))

task.spawn(function()
	local leaderstats = LocalPlayer:WaitForChild("leaderstats", 10)
	if not leaderstats or not IsActive then
		return
	end
	local killsStat = leaderstats:WaitForChild("Kills", 10)
	if not killsStat or not IsActive then
		return
	end

	local lastKills = killsStat.Value
	TrackConnection(killsStat.Changed:Connect(function(newValue)
		if not IsActive then
			return
		end
		if typeof(newValue) == "number" and typeof(lastKills) == "number" then
			if FarmEnabled and newValue > lastKills then
				KillsDuringFarm += (newValue - lastKills)
				KillLabel.Text = "KILLS WHILE FARMING: " .. tostring(KillsDuringFarm)
			end
			lastKills = newValue
		end
	end))
end)

TrackConnection(ScreenGuiRoot.Destroying:Connect(function()
	if IsActive then
		CleanupAll()
	end
end))

local function HandleTrialEndCheck()
	local ownsNow, checkOkNow = CheckGamePassWithRetry(3, 3)
	if checkOkNow and ownsNow then
		ShowNotification("Game Pass verified. Loading paid script...", 5)
		task.wait(5)
		if IsActive and TimerRunning then
			CleanupAll()
			LoadPaidScriptOnce()
		end
		return true
	elseif checkOkNow and not ownsNow then
		TrialExpired = true
		StopAllModes("Free trial expired. Game Pass link copied if supported.")
		pcall(function()
			if typeof(setclipboard) == "function" then
				setclipboard(GAMEPASS_URL)
			end
		end)
		return true
	else
		ShowNotification("Trial ended, but Game Pass check failed after retries.", 6)
		return false
	end
end

task.spawn(function()
	local ownsPass, checkOk = CheckGamePassWithRetry(2, 2)
	if checkOk and ownsPass then
		ShowNotification("Game Pass verified. Loading paid script...", 5)
		task.wait(5)
		if IsActive and TimerRunning then
			CleanupAll()
			LoadPaidScriptOnce()
		end
		return
	elseif not checkOk then
		ShowNotification("Could not verify Game Pass (connection error). Trial continues.", 5)
	end

	if TimeLeft <= 0 then
		HandleTrialEndCheck()
		return
	end

	ShowNotification("Free trial active (" .. FormatTime(TimeLeft) .. ").", 4)

	while IsActive and TimerRunning and TimeLeft > 0 and ScreenGuiRoot.Parent do
		task.wait(1)
		if not IsActive or not TimerRunning or not ScreenGuiRoot.Parent then
			break
		end

		TimeLeft -= 1
		SecondsSinceLastSave += 1
		FlushTrialTime(TimeLeft <= 0)

		if TimerLabel and TimerLabel.Parent then
			TimerLabel.Text = "Trial Remaining: " .. FormatTime(TimeLeft)
		end

		if TimeLeft <= 0 then
			if HandleTrialEndCheck() then
				break
			end
			task.wait(10)
		end
	end
end)

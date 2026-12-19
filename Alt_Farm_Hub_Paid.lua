if typeof(_G.AltFarmHubCleanup) == "function" then
	pcall(_G.AltFarmHubCleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
		warn("[AltFarmHub Paid] " .. tostring(label) .. " failed: " .. tostring(err))
	end
end

RunRemoteLoader("https://gist.githubusercontent.com/Galaxy-BloxYT/51e0ae93db3a64caf96b32240fd3dc1f/raw/7c3e62481763ae113e2a8404c847be50374c5289/**NEW**%2520kill%2520streak%2520counter", "Kill streak loader")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local SKY_HEIGHT = 10000
local PLATFORM_SIZE = 1000

local AltCFrame = CFrame.new(0, SKY_HEIGHT + 3.5, 0)
local DashReferenceCFrame = CFrame.new(-526.9, 171.3, -43.5, 0.8, 0, -0.5, 0, 1, 0, 0.5, 0, 0.8)

local IsActive = true
local AltSessionId = 0
local FarmSessionId = 0
local ConnectionsList = {}

local function TrackConnection(conn)
	if conn then
		table.insert(ConnectionsList, conn)
	end
	return conn
end

local AltEnabled = false
local FarmEnabled = false
local ComboStep = 1
local ComboBusy = false
local KillsDuringFarm = 0

local function CleanupAll()
	IsActive = false
	AltEnabled = false
	FarmEnabled = false
	ComboBusy = false
	AltSessionId += 1
	FarmSessionId += 1

	for _, conn in ipairs(ConnectionsList) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(ConnectionsList)

	local oldPaidGui = PlayerGui:FindFirstChild("AltFarmHub_Paid_UI")
	if oldPaidGui then
		oldPaidGui:Destroy()
	end

	local oldNotifyGui = PlayerGui:FindFirstChild("AltFarmHub_Notify_UI")
	if oldNotifyGui then
		oldNotifyGui:Destroy()
	end
end

_G.AltFarmHubCleanup = CleanupAll

local function EnsureSkyPlatform()
	local existing = Workspace:FindFirstChild("AltFarm_SkyPlatform")
	if existing and existing:IsA("BasePart") then
		return existing
	end

	local part = Instance.new("Part")
	part.Name = "AltFarm_SkyPlatform"
	part.Size = Vector3.new(PLATFORM_SIZE, 1, PLATFORM_SIZE)
	part.Position = Vector3.new(0, SKY_HEIGHT, 0)
	part.Anchored = true
	part.Transparency = 0.5
	part.Color = Color3.fromRGB(145, 70, 255)
	part.Material = Enum.Material.Plastic
	part.Parent = Workspace
	return part
end

EnsureSkyPlatform()

local ScreenGuiRoot = Instance.new("ScreenGui")
ScreenGuiRoot.Name = "AltFarmHub_Paid_UI"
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

	local holdTime = durationSeconds or 3.5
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
	stroke.Color = Color3.fromRGB(160, 90, 255)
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
	label.TextColor3 = Color3.fromRGB(242, 234, 255)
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

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.Size = UDim2.new(0, 340, 0, 285)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 13, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGuiRoot

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(150, 75, 255)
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
TitleLabel.TextColor3 = Color3.fromRGB(200, 150, 255)
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 15
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Text = "ALT + FARM HUB • PAID"
TitleLabel.Parent = HeaderBar

local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "MinimizeButton"
MinimizeButton.Size = UDim2.new(0, 30, 0, 30)
MinimizeButton.Position = UDim2.new(1, -37, 0.5, -15)
MinimizeButton.BackgroundColor3 = Color3.fromRGB(48, 30, 80)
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
	stroke.Color = Color3.fromRGB(190, 135, 255)
	stroke.Thickness = 1
	stroke.Parent = btn

	return btn
end

local AltButton = CreateActionButton("START ALT ACCOUNT", 4, Color3.fromRGB(92, 38, 175))
local FarmButton = CreateActionButton("START FARMING", 56, Color3.fromRGB(122, 46, 215))

local KillLabel = Instance.new("TextLabel")
KillLabel.Size = UDim2.new(1, 0, 0, 30)
KillLabel.Position = UDim2.new(0, 0, 0, 114)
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

local EventsFolder = ReplicatedStorage:WaitForChild("Events")
local DashRemote = EventsFolder:WaitForChild("Dash")
local AbilityRemote = EventsFolder:WaitForChild("Ability")
local ChangeCharacterRemote = EventsFolder:FindFirstChild("ChangeCharacter")

local function IsTargetInFront()
	if not FarmEnabled then
		return false
	end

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

local function TryChangeUntilAlive(myId)
	while IsActive and FarmEnabled and FarmSessionId == myId do
		local char = LocalPlayer.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			return true
		end

		if ChangeCharacterRemote then
			pcall(function()
				ChangeCharacterRemote:FireServer("KJ")
			end)
		end
		task.wait(2)
	end
	return false
end

local function ExecuteComboStep(myId)
	if ComboBusy or not IsActive or not FarmEnabled or FarmSessionId ~= myId then
		return
	end

	ComboBusy = true
	local okExec = pcall(function()
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not hrp or not humanoid or humanoid.Health <= 0 then
			return
		end

		local charEvents = char:FindFirstChild("Events") or char:WaitForChild("Events", 5)
		local spaceRemote = charEvents and charEvents:FindFirstChild("Space")

		if spaceRemote then
			spaceRemote:FireServer(true)
		end

		if ComboStep == 1 then
			if IsTargetInFront() then
				task.wait(0.3)
				if IsActive and FarmEnabled and FarmSessionId == myId and IsTargetInFront() then
					ComboStep = 2
				end
			end
		elseif ComboStep == 2 then
			if not IsTargetInFront() then
				return
			end
			DashRemote:FireServer("Front", DashReferenceCFrame)
			AbilityRemote:FireServer("Second")
			task.wait(0.8)
			if IsActive and FarmEnabled and FarmSessionId == myId and IsTargetInFront() then
				ComboStep = 3
			end
		elseif ComboStep == 3 then
			if not IsTargetInFront() then
				return
			end
			AbilityRemote:FireServer("Fourth")
			task.wait(0.8)
			if IsActive and FarmEnabled and FarmSessionId == myId and IsTargetInFront() then
				ComboStep = 4
			end
		elseif ComboStep == 4 then
			if not IsTargetInFront() then
				return
			end
			DashRemote:FireServer("Front", DashReferenceCFrame)
			task.wait(0.6)
			if not IsActive or not FarmEnabled or FarmSessionId ~= myId then
				return
			end
			AbilityRemote:FireServer("Second")
			task.wait(0.8)
			if IsActive and FarmEnabled and FarmSessionId == myId and IsTargetInFront() then
				ComboStep = 5
			end
		elseif ComboStep == 5 then
			if not IsTargetInFront() then
				return
			end
			AbilityRemote:FireServer("Third")
			task.wait(5)
			if IsActive and FarmEnabled and FarmSessionId == myId then
				ComboStep = 1
			end
		else
			ComboStep = 1
		end
	end)

	if not okExec then
		ComboStep = 1
	end
	ComboBusy = false
end

local function RunFarmLoop(myId)
	local lastFireTick = 0

	while IsActive and FarmEnabled and FarmSessionId == myId do
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")

		if not hrp or not hrp:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			TryChangeUntilAlive(myId)
			task.wait(0.5)
		else
			local targetPos = AltCFrame.Position + AltCFrame.LookVector * 3
			hrp.CFrame = CFrame.lookAt(targetPos, AltCFrame.Position)

			if not ComboBusy and (tick() - lastFireTick) >= 25 then
				if IsTargetInFront() then
					lastFireTick = tick()
					task.spawn(function()
						ExecuteComboStep(myId)
					end)
				end
			end

			RunService.Heartbeat:Wait()
		end
	end
end

local function RunAltLoop(myId)
	while IsActive and AltEnabled and AltSessionId == myId do
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.CFrame = AltCFrame
		end
		RunService.Heartbeat:Wait()
	end
end

TrackConnection(AltButton.MouseButton1Click:Connect(function()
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
	FarmEnabled = not FarmEnabled
	FarmSessionId += 1
	FarmButton.Text = FarmEnabled and "STOP FARMING" or "START FARMING"

	if FarmEnabled then
		ComboStep = 1
		ComboBusy = false
		ShowNotification("Sky farming loop started.", 2.5)
		local myId = FarmSessionId
		task.spawn(function()
			RunFarmLoop(myId)
		end)
	else
		ComboBusy = false
		ShowNotification("Sky farming loop stopped.", 2.5)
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

ShowNotification("Paid Sky Hub loaded.", 3)

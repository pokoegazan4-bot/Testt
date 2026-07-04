--// Touch Fling Script for Roblox Executor
--// Просто перетащите объект и отпустите, чтобы бросить его

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

--// ============= НАСТРОЙКИ =============
local FLING_POWER = 5000 -- сила броска
local MASS_SCALE = 1 -- учёт массы объекта
local MAX_VELOCITY = 500 -- ограничение скорости
local USE_TOUCH = true -- использовать касания (мобильные)
local USE_MOUSE = true -- использовать мышь (ПК)
--// =====================================

--// Переменные
local target = nil
local bodyVelocity = nil
local bodyGyro = nil
local startPos = nil
local startTime = nil
local isDragging = false
local connections = {}

--// Функция очистки
local function cleanup()
	if bodyVelocity then
		bodyVelocity:Destroy()
		bodyVelocity = nil
	end
	if bodyGyro then
		bodyGyro:Destroy()
		bodyGyro = nil
	end
	if target then
		if target:FindFirstChild("FlingHighlight") then
			target.FlingHighlight:Destroy()
		end
	end
	for _, conn in pairs(connections) do
		conn:Disconnect()
	end
	connections = {}
	target = nil
	startPos = nil
	startTime = nil
	isDragging = false
end

--// Функция подхвата объекта
local function grabObject(obj, position)
	if not obj:IsA("BasePart") then return end
	-- Не трогаем закреплённые объекты
	if obj.Anchored then return end
	
	cleanup()
	target = obj
	startPos = position
	startTime = tick()
	isDragging = true
	
	-- Визуальная подсветка
	local highlight = Instance.new("Highlight")
	highlight.Name = "FlingHighlight"
	highlight.FillColor = Color3.fromRGB(255, 100, 100)
	highlight.FillTransparency = 0.5
	highlight.OutlineColor = Color3.fromRGB(255, 50, 50)
	highlight.OutlineTransparency = 0
	highlight.Parent = target
	
	-- Физика удержания
	bodyVelocity = Instance.new("BodyVelocity")
	bodyVelocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	bodyVelocity.Velocity = Vector3.new(0, 0, 0)
	bodyVelocity.P = 10000
	bodyVelocity.Parent = target
	
	bodyGyro = Instance.new("BodyGyro")
	bodyGyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
	bodyGyro.CFrame = target.CFrame
	bodyGyro.P = 10000
	bodyGyro.Parent = target
end

--// Функция броска
local function flingObject(endPos)
	if not target or not isDragging then return end
	
	local endTime = tick()
	local deltaTime = math.max(endTime - startTime, 0.01)
	local deltaPos = endPos - startPos
	
	-- Расчёт скорости по движению мыши/пальца
	local velocity = (deltaPos / deltaTime)
	local magnitude = velocity.Magnitude
	
	if magnitude > MAX_VELOCITY then
		velocity = velocity.Unit * MAX_VELOCITY
	end
	
	-- Применяем силу броска
	local flingForce = velocity * FLING_POWER * MASS_SCALE
	local mass = target:GetMass()
	flingForce = flingForce / mass
	
	-- Убираем старые BodyMovers
	if bodyVelocity then bodyVelocity:Destroy() end
	if bodyGyro then bodyGyro:Destroy() end
	
	-- Создаём толчок
	local bodyThrust = Instance.new("BodyThrust")
	bodyThrust.Force = flingForce
	bodyThrust.Location = target.Position
	bodyThrust.Parent = target
	
	-- Автоматическое удаление через 0.2 секунды
	task.delay(0.2, function()
		if bodyThrust then
			bodyThrust:Destroy()
		end
	end)
	
	cleanup()
end

--// Обработчики мыши
if USE_MOUSE then
	-- Кнопка нажата
	connections[#connections+1] = Mouse.Button1Down:Connect(function()
		local hit = Mouse.Target
		if hit and hit:IsA("BasePart") and not hit.Anchored then
			grabObject(hit, Mouse.Hit.Position)
		end
	end)
	
	-- Движение мыши
	connections[#connections+1] = Mouse.Move:Connect(function()
		if isDragging and target and bodyVelocity and bodyGyro then
			local mousePos = Mouse.Hit.Position
			bodyVelocity.Velocity = (mousePos - target.Position) * 30
			bodyGyro.CFrame = CFrame.new(target.Position, mousePos)
		end
	end)
	
	-- Кнопка отпущена
	connections[#connections+1] = Mouse.Button1Up:Connect(function()
		if isDragging then
			flingObject(Mouse.Hit.Position)
		end
	end)
end

--// Обработчики касаний (мобильные)
if USE_TOUCH then
	connections[#connections+1] = UserInputService.TouchStarted:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		
		local touchPos = input.Position
		local ray = workspace.CurrentCamera:ScreenPointToRay(touchPos.X, touchPos.Y)
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Blacklist
		rayParams.FilterDescendantsInstances = {LocalPlayer.Character or game}
		
		local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, rayParams)
		if result and result.Instance:IsA("BasePart") and not result.Instance.Anchored then
			grabObject(result.Instance, result.Position)
		end
	end)
	
	connections[#connections+1] = UserInputService.TouchMoved:Connect(function(input, gameProcessed)
		if isDragging and target and bodyVelocity and bodyGyro then
			local touchPos = input.Position
			local ray = workspace.CurrentCamera:ScreenPointToRay(touchPos.X, touchPos.Y)
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Blacklist
			rayParams.FilterDescendantsInstances = {target}
			
			local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, rayParams)
			local worldPos = result and result.Position or (ray.Origin + ray.Direction * 20)
			
			bodyVelocity.Velocity = (worldPos - target.Position) * 30
			bodyGyro.CFrame = CFrame.new(target.Position, worldPos)
		end
	end)
	
	connections[#connections+1] = UserInputService.TouchEnded:Connect(function(input, gameProcessed)
		if isDragging then
			local touchPos = input.Position
			local ray = workspace.CurrentCamera:ScreenPointToRay(touchPos.X, touchPos.Y)
			flingObject(ray.Origin + ray.Direction * 20)
		end
	end)
end

--// Очистка при смерти/перезагрузке
connections[#connections+1] = LocalPlayer.CharacterAdded:Connect(function()
	cleanup()
end)

print("[Touch Fling] Загружен! Хватай объекты и бросай их!")

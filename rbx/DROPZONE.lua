

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local localPlayer = Players.LocalPlayer
local camera = Workspace.CurrentCamera

-- remember the game's own cursor state so uninject can hand it back
local originalMouseBehavior = UserInputService.MouseBehavior
local originalMouseIcon = UserInputService.MouseIconEnabled
local function restoreMouse()
	pcall(function()
		UserInputService.MouseBehavior = originalMouseBehavior
		UserInputService.MouseIconEnabled = originalMouseIcon
	end)
end

local vehiclesFolder = Workspace:WaitForChild("Vehicles")
local liveFolder = Workspace:WaitForChild("Live")

-- ESP
local playerEspColor = Color3.fromRGB(0, 255, 100)
local aiEspColor = Color3.fromRGB(255, 60, 60)
local vehicleEspColor = Color3.fromRGB(0, 200, 255)
local outlineColor = Color3.fromRGB(0, 0, 0)
local espMaxDistance = 3000

-- Aimbot
local fovRadius = 35
local smoothness = 4
local deadzoneEnabled = true
local deadzonePixels = 2.5
local recoilDampenEnabled = true
local recoilDampenFactor = 1
local wallcheckEnabled = false
local maxAimDistance = 2600
local aimPartName = "Head"
local aimHoldKey = Enum.UserInputType.MouseButton2
local fireKey = Enum.UserInputType.MouseButton1

-- Prediction
local predictionEnabled = true
local predictionMinSpeed = 0.77
local predictionScale = 0.1
local predictionMaxOffset = 5
local bulletSpeed = 900      -- studs/second. 0 = old fixed-scale prediction, no drop
local bulletDrop = 6          -- studs/second^2 of bullet gravity (0 = no drop comp)
local farAimEnabled = true    -- aim torso instead of head when far away (bigger hitbox)
local farAimDistance = 450
local mouseRemX, mouseRemY = 0, 0
local frameDt = 1 / 60
local lockKeepMultiplier = 1.5 -- a locked target is kept until it leaves fovRadius * this

-- Triggerbot
local triggerEnabled = true
local triggerRequireAim = true   -- only fire while the aim key is held
local triggerDelayMs = 0         -- how long a target must stay visible before firing
local triggerCooldownMs = 30     -- minimum time between shots
local triggerMaxDistance = 2000
local triggerTolerancePx = 4      -- also fire if the target is within this many px of the crosshair
local triggerSeeThrough = 0.75     -- parts at least this transparent don't block the view
local triggerPlayers = true
local triggerAI = true
local triggerFirstSeen = nil
local triggerLastShot = 0
local triggerErrorReported = false
local triggerDebug = false
local triggerDebugLast = 0

-- Visuals
local showFovCircle = false
local showDeadzoneCircle = false
local showTargetLine = true

-- Config / state
local configFolder = "RayfieldAimESPConfigs"
local activeConfigName = "default"
local memoryConfigs = {}

local isScriptUnloaded = false
local activeConnections = {}
local isAiming = false
local isFiring = false
local lockedTarget = nil
local trackedTargets = {}
local aimErrorReported = false

-- Rayfield Gen2 elements return handles: handle:Set(value, true) moves the UI without
-- firing the callback. Config loading uses this so sliders/toggles visibly follow.
local ui = {}
local uiValue = {
	fovRadius = function() return fovRadius end,
	smoothness = function() return smoothness end,
	deadzoneEnabled = function() return deadzoneEnabled end,
	deadzonePixels = function() return deadzonePixels end,
	recoilDampenEnabled = function() return recoilDampenEnabled end,
	recoilDampenFactor = function() return recoilDampenFactor end,
	wallcheckEnabled = function() return wallcheckEnabled end,
	predictionEnabled = function() return predictionEnabled end,
	predictionScale = function() return predictionScale end,
	predictionMaxOffset = function() return predictionMaxOffset end,
	predictionMinSpeed = function() return predictionMinSpeed end,
	maxAimDistance = function() return maxAimDistance end,
	farAimEnabled = function() return farAimEnabled end,
	farAimDistance = function() return farAimDistance end,
	bulletSpeed = function() return bulletSpeed end,
	bulletDrop = function() return bulletDrop end,
	showFovCircle = function() return showFovCircle end,
	showDeadzoneCircle = function() return showDeadzoneCircle end,
	showTargetLine = function() return showTargetLine end,
	espMaxDistance = function() return espMaxDistance end,
	playerEspColor = function() return playerEspColor end,
	aiEspColor = function() return aiEspColor end,
	vehicleEspColor = function() return vehicleEspColor end,
	triggerEnabled = function() return triggerEnabled end,
	triggerRequireAim = function() return triggerRequireAim end,
	triggerDelayMs = function() return triggerDelayMs end,
	triggerCooldownMs = function() return triggerCooldownMs end,
	triggerMaxDistance = function() return triggerMaxDistance end,
	triggerTolerancePx = function() return triggerTolerancePx end,
	triggerSeeThrough = function() return triggerSeeThrough end,
	triggerPlayers = function() return triggerPlayers end,
	triggerAI = function() return triggerAI end,
}
local nameToKey = {
	["FOV Radius"] = "fovRadius",
	["Smoothness (use 3 or higher)"] = "smoothness",
	["Deadzone Enabled"] = "deadzoneEnabled",
	["Deadzone"] = "deadzonePixels",
	["Firing Recoil Dampen"] = "recoilDampenEnabled",
	["Recoil Dampen"] = "recoilDampenFactor",
	["Wallcheck"] = "wallcheckEnabled",
	["Velocity Prediction"] = "predictionEnabled",
	["Prediction Scale"] = "predictionScale",
	["Max Prediction Offset"] = "predictionMaxOffset",
	["Prediction Min Speed"] = "predictionMinSpeed",
	["Max Aim Distance"] = "maxAimDistance",
	["Aim Torso When Far"] = "farAimEnabled",
	["Far Distance"] = "farAimDistance",
	["Bullet Speed (0 = old prediction)"] = "bulletSpeed",
	["Bullet Drop"] = "bulletDrop",
	["Show FOV Circle"] = "showFovCircle",
	["Show Deadzone Circle"] = "showDeadzoneCircle",
	["Show Target Snap Line"] = "showTargetLine",
	["Max ESP Distance"] = "espMaxDistance",
	["Player ESP Color"] = "playerEspColor",
	["AI ESP Color"] = "aiEspColor",
	["Vehicle ESP Color"] = "vehicleEspColor",
	["Triggerbot"] = "triggerEnabled",
	["Only While Aim Key Held"] = "triggerRequireAim",
	["Trigger Delay"] = "triggerDelayMs",
	["Trigger Cooldown"] = "triggerCooldownMs",
	["Trigger Max Distance"] = "triggerMaxDistance",
	["Trigger Tolerance"] = "triggerTolerancePx",
	["See-Through Transparency"] = "triggerSeeThrough",
	["Trigger On Players"] = "triggerPlayers",
	["Trigger On AI"] = "triggerAI",
}

local function syncUi()
	for key, handle in pairs(ui) do
		local getter = uiValue[key]
		if getter and handle then
			local value = getter()
			local ok = pcall(function() handle:Set(value, true) end)
			if not ok then pcall(function() handle.Set(value, true) end) end
		end
	end
end

-- wraps a tab so every slider/toggle/color picker handle gets remembered by config key
local function hookTab(tab)
	for _, method in ipairs({ "CreateSlider", "CreateToggle", "CreateColorPicker" }) do
		pcall(function()
			local original = tab[method]
			if type(original) == "function" then
				tab[method] = function(self, props, ...)
					local handle = original(self, props, ...)
					local key = type(props) == "table" and nameToKey[props.name]
					if key and handle then ui[key] = handle end
					return handle
				end
			end
		end)
	end
	return tab
end

local function trackConnection(conn)
	if conn then table.insert(activeConnections, conn) end
	return conn
end

local function notifyStatus(title, content)
	print("[Aimbot] " .. tostring(title) .. ": " .. tostring(content))
	if isScriptUnloaded then return end
	pcall(function()
		Rayfield:Notify({ title = title, content = content, duration = 4 })
	end)
end

local fovDrawing = Drawing.new("Circle")
fovDrawing.Thickness = 1.5
fovDrawing.NumSides = 64
fovDrawing.Filled = false
fovDrawing.Color = Color3.fromRGB(255, 255, 255)
fovDrawing.Transparency = 1
fovDrawing.Visible = true

local deadzoneDrawing = Drawing.new("Circle")
deadzoneDrawing.Thickness = 1
deadzoneDrawing.NumSides = 48
deadzoneDrawing.Filled = false
deadzoneDrawing.Color = Color3.fromRGB(255, 180, 0)
deadzoneDrawing.Transparency = 0.85
deadzoneDrawing.Visible = false

local targetLineDrawing = Drawing.new("Line")
targetLineDrawing.Thickness = 1.5
targetLineDrawing.Color = Color3.fromRGB(255, 255, 0)
targetLineDrawing.Transparency = 0.9
targetLineDrawing.Visible = false

local function safeRemoveDrawing(d)
	if d then
		pcall(function()
			d.Visible = false
			d:Remove()
		end)
	end
end

local function getCategoryColor(category, isPlayer)
	if category == "Live" then
		return isPlayer and playerEspColor or aiEspColor
	end
	return vehicleEspColor
end

local function refreshAllEspColors()
	for target, entry in pairs(trackedTargets) do
		if target and target.Parent then
			local col = getCategoryColor(entry.category, entry.isPlayer)
			entry.infoText.Color = col
			if not (isAiming and lockedTarget == target) then
				entry.box.Color = col
			end
		end
	end
end

----------------------------------------------------------------
-- Wallcheck
----------------------------------------------------------------
local function isTargetVisible(target, aimPart, targetPos)
	if not wallcheckEnabled then return true end
	if not aimPart or not aimPart.Parent then return false end

	local origin = camera.CFrame.Position
	local goal = targetPos or aimPart.Position
	local delta = goal - origin
	if delta.Magnitude <= 0.01 then return true end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter = {}
	if localPlayer.Character then table.insert(filter, localPlayer.Character) end
	table.insert(filter, vehiclesFolder)
	params.FilterDescendantsInstances = filter
	params.IgnoreWater = true

	local hit = Workspace:Raycast(origin, delta, params)
	if not hit then return true end
	if target:IsA("Model") and hit.Instance:IsDescendantOf(target) then return true end
	if hit.Instance == aimPart then return true end
	return false
end

----------------------------------------------------------------
-- Config
----------------------------------------------------------------
local function colorToRgbTable(c)
	return { r = math.floor(c.R * 255 + 0.5), g = math.floor(c.G * 255 + 0.5), b = math.floor(c.B * 255 + 0.5) }
end

local function rgbTableToColor(t, fallback)
	if type(t) ~= "table" then return fallback end
	return Color3.fromRGB(
		math.clamp(tonumber(t.r) or 255, 0, 255),
		math.clamp(tonumber(t.g) or 255, 0, 255),
		math.clamp(tonumber(t.b) or 255, 0, 255)
	)
end

local function serializeConfig()
	return HttpService:JSONEncode({
		fovRadius = fovRadius, smoothness = smoothness,
		deadzoneEnabled = deadzoneEnabled, deadzonePixels = deadzonePixels,
		recoilDampenEnabled = recoilDampenEnabled, recoilDampenFactor = recoilDampenFactor,
		wallcheckEnabled = wallcheckEnabled,
		showFovCircle = showFovCircle, showDeadzoneCircle = showDeadzoneCircle, showTargetLine = showTargetLine,
		predictionEnabled = predictionEnabled, predictionMinSpeed = predictionMinSpeed,
		predictionScale = predictionScale, predictionMaxOffset = predictionMaxOffset,
		maxAimDistance = maxAimDistance, espMaxDistance = espMaxDistance,
		bulletSpeed = bulletSpeed, bulletDrop = bulletDrop,
		farAimEnabled = farAimEnabled, farAimDistance = farAimDistance,
		triggerEnabled = triggerEnabled, triggerRequireAim = triggerRequireAim,
		triggerDelayMs = triggerDelayMs, triggerCooldownMs = triggerCooldownMs,
		triggerMaxDistance = triggerMaxDistance, triggerTolerancePx = triggerTolerancePx,
		triggerSeeThrough = triggerSeeThrough, triggerPlayers = triggerPlayers, triggerAI = triggerAI,
		playerEspColor = colorToRgbTable(playerEspColor),
		aiEspColor = colorToRgbTable(aiEspColor),
		vehicleEspColor = colorToRgbTable(vehicleEspColor),
	})
end

local function hasFileApi()
	return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

local function sanitizeConfigName(name)
	local s = tostring(name or "default"):gsub("[^%w_%-]", "")
	if s == "" or s == "__autoload" then return "default" end -- "__autoload" is reserved
	return s
end

local function getConfigFilePath(name)
	return configFolder .. "/" .. sanitizeConfigName(name) .. ".json"
end

local function saveConfig(name)
	local safe = sanitizeConfigName(name)
	local encoded = serializeConfig()
	if hasFileApi() then
		if type(makefolder) == "function" and (type(isfolder) ~= "function" or not isfolder(configFolder)) then
			pcall(makefolder, configFolder)
		end
		if pcall(writefile, getConfigFilePath(safe), encoded) then
			memoryConfigs[safe] = encoded
			return true, "Saved config '" .. safe .. "' to file."
		end
	end
	memoryConfigs[safe] = encoded
	return true, "Saved config '" .. safe .. "' in memory."
end

local function applyConfigData(cfg)
	if type(cfg) ~= "table" then return end
	local function num(k, set) if type(cfg[k]) == "number" then set(cfg[k]) end end
	local function bool(k, set) if type(cfg[k]) == "boolean" then set(cfg[k]) end end
	num("fovRadius", function(v) fovRadius = v end)
	num("smoothness", function(v) smoothness = math.max(3, v) end)
	bool("deadzoneEnabled", function(v) deadzoneEnabled = v end)
	num("deadzonePixels", function(v) deadzonePixels = v end)
	bool("recoilDampenEnabled", function(v) recoilDampenEnabled = v end)
	num("recoilDampenFactor", function(v) recoilDampenFactor = v end)
	bool("wallcheckEnabled", function(v) wallcheckEnabled = v end)
	bool("showFovCircle", function(v) showFovCircle = v end)
	bool("showDeadzoneCircle", function(v) showDeadzoneCircle = v end)
	bool("showTargetLine", function(v) showTargetLine = v end)
	bool("predictionEnabled", function(v) predictionEnabled = v end)
	num("predictionMinSpeed", function(v) predictionMinSpeed = v end)
	num("predictionScale", function(v) predictionScale = v end)
	num("predictionMaxOffset", function(v) predictionMaxOffset = v end)
	num("maxAimDistance", function(v) maxAimDistance = v end)
	num("espMaxDistance", function(v) espMaxDistance = v end)
	num("bulletSpeed", function(v) bulletSpeed = v end)
	num("bulletDrop", function(v) bulletDrop = v end)
	bool("farAimEnabled", function(v) farAimEnabled = v end)
	num("farAimDistance", function(v) farAimDistance = v end)
	bool("triggerEnabled", function(v) triggerEnabled = v end)
	bool("triggerRequireAim", function(v) triggerRequireAim = v end)
	num("triggerDelayMs", function(v) triggerDelayMs = v end)
	num("triggerCooldownMs", function(v) triggerCooldownMs = v end)
	num("triggerMaxDistance", function(v) triggerMaxDistance = v end)
	num("triggerTolerancePx", function(v) triggerTolerancePx = v end)
	num("triggerSeeThrough", function(v) triggerSeeThrough = v end)
	bool("triggerPlayers", function(v) triggerPlayers = v end)
	bool("triggerAI", function(v) triggerAI = v end)
	playerEspColor = rgbTableToColor(cfg.playerEspColor, playerEspColor)
	aiEspColor = rgbTableToColor(cfg.aiEspColor, aiEspColor)
	vehicleEspColor = rgbTableToColor(cfg.vehicleEspColor, vehicleEspColor)
	refreshAllEspColors()
	syncUi()
end

local function loadConfig(name)
	local safe = sanitizeConfigName(name)
	local raw
	if hasFileApi() then
		local path = getConfigFilePath(safe)
		local exists = false
		pcall(function() exists = isfile(path) end)
		if exists then pcall(function() raw = readfile(path) end) end
	end
	raw = raw or memoryConfigs[safe]
	if not raw then return false, "Config '" .. safe .. "' not found." end
	local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok or type(decoded) ~= "table" then return false, "Failed to parse config '" .. safe .. "'." end
	applyConfigData(decoded)
	return true, "Loaded config '" .. safe .. "'."
end

local function deleteConfig(name)
	local safe = sanitizeConfigName(name)
	memoryConfigs[safe] = nil
	if hasFileApi() and type(delfile) == "function" then
		local path = getConfigFilePath(safe)
		pcall(function() if isfile(path) then delfile(path) end end)
	end
	return true, "Deleted config '" .. safe .. "'."
end

local function listSavedConfigs()
	local names, seen = {}, {}
	if hasFileApi() and type(listfiles) == "function" then
		pcall(function()
			if type(isfolder) ~= "function" or isfolder(configFolder) then
				for _, p in ipairs(listfiles(configFolder)) do
					local n = tostring(p):match("([^/\\]+)%.json$")
					if n and n ~= "__autoload" and not seen[n] then seen[n] = true table.insert(names, n) end
				end
			end
		end)
	end
	for k in pairs(memoryConfigs) do
		if not seen[k] then seen[k] = true table.insert(names, k) end
	end
	table.sort(names)
	return names
end

----------------------------------------------------------------
-- Autoload (remembers which config to load on startup, stored beside the configs)
----------------------------------------------------------------
local AUTOLOAD_FILE = configFolder .. "/__autoload.json"
local autoloadEnabled, autoloadName = false, "default"

local function configExists(name)
	local safe = sanitizeConfigName(name)
	if memoryConfigs[safe] then return true end
	local exists = false
	if hasFileApi() then
		pcall(function() exists = isfile(getConfigFilePath(safe)) end)
	end
	return exists
end

local function saveAutoloadSettings()
	if not hasFileApi() then return false end
	if type(makefolder) == "function" and (type(isfolder) ~= "function" or not isfolder(configFolder)) then
		pcall(makefolder, configFolder)
	end
	return (pcall(writefile, AUTOLOAD_FILE, HttpService:JSONEncode({
		enabled = autoloadEnabled,
		name = autoloadName,
	})))
end

local function readAutoloadSettings()
	if not hasFileApi() then return end
	local raw
	pcall(function()
		if isfile(AUTOLOAD_FILE) then raw = readfile(AUTOLOAD_FILE) end
	end)
	if not raw then return end
	local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
	if ok and type(decoded) == "table" then
		autoloadEnabled = decoded.enabled == true
		if type(decoded.name) == "string" then
			autoloadName = sanitizeConfigName(decoded.name)
		end
	end
end

local function runAutoload()
	readAutoloadSettings()
	if not autoloadEnabled then return end
	local ok, msg = loadConfig(autoloadName)
	notifyStatus("Autoload", ok and ("Autoloaded '" .. autoloadName .. "'.") or msg)
end

----------------------------------------------------------------
-- Drawings / targets
----------------------------------------------------------------
local function destroyDrawings(target)
	local e = trackedTargets[target]
	if not e then return end
	if e.healthConn then pcall(function() e.healthConn:Disconnect() end) end
	if e.ancestryConn then pcall(function() e.ancestryConn:Disconnect() end) end
	safeRemoveDrawing(e.boxOutline)
	safeRemoveDrawing(e.box)
	safeRemoveDrawing(e.healthBg)
	safeRemoveDrawing(e.healthFill)
	safeRemoveDrawing(e.infoText)
	trackedTargets[target] = nil
end

local function createDrawing(drawType, props)
	local obj = Drawing.new(drawType)
	for k, v in pairs(props) do obj[k] = v end
	return obj
end

local function setDrawingsVisible(e, state)
	if e.isVisible == state then return end
	e.isVisible = state
	e.boxOutline.Visible = state
	e.box.Visible = state
	e.infoText.Visible = state
	local showHealth = state and (e.hpRatio ~= nil)
	e.healthBg.Visible = showHealth
	e.healthFill.Visible = showHealth
end

local function getTargetRootAndHalfSize(target, category)
	local rootPart, size
	if target:IsA("Model") then
		rootPart = target.PrimaryPart or target:FindFirstChild("HumanoidRootPart") or target:FindFirstChildWhichIsA("BasePart")
		size = category == "Live" and Vector3.new(4, 5.5, 2) or target:GetExtentsSize()
	elseif target:IsA("BasePart") then
		rootPart = target
		size = target.Size
	end
	if not rootPart or not size then return nil, nil end
	return rootPart, Vector3.new(math.min(size.X, 14) / 2, math.min(size.Y, 10) / 2, math.min(size.Z, 14) / 2)
end

local function registerTarget(target, category)
	if isScriptUnloaded then return end
	if not (target:IsA("Model") or target:IsA("BasePart")) then return end
	if localPlayer.Character and target == localPlayer.Character then return end
	if trackedTargets[target] then return end

	local rootPart, halfSize = getTargetRootAndHalfSize(target, category)
	if not rootPart then return end

	local tagPrefix, isPlayer, isAI = "[Vehicle]", false, false
	if category == "Live" then
		if Players:FindFirstChild(target.Name) ~= nil then
			tagPrefix, isPlayer = "[Player]", true
		else
			tagPrefix, isAI = "[AI]", true
		end
	end
	local col = getCategoryColor(category, isPlayer)

	local entry = {
		rootPart = rootPart, halfSize = halfSize, tagPrefix = tagPrefix, targetName = target.Name,
		category = category, isPlayer = isPlayer, isAI = isAI,
		isVisible = false, hpRatio = nil, healthConn = nil, ancestryConn = nil,
		prevPos = nil, velocity = Vector3.zero,
		boxOutline = createDrawing("Square", { Thickness = 0.25, Filled = false, Color = outlineColor, Visible = false }),
		box = createDrawing("Square", { Thickness = 0.75, Filled = false, Color = col, Visible = false }),
		healthBg = createDrawing("Square", { Filled = true, Color = Color3.fromRGB(20, 20, 20), Transparency = 0.7, Visible = false }),
		healthFill = createDrawing("Square", { Filled = true, Color = playerEspColor, Visible = false }),
		infoText = createDrawing("Text", { Size = 6, Center = true, Outline = true, OutlineColor = outlineColor, Color = col, Font = 2, Visible = false }),
	}

	local function updateHealth(hp, maxHp)
		if maxHp and maxHp > 0 then
			local ratio = math.clamp(hp / maxHp, 0, 1)
			entry.hpRatio = ratio
			entry.healthFill.Color = Color3.fromHSV(ratio * 0.33, 1, 1)
		else
			entry.hpRatio = nil
		end
	end

	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if humanoid then
		updateHealth(humanoid.Health, humanoid.MaxHealth)
		entry.healthConn = humanoid.HealthChanged:Connect(function(newHp)
			updateHealth(newHp, humanoid.MaxHealth)
		end)
	else
		local healthObj = target:FindFirstChild("Health")
		local maxHealthObj = target:FindFirstChild("MaxHealth")
		if healthObj and (healthObj:IsA("NumberValue") or healthObj:IsA("IntValue")) then
			local maxHp = (maxHealthObj and maxHealthObj.Value > 0) and maxHealthObj.Value or 100
			updateHealth(healthObj.Value, maxHp)
			entry.healthConn = healthObj.Changed:Connect(function(newHp) updateHealth(newHp, maxHp) end)
		elseif target:GetAttribute("Health") ~= nil then
			local maxHp = target:GetAttribute("MaxHealth") or 100
			updateHealth(target:GetAttribute("Health"), maxHp)
			entry.healthConn = target:GetAttributeChangedSignal("Health"):Connect(function()
				updateHealth(target:GetAttribute("Health"), maxHp)
			end)
		end
	end

	trackedTargets[target] = entry
	entry.ancestryConn = target.AncestryChanged:Connect(function(_, parent)
		if not parent then destroyDrawings(target) end
	end)
end

local function scanAndWatch(folder, category)
	for _, child in ipairs(folder:GetChildren()) do
		task.spawn(registerTarget, child, category)
	end
	trackConnection(folder.ChildAdded:Connect(function(newChild)
		task.wait(0.1)
		registerTarget(newChild, category)
	end))
end
scanAndWatch(vehiclesFolder, "Vehicles")
scanAndWatch(liveFolder, "Live")

local function getScreenBoundingBox(cf, halfSize)
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local anyOnScreen = false
	local hx, hy, hz = halfSize.X, halfSize.Y, halfSize.Z
	for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
		local sp, onScreen = camera:WorldToViewportPoint(cf * Vector3.new(x * hx, y * hy, z * hz))
		if sp.Z > 0 then
			if onScreen then anyOnScreen = true end
			if sp.X < minX then minX = sp.X end
			if sp.Y < minY then minY = sp.Y end
			if sp.X > maxX then maxX = sp.X end
			if sp.Y > maxY then maxY = sp.Y end
		end
	end end end
	if not anyOnScreen or minX >= maxX or minY >= maxY then return nil end
	return Vector2.new(minX, minY), Vector2.new(maxX - minX, maxY - minY)
end

----------------------------------------------------------------
-- Aim logic (same structure as the working original)
----------------------------------------------------------------
local function getAimPart(target)
	if not target or not target.Parent then return nil end
	if target:IsA("Model") then
		local wanted = aimPartName
		if farAimEnabled then
			local root = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
			if root and (root.Position - camera.CFrame.Position).Magnitude > farAimDistance then
				wanted = "HumanoidRootPart"
			end
		end
		local part = target:FindFirstChild(wanted) or target:FindFirstChild("Head")
			or target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
		if part and part:IsA("BasePart") then return part end
	elseif target:IsA("BasePart") then
		return target
	end
	return nil
end

local function isValidAimTarget(target)
	if not target or not target.Parent then return false end
	local e = trackedTargets[target]
	if not e or e.category ~= "Live" then return false end
	if e.hpRatio ~= nil and e.hpRatio <= 0 then return false end
	if not getAimPart(target) then return false end
	if e.isPlayer and target == localPlayer.Character then return false end
	return true
end

local function getScreenDist(sp)
	local vp = camera.ViewportSize
	return (Vector2.new(sp.X, sp.Y) - Vector2.new(vp.X / 2, vp.Y / 2)).Magnitude
end

local function updateVelocity(e, pos, dt)
	if not e.prevPos then
		e.prevPos, e.velocity = pos, Vector3.zero
		return
	end
	if dt <= 0 or dt > 0.1 then return end
	local newVel = (pos - e.prevPos) / dt
	local k = 1 - math.exp(-dt * 30)
	e.velocity = e.velocity and e.velocity:Lerp(newVel, k) or newVel
	e.prevPos = pos
end

local function getPredictedPosition(e, part)
	local pos = part.Position
	-- Travel-time mode: lead and drop scale with distance
	if e.category == "Live" and bulletSpeed > 0 then
		local camPos = camera.CFrame.Position
		local dist = (pos - camPos).Magnitude
		local result = pos
		local t = dist / bulletSpeed
		if predictionEnabled then
			local vel = e.velocity or Vector3.zero
			if vel.Magnitude >= predictionMinSpeed then
				-- the target keeps moving while the bullet flies, so flight time depends on where it
				-- will be, not where it is: refine it once (a single pass is enough in practice)
				t = ((pos + vel * t) - camPos).Magnitude / bulletSpeed
				local offset = vel * t
				-- lead cap scales with sqrt(distance / 300) so far shots aren't over-clamped
				local cap = predictionMaxOffset * math.max(1, math.sqrt(dist / 300))
				if offset.Magnitude > cap then
					offset = offset.Unit * cap
				end
				result = result + offset
			end
		end
		return result + Vector3.new(0, 0.5 * bulletDrop * t * t, 0)
	end
	if not predictionEnabled or e.category ~= "Live" then return pos end
	local vel = e.velocity or Vector3.zero
	if vel.Magnitude < predictionMinSpeed then return pos end
	local offset = vel * predictionScale
	if offset.Magnitude > predictionMaxOffset then
		offset = offset.Unit * predictionMaxOffset
	end
	return pos + offset
end

local function isTargetStillValid(target, part)
	if not isValidAimTarget(target) then return false end
	if not part or not part.Parent then return false end
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local refPos = root and root.Position or camera.CFrame.Position
	if (part.Position - refPos).Magnitude > maxAimDistance then return false end
	local sp, onScreen = camera:WorldToViewportPoint(part.Position)
	if sp.Z <= 0 or not onScreen then return false end
	if getScreenDist(sp) > fovRadius * lockKeepMultiplier then return false end
	local e = trackedTargets[target]
	if not isTargetVisible(target, part, e and getPredictedPosition(e, part) or part.Position) then return false end
	return true
end

local function findNewTarget()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local refPos = root and root.Position or camera.CFrame.Position
	local bestTarget, bestPart, bestScore = nil, nil, math.huge
	for target, e in pairs(trackedTargets) do
		if isValidAimTarget(target) then
			local part = getAimPart(target)
			if part and (part.Position - refPos).Magnitude <= maxAimDistance then
				local sp, onScreen = camera:WorldToViewportPoint(part.Position)
				if sp.Z > 0 and onScreen then
					local d = getScreenDist(sp)
					if d <= fovRadius and d < bestScore and isTargetVisible(target, part, getPredictedPosition(e, part)) then
						bestScore, bestTarget, bestPart = d, target, part
					end
				end
			end
		end
	end
	return bestTarget, bestPart
end

trackConnection(UserInputService.InputBegan:Connect(function(input, gp)
	if isScriptUnloaded or gp then return end
	if input.UserInputType == aimHoldKey then
		isAiming = true
		lockedTarget = nil
		mouseRemX, mouseRemY = 0, 0
	elseif input.UserInputType == fireKey then
		isFiring = true
	end
end))

trackConnection(UserInputService.InputEnded:Connect(function(input)
	if isScriptUnloaded then return end
	if input.UserInputType == aimHoldKey then
		isAiming = false
		lockedTarget = nil
	elseif input.UserInputType == fireKey then
		isFiring = false
	end
end))

local function yawPitch(cf)
	local lv = cf.LookVector
	return math.atan2(-lv.X, -lv.Z), math.asin(math.clamp(lv.Y, -1, 1))
end

local function applyAimStep(targetPart, entry)
	if not targetPart or not targetPart.Parent then return end

	local camCF = camera.CFrame
	local camPos = camCF.Position
	local targetPos = getPredictedPosition(entry, targetPart)

	local dir = targetPos - camPos
	if dir.Magnitude < 0.001 then return end

	if deadzoneEnabled and deadzonePixels > 0 then
		local sp = camera:WorldToViewportPoint(targetPos)
		if sp.Z > 0 and getScreenDist(sp) <= deadzonePixels then return end
	end

	local aimCF = CFrame.lookAt(camPos, camPos + dir.Unit)
	local curYaw, curPitch = yawPitch(camCF)
	local aimYaw, aimPitch = yawPitch(aimCF)

	local dYaw = aimYaw - curYaw
	dYaw = math.atan2(math.sin(dYaw), math.cos(dYaw))
	local dPitch = aimPitch - curPitch

	-- frame-rate independent smoothing: same pull per second at any FPS (unchanged at 60 fps)
	local base = math.clamp(1 / math.max(1, smoothness), 0, 1)
	local alpha = 1 - (1 - base) ^ (math.clamp(frameDt, 0.004, 0.05) * 60)
	local pitchScale = (isAiming and isFiring and recoilDampenEnabled) and recoilDampenFactor or 1
	local stepYaw, stepPitch = dYaw * alpha, dPitch * alpha * pitchScale

	local vp = camera.ViewportSize
	local degPerPixelPitch = camera.FieldOfView / vp.Y
	local aspect = vp.X / vp.Y
	local hFovDeg = 2 * math.deg(math.atan(math.tan(math.rad(camera.FieldOfView) / 2) * aspect))
	local degPerPixelYaw = hFovDeg / vp.X

	local dx = -math.deg(stepYaw) / math.max(0.0001, degPerPixelYaw)
	local dy = -math.deg(stepPitch) / math.max(0.0001, degPerPixelPitch)

	-- carry sub-pixel remainders so tiny long-range corrections still add up
	dx = dx + mouseRemX
	dy = dy + mouseRemY
	if math.abs(dx) > 150 then dx = math.sign(dx) * 150 end
	if math.abs(dy) > 150 then dy = math.sign(dy) * 150 end
	local mx = dx >= 0 and math.floor(dx) or math.ceil(dx)
	local my = dy >= 0 and math.floor(dy) or math.ceil(dy)
	mouseRemX, mouseRemY = dx - mx, dy - my

	if mx ~= 0 or my ~= 0 then
		mousemoverel(mx, my)
	end
end

----------------------------------------------------------------
-- UI
----------------------------------------------------------------
local window = Rayfield:CreateWindow({
	name = "Aimbot Settings",
	subtitle = "Rayfield Gen2",
	sidebarLayout = true,
})

local function uninjectScript()
	if isScriptUnloaded then return end
	isScriptUnloaded = true
	isAiming, isFiring, lockedTarget = false, false, nil
	for _, c in ipairs(activeConnections) do pcall(function() c:Disconnect() end) end
	table.clear(activeConnections)
	for target in pairs(trackedTargets) do destroyDrawings(target) end
	safeRemoveDrawing(fovDrawing)
	safeRemoveDrawing(deadzoneDrawing)
	safeRemoveDrawing(targetLineDrawing)

	-- Rayfield Gen2 v1.2.6 uses :Unload(); :Destroy() kept as a fallback for older builds
	local unloaded = false
	if type(Rayfield.Unload) == "function" then
		unloaded = pcall(function() Rayfield:Unload() end)
	end
	if not unloaded and type(Rayfield.Destroy) == "function" then
		pcall(function() Rayfield:Destroy() end)
	end

	-- Force-clear anything Unload() left behind
	pcall(function()
		-- 1. Rayfield Gen2 ScreenGuis (identified by their unique DisplayOrder values)
		local containers = { game:GetService("CoreGui"), (gethui and gethui()) }
		for _, container in ipairs(containers) do
			if container then
				for _, gui in ipairs(container:GetChildren()) do
					if gui:IsA("ScreenGui") and (gui.DisplayOrder == 99999 or gui.DisplayOrder == 100000 or gui.DisplayOrder == 100001) then
						gui:Destroy()
					end
				end
			end
		end
	end)
	-- 2. Leftover Drawing API objects (FOV circles, ESP boxes, lines)
	if cleardrawcache then
		pcall(cleardrawcache)
	end

	-- give the cursor back to the game (re-applied briefly in case the UI lib resets it)
	restoreMouse()
	task.spawn(function()
		for _ = 1, 10 do
			task.wait(0.1)
			restoreMouse()
		end
	end)
end

local mainTab = hookTab(window:CreateTab({ name = "Main", icon = 93364949241311 }))
mainTab:CreateSlider({
	name = "FOV Radius", range = {20, 400}, increment = 1, suffix = "pixels",
	currentValue = fovRadius, callback = function(v) fovRadius = v end,
})
mainTab:CreateSlider({
	name = "Smoothness (use 3 or higher)", range = {3, 20}, increment = 1, suffix = "",
	currentValue = smoothness, callback = function(v) smoothness = v end,
})
mainTab:CreateToggle({
	name = "Deadzone Enabled", currentValue = deadzoneEnabled,
	callback = function(s) deadzoneEnabled = s end,
})
mainTab:CreateSlider({
	name = "Deadzone", range = {0, 15}, increment = 0.5, suffix = "px",
	currentValue = deadzonePixels, callback = function(v) deadzonePixels = v end,
})
mainTab:CreateToggle({
	name = "Firing Recoil Dampen", currentValue = recoilDampenEnabled,
	callback = function(s) recoilDampenEnabled = s end,
})
mainTab:CreateSlider({
	name = "Recoil Dampen", range = {0.1, 1.0}, increment = 0.05, suffix = "x",
	currentValue = recoilDampenFactor, callback = function(v) recoilDampenFactor = v end,
})
mainTab:CreateToggle({
	name = "Wallcheck", currentValue = wallcheckEnabled,
	callback = function(s) wallcheckEnabled = s end,
})

local betaTab = hookTab(window:CreateTab({ name = "Beta", icon = 93364949241311 }))
betaTab:CreateToggle({
	name = "Velocity Prediction", currentValue = predictionEnabled,
	callback = function(s) predictionEnabled = s end,
})
betaTab:CreateSlider({
	name = "Prediction Scale", range = {0.05, 1.0}, increment = 0.05, suffix = "x",
	currentValue = predictionScale, callback = function(v) predictionScale = v end,
})
betaTab:CreateSlider({
	name = "Max Prediction Offset", range = {1, 50}, increment = 1, suffix = "studs",
	currentValue = predictionMaxOffset, callback = function(v) predictionMaxOffset = v end,
})
betaTab:CreateSlider({
	name = "Prediction Min Speed", range = {0.025, 3}, increment = 0.005, suffix = "",
	currentValue = predictionMinSpeed, callback = function(v) predictionMinSpeed = v end,
})

mainTab:CreateSlider({
	name = "Max Aim Distance", range = {100, 3000}, increment = 50, suffix = "studs",
	currentValue = maxAimDistance, callback = function(v) maxAimDistance = v end,
})
mainTab:CreateToggle({
	name = "Aim Torso When Far", currentValue = farAimEnabled,
	callback = function(s) farAimEnabled = s end,
})
mainTab:CreateSlider({
	name = "Far Distance", range = {100, 1500}, increment = 25, suffix = "studs",
	currentValue = farAimDistance, callback = function(v) farAimDistance = v end,
})
betaTab:CreateSlider({
	name = "Bullet Speed (0 = old prediction)", range = {0, 5000}, increment = 50, suffix = "studs/s",
	currentValue = bulletSpeed, callback = function(v) bulletSpeed = v end,
})
betaTab:CreateSlider({
	name = "Bullet Drop", range = {0, 300}, increment = 1, suffix = "studs/s^2",
	currentValue = bulletDrop, callback = function(v) bulletDrop = v end,
})

-- Optional tabs: wrapped so a UI-library quirk can never stop the aim/ESP loop from running
pcall(function()
	local visualsTab = hookTab(window:CreateTab({ name = "Visuals", icon = 93364949241311 }))
	visualsTab:CreateToggle({ name = "Show FOV Circle", currentValue = showFovCircle, callback = function(s) showFovCircle = s end })
	visualsTab:CreateToggle({ name = "Show Deadzone Circle", currentValue = showDeadzoneCircle, callback = function(s) showDeadzoneCircle = s end })
	visualsTab:CreateToggle({ name = "Show Target Snap Line", currentValue = showTargetLine, callback = function(s) showTargetLine = s end })
end)

pcall(function()
	local espTab = hookTab(window:CreateTab({ name = "ESP", icon = 93364949241311 }))
	espTab:CreateSlider({
		name = "Max ESP Distance", range = {100, 10000}, increment = 50, suffix = "studs",
		currentValue = espMaxDistance, callback = function(v) espMaxDistance = v end,
	})
	if type(espTab.CreateColorPicker) == "function" then
		espTab:CreateColorPicker({ name = "Player ESP Color", color = playerEspColor, callback = function(c) playerEspColor = c refreshAllEspColors() end })
		espTab:CreateColorPicker({ name = "AI ESP Color", color = aiEspColor, callback = function(c) aiEspColor = c refreshAllEspColors() end })
		espTab:CreateColorPicker({ name = "Vehicle ESP Color", color = vehicleEspColor, callback = function(c) vehicleEspColor = c refreshAllEspColors() end })
	end
end)

pcall(function()
	local configTab = window:CreateTab({ name = "Config", icon = 93364949241311 })
	if type(configTab.CreateInput) == "function" then
		configTab:CreateInput({
			name = "Config Name", placeholderText = "default", removeTextAfterFocusLost = false,
			callback = function(text) activeConfigName = sanitizeConfigName(text) end,
		})
	end
	configTab:CreateButton({ name = "Save Config", callback = function() local _, m = saveConfig(activeConfigName) notifyStatus("Config", m) end })
	configTab:CreateButton({ name = "Load Config", callback = function() local _, m = loadConfig(activeConfigName) notifyStatus("Config", m) end })
	configTab:CreateButton({ name = "Delete Config", callback = function() local _, m = deleteConfig(activeConfigName) notifyStatus("Config", m) end })
	configTab:CreateButton({
		name = "Set Config Name As Autoload",
		callback = function()
			if not configExists(activeConfigName) then
				notifyStatus("Autoload", "Config '" .. activeConfigName .. "' doesn't exist. Save it first.")
				return
			end
			autoloadEnabled, autoloadName = true, activeConfigName
			if saveAutoloadSettings() then
				notifyStatus("Autoload", "'" .. autoloadName .. "' will load on startup.")
			else
				notifyStatus("Autoload", "Set for this session only (no file access).")
			end
		end,
	})
	configTab:CreateButton({
		name = "Clear Autoload",
		callback = function()
			autoloadEnabled = false
			saveAutoloadSettings()
			notifyStatus("Autoload", "Autoload disabled.")
		end,
	})
	configTab:CreateButton({
		name = "List Saved Configs",
		callback = function()
			local names = listSavedConfigs()
			notifyStatus("Saved Configs", #names > 0 and table.concat(names, ", ") or "No saved configs found.")
		end,
	})
end)

pcall(function()
	local settingsTab = window:CreateTab({ name = "Settings", icon = 93364949241311 })
	settingsTab:CreateButton({ name = "Uninject Script", callback = uninjectScript })
end)

pcall(function()
	local triggerTab = hookTab(window:CreateTab({ name = "Trigger", icon = 93364949241311 }))
	triggerTab:CreateToggle({
		name = "Triggerbot", currentValue = triggerEnabled,
		callback = function(s) triggerEnabled = s end,
	})
	triggerTab:CreateToggle({
		name = "Only While Aim Key Held", currentValue = triggerRequireAim,
		callback = function(s) triggerRequireAim = s end,
	})
	triggerTab:CreateSlider({
		name = "Trigger Delay", range = {0, 300}, increment = 5, suffix = "ms",
		currentValue = triggerDelayMs, callback = function(v) triggerDelayMs = v end,
	})
	triggerTab:CreateSlider({
		name = "Trigger Cooldown", range = {30, 500}, increment = 10, suffix = "ms",
		currentValue = triggerCooldownMs, callback = function(v) triggerCooldownMs = v end,
	})
	triggerTab:CreateSlider({
		name = "Trigger Max Distance", range = {100, 3000}, increment = 50, suffix = "studs",
		currentValue = triggerMaxDistance, callback = function(v) triggerMaxDistance = v end,
	})
	triggerTab:CreateSlider({
		name = "Trigger Tolerance", range = {0, 30}, increment = 1, suffix = "px",
		currentValue = triggerTolerancePx, callback = function(v) triggerTolerancePx = v end,
	})
	triggerTab:CreateSlider({
		name = "See-Through Transparency", range = {0.1, 1}, increment = 0.05, suffix = "",
		currentValue = triggerSeeThrough, callback = function(v) triggerSeeThrough = v end,
	})
	triggerTab:CreateToggle({
		name = "Trigger On Players", currentValue = triggerPlayers,
		callback = function(s) triggerPlayers = s end,
	})
	triggerTab:CreateToggle({
		name = "Trigger On AI", currentValue = triggerAI,
		callback = function(s) triggerAI = s end,
	})
	triggerTab:CreateToggle({
		name = "Trigger Debug (console)", currentValue = triggerDebug,
		callback = function(s) triggerDebug = s end,
	})
end)

-- Autoload: runs after the UI exists so loaded values also move the sliders/toggles
task.delay(0.5, function()
	if not isScriptUnloaded then runAutoload() end
end)

-- Right Shift hides / shows the menu
local menuToggleKey = Enum.KeyCode.RightShift
local menuVisible = true
local function toggleMenu()
	menuVisible = not menuVisible
	local ok = false
	if type(window.ToggleHide) == "function" then
		ok = pcall(function() window:ToggleHide() end)
	end
	if not ok then
		pcall(function()
			if menuVisible then window:Show() else window:Hide() end
		end)
	end
	if not menuVisible then
		-- hand the cursor back to the game while the menu is hidden
		restoreMouse()
		task.delay(0.15, restoreMouse)
	end
end
trackConnection(UserInputService.InputBegan:Connect(function(input)
	if isScriptUnloaded then return end
	if input.KeyCode == menuToggleKey then toggleMenu() end
end))

if type(mousemoverel) ~= "function" then
	-- not fatal: some executors expose it as a callable object, so we still try to call it below
	warn("[Aimbot] type(mousemoverel) is '" .. type(mousemoverel) .. "' - will still attempt to call it")
end

----------------------------------------------------------------
-- Triggerbot
----------------------------------------------------------------
-- Casts a ray and skips the local character plus any see-through part (glass, fences, invisible
-- hitboxes...). Returns the first solid instance hit, or nil if nothing solid was hit.
local function findTrackedTarget(inst)
	while inst and inst ~= Workspace do
		if trackedTargets[inst] then return inst end
		inst = inst.Parent
	end
	return nil
end

local function castThroughTransparent(origin, direction)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local filter = {}
	if localPlayer.Character then table.insert(filter, localPlayer.Character) end
	for _ = 1, 10 do
		params.FilterDescendantsInstances = filter
		local hit = Workspace:Raycast(origin, direction, params)
		if not hit then return nil end
		local inst = hit.Instance
		-- an enemy's own parts always count as a hit, even if they're invisible hitboxes
		local owner = findTrackedTarget(inst)
		if owner and trackedTargets[owner].category == "Live" then
			return inst
		end
		if inst:IsA("BasePart") and inst.Transparency >= triggerSeeThrough then
			table.insert(filter, inst)
		else
			return inst
		end
	end
	return nil
end

local function triggerTargetAllowed(target)
	if not isValidAimTarget(target) then return false end
	local entry = trackedTargets[target]
	if entry.isPlayer and not triggerPlayers then return false end
	if entry.isAI and not triggerAI then return false end
	return true
end

local function triggerLog(msg)
	if not triggerDebug then return end
	local now = os.clock()
	if now - triggerDebugLast < 1 then return end
	triggerDebugLast = now
	print("[Aimbot][trigger] " .. msg)
end

local function fireShot()
	if type(mouse1click) == "function" then
		mouse1click()
	elseif type(mouse1press) == "function" and type(mouse1release) == "function" then
		mouse1press()
		task.delay(0.02, mouse1release)
	else
		error("no mouse1click / mouse1press available in this executor")
	end
end

local function updateTriggerbot()
	-- menu open or typing = the cursor is free, so never click
	if menuVisible or UserInputService:GetFocusedTextBox() then
		triggerLog("blocked: menu is open (press Right Shift to hide it) or a textbox is focused")
		triggerFirstSeen = nil
		return
	end
	if triggerRequireAim and not isAiming then
		triggerFirstSeen = nil
		return
	end

    local origin = camera.CFrame.Position
    -- Must be a 2D Vector2 so both ViewportPointToRay and the pixel distance check work
    local center = camera.ViewportSize / 2
    local found = nil
    
    -- 1) Direct center raycast (seeing through transparent parts)
    local ray = camera:ViewportPointToRay(center.X, center.Y)
    local hitInst = castThroughTransparent(ray.Origin, ray.Direction * triggerMaxDistance)
    if hitInst then
        local t = findTrackedTarget(hitInst)
        if t and triggerTargetAllowed(t) then 
            found = t 
        end
    end
    
    -- 2) Fallback pixel tolerance check around the screen center
    if not found and triggerTolerancePx > 0 then
        for target in pairs(trackedTargets) do
            if triggerTargetAllowed(target) then
                local part = getAimPart(target)
                if part then
                    local delta = part.Position - origin
                    if delta.Magnitude <= triggerMaxDistance then
                        local sp = camera:WorldToViewportPoint(part.Position)
                        -- Check sp.Z > 0 (in front of camera) and pixel distance from 2D center
                        if sp.Z > 0 and (Vector2.new(sp.X, sp.Y) - center).Magnitude <= triggerTolerancePx then
                            -- Extend direction slightly past part center to ensure a clean hit
                            local h = castThroughTransparent(origin, delta + delta.Unit)
                            if h and findTrackedTarget(h) == target then
                                found = target
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    
    if not found then
        triggerLog("no valid target under the cursor")
        triggerFirstSeen = nil
        return
    end
    
    local now = os.clock()
    triggerFirstSeen = triggerFirstSeen or now
    if (now - triggerFirstSeen) * 1000 >= triggerDelayMs and (now - triggerLastShot) * 1000 >= triggerCooldownMs then
        triggerLastShot = now
        triggerLog("firing at " .. tostring(found.Name))
        fireShot()
    end
end    

----------------------------------------------------------------
-- Main loop
----------------------------------------------------------------
trackConnection(RunService.RenderStepped:Connect(function(dt)
	if isScriptUnloaded then return end
	frameDt = dt
	camera = Workspace.CurrentCamera
	if not camera then return end

	local vp = camera.ViewportSize
	local screenCenter = Vector2.new(vp.X / 2, vp.Y / 2)

	fovDrawing.Position = screenCenter
	fovDrawing.Radius = fovRadius
	fovDrawing.Color = isAiming and Color3.fromRGB(0, 255, 100) or Color3.fromRGB(255, 255, 255)
	fovDrawing.Visible = showFovCircle

	deadzoneDrawing.Position = screenCenter
	deadzoneDrawing.Radius = deadzonePixels
	deadzoneDrawing.Visible = showDeadzoneCircle and deadzoneEnabled and (deadzonePixels > 0)

	for _, e in pairs(trackedTargets) do
		if e.rootPart and e.rootPart.Parent then
			updateVelocity(e, e.rootPart.Position, dt)
		end
	end

	-- Aim section isolated in pcall: an error here is reported once and never kills ESP
	local activeAimPart = nil
	if isAiming then
		local ok, err = pcall(function()
			if lockedTarget then
				local lockedEntry = trackedTargets[lockedTarget]
				local lockedPart = lockedTarget.Parent and getAimPart(lockedTarget)
				if lockedPart and lockedEntry and isTargetStillValid(lockedTarget, lockedPart) then
					activeAimPart = lockedPart
					applyAimStep(lockedPart, lockedEntry)
				else
					lockedTarget = nil
				end
			end
			if not lockedTarget then
				local newTarget, newPart = findNewTarget()
				if newTarget and newPart then
					lockedTarget = newTarget
					activeAimPart = newPart
					applyAimStep(newPart, trackedTargets[newTarget])
				end
			end
		end)
		if not ok and not aimErrorReported then
			aimErrorReported = true
			warn("[Aimbot] aim error: " .. tostring(err))
			notifyStatus("Aim error", tostring(err))
		end
	end

	if triggerEnabled then
		local okT, errT = pcall(updateTriggerbot)
		if not okT and not triggerErrorReported then
			triggerErrorReported = true
			warn("[Aimbot] triggerbot error: " .. tostring(errT))
			notifyStatus("Triggerbot error", tostring(errT))
		end
	else
		triggerFirstSeen = nil
	end

	if showTargetLine and activeAimPart and activeAimPart.Parent then
		local sp, onScreen = camera:WorldToViewportPoint(activeAimPart.Position)
		if sp.Z > 0 and onScreen then
			targetLineDrawing.From = screenCenter
			targetLineDrawing.To = Vector2.new(sp.X, sp.Y)
			targetLineDrawing.Visible = true
		else
			targetLineDrawing.Visible = false
		end
	else
		targetLineDrawing.Visible = false
	end

	local char = localPlayer.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	local refPos = myRoot and myRoot.Position or camera.CFrame.Position

	for target, e in pairs(trackedTargets) do
		local rootPart = e.rootPart
		if not target or not target.Parent or not rootPart or not rootPart.Parent then
			destroyDrawings(target)
			continue
		end
		if char and target == char then setDrawingsVisible(e, false) continue end

		local dist = (refPos - rootPart.Position).Magnitude
		if dist > espMaxDistance then setDrawingsVisible(e, false) continue end

		local topLeft, boxSize = getScreenBoundingBox(rootPart.CFrame, e.halfSize)
		if not topLeft then setDrawingsVisible(e, false) continue end

		setDrawingsVisible(e, true)
		e.boxOutline.Position = topLeft
		e.boxOutline.Size = boxSize
		e.box.Position = topLeft
		e.box.Size = boxSize

		if lockedTarget == target and isAiming then
			e.box.Color = Color3.fromRGB(255, 255, 0)
			e.box.Thickness = 2.5
		else
			e.box.Color = getCategoryColor(e.category, e.isPlayer)
			e.box.Thickness = 1.5
		end

		if e.hpRatio then
			local barWidth = 3
			local barX = topLeft.X - barWidth - 4
			local fillHeight = boxSize.Y * e.hpRatio
			e.healthBg.Position = Vector2.new(barX, topLeft.Y)
			e.healthBg.Size = Vector2.new(barWidth, boxSize.Y)
			e.healthFill.Position = Vector2.new(barX, topLeft.Y + (boxSize.Y - fillHeight))
			e.healthFill.Size = Vector2.new(barWidth, fillHeight)
		end

		e.infoText.Text = string.format("%s %s (%.0fm)", e.tagPrefix, e.targetName, dist)
		e.infoText.Position = Vector2.new(topLeft.X + (boxSize.X / 2), topLeft.Y - 18)
	end
end))

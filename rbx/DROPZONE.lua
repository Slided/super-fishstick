local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local localPlayer = Players.LocalPlayer
local camera = Workspace.CurrentCamera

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

local playerEspColor = Color3.fromRGB(0, 255, 100)
local aiEspColor = Color3.fromRGB(255, 60, 60)
local vehicleEspColor = Color3.fromRGB(0, 200, 255)
local outlineColor = Color3.fromRGB(0, 0, 0)
local espMaxDistance = 3000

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
local triggerHoldMode = true         -- hold the mouse button while on target (off = short taps)
local triggerPulseMs = 45            -- tap length when Hold To Fire is off
local triggerBlockOverMenu = true    -- never fire while the cursor is over the menu
local triggerHeld = false
local triggerHeldTarget = nil   -- which target the held button is currently "for"
local triggerSwitchGapMs = 35   -- forced release length when the held target changes (lets semi-auto refire)
local triggerPendingRepress = nil
local menuKey = Enum.KeyCode.RightShift
local menuKeyChangedAt = 0

local showFovCircle = false
local showDeadzoneCircle = false
local showTargetLine = true
local espShowPlayers = true
local espShowAI = true
local espShowVehicles = true
local espShowSkeleton = true     -- Live targets: skeleton lines (default, slimmer than boxes)
local espShowBoxes = false       -- Live targets: bounding box (vehicles always use a box)
local espShowHealthBar = true
local espShowNameTag = true
local ESP_BOX_THICKNESS = 1
local ESP_SKELETON_THICKNESS = 1.1
local wallBlockMaterials = { [Enum.Material.Glass] = true, [Enum.Material.ForceField] = true }

local cullEnabled = true   -- skip the expensive box/skeleton projection work for anything outside the view cone
local cullFovPadding = 12  -- degrees of slack added around the camera's FOV before something gets culled

local configFolder = "liluzivertDROPZONE"
local activeConfigName = "default"
local memoryConfigs = {}

local isScriptUnloaded = false
local activeConnections = {}
local isAiming = false
local isFiring = false
local lockedTarget = nil
local trackedTargets = {}
local aimErrorReported = false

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
	triggerHoldMode = function() return triggerHoldMode end,
	triggerPulseMs = function() return triggerPulseMs end,
	triggerBlockOverMenu = function() return triggerBlockOverMenu end,
	triggerDebug = function() return triggerDebug end,
	espShowPlayers = function() return espShowPlayers end,
	espShowAI = function() return espShowAI end,
	espShowVehicles = function() return espShowVehicles end,
	espShowSkeleton = function() return espShowSkeleton end,
	espShowBoxes = function() return espShowBoxes end,
	espShowHealthBar = function() return espShowHealthBar end,
	espShowNameTag = function() return espShowNameTag end,
	cullEnabled = function() return cullEnabled end,
	cullFovPadding = function() return cullFovPadding end,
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

local function trackConnection(conn)
	if conn then table.insert(activeConnections, conn) end
	return conn
end

local function releaseTrigger()
	if triggerHeld then
		triggerHeld = false
		if type(mouse1release) == "function" then pcall(mouse1release) end
	end
	triggerHeldTarget = nil
	triggerPendingRepress = nil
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

-- Shared "is this part something a shot/sightline should pass through" check, used by both the
-- aim wallcheck and the triggerbot. Transparency alone is unreliable (some games give solid
-- geometry a see-through *visual* layer, or put the real collision on an invisible proxy part
-- that a Raycast simply can't see at all -- that second case can't be fixed from a script, since
-- Raycast only ever reports parts that have CanQuery enabled). This adds Material as a second,
-- independent signal: Glass/ForceField always counts as passable even at low Transparency, and a
-- part below the Transparency threshold still blocks even if something upstream misclassified it.
local function isPassablePart(inst)
	if not inst or not inst:IsA("BasePart") then return false end
	if wallBlockMaterials[inst.Material] then return true end
	return inst.Transparency >= triggerSeeThrough
end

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
	if isPassablePart(hit.Instance) then return true end
	return false
end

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
		triggerHoldMode = triggerHoldMode, triggerPulseMs = triggerPulseMs, triggerBlockOverMenu = triggerBlockOverMenu,
		espShowPlayers = espShowPlayers, espShowAI = espShowAI, espShowVehicles = espShowVehicles,
		espShowSkeleton = espShowSkeleton, espShowBoxes = espShowBoxes,
		espShowHealthBar = espShowHealthBar, espShowNameTag = espShowNameTag,
		cullEnabled = cullEnabled, cullFovPadding = cullFovPadding,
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
	if s == "" or s == "__autoload" then return "default" end 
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
	bool("triggerHoldMode", function(v) triggerHoldMode = v end)
	num("triggerPulseMs", function(v) triggerPulseMs = v end)
	bool("triggerBlockOverMenu", function(v) triggerBlockOverMenu = v end)
	bool("espShowPlayers", function(v) espShowPlayers = v end)
	bool("espShowAI", function(v) espShowAI = v end)
	bool("espShowVehicles", function(v) espShowVehicles = v end)
	bool("espShowSkeleton", function(v) espShowSkeleton = v end)
	bool("espShowBoxes", function(v) espShowBoxes = v end)
	bool("espShowHealthBar", function(v) espShowHealthBar = v end)
	bool("espShowNameTag", function(v) espShowNameTag = v end)
	bool("cullEnabled", function(v) cullEnabled = v end)
	num("cullFovPadding", function(v) cullFovPadding = v end)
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
	if e.skeletonBones then
		for _, bone in ipairs(e.skeletonBones) do safeRemoveDrawing(bone.line) end
	end
	trackedTargets[target] = nil
end

local function createDrawing(drawType, props)
	local obj = Drawing.new(drawType)
	for k, v in pairs(props) do obj[k] = v end
	return obj
end

-- R15/R6 bone pairs; a pair is only used if both parts exist on the target's rig
local SKELETON_BONES = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
	-- R6 fallback (only used if the R15 names above aren't found on this rig)
	{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
	{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

local function buildSkeletonBones(target)
	if not target:IsA("Model") then return {} end
	local bones = {}
	for _, pair in ipairs(SKELETON_BONES) do
		local a = target:FindFirstChild(pair[1])
		local b = target:FindFirstChild(pair[2])
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			table.insert(bones, {
				a = a, b = b,
				line = createDrawing("Line", { Thickness = ESP_SKELETON_THICKNESS, Visible = false }),
			})
		end
	end
	return bones
end

local function setDrawingsVisible(e, state)
	if e.isVisible == state then return end
	e.isVisible = state
	if not state then
		e.boxOutline.Visible = false
		e.box.Visible = false
		e.infoText.Visible = false
		e.healthBg.Visible = false
		e.healthFill.Visible = false
		if e.skeletonBones then
			for _, bone in ipairs(e.skeletonBones) do bone.line.Visible = false end
		end
	end
	-- turning ON: the render loop sets each element's visibility per the ESP toggles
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
		boxOutline = createDrawing("Square", { Thickness = ESP_BOX_THICKNESS, Filled = false, Color = outlineColor, Transparency = 0.5, Visible = false }),
		box = createDrawing("Square", { Thickness = ESP_BOX_THICKNESS, Filled = false, Color = col, Visible = false }),
		skeletonBones = nil,
		healthBg = createDrawing("Square", { Filled = true, Color = Color3.fromRGB(20, 20, 20), Transparency = 0.7, Visible = false }),
		healthFill = createDrawing("Square", { Filled = true, Color = playerEspColor, Visible = false }),
		infoText = createDrawing("Text", { Size = 14, Center = true, Outline = true, OutlineColor = outlineColor, Color = col, Font = 2, Visible = false }),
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

	if category == "Live" then entry.skeletonBones = buildSkeletonBones(target) end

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

-- Performance: skip the expensive per-target box/skeleton projection work entirely for
-- anything well outside the camera's view cone, instead of computing it and hiding it after.
local function isWithinRenderCone(position)
	local camCF = camera.CFrame
	local toTarget = position - camCF.Position
	local mag = toTarget.Magnitude
	if mag < 0.01 then return true end
	local dot = (toTarget / mag):Dot(camCF.LookVector)
	local halfFov = math.rad((camera.FieldOfView / 2) + cullFovPadding)
	return dot >= math.cos(halfFov)
end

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
	if e.category == "Live" and bulletSpeed > 0 then
		local camPos = camera.CFrame.Position
		local dist = (pos - camPos).Magnitude
		local result = pos
		local t = dist / bulletSpeed
		if predictionEnabled then
			local vel = e.velocity or Vector3.zero
			if vel.Magnitude >= predictionMinSpeed then
				t = ((pos + vel * t) - camPos).Magnitude / bulletSpeed
				local offset = vel * t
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

local window = Rayfield:CreateWindow({
	name = "Aimbot Settings",
	subtitle = "Rayfield Gen2",
	sidebarLayout = true,
})

local function uninjectScript()
	if isScriptUnloaded then return end
	isScriptUnloaded = true
	isAiming, isFiring, lockedTarget = false, false, nil
	releaseTrigger()
	for _, c in ipairs(activeConnections) do pcall(function() c:Disconnect() end) end
	table.clear(activeConnections)
	for target in pairs(trackedTargets) do destroyDrawings(target) end
	safeRemoveDrawing(fovDrawing)
	safeRemoveDrawing(deadzoneDrawing)
	safeRemoveDrawing(targetLineDrawing)

	local unloaded = false
	if type(Rayfield.Unload) == "function" then
		unloaded = pcall(function() Rayfield:Unload() end)
	end
	if not unloaded and type(Rayfield.Destroy) == "function" then
		pcall(function() Rayfield:Destroy() end)
	end

	pcall(function()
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

	if cleardrawcache then
		pcall(cleardrawcache)
	end

	restoreMouse()
	task.spawn(function()
		for _ = 1, 10 do
			task.wait(0.1)
			restoreMouse()
		end
	end)
end

local TAB_ICON = 93364949241311

local function addSection(tab, name)
	pcall(function() tab:CreateSection({ name = name }) end)
end

local function addToggle(tab, key, name, desc, set)
	local ok, handle = pcall(function()
		return tab:CreateToggle({ name = name, description = desc, currentValue = uiValue[key](), callback = set })
	end)
	if ok then ui[key] = handle else warn("[Aimbot] could not create '" .. name .. "': " .. tostring(handle)) end
end

local function addSlider(tab, key, name, desc, range, increment, suffix, set)
	local ok, handle = pcall(function()
		return tab:CreateSlider({
			name = name, description = desc, range = range, increment = increment, suffix = suffix,
			currentValue = uiValue[key](), callback = set,
		})
	end)
	if ok then ui[key] = handle else warn("[Aimbot] could not create '" .. name .. "': " .. tostring(handle)) end
end

local function addColor(tab, key, name, set)
	if type(tab.CreateColorPicker) ~= "function" then return end
	local ok, handle = pcall(function()
		return tab:CreateColorPicker({ name = name, color = uiValue[key](), callback = set })
	end)
	if ok then ui[key] = handle else warn("[Aimbot] could not create '" .. name .. "': " .. tostring(handle)) end
end

local aimTab = window:CreateTab({ name = "Aim", icon = TAB_ICON })

addSection(aimTab, "Targeting")
addSlider(aimTab, "fovRadius", "FOV Radius", "A target must be inside this circle to lock", {20, 400}, 1, "px",
	function(v) fovRadius = v end)
addSlider(aimTab, "maxAimDistance", "Max Aim Distance", nil, {100, 3000}, 50, "studs",
	function(v) maxAimDistance = v end)
addToggle(aimTab, "wallcheckEnabled", "Wallcheck", "Only lock targets you have line of sight to",
	function(s) wallcheckEnabled = s end)
addToggle(aimTab, "farAimEnabled", "Aim Torso When Far", "Switches from head to torso at long range (bigger target)",
	function(s) farAimEnabled = s end)
addSlider(aimTab, "farAimDistance", "Far Distance", "Distance where torso aim starts", {100, 1500}, 25, "studs",
	function(v) farAimDistance = v end)

addSection(aimTab, "Smoothing")
addSlider(aimTab, "smoothness", "Smoothness", "Higher = slower, softer pull. Keep at 3 or above", {3, 20}, 1, "",
	function(v) smoothness = v end)
addToggle(aimTab, "deadzoneEnabled", "Deadzone", "Stop nudging once the target is this close to the crosshair",
	function(s) deadzoneEnabled = s end)
addSlider(aimTab, "deadzonePixels", "Deadzone Size", nil, {0, 15}, 0.5, "px",
	function(v) deadzonePixels = v end)

addSection(aimTab, "Recoil")
addToggle(aimTab, "recoilDampenEnabled", "Firing Recoil Dampen", "Soften vertical correction while aiming and firing",
	function(s) recoilDampenEnabled = s end)
addSlider(aimTab, "recoilDampenFactor", "Recoil Dampen", "1 = off, lower = softer", {0.1, 1.0}, 0.05, "x",
	function(v) recoilDampenFactor = v end)

addSection(aimTab, "Prediction")
addToggle(aimTab, "predictionEnabled", "Velocity Prediction", "Lead moving targets",
	function(s) predictionEnabled = s end)
addSlider(aimTab, "bulletSpeed", "Bullet Speed", "Lead and drop scale with distance. 0 = old fixed-scale lead, no drop",
	{0, 5000}, 50, "studs/s", function(v) bulletSpeed = v end)
addSlider(aimTab, "bulletDrop", "Bullet Drop", "Gravity on the bullet. 0 = no drop compensation",
	{0, 300}, 1, "studs/s^2", function(v) bulletDrop = v end)
addSlider(aimTab, "predictionScale", "Lead Scale", "Only used when Bullet Speed is 0", {0.05, 1.0}, 0.05, "x",
	function(v) predictionScale = v end)
addSlider(aimTab, "predictionMaxOffset", "Max Lead", "Lead cap (grows gently with distance)", {1, 50}, 1, "studs",
	function(v) predictionMaxOffset = v end)
addSlider(aimTab, "predictionMinSpeed", "Min Target Speed", "Slower targets get no lead", {0.025, 3}, 0.005, "",
	function(v) predictionMinSpeed = v end)

local triggerTab = window:CreateTab({ name = "Trigger", icon = TAB_ICON })

addSection(triggerTab, "Triggerbot")
addToggle(triggerTab, "triggerEnabled", "Triggerbot", "Fires when a valid target is under your cursor",
	function(s) triggerEnabled = s if not s then releaseTrigger() end end)
addToggle(triggerTab, "triggerRequireAim", "Only While Aim Key Held", "Needs the aim key (right mouse) held",
	function(s) triggerRequireAim = s end)
addToggle(triggerTab, "triggerHoldMode", "Hold To Fire", "On: holds the button while on target. Off: short taps",
	function(s) triggerHoldMode = s if not s then releaseTrigger() end end)
addToggle(triggerTab, "triggerBlockOverMenu", "Don't Fire Over Menu", "Never fires while the cursor is over this menu",
	function(s) triggerBlockOverMenu = s end)

addSection(triggerTab, "Targets")
addToggle(triggerTab, "triggerPlayers", "Players", nil, function(s) triggerPlayers = s end)
addToggle(triggerTab, "triggerAI", "AI", nil, function(s) triggerAI = s end)

addSection(triggerTab, "Timing")
addSlider(triggerTab, "triggerDelayMs", "Delay", "How long a target must stay under the cursor first", {0, 300}, 5, "ms",
	function(v) triggerDelayMs = v end)
addSlider(triggerTab, "triggerCooldownMs", "Cooldown", "Minimum time between shots", {30, 500}, 10, "ms",
	function(v) triggerCooldownMs = v end)
addSlider(triggerTab, "triggerPulseMs", "Tap Length", "Only used when Hold To Fire is off", {20, 150}, 5, "ms",
	function(v) triggerPulseMs = v end)

addSection(triggerTab, "Range & Detection")
addSlider(triggerTab, "triggerMaxDistance", "Max Distance", nil, {100, 3000}, 50, "studs",
	function(v) triggerMaxDistance = v end)
addSlider(triggerTab, "triggerTolerancePx", "Crosshair Tolerance", "Also fires when a target is this close to the cursor",
	{0, 30}, 1, "px", function(v) triggerTolerancePx = v end)
addSlider(triggerTab, "triggerSeeThrough", "See-Through Transparency",
	"Parts at least this transparent don't block the view. Glass/ForceField parts are always " ..
	"treated as see-through regardless of this value. A wall whose real collision is an invisible " ..
	"part the raycast can't detect at all can't be fixed from here.",
	{0.1, 1}, 0.05, "", function(v) triggerSeeThrough = v end)

addSection(triggerTab, "Debug")
addToggle(triggerTab, "triggerDebug", "Debug Output", "Prints why it did or didn't fire to the console (F9)",
	function(s) triggerDebug = s end)

local visualsTab = window:CreateTab({ name = "Visuals", icon = TAB_ICON })

addSection(visualsTab, "Aim Indicators")
addToggle(visualsTab, "showFovCircle", "FOV Circle", nil, function(s) showFovCircle = s end)
addToggle(visualsTab, "showDeadzoneCircle", "Deadzone Circle", nil, function(s) showDeadzoneCircle = s end)
addToggle(visualsTab, "showTargetLine", "Target Line", "Line from the screen center to the locked target",
	function(s) showTargetLine = s end)

addSection(visualsTab, "ESP")
addSlider(visualsTab, "espMaxDistance", "ESP Distance", nil, {100, 10000}, 50, "studs",
	function(v) espMaxDistance = v end)

addSection(visualsTab, "Performance")
addToggle(visualsTab, "cullEnabled", "Cull Off-Screen Targets", "Skips box/skeleton work for anything outside your view cone",
	function(s) cullEnabled = s end)
addSlider(visualsTab, "cullFovPadding", "Cull FOV Padding", "Extra degrees of slack around the camera FOV before something gets culled",
	{0, 60}, 1, "deg", function(v) cullFovPadding = v end)

addSection(visualsTab, "ESP: Who's Shown")
addToggle(visualsTab, "espShowPlayers", "Players", nil, function(s) espShowPlayers = s end)
addToggle(visualsTab, "espShowAI", "AI", nil, function(s) espShowAI = s end)
addToggle(visualsTab, "espShowVehicles", "Vehicles", nil, function(s) espShowVehicles = s end)

addSection(visualsTab, "ESP: Style")
addToggle(visualsTab, "espShowSkeleton", "Skeleton", "Default. Applies to Players/AI only",
	function(s) espShowSkeleton = s end)
addToggle(visualsTab, "espShowBoxes", "Boxes", "Vehicles always show a box regardless of this",
	function(s) espShowBoxes = s end)
addToggle(visualsTab, "espShowHealthBar", "Health Bar", nil, function(s) espShowHealthBar = s end)
addToggle(visualsTab, "espShowNameTag", "Name Tag", nil, function(s) espShowNameTag = s end)

addSection(visualsTab, "ESP Colors")
addColor(visualsTab, "playerEspColor", "Players", function(c) playerEspColor = c refreshAllEspColors() end)
addColor(visualsTab, "aiEspColor", "AI", function(c) aiEspColor = c refreshAllEspColors() end)
addColor(visualsTab, "vehicleEspColor", "Vehicles", function(c) vehicleEspColor = c refreshAllEspColors() end)

local settingsTab = window:CreateTab({ name = "Settings", icon = TAB_ICON })

addSection(settingsTab, "Menu")
local keybindOk, keybindErr = pcall(function()
	settingsTab:CreateKeybind({
		name = "Menu Key",
		description = "Hides / shows this menu",
		value = menuKey,
		callback = function() end,
		onChanged = function(key)
			local resolved = key
			if type(key) == "string" then pcall(function() resolved = Enum.KeyCode[key] end) end
			if typeof(resolved) == "EnumItem" and resolved.EnumType == Enum.KeyCode then
				menuKey = resolved
				menuKeyChangedAt = os.clock()
			end
		end,
	})
end)
if not keybindOk then
	warn("[Aimbot] could not create the Menu Key keybind (" .. tostring(keybindErr) .. "); menu key stays Right Shift")
end

addSection(settingsTab, "Configs")
pcall(function()
	if type(settingsTab.CreateInput) == "function" then
		settingsTab:CreateInput({
			name = "Config Name", placeholderText = "default", removeTextAfterFocusLost = false,
			callback = function(text) activeConfigName = sanitizeConfigName(text) end,
		})
	end
end)
local function addButton(tab, name, desc, fn)
	local ok, err = pcall(function()
		tab:CreateButton({ name = name, description = desc, callback = fn })
	end)
	if not ok then warn("[Aimbot] could not create '" .. name .. "': " .. tostring(err)) end
end
addButton(settingsTab, "Save Config", nil, function() local _, m = saveConfig(activeConfigName) notifyStatus("Config", m) end)
addButton(settingsTab, "Load Config", nil, function() local _, m = loadConfig(activeConfigName) notifyStatus("Config", m) end)
addButton(settingsTab, "Delete Config", nil, function() local _, m = deleteConfig(activeConfigName) notifyStatus("Config", m) end)
addButton(settingsTab, "List Saved Configs", nil, function()
	local names = listSavedConfigs()
	notifyStatus("Saved Configs", #names > 0 and table.concat(names, ", ") or "No saved configs found.")
end)
addButton(settingsTab, "Set Config As Autoload", "Loads the named config every time the script starts", function()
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
end)
addButton(settingsTab, "Clear Autoload", nil, function()
	autoloadEnabled = false
	saveAutoloadSettings()
	notifyStatus("Autoload", "Autoload disabled.")
end)

addSection(settingsTab, "Script")
addButton(settingsTab, "Unload Script", "Removes the menu, ESP and drawings and gives the cursor back", uninjectScript)

task.delay(0.5, function()
	if not isScriptUnloaded then runAutoload() end
end)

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
		restoreMouse()
		task.delay(0.15, restoreMouse)
	end
end
trackConnection(UserInputService.InputBegan:Connect(function(input)
	if isScriptUnloaded then return end
	if input.KeyCode ~= menuKey or menuKey == Enum.KeyCode.RightShift then return end
	if UserInputService:GetFocusedTextBox() then return end
	if os.clock() - menuKeyChangedAt < 0.3 then return end 
	toggleMenu()
end))

if type(mousemoverel) ~= "function" then
	warn("[Aimbot] type(mousemoverel) is '" .. type(mousemoverel) .. "' - will still attempt to call it")
end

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
		local owner = findTrackedTarget(inst)
		if owner and trackedTargets[owner].category == "Live" then
			return inst
		end
		if isPassablePart(inst) then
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

local GuiService = game:GetService("GuiService")
local CoreGui = game:GetService("CoreGui")
local rayfieldDisplayOrders = { [99999] = true, [100000] = true, [100001] = true }

local function isSolidGui(obj)
	if obj.BackgroundTransparency < 0.98 then return true end
	if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
		if obj.ImageTransparency < 0.98 then return true end
	end
	if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
		if obj.Text ~= "" and obj.TextTransparency < 0.98 then return true end
	end
	return false
end

local function isOverMenu(pos)
	local inset = Vector2.new(0, 0)
	pcall(function() inset = GuiService:GetGuiInset() end)
	local probes = { pos, pos - inset }
	local containers = { CoreGui }
	if type(gethui) == "function" then
		local okH, hui = pcall(gethui)
		if okH and hui and hui ~= CoreGui then table.insert(containers, hui) end
	end
	for _, container in ipairs(containers) do
		for _, pt in ipairs(probes) do
			local ok, objs = pcall(function() return container:GetGuiObjectsAtPosition(pt.X, pt.Y) end)
			if ok and objs then
				for _, obj in ipairs(objs) do
					local sg = obj:FindFirstAncestorWhichIsA("ScreenGui")
					if sg and sg.Enabled and rayfieldDisplayOrders[sg.DisplayOrder] and isSolidGui(obj) then
						return true, obj.Name
					end
				end
			end
		end
	end
	return false
end

local function updateTriggerbot()
	if UserInputService:GetFocusedTextBox() then
		triggerLog("blocked: a textbox is focused")
		releaseTrigger()
		triggerFirstSeen = nil
		return
	end
	if triggerRequireAim and not isAiming then
		releaseTrigger()
		triggerFirstSeen = nil
		return
	end

	local center = UserInputService:GetMouseLocation()

	if triggerBlockOverMenu then
		local over, what = isOverMenu(center)
		if over then
			triggerLog("blocked: cursor is over the menu (" .. tostring(what) .. ")")
			releaseTrigger()
			triggerFirstSeen = nil
			return
		end
	end

	local origin = camera.CFrame.Position
	local found = nil

	local ray = camera:ViewportPointToRay(center.X, center.Y)
	local hitInst = castThroughTransparent(ray.Origin, ray.Direction * triggerMaxDistance)
	if hitInst then
		local t = findTrackedTarget(hitInst)
		if t and triggerTargetAllowed(t) then found = t end
	end

	if not found and triggerTolerancePx > 0 then
		for target in pairs(trackedTargets) do
			if triggerTargetAllowed(target) then
				local part = getAimPart(target)
				if part then
					local delta = part.Position - origin
					if delta.Magnitude <= triggerMaxDistance then
						local sp = camera:WorldToViewportPoint(part.Position)
						if sp.Z > 0 and (Vector2.new(sp.X, sp.Y) - center).Magnitude <= triggerTolerancePx then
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
		releaseTrigger()
		triggerFirstSeen = nil
		return
	end

	local now = os.clock()
	triggerFirstSeen = triggerFirstSeen or now
	if (now - triggerFirstSeen) * 1000 < triggerDelayMs then return end

	local canHold = type(mouse1press) == "function" and type(mouse1release) == "function"
	if not canHold and type(mouse1click) ~= "function" then
		error("no mouse1press / mouse1click available in this executor")
	end

	if triggerHoldMode and canHold then
		if triggerHeld and triggerHeldTarget ~= found and not triggerPendingRepress then
			-- target changed while the button was down: release and force a short gap before the
			-- re-press. Without this, a continuous hold across two targets never generates a new
			-- mousedown, so semi-auto / tap-fire weapons silently stop firing on a target switch.
			triggerLog("target switched (" .. tostring(triggerHeldTarget and triggerHeldTarget.Name) ..
				" -> " .. tostring(found.Name) .. "), releasing to refire")
			releaseTrigger()
			local gapTarget = found
			triggerPendingRepress = true
			task.delay(triggerSwitchGapMs / 1000, function()
				triggerPendingRepress = nil
			end)
			triggerLastShot = now - (triggerCooldownMs / 1000) -- let the press below fire immediately after the gap
		end
		if not triggerHeld and not triggerPendingRepress and (now - triggerLastShot) * 1000 >= triggerCooldownMs then
			triggerLastShot = now
			triggerLog("holding fire on " .. tostring(found.Name))
			mouse1press()
			triggerHeld = true
			triggerHeldTarget = found
		end
	else
		local gap = math.max(triggerCooldownMs, triggerPulseMs + 10)
		if (now - triggerLastShot) * 1000 >= gap then
			triggerLastShot = now
			triggerLog("tapping at " .. tostring(found.Name))
			if canHold then
				mouse1press()
				triggerHeld = true
				triggerHeldTarget = found
				task.delay(triggerPulseMs / 1000, releaseTrigger)
			else
				mouse1click()
			end
		end
	end
end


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
		if not okT then releaseTrigger() end
		if not okT and not triggerErrorReported then
			triggerErrorReported = true
			warn("[Aimbot] triggerbot error: " .. tostring(errT))
			notifyStatus("Triggerbot error", tostring(errT))
		end
	else
		triggerFirstSeen = nil
		releaseTrigger()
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

		local categoryShown
		if e.category == "Vehicles" then
			categoryShown = espShowVehicles
		elseif e.isPlayer then
			categoryShown = espShowPlayers
		else
			categoryShown = espShowAI
		end
		if not categoryShown then setDrawingsVisible(e, false) continue end

		local dist = (refPos - rootPart.Position).Magnitude
		if dist > espMaxDistance then setDrawingsVisible(e, false) continue end

		if cullEnabled and not isWithinRenderCone(rootPart.Position) then
			setDrawingsVisible(e, false)
			continue
		end

		local topLeft, boxSize = getScreenBoundingBox(rootPart.CFrame, e.halfSize)
		if not topLeft then setDrawingsVisible(e, false) continue end

		setDrawingsVisible(e, true)

		-- skeleton applies to Live targets only; vehicles always use the box
		local useSkeleton = espShowSkeleton and e.category == "Live" and e.skeletonBones and #e.skeletonBones > 0
		local useBox = espShowBoxes or e.category == "Vehicles" or not useSkeleton

		local isLockedOn = lockedTarget == target and isAiming
		local col = isLockedOn and Color3.fromRGB(255, 255, 0) or getCategoryColor(e.category, e.isPlayer)

		e.boxOutline.Visible = useBox
		e.box.Visible = useBox
		if useBox then
			e.boxOutline.Position = topLeft
			e.boxOutline.Size = boxSize
			e.box.Position = topLeft
			e.box.Size = boxSize
			e.box.Color = col
			e.box.Thickness = isLockedOn and (ESP_BOX_THICKNESS + 1) or ESP_BOX_THICKNESS
		end

		if useSkeleton then
			for _, bone in ipairs(e.skeletonBones) do
				local spA, onA = camera:WorldToViewportPoint(bone.a.Position)
				local spB, onB = camera:WorldToViewportPoint(bone.b.Position)
				if spA.Z > 0 and spB.Z > 0 and (onA or onB) then
					bone.line.From = Vector2.new(spA.X, spA.Y)
					bone.line.To = Vector2.new(spB.X, spB.Y)
					bone.line.Color = col
					bone.line.Thickness = isLockedOn and (ESP_SKELETON_THICKNESS + 0.6) or ESP_SKELETON_THICKNESS
					bone.line.Visible = true
				else
					bone.line.Visible = false
				end
			end
		elseif e.skeletonBones then
			for _, bone in ipairs(e.skeletonBones) do bone.line.Visible = false end
		end

		local showHealth = espShowHealthBar and e.hpRatio ~= nil
		e.healthBg.Visible = showHealth
		e.healthFill.Visible = showHealth
		if showHealth then
			local barWidth = 3
			local barX = topLeft.X - barWidth - 4
			local fillHeight = boxSize.Y * e.hpRatio
			e.healthBg.Position = Vector2.new(barX, topLeft.Y)
			e.healthBg.Size = Vector2.new(barWidth, boxSize.Y)
			e.healthFill.Position = Vector2.new(barX, topLeft.Y + (boxSize.Y - fillHeight))
			e.healthFill.Size = Vector2.new(barWidth, fillHeight)
		end

		e.infoText.Visible = espShowNameTag
		if espShowNameTag then
			e.infoText.Text = string.format("%s %s (%.0fm)", e.tagPrefix, e.targetName, dist)
			e.infoText.Position = Vector2.new(topLeft.X + (boxSize.X / 2), topLeft.Y - 18)
		end
	end
end))

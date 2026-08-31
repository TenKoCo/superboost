-- Reversible Client FPS Boost
-- Dùng như LocalScript hoặc chạy phía client.

if type(_G.FPSBoost) == "table"
	and type(_G.FPSBoost.Disable) == "function" then
	pcall(_G.FPSBoost.Disable)
end

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Config = {
	AutoEnable = true,

	DisableShadows = true,
	DisableParticles = true,
	DisableLights = true,
	DisablePostEffects = true,
	DisableAtmosphere = true,
	DisableHighlights = true,

	HideTextures = true,
	ForcePlasticMaterial = true,
	SimplifyWater = true,
	LowRenderQuality = true,
}

local FPSBoost = {
	Config = Config,
	Enabled = false,
}

local savedProperties = {}
local connections = {}
local generation = 0

local function setProperty(object, property, newValue)
	if not object then
		return
	end

	local properties = savedProperties[object]

	if not properties then
		properties = {}
		savedProperties[object] = properties
	end

	if properties[property] == nil then
		local success, oldValue = pcall(function()
			return object[property]
		end)

		if not success then
			return
		end

		-- Dùng table để lưu được cả false/nil.
		properties[property] = {
			Value = oldValue,
		}
	end

	pcall(function()
		object[property] = newValue
	end)
end

local function optimizeObject(object)
	if not FPSBoost.Enabled then
		return
	end

	if object:IsA("BasePart") then
		if Config.DisableShadows then
			setProperty(object, "CastShadow", false)
		end

		if Config.ForcePlasticMaterial then
			setProperty(object, "Material", Enum.Material.Plastic)
			setProperty(object, "Reflectance", 0)
		end

		if object:IsA("MeshPart") then
			-- Một số môi trường có thể không cho sửa property này.
			setProperty(
				object,
				"RenderFidelity",
				Enum.RenderFidelity.Performance
			)

			if Config.HideTextures then
				setProperty(object, "TextureID", "")
			end
		end

	elseif Config.HideTextures
		and (object:IsA("Decal") or object:IsA("Texture")) then

		setProperty(object, "Transparency", 1)

	elseif Config.HideTextures and object:IsA("SpecialMesh") then
		setProperty(object, "TextureId", "")

	elseif Config.DisableParticles
		and (
			object:IsA("ParticleEmitter")
			or object:IsA("Trail")
			or object:IsA("Beam")
			or object:IsA("Smoke")
			or object:IsA("Fire")
			or object:IsA("Sparkles")
		) then

		setProperty(object, "Enabled", false)

	elseif Config.DisableLights
		and (
			object:IsA("PointLight")
			or object:IsA("SpotLight")
			or object:IsA("SurfaceLight")
		) then

		setProperty(object, "Enabled", false)

	elseif Config.DisablePostEffects and object:IsA("PostEffect") then
		setProperty(object, "Enabled", false)

	elseif Config.DisableAtmosphere and object:IsA("Atmosphere") then
		setProperty(object, "Density", 0)
		setProperty(object, "Haze", 0)
		setProperty(object, "Glare", 0)

	elseif Config.DisableAtmosphere and object:IsA("Clouds") then
		setProperty(object, "Enabled", false)

	elseif Config.DisableHighlights and object:IsA("Highlight") then
		setProperty(object, "Enabled", false)
	end
end

local function optimizeLighting()
	if Config.DisableShadows then
		setProperty(Lighting, "GlobalShadows", false)
		setProperty(Lighting, "ShadowSoftness", 0)
	end

	setProperty(Lighting, "EnvironmentDiffuseScale", 0)
	setProperty(Lighting, "EnvironmentSpecularScale", 0)
end

local function optimizeTerrain()
	if not Config.SimplifyWater then
		return
	end

	local terrain = Workspace:FindFirstChildOfClass("Terrain")

	if terrain then
		setProperty(terrain, "Decoration", false)
		setProperty(terrain, "GrassLength", 0)
		setProperty(terrain, "WaterWaveSize", 0)
		setProperty(terrain, "WaterWaveSpeed", 0)
		setProperty(terrain, "WaterReflectance", 0)
		setProperty(terrain, "WaterTransparency", 1)
	end
end

local function lowerRenderQuality()
	if not Config.LowRenderQuality then
		return
	end

	-- Có thể bị Roblox chặn trong LocalScript thông thường,
	-- vì vậy được đặt trong pcall.
	local success, renderSettings = pcall(function()
		return settings().Rendering
	end)

	if success and renderSettings then
		setProperty(
			renderSettings,
			"QualityLevel",
			Enum.QualityLevel.Level01
		)
	end
end

local function scan(root, currentGeneration)
	local descendants = root:GetDescendants()

	for index, object in ipairs(descendants) do
		if not FPSBoost.Enabled
			or generation ~= currentGeneration then
			return
		end

		optimizeObject(object)

		-- Tránh treo game khi map có quá nhiều object.
		if index % 400 == 0 then
			task.wait()
		end
	end
end

function FPSBoost.Enable()
	if FPSBoost.Enabled then
		return
	end

	FPSBoost.Enabled = true
	generation += 1

	local currentGeneration = generation

	optimizeLighting()
	optimizeTerrain()
	lowerRenderQuality()

	connections[#connections + 1] =
		Workspace.DescendantAdded:Connect(function(object)
			if FPSBoost.Enabled then
				task.defer(optimizeObject, object)
			end
		end)

	connections[#connections + 1] =
		Lighting.DescendantAdded:Connect(function(object)
			if FPSBoost.Enabled then
				task.defer(optimizeObject, object)
			end
		end)

	task.spawn(function()
		scan(Workspace, currentGeneration)
		scan(Lighting, currentGeneration)
	end)

	print("[FPS Boost] Enabled")
end

function FPSBoost.Disable()
	if not FPSBoost.Enabled then
		return
	end

	FPSBoost.Enabled = false
	generation += 1

	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end

	table.clear(connections)

	-- Khôi phục lại toàn bộ thuộc tính đã thay đổi.
	for object, properties in pairs(savedProperties) do
		for property, saved in pairs(properties) do
			pcall(function()
				object[property] = saved.Value
			end)
		end
	end

	table.clear(savedProperties)

	print("[FPS Boost] Disabled and restored")
end

function FPSBoost.Toggle()
	if FPSBoost.Enabled then
		FPSBoost.Disable()
	else
		FPSBoost.Enable()
	end
end

_G.FPSBoost = FPSBoost

if Config.AutoEnable then
	FPSBoost.Enable()
end

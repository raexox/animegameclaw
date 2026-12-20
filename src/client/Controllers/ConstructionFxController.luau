--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes

local ConstructionFxController = {}

local Started = false

local function makeFxPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Anchored = true
	p.CanCollide = false
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Parent = props.Parent
	return p
end

local function spawnWorker(parent: Instance, cf: CFrame): Model
	local worker = Instance.new("Model")
	worker.Name = "CrewWorker"
	worker.Parent = parent

	-- Vest torso
	makeFxPart({
		Name = "Torso",
		Size = Vector3.new(1.5, 1.8, 0.9),
		CFrame = cf * CFrame.new(0, 2.2, 0),
		Color = Color3.fromRGB(255, 152, 32),
		Parent = worker,
	})
	-- Head
	makeFxPart({
		Name = "Head",
		Size = Vector3.new(1.15, 1.15, 1.15),
		CFrame = cf * CFrame.new(0, 3.65, 0),
		Color = Color3.fromRGB(255, 224, 196),
		Parent = worker,
	})
	-- Hard hat
	makeFxPart({
		Name = "HardHat",
		Size = Vector3.new(1.4, 0.55, 1.4),
		CFrame = cf * CFrame.new(0, 4.35, 0),
		Color = Color3.fromRGB(255, 220, 48),
		Parent = worker,
	})
	-- Legs
	makeFxPart({
		Name = "Legs",
		Size = Vector3.new(1.3, 1.3, 0.8),
		CFrame = cf * CFrame.new(0, 0.65, 0),
		Color = Color3.fromRGB(54, 78, 128),
		Parent = worker,
	})
	return worker
end

local function playDustBurst(parent: Instance, centerCF: CFrame, tierColor: Color3, celebratory: boolean)
	for i = 1, 10 do
		local angle = (i / 10) * math.pi * 2
		local puff = makeFxPart({
			Name = "DustPuff",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = centerCF * CFrame.new(math.cos(angle) * 3.2, 2.5, math.sin(angle) * 2.5),
			Color = if celebratory and (i % 2 == 0) then tierColor else Color3.fromRGB(242, 244, 248),
			Material = if celebratory and (i % 2 == 0) then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			Transparency = 0.15,
			Parent = parent,
		})
		local goalCF = centerCF * CFrame.new(math.cos(angle) * 7.5, 6.2 + (i % 3) * 1.4, math.sin(angle) * 6.5)
		TweenService:Create(puff, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = goalCF,
			Size = Vector3.new(5.2, 5.2, 5.2),
			Transparency = 1,
		}):Play()
		Debris:AddItem(puff, 1.0)
	end
end

local function playConstructionAnimation(plotIndex: number, tierId: MachineConfig.TierId, instant: boolean)
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return
	end
	local plot = plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	if not plot then
		return
	end
	local basePad = plot:FindFirstChild("BasePad")
	if not basePad or not basePad:IsA("BasePart") then
		return
	end

	local origin = basePad.CFrame * CFrame.new(0, -0.25, 0)
	local padCF = origin * CFrame.new(0, 0.5, -13)
	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	local celebratory = (tierId == "Diamond" or tierId == "Cosmic")

	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "ConstructionFX_" .. tostring(plotIndex)
	fxFolder.Parent = Workspace

	if instant then
		playDustBurst(fxFolder, padCF, tier.AccentColor, celebratory)
		Debris:AddItem(fxFolder, 1.2)
		return
	end

	-- 1. Safety barriers pop up around the pad
	local barrierOffsets = {
		{ Pos = Vector3.new(0, 1.2, -7.2), Size = Vector3.new(13, 1.8, 0.6) },
		{ Pos = Vector3.new(-7.6, 1.2, 0), Size = Vector3.new(0.6, 1.8, 12) },
		{ Pos = Vector3.new(7.6, 1.2, 0), Size = Vector3.new(0.6, 1.8, 12) },
	}
	for i, b in barrierOffsets do
		local bar = makeFxPart({
			Name = "Barrier_" .. i,
			Size = b.Size,
			CFrame = padCF * CFrame.new(b.Pos.X, -1.5, b.Pos.Z),
			Color = if i % 2 == 1 then Color3.fromRGB(255, 204, 48) else Color3.fromRGB(255, 138, 36),
			Parent = fxFolder,
		})
		TweenService:Create(bar, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			CFrame = padCF * CFrame.new(b.Pos),
		}):Play()
	end

	-- 2. Two hard-hat crew NPCs spawn & bounce
	local w1 = spawnWorker(fxFolder, padCF * CFrame.new(-7.2, 0, -5.8) * CFrame.Angles(0, math.rad(45), 0))
	local w2 = spawnWorker(fxFolder, padCF * CFrame.new(7.2, 0, -5.8) * CFrame.Angles(0, math.rad(-45), 0))

	task.spawn(function()
		for _ = 1, 6 do
			task.wait(0.26)
			if not fxFolder.Parent then
				break
			end
			for _, w in { w1, w2 } do
				local hat = w:FindFirstChild("HardHat") :: BasePart?
				if hat then
					hat.CFrame = hat.CFrame * CFrame.new(0, 0.28, 0)
					task.delay(0.12, function()
						if hat.Parent then
							hat.CFrame = hat.CFrame * CFrame.new(0, -0.28, 0)
						end
					end)
				end
			end
		end
	end)

	-- 3. At 1.8s, dust cloud burst as new machine swaps in
	task.delay(1.8, function()
		if fxFolder.Parent then
			playDustBurst(fxFolder, padCF, tier.AccentColor, celebratory)
		end
	end)

	-- 4. Remove crew & barriers after 3.6s
	Debris:AddItem(fxFolder, 3.6)
end

function ConstructionFxController.Start()
	if Started then
		return
	end
	Started = true

	local folder = Remotes.GetFolder()
	local ev = folder:WaitForChild(Remotes.EventNames.ConstructionFx) :: RemoteEvent
	ev.OnClientEvent:Connect(function(plotIndex: any, _poolId: any, _subId: any, tierId: any, instant: any)
		if type(plotIndex) ~= "number" then
			return
		end
		playConstructionAnimation(
			plotIndex,
			(if type(tierId) == "string" then tierId else "Normal") :: MachineConfig.TierId,
			instant == true
		)
	end)
end

return ConstructionFxController

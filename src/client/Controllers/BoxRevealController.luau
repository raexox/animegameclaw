--!strict
-- Client-side VFX & Audio API playback for the display-slot unboxing sequence:
--   1. Wait OpenDelaySeconds
--   2. Shake violently (as if something is trying to climb out)
--   3. Jump into the air, flip & spin open with a sparkly reveal + ring burst
--   4. Newly spawned display case scales from tiny -> full size with a spinning ease-in
-- All timings, curves, VFX sizes, colors, and sound IDs come from ReplicatedStorage.Shared.Modules.BoxRevealConfig.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local BoxRevealConfig = Shared.BoxRevealConfig
local FigureConfig = Shared.FigureConfig
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes

local SoundJuiceController = require(script.Parent:WaitForChild("SoundJuiceController"))

local BoxRevealController = {}
local Started = false

-- Plays a configurable Audio API sound (AudioPlayer -> Wire -> AudioEmitter at 3D world position)
local function playSoundAt(position: Vector3, def: BoxRevealConfig.SoundDef?)
	if not def or type(def.AssetId) ~= "string" or def.AssetId == "" then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "BoxRevealAudio"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = position
	anchor.Parent = Workspace

	local player = Instance.new("AudioPlayer")
	player.Asset = def.AssetId
	player.Volume = def.Volume or 0.8
	player.PlaybackSpeed = def.PlaybackSpeed or 1.0
	player.Parent = anchor

	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = anchor

	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = anchor

	pcall(function()
		player:Play()
	end)
	Debris:AddItem(anchor, 5)
end

local function findPadModel(showroom: Instance, floorNum: number, caseIdx: number, wantUnopened: boolean): Model?
	for _, child in showroom:GetChildren() do
		if
			child:IsA("Model")
			and child:GetAttribute("FloorNumber") == floorNum
			and child:GetAttribute("CaseIndex") == caseIdx
			and (child:GetAttribute("IsUnopenedBox") == true) == wantUnopened
		then
			return child
		end
	end
	return nil
end

local function playRevealSequence(payload: { [string]: any })
	local plotIndex = tonumber(payload.PlotIndex)
	local floorNum = tonumber(payload.FloorNumber) or 1
	local caseIdx = tonumber(payload.CaseIndex) or 1
	local figId = tostring(payload.FigureId or "")
	local fig = FigureConfig.GetById(figId)
	local tierId = MachineConfig.NormalizeTierId(if type(payload.TierId) == "string" then payload.TierId else nil)
	local rarityColor = BoxRevealConfig.Vfx.DefaultColor
	if tierId ~= "Normal" then
		rarityColor = MachineConfig.Tiers[tierId].PrimaryColor
	elseif BoxRevealConfig.Vfx.UseRarityColor and fig then
		local rarity = FigureConfig.Rarities[fig.Rarity]
		if rarity then
			rarityColor = rarity.Color
		end
	end

	local plots = Workspace:FindFirstChild("Plots")
	local plot = if plots and plotIndex then plots:FindFirstChild("Plot_" .. plotIndex) else nil
	local showroom = if plot then plot:FindFirstChild("Showroom") else nil
	if not showroom then
		return
	end

	local openDelay = tonumber(payload.OpenDelay) or BoxRevealConfig.Timing.OpenDelaySeconds
	local shakeDur = tonumber(payload.ShakeDuration) or BoxRevealConfig.Timing.ShakeDuration
	local jumpDur = tonumber(payload.JumpDuration) or BoxRevealConfig.Timing.JumpDuration
	local caseDur = tonumber(payload.CaseRevealDuration) or BoxRevealConfig.Timing.CaseRevealDuration

	-- Wait briefly for the server-replicated unopened box to appear on the pad
	local boxModel: Model? = nil
	local findStart = os.clock()
	while os.clock() - findStart < 2.0 do
		boxModel = findPadModel(showroom, floorNum, caseIdx, true)
		if boxModel then
			break
		end
		RunService.Heartbeat:Wait()
	end
	if not boxModel or not boxModel.Parent then
		return
	end

	local basePivot = (boxModel:GetAttribute("SlotCF") :: CFrame?) or boxModel:GetPivot()
	local baseScale = math.clamp(tonumber(boxModel:GetAttribute("FullScale")) or boxModel:GetScale(), 0.2, 2.5)
	local boxCenterPos = basePivot.Position + Vector3.new(0, 1.8, 0)

	-- Never allow unboxing animations to physically push or crush players
	for _, d in boxModel:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end

	-- 1. Idle wait before shaking begins
	local waitEnd = os.clock() + openDelay
	while os.clock() < waitEnd do
		if not boxModel.Parent then
			break
		end
		RunService.RenderStepped:Wait()
	end

	-- 2. Shake phase (as if something is trying to climb out)
	if boxModel.Parent and shakeDur > 0 then
		local shakeCfg = BoxRevealConfig.Shake
		local lastDust = 0
		playSoundAt(boxCenterPos, BoxRevealConfig.Sounds.Shake)
		local t0 = os.clock()
		while true do
			local elapsed = os.clock() - t0
			if elapsed >= shakeDur or not boxModel.Parent then
				break
			end
			local a = math.clamp(elapsed / shakeDur, 0, 1)
			local ramp = 0.45 + 0.55 * a -- grows more frantic near the jump!
			local posInt = shakeCfg.PositionIntensity * ramp
			local rotInt = math.rad(shakeCfg.RotationIntensityDeg * ramp)
			local wave = math.sin(elapsed * shakeCfg.Frequency * math.pi * 2)
			local wave2 = math.cos(elapsed * shakeCfg.Frequency * 1.37 * math.pi * 2)
			local offset = Vector3.new(wave * posInt, math.abs(wave2) * posInt * 0.45, wave2 * posInt * 0.7)
			local rot = CFrame.Angles(wave2 * rotInt, wave * rotInt * 0.5, wave * rotInt)
			boxModel:PivotTo(basePivot * CFrame.new(offset) * rot)

			if elapsed - lastDust >= shakeCfg.DustInterval then
				lastDust = elapsed
				SoundJuiceController.SpawnBurst(boxCenterPos, rarityColor, shakeCfg.DustCount, 1.6, 0.2, 0.35, 1.2)
			end
			RunService.RenderStepped:Wait()
		end
	end

	-- 3. Jump into the air, flip, and spin open with a cool sparkly reveal
	if boxModel.Parent and jumpDur > 0 then
		local jumpCfg = BoxRevealConfig.Jump
		playSoundAt(boxCenterPos, BoxRevealConfig.Sounds.Jump)
		local t0 = os.clock()
		local burstPos = basePivot.Position + Vector3.new(0, jumpCfg.Height + 1.4, 0)
		while true do
			local elapsed = os.clock() - t0
			if elapsed >= jumpDur or not boxModel.Parent then
				break
			end
			local a = math.clamp(elapsed / jumpDur, 0, 1)
			local arcY = 4 * jumpCfg.Height * a * (1 - a)
			local flipAngle = a * jumpCfg.Flips * math.pi * 2
			local spinAngle = a * jumpCfg.Spins * math.pi * 2
			local pop = if a > 0.72 then 1 + ((a - 0.72) / 0.28) * (jumpCfg.OpenSpinBurstScale - 1) else 1
			boxModel:ScaleTo(baseScale * pop)
			boxModel:PivotTo(
				basePivot
					* CFrame.new(0, arcY, 0)
					* CFrame.Angles(flipAngle, spinAngle, 0)
			)
			RunService.RenderStepped:Wait()
		end

		if boxModel.Parent then
			burstPos = boxModel:GetPivot().Position + Vector3.new(0, 1.2, 0)
			-- Hide the box locally right as it pops open
			for _, d in boxModel:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 1
				end
			end
		end

		local vfx = BoxRevealConfig.Vfx
		playSoundAt(burstPos, BoxRevealConfig.Sounds.OpenSparkle)
		SoundJuiceController.SpawnBurst(
			burstPos,
			rarityColor,
			vfx.SparkleCount,
			vfx.SparkleSpread,
			vfx.SparkleSize,
			vfx.SparkleDuration,
			2.0
		)
		SoundJuiceController.SpawnBurst(
			burstPos,
			vfx.SecondaryBurstColor,
			vfx.SecondaryBurstCount,
			vfx.SparkleSpread * 0.75,
			vfx.SparkleSize * 0.7,
			vfx.SparkleDuration * 0.85,
			2.2
		)
		SoundJuiceController.SpawnRing(
			basePivot.Position + Vector3.new(0, 0.25, 0),
			rarityColor,
			vfx.RingStartDiameter,
			vfx.RingEndDiameter,
			vfx.RingDuration
		)
	end

	-- 4. Wait for the server's newly revealed Display Case & spin-scale it from tiny -> full size
	local caseModel: Model? = nil
	local waitCaseStart = os.clock()
	while os.clock() - waitCaseStart < 3.0 do
		caseModel = findPadModel(showroom, floorNum, caseIdx, false)
		if caseModel then
			break
		end
		RunService.Heartbeat:Wait()
	end
	if not caseModel or not caseModel.Parent then
		return
	end

	local fullScale = math.clamp(tonumber(caseModel:GetAttribute("FullScale")) or caseModel:GetScale(), 0.2, 2.0)
	local fullPivot = (caseModel:GetAttribute("SlotCF") :: CFrame?) or caseModel:GetPivot()
	local cr = BoxRevealConfig.CaseReveal
	local startScale = math.max(0.02, fullScale * cr.StartScale)
	local maxSafeScale = fullScale * 1.12
	playSoundAt(fullPivot.Position + Vector3.new(0, 2.5, 0), BoxRevealConfig.Sounds.CaseSpawn)

	-- Keep all parts non-collidable during the spin/scale-in reveal so it can never push or crush players
	local savedCollide: { [BasePart]: boolean } = {}
	for _, d in caseModel:GetDescendants() do
		if d:IsA("BasePart") then
			if d.CanCollide and d.Name ~= "Pedestal" then
				savedCollide[d] = true
			end
			d.CanCollide = false
		end
	end

	local t0 = os.clock()
	while true do
		local elapsed = os.clock() - t0
		if elapsed >= caseDur or not caseModel.Parent then
			break
		end
		local a = math.clamp(elapsed / caseDur, 0, 1)
		local eased = TweenService:GetValue(a, cr.EasingStyle, cr.EasingDirection)
		local curScale = math.clamp(startScale + (fullScale - startScale) * eased, 0.02, maxSafeScale)
		local spinAngle = (1 - math.pow(1 - a, 3)) * cr.Spins * math.pi * 2
		caseModel:ScaleTo(curScale)
		caseModel:PivotTo(fullPivot * CFrame.Angles(0, spinAngle, 0))
		RunService.RenderStepped:Wait()
	end

	if caseModel.Parent then
		caseModel:ScaleTo(fullScale)
		caseModel:PivotTo(fullPivot)
		for part in savedCollide do
			if part.Parent then
				part.CanCollide = true
			end
		end
		playSoundAt(fullPivot.Position + Vector3.new(0, 2.5, 0), BoxRevealConfig.Sounds.RevealComplete)
	end
end

function BoxRevealController.Start()
	if Started then
		return
	end
	Started = true

	local folder = Remotes.GetFolder()
	local revealEvent = folder:WaitForChild(Remotes.EventNames.BoxRevealFx) :: RemoteEvent
	revealEvent.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			task.spawn(playRevealSequence, payload)
		end
	end)
end

return BoxRevealController

--!strict
-- Rock on the pad, launch the chest, then hand off to the case reveal.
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

local CrateOpening = require(script.Parent:WaitForChild("CrateOpening"))
local Theme = require(ReplicatedStorage.Shared.FwjelaaUI.FwjelaaUITheme)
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
	local variantId =
		MachineConfig.NormalizeVariantId(if type(payload.VariantId) == "string" then payload.VariantId else nil)
	local rarityColor = BoxRevealConfig.Vfx.DefaultColor
	if variantId ~= "Normal" then
		rarityColor = MachineConfig.Variants[variantId].PrimaryColor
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
	local boxCenterPos = boxModel:GetBoundingBox().Position
	local reduced = Theme.isReducedMotion()
	local start = os.clock()
	while boxModel.Parent and os.clock() - start < openDelay do
		RunService.RenderStepped:Wait()
	end

	if boxModel.Parent then
		local rock, jump = CrateOpening.bind(boxModel, basePivot, rarityColor, reduced)
		local shake = BoxRevealConfig.Shake
		local jumpCfg = BoxRevealConfig.Jump
		local vfx = BoxRevealConfig.Vfx
		local shakeStart = start + openDelay
		local jumpStart = shakeStart + shakeDur
		playSoundAt(boxCenterPos, BoxRevealConfig.Sounds.Shake)
		while boxModel.Parent and os.clock() < jumpStart do
			rock(math.clamp((os.clock() - shakeStart) / shakeDur, 0, 1), shake.Cycles, shake.RotationIntensityDeg)
			RunService.RenderStepped:Wait()
		end
		if boxModel.Parent then
			playSoundAt(boxCenterPos, BoxRevealConfig.Sounds.Jump)
		end
		local released, landed = false, false
		local pad = basePivot.Position + Vector3.yAxis * 0.16
		while boxModel.Parent and jumpDur > 0 do
			local a = math.clamp((os.clock() - jumpStart) / jumpDur, 0, 1)
			local tip = jump(a, jumpCfg)
			if not released and a >= jumpCfg.Release then
				released = true
				playSoundAt(tip, BoxRevealConfig.Sounds.OpenSparkle)
				SoundJuiceController.SpawnBurst(tip, vfx.SecondaryBurstColor, vfx.SecondaryBurstCount,
					vfx.SparkleSpread * 0.5, vfx.SparkleSize * 0.55, 0.34, 0.5)
			end
			if not landed and a >= jumpCfg.Impact then
				landed = true
				SoundJuiceController.SpawnBurst(pad, rarityColor, vfx.SparkleCount,
					vfx.SparkleSpread, vfx.SparkleSize, vfx.SparkleDuration, 2)
				SoundJuiceController.SpawnRing(pad, rarityColor, vfx.RingStartDiameter,
					vfx.RingEndDiameter, vfx.RingDuration)
			end
			if a >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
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

	-- Animate a client-only copy. Scaling the replicated case while its parts are arriving
	-- can leave those parts at inconsistent sizes when the animation scales back up.
	local originalCase = caseModel
	local fullScale = math.clamp(tonumber(originalCase:GetAttribute("FullScale")) or originalCase:GetScale(), 0.2, 2.0)
	local fullPivot = (originalCase:GetAttribute("SlotCF") :: CFrame?) or originalCase:GetPivot()
	local animatedCase = originalCase:Clone()
	animatedCase.Name = "CaseRevealPreview"
	animatedCase.Parent = Workspace
	caseModel = animatedCase

	local hiddenParts: { [BasePart]: number } = {}
	local hiddenGuis: { [BillboardGui]: boolean } = {}
	local function hideOriginal(descendant: Instance)
		if descendant:IsA("BasePart") then
			hiddenParts[descendant] = descendant.LocalTransparencyModifier
			descendant.LocalTransparencyModifier = 1
		elseif descendant:IsA("BillboardGui") then
			hiddenGuis[descendant] = descendant.Enabled
			descendant.Enabled = false
		end
	end
	for _, descendant in originalCase:GetDescendants() do
		hideOriginal(descendant)
	end
	local addedConnection = originalCase.DescendantAdded:Connect(hideOriginal)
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
		if elapsed >= caseDur or not caseModel.Parent or not originalCase.Parent then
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

	if caseModel.Parent and originalCase.Parent then
		caseModel:ScaleTo(fullScale)
		caseModel:PivotTo(fullPivot)
		for part in savedCollide do
			if part.Parent then
				part.CanCollide = true
			end
		end
		playSoundAt(fullPivot.Position + Vector3.new(0, 2.5, 0), BoxRevealConfig.Sounds.RevealComplete)
	end
	addedConnection:Disconnect()
	for part, transparency in hiddenParts do
		if part.Parent then
			part.LocalTransparencyModifier = transparency
		end
	end
	for gui, enabled in hiddenGuis do
		if gui.Parent then
			gui.Enabled = enabled
		end
	end
	animatedCase:Destroy()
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

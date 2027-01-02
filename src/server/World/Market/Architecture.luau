--!strict
local Kit = require(script.Parent.Kit)
local Gardens = require(script.Parent.Gardens)
local BuildKit = require(script.Parent.Parent.BuildKit)
local C, block = Kit.C, Kit.block
local cf, rot, v, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local quarter = math.pi/2
local A = {}
local gilt = rgb(231,163,75)
local bronze = rgb(72,40,48)
local tile = rgb(43,53,94)
local red = rgb(171,43,43)

function A.round(m: Instance, name: string, at: CFrame, height: number, diameter: number, color: Color3, solid: boolean?)
	return BuildKit.cylinder(m,name,height,diameter,at,color,{Collide=solid==true})
end

-- The prop has a bottom pivot. Seat the brass loop over the suspension point.
function A.lantern(m: Instance, at: CFrame, size: number, color: Color3)
	local height = 3.36*size
	local lamp = Gardens.place(m,"japanese lantern",at*cf(0,-height*0.94,0),height)
	lamp.Name = "FestivalLantern"
	for _,p in lamp:GetDescendants() do
		if p:IsA("MeshPart") and p.Material==Enum.Material.Neon then
			p.Color = color
		end
	end
end

function A.beam(m: Instance, name: string, base: CFrame, a: Vector3, b: Vector3, width: number, height: number, tint: Color3)
	local pose = CFrame.lookAt((a+b)/2,b)
	if name=="RollTile" or name=="Cord" or name=="Brace" then
		A.round(m,name,base*pose*rot(quarter,0,0),(b-a).Magnitude+0.08,width,tint)
		return
	end
	block(m,name,v(width,height,(b-a).Magnitude+0.04),base*pose,tint)
end

-- Split the roof skin on its longest edge. Both wedges put their outer face
-- on the same triangle plane and carry their thickness below it.
local function panel(m: Instance, base: CFrame, a: Vector3, b: Vector3, c: Vector3, tint: Color3)
	local ab,bc,ca = (a-b).Magnitude,(b-c).Magnitude,(c-a).Magnitude
	if ab>bc and ab>=ca then a,c=c,a elseif ca>bc then a,b=b,a end
	local axis = (c-b).Unit
	local foot = b+axis*(a-b):Dot(axis)
	local up = (a-foot).Unit
	for _,corner in {b,c} do
		local run = (foot-corner).Magnitude
		if run<0.01 then continue end
		local back = (foot-corner).Unit
		local right = up:Cross(back)
		local normal = if right.Y>0 then right else -right
		local pose = CFrame.fromMatrix((a+corner)/2-normal*0.24,right,up,back)
		BuildKit.part(m,"Slate",v(0.48,(a-foot).Magnitude,run),base*pose,tint,{Class="WedgePart",Collide=false})
	end
end

-- Four swept hips, narrowing from a raised corner to a level ridge.
function A.roof(parent: Instance, base: CFrame, x: number, z: number, topX: number, topZ: number, rise: number, tint: Color3)
	local m = Kit.model(parent,"SweptEaves")
	local stops = {0,0.39,0.72,1}
	local across = {-1,-0.68,0.68,1}
	local scale = math.min(1,x/27)
	local lift = 0.45*rise
	for side=0,3 do
		local frame = base*rot(0,quarter*side,0)
		local w,d,tw,td = x,z,topX,topZ
		if side%2==1 then w,d,tw,td=z,x,topZ,topX end
		local function point(u: number,t: number): Vector3
			local curl = math.max(0,(math.abs(u)-0.68)/0.32)
			local y = rise*t*t + lift*curl*(1-t)^2
			return v(u*(w+(tw-w)*t),y,-d+(d-td)*t)
		end
		for i=1,#across-1 do
			local u,r = across[i],across[i+1]
			local a,b = point(u,0),point(r,0)
			local edgeWidth = if i==2 then 0.75 else 0.81
			A.beam(m,"Fascia",frame,a-v(0,0.61,0),b-v(0,0.61,0),edgeWidth,1.04,red)
			local lip = (b-a).Unit*0.055
			A.beam(m,"GiltEdge",frame,a-v(0,0.16,0)-lip,b-v(0,0.16,0)+lip,edgeWidth+0.15,0.19,gilt)
			for j=1,#stops-1 do
				local t,k = stops[j],stops[j+1]
				local p,q,h,l = point(u,t),point(r,t),point(u,k),point(r,k)
				panel(m,frame,p,q,h,tint)
				panel(m,frame,h,q,l,tint)
				if i==1 then
					A.beam(m,"Hip",frame,p,h,(1.22-j*0.06)*scale,1.24*scale,red)
					A.beam(m,"HipCap",frame,p+v(0,0.6*scale,0),h+v(0,0.6*scale,0),(0.58-j*0.05)*scale,0.26*scale,gilt)
				end
			end
		end
		local corner = point(-1,0)
		local endPoint = corner+v(-1.7,1.25,-1.7)*scale
		A.beam(m,"Wing",frame,corner,endPoint,1.24*scale,1.26*scale,red)
		BuildKit.ball(m,"CornerBell",1.04*scale,frame*cf(endPoint),gilt,{Collide=false})
		-- Glazed tile ribs run down the uncurled center of each face.
		local count = math.floor(w/3.6)
		for i=-count,count do
			local u = 0.66*i/count
			for j=1,#stops-1 do
				A.beam(m,"RollTile",frame,point(u,stops[j]),point(u,stops[j+1]),0.36,0.36,tile:Lerp(tint,0.35))
			end
		end
	end
	block(m,"Ridge",v(2*topX+0.64,0.84,2*topZ+0.64),base*cf(0,rise,0),bronze)
	block(m,"Crown",v(2*topX+0.86,0.2,2*topZ+0.86),base*cf(0,rise+0.45,0),gilt)
end

return A

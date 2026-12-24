-- El puntero decide una sola acción. Un botón de golpe usa el blanco elegido o el más próximo.
local Combat = require(game:GetService("ReplicatedStorage").Shared.Config.Combat)
local Target={}
local locked
local pointerCache=setmetatable({},{__mode="k"})
local function valid(model)
 if not model or not model.Parent or not model.PrimaryPart then return false end
 local state=model:GetAttribute("State")
 return (model:GetAttribute("HP") or 0)>0 and state~="Rising" and state~="Dying" and state~="Clash"
end
local function gap(model,position)
 local delta=model.PrimaryPart.Position-position
 local size=model:GetAttribute("Size") or 4.5
 if math.abs(delta.Y)>size*2+6+Combat.Moves.Launcher.launchHeight then return math.huge end
 return math.max(0,Vector2.new(delta.X,delta.Z).Magnitude-size*.5)
end
function Target.pointer(input)
 local cached=pointerCache[input]
 if cached~=nil then return cached or nil end
 local camera=workspace.CurrentCamera
 local folder=workspace:FindFirstChild("CombatEnemies")
 if not camera or not folder then return nil end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 local excluded={}
 local character=game.Players.LocalPlayer.Character
 if character then table.insert(excluded,character) end
 params.FilterDescendantsInstances=excluded
 local ray=camera:ScreenPointToRay(input.Position.X,input.Position.Y)
 local hit=workspace:Raycast(ray.Origin,ray.Direction*200,params)
 local model=hit and hit.Instance
 while model and model~=workspace and model.Parent~=folder do model=model.Parent end
 if not model or model==workspace or not model:IsA("Model") or not model:HasTag("DrillEnemy") or not valid(model) then model=nil end
 pointerCache[input]=model or false
 task.defer(function() pointerCache[input]=nil end)
 return model
end
function Target.lock(model) locked=model end
function Target.reset() locked=nil end
function Target.reach()
 return Combat.ATTACK_RANGE_PLAYER+(Combat.AIM_SLACK or 0)
end
-- Distancia al borde, igual que en el servidor. No solicitamos daño al apuntar.
function Target.pick(position,cycle)
 local folder=workspace:FindFirstChild("CombatEnemies")
 if not folder then locked=nil return nil,math.huge,0 end
 local best,dist,count=nil,math.huge,0
 local list=if cycle then {} else nil
 local chosen=math.huge
 for _,m in folder:GetChildren() do
  if m:IsA("Model") and valid(m) then
   local d=gap(m,position)
   if d<=60 then
    count+=1
    if d<dist then best=m dist=d end
    if m==locked then chosen=d end
    if list then table.insert(list,m) end
   end
  end
 end
 if chosen==math.huge then locked=nil end
 if cycle and best then
  local index=table.find(list,locked or best) or 0
  locked=list[index%count+1]
  chosen=gap(locked,position)
 end
 if locked then return locked,chosen,count end
 return best,dist,count
end
return Target

import sys,os,json,time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import kit
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'push.py'),encoding='utf-8').read().split("a=sys.argv[1:]")[0].replace('Timer(100','Timer(580')
exec(src)
only=sys.argv[1:] or list(kit.K)
for name in only:
    if name=='perla': continue
    ops=[[o,[[round(float(x),5) for x in n]+[round(float(d),5)] for n,d in P]] for o,P in kit.K[name]]
    code='''local data=game:GetService("HttpService"):JSONDecode([=[%s]=])
local S=game.ReplicatedStorage.Shared
local f=S:FindFirstChild("GemKit") or Instance.new("Folder") f.Name="GemKit" f.Parent=S
local function solid(planes)
 local list={}
 for _,p in planes do local n=Vector3.new(p[1],p[2],p[3]) local b=Instance.new("Part") b.Anchored=true b.Size=Vector3.new(8,8,8)
  local side=math.abs(n.Y)>0.9 and Vector3.xAxis or Vector3.yAxis local r=n:Cross(side).Unit
  b.CFrame=CFrame.fromMatrix(n*(p[4]-4),r,n) b.Parent=workspace table.insert(list,b) end
 local first=table.remove(list,1) local out=first:IntersectAsync(list,Enum.CollisionFidelity.Box,Enum.RenderFidelity.Precise)
 first:Destroy() for _,b in list do b:Destroy() end out.Parent=workspace return out end
local plus,minus={},{} 
for _,op in data do table.insert(op[1]=="+" and plus or minus,solid(op[2])) end
local main=Instance.new("Part") main.Anchored=true main.Size=Vector3.new(.06,.06,.06) main.CFrame=CFrame.new(%s) main.Parent=workspace
if #plus>0 then local u=main:UnionAsync(plus,Enum.CollisionFidelity.Box,Enum.RenderFidelity.Precise) main:Destroy() for _,p in plus do p:Destroy() end main=u main.Parent=workspace end
if #minus>0 then local u=main:SubtractAsync(minus,Enum.CollisionFidelity.Box,Enum.RenderFidelity.Precise) main:Destroy() for _,p in minus do p:Destroy() end main=u end
main.Name="%s" main.UsePartColor=true main.Anchored=true main.CanCollide=false main.SmoothingAngle=0 main.CFrame=CFrame.new()
local old=f:FindFirstChild(main.Name) if old then old:Destroy() end main.Parent=f
return main.Name.." "..tostring(main.Size).." tri "..tostring(main.TriangleCount)'''%(json.dumps(ops),', '.join('%.4f'%x for x in kit.verts(kit.K[name][0][1]).mean(0)),name)
    r=rpc("tools/call",{"name":"execute_luau","arguments":{"code":code,"datamodel_type":"Edit","studio_id":SID}})
    lo,hi=kit.bbox(kit.K[name]); print(r.get("result",r.get("error")),[round(float(x),2) for x in hi-lo],flush=True)
t.cancel(); p.kill()

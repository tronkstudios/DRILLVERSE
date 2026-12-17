# uso: push.py ruta_local destino_en_el_place longitud_esperada(o "new") ...
import subprocess,json,sys,io,threading
EXE=r"C:\Users\josem\AppData\Local\Roblox\Versions\version-9b2d1d8c74404035\StudioMCP.exe"
SID="b2f47d2f-2559-422c-8814-d1053a38c763"
p=subprocess.Popen([EXE],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,encoding='utf-8')
n=0
def rpc(m,params,note=False):
    global n
    d={"jsonrpc":"2.0","method":m,"params":params}
    if not note: n+=1; d["id"]=n
    p.stdin.write(json.dumps(d)+"\n"); p.stdin.flush()
    if note: return
    while True:
        l=p.stdout.readline()
        if not l: raise SystemExit("cerrado")
        try: r=json.loads(l)
        except ValueError: continue
        if r.get("id")==n: return r
t=threading.Timer(100,p.kill); t.start()
rpc("initialize",{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"claude-push","version":"1"}})
rpc("notifications/initialized",{},True)
a=sys.argv[1:]
for f,dst,exp in zip(a[0::3],a[1::3],a[2::3]):
    src=io.open(f,encoding='utf-8',newline='').read().replace('\r\n','\n')
    assert ']=====]' not in src
    parent,name=dst.rsplit('.',1)
    code=f'''local src=[=====[
{src}]=====]
local ok,err=loadstring(src)
if not ok and not tostring(err):find("loadstring") then return "SINTAXIS {name}: "..tostring(err) end
local parent={parent}
local s=parent:FindFirstChild("{name}")
if "{exp}"=="new" then
 if s then return "YA EXISTE {name}" end
 s=Instance.new("{"Script" if ".server." in f else "ModuleScript"}") s.Name="{name}" s.Source=src s.Parent=parent
else
 if not s or #s.Source~={exp if exp!="new" else 0} then return "CAMBIADO {name} "..(s and #s.Source or -1) end
 s.Source=src
end
return "ok {name} "..#s.Source.." "..tostring(ok~=nil).." "..tostring(err)'''
    r=rpc("tools/call",{"name":"execute_luau","arguments":{"code":code,"datamodel_type":"Edit","studio_id":SID}})
    print(r.get("result",r.get("error")))
t.cancel(); p.kill()

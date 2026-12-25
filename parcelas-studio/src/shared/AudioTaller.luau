-- Banco local de audio para pruebas de Studio. En servidores normales solo se usan los IDs autorizados.
local clips = {}
local RunService = game:GetService("RunService")
if RunService:IsStudio() and RunService:IsClient() then
    local provider = game:GetService("ContentProvider")
    local path = "rbxasset://sounds/drillverse_arte_2412/"
    local audios = {}
    local function prepare(i,file)
        local s=Instance.new("Sound")
        s.SoundId=file or path..string.format("%02d.mp3",i)
        s.Volume=0
        s.Parent=game:GetService("SoundService")
        audios[i]=s
    end
    for i=1,32 do prepare(i) end
    -- Tanda del 25-12: van por nombre y en su carpeta (recursos/sonidos). Si faltan, suena lo de siempre.
    for _,name in {"denegado"} do prepare(name,"rbxasset://sounds/drillverse_tanda_2512/"..name..".mp3") end
    -- Sonidos propios (Config/Sonidos): se instalan todos juntos, así que con que cargue uno de estos basta. Se miran
    -- varios porque, con uno solo, si tardaba o faltaba justo ese se quedaba fuera el banco entero.
    local archivos=require(script.Parent.Config.SonidosArchivos)
    local testigos={archivos.PRUEBA,"venta","compra","nivel"}
    for _,name in testigos do prepare(name,archivos.CARPETA..name..".ogg") end
    local lista={} -- PreloadAsync solo mira la parte numerada de una tabla
    for _,s in audios do table.insert(lista,s) end
    local done=false
    task.spawn(function()
        pcall(function() provider:PreloadAsync(lista) end)
        done=true
    end)
    local function cargado(s) return s.IsLoaded or provider:GetAssetFetchStatus(s.SoundId)==Enum.AssetFetchStatus.Success end
    local limit=os.clock()+1.25
    while not done and os.clock()<limit do task.wait() end
    local propios={}
    for _,name in testigos do
        table.insert(propios,audios[name])
        audios[name]=nil
    end
    for i,s in audios do
        if cargado(s) then clips[i]=s.SoundId end
        s:Destroy()
    end
    local function mira()
        for _,s in propios do
            if cargado(s) then clips.propios=s.SoundId end
        end
    end
    mira()
    -- Si no ha contestado ninguno, se sigue mirando sin parar el arranque; mientras, suena la reserva. Config/Sonidos lo
    -- sabe por clips.propios.
    task.spawn(function()
        local hasta=os.clock()+60
        while not clips.propios and os.clock()<hasta do
            task.wait(.1)
            mira()
        end
        for _,s in propios do s:Destroy() end
    end)
end
return clips

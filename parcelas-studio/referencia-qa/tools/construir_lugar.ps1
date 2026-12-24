# Solo empaqueta los scripts de src. Para compilar los lugares usa Rojo.
# Uso: powershell -ExecutionPolicy Bypass -File tools\construir_lugar.ps1
param([string]$Salida)

$raiz = Split-Path -Parent $PSScriptRoot
if (-not $Salida) {
    $destino = Join-Path $raiz "builds"
    [IO.Directory]::CreateDirectory($destino) | Out-Null
    $Salida = Join-Path $destino "scripts-principal.rbxlx"
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:n = 0

function New-Item3D([string]$clase, [string]$nombre, [string]$fuente, [string]$hijos) {
	$script:n++
	$props = "<string name=`"Name`">$([Security.SecurityElement]::Escape($nombre))</string>"
	if ($fuente) {
		$cdata = $fuente.Replace("]]>", "]]]]><![CDATA[>")
		$props += "<ProtectedString name=`"Source`"><![CDATA[$cdata]]></ProtectedString>"
	}
	return "<Item class=`"$clase`" referent=`"RBX$($script:n)`"><Properties>$props</Properties>$hijos</Item>`n"
}

# Mismas reglas que Rojo: init.server.lua / init.client.lua convierten la carpeta en script.
function Convert-Carpeta([string]$ruta, [string]$nombre) {
	$hijos = ""
	$clase = "Folder"
	$fuente = ""
	foreach ($e in Get-ChildItem -LiteralPath $ruta | Sort-Object Name) {
		if ($e.PSIsContainer) { $hijos += Convert-Carpeta $e.FullName $e.Name; continue }
		if ($e.Extension -ne ".lua") { continue }
		$texto = [IO.File]::ReadAllText($e.FullName, $utf8)
		switch -Wildcard ($e.Name) {
			"init.server.lua" { $clase = "Script"; $fuente = $texto }
			"init.client.lua" { $clase = "LocalScript"; $fuente = $texto }
			"init.lua"        { $clase = "ModuleScript"; $fuente = $texto }
			default           { $hijos += New-Item3D "ModuleScript" $e.BaseName $texto "" }
		}
	}
	return New-Item3D $clase $nombre $fuente $hijos
}

$src = Join-Path $raiz "src"
$xml = "<roblox version=`"4`">`n"
$xml += New-Item3D "Workspace" "Workspace" "" ""
$xml += New-Item3D "Lighting" "Lighting" "" ""
$xml += New-Item3D "ReplicatedStorage" "ReplicatedStorage" "" (Convert-Carpeta (Join-Path $src "shared") "Shared")
$xml += New-Item3D "ServerScriptService" "ServerScriptService" "" (Convert-Carpeta (Join-Path $src "server") "Server")
$sps = New-Item3D "StarterPlayerScripts" "StarterPlayerScripts" "" (Convert-Carpeta (Join-Path $src "client") "Client")
$xml += New-Item3D "StarterPlayer" "StarterPlayer" "" $sps
$xml += "</roblox>`n"

[IO.File]::WriteAllText($Salida, $xml, $utf8)
Write-Output "Creado $Salida ($($script:n) instancias)"

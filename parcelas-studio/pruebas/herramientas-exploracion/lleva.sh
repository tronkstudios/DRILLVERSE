#!/bin/bash
# lleva.sh : copia mis archivos a la entrega y monta un ensayo sobre la última base del integrador
R="${DRILLVERSE_ENTORNO:?Define la carpeta del entorno}/Copias locales"; T="$R/entregas/claude-tanda-2512"; W="$R/claude-exploracion-2512"; E="$R/entregas/exploracion-2512"; P="$1"; B="${2:-fuentes-punto6}"
F="shared/ExploracionPiezas.luau shared/Config/Exploracion.luau server/Server/Services/ExploracionService.luau server/Server/Services/ExploracionHitos.luau client/Client/Controllers/ExploracionController.luau client/Client/Controllers/ExploracionGestos.luau client/Client/Controllers/ExploracionLuciernaga.luau"
Q="qa_exploracion.luau qa_exploracion_cuevas.luau qa_exploracion_cliente.lua exploracion_cliente.js exploracion_dobles.luau geometria.luau"
mkdir -p "$E/pruebas"; for f in $F; do mkdir -p "$E/src/$(dirname $f)"; cp "$W/src/$f" "$E/src/$f"; done; for f in $Q; do cp "$W/pruebas/$f" "$E/pruebas/$f"; done
if [ ! -d "$P" ]; then mkdir -p "$P"; cp -r "$T/$B/src" "$T/$B/pruebas" "$P/"; fi
for f in $F; do cp "$E/src/$f" "$P/src/$f"; done; for f in $Q; do cp "$E/pruebas/$f" "$P/pruebas/$f"; done

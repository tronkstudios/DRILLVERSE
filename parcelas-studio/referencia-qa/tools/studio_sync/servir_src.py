"""Sirve studio/src en localhost para copiarlo a una COPIA local del place abierta en Studio.

Uso (desde la raíz de qa-pr3):  py tools/studio_sync/servir_src.py [puerto]
Después, en Studio (copia local, nunca el original), se ejecuta tools/studio_sync/sincronizar.luau
desde la barra de comandos o execute_luau. Solo escucha en 127.0.0.1 y solo lee archivos.

manifest.json: lista de {file, path, class} donde path es la ruta en el árbol del juego
(separada por "/") y class el tipo de script. Las reglas son las de la exportación del place
(snapshots/revision-*/actual.project.json) más los scripts sueltos de audio, navidad y robots.
"""
import http.server
import json
import os
import socketserver
import sys
from functools import partial

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "studio", "src"))

# Borradores sin conectar (tutorial de Bujía anterior): no se copian para no duplicar guías.
# BujiaDialogue, Spotlight y Config/Tutorial sí se copian desde el 19-12: los usa BujiaGuia.
SKIP = {
    "client/Controllers/TutorialController.lua",
    "server/Services/TutorialService.lua",
}

FIXED = {
    "server/init.server.lua": ("ServerScriptService/Server", "Script"),
    "server/ComodidadAjustes.server.lua": ("ServerScriptService/ComodidadAjustes", "Script"),
    "server/DemoPreparada.server.lua": ("ServerScriptService/DemoPreparada", "Script"),
    "client/init.client.lua": ("StarterPlayer/StarterPlayerScripts/Client", "LocalScript"),
    "audio/Audio.client.lua": ("StarterPlayer/StarterPlayerScripts/Audio", "LocalScript"),
    "audio/AudioAjustes.server.lua": ("ServerScriptService/AudioAjustes", "Script"),
    "navidad/Config_Navidad.lua": ("ReplicatedStorage/Shared/Config/Navidad", "ModuleScript"),
    "navidad/Navidad.server.lua": ("ServerScriptService/Navidad", "Script"),
    "navidad/Decorado.lua": ("ServerScriptService/Navidad/Decorado", "ModuleScript"),
    "navidad/Navidad.client.lua": ("StarterPlayer/StarterPlayerScripts/Navidad", "LocalScript"),
    "robots/Robots.client.lua": ("StarterPlayer/StarterPlayerScripts/Robots", "LocalScript"),
}

PREFIX = {
    "shared/": "ReplicatedStorage/Shared/",
    "server/Services/": "ServerScriptService/Server/Services/",
    "client/Controllers/": "StarterPlayer/StarterPlayerScripts/Client/Controllers/",
    "client/Combat/": "StarterPlayer/StarterPlayerScripts/Client/Combat/",
}


def manifest():
    entries, skipped = [], []
    for folder, _, files in os.walk(ROOT):
        for name in files:
            rel = os.path.relpath(os.path.join(folder, name), ROOT).replace("\\", "/")
            if not rel.endswith(".lua"):
                continue
            if rel in SKIP:
                skipped.append(rel)
                continue
            if rel in FIXED:
                path, cls = FIXED[rel]
            else:
                for prefix, target in PREFIX.items():
                    if rel.startswith(prefix):
                        path, cls = target + rel[len(prefix):-4], "ModuleScript"
                        break
                else:
                    skipped.append(rel)
                    continue
            entries.append({"file": rel, "path": path, "class": cls})
    entries.sort(key=lambda e: e["path"])
    return {"entries": entries, "skipped": sorted(skipped)}


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path.split("?")[0] == "/manifest.json":
            body = json.dumps(manifest(), ensure_ascii=False).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        return super().do_GET()

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 34901
    handler = partial(Handler, directory=ROOT)
    with socketserver.TCPServer(("127.0.0.1", PORT), handler) as server:
        print(f"Sirviendo {ROOT} en http://127.0.0.1:{PORT}/ (Ctrl+C para parar)")
        server.serve_forever()

import os,sys
MINE='/mnt/project-files/misiones-robots/src'
BASE='/mnt/user-data/uploads/GitHub/Drillverse/src'
mods={
 'Shared/Config/Fields':BASE+'/shared/Config/Fields.lua',
 'Shared/Config/Drills':BASE+'/shared/Config/Drills.lua',
 'Shared/Config/Upgrades':BASE+'/shared/Config/Upgrades.lua',
 'Shared/Config/Miners':MINE+'/shared/Config/Miners.lua',
 'Shared/Config/Mine':MINE+'/shared/Config/Mine.lua',
 'Shared/Config/Quests':MINE+'/shared/Config/Quests.lua',
 'Shared/Config/Gacha':MINE+'/shared/Config/Gacha.lua',
 'Shared/Config/Legacy':MINE+'/shared/Config/Legacy.lua',
 'Shared/Config/Products':MINE+'/shared/Config/Products.lua',
 'Shared/Formulas':MINE+'/shared/Formulas.lua',
 'Shared/NumberFormat':BASE+'/shared/NumberFormat.lua',
 'Services/MissionService':MINE+'/server/Services/MissionService.lua',
 'Services/GachaService':MINE+'/server/Services/GachaService.lua',
 'Services/LegacyService':MINE+'/server/Services/LegacyService.lua',
}
out=[open('/mnt/project-files/misiones-robots/test/prelude.luau').read()]
for k,p in mods.items():
    out.append('MODULES["%s"] = function(script, game)\n%s\nend\n'%(k,open(p).read()))
out.append(open('/mnt/project-files/misiones-robots/test/tests.luau').read())
open('/mnt/project-files/misiones-robots/test/bundle.luau','w').write('\n'.join(out))

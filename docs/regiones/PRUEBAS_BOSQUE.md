# Pruebas en Play del Bosque Pedrusco

Copia: `snapshots/Bosque-Studio.rbxl` (copias con fecha en `snapshots/Bosque-2026-12-19_*.rbxl`).
Antes de Play: apunta «Studio en uso» en ESTADO y pon `ReplicatedStorage:SetAttribute("SaltarMenu", true)`
en Edit, salvo en la prueba del menú.

## 1. Comprobación automática (servidor)

En Play, ejecuta `tests/studio/bosque_play_check.luau` con execute_luau en el modelo **Server**.
Dice «OK» o la lista de lo que falta: aparición en el campamento, mostradores conectados,
Don Bellota como vendedor de la región 1, bocas con su aviso, salidas, Caja Fuerte, piezas del
PvE (PveCamp ×4, PveSafeSpawn, BrainbotTaller) y personaje dentro del bosque.

## 2. A mano, con controles reales (PC)

| # | Paso | Qué tiene que pasar |
|---|---|---|
| 1 | Entrar (con menú: JUGAR) | Aparece en el enlosado del campamento, mirando a la cantera. Ve el MAPA DEL BOSQUE al darse la vuelta. |
| 2 | Picar en la cantera | Rocas en los 6 sitios; se pican y llenan la mochila. Con la mochila llena, no deja picar y avisa. |
| 3 | VENDER (botón del HUD) | Viaja junto a Don Bellota; vender cobra y vuelan las monedas. |
| 4 | TALADROS (botón del HUD) | Viaja al Taller de Bujía; la tienda se abre y deja comprar. |
| 5 | Caminar a la boca 1 | El camino de tierra y los postes llevan a la boca; la flecha de la guía apunta a ella. |
| 6 | Entrar a la mina 1 | Es una cueva: se entra andando, sin aviso ni teletransporte, y dentro se pica. Al salir del campamento, el panel dice «Pradera Pedrusca» y hay corros de rocas por el prado. |
| 7 | Salir | El arco «AL BOSQUE» de la zona devuelve delante de la boca 1. |
| 8 | Boca 2 sin abrir | Candado «CERRADA»; el aviso dice qué falta. No deja entrar. |
| 9 | Caja Fuerte | La puerta abre la pantalla de la Caja Fuerte. |
| 10 | Robots | El mostrador de robots abre la tienda; comprar uno y verlo picar. |
| 11 | Renacer (si se llega) | Pantalla de renacer; tras renacer aparece en el campamento. |
| 12 | Bosque salvaje (sur) | Bichos en los 4 claros; cazar una oleada. Caer: vuelve al campamento sin perder nada. |
| 13 | Taller de Brainbots | El mostrador abre el taller; mejorar un Brainbot. |
| 14 | Navidad | Abeto con regalos, muñeco de nieve, guirnaldas en las bocas, nieve; sin tapar el enlosado. |
| 15 | Puertas cerradas | Valle de las Setas y Tierras de la Tormenta: candado y «CERRADO». |

## 3. Móvil (simulador) y rendimiento

- `StudioDeviceSimulatorService:SetDeviceAsync("iphone_7")`; al acabar, volver al de antes.
- Botones del HUD tocables; el mapa y los carteles se leen.
- Piezas cargadas en el cliente (meta ≤ 6.000 a la vez fuera del relieve) y fps en el
  campamento, en una boca y en el bosque salvaje.

## 4. Al acabar

Parar Play, borrar «Studio en uso», guardar copia con fecha y apuntar en ESTADO qué se probó
(PC, simulador; móvil real, mando y dos jugadores quedan sin probar si no se hicieron).

## Instalar junto con el mapa (avisos del 19-12, 14:36)

- Iconos: DrillShop, CombatController, GachaController, BrainbotController, CartelController, CartelesImagen, IconExtra, IconSprites. El cartel del mapa solo lleva `pinYou`: la imagen ya dibuja las minas.
- Sonidos: Shared.Firmas, Config.Assets, SoundController, RevealController, CrateOpening y Audio. Oír un mineral común, uno legendario y un tesoro.
- Combate: lista en `docs/combate-ninos/INFORME.md`. Pegar de lado y por la espalda, perder un choque, temblor en las zonas 2, 3 y 4.

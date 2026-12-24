-- Menú principal: sale una vez por entrada, justo después de la intro de logos y antes de jugar.
-- Pensado para un niño de 5 años que aún no lee bien: el título, Bujía saludando en el mundo de
-- verdad, un botón JUGAR enorme que late y dos botones redondos (música y sonido) con su icono.
-- No tiene temporizador: el niño decide cuándo jugar (puede estar esperando a un adulto).
-- No vuelve a salir al reaparecer. Mientras está abierto, el tutorial, la guía de Bujía, los premios
-- del día y la primera cámara esperan (miran IntroController.isRunning()).
local Menu = {}

Menu.Enabled = false -- josemi, 20-12: se entra directo a la plaza, sin pulsar JUGAR (true lo devuelve)
Menu.PlayInStudio = true -- ponlo a false para entrar directo al probar en Studio
-- Pruebas automáticas en Studio: el atributo SaltarMenu = true en ReplicatedStorage (antes de Play)
-- salta el menú sin tocar este archivo. En el juego publicado no tiene efecto.

Menu.Text = {
	title = "DRILLVERSE",
	play = "JUGAR",
	bubble = "¡Vamos a picar!", -- bocadillo de Bujía (adorno: el botón se entiende sin leer)
}

-- Contexto de música mientras el menú está abierto (Assets.Music.menu y Assets.MusicNavidad.menu).
Menu.Music = "menu"

-- Plano del menú: delante de Bujía, que sale a la derecha de la pantalla y deja la izquierda al
-- título y al botón. Distancias en studs.
Menu.Camera = {
	distance = 15, -- de la cámara a Bujía
	height = 2.5, -- la cámara un poco por encima de su cabeza
	lookSide = 5, -- se mira a un punto a su lado: así ella queda a la derecha
	fov = 55,
	sway = 0.6, -- vaivén lento de la cámara (studs); 0 lo quita. Con «reducir movimiento» no se mueve
	findSeconds = 6, -- lo que se espera a encontrar a Bujía antes de usar el plano de respaldo
	maxBujiaDistance = 300, -- solo se enfoca a una Bujía cercana al jugador
}

-- Tiempos en segundos.
Menu.Times = {
	fadeIn = 0.6, -- aparecen el título y el botón
	fadeToGame = 0.35, -- fundido a negro al pulsar JUGAR
	openGame = 0.5, -- el negro se abre ya en el juego
	pulse = 0.9, -- latido del botón JUGAR (medio ciclo)
	hint = 7, -- si no ha pulsado JUGAR en este tiempo, sale una mano que lo toca
	waitCharacter = 10, -- si al pulsar JUGAR aún no hay personaje, se espera como mucho esto
}

return Menu

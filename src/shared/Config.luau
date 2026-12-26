--!strict
-- Todo lo que querrás ajustar del juego está aquí.
local Config = {}

-- Crecimiento x10 SOLO dentro de Studio, para probar rápido. No afecta al juego publicado.
Config.MULTIPLICADOR_PRUEBA_STUDIO = 10

Config.PARCELAS = 10
Config.RADIO_PARCELAS = 290
Config.RADIO_OCEANO = 230
Config.NIVEL_AGUA = -4
Config.PESCA_RADIO_MIN = 190
Config.PESCA_RADIO_MAX = 258

Config.INVENTARIO_MAX = 60
Config.MASA_PARA_ROMPER = 1000
Config.VENTANA_PICADA = 1.6 -- segundos para reaccionar
Config.PICADA_PERFECTA = 0.5

Config.ETAPAS = {
	{ nombre = "Cría", masa = 0 },
	{ nombre = "Joven", masa = 100 },
	{ nombre = "Adulto", masa = 400 },
	{ nombre = "Coloso", masa = 1000 },
	{ nombre = "LEVIATÁN", masa = 3000 },
	{ nombre = "REY ABISAL", masa = 8000 },
}

Config.RAREZAS = {
	{ nombre = "Común", peso = 60, masa = 5, color = Color3.fromRGB(200, 210, 220), huevo = 0 },
	{ nombre = "Raro", peso = 25, masa = 14, color = Color3.fromRGB(80, 160, 255), huevo = 0 },
	{ nombre = "Épico", peso = 10, masa = 38, color = Color3.fromRGB(190, 90, 255), huevo = 0.02 },
	{ nombre = "Legendario", peso = 4, masa = 100, color = Color3.fromRGB(255, 185, 40), huevo = 0.12 },
	{ nombre = "Mítico", peso = 1, masa = 300, color = Color3.fromRGB(255, 70, 110), huevo = 0.4 },
}

-- Cada elemento vence al indicado en "vence".
Config.ELEMENTOS = {
	Fuego = { color = Color3.fromRGB(255, 95, 30), vence = "Hielo" },
	Hielo = { color = Color3.fromRGB(130, 225, 255), vence = "Abisal" },
	Abisal = { color = Color3.fromRGB(110, 50, 200), vence = "Trueno" },
	Trueno = { color = Color3.fromRGB(255, 225, 60), vence = "Veneno" },
	Veneno = { color = Color3.fromRGB(110, 230, 70), vence = "Fuego" },
} :: { [string]: { color: Color3, vence: string } }
Config.ORDEN_ELEMENTOS = { "Fuego", "Hielo", "Abisal", "Trueno", "Veneno" }
Config.COLOR_QUIMERA = Color3.fromRGB(255, 120, 220)

-- Criaturas. Las tres últimas salen de huevos ("peso" = probabilidad relativa).
-- "cria" y "lomo" son el color de recién nacida y de adulta: se mezclan al evolucionar.
export type Especie = {
	nombre: string, cria: Color3, lomo: Color3, vientre: Color3, aleta: Color3, placa: Color3, runa: Color3,
	crecimiento: number, cuernos: number, aletas: number, peso: number,
}
Config.ESPECIES = {
	Serpiente = {
		nombre = "Serpiente Abisal", crecimiento = 1, cuernos = 1, aletas = 1, peso = 0,
		cria = Color3.fromRGB(38, 196, 182), lomo = Color3.fromRGB(58, 56, 172), vientre = Color3.fromRGB(236, 232, 205),
		aleta = Color3.fromRGB(255, 176, 56), placa = Color3.fromRGB(38, 34, 118), runa = Color3.fromRGB(70, 240, 245),
	},
	Coral = {
		nombre = "Dragón de Coral", crecimiento = 1.25, cuernos = 1.5, aletas = 1.15, peso = 60,
		cria = Color3.fromRGB(255, 130, 140), lomo = Color3.fromRGB(196, 48, 82), vientre = Color3.fromRGB(255, 218, 190),
		aleta = Color3.fromRGB(255, 160, 90), placa = Color3.fromRGB(130, 24, 62), runa = Color3.fromRGB(255, 190, 120),
	},
	Glaciar = {
		nombre = "Titán Glaciar", crecimiento = 1.5, cuernos = 1.25, aletas = 1.4, peso = 30,
		cria = Color3.fromRGB(190, 232, 250), lomo = Color3.fromRGB(96, 150, 214), vientre = Color3.fromRGB(245, 250, 255),
		aleta = Color3.fromRGB(150, 225, 255), placa = Color3.fromRGB(58, 98, 168), runa = Color3.fromRGB(205, 248, 255),
	},
	Dorado = {
		nombre = "Leviatán Dorado", crecimiento = 2, cuernos = 1.8, aletas = 1.3, peso = 10,
		cria = Color3.fromRGB(255, 214, 96), lomo = Color3.fromRGB(222, 148, 26), vientre = Color3.fromRGB(255, 246, 205),
		aleta = Color3.fromRGB(255, 240, 160), placa = Color3.fromRGB(150, 88, 14), runa = Color3.fromRGB(255, 250, 190),
	},
} :: { [string]: Especie }
Config.ORDEN_ESPECIES = { "Coral", "Glaciar", "Dorado" }

Config.POSTURAS = { "Morder", "Embestir", "Defender" }
Config.RONDA = 3
Config.RONDAS_MAX = 12
Config.PREPARACION_BATALLA = 3
Config.HUEVO_POR_VICTORIA = 0.15

-- Escape: segundos desde T0. Servidor, trayectoria, cámara y efectos leen estos mismos valores.
Config.ESCAPE = {
	golpes = { 2.5, 4 }, -- embestidas que agrietan el cristal
	rotura = 5.5,
	impacto = 8.4, -- cae al océano: ola gigante
	salida = 11, -- vuelve a emerger
	rugido = 12.2,
	camara = 15.4,
	fin = 16,
}

-- Parcela en coordenadas locales: -Z mira al océano, +X es la derecha del jugador al aparecer.
Config.PARCELA = {
	suelo = 3, -- altura del césped
	acuario = Vector3.new(48, 22, 30),
	centroAcuario = Vector3.new(-34, 16, -7),
	camino = 8, -- X del camino y del muelle
	aparicion = Vector3.new(9, 3, 33),
	mirarA = Vector3.new(-2, 3, -20),
	muelleInicio = -40,
	muelleFin = -86,
}
Config.LARGO_MAX_ACUARIO = 42

-- Ángulos del decorado (grados). Las parcelas están cada 36° desde 0.
Config.ANGULO_ARCO = 90
Config.ANGULOS_CASCADA = { 18, 162 }

-- Sonidos: se prueba cada "id" en orden y se usa el primero que cargue.
-- Los rbxasset:// vienen con Roblox. Para usar los tuyos, pon "rbxassetid://NUMERO" el primero de la lista.
Config.SONIDOS = {
	picada = { ids = { "rbxasset://sounds/electronicpingshort.wav" }, volumen = 0.5, velocidad = 1 },
	agua = { ids = { "rbxasset://sounds/impact_water.mp3" }, volumen = 0.6, velocidad = 1 },
	lanzar = { ids = { "rbxasset://sounds/action_jump.mp3", "rbxasset://sounds/action_jump.ogg" }, volumen = 0.35, velocidad = 1.3 },
	ola = { ids = { "rbxasset://sounds/impact_water.mp3" }, volumen = 0.8, velocidad = 0.45 },
	-- Provisionales: Roblox no trae un rugido ni una rotura de cristal propios
	rugido = { ids = { "rbxasset://sounds/action_falling.mp3", "rbxasset://sounds/action_falling.ogg" }, volumen = 0.7, velocidad = 0.4, duracion = 2.2 },
	cristal = { ids = { "rbxasset://sounds/action_jump_land.mp3", "rbxasset://sounds/action_jump_land.ogg" }, volumen = 0.8, velocidad = 1.8 },
} :: { [string]: { ids: { string }, volumen: number, velocidad: number, duracion: number? } }

return Config

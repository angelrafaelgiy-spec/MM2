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
Config.ESPECIES = {
	Serpiente = { nombre = "Serpiente Abisal", lomo = Color3.fromRGB(25, 85, 120), vientre = Color3.fromRGB(150, 215, 205), crecimiento = 1, cuernos = 1, aletas = 1, peso = 0 },
	Coral = { nombre = "Dragón de Coral", lomo = Color3.fromRGB(205, 60, 85), vientre = Color3.fromRGB(255, 200, 160), crecimiento = 1.25, cuernos = 1.7, aletas = 1.3, peso = 60 },
	Glaciar = { nombre = "Titán Glaciar", lomo = Color3.fromRGB(215, 235, 250), vientre = Color3.fromRGB(110, 170, 230), crecimiento = 1.5, cuernos = 1.3, aletas = 1.9, peso = 30 },
	Dorado = { nombre = "Leviatán Dorado", lomo = Color3.fromRGB(235, 165, 30), vientre = Color3.fromRGB(255, 240, 170), crecimiento = 2, cuernos = 2.2, aletas = 1.6, peso = 10 },
} :: { [string]: { nombre: string, lomo: Color3, vientre: Color3, crecimiento: number, cuernos: number, aletas: number, peso: number } }
Config.ORDEN_ESPECIES = { "Coral", "Glaciar", "Dorado" }

Config.POSTURAS = { "Morder", "Embestir", "Defender" }
Config.RONDA = 3
Config.RONDAS_MAX = 12
Config.PREPARACION_BATALLA = 3
Config.HUEVO_POR_VICTORIA = 0.15

-- Cinemática de escape (segundos desde el inicio)
Config.ESCAPE = { rotura = 3, impacto = 5.4, camara = 9, fin = 9.6 }

-- Pon aquí tus IDs ("rbxassetid://..."). Vacío = sin sonido.
Config.SONIDOS = {
	picada = "rbxasset://sounds/electronicpingshort.wav",
	agua = "rbxasset://sounds/impact_water.mp3",
	rugido = "",
	cristal = "",
	ola = "",
}

return Config

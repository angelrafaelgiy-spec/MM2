--!strict
-- Lógica pura (sin instancias): se prueba en tests/reglas.luau
local Config = require(script.Parent.Config)
local Reglas = {}

function Reglas.datosNuevos()
	return {
		masa = 0,
		especie = "Serpiente",
		mutacion = "",
		dieta = {} :: { [string]: number },
		libre = false,
		inventario = {} :: { [string]: number },
		huevos = {} :: { [string]: number },
		coronas = 0,
		renacimientos = 0,
	}
end
export type Datos = typeof(Reglas.datosNuevos())

function Reglas.etapa(masa: number): number
	local n = 1
	for i, e in ipairs(Config.ETAPAS) do
		if masa >= e.masa then n = i end
	end
	return n
end

function Reglas.longitud(masa: number): number
	return math.min(13 + 1.05 * math.max(masa, 0) ^ 0.55, 150)
end

-- Mutación según la dieta: un elemento dominante, o Quimera si comió de todo.
function Reglas.mutacion(dieta: { [string]: number }): string
	local total, mejor, valor = 0, "", 0
	for _, e in ipairs(Config.ORDEN_ELEMENTOS) do
		local v = dieta[e] or 0
		total += v
		if v > valor then mejor, valor = e, v end
	end
	if total < 80 then return "" end
	return if valor / total >= 0.4 then mejor else "Quimera"
end

function Reglas.ventaja(a: string, b: string): number
	if a == "Quimera" then return 1.1 end
	local e = Config.ELEMENTOS[a]
	return if e and e.vence == b then 1.25 else 1
end

local VENCE = { Morder = "Embestir", Embestir = "Defender", Defender = "Morder" }

function Reglas.golpe(masaA: number, masaB: number, posA: string, posB: string, mutA: string, mutB: string): number
	local ratio = math.clamp(((masaA + 200) / (masaB + 200)) ^ 0.4, 0.65, 1.55)
	local postura = if VENCE[posA] == posB then 1.7 elseif VENCE[posB] == posA then 0.45 else 1
	return math.max(1, math.floor(14 * ratio * postura * Reglas.ventaja(mutA, mutB) + 0.5))
end

-- tirada en [0,1). "disponibles" son los índices de rareza que existen en el catálogo.
function Reglas.rareza(tirada: number, suerte: number, disponibles: { [number]: boolean }): number
	local total, ultimo = 0, 1
	local pesos: { number } = {}
	for i, r in ipairs(Config.RAREZAS) do
		local p = if disponibles[i] then r.peso * (1 + suerte * (i - 1)) else 0
		pesos[i] = p
		total += p
		if p > 0 then ultimo = i end
	end
	local x = tirada * total
	for i, p in ipairs(pesos) do
		if p > 0 and x < p then return i end
		x -= p
	end
	return ultimo
end

function Reglas.especieDeHuevo(tirada: number): string
	local x = tirada * 100
	for _, id in ipairs(Config.ORDEN_ESPECIES) do
		local p = Config.ESPECIES[id].peso
		if x < p then return id end
		x -= p
	end
	return Config.ORDEN_ESPECIES[1]
end

return Reglas

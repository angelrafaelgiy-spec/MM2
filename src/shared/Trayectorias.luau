--!strict
-- Posición de la cabeza de cada monstruo en función del tiempo del servidor.
-- Al ser determinista, todos los jugadores ven lo mismo sin gastar red.
local Config = require(script.Parent.Config)
local T = {}

local function suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

function T.parcela(i: number): CFrame
	local a = (i - 1) / Config.PARCELAS * 2 * math.pi
	local p = Vector3.new(math.cos(a), 0, math.sin(a)) * Config.RADIO_PARCELAS
	return CFrame.lookAt(p, Vector3.new(0, 0, 0))
end

T.TAMANO_ACUARIO = Vector3.new(64, 30, 34)
function T.centroAcuario(i: number): CFrame
	return T.parcela(i) * CFrame.new(0, 17, 12)
end

function T.acuario(i: number, t: number): Vector3
	local a = t * 0.5
	return (T.centroAcuario(i) * CFrame.new(math.cos(a) * 22, math.sin(t * 0.7) * 5, math.sin(a) * 9)).Position
end

function T.oceano(semilla: number, t: number): Vector3
	local r = 70 + (semilla % 5) * 24
	local a = t * 16 / r + semilla
	return Vector3.new(math.cos(a) * r, -12 + 18 * math.sin(t * 0.35 + semilla), math.sin(a) * r)
end

function T.puntoImpacto(i: number): Vector3
	return T.parcela(i).Position.Unit * 110 + Vector3.new(0, Config.NIVEL_AGUA, 0)
end

function T.escape(i: number, semilla: number, t0: number, t: number): Vector3
	local e = t - t0
	local E = Config.ESCAPE
	local centro = T.centroAcuario(i)
	if e < E.rotura then
		-- Tres embestidas contra el cristal: segundos 1, 2 y 3
		local k = math.max(0, math.cos((e % 1) * 2 * math.pi))
		local carga = (centro * CFrame.new(0, 0, 6 - 15 * k)).Position
		return T.acuario(i, t):Lerp(carga, suave(e / 0.7))
	end
	local a, b = (centro * CFrame.new(0, 0, -9)).Position, T.puntoImpacto(i)
	if e < E.impacto then
		local p = (e - E.rotura) / (E.impacto - E.rotura)
		return a:Lerp(b, p) + Vector3.new(0, 70 * 4 * p * (1 - p), 0)
	end
	local d = e - E.impacto
	local hundido = b - T.parcela(i).Position.Unit * math.min(d * 14, 40) - Vector3.new(0, 26 * suave(d / 1.5), 0)
	return hundido:Lerp(T.oceano(semilla, t), suave(d / (E.fin - E.impacto)))
end

function T.centroBatalla(puesto: number): Vector3
	local a = puesto * math.pi / 2 + math.pi / 4
	return Vector3.new(math.cos(a) * 95, 0, math.sin(a) * 95)
end

function T.batalla(puesto: number, lado: number, semilla: number, t0: number, t: number): Vector3
	local e = t - t0
	local r = Config.RONDA
	local k = 0
	if e > Config.PREPARACION_BATALLA + r / 2 then
		local f = ((e - Config.PREPARACION_BATALLA) % r)
		local d = math.min(f, r - f)
		k = math.exp(-(d / 0.4) ^ 2)
	end
	local a = e * 0.4 + (if lado == 2 then math.pi else 0)
	local radio = 42 - 30 * k
	local p = T.centroBatalla(puesto) + Vector3.new(math.cos(a) * radio, -1 + 9 * k, math.sin(a) * radio)
	return T.oceano(semilla, t):Lerp(p, suave(e / Config.PREPARACION_BATALLA))
end

return T

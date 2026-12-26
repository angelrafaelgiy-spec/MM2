--!strict
-- Posición de la cabeza de cada monstruo en función del tiempo del servidor.
-- Al ser determinista, todos los jugadores ven lo mismo sin gastar red.
local Config = require(script.Parent.Config)
local T = {}
local P = Config.PARCELA

local function suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
T.suave = suave

function T.parcela(i: number): CFrame
	local a = (i - 1) / Config.PARCELAS * 2 * math.pi
	local p = Vector3.new(math.cos(a), 0, math.sin(a)) * Config.RADIO_PARCELAS
	return CFrame.lookAt(p, Vector3.new(0, 0, 0))
end

T.TAMANO_ACUARIO = P.acuario
function T.centroAcuario(i: number): CFrame
	return T.parcela(i) * CFrame.new(P.centroAcuario)
end

-- Donde aparece el jugador, mirando a la vez a su criatura, al camino y al océano
function T.aparicion(i: number): CFrame
	local cf = T.parcela(i) * CFrame.new(P.aparicion)
	local meta = (T.parcela(i) * CFrame.new(P.mirarA)).Position
	return CFrame.lookAt(cf.Position, meta)
end

-- La cría nada en la esquina cercana al jugador; al crecer ocupa todo el acuario.
function T.acuario(i: number, t: number, largo: number): Vector3
	local k = suave((largo - 14) / 26)
	local a = t * (0.75 - 0.3 * k)
	local x = 9 * (1 - k) + math.cos(a) * (9 + 7 * k)
	local z = 6 * (1 - k) + math.sin(a) * (4.5 + 3.5 * k)
	local y = -1.5 + math.sin(t * 0.8) * (2.2 + 1.8 * k)
	return (T.centroAcuario(i) * CFrame.new(x, y, z)).Position
end

-- Mantiene un punto dentro del cristal con el margen indicado
function T.dentroAcuario(i: number, p: Vector3, margen: number): Vector3
	local c = T.centroAcuario(i)
	local l = (c:Inverse() * CFrame.new(p)).Position
	local h = P.acuario / 2
	local function lim(v: number, m: number): number
		m = math.max(m - margen, 0)
		return math.clamp(v, -m, m)
	end
	return (c * CFrame.new(lim(l.X, h.X), lim(l.Y, h.Y - 1), lim(l.Z, h.Z))).Position
end

function T.oceano(semilla: number, t: number): Vector3
	local r = 70 + (semilla % 5) * 24
	local a = t * 16 / r + semilla
	return Vector3.new(math.cos(a) * r, -12 + 18 * math.sin(t * 0.35 + semilla), math.sin(a) * r)
end

function T.puntoImpacto(i: number): Vector3
	return T.parcela(i).Position.Unit * 125 + Vector3.new(0, Config.NIVEL_AGUA, 0)
end

function T.escape(i: number, semilla: number, t0: number, t: number, largo: number): Vector3
	local e = t - t0
	local E = Config.ESCAPE
	local cf = T.parcela(i)
	local centro = T.centroAcuario(i)
	local afuera, lado = cf.Position.Unit, cf.RightVector
	if e < E.rotura then
		-- Anticipación: retrocede y embiste el cristal del lado del océano
		local k = 0
		for _, g in ipairs({ E.golpes[1], E.golpes[2], E.rotura }) do
			k = math.max(k, math.exp(-((e - g) / 0.25) ^ 2))
		end
		local carga = (centro * CFrame.new(0, 0, 6 - 12 * k)).Position
		return T.acuario(i, t, largo):Lerp(carga, suave((e - 0.8) / 1.1))
	end
	local a, b = (centro * CFrame.new(0, 0, -6)).Position, T.puntoImpacto(i)
	if e < E.impacto then
		local p = (e - E.rotura) / (E.impacto - E.rotura)
		return a:Lerp(b, p) + Vector3.new(0, 75 * 4 * p * (1 - p), 0)
	end
	-- Se hunde, cruza bajo el agua y vuelve a salir rugiendo
	local d = e - E.impacto
	local hundido = b - afuera * math.min(d * 16, 45) - Vector3.new(0, 24 * suave(d / 1.4), 0)
	local q = (e - E.salida) / 3
	local s = suave(q)
	local salto = b - afuera * 60 + lado * (70 * s) + Vector3.new(0, -24 + 56 * math.sin(math.clamp(q, 0, 1) * math.pi), 0)
	local p = hundido:Lerp(salto, suave((e - E.salida + 1) / 1.2))
	return p:Lerp(T.oceano(semilla, t), suave((e - E.salida - 2) / (E.fin - E.salida - 2)))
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

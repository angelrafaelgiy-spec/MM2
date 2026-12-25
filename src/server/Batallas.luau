--!strict
-- Combates por rondas: Morder > Embestir > Defender > Morder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Reglas = require(Compartido:WaitForChild("Reglas"))
local Batallas = {}

export type Luchador = {
	jugador: Player?, -- nil = bestia salvaje
	nombre: string,
	masa: number,
	mutacion: string,
	ficha: Instance, -- carpeta con los atributos que dibujan los clientes
	vida: number?,
	postura: string?,
	abandono: boolean?,
}

local ocupados: { [number]: boolean } = {}

function Batallas.hayPuesto(): boolean
	for i = 1, 4 do
		if not ocupados[i] then return true end
	end
	return false
end

function Batallas.elegir(l: Luchador, postura: any)
	if type(postura) == "string" and table.find(Config.POSTURAS, postura) then l.postura = postura end
end

-- Corre toda la batalla (se suspende). alTerminar(ganador, perdedor).
function Batallas.luchar(a: Luchador, b: Luchador, avisar: (Player, string, any) -> (), alTerminar: (Luchador, Luchador) -> ())
	local puesto = 0
	for i = 1, 4 do
		if not ocupados[i] then puesto = i; break end
	end
	if puesto == 0 then return end
	ocupados[puesto] = true
	local t0 = workspace:GetServerTimeNow()
	local ambos = { a, b }
	for lado, l in ipairs(ambos) do
		l.vida, l.postura = 100, nil
		l.ficha:SetAttribute("T0", t0)
		l.ficha:SetAttribute("Puesto", puesto)
		l.ficha:SetAttribute("Lado", lado)
		l.ficha:SetAttribute("Vida", 100)
		l.ficha:SetAttribute("Estado", "Batalla")
		if l.jugador then
			local rival = ambos[3 - lado]
			avisar(l.jugador, "BatallaInicio", { rival = rival.nombre, mutacion = rival.mutacion, t0 = t0 })
		end
	end
	task.wait(Config.PREPARACION_BATALLA)
	for ronda = 1, Config.RONDAS_MAX do
		for _, l in ipairs(ambos) do l.postura = nil end
		-- Espera absoluta para no desfasarse de la animación
		task.wait(math.max(0, t0 + Config.PREPARACION_BATALLA + ronda * Config.RONDA - workspace:GetServerTimeNow()))
		if a.abandono or b.abandono then break end
		local pa = a.postura or Config.POSTURAS[math.random(3)]
		local pb = b.postura or Config.POSTURAS[math.random(3)]
		local da = Reglas.golpe(a.masa, b.masa, pa, pb, a.mutacion, b.mutacion)
		local db = Reglas.golpe(b.masa, a.masa, pb, pa, b.mutacion, a.mutacion)
		a.vida, b.vida = math.max(0, a.vida :: number - db), math.max(0, b.vida :: number - da)
		a.ficha:SetAttribute("Vida", a.vida)
		b.ficha:SetAttribute("Vida", b.vida)
		if a.jugador then avisar(a.jugador, "BatallaRonda", { mia = pa, suya = pb, hago = da, recibo = db, miVida = a.vida, suVida = b.vida }) end
		if b.jugador then avisar(b.jugador, "BatallaRonda", { mia = pb, suya = pa, hago = db, recibo = da, miVida = b.vida, suVida = a.vida }) end
		if a.vida == 0 or b.vida == 0 then break end
	end
	local ganaA: boolean
	if a.abandono then ganaA = false
	elseif b.abandono then ganaA = true
	elseif a.vida ~= b.vida then ganaA = (a.vida :: number) > (b.vida :: number)
	else ganaA = math.random() < 0.5 end
	ocupados[puesto] = nil
	if ganaA then alTerminar(a, b) else alTerminar(b, a) end
end

return Batallas

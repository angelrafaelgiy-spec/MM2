--!strict
-- Autoridad del juego: el cliente solo pide acciones; aquí se valida todo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Reglas = require(Compartido:WaitForChild("Reglas"))
local Peces = require(Compartido:WaitForChild("Peces"))
local Datos = require(script.Parent:WaitForChild("Datos"))
local Mundo = require(script.Parent:WaitForChild("Mundo"))
local Batallas = require(script.Parent:WaitForChild("Batallas"))
local Cana = require(script.Parent:WaitForChild("Cana"))
local T = require(Compartido:WaitForChild("Trayectorias"))

type Pesca = { pica: number? }
type Sesion = {
	jugador: Player, datos: Reglas.Datos, guardable: boolean,
	parcela: Mundo.Parcela, ficha: Folder, estado: string,
	pesca: Pesca?, luchador: Batallas.Luchador?,
	retoDe: Player?, retoHasta: number, proximoReto: number,
	fichas: number, ultimaAccion: number,
}

local sesiones: { [Player]: Sesion } = {}
local azar = Random.new()
local multiplicador = if RunService:IsStudio() then Config.MULTIPLICADOR_PRUEBA_STUDIO else 1

Mundo.iniciar()
local fichas = Instance.new("Folder")
fichas.Name = "Monstruos"
fichas.Parent = workspace

local remotos = Instance.new("Folder")
remotos.Name = "Remotos"
local Accion = Instance.new("RemoteEvent")
Accion.Name = "Accion"
Accion.Parent = remotos
local Evento = Instance.new("RemoteEvent")
Evento.Name = "Evento"
Evento.Parent = remotos
remotos.Parent = ReplicatedStorage

local catalogo = Peces.catalogo()
local porRareza: { { string } } = {}
local disponibles: { [number]: boolean } = {}
for i in ipairs(Config.RAREZAS) do porRareza[i] = {} end
for id, pez in pairs(catalogo) do
	table.insert(porRareza[pez.rareza], id)
	disponibles[pez.rareza] = true
end

local function avisar(j: Player, tipo: string, datos: any)
	if j.Parent then Evento:FireClient(j, tipo, datos) end
end
local function mensaje(j: Player, texto: string)
	avisar(j, "Mensaje", texto)
end

local function actualizarRey()
	local rey: Sesion? = nil
	for _, s in pairs(sesiones) do
		if s.datos.coronas > 0 and (not rey or s.datos.coronas > rey.datos.coronas
			or (s.datos.coronas == rey.datos.coronas and s.datos.masa > rey.datos.masa)) then
			rey = s
		end
	end
	for _, s in pairs(sesiones) do
		local es = s == rey
		if es and not s.ficha:GetAttribute("Rey") then
			Evento:FireAllClients("Mensaje", "👑 " .. s.jugador.DisplayName .. " es el REY DEL OCÉANO")
		end
		s.ficha:SetAttribute("Rey", es)
	end
end

local function sincronizar(s: Sesion)
	local d = s.datos
	local f = s.ficha
	f:SetAttribute("Masa", d.masa)
	f:SetAttribute("Especie", d.especie)
	f:SetAttribute("Mutacion", d.mutacion)
	f:SetAttribute("Estado", s.estado)
	local ls = s.jugador:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Masa") :: IntValue).Value = math.floor(d.masa);
		(ls:FindFirstChild("Coronas") :: IntValue).Value = d.coronas
	end
	avisar(s.jugador, "Estado", {
		masa = d.masa, especie = d.especie, mutacion = d.mutacion, dieta = d.dieta, estado = s.estado,
		inventario = d.inventario, huevos = d.huevos, coronas = d.coronas, renacimientos = d.renacimientos,
	})
end

local function radio(j: Player): number?
	local c = j.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 then return nil end
	local p = c:GetPivot().Position
	return Vector3.new(p.X, 0, p.Z).Magnitude
end

local function enOrilla(j: Player): boolean
	local r = radio(j)
	return r ~= nil and r >= Config.PESCA_RADIO_MIN and r <= Config.PESCA_RADIO_MAX
end

local function contar(inv: { [string]: number }): number
	local n = 0
	for _, c in pairs(inv) do n += c end
	return n
end

local function darHuevo(s: Sesion)
	local id = Reglas.especieDeHuevo(azar:NextNumber())
	s.datos.huevos[id] = (s.datos.huevos[id] or 0) + 1
	Evento:FireAllClients("Mensaje", "🥚 ¡" .. s.jugador.DisplayName .. " consiguió un huevo de " .. Config.ESPECIES[id].nombre .. "!")
end

-- Sedal y flotador visibles para todo el servidor
local function boya(s: Sesion, fase: string, pez: string?)
	Evento:FireAllClients("Boya", { uid = s.jugador.UserId, fase = fase, pez = pez })
end

local acciones: { [string]: (Sesion, any) -> () } = {}

function acciones.Lanzar(s: Sesion)
	if s.pesca or s.estado == "Batalla" then return end
	if not enOrilla(s.jugador) then return mensaje(s.jugador, "Acércate a la orilla del océano para pescar") end
	if contar(s.datos.inventario) >= Config.INVENTARIO_MAX then return mensaje(s.jugador, "Cubo lleno: ¡alimenta a tu monstruo!") end
	local p: Pesca = { pica = nil }
	s.pesca = p
	avisar(s.jugador, "Lanzado", nil)
	boya(s, "lanzar")
	task.delay(azar:NextNumber(1.2, 3), function()
		if s.pesca ~= p then return end
		p.pica = os.clock()
		avisar(s.jugador, "Pica", nil)
		boya(s, "pica")
		task.delay(Config.VENTANA_PICADA + 0.5, function()
			if s.pesca == p then
				s.pesca = nil
				avisar(s.jugador, "Captura", { ok = false, texto = "Se escapó..." })
				boya(s, "fin")
			end
		end)
	end)
end

function acciones.Tirar(s: Sesion)
	local p = s.pesca
	if not p then return end
	s.pesca = nil
	local captura: string? = nil
	-- Pase lo que pase, todos recogen el sedal al acabar esta función
	task.defer(function() boya(s, "fin", captura) end)
	if not p.pica then return avisar(s.jugador, "Captura", { ok = false, texto = "¡Demasiado pronto!" }) end
	local reaccion = os.clock() - p.pica - math.min(s.jugador:GetNetworkPing() * 2, 0.4)
	if reaccion > Config.VENTANA_PICADA or not enOrilla(s.jugador) then
		return avisar(s.jugador, "Captura", { ok = false, texto = "Se escapó..." })
	end
	local perfecta = reaccion <= Config.PICADA_PERFECTA
	local suerte = 0.08 * (Reglas.etapa(s.datos.masa) - 1) + (if perfecta then 0.35 else 0) + (if s.ficha:GetAttribute("Rey") then 0.25 else 0)
	local r = Reglas.rareza(azar:NextNumber(), suerte, disponibles)
	local lista = porRareza[r]
	local id = lista[azar:NextInteger(1, #lista)]
	s.datos.inventario[id] = (s.datos.inventario[id] or 0) + 1
	captura = id
	avisar(s.jugador, "Captura", { ok = true, id = id, perfecta = perfecta })
	if azar:NextNumber() < Config.RAREZAS[r].huevo then darHuevo(s) end
	sincronizar(s)
end

function acciones.Alimentar(s: Sesion, cual: any)
	if s.estado ~= "Acuario" and s.estado ~= "Oceano" then return end
	local d = s.datos
	local c = s.jugador.Character
	if not c or not radio(s.jugador) then return end
	if s.estado == "Acuario" and (c:GetPivot().Position - s.parcela.cf.Position).Magnitude > 75 then
		return mensaje(s.jugador, "Ve junto a tu acuario para alimentarlo")
	end
	local comidos: { string } = {}
	local etapaAntes = Reglas.etapa(d.masa)
	local factor = multiplicador * Config.ESPECIES[d.especie].crecimiento * (1 + 0.1 * d.renacimientos)
	local function comer(id: string, n: number)
		local pez = catalogo[id]
		d.inventario[id] = if (d.inventario[id] or 0) > n then d.inventario[id] - n else nil :: any
		if not pez then return end -- pez que ya no existe en el juego
		local m = Config.RAREZAS[pez.rareza].masa * n
		d.masa += m * factor
		d.dieta[pez.elemento] = (d.dieta[pez.elemento] or 0) + m * multiplicador
		for _ = 1, math.min(n, 8 - #comidos) do table.insert(comidos, id) end
	end
	if cual == "TODO" then
		for id, n in pairs(table.clone(d.inventario)) do comer(id, n) end
	elseif type(cual) == "string" and (d.inventario[cual] or 0) > 0 then
		comer(cual, 1)
	end
	if #comidos == 0 then return mensaje(s.jugador, "No tienes peces: ¡ve a pescar!") end
	Evento:FireAllClients("Comer", { ficha = s.ficha.Name, desde = c:GetPivot().Position, peces = comidos })

	local etapa = Reglas.etapa(d.masa)
	if etapa > etapaAntes then
		Evento:FireAllClients("Mensaje", "🦈 El monstruo de " .. s.jugador.DisplayName .. " ahora es " .. Config.ETAPAS[etapa].nombre)
	end
	-- La mutación se decide al subir de etapa, o en cuanto hay dieta suficiente la primera vez
	if etapa > etapaAntes or d.mutacion == "" then
		local m = Reglas.mutacion(d.dieta)
		if m ~= d.mutacion then
			d.mutacion = m
			avisar(s.jugador, "Mutacion", m)
		end
	end
	sincronizar(s)
	actualizarRey()
end

function acciones.Romper(s: Sesion)
	if s.estado ~= "Acuario" then return end
	if s.datos.masa < Config.MASA_PARA_ROMPER then return mensaje(s.jugador, "Tu monstruo aún es demasiado pequeño") end
	s.estado = "Rompiendo"
	s.datos.libre = true
	local t0 = workspace:GetServerTimeNow() + 0.3 -- margen para que llegue a todos
	s.ficha:SetAttribute("T0", t0)
	sincronizar(s)
	Evento:FireAllClients("Escape", { ficha = s.ficha.Name, dueno = s.jugador.UserId, nombre = s.jugador.DisplayName, parcela = s.parcela.indice, t0 = t0 })
	task.delay(0.3 + Config.ESCAPE.rotura, function()
		if sesiones[s.jugador] == s then Mundo.cristalRoto(s.parcela, true) end
	end)
	task.delay(0.3 + Config.ESCAPE.fin, function()
		if sesiones[s.jugador] == s then
			s.estado = "Oceano"
			sincronizar(s)
		end
	end)
end

function acciones.Incubar(s: Sesion, id: any)
	if type(id) ~= "string" or (s.estado ~= "Oceano" and s.estado ~= "Acuario") then return end
	local d = s.datos
	local n = d.huevos[id]
	if not Config.ESPECIES[id] or not n or n < 1 then return end
	d.huevos[id] = if n > 1 then n - 1 else nil :: any
	d.especie, d.masa, d.mutacion, d.dieta, d.libre = id, 0, "", {}, false
	d.renacimientos += 1
	s.estado = "Acuario"
	Mundo.cristalRoto(s.parcela, false)
	sincronizar(s)
	actualizarRey()
	Evento:FireAllClients("Mensaje", "🐣 Nació un " .. Config.ESPECIES[id].nombre .. " en el acuario de " .. s.jugador.DisplayName)
end

local function luchadorDe(s: Sesion): Batallas.Luchador
	return { jugador = s.jugador, nombre = s.jugador.DisplayName, masa = s.datos.masa, mutacion = s.datos.mutacion, ficha = s.ficha }
end

local function pelear(s: Sesion, rival: Sesion?)
	if not Batallas.hayPuesto() then return mensaje(s.jugador, "Todas las arenas están ocupadas, espera un momento") end
	local a: Batallas.Luchador = luchadorDe(s)
	local b: Batallas.Luchador
	if rival then
		b = luchadorDe(rival)
	else
		local f = Instance.new("Folder")
		f.Name = "Bestia" .. s.jugador.UserId
		local masa = s.datos.masa * azar:NextNumber(0.6, 1.05)
		local mut = Config.ORDEN_ELEMENTOS[azar:NextInteger(1, #Config.ORDEN_ELEMENTOS)]
		f:SetAttribute("Dueno", "Bestia Salvaje")
		f:SetAttribute("Especie", "Serpiente")
		f:SetAttribute("Mutacion", mut)
		f:SetAttribute("Masa", masa)
		f:SetAttribute("Semilla", azar:NextInteger(20, 40))
		f:SetAttribute("Parcela", 1)
		f:SetAttribute("Estado", "Oceano")
		f.Parent = fichas
		b = { jugador = nil, nombre = "Bestia Salvaje", masa = masa, mutacion = mut, ficha = f :: Instance } :: Batallas.Luchador
	end
	local participantes: { [Batallas.Luchador]: Sesion } = { [a] = s }
	if rival then participantes[b] = rival end
	for l, x in pairs(participantes) do
		if x.pesca then boya(x, "fin") end
		x.estado, x.luchador, x.pesca, x.retoDe = "Batalla", l, nil, nil
	end
	task.spawn(Batallas.luchar, a, b, avisar, function(gana: Batallas.Luchador, pierde: Batallas.Luchador)
		for l, x in pairs(participantes) do
			x.luchador = nil
			if sesiones[x.jugador] == x then
				x.estado = "Oceano"
				local premio = 0
				if l == gana then
					premio = math.floor(math.min(pierde.masa * 0.05, 200))
					x.datos.masa += premio
					if rival then x.datos.coronas += 1 end
					if azar:NextNumber() < Config.HUEVO_POR_VICTORIA then darHuevo(x) end
				end
				avisar(x.jugador, "BatallaFin", { gane = l == gana, premio = premio, corona = rival ~= nil })
				sincronizar(x)
			end
		end
		if not rival then b.ficha:Destroy() end
		actualizarRey()
	end)
	-- luchar() ya fijó T0/Puesto/Lado; ahora se avisa a cada cliente del nuevo estado
	for _, x in pairs(participantes) do sincronizar(x) end
end

function acciones.Bestia(s: Sesion)
	if s.estado ~= "Oceano" then return mensaje(s.jugador, "Primero libera a tu monstruo en el océano") end
	pelear(s, nil)
end

function acciones.Retar(s: Sesion, userId: any)
	if type(userId) ~= "number" then return end
	if s.estado ~= "Oceano" then return mensaje(s.jugador, "Primero libera a tu monstruo en el océano") end
	if os.clock() < s.proximoReto then return mensaje(s.jugador, "Espera un poco antes de retar otra vez") end
	local j = Players:GetPlayerByUserId(userId)
	local r = j and sesiones[j]
	if not r or r == s or r.estado ~= "Oceano" then return mensaje(s.jugador, "Ese monstruo no está disponible") end
	if r.retoDe and os.clock() < r.retoHasta then return mensaje(s.jugador, "Ya tiene otro reto pendiente") end
	s.proximoReto = os.clock() + 15
	r.retoDe, r.retoHasta = s.jugador, os.clock() + 15
	avisar(r.jugador, "Reto", { nombre = s.jugador.DisplayName, masa = s.datos.masa })
	mensaje(s.jugador, "Reto enviado a " .. r.jugador.DisplayName)
end

function acciones.Responder(s: Sesion, acepta: any)
	local de = s.retoDe
	s.retoDe = nil
	if not de or os.clock() > s.retoHasta + 1 then return end
	local r = sesiones[de]
	if not r then return end
	if acepta ~= true then return mensaje(de, s.jugador.DisplayName .. " rechazó el reto") end
	if s.estado == "Oceano" and r.estado == "Oceano" then
		pelear(r, s)
	else
		mensaje(s.jugador, "El rival ya no está disponible")
	end
end

function acciones.Postura(s: Sesion, p: any)
	if s.luchador then Batallas.elegir(s.luchador, p) end
end

function acciones.Listo(s: Sesion)
	sincronizar(s)
end

Accion.OnServerEvent:Connect(function(j: Player, nombre: any, dato: any)
	local s = sesiones[j]
	if not s or type(nombre) ~= "string" then return end
	-- Límite: ráfaga de 10 acciones, 6 por segundo sostenidas
	local ahora = os.clock()
	s.fichas = math.min(10, s.fichas + (ahora - s.ultimaAccion) * 6)
	s.ultimaAccion = ahora
	if s.fichas < 1 then return end
	s.fichas -= 1
	local f = acciones[nombre]
	if f then f(s, dato) end
end)

local entrando: { [Player]: boolean } = {}
local function entrar(j: Player)
	if entrando[j] or sesiones[j] then return end
	entrando[j] = true
	local parcela = Mundo.asignar(j)
	if not parcela then
		(j :: any):Kick("No quedan acuarios libres en este servidor. Limita los jugadores a " .. Config.PARCELAS .. ".")
		entrando[j] = nil
		return
	end
	j.RespawnLocation = parcela.aparicion
	local function colocar(c: Model)
		task.wait(0.1)
		if c.Parent then c:PivotTo(T.aparicion(parcela.indice) * CFrame.new(0, 3.2, 0)) end
		Cana.dar(c)
	end
	j.CharacterAdded:Connect(colocar)
	if j.Character then task.spawn(colocar, j.Character) end

	local datos, guardable = Datos.cargar(j.UserId)
	entrando[j] = nil
	if not j.Parent then return Mundo.liberar(parcela) end

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, n in ipairs({ "Masa", "Coronas" }) do
		local v = Instance.new("IntValue")
		v.Name = n
		v.Parent = ls
	end
	ls.Parent = j

	local f = Instance.new("Folder")
	f.Name = "M" .. j.UserId
	f:SetAttribute("Dueno", j.DisplayName)
	f:SetAttribute("UserId", j.UserId)
	f:SetAttribute("Parcela", parcela.indice)
	f:SetAttribute("Semilla", parcela.indice)
	local s: Sesion = {
		jugador = j, datos = datos, guardable = guardable, parcela = parcela, ficha = f,
		estado = if datos.libre then "Oceano" else "Acuario",
		pesca = nil, luchador = nil, retoDe = nil, retoHasta = 0, proximoReto = 0,
		fichas = 10, ultimaAccion = os.clock(),
	}
	if not Config.ESPECIES[datos.especie] then datos.especie = "Serpiente" end
	sesiones[j] = s
	Mundo.cristalRoto(parcela, datos.libre)
	sincronizar(s)
	f.Parent = fichas
	actualizarRey()
end

local function salir(j: Player)
	local s = sesiones[j]
	if not s then return end
	sesiones[j] = nil
	if s.luchador then s.luchador.abandono = true end
	Mundo.liberar(s.parcela)
	s.ficha:Destroy()
	actualizarRey()
	if s.guardable then Datos.guardar(j.UserId, s.datos) end
end

Players.PlayerAdded:Connect(entrar)
Players.PlayerRemoving:Connect(salir)
for _, j in ipairs(Players:GetPlayers()) do task.spawn(entrar, j) end

task.spawn(function()
	while true do
		task.wait(120)
		for _, s in pairs(table.clone(sesiones)) do
			if s.guardable and sesiones[s.jugador] == s then Datos.guardar(s.jugador.UserId, s.datos) end
		end
	end
end)

game:BindToClose(function()
	for _, s in pairs(sesiones) do
		if s.guardable then task.spawn(Datos.guardar, s.jugador.UserId, s.datos) end
	end
	-- Incluye los guardados de quienes acaban de salir
	local limite = os.clock() + 25
	while Datos.pendientes > 0 and os.clock() < limite do task.wait(0.1) end
end)

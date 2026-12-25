-- Ejecuta los scripts reales de servidor y cliente sobre un motor simulado (no es Roblox:
-- no hay física, red ni render). Detecta errores de ejecución y de flujo.
-- Uso: rojo build -o juego.rbxlx && lune run tests/simulacion juego.rbxlx [fotogramas.json | ""] [propios]
local fs, luau, roblox, process, serde =
	require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/process"), require("@lune/serde")
local Vector3 = roblox.Vector3
-- CFrame.lookAt de lune devuelve la rotación traspuesta; esta versión equivale a la de Roblox
local CFrame = table.clone(roblox.CFrame)
CFrame.lookAt = function(p, q, arriba)
	local z = (p - q).Unit
	local x = (arriba or Vector3.yAxis):Cross(z).Unit
	local y = z:Cross(x)
	return roblox.CFrame.new(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
local game = roblox.deserializePlace(fs.readFile(process.args[1]))
local workspace = game:GetService("Workspace")

-- Planificador con reloj virtual: determinista y mucho más rápido que el tiempo real
local reloj, cola, fallos = 0, {}, {}
local function reanudar(co, ...)
	local ok, e = coroutine.resume(co, ...)
	if not ok then
		local m = tostring(e) .. "\n" .. debug.traceback(co)
		table.insert(fallos, m)
		print("FALLO:", m)
	end
end
local function proteger(f, ...) reanudar(coroutine.create(f), ...) end
local function programar(t, f) table.insert(cola, { t = reloj + math.max(t, 0), f = f }) end
local tareas = {
	wait = function(t)
		local co = coroutine.running()
		programar(t or 0, function() reanudar(co, t) end)
		return coroutine.yield()
	end,
	spawn = proteger,
	delay = function(t, f) programar(t, function() proteger(f) end) end,
}
local function correr(cond)
	while not cond() and #cola > 0 do
		local m = 1
		for i, e in cola do if e.t < cola[m].t then m = i end end
		local e = table.remove(cola, m)
		reloj = math.max(reloj, e.t)
		e.f()
	end
end
local function senal()
	local s = { l = {} }
	function s:Connect(f)
		local c = {}
		s.l[c] = f
		function c:Disconnect() s.l[c] = nil end
		return c
	end
	s.Once, s.Wait = s.Connect, function() end
	function s.Fire(_, ...) for _, f in table.clone(s.l) do proteger(f, ...) end end
	return s
end
local n, senales, extra = 0, {}, {}
local function id(o)
	local x = o:GetAttribute("SimId")
	if not x then n += 1; x = n; o:SetAttribute("SimId", n) end
	return x
end
local function senalDe(o, nombre)
	local k = id(o) .. nombre
	senales[k] = senales[k] or senal()
	return senales[k]
end
local function evento(clase, nombre) roblox.implementProperty(clase, nombre, function(o) return senalDe(o, nombre) end) end
local function prop(clase, nombre, def)
	roblox.implementProperty(clase, nombre, function(o)
		local v = extra[id(o) .. nombre]
		return if v == nil then def else v
	end, function(o, v) extra[id(o) .. nombre] = v end)
end
for _, e in { { "Players", "PlayerAdded" }, { "Players", "PlayerRemoving" }, { "Player", "CharacterAdded" }, { "RemoteEvent", "OnServerEvent" },
	{ "RemoteEvent", "OnClientEvent" }, { "RunService", "Heartbeat" }, { "GuiButton", "Activated" }, { "Instance", "ChildAdded" }, { "Instance", "ChildRemoved" }, { "Instance", "Destroying" } } do
	evento(e[1], e[2])
end
prop("Player", "Character"); prop("Player", "RespawnLocation"); prop("Player", "DisplayName", "Tester"); prop("Players", "LocalPlayer")
prop("Workspace", "CurrentCamera"); prop("BasePart", "AssemblyLinearVelocity", Vector3.zero)
local function met(c, m, f) roblox.implementMethod(c, m, f) end
met("Instance", "WaitForChild", function(o, k) return o:FindFirstChild(k) or error("Falta " .. o.Name .. "." .. k) end)
met("Instance", "GetAttributeChangedSignal", function(o, a) return senalDe(o, "attr_" .. a) end)
met("DataModel", "IsLoaded", function() return true end)
met("DataModel", "BindToClose", function() end)
met("RunService", "IsStudio", function() return true end)
local pasos = {}
met("RunService", "BindToRenderStep", function(_, k, p, f) pasos[k] = { p = p, f = f } end)
met("RunService", "UnbindFromRenderStep", function(_, k) pasos[k] = nil end)
met("DataStoreService", "GetDataStore", function() error("sin API") end)
met("TweenService", "Create", function(_, o, _, t) return { Play = function() for k, v in t do if k == "Position" then o.CFrame = o.CFrame.Rotation + v else o[k] = v end end end } end)
met("Workspace", "GetServerTimeNow", function() return reloj + 1e6 end)
met("Workspace", "BulkMoveTo", function(_, ps, cs) for i, p in ps do p.CFrame = cs[i] end end)
met("Terrain", "FillCylinder", function() end); met("Terrain", "FillBall", function() end)
met("Player", "GetNetworkPing", function() return 0.05 end)
met("Model", "GetExtentsSize", function(o)
	local m = Vector3.one * 0.1
	for _, d in o:GetDescendants() do if d:IsA("BasePart") then m = m:Max(d.Size) end end
	return m
end)
local function pivote(o) return if o:IsA("BasePart") then o.CFrame else (extra[id(o) .. "piv"] or CFrame.new()) end
met("PVInstance", "GetPivot", pivote)
met("PVInstance", "PivotTo", function(o, cf)
	local d = cf * pivote(o):Inverse()
	for _, p in o:GetDescendants() do if p:IsA("BasePart") then p.CFrame = d * p.CFrame end end
	extra[id(o) .. "piv"] = cf
end)
met("Model", "GetBoundingBox", function(o) return pivote(o), Vector3.one end)
met("Model", "GetScale", function() return 1 end)
met("Model", "ScaleTo", function(o, k) for _, p in o:GetDescendants() do if p:IsA("BasePart") then p.Size *= k end end end)

local function copia(x)
	if type(x) ~= "table" then return x end
	local r = {}
	for k, v in x do r[k] = copia(v) end
	return r
end
local jugador = roblox.Instance.new("Player")
-- Siempre la misma referencia: aquí dos lecturas del árbol dan objetos distintos como clave de tabla
met("Players", "GetPlayers", function() return { jugador } end)
local recibidos = {}
local function alCliente(o, tipo, d)
	recibidos[tipo] = { d = copia(d), n = (if recibidos[tipo] then recibidos[tipo].n else 0) + 1 }
	if tipo == "Mensaje" then print("  »", d) end
	o.OnClientEvent:Fire(tipo, copia(d))
end
local jugador2 = roblox.Instance.new("Player")
local recibidos2 = {}
met("Players", "GetPlayerByUserId", function(_, u) return if u == 42 then jugador elseif u == 77 then jugador2 else nil end)
met("RemoteEvent", "FireClient", function(o, j, t, d)
	if j == jugador2 then recibidos2[t] = { d = copia(d) } else alCliente(o, t, d) end
end)
met("RemoteEvent", "FireAllClients", alCliente)
met("RemoteEvent", "FireServer", function(o, ...) o.OnServerEvent:Fire(jugador, ...) end)

local mods = {}
local env = { game = game, workspace = workspace, task = tareas, warn = print, Instance = roblox.Instance, Enum = roblox.Enum }
env.CFrame = CFrame
for _, k in { "Vector3", "Vector2", "Color3", "UDim", "UDim2", "NumberRange", "ColorSequence" } do env[k] = roblox[k] end
env.math = setmetatable({ noise = function(a, b) return math.noise(a, b) end }, { __index = math })
env.os = { clock = function() return reloj end, time = os.time }
env.TweenInfo = { new = function() return {} end }
env.Random = { new = function(s) local r = if s then s else 1234; math.randomseed(r)
	return { NextNumber = function(_, a, b) return if a then a + (b - a) * math.random() else math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end }
local function cargar(s)
	local e = table.clone(env); e.script = s
	return luau.load(s.Source, { debugName = s.Name, environment = e })
end
env.require = function(s)
	local k = s:GetFullName()
	if not mods[k] then mods[k] = { cargar(s)() } end
	return mods[k][1]
end

-- Mundo mínimo
local camara = roblox.Instance.new("Camera")
camara.Parent = workspace
workspace.CurrentCamera = camara
local Players = game:GetService("Players")
jugador.Name, jugador.DisplayName, jugador.UserId = "Tester", "Tester", 42
local gui = roblox.Instance.new("PlayerGui"); gui.Parent = jugador
jugador.Parent = Players
Players.LocalPlayer = jugador
local pers = roblox.Instance.new("Model"); pers.Name = "Tester"
local raiz = roblox.Instance.new("Part"); raiz.Name, raiz.Size = "HumanoidRootPart", Vector3.new(2, 5, 1); raiz.Parent = pers
local h = roblox.Instance.new("Humanoid"); h.Health = 100; h.Parent = pers
pers.Parent = workspace
jugador.Character = pers

local acabado, fotos = false, {}
local function principal()
local Pescados = game.ReplicatedStorage.Pescados
if process.args[3] == "propios" then
	local function pez(clase, nombre, padre, tam, atributos)
		local o = roblox.Instance.new(clase)
		o.Name = nombre
		local p = if clase == "Part" then o else roblox.Instance.new("Part")
		p.Name, p.Size = if clase == "Part" then nombre else "Handle", Vector3.new(1, 1, tam)
		if p ~= o then p.Parent = o; roblox.Instance.new("Script").Parent = o end
		for k, v in atributos or {} do o:SetAttribute(k, v) end
		o.Parent = padre
	end
	local sub = roblox.Instance.new("Folder"); sub.Name = "MÍTICO"; sub.Parent = Pescados
	pez("Model", "Ballena", sub, 9)
	pez("Model", "Payaso", Pescados, 2, { Rareza = "raro", Elemento = "Fuego" })
	pez("Tool", "Trucha", Pescados, 3)
	pez("Part", "Sardina", Pescados, 1)
	local P = env.require(game.ReplicatedStorage.Compartido.Peces)
	local c = P.catalogo()
	assert(c.Ballena.rareza == 5 and c.Payaso.rareza == 2 and c.Payaso.elemento == "Fuego")
	assert(c.Sardina.rareza == 1 and c.Trucha.rareza > 1 and c["Tiburón Magma"] == nil)
	for id in c do
		local m = P.modelo(id, 4)
		assert(m.ClassName == "Model" and m:FindFirstChildWhichIsA("Script", true) == nil and m:FindFirstChildWhichIsA("BasePart", true).Anchored)
	end
end
-- Datos de partida: el jugador 1 tiene un huevo; el 2 ya tiene un monstruo libre
local Reglas = env.require(game.ReplicatedStorage.Compartido.Reglas)
env.require(game.ServerScriptService.Leviathan.Datos).cargar = function(u)
	local d = Reglas.datosNuevos()
	if u == 42 then d.huevos.Dorado = 1 else d.masa, d.libre = 1500, true end
	return d, false
end

print("== Servidor"); cargar(game.ServerScriptService.Leviathan.Principal)()
tareas.wait(0.3)
-- La ficha entra después del cliente para que solo se registre una vez (vía ChildAdded)
local ficha = workspace.Monstruos:GetChildren()[1]
ficha.Parent = nil
print("== Cliente"); cargar(game.StarterPlayer.StarterPlayerScripts.LeviathanCliente.Principal)()
ficha.Parent = workspace.Monstruos

local monstruos, vistos, attrs = workspace.Monstruos, {}, {}
local anterior = reloj
local function fotograma()
	local ahora = reloj
	local dt = math.max(ahora - anterior, 1e-3)
	anterior = ahora
	local hay = {}
	for _, f in monstruos:GetChildren() do
		hay[f.Name] = true
		if not vistos[f.Name] then vistos[f.Name] = f; monstruos.ChildAdded:Fire(f) end
		for _, a in { "Especie", "Mutacion", "Rey" } do
			local k = f.Name .. a
			if attrs[k] ~= f:GetAttribute(a) then attrs[k] = f:GetAttribute(a); f:GetAttributeChangedSignal(a):Fire() end
		end
	end
	for k, f in vistos do if not hay[k] then vistos[k] = nil; monstruos.ChildRemoved:Fire(f) end end
	game:GetService("RunService").Heartbeat:Fire(dt)
	local orden = {}
	for _, p in pasos do table.insert(orden, p) end
	table.sort(orden, function(a, b) return a.p < b.p end)
	for _, p in orden do proteger(p.f, dt) end
end
local vivo = true
tareas.spawn(function() while vivo do fotograma() tareas.wait(1 / 30) end end)

local function comps(cf) return { cf:GetComponents() } end
local function foto(nombre, vista)
	if (process.args[2] or "") == "" then return end
	local ps = {}
	for _, o in workspace:GetDescendants() do
		if o:IsA("BasePart") and o.ClassName ~= "Terrain" and o.Transparency < 0.98 then
			local m = o:FindFirstChildOfClass("SpecialMesh")
			local forma = if m or (o.ClassName == "Part" and o.Shape == roblox.Enum.PartType.Ball) then "esfera" elseif o.ClassName == "WedgePart" then "cuna" else "caja"
			table.insert(ps, { c = comps(o.CFrame), s = { o.Size.X, o.Size.Y, o.Size.Z }, r = { o.Color.R, o.Color.G, o.Color.B }, t = o.Transparency, f = forma, n = o.Material == roblox.Enum.Material.Neon })
		end
	end
	table.insert(fotos, { nombre = nombre, partes = ps, cam = comps(vista or camara.CFrame), fov = camara.FieldOfView })
end

local Accion = game.ReplicatedStorage.Remotos.Accion
local T = env.require(game.ReplicatedStorage.Compartido.Trayectorias)
local function estado() return recibidos.Estado.d end
local function hasta(cond, max, que)
	local t = reloj
	while not cond() do
		if reloj - t > max then error("Tiempo agotado: " .. que) end
		tareas.wait(0.03)
	end
end
local function cuenta(k) return if recibidos[k] then recibidos[k].n else 0 end

hasta(function() return recibidos.Estado ~= nil end, 3, "estado inicial")
assert(estado().estado == "Acuario")
local parcela = T.parcela(1)

-- Validaciones del servidor
pers:PivotTo(parcela * CFrame.new(0, 5, 20))
Accion:FireServer("Lanzar"); Accion:FireServer("Romper"); Accion:FireServer("Bestia"); Accion:FireServer("Incubar", "Coral")
Accion:FireServer("Alimentar", {}); Accion:FireServer({}); Accion:FireServer("Retar", "x"); Accion:FireServer("Responder", true)
tareas.wait(0.2)
assert(cuenta("Lanzado") == 0 and estado().estado == "Acuario" and estado().masa == 0, "el servidor aceptó algo inválido")
tareas.wait(2)

print("== Pescar y alimentar")
local lances = 0
while estado().masa < 1000 do
	pers:PivotTo(parcela * CFrame.new(0, 5, -55))
	local c, p = cuenta("Captura"), cuenta("Pica")
	Accion:FireServer("Lanzar")
	hasta(function() return cuenta("Pica") > p end, 5, "picada")
	Accion:FireServer("Tirar")
	hasta(function() return cuenta("Captura") > c end, 3, "captura")
	assert(recibidos.Captura.d.ok)
	lances += 1
	if lances % 3 == 0 then
		pers:PivotTo(parcela * CFrame.new(0, 5, -20))
		Accion:FireServer("Alimentar", "TODO")
		tareas.wait(0.4)
		assert(next(estado().inventario) == nil)
		if lances == 3 then
			tareas.wait(2)
			foto("1-cria", CFrame.lookAt((parcela * CFrame.new(20, 14, -50)).Position, T.centroAcuario(1).Position))
		end
	end
end
print("  lances (x10 de prueba):", lances)
tareas.wait(3)
foto("2-coloso-acuario", CFrame.lookAt((parcela * CFrame.new(24, 14, -54)).Position, T.centroAcuario(1).Position))

print("== Romper el acuario")
Accion:FireServer("Romper")
hasta(function() return recibidos.Escape ~= nil end, 2, "escape")
local t0 = recibidos.Escape.d.t0
for _, f in { { 2.15, "3-embestida" }, { 3.3, "4-rotura" }, { 4.3, "5-salto" }, { 5.9, "6-impacto" }, { 7.3, "7-ola" } } do
	hasta(function() return workspace:GetServerTimeNow() >= t0 + f[1] end, 10, f[2])
	foto(f[2])
end
hasta(function() return estado().estado == "Oceano" end, 12, "océano")
assert(camara.CameraType == roblox.Enum.CameraType.Custom, "la cámara no volvió al jugador")
assert(workspace.Parcelas.Parcela1.Frente.Transparency == 1)

print("== Batalla")
Accion:FireServer("Bestia")
hasta(function() return cuenta("BatallaRonda") >= 1 end, 12, "ronda")
assert(estado().estado == "Batalla")
Accion:FireServer("Postura", "Morder")
foto("8-batalla", CFrame.lookAt(T.centroBatalla(0) + Vector3.new(45, 32, 60), T.centroBatalla(0)))
hasta(function() return recibidos.BatallaFin ~= nil end, 45, "fin de batalla")
tareas.wait(0.2)
assert(estado().estado == "Oceano" and #monstruos:GetChildren() == 1)

print("== Duelo entre jugadores")
jugador2.Name, jugador2.DisplayName, jugador2.UserId = "Rival", "Rival", 77
jugador2.Parent = Players
Players.PlayerAdded:Fire(jugador2)
tareas.wait(0.3)
Accion:FireServer("Retar", 77)
tareas.wait(0.1)
assert(recibidos2.Reto, "el reto no llegó")
Accion.OnServerEvent:Fire(jugador2, "Responder", true)
recibidos.BatallaFin = nil
tareas.wait(0.1)
assert(estado().estado == "Batalla" and recibidos2.Estado.d.estado == "Batalla")
hasta(function() return recibidos.BatallaFin ~= nil end, 45, "fin del duelo")
tareas.wait(0.1)
local gane = recibidos.BatallaFin.d.gane
assert(recibidos2.BatallaFin.d.gane ~= gane)
assert(estado().coronas + recibidos2.Estado.d.coronas == 1)
assert(monstruos[if gane then "M42" else "M77"]:GetAttribute("Rey") == true)
-- Si el rival se va en mitad del duelo, gana quien se queda
Accion:FireServer("Retar", 77)
tareas.wait(0.1)
Accion.OnServerEvent:Fire(jugador2, "Responder", true)
recibidos.BatallaFin = nil
tareas.wait(4)
jugador2.Parent = nil
Players.PlayerRemoving:Fire(jugador2)
hasta(function() return recibidos.BatallaFin ~= nil end, 10, "abandono")
assert(recibidos.BatallaFin.d.gane)

print("== Incubar")
tareas.wait(0.2)
Accion:FireServer("Incubar", "Dorado")
tareas.wait(0.2)
assert(estado().especie == "Dorado" and estado().masa == 0 and estado().estado == "Acuario" and estado().huevos.Dorado == nil)
assert(workspace.Parcelas.Parcela1.Frente.CanCollide)

print("== Salida del jugador")
Players.PlayerRemoving:Fire(jugador)
tareas.wait(0.3)
assert(#monstruos:GetChildren() == 0 and workspace.Parcelas.Parcela1.Frente.Transparency == 0.75)
vivo = false
acabado = true
end

proteger(principal)
correr(function() return acabado or #fallos > 0 end)
if (process.args[2] or "") ~= "" then fs.writeFile(process.args[2], serde.encode("json", fotos)) end
print(if acabado and #fallos == 0 then "SIMULACIÓN OK" else "SIMULACIÓN CON FALLOS")
process.exit(if acabado and #fallos == 0 then 0 else 1)

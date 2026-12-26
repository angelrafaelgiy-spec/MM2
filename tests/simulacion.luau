-- Ejecuta los scripts reales de servidor y cliente sobre un motor simulado (no es Roblox:
-- no hay física, red ni render). Detecta errores de ejecución y de flujo.
-- Uso: rojo build -o juego.rbxlx && lune run tests/simulacion juego.rbxlx [fotogramas.json | ""] [propios | muerte | ritmo]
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
	defer = function(f) programar(0, function() proteger(f) end) end,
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
	{ "RemoteEvent", "OnClientEvent" }, { "RunService", "Heartbeat" }, { "RunService", "Stepped" }, { "Humanoid", "Died" }, { "GuiButton", "Activated" }, { "Instance", "ChildAdded" }, { "Instance", "ChildRemoved" }, { "Instance", "Destroying" } } do
	evento(e[1], e[2])
end
prop("Player", "Character"); prop("Player", "RespawnLocation"); prop("Player", "DisplayName", "Tester"); prop("Players", "LocalPlayer")
prop("Workspace", "CurrentCamera"); prop("Camera", "CameraSubject"); prop("BasePart", "AssemblyLinearVelocity", Vector3.zero)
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
met("ContentProvider", "PreloadAsync", function(_, l, f) for _, o in l do o.TimeLength = 1; f(o.SoundId, roblox.Enum.AssetFetchStatus.Success) end end)
met("Sound", "Play", function() end)
met("ParticleEmitter", "Emit", function() end)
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
camara.CameraType, camara.FieldOfView = roblox.Enum.CameraType.Custom, 70
camara.ViewportSize = roblox.Vector2.new(844, 390)
local Players = game:GetService("Players")
jugador.Name, jugador.DisplayName, jugador.UserId = "Tester", "Tester", 42
local gui = roblox.Instance.new("PlayerGui"); gui.Parent = jugador
jugador.Parent = Players
Players.LocalPlayer = jugador
local pers = roblox.Instance.new("Model"); pers.Name = "Tester"
local function miembro(nombre, tam, pos, color)
	local p = roblox.Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Anchored = nombre, tam, CFrame.new(pos), color, true
	p.Parent = pers
end
miembro("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, roblox.Color3.fromRGB(255, 130, 40))
miembro("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.7, 0), roblox.Color3.fromRGB(245, 205, 160))
miembro("Pelo", Vector3.new(1.35, 0.5, 1.35), Vector3.new(0, 2.3, 0.05), roblox.Color3.fromRGB(110, 66, 40))
miembro("LeftHand", Vector3.new(0.9, 2, 0.9), Vector3.new(-1.45, 0, 0), roblox.Color3.fromRGB(245, 245, 250))
miembro("RightHand", Vector3.new(0.9, 0.9, 2), Vector3.new(1.45, 0.4, -0.7), roblox.Color3.fromRGB(245, 205, 160))
miembro("LegL", Vector3.new(0.95, 2, 0.95), Vector3.new(-0.5, -2, 0), roblox.Color3.fromRGB(40, 48, 70))
miembro("LegR", Vector3.new(0.95, 2, 0.95), Vector3.new(0.5, -2, 0), roblox.Color3.fromRGB(40, 48, 70))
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

local modo = process.args[3] or ""
local Cfg = env.require(game.ReplicatedStorage.Compartido.Config)
if modo == "ritmo" then Cfg.MULTIPLICADOR_PRUEBA_STUDIO = 1 end
-- Dos arranques seguidos: el segundo sustituye al primero, sin duplicar nada
local MundoM = env.require(game.ServerScriptService.Leviathan.Mundo)
MundoM.iniciar()
local function censo()
	local k = 0
	for _, o in workspace:GetDescendants() do if o:IsA("BasePart") then k += 1 end end
	return k
end
local antes = censo()
MundoM.iniciar()
assert(censo() == antes and #MundoM.parcelas == 10, "el mundo se duplica al reiniciar")
for _, g in { { "Parcela1", workspace.Parcelas.Parcela1 }, { "Decorado", workspace.Decorado } } do
	local k = 0
	for _, o in g[2]:GetDescendants() do if o:IsA("BasePart") then k += 1 end end
	print("  piezas en " .. g[1] .. ":", k)
end
print("  piezas del mundo:", antes, "| luces LagunaX:", #game:GetService("Lighting"):GetChildren())

print("== Servidor"); cargar(game.ServerScriptService.Leviathan.Principal)()
tareas.wait(0.3)
-- La ficha entra después del cliente para que solo se registre una vez (vía ChildAdded)
local ficha = workspace.Monstruos:GetChildren()[1]
ficha.Parent = nil
print("== Cliente"); cargar(game.StarterPlayer.StarterPlayerScripts.LeviathanCliente.Principal)()
ficha.Parent = workspace.Monstruos

local fuera = -99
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
	game:GetService("RunService").Stepped:Fire(reloj, dt)
	local mia = monstruos:FindFirstChild("M42")
	local mod = camara:FindFirstChild("M42")
	if mia and mod and mia:GetAttribute("Estado") == "Acuario" then -- ¿algo atraviesa el cristal?
		local T = env.require(game.ReplicatedStorage.Compartido.Trayectorias)
		local inv, medio = T.centroAcuario(1):Inverse(), T.TAMANO_ACUARIO / 2
		for _, o in mod:GetChildren() do
			if o:IsA("BasePart") then
				local l = inv * o.CFrame
				local p, a, b, c = l.Position, l.RightVector * o.Size.X / 2, l.UpVector * o.Size.Y / 2, l.LookVector * o.Size.Z / 2
				fuera = math.max(fuera, math.abs(p.X) + math.abs(a.X) + math.abs(b.X) + math.abs(c.X) - medio.X,
					math.abs(p.Y) + math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y) - medio.Y, math.abs(p.Z) + math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z) - medio.Z)
			end
		end
	end
end
local vivo = true
tareas.spawn(function() while vivo do fotograma() tareas.wait(1 / 30) end end)

local function comps(cf) return { cf:GetComponents() } end
local function ud(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
local function col(c) return { c.R, c.G, c.B } end
local function arbol(o)
	local n = { clase = o.ClassName, hijos = {} }
	for _, h in o:GetChildren() do
		if h:IsA("GuiObject") then table.insert(n.hijos, arbol(h))
		elseif h.ClassName == "UICorner" then n.radio = h.CornerRadius.Offset + h.CornerRadius.Scale * 40
		elseif h.ClassName == "UIListLayout" then n.lista = h.Padding.Offset
		elseif h.ClassName == "UIStroke" then n.borde = col(h.Color)
		elseif h.ClassName == "UISizeConstraint" then n.lim = { h.MinSize.X, h.MinSize.Y, math.min(h.MaxSize.X, 1e5), math.min(h.MaxSize.Y, 1e5) } end
	end
	if o:IsA("GuiObject") then
		n.pos, n.tam, n.ancla, n.ver = ud(o.Position), ud(o.Size), { o.AnchorPoint.X, o.AnchorPoint.Y }, o.Visible
		n.fondo, n.t = col(o.BackgroundColor3), o.BackgroundTransparency
		if o:IsA("TextLabel") or o:IsA("TextButton") then
			n.texto, n.letra, n.escala, n.color = o.Text, o.TextSize, o.TextScaled, col(o.TextColor3)
			n.izq = o.TextXAlignment == roblox.Enum.TextXAlignment.Left
		end
	end
	return n
end
local function foto(nombre, vista, op)
	if (process.args[2] or "") == "" then return end
	op = op or {}
	local ps, origen = {}, {}
	for _, a in op.de or { workspace } do for _, o in a:GetDescendants() do table.insert(origen, o) end end
	for _, o in origen do
		if o:IsA("BasePart") and o.ClassName ~= "Terrain" and o.Transparency < 0.98 then
			local m = o:FindFirstChildOfClass("SpecialMesh")
			local forma = if m then "esfera" elseif o.ClassName == "WedgePart" then "cuna" elseif o.ClassName == "Part" and o.Shape == roblox.Enum.PartType.Ball then "esfera"
				elseif o.ClassName == "Part" and o.Shape == roblox.Enum.PartType.Cylinder then "cilindro" else "caja"
			table.insert(ps, { c = comps(o.CFrame), s = { o.Size.X, o.Size.Y, o.Size.Z }, r = col(o.Color), t = o.Transparency, f = forma, n = o.Material == roblox.Enum.Material.Neon })
		end
	end
	if op.soloDatos then return ps end
	local hilos = {}
	for _, o in workspace:GetDescendants() do
		if o.ClassName == "Beam" and o.Attachment0 and o.Attachment1 then
			local function w(a) local ok, q = pcall(function() return a.Position end) local p = (a.Parent.CFrame * CFrame.new(if ok then q else Vector3.zero)).Position return { p.X, p.Y, p.Z } end
			table.insert(hilos, { w(o.Attachment0), w(o.Attachment1) })
		end
	end
	table.insert(fotos, { nombre = nombre, partes = ps, hilos = hilos, cam = comps(vista or camara.CFrame), fov = if vista then op.fov or 70 else camara.FieldOfView,
		gui = if op.gui then arbol(gui.Leviathan) else nil, w = op.w or 1280, h = op.h or 720 })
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
tareas.wait(1.2)
local ap = T.aparicion(1)
assert((pers:GetPivot().Position - ap.Position).Magnitude < 6, "no apareció en su parcela")
do -- la criatura debe estar en el encuadre inicial, a la izquierda
	local l = (camara.CFrame:Inverse() * CFrame.new(env.require(game.StarterPlayer.StarterPlayerScripts.LeviathanCliente.Monstruos).cabeza("M42"))).Position
	local ang = math.deg(math.atan2(l.X, -l.Z))
	print("  ángulo de la cría al aparecer:", math.floor(ang), "| distancia:", math.floor(l.Magnitude))
	assert(ang < 0 and ang > -45, "la cría queda fuera del encuadre")
end
foto("01-aparicion", nil, { gui = true })
foto("02-celular", nil, { gui = true, w = 844, h = 390 })
pers:PivotTo(parcela * CFrame.new(0, 5, 20))
Accion:FireServer("Lanzar"); Accion:FireServer("Romper"); Accion:FireServer("Bestia"); Accion:FireServer("Incubar", "Coral")
Accion:FireServer("Alimentar", {}); Accion:FireServer({}); Accion:FireServer("Retar", "x"); Accion:FireServer("Responder", true)
tareas.wait(0.2)
assert(cuenta("Lanzado") == 0 and estado().estado == "Acuario" and estado().masa == 0, "el servidor aceptó algo inválido")
tareas.wait(2)

print("== Pescar y alimentar")
local lances, inicio = 0, reloj
while estado().masa < 1000 do
	pers:PivotTo(parcela * CFrame.new(8, 5.2, -80))
	local c, p = cuenta("Captura"), cuenta("Pica")
	Accion:FireServer("Lanzar")
	hasta(function() return cuenta("Pica") > p end, 5, "picada")
	if lances == 0 then
		tareas.wait(0.1)
		foto("03-muelle", CFrame.lookAt((parcela * CFrame.new(13, 11, -64)).Position, (parcela * CFrame.new(6, 3, -100)).Position), { gui = true })
	end
	if lances % 4 == 1 then tareas.wait(1) end -- también tiradas normales, no solo perfectas
	Accion:FireServer("Tirar")
	hasta(function() return cuenta("Captura") > c end, 3, "captura")
	assert(recibidos.Captura.d.ok and recibidos.Captura.d.perfecta == (lances % 4 ~= 1))
	lances += 1
	if lances % 3 == 0 then
		pers:PivotTo(parcela * CFrame.new(-2, 5.2, 12))
		Accion:FireServer("Alimentar", "TODO")
		tareas.wait(0.55)
		if lances == 3 then foto("04-comiendo", CFrame.lookAt((parcela * CFrame.new(6, 13, 34)).Position, (T.centroAcuario(1) * CFrame.new(10, -1, 2)).Position), { fov = 55 }) end
		assert(next(estado().inventario) == nil)
	end
end
print("  masa alcanzada en", math.floor(reloj - inicio), "s de juego")
print("  lances:", lances)
tareas.wait(3)
print("  máximo que asoma una pieza fuera del cristal (studs):", string.format("%.2f", fuera))
assert(fuera < 0.1, "la criatura atraviesa el cristal")
if (process.args[2] or "") ~= "" and modo ~= "video" then -- las seis siluetas y tres especies, en acuarios de prueba
	local pruebas = { { 2, 0, "Serpiente", "" }, { 3, 180, "Serpiente", "" }, { 4, 600, "Serpiente", "" }, { 5, 1500, "Serpiente", "" }, { 6, 4000, "Serpiente", "" }, { 7, 9000, "Serpiente", "" }, { 8, 0, "Coral", "" }, { 9, 1500, "Glaciar", "Fuego" }, { 10, 4000, "Dorado", "" } }
	for _, p in pruebas do
		local f = roblox.Instance.new("Folder")
		f.Name = "Prueba" .. p[1]
		for k, v in { Dueno = "Prueba", Parcela = p[1], Masa = p[2], Especie = p[3], Mutacion = p[4], Estado = "Acuario", Semilla = p[1] } do f:SetAttribute(k, v) end
		f.Parent = monstruos
	end
	tareas.wait(4)
	for k, p in pruebas do
		local n = 0
		for _, o in camara:FindFirstChild("Prueba" .. p[1]):GetChildren() do if o:IsA("BasePart") then n += 1 end end
		print("  piezas de monstruo, masa " .. p[2] .. ":", n)
		local M = env.require(game.StarterPlayer.StarterPlayerScripts.LeviathanCliente.Monstruos)
		local cab = M.cabeza("Prueba" .. p[1])
		foto(string.format("2%d-etapa", k), CFrame.lookAt((T.centroAcuario(p[1]) * CFrame.new(6, 3, 34)).Position, cab:Lerp(T.centroAcuario(p[1]).Position, 0.55)), { fov = 52, w = 640, h = 360 })
	end
	for _, f in monstruos:GetChildren() do if f.Name:sub(1, 6) == "Prueba" then f.Parent = nil end end
	tareas.wait(0.2)
	foto("05-aerea", CFrame.lookAt((parcela * CFrame.new(16, 42, 66)).Position, (parcela * CFrame.new(-8, -8, -80)).Position), { fov = 62 })
	foto("06-mapa", CFrame.lookAt(Vector3.new(0, 330, -470), Vector3.new(0, 0, 10)), { fov = 60 })
	foto("07-submarina", CFrame.lookAt(Vector3.new(196, -9, 34), Vector3.new(160, -15, 122)))
	pers:PivotTo(T.aparicion(1) * CFrame.new(0, 3, 0))
	for _, b in gui.Leviathan:GetDescendants() do if b.ClassName == "TextLabel" and b.Text == "Peces" and b.Parent.ClassName == "TextButton" then b.Parent.Activated:Fire() end end
	fotograma()
	local e = copia(estado())
	e.especie, e.masa, e.mutacion, e.inventario = "Dorado", 9200, "Veneno", { ["Tiburón Magma"] = 2, ["Carpa Volcánica"] = 5, ["Anguila Voltio"] = 1 }
	local I = env.require(game.StarterPlayer.StarterPlayerScripts.LeviathanCliente.Interfaz)
	I.estado(e)
	foto("08-celular-inventario", CFrame.lookAt((ap * CFrame.new(1.5, 8.5, 13)).Position, (ap * CFrame.new(0, 3.5, -6)).Position), { gui = true, w = 844, h = 390 })
	for _, b in gui.Leviathan:GetDescendants() do if b.ClassName == "TextLabel" and b.Text == "Peces" and b.Parent.ClassName == "TextButton" then b.Parent.Activated:Fire() end end
	I.estado(estado())
end

print("== Romper el acuario")
Accion:FireServer("Romper")
hasta(function() return recibidos.Escape ~= nil end, 2, "escape")
local t0 = recibidos.Escape.d.t0
if modo == "propios" then -- saltar la cinemática
	tareas.wait(2)
	env.require(game.StarterPlayer.StarterPlayerScripts.LeviathanCliente.Cinematica).saltar()
elseif modo == "muerte" then
	tareas.wait(3)
	h.Died:Fire()
end
if modo == "propios" or modo == "muerte" then
	tareas.wait(0.1)
	assert(camara.CameraType == roblox.Enum.CameraType.Custom and camara.FieldOfView == 70, "la cámara no se recuperó")
	assert(gui.Leviathan:FindFirstChildOfClass("Frame").Visible, "la interfaz no volvió")
end
if modo == "video" then
	local fijo = { workspace.Decorado }
	for k = 2, 10 do table.insert(fijo, workspace.Parcelas["Parcela" .. k]) end
	local v = { base = foto("", nil, { soloDatos = true, de = fijo }), cuadros = {} }
	while workspace:GetServerTimeNow() < t0 + Cfg.ESCAPE.camara do
		table.insert(v.cuadros, { partes = foto("", nil, { soloDatos = true, de = { camara, workspace.AmbienteLocal, workspace.Parcelas.Parcela1, pers } }), cam = comps(camara.CFrame), fov = camara.FieldOfView })
		tareas.wait(1 / 12)
	end
	fs.writeFile(process.args[2], serde.encode("json", v))
	print("cuadros:", #v.cuadros)
	process.exit(0)
end
for _, f in { { 1.2, "11-anticipacion" }, { 4.1, "12-grietas" }, { 5.8, "13-ruptura" }, { 7, "14-salto" }, { 9, "15-impacto" }, { 10.4, "16-submarino" }, { 12.4, "17-rugido" }, { 14, "18-final" } } do
	hasta(function() return workspace:GetServerTimeNow() >= t0 + f[1] end, 10, f[2])
	foto(f[2])
end
hasta(function() return estado().estado == "Oceano" end, 18, "océano")
assert(camara.CameraType == roblox.Enum.CameraType.Custom, "la cámara no volvió al jugador")
assert(workspace.Parcelas.Parcela1.Frente.Transparency == 1)

print("== Batalla")
Accion:FireServer("Bestia")
hasta(function() return cuenta("BatallaRonda") >= 1 end, 12, "ronda")
assert(estado().estado == "Batalla")
Accion:FireServer("Postura", "Morder")
foto("19-batalla", CFrame.lookAt(T.centroBatalla(1) + Vector3.new(50, 24, 62), T.centroBatalla(1)), { gui = true })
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
assert(#monstruos:GetChildren() == 0 and workspace.Parcelas.Parcela1.Frente.Transparency > 0.8 and workspace.Parcelas.Parcela1.Frente.Transparency < 0.9)
vivo = false
acabado = true
end

proteger(principal)
correr(function() return acabado or #fallos > 0 end)
if (process.args[2] or "") ~= "" then fs.writeFile(process.args[2], serde.encode("json", fotos)) end
print(if acabado and #fallos == 0 then "SIMULACIÓN OK" else "SIMULACIÓN CON FALLOS")
process.exit(if acabado and #fallos == 0 then 0 else 1)

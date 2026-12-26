--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Peces = require(Compartido:WaitForChild("Peces"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local Monstruos = require(script.Parent:WaitForChild("Monstruos"))

local Efectos = {}
local ESPUMA = Color3.fromRGB(215, 245, 255)

-- Sonidos: al empezar se comprueba cuáles cargan de verdad; el resto se queda en silencio con un aviso.
local plantillas: { [string]: Sound } = {}
function Efectos.cargarSonidos()
	for nombre, d in pairs(Config.SONIDOS) do
		task.spawn(function()
			for _, id in ipairs(d.ids) do
				local s = Instance.new("Sound")
				s.Name, s.SoundId, s.Volume, s.PlaybackSpeed = "Leviathan_" .. nombre, id, d.volumen, d.velocidad
				s.Parent = SoundService
				local ok = false
				ContentProvider:PreloadAsync({ s }, function(_, estado)
					if estado == Enum.AssetFetchStatus.Success then ok = true end
				end)
				if ok then
					plantillas[nombre] = s
					return
				end
				s:Destroy()
			end
			warn("[Leviathan] No cargó el sonido '" .. nombre .. "'. Pon un ID tuyo en Config.SONIDOS.")
		end)
	end
end

local sonando: { [string]: number } = {}
function Efectos.sonido(nombre: string, factor: number?)
	local p = plantillas[nombre]
	if not p or (sonando[nombre] or 0) >= 2 then return end -- máximo dos a la vez: evita saturar
	sonando[nombre] = (sonando[nombre] or 0) + 1
	local s = p:Clone()
	s.Volume = p.Volume * (factor or 1)
	s.Parent = SoundService
	s:Play()
	task.delay(Config.SONIDOS[nombre].duracion or math.clamp(s.TimeLength / s.PlaybackSpeed, 0.3, 5), function()
		sonando[nombre] -= 1
		s:Destroy()
	end)
end

local function trozo(tam: Vector3, cf: CFrame, color: Color3, transparencia: number): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Transparency = tam, cf, color, transparencia
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = workspace.CurrentCamera
	return p
end

-- Ejecuta f(progreso 0..1) cada fotograma durante "dur" segundos.
local function animar(dur: number, f: (number) -> (), fin: (() -> ())?)
	local t = 0
	local con: RBXScriptConnection
	con = RunService.Heartbeat:Connect(function(dt)
		t += dt
		f(math.min(t / dur, 1))
		if t >= dur then
			con:Disconnect()
			if fin then fin() end
		end
	end)
end

function Efectos.salpicar(pos: Vector3, fuerza: number, cantidad: number)
	for _ = 1, cantidad do
		local a = math.random() * 2 * math.pi
		local v = Vector3.new(math.cos(a) * math.random(), 1 + math.random(), math.sin(a) * math.random()) * fuerza
		local tam = fuerza * (0.03 + math.random() * 0.08)
		local p = trozo(Vector3.one * tam, CFrame.new(pos), ESPUMA, 0.25)
		p.Shape = Enum.PartType.Ball
		animar(1.6, function(k)
			local s = k * 1.6
			p.CFrame = CFrame.new(pos + v * s - Vector3.new(0, 0.5 * 90 * s * s, 0)) * CFrame.Angles(s * 4, s * 3, 0)
			p.Transparency = 0.25 + 0.75 * k
		end, function() p:Destroy() end)
	end
end

-- La comida vuela hasta el agua, se hunde despacio y la criatura va a buscarla
function Efectos.comer(ficha: string, desde: Vector3, peces: { string }, parcela: number?)
	for i, id in ipairs(peces) do
		task.delay((i - 1) * 0.16, function()
			local m = Peces.modelo(id, 2.2)
			if not m then return end
			m.Parent = workspace.CurrentCamera
			local caida = if parcela then T.dentroAcuario(parcela, desde + Vector3.new(0, 20, 0), 6) else nil
			animar(1.15, function(k)
				local cabeza = Monstruos.cabeza(ficha) or desde
				local p: Vector3
				if caida then
					local agua = caida - Vector3.new(0, 3.5 * math.max(k - 0.55, 0) / 0.45, 0)
					local v = math.min(k / 0.55, 1)
					p = desde:Lerp(agua, v) + Vector3.new(0, 9 * 4 * v * (1 - v), 0)
					if k > 0.4 then Monstruos.seguirComida(ficha, agua) end
					if k > 0.8 then p = p:Lerp(cabeza, (k - 0.8) / 0.2) end
				else
					p = desde:Lerp(cabeza, k) + Vector3.new(0, 22 * 4 * k * (1 - k), 0)
				end
				m:PivotTo(CFrame.new(p) * CFrame.Angles(k * 4, k * 3, 0))
			end, function()
				m:Destroy()
				Monstruos.morder(ficha)
			end)
		end)
	end
end

-- Grietas sobre el panel que da al océano; se acumulan hasta la rotura
function Efectos.grietas(parcela: number, golpe: number, dura: number)
	Efectos.sonido("cristal", 0.5)
	local tam = T.TAMANO_ACUARIO
	local cf = T.centroAcuario(parcela) * CFrame.new(0, 0, -tam.Z / 2 - 0.45)
	for i = 1, 7 + golpe * 3 do
		local a = i / (7 + golpe * 3) * 2 * math.pi + math.random() * 0.4
		local p = Vector3.new(math.cos(a), math.sin(a), 0) * 0.8
		for _ = 1, 1 + golpe do -- cada grieta es una línea quebrada
			a += (math.random() - 0.5) * 0.9
			local q = p + Vector3.new(math.cos(a), math.sin(a), 0) * (2 + math.random() * 2.2)
			q = Vector3.new(math.clamp(q.X, -21, 21), math.clamp(q.Y, -9, 9), 0)
			local d = q - p
			if d.Magnitude > 0.3 then
				local g = trozo(Vector3.new(d.Magnitude + 0.1, 0.16, 0.12), cf * CFrame.new((p + q) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X)), Color3.new(1, 1, 1), 0.05)
				g.Material = Enum.Material.Neon
				task.delay(dura, function() g:Destroy() end)
			end
			p = q
		end
	end
end

function Efectos.romperCristal(parcela: number)
	Efectos.sonido("cristal", 1)
	Efectos.sonido("agua", 1)
	local tam = T.TAMANO_ACUARIO
	local base = T.centroAcuario(parcela) * CFrame.new(0, 0, -tam.Z / 2)
	for _ = 1, 54 do
		local x, y = (math.random() - 0.5) * tam.X, (math.random() - 0.5) * tam.Y
		local inicio = base * CFrame.new(x, y, 0)
		local vel = base:VectorToWorldSpace(Vector3.new(x * 1.2, 12 + y * 0.8 + math.random() * 14, -30 - math.random() * 45))
		local giro = Vector3.new(math.random() * 9, math.random() * 9, math.random() * 9)
		local p = trozo(Vector3.new(1.5 + math.random() * 4, 1.5 + math.random() * 4, 0.3), inicio, Color3.fromRGB(190, 235, 250), 0.35)
		p.Material = Enum.Material.Glass
		animar(2.4, function(k)
			local s = k * 2.4
			local pos = inicio.Position + vel * s - Vector3.new(0, 45 * s * s, 0)
			p.CFrame = CFrame.new(pos.X, math.max(pos.Y, 2.2), pos.Z) * inicio.Rotation * CFrame.Angles(giro.X * s, giro.Y * s, giro.Z * s)
			p.Transparency = 0.35 + 0.65 * k ^ 3
		end, function() p:Destroy() end)
	end
	for k = 0, 4 do -- tromba de agua que sale del acuario
		Efectos.salpicar((base * CFrame.new((k - 2) * 12, -8, -4)).Position, 38, 7)
	end
end

-- Anillo de agua que cruza el océano y empuja a los jugadores de la orilla
function Efectos.olaGigante(centro: Vector3, reducido: boolean)
	Efectos.sonido("ola", 1)
	Efectos.salpicar(centro, 85, 40)
	local N = 40
	local agua, espuma = {}, {}
	for i = 1, N do
		agua[i] = trozo(Vector3.one, CFrame.new(centro), Color3.fromRGB(30, 130, 175), 0.2)
		espuma[i] = trozo(Vector3.one, CFrame.new(centro), ESPUMA, 0.1)
	end
	local empujado = false
	animar(4.2, function(k)
		local r = 12 + 250 * k
		local alto = math.min(30, r * 0.27) * (1 - k) ^ 0.7 + 0.5
		local ancho = 2 * math.pi * r / N * 1.25
		for i = 1, N do
			local a = i / N * 2 * math.pi
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local p = centro + dir * r
			local dentro = Vector3.new(p.X, 0, p.Z).Magnitude < Config.RADIO_OCEANO + 6
			local cf = CFrame.lookAt(p, p + dir)
			agua[i].Size = Vector3.new(ancho, alto, 9 + alto * 0.35)
			agua[i].CFrame = cf * CFrame.new(0, alto / 2, 0) * CFrame.Angles(math.rad(-18), 0, 0)
			espuma[i].Size = Vector3.new(ancho, 2 + alto * 0.12, 5 + alto * 0.2)
			espuma[i].CFrame = cf * CFrame.new(0, alto, -alto * 0.16) * CFrame.Angles(math.rad(-18), 0, 0)
			agua[i].Transparency = if dentro then 0.2 + 0.6 * k else 1
			espuma[i].Transparency = if dentro then 0.1 + 0.8 * k else 1
		end
		local c = Players.LocalPlayer.Character
		local raiz = c and c:FindFirstChild("HumanoidRootPart")
		if raiz and raiz:IsA("BasePart") and not empujado and not reducido then
			local d = (raiz.CFrame.Position - centro) * Vector3.new(1, 0, 1)
			if d.Magnitude < r and d.Magnitude > 1 and raiz.CFrame.Position.Y < 25 and Vector3.new(raiz.CFrame.Position.X, 0, raiz.CFrame.Position.Z).Magnitude < Config.PESCA_RADIO_MAX then
				empujado = true
				raiz.AssemblyLinearVelocity = d.Unit * 45 + Vector3.new(0, 50, 0)
			end
		end
	end, function()
		for i = 1, N do
			agua[i]:Destroy()
			espuma[i]:Destroy()
		end
	end)
end

-- Caña, sedal y flotador de cualquier jugador, dirigidos por los eventos del servidor
type Lance = { boya: Part, limpiar: { Instance }, brazo: number, raiz: Vector3 }
local lances: { [number]: Lance } = {}

local function quitar(uid: number)
	local l = lances[uid]
	if not l then return end
	lances[uid] = nil
	for _, o in ipairs(l.limpiar) do o:Destroy() end
end

local function lanzar(uid: number)
	quitar(uid)
	local j = Players:GetPlayerByUserId(uid)
	local c = j and j.Character
	if not c then return end
	local cf = c:GetPivot()
	local p = cf.Position
	local plano = Vector3.new(p.X, 0, p.Z)
	if plano.Magnitude < 1 then return end
	local frente = cf.LookVector * Vector3.new(1, 0, 1)
	local hacia = -plano.Unit
	if frente.Magnitude > 0.1 and frente.Unit:Dot(hacia) > 0.2 then hacia = frente.Unit end
	local meta = plano + hacia * 17
	if meta.Magnitude > Config.RADIO_OCEANO - 6 then meta = meta.Unit * (Config.RADIO_OCEANO - 6) end
	meta += Vector3.new(0, Config.NIVEL_AGUA + 0.5, 0)
	local cana = c:FindFirstChild("Cana")
	local punta = cana and cana:FindFirstChild("Punta")
	local a1 = punta and punta:FindFirstChildOfClass("Attachment")
	local b = trozo(Vector3.one * 1.3, CFrame.new(p), Color3.fromRGB(255, 84, 66), 0)
	b.Shape = Enum.PartType.Ball
	local l: Lance = { boya = b, limpiar = { b }, brazo = 1, raiz = meta }
	local a0 = Instance.new("Attachment")
	a0.Parent = b
	if not a1 then
		a1 = Instance.new("Attachment")
		a1.Parent = c:FindFirstChild("HumanoidRootPart")
		table.insert(l.limpiar, a1)
	end
	local hilo = Instance.new("Beam")
	hilo.Attachment0, hilo.Attachment1, hilo.Width0, hilo.Width1 = a0, a1, 0.07, 0.07
	hilo.FaceCamera, hilo.Segments = true, 12
	hilo.Color = ColorSequence.new(Color3.new(1, 1, 1))
	hilo.Parent = b
	lances[uid] = l
	Efectos.sonido("lanzar", if uid == Players.LocalPlayer.UserId then 1 else 0.4)
	animar(0.55, function(k)
		if lances[uid] ~= l then return end
		l.brazo = 1 - k -- latigazo: de atrás hacia delante
		b.CFrame = CFrame.new(p:Lerp(meta, k) + Vector3.new(0, 9 * 4 * k * (1 - k), 0))
	end, function()
		if lances[uid] == l then Efectos.salpicar(meta, 9, 5) end
	end)
end

local function pica(uid: number)
	local l = lances[uid]
	if not l then return end
	if uid == Players.LocalPlayer.UserId then Efectos.sonido("picada") end
	Efectos.salpicar(l.raiz, 14, 7)
	animar(Config.VENTANA_PICADA, function(k)
		if lances[uid] == l then l.boya.CFrame = CFrame.new(l.raiz - Vector3.new(0, math.abs(math.sin(k * 16)) * 1.5, 0)) end
	end)
end

local function recoger(uid: number, pez: string?)
	local l = lances[uid]
	local desde = l and l.raiz
	quitar(uid)
	if not pez or not desde then return end
	local m = Peces.modelo(pez, 3)
	if not m then return end
	m.Parent = workspace.CurrentCamera
	Efectos.salpicar(desde, 18, 8)
	Efectos.sonido("agua", 0.6)
	animar(1.6, function(k) -- el pez salta del agua y se queda un instante sobre el pescador
		local j = Players:GetPlayerByUserId(uid)
		local c = j and j.Character
		local meta = (if c then c:GetPivot().Position else desde) + Vector3.new(0, 5.5, 0)
		local v = math.min(k / 0.45, 1)
		m:PivotTo(CFrame.new(desde:Lerp(meta, v) + Vector3.new(0, 7 * 4 * v * (1 - v), 0)) * CFrame.Angles(0, k * 9, math.sin(k * 40) * 0.25))
	end, function() m:Destroy() end)
end

function Efectos.boya(d: { uid: number, fase: string, pez: string? })
	if d.fase == "lanzar" then lanzar(d.uid) elseif d.fase == "pica" then pica(d.uid) else recoger(d.uid, d.pez) end
end

-- Postura del brazo mientras se pesca (se suma a la animación normal del avatar)
function Efectos.iniciarPostura()
	RunService.Stepped:Connect(function()
		for uid, l in pairs(lances) do
			local j = Players:GetPlayerByUserId(uid)
			local c = j and j.Character
			if not c then
				quitar(uid)
			else
				local brazo = c:FindFirstChild("RightUpperArm")
				local hombro = brazo and brazo:FindFirstChild("RightShoulder")
				if hombro and hombro:IsA("Motor6D") then hombro.Transform = CFrame.Angles(math.rad(48 + 95 * l.brazo), 0, 0) end
			end
		end
	end)
end

return Efectos

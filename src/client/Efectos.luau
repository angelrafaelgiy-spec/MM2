--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Peces = require(Compartido:WaitForChild("Peces"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local Monstruos = require(script.Parent:WaitForChild("Monstruos"))

local Efectos = {}
local ESPUMA = Color3.fromRGB(215, 245, 255)

function Efectos.sonido(nombre: string, volumen: number?)
	local id = (Config.SONIDOS :: any)[nombre]
	if not id or id == "" then return end
	local s = Instance.new("Sound")
	s.SoundId, s.Volume = id, volumen or 0.6
	s.PlayOnRemove = true
	s.Parent = SoundService
	s:Destroy()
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

function Efectos.comer(ficha: string, desde: Vector3, peces: { string })
	for i, id in ipairs(peces) do
		task.delay((i - 1) * 0.12, function()
			local m = Peces.modelo(id, 2.5)
			if not m then return end
			m.Parent = workspace.CurrentCamera
			animar(0.8, function(k)
				local meta = Monstruos.cabeza(ficha) or desde
				local p = desde:Lerp(meta, k) + Vector3.new(0, 22 * 4 * k * (1 - k), 0)
				m:PivotTo(CFrame.new(p) * CFrame.Angles(k * 6, k * 4, 0))
			end, function()
				m:Destroy()
				Monstruos.morder(ficha)
			end)
		end)
	end
end

-- Grietas que aparecen en el cristal en cada embestida
function Efectos.grietas(parcela: number, golpe: number)
	local cf = T.centroAcuario(parcela) * CFrame.new(0, 0, -T.TAMANO_ACUARIO.Z / 2 - 0.6)
	for _ = 1, 9 * golpe do
		local largo = 4 + math.random() * 5 * golpe
		local ang = math.random() * 2 * math.pi
		local p = trozo(Vector3.new(largo, 0.15, 0.15), cf * CFrame.Angles(0, 0, ang) * CFrame.new(largo / 2 + math.random() * 3 * golpe, 0, 0) * CFrame.Angles(0, 0, math.random() - 0.5), Color3.new(1, 1, 1), 0.1)
		p.Material = Enum.Material.Neon
		task.delay(3 - golpe, function() p:Destroy() end)
	end
end

function Efectos.romperCristal(parcela: number)
	Efectos.sonido("cristal", 1)
	local tam = T.TAMANO_ACUARIO
	local base = T.centroAcuario(parcela) * CFrame.new(0, 0, -tam.Z / 2)
	for _ = 1, 70 do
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
	Efectos.sonido("agua", 1)
	Efectos.sonido("ola", 1)
	Efectos.salpicar(centro, 85, 45)
	local N = 40
	local agua, espuma = {}, {}
	for i = 1, N do
		agua[i] = trozo(Vector3.one, CFrame.new(centro), Color3.fromRGB(30, 130, 175), 0.2)
		espuma[i] = trozo(Vector3.one, CFrame.new(centro), ESPUMA, 0.1)
	end
	local empujado = false
	animar(4.2, function(k)
		local r = 12 + 250 * k
		local alto = 34 * math.sin(math.min(k * 5, 1) * math.pi / 2) * (1 - k) ^ 0.7 + 0.5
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

-- Boya de pesca local
local boya: Part? = nil
function Efectos.lanzarBoya()
	Efectos.quitarBoya()
	local c = Players.LocalPlayer.Character
	if not c then return end
	local p = c:GetPivot().Position
	local plano = Vector3.new(p.X, 0, p.Z)
	local meta = plano.Unit * math.min(plano.Magnitude - 14, Config.RADIO_OCEANO - 12) + Vector3.new(0, Config.NIVEL_AGUA + 0.4, 0)
	local b = trozo(Vector3.one * 1.6, CFrame.new(p), Color3.fromRGB(255, 70, 60), 0)
	b.Shape = Enum.PartType.Ball
	boya = b
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = b
	a1.Parent = c:FindFirstChild("RightHand") or c:FindFirstChild("Right Arm") or c:FindFirstChild("HumanoidRootPart")
	local hilo = Instance.new("Beam")
	hilo.Attachment0, hilo.Attachment1, hilo.Width0, hilo.Width1 = a0, a1, 0.08, 0.08
	hilo.CurveSize0, hilo.FaceCamera = 2, true
	hilo.Color = ColorSequence.new(Color3.new(1, 1, 1))
	hilo.Parent = b
	b.Destroying:Connect(function() a1:Destroy() end)
	animar(0.5, function(k)
		b.CFrame = CFrame.new(p:Lerp(meta, k) + Vector3.new(0, 8 * 4 * k * (1 - k), 0))
	end, function() Efectos.salpicar(meta, 9, 5) end)
end

function Efectos.hundirBoya()
	local b = boya
	if not b then return end
	Efectos.sonido("picada")
	Efectos.salpicar(b.CFrame.Position, 14, 8)
	TweenService:Create(b, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1, true), { Position = b.CFrame.Position - Vector3.new(0, 1.6, 0) }):Play()
end

function Efectos.quitarBoya()
	if boya then
		boya:Destroy()
		boya = nil
	end
end

return Efectos

--!strict
-- Vida de la laguna, solo decorativa y local: bancos de peces, siluetas lejanas, salpicaduras,
-- cascadas, burbujas del acuario propio, espuma y tono submarino. Todas las piezas se reutilizan.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local Efectos = require(script.Parent:WaitForChild("Efectos"))
local Monstruos = require(script.Parent:WaitForChild("Monstruos"))

local Ambiente = {}
local SILUETA = Color3.fromRGB(26, 78, 120)
local ESPUMA = Color3.fromRGB(232, 250, 255)

function Ambiente.iniciar()
	local carpeta = Instance.new("Folder")
	carpeta.Name = "AmbienteLocal"
	carpeta.Parent = workspace
	local partes: { BasePart } = {}
	local marcos: { CFrame } = {}
	local function parte(tam: Vector3, color: Color3, transparencia: number, esfera: boolean?): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Size, p.Color, p.Transparency = tam, color, transparencia
		p.CFrame = CFrame.new(0, -90, 0)
		if esfera then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		p.Parent = carpeta
		return p
	end
	local function mover(p: BasePart, cf: CFrame)
		table.insert(partes, p)
		table.insert(marcos, cf)
	end

	-- Bancos: siluetas planas de un solo tono, distintas de los peces que se pescan
	local bancos: { any } = {}
	for k = 1, 4 do
		local b = { angulo = k * 1.57 + 0.5, radio = 150 + (k % 2) * 34, y = -10 - (k % 2) * 3, peces = {} :: { any } }
		for i = 1, 8 do
			table.insert(b.peces, { cuerpo = parte(Vector3.new(0.5, 0.9, 2.2), SILUETA, 0.15, true), cola = parte(Vector3.new(0.15, 0.8, 0.7), SILUETA, 0.15), fase = i / 8 * 2 * math.pi })
		end
		table.insert(bancos, b)
	end
	-- Siluetas enormes en el fondo cuando nadie ha liberado su criatura
	local colosos: { any } = {}
	for k = 1, 2 do
		local c = { radio = 60 + k * 45, fase = k * 2.6, seg = {} :: { Part } }
		for i = 1, 9 do
			local g = 9 * math.sin((i + 0.6) / 10.5 * math.pi)
			table.insert(c.seg, parte(Vector3.new(g, g * 0.8, 9), Color3.fromRGB(16, 46, 84), 0.2, true))
		end
		table.insert(colosos, c)
	end
	for k = 1, 6 do
		local a = k / 6 * 2 * math.pi + 0.3
		local r = parte(Vector3.new(7, 46, 0.4), Color3.fromRGB(190, 240, 255), 0.93)
		r.Material = Enum.Material.Neon
		r.CFrame = CFrame.new(math.cos(a) * 176, -24, math.sin(a) * 176) * CFrame.Angles(0.35, a, 0.2)
	end
	local espumas: { Part } = {}
	for i = 1, 36 do espumas[i] = parte(Vector3.new(5, 0.7, 5), ESPUMA, 0.25, true) end
	local burbujas: { Part } = {}
	for i = 1, 9 do burbujas[i] = parte(Vector3.one * (0.35 + (i % 3) * 0.2), Color3.fromRGB(215, 248, 255), 0.35, true) end
	-- Franjas de agua que caen por las cascadas
	local franjas: { any } = {}
	local decorado = workspace:WaitForChild("Decorado", 15)
	for _, m in ipairs(if decorado then decorado:GetChildren() else {}) do
		local hoja = m:FindFirstChild("Hoja")
		if hoja and hoja:IsA("BasePart") then
			for i = 1, 12 do
				table.insert(franjas, { base = hoja.CFrame, x = ((i * 7) % 12 - 5.5) * 2.1, fase = i * 0.37, p = parte(Vector3.new(1.4, 9 + i % 4 * 3, 0.5), ESPUMA, 0.1) })
			end
		end
	end

	local tono = Instance.new("ColorCorrectionEffect")
	tono.Name, tono.TintColor, tono.Enabled = "LagunaSubmarina", Color3.fromRGB(150, 220, 245), false
	tono.Parent = Lighting
	local atmosfera = Lighting:FindFirstChildOfClass("Atmosphere")
	local densidad = if atmosfera then atmosfera.Density else 0

	local proximaSalpicadura = 3
	local reloj = 0
	RunService.Heartbeat:Connect(function(dt)
		reloj += dt
		local t = reloj
		local cam = workspace.CurrentCamera.CFrame.Position
		table.clear(partes)
		table.clear(marcos)

		for k, b in ipairs(bancos) do
			local a = b.angulo + t * 0.035 * (if k % 2 == 0 then 1 else -1)
			local centro = Vector3.new(math.cos(a) * b.radio, b.y, math.sin(a) * b.radio)
			if (centro - cam).Magnitude < 260 then
				for i, p in ipairs(b.peces) do
					local f = p.fase + t * 0.7
					local r = 7 + (i % 3) * 1.6
					local pos = centro + Vector3.new(math.cos(f) * r, math.sin(t + i) * 0.8, math.sin(f) * r)
					local cf = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(f), 0, math.cos(f)))
					mover(p.cuerpo, cf)
					mover(p.cola, cf * CFrame.new(0, 0, 1.1) * CFrame.Angles(0, math.sin(t * 9 + i) * 0.5, 0) * CFrame.new(0, 0, 0.3))
				end
			end
		end

		local solos = not Monstruos.hayLiberados()
		for _, c in ipairs(colosos) do
			for i, p in ipairs(c.seg) do
				local a = c.fase + (t * 7 - i * 6) / c.radio
				local y = if solos then -27 + math.sin(t * 0.4 - i * 0.5) * 2 else -90
				local pos = Vector3.new(math.cos(a) * c.radio, y, math.sin(a) * c.radio)
				mover(p, CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a))))
			end
		end

		for _, f in ipairs(franjas) do
			local u = (t * 0.55 + f.fase) % 1
			mover(f.p, f.base * CFrame.new(f.x, 30 - u * 58, -1.3))
		end

		local n = 0
		Monstruos.enSuperficie(function(pos, radio)
			for lado = -1, 1, 2 do
				if n < #espumas then
					n += 1
					local g = radio * 1.5
					espumas[n].Size = Vector3.new(g, 0.8, g)
					mover(espumas[n], CFrame.new(pos.X + lado * radio * 0.8, Config.NIVEL_AGUA + 0.2, pos.Z + lado * radio * 0.6))
				end
			end
		end)
		for i = n + 1, #espumas do
			if espumas[i].CFrame.Position.Y > -80 then mover(espumas[i], CFrame.new(0, -90, 0)) end
		end

		local ficha = (workspace:FindFirstChild("Monstruos") :: any):FindFirstChild("M" .. Players.LocalPlayer.UserId)
		local propio = ficha and ficha:GetAttribute("Estado") == "Acuario"
		for i, b in ipairs(burbujas) do
			if propio then
				local u = (t * 0.16 + i * 0.113) % 1
				local base = T.centroAcuario((ficha:GetAttribute("Parcela") :: any) or 1)
				mover(b, base * CFrame.new(({ 19, -19, 14 })[i % 3 + 1] + math.sin(t * 2 + i) * 0.6, -9 + u * 17, 7 + math.cos(t + i)))
			else
				mover(b, CFrame.new(0, -90, 0))
			end
		end
		workspace:BulkMoveTo(partes, marcos, Enum.BulkMoveMode.FireCFrameChanged)

		if t > proximaSalpicadura then -- saltitos lejanos
			proximaSalpicadura = t + 4 + math.random() * 5
			local a, r = math.random() * 6.28, 60 + math.random() * 120
			local pos = Vector3.new(math.cos(a) * r, Config.NIVEL_AGUA, math.sin(a) * r)
			if (pos - cam).Magnitude < 320 then Efectos.salpicar(pos, 13, 6) end
		end
		local dentro = cam.Y < Config.NIVEL_AGUA and Vector3.new(cam.X, 0, cam.Z).Magnitude < Config.RADIO_OCEANO
		if dentro ~= tono.Enabled then
			tono.Enabled = dentro
			if atmosfera then atmosfera.Density = if dentro then 0.5 else densidad end
		end
	end)
end

return Ambiente

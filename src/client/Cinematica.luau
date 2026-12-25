--!strict
-- La escena estrella: embestidas → cristal roto → salto → ola gigante.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local Efectos = require(script.Parent:WaitForChild("Efectos"))
local Monstruos = require(script.Parent:WaitForChild("Monstruos"))

local Cinematica = {}
local activa: (() -> ())? = nil

function Cinematica.saltar()
	if activa then activa() end
end

local function camara(e: { ficha: string, parcela: number, t0: number }, mover: boolean, alTerminar: () -> ())
	Cinematica.saltar()
	local cam = workspace.CurrentCamera
	local fovAntes = cam.FieldOfView
	local cf = T.parcela(e.parcela)
	local afuera = cf.Position.Unit
	local lado = cf.RightVector
	local impacto = T.puntoImpacto(e.parcela)
	local terminada = false
	cam.CameraType = Enum.CameraType.Scriptable
	local function fin()
		if terminada then return end
		terminada = true
		activa = nil
		RunService:UnbindFromRenderStep("LeviathanCamara")
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = fovAntes
		alTerminar()
	end
	activa = fin
	RunService:BindToRenderStep("LeviathanCamara", Enum.RenderPriority.Camera.Value + 1, function()
		local t = workspace:GetServerTimeNow() - e.t0
		local E = Config.ESCAPE
		if t >= E.camara then return fin() end
		local cabeza = Monstruos.cabeza(e.ficha) or impacto
		local temblor = 0
		local vista: CFrame
		if t < E.rotura then
			-- Plano 1: frente al cristal, acercándose
			local k = math.clamp(t / E.rotura, 0, 1)
			local pos = (T.centroAcuario(e.parcela) * CFrame.new(14 - 10 * k, -7, -58 + 14 * k)).Position
			vista = CFrame.lookAt(pos, T.centroAcuario(e.parcela).Position)
			cam.FieldOfView = 62 - 10 * k
			if t > 0.8 then temblor = 1.3 * math.exp(-((t + 0.05) % 1) * 5) end
		elseif t < E.impacto then
			-- Plano 2: contrapicado siguiendo el salto
			local k = (t - E.rotura) / (E.impacto - E.rotura)
			local pos = afuera * (205 - 30 * k) + lado * (75 + 20 * k) + Vector3.new(0, 9, 0)
			vista = CFrame.lookAt(pos, cabeza)
			cam.FieldOfView = 70
			temblor = 1.2 * (1 - k)
		else
			-- Plano 3: la ola vista desde lo alto
			local k = (t - E.impacto) / (E.camara - E.impacto)
			local pos = afuera * (-40 - 60 * k) + lado * (90 - 40 * k) + Vector3.new(0, 75 + 45 * k, 0)
			vista = CFrame.lookAt(pos, impacto + afuera * 40 * k)
			cam.FieldOfView = 72
			temblor = 2.2 * math.exp(-(t - E.impacto) * 2)
		end
		if not mover then temblor = 0 end
		local r = os.clock() * 28
		cam.CFrame = vista * CFrame.new(math.noise(r, 0) * temblor, math.noise(0, r) * temblor, 0)
	end)
end

export type Escape = { ficha: string, dueno: number, nombre: string, parcela: number, t0: number }

function Cinematica.escape(e: Escape, verCamara: boolean, reducido: boolean, alTerminar: () -> ())
	local function en(t: number, f: () -> ())
		task.delay(math.max(0, e.t0 + t - workspace:GetServerTimeNow()), f)
	end
	Efectos.sonido("rugido", 1)
	en(1, function() Efectos.grietas(e.parcela, 1) end)
	en(2, function() Efectos.grietas(e.parcela, 2) end)
	en(Config.ESCAPE.rotura, function() Efectos.romperCristal(e.parcela) end)
	en(Config.ESCAPE.impacto, function() Efectos.olaGigante(T.puntoImpacto(e.parcela), reducido) end)
	if verCamara then camara(e, not reducido, alTerminar) end
end

return Cinematica

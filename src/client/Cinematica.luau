--!strict
-- Liberación: anticipación → grietas → ruptura → salto → impacto → seguimiento submarino → salida con rugido y ola.
-- Todo se calcula desde T0 (hora del servidor), así que efectos y monstruo van a la par en cada cliente.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local Efectos = require(script.Parent:WaitForChild("Efectos"))
local Monstruos = require(script.Parent:WaitForChild("Monstruos"))

local Cinematica = {}
local activa: (() -> ())? = nil
export type Escape = { ficha: string, dueno: number, nombre: string, parcela: number, t0: number }

function Cinematica.saltar()
	if activa then activa() end
end

function Cinematica.camara(e: Escape, reducido: boolean, alTerminar: () -> ())
	Cinematica.saltar()
	local E = Config.ESCAPE
	if workspace:GetServerTimeNow() - e.t0 >= E.camara - 0.5 then return alTerminar() end
	local cam = workspace.CurrentCamera
	local tipo, fov, sujeto = cam.CameraType, cam.FieldOfView, cam.CameraSubject
	if tipo == Enum.CameraType.Scriptable then tipo = Enum.CameraType.Custom end
	local conexiones: { RBXScriptConnection } = {}
	local terminada = false
	local function fin()
		if terminada then return end
		terminada = true
		activa = nil
		RunService:UnbindFromRenderStep("LeviathanCamara")
		for _, c in ipairs(conexiones) do c:Disconnect() end
		cam.CameraType, cam.FieldOfView = tipo, fov
		-- Si reapareció, el sujeto antiguo ya no vale: se usa el humanoide actual
		local p = Players.LocalPlayer.Character
		cam.CameraSubject = (p and p:FindFirstChildOfClass("Humanoid")) or sujeto
		alTerminar()
	end
	activa = fin
	local personaje = Players.LocalPlayer.Character
	local h = personaje and personaje:FindFirstChildOfClass("Humanoid")
	if h then table.insert(conexiones, h.Died:Connect(fin)) end
	table.insert(conexiones, Players.LocalPlayer.CharacterAdded:Connect(fin))

	local cf = T.parcela(e.parcela)
	local tanque = T.centroAcuario(e.parcela)
	local afuera, lado = cf.Position.Unit, cf.RightVector
	local impacto = T.puntoImpacto(e.parcela)
	cam.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("LeviathanCamara", Enum.RenderPriority.Camera.Value + 1, function()
		local t = workspace:GetServerTimeNow() - e.t0
		if t >= E.camara then return fin() end
		local cabeza = Monstruos.cabeza(e.ficha) or impacto
		local L = Monstruos.largo(e.ficha)
		local temblor, vista = 0, cam.CFrame
		if t < E.rotura then
			-- 1. Frente al cristal, acercándose con cada golpe
			local k = T.suave(t / E.rotura)
			vista = CFrame.lookAt((tanque * CFrame.new(20 - 12 * k, -2 - 3 * k, -52 + 12 * k)).Position, (tanque * CFrame.new(0, -1, -4)).Position)
			cam.FieldOfView = 60 - 12 * k
			for _, g in ipairs(E.golpes) do
				if t > g then temblor = math.max(temblor, 1.3 * math.exp(-(t - g) * 4)) end
			end
		elseif t < E.impacto then
			-- 2. Contrapicado desde el agua, siguiendo el arco del salto
			local k = (t - E.rotura) / (E.impacto - E.rotura)
			vista = CFrame.lookAt(afuera * (190 - 40 * k) + lado * (-135 + 10 * k) + Vector3.new(0, 14 + 10 * k, 0), cabeza:Lerp(afuera * 190 + Vector3.new(0, 14, 0), 0.4))
			cam.FieldOfView = 64
			temblor = 1.4 * math.exp(-(t - E.rotura) * 2)
		elseif t < E.impacto + 1.3 then
			-- 3. Impacto y nacimiento de la ola, desde lo alto
			local k = (t - E.impacto) / 1.3
			vista = CFrame.lookAt(afuera * 10 + lado * (92 - 10 * k) + Vector3.new(0, 62 + 10 * k, 0), impacto)
			cam.FieldOfView = 66
			temblor = 2 * math.exp(-(t - E.impacto) * 2.5)
		elseif t < E.salida + 0.35 then
			-- 4. Bajo el agua, junto a la criatura
			vista = CFrame.lookAt(cabeza + lado * (L * 0.62) - afuera * (L * 0.5) + Vector3.new(0, -2, 0), cabeza + afuera * L * 0.15)
			cam.FieldOfView = 70
		else
			-- 5. Emerge rugiendo; la cámara queda a ras de agua y se aleja
			local k = T.suave((t - E.salida - 0.35) / (E.camara - E.salida - 0.35))
			local centro = impacto - afuera * 60 + lado * 34
			vista = CFrame.lookAt(centro - afuera * (62 + 26 * k) + lado * (24 + 14 * k) + Vector3.new(0, 8 + 14 * k, 0), centro:Lerp(cabeza, 0.75) + Vector3.new(0, 6, 0))
			cam.FieldOfView = 64
			if t > E.rugido then temblor = 1.1 * math.exp(-(t - E.rugido) * 1.4) end
		end
		if reducido then temblor = 0 end
		local r = os.clock() * 22
		cam.CFrame = vista * CFrame.new(math.noise(r, 0.3) * temblor, math.noise(0.7, r) * temblor, 0)
	end)
end

-- Efectos en el mundo: los ve todo el servidor, tenga o no la cámara puesta
function Cinematica.efectos(e: Escape, reducido: boolean)
	local E = Config.ESCAPE
	local function en(t: number, f: () -> ())
		task.delay(math.max(0, e.t0 + t - workspace:GetServerTimeNow()), f)
	end
	for n, g in ipairs(E.golpes) do
		en(g, function() Efectos.grietas(e.parcela, n, E.rotura - g) end)
	end
	en(E.rotura, function() Efectos.romperCristal(e.parcela) end)
	en(E.impacto, function() Efectos.olaGigante(T.puntoImpacto(e.parcela), reducido) end)
	en(E.salida + 0.3, function()
		local p = Monstruos.cabeza(e.ficha)
		if p then Efectos.salpicar(Vector3.new(p.X, Config.NIVEL_AGUA, p.Z), 60, 28) end
	end)
	en(E.rugido, function() Efectos.sonido("rugido", 1) end)
end

return Cinematica

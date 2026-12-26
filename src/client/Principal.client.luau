--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not game:IsLoaded() then game.Loaded:Wait() end

local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Peces = require(Compartido:WaitForChild("Peces"))
local Monstruos = require(script.Parent:WaitForChild("Monstruos"))
local Efectos = require(script.Parent:WaitForChild("Efectos"))
local Cinematica = require(script.Parent:WaitForChild("Cinematica"))
local Interfaz = require(script.Parent:WaitForChild("Interfaz"))
local Ambiente = require(script.Parent:WaitForChild("Ambiente"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local yo = Players.LocalPlayer

local remotos = ReplicatedStorage:WaitForChild("Remotos")
local Accion = remotos:WaitForChild("Accion") :: RemoteEvent
local Evento = remotos:WaitForChild("Evento") :: RemoteEvent

local pescando = false
local reducido = false
local estado = ""
local datos: any = nil

local function enviar(nombre: string, dato: any?)
	Accion:FireServer(nombre, dato)
end

Interfaz.iniciar(enviar, function(zona: string)
	if pescando then
		enviar("Tirar")
	elseif zona == "alimentar" then
		enviar("Alimentar", "TODO")
	else
		enviar("Lanzar")
	end
end, Cinematica.saltar, function()
	reducido = not reducido
	return reducido
end)
Efectos.cargarSonidos()
Efectos.iniciarPostura()
Monstruos.alEvolucionar = function(ficha, pos)
	if ficha == "M" .. yo.UserId then Efectos.sonido("rugido", 0.5) end
	Efectos.salpicar(pos, 10, 6)
end
Monstruos.iniciar()
task.spawn(Ambiente.iniciar)

local function miParcela(): number?
	local monstruos = workspace:FindFirstChild("Monstruos")
	local f = monstruos and monstruos:FindFirstChild("M" .. yo.UserId)
	return f and f:GetAttribute("Parcela") :: any
end

-- Al aparecer, la cámara queda detrás del jugador: criatura a la izquierda, camino y océano al frente
local function encuadrar()
	local limite = os.clock() + 10
	while not miParcela() and os.clock() < limite do task.wait(0.1) end
	local i = miParcela()
	if not i then return end
	task.wait(0.25)
	if workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable then return end
	local a = T.aparicion(i)
	workspace.CurrentCamera.CFrame = CFrame.lookAt((a * CFrame.new(1.5, 8.5, 13)).Position, (a * CFrame.new(0, 3.5, -6)).Position)
end
yo.CharacterAdded:Connect(function() task.spawn(encuadrar) end)
task.spawn(encuadrar)

-- Indicación en el muelle propio: desaparece con la primera captura
local guia: BasePart? = nil
local function actualizarGuia()
	local i = miParcela()
	local novato = datos and datos.masa == 0 and next(datos.inventario) == nil and datos.renacimientos == 0
	if novato and i and not guia then
		local P = Config.PARCELA
		local aro = Instance.new("Part")
		aro.Name, aro.Shape = "GuiaPesca", Enum.PartType.Cylinder
		aro.Anchored, aro.CanCollide, aro.CanTouch, aro.CanQuery, aro.CastShadow = true, false, false, false, false
		aro.Size, aro.Color, aro.Material, aro.Transparency = Vector3.new(0.15, 7, 7), Color3.fromRGB(110, 240, 250), Enum.Material.Neon, 0.35
		aro.CFrame = T.parcela(i) * CFrame.new(P.camino, 2.35, P.muelleFin + 7) * CFrame.Angles(0, 0, math.pi / 2)
		local g = Instance.new("BillboardGui")
		g.Size, g.StudsOffsetWorldSpace, g.AlwaysOnTop = UDim2.fromOffset(120, 30), Vector3.new(0, 6, 0), true
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundColor3, t.BackgroundTransparency = UDim2.fromScale(1, 1), Color3.fromRGB(20, 28, 66), 0.2
		t.Font, t.TextSize, t.TextColor3, t.Text = Enum.Font.FredokaOne, 16, Color3.new(1, 1, 1), "Pesca aquí"
		local u = Instance.new("UICorner")
		u.Parent = t
		t.Parent = g
		g.Parent = aro
		aro.Parent = workspace
		guia = aro
	elseif not novato and guia then
		guia:Destroy()
		guia = nil
	end
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local c = yo.Character
		local i = miParcela()
		local z = ""
		if c and i then
			local p = c:GetPivot().Position
			local radio = Vector3.new(p.X, 0, p.Z).Magnitude
			local lleno = datos ~= nil and next(datos.inventario) ~= nil
			if radio >= Config.PESCA_RADIO_MIN and radio <= Config.PESCA_RADIO_MAX then
				z = "pescar"
			elseif lleno and (estado == "Oceano" or (p - T.parcela(i).Position).Magnitude < 72) then
				z = "alimentar"
			end
		end
		Interfaz.zona(z)
	end
end)

local eventos: { [string]: (any) -> () } = {
	Mensaje = function(t) Interfaz.mensaje(t) end,
	Estado = function(e)
		estado, datos = e.estado, e
		if estado == "Batalla" then
			pescando = false
			Interfaz.pesca(nil)
		end
		Interfaz.estado(e)
		actualizarGuia()
	end,
	Lanzado = function()
		pescando = true
		Interfaz.pesca("Espera...", "espera")
	end,
	Pica = function()
		if not pescando then return end
		Interfaz.pesca("¡TIRA!", "alerta")
	end,
	Captura = function(d)
		pescando = false
		Interfaz.pesca(nil)
		if d.ok then
			local pez = Peces.catalogo()[d.id]
			local r = Config.RAREZAS[pez.rareza]
			Interfaz.mensaje((if d.perfecta then "¡PERFECTO! " else "") .. d.id .. " (" .. r.nombre .. ")", r.color)
		else
			Interfaz.mensaje(d.texto)
		end
	end,
	Boya = function(d) Efectos.boya(d) end,
	Comer = function(d)
		local m = workspace:FindFirstChild("Monstruos")
		local f = m and m:FindFirstChild(d.ficha)
		local dentro = f and f:GetAttribute("Estado") == "Acuario"
		Efectos.comer(d.ficha, d.desde, d.peces, if f and dentro then f:GetAttribute("Parcela") :: any else nil)
	end,
	Mutacion = function(m)
		if m ~= "" then Interfaz.mensaje("🧬 ¡Mutación: " .. m .. "!", if m == "Quimera" then Config.COLOR_QUIMERA else Config.ELEMENTOS[m].color) end
	end,
	Escape = function(e)
		Cinematica.efectos(e, reducido)
		local function mirar()
			Interfaz.modoCine(true)
			Cinematica.camara(e, reducido, function() Interfaz.modoCine(false) end)
		end
		if e.dueno == yo.UserId then return mirar() end
		-- A los demás no se les quita el control: la ven desde su sitio o eligen la cámara
		Interfaz.mensaje("🌊 ¡La criatura de " .. e.nombre .. " está rompiendo su acuario!")
		if estado ~= "Batalla" and not pescando then
			Interfaz.alVer = mirar
			Interfaz.ofrecerFuga(true)
			task.delay(Config.ESCAPE.impacto, function() Interfaz.ofrecerFuga(false) end)
		end
	end,
	Reto = function(d) Interfaz.reto(d) end,
	BatallaInicio = function(d) Interfaz.batallaInicio(d) end,
	BatallaRonda = function(d) Interfaz.batallaRonda(d) end,
	BatallaFin = function(d)
		Interfaz.mensaje(if d.gane then `🏆 ¡Victoria! +{d.premio} de masa` .. (if d.corona then " y 1 corona" else "") else "Derrota... ¡aliméntalo más!")
	end,
}

Evento.OnClientEvent:Connect(function(tipo: string, dato: any)
	local f = eventos[tipo]
	if f then f(dato) end
end)
enviar("Listo")

--!strict
-- Dibuja y anima todos los monstruos en el cliente a partir de los atributos de su ficha.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Reglas = require(Compartido:WaitForChild("Reglas"))
local T = require(Compartido:WaitForChild("Trayectorias"))

local Monstruos = {}
local SEGMENTOS = 16

type Pieza = { parte: BasePart, seg: number, cf: CFrame, tam: Vector3, papel: string }
type Visual = {
	ficha: Instance, modelo: Model, piezas: { Pieza }, cadena: { Vector3 }?,
	largo: number, largoAplicado: number, aspecto: string, texto: TextLabel, vida: Frame, fondoVida: Frame,
	mandibula: number, particulas: ParticleEmitter,
}
local visuales: { [Instance]: Visual } = {}

-- Grosor relativo del cuerpo en cada segmento
local function perfil(i: number): number
	local u = (i - 1) / (SEGMENTOS - 1)
	return 0.72 + 0.5 * math.sin(math.min(u * 1.6, 1) * math.pi) * (1 - u) - 0.55 * u ^ 1.5
end

local function construir(ficha: Instance): Visual
	local modelo = Instance.new("Model")
	modelo.Name = ficha.Name
	local piezas: { Pieza } = {}
	local function pieza(clase: string, seg: number, cf: CFrame, tam: Vector3, papel: string): BasePart
		local p = Instance.new(if clase == "cuna" then "WedgePart" else "Part") :: BasePart
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.CastShadow = papel == "lomo"
		p.Material = Enum.Material.SmoothPlastic
		if clase == "esfera" then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		p.Parent = modelo
		table.insert(piezas, { parte = p, seg = seg, cf = cf, tam = tam, papel = papel })
		return p
	end
	-- Medidas en "radios" del cuerpo; -Z es hacia adelante. El segmento 1 es la cabeza.
	for i = 2, SEGMENTOS do
		local g = perfil(i)
		pieza("esfera", i, CFrame.new(), Vector3.new(2 * g, 2 * g, 2.6), "lomo")
		pieza("esfera", i, CFrame.new(0, -0.22 * g, 0), Vector3.new(1.7 * g, 1.75 * g, 2.4), "vientre")
		if i % 2 == 0 and i < SEGMENTOS then
			pieza("cuna", i, CFrame.new(0, g * 1.25, 0.1), Vector3.new(0.14, 0.9 * g, 1.1), "aleta")
		end
	end
	pieza("esfera", 1, CFrame.new(0, 0.15, -0.3), Vector3.new(2.1, 1.7, 3.1), "lomo")
	pieza("esfera", 1, CFrame.new(0, 0.05, -1.4), Vector3.new(1.45, 0.95, 1.9), "lomo")
	pieza("esfera", 1, CFrame.new(0, -0.5, -1.0), Vector3.new(1.35, 0.5, 2.4), "mandibula")
	for _, x in ipairs({ -1, 1 }) do
		pieza("esfera", 1, CFrame.new(x * 0.78, 0.5, -0.85), Vector3.new(0.42, 0.42, 0.5), "ojo")
		pieza("esfera", 1, CFrame.new(x * 0.9, 0.52, -1.0), Vector3.new(0.2, 0.3, 0.24), "pupila")
		pieza("cuna", 1, CFrame.new(x * 0.6, 1.25, 0.5) * CFrame.Angles(math.rad(-35), 0, 0), Vector3.new(0.28, 1.3, 0.5), "cuerno")
		for k = 0, 2 do
			pieza("cuna", 1, CFrame.new(x * (0.52 - k * 0.1), -0.3, -1.4 - k * 0.35) * CFrame.Angles(math.pi, 0, 0), Vector3.new(0.14, 0.34, 0.16), "diente")
		end
		pieza("cuna", 5, CFrame.new(x * 1.7, -0.4, 0.3) * CFrame.Angles(0, 0, x * math.rad(-105)), Vector3.new(0.14, 1.9, 1.5), "aletaLateral")
		pieza("cuna", SEGMENTOS, CFrame.new(x * 0.7, 0, 1.2) * CFrame.Angles(0, 0, x * math.rad(-75)), Vector3.new(0.14, 1.7, 1.7), "aletaLateral")
	end
	for k = 0, 4 do
		local a = k / 5 * 2 * math.pi
		pieza("caja", 1, CFrame.new(math.cos(a) * 0.6, 1.25, 0.05 + math.sin(a) * 0.6), Vector3.new(0.3, 0.75, 0.3), "corona")
	end

	local particulas = Instance.new("ParticleEmitter")
	particulas.Rate, particulas.Lifetime = 0, NumberRange.new(0.8, 1.6)
	particulas.Speed, particulas.LightEmission = NumberRange.new(1, 4), 0.8
	particulas.SpreadAngle = Vector2.new(180, 180)
	particulas.Parent = piezas[7].parte

	local gui = Instance.new("BillboardGui")
	gui.Size, gui.AlwaysOnTop, gui.MaxDistance = UDim2.fromOffset(190, 54), true, 420
	gui.Adornee = piezas[1].parte
	local texto = Instance.new("TextLabel")
	texto.Size, texto.BackgroundTransparency = UDim2.new(1, 0, 0, 38), 1
	texto.Font, texto.TextSize = Enum.Font.FredokaOne, 16
	texto.TextColor3, texto.TextStrokeTransparency = Color3.new(1, 1, 1), 0.4
	texto.Parent = gui
	local fondo = Instance.new("Frame")
	fondo.Position, fondo.Size = UDim2.new(0.1, 0, 0, 42), UDim2.new(0.8, 0, 0, 9)
	fondo.BackgroundColor3, fondo.BorderSizePixel, fondo.Visible = Color3.fromRGB(30, 30, 40), 0, false
	fondo.Parent = gui
	local vida = Instance.new("Frame")
	vida.Size, vida.BorderSizePixel, vida.BackgroundColor3 = UDim2.fromScale(1, 1), 0, Color3.fromRGB(90, 230, 110)
	vida.Parent = fondo
	gui.Parent = modelo
	modelo.Parent = workspace.CurrentCamera

	return {
		ficha = ficha, modelo = modelo, piezas = piezas, cadena = nil, largo = 6, largoAplicado = 0,
		aspecto = "", texto = texto, vida = vida, fondoVida = fondo, mandibula = 0, particulas = particulas,
	}
end

local function pintar(v: Visual)
	local f = v.ficha
	local esp = Config.ESPECIES[(f:GetAttribute("Especie") :: any) or "Serpiente"] or Config.ESPECIES.Serpiente
	local mut = (f:GetAttribute("Mutacion") :: any) or ""
	local elem = Config.ELEMENTOS[mut]
	local acento: Color3? = if elem then elem.color elseif mut == "Quimera" then Config.COLOR_QUIMERA else nil
	for _, p in ipairs(v.piezas) do
		local b, papel = p.parte, p.papel
		b.Material = Enum.Material.SmoothPlastic
		if papel == "lomo" then
			b.Color = if acento then esp.lomo:Lerp(acento, 0.4) else esp.lomo
			if mut == "Quimera" then b.Color = esp.lomo:Lerp(Color3.fromHSV(p.seg / SEGMENTOS, 0.7, 1), 0.55) end
		elseif papel == "vientre" or papel == "mandibula" then
			b.Color = if acento then esp.vientre:Lerp(acento, 0.35) else esp.vientre
		elseif papel == "aleta" or papel == "aletaLateral" then
			b.Color = acento or esp.lomo:Lerp(esp.vientre, 0.5)
			if acento then b.Material = Enum.Material.Neon end
		elseif papel == "cuerno" or papel == "diente" then
			b.Color = Color3.fromRGB(245, 235, 210)
		elseif papel == "ojo" then
			b.Color, b.Material = acento or Color3.fromRGB(255, 220, 90), Enum.Material.Neon
		elseif papel == "pupila" then
			b.Color = Color3.fromRGB(15, 15, 20)
		elseif papel == "corona" then
			b.Color, b.Material = Color3.fromRGB(255, 205, 50), Enum.Material.Metal
			b.Transparency = if f:GetAttribute("Rey") then 0 else 1
		end
	end
	v.particulas.Rate = if acento then 14 else 0
	v.particulas.Color = ColorSequence.new(acento or Color3.new(1, 1, 1))
	v.largoAplicado = 0 -- fuerza recalcular tamaños (cuernos y aletas cambian por especie)
end

local function objetivo(f: Instance, t: number): Vector3
	local function n(k: string): number
		return (f:GetAttribute(k) :: any) or 1
	end
	local estado = f:GetAttribute("Estado")
	if estado == "Rompiendo" then return T.escape(n("Parcela"), n("Semilla"), n("T0"), t) end
	if estado == "Batalla" then return T.batalla(n("Puesto"), n("Lado"), n("Semilla"), n("T0"), t) end
	if estado == "Oceano" then return T.oceano(n("Semilla"), t) end
	return T.acuario(n("Parcela"), t)
end

function Monstruos.cabeza(nombre: string): Vector3?
	for f, v in pairs(visuales) do
		if f.Name == nombre and v.cadena then return v.cadena[1] end
	end
	return nil
end

function Monstruos.largo(nombre: string): number
	for f, v in pairs(visuales) do
		if f.Name == nombre then return v.largo end
	end
	return 10
end

function Monstruos.morder(nombre: string)
	for f, v in pairs(visuales) do
		if f.Name == nombre then v.mandibula = 1 end
	end
end

local partes: { BasePart } = {}
local marcos: { CFrame } = {}

local function actualizar(v: Visual, t: number, dt: number)
	local f = v.ficha
	local masa: number = (f:GetAttribute("Masa") :: any) or 0
	local estado = f:GetAttribute("Estado")
	local meta = Reglas.longitud(masa)
	if estado ~= "Oceano" and estado ~= "Batalla" then meta = math.min(meta, 62) end
	-- Crece a la vista, con un pequeño rebote de tamaño al tragar
	v.largo += (meta - v.largo) * (1 - math.exp(-dt * 2.2))
	v.mandibula = math.max(0, v.mandibula - dt * 1.8)
	local L = v.largo
	local radio = L * 0.075 * (1 + 0.12 * math.sin(v.mandibula * math.pi))
	local paso = L / SEGMENTOS

	local cabeza = objetivo(f, t)
	local c: { Vector3 } = v.cadena or {}
	if #c == 0 or (c[1] - cabeza).Magnitude > 60 then
		local atras = cabeza - objetivo(f, t + 0.1)
		atras = if atras.Magnitude > 0.001 then atras.Unit else Vector3.zAxis
		for i = 1, SEGMENTOS do c[i] = cabeza + atras * paso * (i - 1) end
		v.cadena = c
	end
	c[1] = cabeza
	for i = 2, SEGMENTOS do
		local d = c[i] - c[i - 1]
		c[i] = c[i - 1] + (if d.Magnitude > 0.001 then d.Unit else Vector3.zAxis) * paso
	end

	local segs: { CFrame } = {}
	for i = 1, SEGMENTOS do
		local a, b = c[math.max(i - 1, 1)], c[math.min(i + 1, SEGMENTOS)]
		local dir = a - b
		local arriba = if math.abs(dir.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		segs[i] = CFrame.lookAt(c[i], c[i] + dir, arriba)
	end

	local reescalar = math.abs(radio - v.largoAplicado) > 0.004 * radio
	if reescalar then v.largoAplicado = radio end
	local esp = Config.ESPECIES[(f:GetAttribute("Especie") :: any) or "Serpiente"] or Config.ESPECIES.Serpiente
	local boca = math.sin(v.mandibula * math.pi)
	if estado == "Rompiendo" or estado == "Batalla" then boca = math.max(boca, 0.6 + 0.4 * math.sin(t * 5)) end
	for _, p in ipairs(v.piezas) do
		local cf = p.cf
		if reescalar then
			local k = if p.papel == "cuerno" then esp.cuernos elseif p.papel == "aleta" or p.papel == "aletaLateral" then esp.aletas else 1
			local tam = p.tam * radio
			if k ~= 1 then tam = Vector3.new(tam.X, tam.Y * k, tam.Z) end
			p.parte.Size = tam
		end
		if p.papel == "mandibula" then
			cf = CFrame.new(0, -0.3, 0.1) * CFrame.Angles(-boca * 0.5, 0, 0) * CFrame.new(0, -0.2, -1.1)
		elseif p.papel == "aletaLateral" then
			cf = cf * CFrame.Angles(0, 0, math.sin(t * 3) * 0.25)
		end
		table.insert(partes, p.parte)
		table.insert(marcos, segs[p.seg] * (cf.Rotation + cf.Position * radio))
	end

	local gui = v.texto.Parent :: BillboardGui
	gui.StudsOffsetWorldSpace = Vector3.new(0, radio * 2.5 + 2, 0)
	v.texto.Text = `{f:GetAttribute("Dueno")}\n{Config.ETAPAS[Reglas.etapa(masa)].nombre} · {math.floor(masa)}`
	v.fondoVida.Visible = estado == "Batalla"
	v.vida.Size = UDim2.fromScale(((f:GetAttribute("Vida") :: any) or 100) / 100, 1)
end

function Monstruos.iniciar()
	local carpeta = workspace:WaitForChild("Monstruos")
	local function agregar(f: Instance)
		local v = construir(f)
		visuales[f] = v
		pintar(v)
		for _, a in ipairs({ "Especie", "Mutacion", "Rey" }) do
			f:GetAttributeChangedSignal(a):Connect(function() pintar(v) end)
		end
	end
	carpeta.ChildAdded:Connect(agregar)
	carpeta.ChildRemoved:Connect(function(f)
		local v = visuales[f]
		if v then
			visuales[f] = nil
			v.modelo:Destroy()
		end
	end)
	for _, f in ipairs(carpeta:GetChildren()) do agregar(f) end
	RunService:BindToRenderStep("LeviathanMonstruos", Enum.RenderPriority.Camera.Value - 1, function(dt)
		table.clear(partes)
		table.clear(marcos)
		local t = workspace:GetServerTimeNow()
		for _, v in pairs(visuales) do actualizar(v, t, dt) end
		if #partes > 0 then workspace:BulkMoveTo(partes, marcos, Enum.BulkMoveMode.FireCFrameChanged) end
	end)
end

return Monstruos

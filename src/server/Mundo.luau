--!strict
-- Genera la laguna, las diez parcelas y el decorado al iniciar el servidor.
-- Si ya existía una versión anterior (carpetas "Parcelas"/"Decorado"), la sustituye: nunca se duplica.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local D = require(script.Parent:WaitForChild("Decorado"))
local C, pieza = D.C, D.pieza
local P = Config.PARCELA
local Mundo = {}

export type Parcela = {
	indice: number, cf: CFrame, aparicion: SpawnLocation, letrero: TextLabel,
	frente: BasePart, agua: BasePart, rompibles: { BasePart }, dueno: Player?,
}
Mundo.parcelas = {} :: { Parcela }

-- Fondo escalonado: orilla clara y poco profunda, centro oscuro. {radio, profundidad}
Mundo.ESCALONES = { { Config.RADIO_OCEANO, 12 }, { 206, 20 }, { 194, 32 }, { 182, 46 }, { 170, 60 } }

function Mundo.terreno()
	local t = workspace.Terrain
	local M = Enum.Material
	t:SetMaterialColor(M.Sand, C.arena)
	t:SetMaterialColor(M.Grass, C.cesped)
	t:SetMaterialColor(M.Slate, Color3.fromRGB(38, 70, 120))
	t:FillCylinder(CFrame.new(0, -40, 0), 80, 385, M.Grass)
	t:FillCylinder(CFrame.new(0, -40, 0), 80, 256, M.Sand)
	t:FillCylinder(CFrame.new(0, -70, 0), 20, 200, M.Slate) -- lecho oscuro del centro
	local R = Config.RADIO_OCEANO
	t:FillCylinder(CFrame.new(0, 3, 0), 14, R, M.Air)
	for _, e in ipairs(Mundo.ESCALONES) do
		local alto = e[2] + Config.NIVEL_AGUA
		t:FillCylinder(CFrame.new(0, Config.NIVEL_AGUA - alto / 2, 0), alto, e[1], M.Water)
	end
	local r = Random.new(11)
	for i = 1, 30 do -- orilla irregular, fuera del eje de los muelles
		local a = (i + 0.5) / 30 * 2 * math.pi
		t:FillBall(Vector3.new(math.cos(a) * 233, -9, math.sin(a) * 233), r:NextNumber(8, 11), M.Sand)
	end
	t.WaterColor = Color3.fromRGB(20, 150, 190)
	t.WaterTransparency = 0.55
	t.WaterReflectance = 0.35
	t.WaterWaveSize, t.WaterWaveSpeed = 0.18, 9
end

function Mundo.luz()
	local function poner(clase: string, props: { [string]: any })
		local v = Lighting:FindFirstChild("Laguna" .. clase)
		if v then v:Destroy() end
		local o: any = Instance.new(clase :: any)
		o.Name = "Laguna" .. clase
		for k, x in pairs(props) do o[k] = x end
		o.Parent = Lighting
	end
	Lighting.ClockTime, Lighting.Brightness = 13.6, 2.8
	Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(110, 120, 140), Color3.fromRGB(150, 160, 180)
	Lighting.GlobalShadows = true
	poner("Atmosphere", { Density = 0.22, Offset = 0.1, Color = Color3.fromRGB(200, 226, 255), Decay = Color3.fromRGB(120, 170, 220), Glare = 0.1, Haze = 0.8 })
	poner("BloomEffect", { Intensity = 0.35, Size = 18, Threshold = 1.6 })
	poner("ColorCorrectionEffect", { Saturation = 0.14, Contrast = 0.06 })
	poner("SunRaysEffect", { Intensity = 0.06, Spread = 0.7 })
end

function Mundo.crearAcuario(m: Instance, i: number, r: Random): (BasePart, BasePart, { BasePart })
	local tam = T.TAMANO_ACUARIO
	local c = T.centroAcuario(i)
	local hx, hy, hz = tam.X / 2, tam.Y / 2, tam.Z / 2
	-- Pedestal escalonado de piedra marina
	pieza(m, "caja", Vector3.new(tam.X + 8, 1, tam.Z + 8), c * CFrame.new(0, -hy - 1.5, 0), C.rocaOscura, true)
	pieza(m, "caja", Vector3.new(tam.X + 4, 1.2, tam.Z + 4), c * CFrame.new(0, -hy - 0.6, 0), C.marino, true)

	local function vidrio(nombre: string, t: Vector3, pos: CFrame): BasePart
		local p = pieza(m, "caja", t, c * pos, Color3.fromRGB(150, 232, 246), true)
		p.Name, p.Transparency, p.CastShadow, p.CanQuery = nombre, 0.84, false, false -- CanQuery off: la cámara no choca
		return p
	end
	local frente = vidrio("Frente", Vector3.new(tam.X, tam.Y, 0.6), CFrame.new(0, 0, -hz))
	vidrio("Fondo", Vector3.new(tam.X, tam.Y, 0.6), CFrame.new(0, 0, hz))
	vidrio("LadoA", Vector3.new(0.6, tam.Y, tam.Z), CFrame.new(-hx, 0, 0))
	vidrio("LadoB", Vector3.new(0.6, tam.Y, tam.Z), CFrame.new(hx, 0, 0))
	-- Superficie del agua: una sola lámina, para no apilar transparencias
	local agua = pieza(m, "caja", Vector3.new(tam.X - 1, 0.3, tam.Z - 1), c * CFrame.new(0, hy - 2.4, 0), Color3.fromRGB(90, 215, 235))
	agua.Name, agua.Transparency = "Agua", 0.55

	local rompibles: { BasePart } = { frente, agua }
	local function viga(t: Vector3, pos: CFrame, rompe: boolean?)
		local v = pieza(m, "caja", t, c * pos, C.marino, true)
		if rompe then table.insert(rompibles, v) end
	end
	for _, y in ipairs({ -1, 1 }) do
		viga(Vector3.new(tam.X, 1.7, 1.7), CFrame.new(0, y * hy, -hz), y == 1)
		viga(Vector3.new(tam.X, 1.7, 1.7), CFrame.new(0, y * hy, hz))
		for _, x in ipairs({ -1, 1 }) do viga(Vector3.new(1.7, 1.7, tam.Z), CFrame.new(x * hx, y * hy, 0)) end
	end
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			viga(Vector3.new(1.7, tam.Y, 1.7), CFrame.new(x * hx, 0, z * hz))
			for _, y in ipairs({ -1, 1 }) do -- refuerzo dorado en tres brazos, solo en la esquina
				local e = CFrame.new(x * hx, y * hy, z * hz)
				pieza(m, "caja", Vector3.new(5.4, 2.3, 2.3), c * e * CFrame.new(-x * 1.6, 0, 0), C.oro)
				pieza(m, "caja", Vector3.new(2.32, 5.4, 2.32), c * e * CFrame.new(0, -y * 1.6, 0), C.oro)
				pieza(m, "caja", Vector3.new(2.34, 2.34, 5.4), c * e * CFrame.new(0, 0, -z * 1.6), C.oro)
			end
		end
	end
	for _, z in ipairs({ -1, 1 }) do -- borde cian bajo las vigas superiores
		local b = pieza(m, "caja", Vector3.new(tam.X - 3, 0.35, 0.35), c * CFrame.new(0, hy - 1.05, z * hz), C.cian)
		b.Material = Enum.Material.Neon
		if z == -1 then table.insert(rompibles, b) end
	end
	for _, x in ipairs({ -1, 1 }) do
		pieza(m, "caja", Vector3.new(0.35, 0.35, tam.Z - 3), c * CFrame.new(x * hx, hy - 1.05, 0), C.cian).Material = Enum.Material.Neon
	end
	-- Interior: mismo reparto para todos; el centro queda libre para nadar
	pieza(m, "caja", Vector3.new(tam.X - 1, 1, tam.Z - 1), c * CFrame.new(0, -hy + 0.5, 0), C.arena)
	local fondo = -hy + 1
	for k, d in ipairs({ { 19, 10 }, { -19, 9 }, { 20, -9 }, { -18, -10 } }) do
		local e = c * CFrame.new(d[1], fondo, d[2])
		D.coral(m, e, r:NextNumber(3.4, 5), r, if k == 3 then C.naranja else C.coral)
		pieza(m, "caja", Vector3.new(3, 1.8, 2.6), e * CFrame.new(if d[1] > 0 then -3.6 else 3.6, 0.5, 1) * CFrame.Angles(0, k, 0.1), C.roca)
	end
	D.alga(m, c * CFrame.new(-21, fondo, 0), 10)
	D.alga(m, c * CFrame.new(-12, fondo, -12), 8)
	D.alga(m, c * CFrame.new(21, fondo, -2), 7)
	return frente, agua, rompibles
end

function Mundo.crearParcela(i: number, padre: Instance): Parcela
	local cf = T.parcela(i)
	local r = Random.new(100 + i) -- semilla estable: cada parcela se ve igual en cada servidor
	local m = Instance.new("Model")
	m.Name = "Parcela" .. i
	-- Base escalonada: piedra marina y césped, con peldaños bajos que se suben andando
	pieza(m, "caja", Vector3.new(118, 1.6, 88), cf * CFrame.new(-10, 0.8, 1), C.rocaOscura, true)
	pieza(m, "caja", Vector3.new(112, 1.4, 82), cf * CFrame.new(-10, 2.3, 1), C.cesped, true).Name = "Base"
	pieza(m, "caja", Vector3.new(16, 1.5, 5), cf * CFrame.new(P.camino, 0.75, -45), C.losa, true)
	pieza(m, "caja", Vector3.new(16, 1.5, 5), cf * CFrame.new(P.camino, 0.75, 47), C.losa, true)

	for k = 0, 8 do -- losas crema: dos cajas giradas dan un contorno irregular
		local z = 27 - k * 7.8
		local l = cf * CFrame.new(P.camino + r:NextNumber(-0.7, 0.7), P.suelo + 0.06, z) * CFrame.Angles(0, r:NextNumber(-0.2, 0.2), 0)
		pieza(m, "caja", Vector3.new(8.4, 0.22, 4.6), l, C.losa)
		pieza(m, "caja", Vector3.new(6, 0.24, 6.2), l * CFrame.Angles(0, 0.35, 0), C.losa)
	end
	D.muelle(m, cf, P.camino, P.muelleInicio, P.muelleFin, 2, r)
	local frente, agua, rompibles = Mundo.crearAcuario(m, i, r)

	-- Vegetación en los bordes: deja libres camino, cámara y vista del acuario
	D.palmera(m, cf * CFrame.new(36, P.suelo, -26), r:NextNumber(26, 31), r)
	D.palmera(m, cf * CFrame.new(-61, P.suelo, 34), r:NextNumber(27, 33), r)
	D.basalto(m, cf * CFrame.new(37, P.suelo, 6), 8, r)
	D.basalto(m, cf * CFrame.new(-60, P.suelo, -33), 7, r)
	D.helecho(m, cf * CFrame.new(30, P.suelo, 2), 5.5, r)
	D.helecho(m, cf * CFrame.new(33, P.suelo, -33), 5, r)
	D.helecho(m, cf * CFrame.new(-50, P.suelo, 33), 5.5, r)
	for k = 1, 3 do
		D.flor(m, cf * CFrame.new(28 + r:NextNumber(-3, 5), P.suelo + 1, 14 - k * 9) * CFrame.Angles(0.3, k, 0), r:NextNumber(2, 2.8))
	end

	-- Cartel discreto junto al acuario, de cara a la aparición
	local s0 = cf * CFrame.new(-6.5, P.suelo, 13) * CFrame.Angles(0, 0.2, 0)
	pieza(m, "caja", Vector3.new(0.7, 4, 0.7), s0 * CFrame.new(0, 2, 0), C.maderaOscura, true)
	local cartel = pieza(m, "caja", Vector3.new(7.5, 2.3, 0.5), s0 * CFrame.new(0, 4, 0.3), C.madera)
	cartel.Name = "Cartel"
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud, gui.MaxDistance = 40, 90
	gui.Parent = cartel
	local texto = Instance.new("TextLabel")
	texto.Position, texto.Size = UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.76)
	texto.BackgroundTransparency = 1
	texto.TextScaled = true
	texto.Font = Enum.Font.FredokaOne
	texto.TextColor3 = Color3.fromRGB(255, 244, 220)
	texto.Text = "Acuario libre"
	texto.Parent = gui

	local s = Instance.new("SpawnLocation")
	s.Name = "Aparicion"
	s.Size = Vector3.new(7, 0.3, 7)
	s.CFrame = T.aparicion(i) * CFrame.new(0, 0.1, 0)
	s.Anchored, s.Neutral, s.Duration, s.CanCollide = true, true, 0, false
	s.Color = C.losa
	s.Material = Enum.Material.SmoothPlastic
	s.TopSurface = Enum.SurfaceType.Smooth
	s.Parent = m
	m.Parent = padre
	return { indice = i, cf = cf, aparicion = s, letrero = texto, frente = frente, agua = agua, rompibles = rompibles, dueno = nil }
end

function Mundo.cristalRoto(p: Parcela, roto: boolean)
	for _, x in ipairs(p.rompibles) do
		local base = x:GetAttribute("Opacidad")
		if type(base) ~= "number" then
			base = x.Transparency
			x:SetAttribute("Opacidad", base)
		end
		x.Transparency = if roto then 1 else base :: number
		if x ~= p.agua and x.Material ~= Enum.Material.Neon then x.CanCollide = not roto end
	end
end

function Mundo.decorado()
	local viejo = workspace:FindFirstChild("Decorado")
	if viejo then viejo:Destroy() end
	local m = Instance.new("Folder")
	m.Name = "Decorado"
	local r = Random.new(2024)
	local function en(grados: number, radio: number, y: number): CFrame
		local a = math.rad(grados)
		local p = Vector3.new(math.cos(a) * radio, y, math.sin(a) * radio)
		return CFrame.lookAt(p, Vector3.new(0, y, 0))
	end
	local function distancia(a: number, b: number): number
		return math.abs((a - b + 180) % 360 - 180)
	end

	-- Acantilados en tres terrazas, con hueco para el arco
	for fila, f in ipairs({ { 366, 40, 10, 20, 24 }, { 386, 42, 26, 44, 26 }, { 410, 44, 46, 74, 30 } }) do
		for k = 1, f[2] do
			local g = (k + fila * 0.4) / f[2] * 360
			local arco = distancia(g, Config.ANGULO_ARCO)
			local cascada = math.min(distancia(g, Config.ANGULOS_CASCADA[1]), distancia(g, Config.ANGULOS_CASCADA[2]))
			if arco > 15 then
				local h = r:NextNumber(f[3], f[4])
				if arco < 26 then h *= 0.5 end
				if cascada < 5 then h = if fila == 3 then 66 elseif fila == 2 then 30 else 3 end
				local ancho = 2 * math.pi * f[1] / f[2] * r:NextNumber(1.02, 1.2)
				local c = en(g, f[1] + r:NextNumber(-4, 4), 0) * CFrame.Angles(0, r:NextNumber(-0.12, 0.12), 0)
				pieza(m, "caja", Vector3.new(ancho, h + 4, f[5]), c * CFrame.new(0, h / 2 - 2, 0), ({ C.roca, C.rocaOscura, C.rocaClara })[k % 3 + 1], true)
				pieza(m, "caja", Vector3.new(ancho + 1.6, 2.4, f[5] + 1.6), c * CFrame.new(0, h + 1, 0), if k % 2 == 0 then C.cesped else C.cespedOscuro, true)
				if cascada > 6 then
					local arriba = c * CFrame.new(r:NextNumber(-ancho / 4, ancho / 4), h + 2.2, -f[5] / 4)
					local que = (k + fila) % 5
					if que == 0 then D.palmera(m, arriba, r:NextNumber(20, 28), r, true)
					elseif que == 2 then D.helecho(m, arriba, 7, r)
					elseif que == 3 and fila < 3 then D.flor(m, arriba * CFrame.new(0, 1, 0) * CFrame.Angles(0.5, 0, 0), 4) end
				end
			end
		end
	end

	-- Dos cascadas con poza de espuma; el agua en movimiento la anima cada cliente
	for k, g in ipairs(Config.ANGULOS_CASCADA) do
		local c = en(g, 390, 0)
		local cas = Instance.new("Model")
		cas.Name = "Cascada" .. k
		local hoja = pieza(cas, "caja", Vector3.new(26, 66, 2), c * CFrame.new(0, 34, 0), Color3.fromRGB(120, 214, 248))
		hoja.Name, hoja.Transparency = "Hoja", 0.15
		pieza(cas, "caja", Vector3.new(26, 2.4, 14), c * CFrame.new(0, 67.4, 7), Color3.fromRGB(150, 226, 250))
		pieza(cas, "cilindro", Vector3.new(1, 40, 40), c * CFrame.new(0, 0.3, -20) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(70, 190, 225))
		for j = 1, 12 do
			pieza(cas, "bola", Vector3.one * r:NextNumber(3.5, 7), c * CFrame.new(r:NextNumber(-14, 14), 1, r:NextNumber(-9, -2)), Color3.fromRGB(240, 252, 255)).Transparency = 0.1
		end
		for j = 1, 9 do
			local a = j / 9 * math.pi
			D.basalto(cas, c * CFrame.new(math.cos(a) * 22, 0, -19 - math.sin(a) * 20), 5, r)
		end
		cas.Parent = m
	end

	-- Gran arco: referencia visual desde cualquier muelle
	local arco = Instance.new("Model")
	arco.Name = "Arco"
	local ca = en(Config.ANGULO_ARCO, 366, 0)
	D.arco(arco, ca)
	for _, x in ipairs({ -1, 1 }) do
		for k = 1, 4 do D.basalto(arco, ca * CFrame.new(x * (46 + k * 6), 0, -10 + k * 6), 22 - k * 2, r) end
		D.cristal(arco, ca * CFrame.new(x * 70, 9, -14), 34)
		D.cristal(arco, ca * CFrame.new(x * 32, 0, -18), 14)
	end
	arco.Parent = m

	-- Entre parcelas: paseo de arena despejado; grupos en el césped y arrecife bajo el agua
	for i = 1, Config.PARCELAS do
		local g = (i - 0.5) / Config.PARCELAS * 360
		if distancia(g, Config.ANGULO_ARCO) > 8 and distancia(g, Config.ANGULOS_CASCADA[1]) > 8 and distancia(g, Config.ANGULOS_CASCADA[2]) > 8 then
			D.palmera(m, en(g + 1.5, 285, 0), r:NextNumber(26, 34), r)
			D.palmera(m, en(g - 2.2, 300, 0), r:NextNumber(20, 26), r)
			D.basalto(m, en(g - 1, 272, 0), 9, r)
			D.helecho(m, en(g + 2.4, 270, 0), 6, r)
			D.flor(m, en(g + 0.4, 266, 1.2) * CFrame.Angles(0.3, 0, 0), 3)
		end
		for k = 1, 3 do -- arrecife en el escalón poco profundo
			local a = g - 7 + k * 3.6
			local c = en(a, 216 + (k % 2) * 5, -11.8)
			D.coral(m, c, r:NextNumber(3.5, 5.5), r, if (i + k) % 2 == 0 then C.coral else C.naranja)
			pieza(m, "caja", Vector3.new(6, 3, 5), c * CFrame.new(4, 0.6, 2) * CFrame.Angles(0.1, k, 0), C.roca)
		end
	end

	-- Horizonte: mar abierto tras el arco, islotes y muro invisible
	for k = 1, 16 do
		local c = en(k / 16 * 360, 668, -4)
		pieza(m, "caja", Vector3.new(400, 2, 580), c, Color3.fromRGB(28, 132, 190))
	end
	for k, g in ipairs({ 78, 84, 97, 104 }) do
		local c = en(g, 800 + k * 30, -4)
		for j = 1, 3 do
			local h = 22 + ((k + j) % 3) * 14
			pieza(m, "caja", Vector3.new(38, h, 34), c * CFrame.new((j - 2) * 26, h / 2, 0) * CFrame.Angles(0, j, 0), C.roca)
			pieza(m, "caja", Vector3.new(40, 4, 36), c * CFrame.new((j - 2) * 26, h, 0) * CFrame.Angles(0, j, 0), C.cespedOscuro)
		end
	end
	for k = 1, 32 do
		local w = pieza(m, "caja", Vector3.new(80, 260, 2), en(k / 32 * 360, 384, 100), C.roca, true)
		w.Name, w.Transparency, w.CastShadow, w.CanQuery = "Limite", 1, false, false
	end
	m.Parent = workspace
end

function Mundo.iniciar()
	local viejo = workspace:FindFirstChild("Parcelas")
	if viejo then viejo:Destroy() end
	table.clear(Mundo.parcelas)
	Mundo.terreno()
	Mundo.luz()
	Mundo.decorado()
	local c = Instance.new("Folder")
	c.Name = "Parcelas"
	for i = 1, Config.PARCELAS do
		table.insert(Mundo.parcelas, Mundo.crearParcela(i, c))
	end
	c.Parent = workspace
end

function Mundo.asignar(j: Player): Parcela?
	for _, p in ipairs(Mundo.parcelas) do
		if not p.dueno then
			p.dueno = j
			p.letrero.Text = "Acuario de " .. j.DisplayName
			return p
		end
	end
	return nil
end

function Mundo.liberar(p: Parcela)
	p.dueno = nil
	p.letrero.Text = "Acuario libre"
	Mundo.cristalRoto(p, false)
end

return Mundo

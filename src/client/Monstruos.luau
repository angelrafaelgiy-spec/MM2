--!strict
-- Dibuja y anima todos los monstruos en el cliente a partir de los atributos de su ficha.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Reglas = require(Compartido:WaitForChild("Reglas"))
local T = require(Compartido:WaitForChild("Trayectorias"))

local Monstruos = {}
local N = 18

-- Silueta por etapa: Cría, Joven, Adulto, Coloso, Leviatán, Rey Abisal. Se interpola al evolucionar.
local FORMA = {
	grosor = { 0.125, 0.102, 0.087, 0.08, 0.077, 0.078 },
	cabeza = { 1.8, 1.5, 1.28, 1.22, 1.3, 1.38 },
	ojo = { 1.5, 1.2, 0.9, 0.75, 0.7, 0.7 },
	hocico = { 0.72, 0.88, 1.1, 1.28, 1.4, 1.45 },
	cuerno = { 0.4, 0.6, 0.8, 1, 1.25, 1.45 },
	oreja = { 0.62, 0.78, 0.95, 1.05, 1.2, 1.3 },
	parpado = { 1, 1, 0.7, 0.55, 0.5, 0.5 }, -- ojos redondos de cría, mirada afilada de adulto
	cresta = { 0.85, 1, 1.15, 1.35, 1.65, 1.9 },
	aleta = { 1.25, 1.1, 1, 1.05, 1.25, 1.4 },
}
local function forma(que: { number }, s: number): number
	local i = math.clamp(math.floor(s), 1, 5)
	return que[i] + (que[i + 1] - que[i]) * math.clamp(s - i, 0, 1)
end

type Pieza = {
	parte: BasePart, seg: number, cf: CFrame, tam: Vector3, papel: string,
	desde: number, hasta: number, visible: boolean,
}
type Visual = {
	ficha: Instance, modelo: Model, piezas: { Pieza }, cadena: { Vector3 }, derechas: { Vector3 },
	largo: number, radio: number, etapa: number, radioAplicado: number, etapaAplicada: number,
	texto: TextLabel, vida: Frame, fondoVida: Frame, gui: BillboardGui, particulas: ParticleEmitter,
	bocado: number, atento: number, hambre: number, comida: Vector3?, comidaHasta: number, saltos: number, etapaVista: number,
}
local visuales: { [Instance]: Visual } = {}
Monstruos.alEvolucionar = nil :: ((string, Vector3) -> ())?

local function perfil(i: number): number
	local u = (i - 1) / (N - 1)
	return 0.78 + 0.42 * math.sin(math.min(u * 1.7, 1) * math.pi) * (1 - u) - 0.6 * u ^ 1.6
end

local function construir(ficha: Instance): Visual
	local modelo = Instance.new("Model")
	modelo.Name = ficha.Name
	local piezas: { Pieza } = {}
	local function pieza(clase: string, seg: number, cf: CFrame, tam: Vector3, papel: string, desde: number?, hasta: number?): BasePart
		local p = Instance.new(if clase == "cuna" then "WedgePart" else "Part") :: BasePart
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.CastShadow = papel == "lomo"
		p.Material = Enum.Material.SmoothPlastic
		if clase == "esfera" then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		table.insert(piezas, { parte = p, seg = seg, cf = cf, tam = tam, papel = papel, desde = desde or 1, hasta = hasta or 9, visible = false })
		return p
	end
	local function giro(x: number, y: number, z: number): CFrame
		return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
	end
	-- Medidas en radios del cuerpo; -Z es hacia adelante. El segmento 1 es la cabeza.
	for i = 2, N do
		local g = perfil(i)
		pieza("esfera", i, CFrame.new(), Vector3.new(2 * g, 2 * g, 2.5), "lomo")
		pieza("esfera", i, CFrame.new(0, -0.2 * g, 0), Vector3.new(1.62 * g, 1.8 * g, 2.3), "vientre")
		if i <= N - 2 then
			local h = 0.55 + 0.75 * math.sin((i - 1) / (N - 2) * math.pi)
			pieza("cuna", i, CFrame.new(0, g + h * 0.36, 0.25), Vector3.new(0.16, h, 1.25), "cresta")
		end
		for _, x in ipairs({ -1, 1 }) do
			if i <= 14 then -- placas de armadura: primero alternas, luego completas
				pieza("caja", i, CFrame.new(x * 0.56 * g, 0.8 * g, 0) * giro(-8, 0, -x * 40), Vector3.new(0.95 * g, 0.24, 1.15), "placa", if i % 2 == 0 then 3 else 4)
			end
			if i >= 3 and i <= 13 and i % 2 == 1 then
				local d = if i % 4 == 1 then 3 else 4
				pieza("caja", i, CFrame.new(x * 0.98 * g, 0.28 * g, 0.2) * giro(38, 0, 0), Vector3.new(0.16, 0.2, 1), "runa", d)
				pieza("caja", i, CFrame.new(x * 1.0 * g, -0.12 * g, -0.15) * giro(-38, 0, 0), Vector3.new(0.16, 0.2, 1), "runa", d + 1)
			end
		end
	end
	-- Cabeza
	pieza("esfera", 1, CFrame.new(0, 0.22, 0.1), Vector3.new(2.05, 1.85, 2.3), "lomo")
	pieza("esfera", 1, CFrame.new(0, 0.02, -1.1), Vector3.new(1.4, 1, 1.9), "hocico")
	pieza("caja", 1, CFrame.new(0, 0.42, -1.25) * giro(-9, 0, 0), Vector3.new(0.72, 0.3, 1.5), "hocicoPlaca", 3)
	pieza("esfera", 1, CFrame.new(0, -0.3, -1), Vector3.new(1.08, 0.4, 1.6), "boca")
	pieza("esfera", 1, CFrame.new(), Vector3.new(1.25, 0.46, 1.9), "mandibula")
	for _, x in ipairs({ -1, 1 }) do
		pieza("esfera", 1, CFrame.new(x * 0.78, 0.42, -0.62), Vector3.new(0.5, 0.62, 0.56), "ojo")
		pieza("esfera", 1, CFrame.new(x * 0.98, 0.6, -0.86), Vector3.new(0.17, 0.22, 0.17), "brillo", 1, 2)
		pieza("esfera", 1, CFrame.new(x * 0.36, 0.3, -1.95), Vector3.new(0.14, 0.14, 0.14), "nariz")
		pieza("caja", 1, CFrame.new(x * 0.74, 0.82, -0.62) * giro(14, x * 14, -x * 16), Vector3.new(0.62, 0.22, 1.05), "placa", 3)
		pieza("cuna", 1, CFrame.new(x * 1.2, 0.35, 0.75) * giro(0, x * 38, -x * 62), Vector3.new(0.13, 1.15, 1.25), "oreja")
		pieza("cuna", 1, CFrame.new(x * 1.15, -0.25, 0.85) * giro(0, x * 34, -x * 105), Vector3.new(0.12, 0.8, 1.2), "oreja", 3)
		-- Cuernos en dos tramos, barridos hacia atrás
		for k, c in ipairs({ { 0.52, 1.05, 0.35, 1, 2 }, { 0.85, 0.72, 0.62, 0.75, 4 }, { 0.24, 1.2, 0.85, 1.15, 6 } }) do
			local base = CFrame.new(x * c[1], c[2], c[3]) * giro(52, 0, -x * 12 * k)
			pieza("caja", 1, base * CFrame.new(0, 0.35 * c[4], 0), Vector3.new(0.3, 0.9, 0.3) * c[4], "cuerno", c[5])
			pieza("cuna", 1, base * CFrame.new(0, 1.15 * c[4], 0.02), Vector3.new(0.22, 0.95, 0.24) * c[4], "cuerno", c[5])
		end
		for k = 0, 3 do
			pieza("cuna", 1, CFrame.new(x * (0.56 - k * 0.09), -0.36, -0.75 - k * 0.32) * giro(180, 0, 0), Vector3.new(0.13, 0.36 - k * 0.03, 0.17), "diente", 2)
		end
		pieza("cuna", 4, CFrame.new(x * 1.45, -0.45, 0.35) * giro(0, x * 20, -x * 112), Vector3.new(0.14, 1.6, 1.5), "aletaLateral")
		pieza("cuna", 11, CFrame.new(x * 1.15, -0.3, 0.35) * giro(0, x * 20, -x * 108), Vector3.new(0.13, 1.2, 1.2), "aletaLateral", 3)
		pieza("cuna", N, CFrame.new(x * 0.62, 0, 1.3) * giro(0, 0, -x * 78), Vector3.new(0.13, 1.5, 2), "aletaLateral")
	end
	pieza("cuna", N, CFrame.new(0, 0.5, 1.2), Vector3.new(0.13, 1.1, 1.7), "cresta")
	for k = 0, 4 do
		local a = k / 5 * 2 * math.pi
		pieza("caja", 1, CFrame.new(math.cos(a) * 0.6, 1.35, 0.05 + math.sin(a) * 0.6), Vector3.new(0.3, 0.75, 0.3), "corona")
	end

	local particulas = Instance.new("ParticleEmitter")
	particulas.Rate, particulas.Lifetime = 0, NumberRange.new(0.8, 1.6)
	particulas.Speed, particulas.LightEmission = NumberRange.new(1, 4), 0.6
	particulas.SpreadAngle = Vector2.new(180, 180)
	particulas.Parent = piezas[9].parte

	local gui = Instance.new("BillboardGui")
	gui.Size, gui.AlwaysOnTop, gui.MaxDistance = UDim2.fromOffset(170, 48), true, 260
	gui.Adornee = piezas[1].parte
	local texto = Instance.new("TextLabel")
	texto.Size, texto.BackgroundTransparency = UDim2.new(1, 0, 0, 34), 1
	texto.Font, texto.TextSize = Enum.Font.FredokaOne, 14
	texto.TextColor3, texto.TextStrokeTransparency = Color3.new(1, 1, 1), 0.5
	texto.Parent = gui
	local fondo = Instance.new("Frame")
	fondo.Position, fondo.Size = UDim2.new(0.1, 0, 0, 37), UDim2.new(0.8, 0, 0, 8)
	fondo.BackgroundColor3, fondo.BorderSizePixel, fondo.Visible = Color3.fromRGB(30, 30, 40), 0, false
	fondo.Parent = gui
	local vida = Instance.new("Frame")
	vida.Size, vida.BorderSizePixel, vida.BackgroundColor3 = UDim2.fromScale(1, 1), 0, Color3.fromRGB(90, 230, 110)
	vida.Parent = fondo
	gui.Parent = modelo
	modelo.Parent = workspace.CurrentCamera

	local etapa = Reglas.etapa((ficha:GetAttribute("Masa") :: any) or 0)
	return {
		ficha = ficha, modelo = modelo, piezas = piezas, cadena = {}, derechas = {},
		largo = Reglas.longitud((ficha:GetAttribute("Masa") :: any) or 0), radio = 1, etapa = etapa, radioAplicado = 0, etapaAplicada = 0,
		texto = texto, vida = vida, fondoVida = fondo, gui = gui, particulas = particulas,
		bocado = 0, atento = 0, hambre = 0, comida = nil, comidaHasta = 0, saltos = 0, etapaVista = etapa,
	}
end

local NEGRO, BLANCO = Color3.fromRGB(18, 18, 30), Color3.new(1, 1, 1)
local function pintar(v: Visual)
	local f = v.ficha
	local esp = Config.ESPECIES[(f:GetAttribute("Especie") :: any) or "Serpiente"] or Config.ESPECIES.Serpiente
	local mut = (f:GetAttribute("Mutacion") :: any) or ""
	local elem = Config.ELEMENTOS[mut]
	local acento: Color3? = if elem then elem.color elseif mut == "Quimera" then Config.COLOR_QUIMERA else nil
	local adulto = math.clamp((v.etapa - 1) / 3, 0, 1)
	local lomo = esp.cria:Lerp(esp.lomo, adulto)
	if acento then lomo = lomo:Lerp(acento, 0.32) end
	local fiero = v.etapa >= 3
	for _, p in ipairs(v.piezas) do
		local b, papel = p.parte, p.papel
		local neon = false
		if papel == "lomo" or papel == "hocico" then
			b.Color = if mut == "Quimera" then lomo:Lerp(Color3.fromHSV(p.seg / N, 0.6, 1), 0.45) else lomo
		elseif papel == "vientre" or papel == "mandibula" then
			b.Color = esp.vientre:Lerp(lomo, if papel == "mandibula" then 0.25 else 0)
		elseif papel == "placa" or papel == "hocicoPlaca" then
			b.Color = if acento then esp.placa:Lerp(acento, 0.2) else esp.placa
		elseif papel == "cresta" or papel == "aletaLateral" then
			b.Color = if acento then esp.aleta:Lerp(acento, 0.55) else esp.aleta
		elseif papel == "oreja" then
			b.Color = if fiero then acento or esp.runa else esp.aleta
		elseif papel == "runa" then
			b.Color, neon = acento or esp.runa, true
		elseif papel == "ojo" then
			b.Color, neon = if fiero then acento or esp.runa else NEGRO, fiero
		elseif papel == "brillo" then
			b.Color, neon = BLANCO, true
		elseif papel == "nariz" then
			b.Color = lomo:Lerp(NEGRO, 0.6)
		elseif papel == "boca" then
			b.Color = Color3.fromRGB(226, 82, 112)
		elseif papel == "cuerno" or papel == "diente" then
			b.Color = Color3.fromRGB(248, 238, 214)
		elseif papel == "corona" then
			b.Color = Color3.fromRGB(255, 205, 50)
		end
		b.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	v.particulas.Rate = if acento then 8 else 0
	v.particulas.Color = ColorSequence.new(acento or esp.runa)
	v.radioAplicado = 0 -- fuerza recalcular tamaños
end

local function numero(f: Instance, k: string): number
	return (f:GetAttribute(k) :: any) or 1
end

local function objetivo(f: Instance, t: number, largo: number): Vector3
	local estado = f:GetAttribute("Estado")
	if estado == "Rompiendo" then return T.escape(numero(f, "Parcela"), numero(f, "Semilla"), numero(f, "T0"), t, largo) end
	if estado == "Batalla" then return T.batalla(numero(f, "Puesto"), numero(f, "Lado"), numero(f, "Semilla"), numero(f, "T0"), t) end
	if estado == "Oceano" then return T.oceano(numero(f, "Semilla"), t) end
	return T.acuario(numero(f, "Parcela"), t, largo)
end

local function buscar(nombre: string): Visual?
	for f, v in pairs(visuales) do
		if f.Name == nombre then return v end
	end
	return nil
end
function Monstruos.cabeza(nombre: string): Vector3?
	local v = buscar(nombre)
	return v and v.cadena[1]
end
function Monstruos.largo(nombre: string): number
	local v = buscar(nombre)
	return if v then v.largo else 10
end
-- La criatura persigue este punto (comida) durante un momento
function Monstruos.seguirComida(nombre: string, pos: Vector3)
	local v = buscar(nombre)
	if v then v.comida, v.comidaHasta = pos, os.clock() + 0.7 end
end
function Monstruos.morder(nombre: string)
	local v = buscar(nombre)
	if v then v.bocado, v.saltos = 1, 1 end
end
-- Recorre los puntos del cuerpo que están cruzando la superficie (para la espuma)
function Monstruos.enSuperficie(f: (Vector3, number) -> ())
	for ficha, v in pairs(visuales) do
		if ficha:GetAttribute("Estado") ~= "Acuario" then
			for i = 1, #v.cadena, 2 do
				if math.abs(v.cadena[i].Y - Config.NIVEL_AGUA) < v.radio * 1.1 then f(v.cadena[i], v.radio) end
			end
		end
	end
end
function Monstruos.hayLiberados(): boolean
	for f in pairs(visuales) do
		local e = f:GetAttribute("Estado")
		if e == "Oceano" or e == "Batalla" then return true end
	end
	return false
end

-- Empuja hacia dentro una pieza (aleta, cuerno, cresta) cuya punta asomaría por el cristal
local function encajar(centro: CFrame, inversa: CFrame, cf: CFrame, tam: Vector3): CFrame
	local h = T.TAMANO_ACUARIO / 2 - Vector3.new(0.4, 0.4, 0.4)
	local l = inversa * cf
	local p, m = l.Position, tam.Magnitude / 2
	if math.abs(p.X) + m <= h.X and math.abs(p.Y) + m <= h.Y and math.abs(p.Z) + m <= h.Z then return cf end
	local a, b, c = l.RightVector * tam.X / 2, l.UpVector * tam.Y / 2, l.LookVector * tam.Z / 2
	local function lim(v: number, mitad: number, e: number): number
		local r = math.max(mitad - e, 0)
		return math.clamp(v, -r, r)
	end
	local q = Vector3.new(
		lim(p.X, h.X, math.abs(a.X) + math.abs(b.X) + math.abs(c.X)),
		lim(p.Y, h.Y, math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y)),
		lim(p.Z, h.Z, math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z))
	)
	return centro * (l.Rotation + q)
end

local partes: { BasePart } = {}
local marcos: { CFrame } = {}
local Y = Vector3.yAxis

local function actualizar(v: Visual, t: number, dt: number)
	local f = v.ficha
	local masa: number = (f:GetAttribute("Masa") :: any) or 0
	local estado = f:GetAttribute("Estado")
	local E = Config.ESCAPE
	local encerrado = estado ~= "Oceano" and estado ~= "Batalla"
	local tras = estado == "Rompiendo" and t - numero(f, "T0") >= E.rotura
	local cristal = encerrado and not tras

	-- Tamaño y evolución: todo cambia de forma gradual, a la vista
	local meta = Reglas.longitud(masa)
	if cristal then meta = math.min(meta, Config.LARGO_MAX_ACUARIO) end
	v.largo += (meta - v.largo) * (1 - math.exp(-dt * 2.2))
	local etapa = Reglas.etapa(masa)
	if etapa < math.floor(v.etapa + 0.001) then
		v.etapa, v.etapaVista = etapa, etapa -- incubó otra criatura
	else
		v.etapa += math.clamp(etapa - v.etapa, 0, dt * 0.8)
	end
	if etapa > v.etapaVista then
		v.etapaVista = etapa
		v.particulas:Emit(45)
		local aviso = Monstruos.alEvolucionar
		if aviso and v.cadena[1] then aviso(f.Name, v.cadena[1]) end
	end
	local s = v.etapa
	v.bocado = math.max(0, v.bocado - dt * 2)
	v.saltos = math.max(0, v.saltos - dt * 0.9)
	local L = v.largo
	local radio = L * forma(FORMA.grosor, s) * (1 + 0.1 * math.sin(v.bocado * math.pi))
	v.radio = radio
	local kCabeza = forma(FORMA.cabeza, s)
	local paso = L / N
	local parcela = numero(f, "Parcela")
	local margen = radio * kCabeza * 1.35

	-- Cabeza: trayectoria común, desviada por la comida o por el dueño
	local cabeza = objetivo(f, t, L)
	local mirar: Vector3? = nil
	if encerrado then
		local j = f:GetAttribute("UserId") and Players:GetPlayerByUserId(numero(f, "UserId"))
		local c = j and j.Character
		local dueno = c and c:GetPivot().Position
		local cerca = dueno and estado == "Acuario" and (dueno - T.centroAcuario(parcela).Position).Magnitude < 68
		v.atento += ((if cerca then 1 else 0) - v.atento) * (1 - math.exp(-dt * 1.3))
		if dueno and v.atento > 0.02 then
			mirar = dueno
			local punto = T.dentroAcuario(parcela, dueno + Vector3.new(0, 4 + math.sin(t * 1.7) * 1.2, 0), margen + 1)
			-- Sigue meciéndose: nunca se queda clavada contra el cristal
			cabeza = cabeza:Lerp(punto, v.atento * 0.72 * math.clamp(1.6 - s * 0.25, 0.3, 1))
		end
		local comida = v.comida
		local comiendo = comida ~= nil and os.clock() < v.comidaHasta
		v.hambre += ((if comiendo then 1 else 0) - v.hambre) * (1 - math.exp(-dt * 7))
		if comida and v.hambre > 0.02 then
			cabeza = cabeza:Lerp(T.dentroAcuario(parcela, comida, margen), v.hambre * 0.9)
			mirar = nil
		end
		if v.saltos > 0 then cabeza += Vector3.new(0, math.abs(math.sin(v.saltos * math.pi * 3)) * radio * 0.8, 0) end
		if cristal then cabeza = T.dentroAcuario(parcela, cabeza, margen) end
	end

	local c = v.cadena
	if #c == 0 or (c[1] - cabeza).Magnitude > 60 then
		local atras = cabeza - objetivo(f, t + 0.1, L)
		atras = if atras.Magnitude > 0.001 then atras.Unit else Vector3.zAxis
		for i = 1, N do c[i] = cabeza + atras * paso * (i - 1) end
	end
	c[1] = cabeza
	for i = 2, N do
		local d = c[i] - c[i - 1]
		c[i] = c[i - 1] + (if d.Magnitude > 0.001 then d.Unit else Vector3.zAxis) * paso
		if cristal then c[i] = T.dentroAcuario(parcela, c[i], radio * 1.9) end
	end

	-- Onda de nado que viaja de la cabeza a la cola
	local onda = radio * (if s < 2 then 0.75 else 0.95)
	local ritmo = if estado == "Rompiendo" then 8 else 5.5 - math.min(L / 40, 2.5)
	local pos: { Vector3 } = {}
	for i = 1, N do
		local d = c[math.max(i - 1, 1)] - c[math.min(i + 1, N)]
		local r = d:Cross(Y)
		if r.Magnitude > 0.25 * d.Magnitude and d.Magnitude > 0.001 then v.derechas[i] = r.Unit end
		local der = v.derechas[i] or Vector3.xAxis
		v.derechas[i] = der
		pos[i] = c[i] + der * math.sin(t * ritmo - i * 0.55) * onda * (0.08 + 0.92 * (i / N) ^ 1.2)
		if cristal then pos[i] = T.dentroAcuario(parcela, pos[i], radio * 1.7) end
	end
	local segs: { CFrame } = {}
	for i = 1, N do
		local d = pos[math.max(i - 1, 1)] - pos[math.min(i + 1, N)]
		d = if d.Magnitude > 0.001 then d.Unit else Vector3.zAxis
		segs[i] = CFrame.lookAt(pos[i], pos[i] + d, v.derechas[i]:Cross(d))
	end
	if mirar then -- gira la cabeza hacia su dueño
		local giro = CFrame.lookAt(pos[1], mirar + Vector3.new(0, 1.5, 0))
		segs[1] = segs[1]:Lerp(giro, v.atento * 0.85)
	end

	local repintar = math.abs(s - v.etapaAplicada) > 0.02
	if repintar then
		v.etapaAplicada = s
		pintar(v)
	end
	local reescalar = repintar or math.abs(radio - v.radioAplicado) > 0.006 * radio
	if reescalar then v.radioAplicado = radio end
	local esp = Config.ESPECIES[(f:GetAttribute("Especie") :: any) or "Serpiente"] or Config.ESPECIES.Serpiente
	local boca = math.sin(v.bocado * math.pi)
	if v.hambre > 0.3 then boca = math.max(boca, v.hambre * 0.8) end
	if estado == "Batalla" then boca = math.max(boca, 0.6 + 0.4 * math.sin(t * 5)) end
	if estado == "Rompiendo" then
		local e = t - numero(f, "T0")
		boca = math.max(boca, if e > E.rugido - 0.6 and e < E.rugido + 1.6 then 1 elseif e > E.rotura and e < E.impacto then 0.8 else 0.35)
	end
	local kHocico, kOjo = forma(FORMA.hocico, s), forma(FORMA.ojo, s)
	local kOreja, kParpado = forma(FORMA.oreja, s) * esp.aletas, forma(FORMA.parpado, s)
	local kCuerno = forma(FORMA.cuerno, s) * esp.cuernos
	local kCresta, kAleta = forma(FORMA.cresta, s) * esp.aletas, forma(FORMA.aleta, s) * esp.aletas
	local rey = f:GetAttribute("Rey") == true
	local centro = T.centroAcuario(parcela)
	local inversa = centro:Inverse()
	for _, p in ipairs(v.piezas) do
		local papel = p.papel
		local nace = math.clamp(s - p.desde + 1, 0, 1) * math.clamp(p.hasta + 1 - s, 0, 1)
		if papel == "corona" then nace = if rey then 1 else 0 end
		local ver = nace > 0.03
		if ver ~= p.visible then
			p.visible = ver
			p.parte.Parent = if ver then v.modelo else nil
		end
		if ver then
			local u = if p.seg == 1 then radio * kCabeza else radio
			local cf = p.cf
			local k = Vector3.new(1, 1, 1)
			if papel == "cresta" then k = Vector3.new(1, kCresta, 1)
			elseif papel == "aletaLateral" then k = Vector3.new(1, kAleta, kAleta)
			elseif papel == "oreja" then k = Vector3.new(1, kOreja, kOreja)
			elseif papel == "cuerno" then k = Vector3.new(1, kCuerno, 1)
			elseif papel == "ojo" then k = Vector3.new(kOjo, kOjo * kParpado, kOjo * (2 - kParpado))
			elseif papel == "brillo" then k = Vector3.one * kOjo
			elseif papel == "hocico" or papel == "boca" or papel == "mandibula" or papel == "hocicoPlaca" then k = Vector3.new(1, 1, kHocico) end
			if reescalar or nace < 1 then
				p.parte.Size = Vector3.new(math.max(p.tam.X * k.X * u * nace, 0.05), math.max(p.tam.Y * k.Y * u * nace, 0.05), math.max(p.tam.Z * k.Z * u * nace, 0.05))
			end
			if papel == "mandibula" then
				cf = CFrame.new(0, -0.3, 0.1) * CFrame.Angles(-boca * 0.36, 0, 0) * CFrame.new(0, -0.14, -0.95 * kHocico)
			elseif papel == "boca" then -- acompaña a la mandíbula para que no se vea un hueco
				cf = CFrame.new(0, -0.3, 0.1) * CFrame.Angles(-boca * 0.17, 0, 0) * CFrame.new(0, -0.02, -0.95 * kHocico)
			elseif papel == "hocico" or papel == "diente" or papel == "nariz" or papel == "hocicoPlaca" then
				cf = cf.Rotation + Vector3.new(cf.Position.X, cf.Position.Y, cf.Position.Z * kHocico)
			elseif papel == "aletaLateral" then
				cf = cf * CFrame.Angles(0, 0, math.sin(t * 3.2 + p.seg) * 0.22)
			elseif papel == "cresta" then
				cf = cf + Vector3.new(0, p.tam.Y * (kCresta - 1) * 0.42, 0)
			end
			table.insert(partes, p.parte)
			local marco = segs[p.seg] * (cf.Rotation + cf.Position * u)
			table.insert(marcos, if cristal then encajar(centro, inversa, marco, p.parte.Size) else marco)
		end
	end

	v.gui.StudsOffsetWorldSpace = Vector3.new(0, radio * kCabeza * 1.5 + 2, 0)
	v.gui.Enabled = estado ~= "Rompiendo"
	v.texto.Text = `{f:GetAttribute("Dueno")}\n{Config.ETAPAS[etapa].nombre} · {math.floor(masa)}`
	v.fondoVida.Visible = estado == "Batalla"
	v.vida.Size = UDim2.fromScale(((f:GetAttribute("Vida") :: any) or 100) / 100, 1)
end

function Monstruos.iniciar()
	local carpeta = workspace:WaitForChild("Monstruos")
	local function agregar(f: Instance)
		if visuales[f] then return end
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
			for _, p in ipairs(v.piezas) do p.parte:Destroy() end -- también las que aún no se mostraban
			v.modelo:Destroy()
		end
	end)
	for _, f in ipairs(carpeta:GetChildren()) do agregar(f) end
	local cuadro, orden = 0, 0
	RunService:BindToRenderStep("LeviathanMonstruos", Enum.RenderPriority.Camera.Value - 1, function(dt)
		table.clear(partes)
		table.clear(marcos)
		cuadro += 1
		orden = 0
		local t = workspace:GetServerTimeNow()
		local cam = workspace.CurrentCamera.CFrame
		for _, v in pairs(visuales) do
			orden += 1
			-- Los que quedan detrás de la cámara o muy lejos se actualizan 1 de cada 4 fotogramas
			local lejos = false
			if v.cadena[1] then
				local d = v.cadena[1] - cam.Position
				lejos = d.Magnitude > 420 or (d.Magnitude > v.largo * 1.5 + 40 and d:Dot(cam.LookVector) < 0)
			end
			if not lejos then
				actualizar(v, t, dt)
			elseif (cuadro + orden) % 4 == 0 then
				actualizar(v, t, dt * 4)
			end
		end
		if #partes > 0 then workspace:BulkMoveTo(partes, marcos, Enum.BulkMoveMode.FireCFrameChanged) end
	end)
end

return Monstruos

--!strict
-- Piezas reutilizables del decorado. Todo es adorno anclado: sin colisión salvo que se pida.
local Decorado = {}

local C = {
	roca = Color3.fromRGB(92, 97, 126), rocaOscura = Color3.fromRGB(68, 72, 98), rocaClara = Color3.fromRGB(116, 121, 150),
	cesped = Color3.fromRGB(112, 192, 62), cespedOscuro = Color3.fromRGB(78, 158, 50),
	madera = Color3.fromRGB(160, 96, 58), maderaOscura = Color3.fromRGB(112, 66, 42), cuerda = Color3.fromRGB(226, 196, 138),
	tronco = Color3.fromRGB(170, 110, 66), hoja = Color3.fromRGB(96, 190, 48), hojaOscura = Color3.fromRGB(62, 150, 42),
	marino = Color3.fromRGB(44, 54, 112), oro = Color3.fromRGB(246, 186, 52), cian = Color3.fromRGB(110, 240, 250),
	losa = Color3.fromRGB(244, 226, 198), arena = Color3.fromRGB(246, 224, 172), coral = Color3.fromRGB(255, 118, 160),
	naranja = Color3.fromRGB(255, 136, 56), alga = Color3.fromRGB(62, 178, 92), flor = Color3.fromRGB(255, 92, 158),
	piedraArco = Color3.fromRGB(150, 154, 168), piedraArcoOscura = Color3.fromRGB(118, 122, 140), runa = Color3.fromRGB(64, 236, 222),
}
Decorado.C = C

local LISO = Enum.SurfaceType.Smooth
function Decorado.pieza(padre: Instance, clase: string, tam: Vector3, cf: CFrame, color: Color3, solido: boolean?): BasePart
	local p = Instance.new(if clase == "cuna" then "WedgePart" else "Part") :: BasePart
	if p:IsA("Part") then
		if clase == "bola" then p.Shape = Enum.PartType.Ball elseif clase == "cilindro" then p.Shape = Enum.PartType.Cylinder end
	end
	p.Anchored = true
	p.Size, p.CFrame, p.Color = tam, cf, color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = LISO, LISO
	p.CanCollide, p.CanTouch, p.CanQuery = solido == true, false, solido == true
	p.CastShadow = solido == true
	p.Parent = padre
	return p
end
local pieza = Decorado.pieza

-- Tramo cilíndrico entre dos puntos (cuerdas, ramas)
function Decorado.tramo(padre: Instance, a: Vector3, b: Vector3, grosor: number, color: Color3): BasePart
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	return pieza(padre, "cilindro", Vector3.new((b - a).Magnitude + grosor * 0.4, grosor, grosor), cf, color)
end

-- "lejana": versión con la mitad de piezas para lo alto de los acantilados
function Decorado.palmera(padre: Instance, cf: CFrame, alto: number, r: Random, lejana: boolean?)
	local inclina = r:NextNumber(0.03, 0.09)
	local g = alto / 6
	local c = cf * CFrame.Angles(0, r:NextNumber(0, 6.28), 0)
	for i = 0, 5 do
		local ancho = alto * (0.105 - i * 0.008)
		pieza(padre, "caja", Vector3.new(ancho, g * 1.08, ancho), c * CFrame.new(0, g / 2, 0) * CFrame.Angles(0, i * 0.4, 0), C.tronco:Lerp(C.maderaOscura, (i % 2) * 0.28), true)
		c = c * CFrame.new(0, g, 0) * CFrame.Angles(inclina, 0, 0)
	end
	local L = alto * 0.32
	for i = 1, 7 do
		local color = if i % 2 == 0 then C.hoja else C.hojaOscura
		local h = c * CFrame.Angles(0, i / 7 * 2 * math.pi, 0) * CFrame.Angles(math.rad(22), 0, 0)
		local h2 = h * CFrame.new(0, 0, -L) * CFrame.Angles(math.rad(-52), 0, 0)
		for _, x in ipairs({ -1, 1 }) do
			if lejana and x == 1 then
				pieza(padre, "caja", Vector3.new(L * 0.5, L * 0.06, L), h * CFrame.new(0, 0, -L / 2), color)
				pieza(padre, "caja", Vector3.new(L * 0.34, L * 0.06, L), h2 * CFrame.new(0, 0, -L / 2), color)
			end
			if lejana then continue end
			-- Dos mitades en V por tramo: hoja facetada con nervio central
			local v = CFrame.Angles(0, 0, x * math.rad(-24))
			pieza(padre, "caja", Vector3.new(L * 0.3, L * 0.05, L * 1.04), h * CFrame.new(0, 0, -L / 2) * v * CFrame.new(x * L * 0.15, 0, 0), color)
			-- La punta se afila: cuña tumbada con el lado ancho hacia el tronco
			pieza(padre, "cuna", Vector3.new(L * 0.05, L * 0.3, L * 1.1), h2 * CFrame.new(0, 0, -L * 0.52) * v * CFrame.new(x * L * 0.15, 0, 0) * CFrame.Angles(0, 0, x * math.pi / 2), color)
		end
	end
	for i = 1, if lejana then 0 else 3 do
		pieza(padre, "bola", Vector3.one * alto * 0.07, c * CFrame.Angles(0, i * 2.1, 0) * CFrame.new(alto * 0.06, -alto * 0.03, 0), C.maderaOscura)
	end
end

function Decorado.helecho(padre: Instance, cf: CFrame, tam: number, r: Random)
	local g = r:NextNumber(0, 6.28)
	for i = 1, 7 do
		local h = cf * CFrame.Angles(0, g + i / 7 * 2 * math.pi, 0) * CFrame.Angles(math.rad(r:NextInteger(28, 58)), 0, 0)
		pieza(padre, "cuna", Vector3.new(tam * 0.34, tam * 0.12, tam), h * CFrame.new(0, 0, -tam / 2), if i % 2 == 0 then C.hoja else C.hojaOscura)
	end
end

function Decorado.flor(padre: Instance, cf: CFrame, tam: number)
	for i = 1, 5 do
		pieza(padre, "caja", Vector3.new(tam * 0.5, tam * 0.1, tam * 0.62), cf * CFrame.Angles(0, i / 5 * 2 * math.pi, 0) * CFrame.Angles(math.rad(24), 0, 0) * CFrame.new(0, 0, -tam * 0.4), C.flor)
	end
	pieza(padre, "bola", Vector3.one * tam * 0.3, cf * CFrame.new(0, tam * 0.12, 0), C.oro)
end

function Decorado.basalto(padre: Instance, cf: CFrame, tam: number, r: Random)
	for i = 1, 4 do
		local h = tam * r:NextNumber(0.45, 1)
		local w = tam * r:NextNumber(0.5, 0.75)
		local p = cf * CFrame.Angles(0, i * 1.57 + r:NextNumber(-0.3, 0.3), 0) * CFrame.new(0, h / 2 - 0.4, -tam * 0.34) * CFrame.Angles(r:NextNumber(-0.08, 0.08), r:NextNumber(0, 1.5), r:NextNumber(-0.08, 0.08))
		pieza(padre, "caja", Vector3.new(w, h, w * 0.9), p, ({ C.roca, C.rocaOscura, C.rocaClara })[i % 3 + 1], true)
	end
end

function Decorado.coral(padre: Instance, cf: CFrame, tam: number, r: Random, color: Color3)
	for i = 1, 5 do
		local h = cf * CFrame.Angles(0, i / 5 * 2 * math.pi, 0) * CFrame.Angles(math.rad(r:NextInteger(12, 42)), 0, 0)
		local L = tam * r:NextNumber(0.6, 1)
		pieza(padre, "cilindro", Vector3.new(L, tam * 0.17, tam * 0.17), h * CFrame.new(0, L / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), color)
		pieza(padre, "bola", Vector3.one * tam * 0.24, h * CFrame.new(0, L, 0), color:Lerp(Color3.new(1, 1, 1), 0.25))
	end
end

function Decorado.alga(padre: Instance, cf: CFrame, alto: number)
	local c = cf
	for i = 1, 5 do
		pieza(padre, "caja", Vector3.new(alto * 0.13, alto / 5, alto * 0.05), c * CFrame.new(0, alto / 10, 0), C.alga:Lerp(C.hoja, (i % 2) * 0.35))
		c = c * CFrame.new(0, alto / 5, 0) * CFrame.Angles(0, 0.35, (if i % 2 == 0 then 1 else -1) * 0.32)
	end
end

function Decorado.cristal(padre: Instance, cf: CFrame, alto: number)
	for i = 0, 3 do
		local h = if i == 0 then alto else alto * (0.4 + i * 0.09)
		local c = cf * CFrame.Angles(0, i * 2.1, 0) * CFrame.Angles(if i == 0 then 0 else 0.4, 0, 0)
		local w = h * 0.2
		local a = pieza(padre, "caja", Vector3.new(w, h, w), c * CFrame.new(0, h / 2, 0), C.runa:Lerp(C.cian, i * 0.25))
		local b = pieza(padre, "caja", Vector3.new(w * 0.72, w * 0.72, w * 0.72), c * CFrame.new(0, h, 0) * CFrame.Angles(0.61, 0, 0.78), C.cian)
		a.Transparency, b.Transparency = 0.12, 0.12
	end
end

-- Muelle: tablones, pilotes, cuerdas y dos faroles. El extremo queda libre para lanzar.
function Decorado.muelle(padre: Instance, cf: CFrame, x: number, z0: number, z1: number, y: number, r: Random)
	local ancho = 13
	local largo = z0 - z1
	local suelo = pieza(padre, "caja", Vector3.new(ancho, 0.6, largo), cf * CFrame.new(x, y - 0.5, (z0 + z1) / 2), C.maderaOscura, true)
	suelo.Name = "Muelle"
	local n = math.floor(largo / 2.6)
	for i = 0, n - 1 do
		pieza(padre, "caja", Vector3.new(ancho + r:NextNumber(0.2, 1), 0.4, 2.35), cf * CFrame.new(x, y, z0 - (i + 0.5) * largo / n), C.madera:Lerp(C.tronco, r:NextNumber(0, 0.6)))
	end
	local tramos = 4
	for _, s in ipairs({ -1, 1 }) do
		local anterior: Vector3? = nil
		for i = 0, tramos do
			local farol = i == tramos
			local alto = if farol then 13 else 4.2
			local z = z0 - 1 - i * (largo - 2) / tramos
			local base = cf * CFrame.new(x + s * (ancho / 2 + 0.6), y, z)
			pieza(padre, "caja", Vector3.new(1.5, alto + 9, 1.5), base * CFrame.new(0, alto / 2 - 4.5, 0), C.maderaOscura, true)
			pieza(padre, "caja", Vector3.new(1.9, 0.5, 1.9), base * CFrame.new(0, alto, 0), C.madera)
			pieza(padre, "caja", Vector3.new(1.9, 0.9, 1.9), base * CFrame.new(0, 2.9, 0), C.cuerda)
			local p = (base * CFrame.new(0, 2.9, 0)).Position
			if anterior then
				local previo: Vector3 = anterior
				for k = 0, 1 do -- cuerda con comba
					local function punto(u: number): Vector3
						return previo:Lerp(p, u) - Vector3.new(0, 1.3 * 4 * u * (1 - u), 0)
					end
					Decorado.tramo(padre, punto(k / 2), punto((k + 1) / 2), 0.32, C.cuerda)
				end
			end
			anterior = p
			if farol then
				pieza(padre, "caja", Vector3.new(4.4, 0.8, 0.8), base * CFrame.new(-s * 1.8, alto - 1, 0), C.maderaOscura)
				local c = base * CFrame.new(-s * 3.2, alto - 3.4, 0)
				pieza(padre, "caja", Vector3.new(0.2, 1.4, 0.2), c * CFrame.new(0, 1.7, 0), C.rocaOscura)
				pieza(padre, "caja", Vector3.new(1.7, 0.35, 1.7), c * CFrame.new(0, 1.05, 0), C.rocaOscura)
				local luz = pieza(padre, "caja", Vector3.new(1.2, 1.7, 1.2), c, Color3.fromRGB(255, 196, 92))
				luz.Material = Enum.Material.Neon
				pieza(padre, "caja", Vector3.new(1.7, 0.35, 1.7), c * CFrame.new(0, -1.05, 0), C.rocaOscura)
				local foco = Instance.new("PointLight")
				foco.Color, foco.Range, foco.Brightness, foco.Shadows = Color3.fromRGB(255, 190, 100), 20, 1.2, false
				foco.Parent = luz
			end
		end
	end
end

-- Gran arco tallado como serpiente marina. cf mira (-Z) hacia la laguna.
function Decorado.arco(padre: Instance, cf: CFrame)
	local function punto(u: number): Vector3
		-- De la base derecha sube, cruza y baja hasta la cabeza, a la izquierda
		local a = math.rad(-12 + 172 * u)
		return Vector3.new(math.cos(a) * 46, 4 + math.sin(a) * 74, 0)
	end
	local N = 17
	for i = 0, N - 1 do
		local a, b = punto(i / N), punto((i + 1) / N)
		local g = 25 - 9 * (i / N)
		local c = cf * CFrame.lookAt((a + b) / 2, b, Vector3.zAxis)
		pieza(padre, "caja", Vector3.new(g, g * 0.92, (b - a).Magnitude * 1.16), c, if i % 2 == 0 then C.piedraArco else C.piedraArcoOscura, i < 2)
		-- Cresta por el exterior de la curva
		local fuera = (((a + b) / 2) - Vector3.new(0, 4, 0)).Unit
		local cresta = cf * CFrame.lookAt((a + b) / 2 + fuera * g * 0.68, (a + b) / 2 + fuera * g * 0.68 + (b - a), fuera)
		pieza(padre, "cuna", Vector3.new(2.4, g * 0.62, g * 0.62), cresta, C.piedraArcoOscura)
		if i >= 2 and i <= 14 and i % 2 == 0 then -- runas en la cara que mira a la laguna
			local cara = cf * CFrame.new((a + b) / 2 + Vector3.new(0, 0, -g * 0.47)) * CFrame.Angles(0, 0, i * 0.7)
			for k, d in ipairs({ { 0, 3, 6, 1.5 }, { 2.4, 0, 1.5, 7 }, { 0, -3, 6, 1.5 }, { -2.4, -5, 1.5, 4 } }) do
				local p = pieza(padre, "caja", Vector3.new(d[3], d[4], 0.8), cara * CFrame.new(d[1], d[2], 0), C.runa)
				p.Material = Enum.Material.Neon
				p.Name = "Runa" .. k
			end
		end
	end
	-- Cabeza: baja desde el final de la curva y mira de lado, con la boca abierta
	local f = punto(1)
	local h = cf * CFrame.new(f + Vector3.new(-7, 2, 0)) * CFrame.Angles(0, 0, math.rad(12))
	pieza(padre, "caja", Vector3.new(24, 19, 20), h, C.piedraArco)
	pieza(padre, "cuna", Vector3.new(17, 10, 21), h * CFrame.new(-21, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), C.piedraArco)
	pieza(padre, "caja", Vector3.new(21, 4.5, 15), h * CFrame.new(-20, -5, 0), C.piedraArcoOscura)
	pieza(padre, "caja", Vector3.new(22, 4, 13), h * CFrame.new(-14, -14, 0) * CFrame.Angles(0, 0, math.rad(22)), C.piedraArcoOscura)
	for _, z in ipairs({ -1, 1 }) do
		local ojo = pieza(padre, "caja", Vector3.new(5, 2.6, 1), h * CFrame.new(-6, 3.4, z * 10.2) * CFrame.Angles(0, 0, math.rad(-16)), C.runa)
		ojo.Material = Enum.Material.Neon
		pieza(padre, "caja", Vector3.new(9, 2.4, 2.6), h * CFrame.new(-6, 6.4, z * 10) * CFrame.Angles(0, 0, math.rad(-16)), C.piedraArcoOscura)
		for k = 0, 2 do
			pieza(padre, "cuna", Vector3.new(3.4, 5 - k, 15 - k * 3), h * CFrame.new(10 + k * 2, 11 - k * 7, z * (6 + k * 3)) * CFrame.Angles(0, math.rad(90 - z * 12), 0) * CFrame.Angles(math.rad(26), 0, 0), C.piedraArcoOscura)
		end
		for k = 0, 3 do
			pieza(padre, "cuna", Vector3.new(1.5, 3.4, 1.9), h * CFrame.new(-28 + k * 5, -8.6, z * 6.4) * CFrame.Angles(math.pi, 0, 0), C.losa)
		end
	end
end

return Decorado

--!strict
-- Catálogo de peces. Lee ReplicatedStorage.Pescados (tus modelos).
-- Opcional en cada pez: atributo "Rareza" (Común/Raro/Épico/Legendario/Mítico) y
-- atributo "Elemento" (Fuego/Hielo/Abisal/Trueno/Veneno). También sirve meterlos en
-- subcarpetas con el nombre de la rareza. Si no hay nada, los más grandes son más raros.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.Config)
local Peces = {}

export type Pez = { id: string, rareza: number, elemento: string, origen: Instance?, tamano: number }

local EJEMPLOS = {
	{ "Sardina Brasa", 1, "Fuego" }, { "Anchoa Polar", 1, "Hielo" }, { "Bagre Tóxico", 1, "Veneno" },
	{ "Pez Chispa", 1, "Trueno" }, { "Pez Sombra", 1, "Abisal" }, { "Carpa Volcánica", 2, "Fuego" },
	{ "Atún Glacial", 2, "Hielo" }, { "Anguila Voltio", 3, "Trueno" }, { "Rape del Vacío", 4, "Abisal" },
	{ "Tiburón Magma", 5, "Fuego" },
}

local ACENTOS: { [string]: string } = {
	["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u",
	["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u",
}
local function normal(s: string): string
	local r = s:lower()
	for a, b in pairs(ACENTOS) do
		r = (r:gsub(a, b))
	end
	return r
end

local RAREZA_POR_NOMBRE: { [string]: number } = {}
for i, r in ipairs(Config.RAREZAS) do RAREZA_POR_NOMBRE[normal(r.nombre)] = i end
local ELEMENTO_POR_NOMBRE: { [string]: string } = {}
for _, e in ipairs(Config.ORDEN_ELEMENTOS) do ELEMENTO_POR_NOMBRE[normal(e)] = e end

local function hash(s: string): number
	local h = 7
	for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
	return h
end

local function tamano(o: Instance): number
	local m = 0
	if o:IsA("Model") then
		local s = o:GetExtentsSize()
		m = math.max(s.X, s.Y, s.Z)
	else
		if o:IsA("BasePart") then m = math.max(o.Size.X, o.Size.Y, o.Size.Z) end
		for _, d in ipairs(o:GetDescendants()) do
			if d:IsA("BasePart") then m = math.max(m, d.Size.X, d.Size.Y, d.Size.Z) end
		end
	end
	return math.floor(m * 10) / 10
end

function Peces.leer(carpeta: Instance?): { [string]: Pez }
	local cat: { [string]: Pez } = {}
	local sinRareza: { Pez } = {}
	local function recorrer(c: Instance, rareza: number?)
		for _, o in ipairs(c:GetChildren()) do
			if o:IsA("Folder") then
				recorrer(o, RAREZA_POR_NOMBRE[normal(o.Name)] or rareza)
			elseif (o:IsA("Model") or o:IsA("BasePart") or o:IsA("Tool")) and not cat[o.Name] then
				local ar, ae = o:GetAttribute("Rareza"), o:GetAttribute("Elemento")
				local r = (if type(ar) == "string" then RAREZA_POR_NOMBRE[normal(ar)] else nil) or rareza
				local e = if type(ae) == "string" then ELEMENTO_POR_NOMBRE[normal(ae)] else nil
				local pez: Pez = {
					id = o.Name, rareza = r or 0, origen = o, tamano = tamano(o),
					elemento = e or Config.ORDEN_ELEMENTOS[hash(o.Name) % #Config.ORDEN_ELEMENTOS + 1],
				}
				cat[pez.id] = pez
				if not r then table.insert(sinRareza, pez) end
			end
		end
	end
	if carpeta then recorrer(carpeta, nil) end
	table.sort(sinRareza, function(a: Pez, b: Pez)
		if a.tamano ~= b.tamano then return a.tamano < b.tamano end
		return a.id < b.id
	end)
	for i, p in ipairs(sinRareza) do
		local q = i / #sinRareza
		p.rareza = if #sinRareza == 1 or q <= 0.5 then 1 elseif q <= 0.75 then 2 elseif q <= 0.88 then 3 elseif q <= 0.95 then 4 else 5
	end
	if next(cat) == nil then
		for _, e in ipairs(EJEMPLOS) do
			local id, r, el = e[1] :: string, e[2] :: number, e[3] :: string
			cat[id] = { id = id, rareza = r, elemento = el, origen = nil, tamano = 1 }
		end
	end
	return cat
end

local cache: { [string]: Pez }? = nil
function Peces.catalogo(): { [string]: Pez }
	local c = cache
	if not c then
		c = Peces.leer(ReplicatedStorage:WaitForChild("Pescados", 10))
		cache = c
	end
	return c :: any
end

local function parteDePez(m: Model, tam: Vector3, cf: CFrame, color: Color3, esfera: boolean)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color = tam, cf, color
	p.Material = Enum.Material.SmoothPlastic
	if esfera then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = m
	return p
end

-- Copia decorativa (anclada, sin scripts ni colisiones) con el largo pedido.
function Peces.modelo(id: string, largo: number): Model?
	local pez = Peces.catalogo()[id]
	if not pez then return nil end
	local m: Model
	if pez.origen then
		local c = pez.origen:Clone()
		if c:IsA("Model") and not c:IsA("Tool") then
			m = c
		else
			m = Instance.new("Model")
			c.Parent = m
			if c:IsA("Tool") then
				for _, h in ipairs(c:GetChildren()) do h.Parent = m end
				c:Destroy()
			end
		end
	else
		m = Instance.new("Model")
		local color = Config.ELEMENTOS[pez.elemento].color
		m.PrimaryPart = parteDePez(m, Vector3.new(0.7, 1, 2), CFrame.new(), color, true)
		parteDePez(m, Vector3.new(0.15, 1, 0.6), CFrame.new(0, 0, 1.15), color:Lerp(Color3.new(), 0.3), false)
		for _, x in ipairs({ -0.28, 0.28 }) do
			parteDePez(m, Vector3.new(0.18, 0.18, 0.18), CFrame.new(x, 0.12, -0.65), Color3.new(), true)
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		end
	end
	local s = m:GetExtentsSize()
	local mayor = math.max(s.X, s.Y, s.Z)
	if mayor > 0.01 then m:ScaleTo(m:GetScale() * largo / mayor) end
	return m
end

return Peces

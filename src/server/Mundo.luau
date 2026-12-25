--!strict
-- Construye el océano, las islas y los acuarios al iniciar el servidor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local T = require(Compartido:WaitForChild("Trayectorias"))
local Mundo = {}

export type Parcela = { indice: number, cf: CFrame, aparicion: SpawnLocation, letrero: TextLabel, frente: Part, agua: Part, dueno: Player? }
Mundo.parcelas = {} :: { Parcela }

local function parte(padre: Instance, nombre: string, tam: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = nombre, tam, cf, color, material
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end

function Mundo.terreno()
	local terreno = workspace.Terrain
	local R = Config.RADIO_OCEANO
	terreno:FillCylinder(CFrame.new(0, -40, 0), 80, 385, Enum.Material.Sand)
	terreno:FillCylinder(CFrame.new(0, -28, 0), 60, R, Enum.Material.Air)
	local alto = 60 + Config.NIVEL_AGUA
	terreno:FillCylinder(CFrame.new(0, Config.NIVEL_AGUA - alto / 2, 0), alto, R, Enum.Material.Water)
	terreno.WaterColor = Color3.fromRGB(15, 110, 150)
	terreno.WaterTransparency = 0.6
	terreno.WaterWaveSize = 0.35
	local azar = Random.new(7)
	for i = 1, 44 do -- acantilados que cierran el mapa
		local a = i / 44 * 2 * math.pi
		terreno:FillBall(Vector3.new(math.cos(a) * 385, azar:NextNumber(0, 22), math.sin(a) * 385), azar:NextNumber(30, 46), Enum.Material.Rock)
	end
end

function Mundo.crearParcela(i: number, padre: Instance): Parcela
	local cf = T.parcela(i)
	local m = Instance.new("Model")
	m.Name = "Parcela" .. i
	local madera, metal = Color3.fromRGB(120, 82, 52), Color3.fromRGB(45, 55, 70)
	parte(m, "Base", Vector3.new(90, 2, 80), cf * CFrame.new(0, 1, 0), Color3.fromRGB(205, 200, 185), Enum.Material.Slate)
	parte(m, "Muelle", Vector3.new(16, 1, 46), cf * CFrame.new(0, 1.5, -60), madera, Enum.Material.WoodPlanks)

	local tam = T.TAMANO_ACUARIO
	local c = T.centroAcuario(i)
	local function cristal(nombre: string, t: Vector3, pos: CFrame): Part
		local p = parte(m, nombre, t, c * pos, Color3.fromRGB(170, 225, 240), Enum.Material.SmoothPlastic)
		p.Transparency = 0.75
		return p
	end
	local frente = cristal("Frente", Vector3.new(tam.X, tam.Y, 1), CFrame.new(0, 0, -tam.Z / 2))
	cristal("Fondo", Vector3.new(tam.X, tam.Y, 1), CFrame.new(0, 0, tam.Z / 2))
	cristal("LadoA", Vector3.new(1, tam.Y, tam.Z), CFrame.new(-tam.X / 2, 0, 0))
	cristal("LadoB", Vector3.new(1, tam.Y, tam.Z), CFrame.new(tam.X / 2, 0, 0))
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			parte(m, "Columna", Vector3.new(3, tam.Y + 3, 3), c * CFrame.new(x * tam.X / 2, 1.5, z * tam.Z / 2), metal, Enum.Material.Metal)
		end
	end
	local agua = parte(m, "Agua", Vector3.new(tam.X - 1, tam.Y - 3, tam.Z - 1), c * CFrame.new(0, -1.5, 0), Color3.fromRGB(40, 140, 190), Enum.Material.SmoothPlastic)
	agua.Transparency, agua.CanCollide, agua.CanQuery, agua.CastShadow = 0.72, false, false, false
	parte(m, "Arena", Vector3.new(tam.X - 1, 0.6, tam.Z - 1), c * CFrame.new(0, -tam.Y / 2 + 0.3, 0), Color3.fromRGB(225, 205, 150), Enum.Material.Sand)

	local cartel = parte(m, "Cartel", Vector3.new(36, 6, 1), c * CFrame.new(0, tam.Y / 2 + 3, -tam.Z / 2), metal, Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = cartel
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.fromScale(1, 1)
	texto.BackgroundTransparency = 1
	texto.TextScaled = true
	texto.Font = Enum.Font.FredokaOne
	texto.TextColor3 = Color3.new(1, 1, 1)
	texto.Text = "Acuario libre"
	texto.Parent = gui

	local s = Instance.new("SpawnLocation")
	s.Name = "Aparicion"
	s.Size = Vector3.new(10, 0.4, 10)
	s.CFrame = cf * CFrame.new(0, 2.2, -24)
	s.Anchored, s.Neutral, s.Duration = true, true, 0
	s.Color = Color3.fromRGB(70, 190, 200)
	s.Material = Enum.Material.Neon
	s.Parent = m
	m.Parent = padre
	return { indice = i, cf = cf, aparicion = s, letrero = texto, frente = frente, agua = agua, dueno = nil }
end

function Mundo.cristalRoto(p: Parcela, roto: boolean)
	p.frente.Transparency = if roto then 1 else 0.75
	p.frente.CanCollide = not roto
	p.agua.Transparency = if roto then 1 else 0.72
end

function Mundo.iniciar()
	Mundo.terreno()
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

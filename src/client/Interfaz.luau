--!strict
-- Construye la interfaz. Principal.client.luau le pasa los datos y las acciones.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Compartido = ReplicatedStorage:WaitForChild("Compartido")
local Config = require(Compartido:WaitForChild("Config"))
local Reglas = require(Compartido:WaitForChild("Reglas"))
local Peces = require(Compartido:WaitForChild("Peces"))

local Interfaz = { alVer = nil :: (() -> ())? }
local FONDO = Color3.fromRGB(20, 28, 66)
local PANEL = Color3.fromRGB(38, 50, 104)
local TURQUESA = Color3.fromRGB(24, 158, 176)
local ORO = Color3.fromRGB(246, 186, 52)
local ROJO = Color3.fromRGB(214, 64, 78)
local VERDE = Color3.fromRGB(40, 158, 92)
local BLANCO = Color3.new(1, 1, 1)

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local o: any = Instance.new(clase :: any)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = padre
	return o
end
local function esquina(o: Instance, r: number)
	crear("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end
local function texto(padre: Instance, props: { [string]: any }): TextLabel
	local t = crear("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = BLANCO, TextSize = 18, TextWrapped = true }, nil)
	for k, v in pairs(props) do t[k] = v end
	t.Parent = padre
	return t
end
local function boton(padre: Instance, props: { [string]: any }, alPulsar: () -> ()): TextButton
	local b = crear("TextButton", { Font = Enum.Font.FredokaOne, TextColor3 = BLANCO, TextSize = 18, BackgroundColor3 = TURQUESA, BorderSizePixel = 0, TextWrapped = true }, nil)
	for k, v in pairs(props) do b[k] = v end
	esquina(b, 12)
	-- Volumen: luz arriba, sombra abajo
	crear("UIGradient", { Rotation = 90, Color = ColorSequence.new(BLANCO, Color3.fromRGB(196, 200, 222)) }, b)
	crear("UIStroke", { Thickness = 2, Color = FONDO, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.2 }, b)
	local escala = crear("UIScale", {}, b)
	b.Activated:Connect(function()
		escala.Scale = 0.92
		TweenService:Create(escala, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		alPulsar()
	end)
	b.Parent = padre
	return b
end

local pantalla: ScreenGui
local raiz: Frame
local barraNombre: TextLabel, barraRelleno: Frame, barraTexto: TextLabel, pista: TextLabel
local filaDieta: Frame
local principal: TextButton, romper: TextButton, saltar: TextButton, ver: TextButton
local barra: Frame
local panel: Frame, tituloPanel: TextLabel, lista: ScrollingFrame
local avisos: Frame
local combate: Frame, combateTexto: TextLabel
local posturas: { [string]: TextButton } = {}
local reto: Frame, retoTexto: TextLabel
local enviar: (string, any?) -> ()
local abierto = ""
local ultimo: any = nil
local enPesca: { texto: string, color: string }? = nil
local zona = ""
local puedeRomper = false
local refrescarPrincipal: () -> ()

function Interfaz.mensaje(t: string, color: Color3?)
	local m = texto(avisos, {
		Size = UDim2.new(1, 0, 0, 34), Text = t, BackgroundTransparency = 0.25, BackgroundColor3 = FONDO,
		TextColor3 = color or BLANCO, TextScaled = true,
	})
	esquina(m, 10)
	crear("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, m)
	local n = 0
	for _, c in ipairs(avisos:GetChildren()) do
		if c:IsA("TextLabel") then n += 1 end
	end
	if n > 4 then
		local viejo = avisos:FindFirstChildOfClass("TextLabel")
		if viejo then viejo:Destroy() end
	end
	task.delay(4, function() m:Destroy() end)
end

local function icono(padre: Instance, id: string)
	local v = crear("ViewportFrame", { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(4, 8), BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 190, 190) }, padre)
	local m = Peces.modelo(id, 2)
	if not m then return end
	m.Parent = v
	local centro = m:GetBoundingBox().Position
	local cam = crear("Camera", { FieldOfView = 40, CFrame = CFrame.lookAt(centro + Vector3.new(2.2, 1, -1.6), centro) }, v)
	v.CurrentCamera = cam
end

-- Iconos con volumen: miniaturas 3D hechas con piezas, sin imágenes externas
local function iconoBoton(padre: Instance, cual: string)
	local v = crear("ViewportFrame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(44, 36), BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 200, 210), LightDirection = Vector3.new(-1, -2, -1) }, padre)
	local function p(tam: Vector3, cf: CFrame, color: Color3, esfera: boolean?)
		local o = crear("Part", { Anchored = true, Size = tam, CFrame = cf, Color = color, Material = Enum.Material.SmoothPlastic }, v)
		if esfera then crear("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, o) end
	end
	if cual == "Peces" then
		p(Vector3.new(0.8, 1.2, 2), CFrame.new(0, 0, 0.1), Color3.fromRGB(255, 140, 56), true)
		p(Vector3.new(0.82, 1.1, 0.3), CFrame.new(0, 0, -0.2), BLANCO, true)
		p(Vector3.new(0.2, 1, 0.7), CFrame.new(0, 0, 1.2) * CFrame.Angles(0.78, 0, 0), ORO)
		p(Vector3.new(0.3, 0.3, 0.3), CFrame.new(0.34, 0.2, -0.5), Color3.fromRGB(20, 20, 30), true)
	elseif cual == "Huevos" then
		p(Vector3.new(1.6, 2.1, 1.6), CFrame.new(), Color3.fromRGB(92, 224, 214), true)
		p(Vector3.new(0.5, 0.6, 0.5), CFrame.new(0.6, 0.3, -0.25), ORO, true)
		p(Vector3.new(0.4, 0.45, 0.4), CFrame.new(0.55, -0.45, 0.35), ORO, true)
	else
		for _, x in ipairs({ -1, 1 }) do
			local c = CFrame.Angles(0, math.rad(70), 0) * CFrame.new(0, 0, x * 0.12) * CFrame.Angles(0, 0, x * 0.75)
			p(Vector3.new(0.34, 1.9, 0.14), c * CFrame.new(0, 0.35, 0), Color3.fromRGB(222, 236, 248))
			p(Vector3.new(1, 0.22, 0.26), c * CFrame.new(0, -0.65, 0), ORO)
			p(Vector3.new(0.24, 0.6, 0.22), c * CFrame.new(0, -1, 0), Color3.fromRGB(120, 72, 50))
		end
	end
	v.CurrentCamera = crear("Camera", { FieldOfView = 36, CFrame = CFrame.lookAt(Vector3.new(4.2, 1.2, -1.4), Vector3.new(0, 0, 0.1)) }, v)
end

local function fila(alto: number): Frame
	local f = crear("Frame", { Size = UDim2.new(1, -8, 0, alto), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, lista)
	esquina(f, 10)
	return f
end

local function vacio(t: string)
	texto(fila(70), { Size = UDim2.fromScale(1, 1), Text = t, TextSize = 16 })
end

local function dibujarPeces(e: any)
	local ids: { string } = {}
	for id in pairs(e.inventario) do table.insert(ids, id) end
	if #ids == 0 then return vacio("Tu cubo está vacío. ¡Ve a la orilla y pesca!") end
	local cat = Peces.catalogo()
	table.sort(ids, function(a: string, b: string)
		local ra, rb = if cat[a] then cat[a].rareza else 0, if cat[b] then cat[b].rareza else 0
		if ra ~= rb then return ra > rb end
		return a < b
	end)
	boton(fila(48), { Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), Text = "ALIMENTAR CON TODO", BackgroundColor3 = VERDE }, function() enviar("Alimentar", "TODO") end)
	for _, id in ipairs(ids) do
		local pez = cat[id]
		if pez then
			local f = fila(62)
			icono(f, id)
			local r = Config.RAREZAS[pez.rareza]
			texto(f, { Position = UDim2.fromOffset(54, 9), Size = UDim2.new(1, -122, 0, 22), Text = id .. " x" .. e.inventario[id], TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true })
			texto(f, { Position = UDim2.fromOffset(54, 34), Size = UDim2.new(1, -122, 0, 16), Text = r.nombre .. " · " .. pez.elemento, TextColor3 = r.color, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left })
			boton(f, { Position = UDim2.new(1, -62, 0, 9), Size = UDim2.fromOffset(56, 44), Text = "Dar" }, function() enviar("Alimentar", id) end)
		end
	end
end

local function dibujarHuevos(e: any)
	local hay = false
	for _, id in ipairs(Config.ORDEN_ESPECIES) do
		local n = e.huevos[id]
		if n and n > 0 then
			hay = true
			local esp = Config.ESPECIES[id]
			local f = fila(76)
			local h = crear("Frame", { Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(42, 56), BackgroundColor3 = esp.lomo }, f)
			crear("UICorner", { CornerRadius = UDim.new(0.5, 0) }, h)
			texto(f, { Position = UDim2.fromOffset(72, 8), Size = UDim2.new(1, -180, 0, 28), Text = esp.nombre .. " x" .. n, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true })
			texto(f, { Position = UDim2.fromOffset(72, 40), Size = UDim2.new(1, -180, 0, 22), Text = "Crece x" .. esp.crecimiento, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left })
			local seguro = false
			local b: TextButton
			b = boton(f, { Position = UDim2.new(1, -104, 0, 14), Size = UDim2.fromOffset(96, 48), Text = "Incubar" }, function()
				if seguro then
					enviar("Incubar", id)
				else -- reemplaza al monstruo actual: pide confirmación
					seguro = true
					b.Text, b.TextSize, b.BackgroundColor3 = "¿Reemplazar tu monstruo?", 14, ROJO
				end
			end)
		end
	end
	if not hay then return vacio("Los huevos salen al pescar peces épicos o mejores y al ganar batallas.") end
	texto(fila(56), { Size = UDim2.fromScale(1, 1), Text = "Incubar empieza de cero con la nueva criatura y te da +10% de crecimiento permanente.", TextSize = 14 })
end

local function dibujarBatallas(e: any)
	if e.estado == "Acuario" or e.estado == "Rompiendo" then return vacio("Libera a tu monstruo en el océano para poder pelear.") end
	local f = fila(58)
	texto(f, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -120, 1, 0), Text = "Bestia Salvaje", TextXAlignment = Enum.TextXAlignment.Left })
	boton(f, { Position = UDim2.new(1, -98, 0, 7), Size = UDim2.fromOffset(90, 44), Text = "Luchar", BackgroundColor3 = ROJO }, function() enviar("Bestia") end)
	local carpeta = workspace:FindFirstChild("Monstruos")
	for _, m in ipairs(if carpeta then carpeta:GetChildren() else {}) do
		local uid = m:GetAttribute("UserId")
		if uid and uid ~= Players.LocalPlayer.UserId and m:GetAttribute("Estado") == "Oceano" then
			local g = fila(58)
			local masa = math.floor((m:GetAttribute("Masa") :: any) or 0)
			texto(g, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -120, 1, 0), Text = `{m:GetAttribute("Dueno")} · {masa}`, TextXAlignment = Enum.TextXAlignment.Left })
			boton(g, { Position = UDim2.new(1, -98, 0, 7), Size = UDim2.fromOffset(90, 44), Text = "Retar", BackgroundColor3 = ROJO }, function() enviar("Retar", uid) end)
		end
	end
end

local DIBUJAR = { Peces = dibujarPeces, Huevos = dibujarHuevos, Batalla = dibujarBatallas }
local function redibujar()
	if abierto == "" or not ultimo then return end
	for _, c in ipairs(lista:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	DIBUJAR[abierto](ultimo)
end
local function alternar(cual: string)
	abierto = if abierto == cual then "" else cual
	panel.Visible = abierto ~= ""
	tituloPanel.Text = cual
	redibujar()
	refrescarPrincipal()
end

function Interfaz.iniciar(enviarAccion: (string, any?) -> (), alPrincipal: (string) -> (), alSaltar: () -> (), alReducir: () -> boolean)
	enviar = enviarAccion
	pantalla = crear("ScreenGui", { Name = "Leviathan", ResetOnSpawn = false, IgnoreGuiInset = false }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	raiz = crear("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, pantalla)

	-- Estado del monstruo: compacto, arriba al centro
	barra = crear("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.new(0.34, 0, 0, 58), BackgroundColor3 = FONDO, BackgroundTransparency = 0.15 }, raiz)
	crear("UISizeConstraint", { MinSize = Vector2.new(250, 58), MaxSize = Vector2.new(350, 58) }, barra)
	esquina(barra, 12)
	crear("UIStroke", { Thickness = 1.5, Color = ORO, Transparency = 0.35 }, barra)
	barraNombre = texto(barra, { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 19), TextScaled = true, Text = "Cargando..." })
	local fondo = crear("Frame", { Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 0, 16), BackgroundColor3 = PANEL }, barra)
	esquina(fondo, 8)
	barraRelleno = crear("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = TURQUESA }, fondo)
	esquina(barraRelleno, 8)
	barraTexto = texto(fondo, { Size = UDim2.fromScale(1, 1), TextSize = 13, Text = "" })
	filaDieta = crear("Frame", { Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = PANEL, BorderSizePixel = 0, ClipsDescendants = true }, barra)
	pista = texto(raiz, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.new(0.42, 0, 0, 19), TextScaled = true, TextStrokeTransparency = 0.5, Text = "" })
	crear("UISizeConstraint", { MinSize = Vector2.new(250, 19), MaxSize = Vector2.new(430, 19) }, pista)

	avisos = crear("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.new(0.36, 0, 0, 130), BackgroundTransparency = 1 }, raiz)
	crear("UISizeConstraint", { MinSize = Vector2.new(240, 130), MaxSize = Vector2.new(380, 130) }, avisos)
	crear("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, avisos)

	-- Una sola acción principal: la que toca según dónde estés
	principal = boton(raiz, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(180, 52), Text = "PESCAR", TextSize = 23, Visible = false }, function() alPrincipal(zona) end)
	romper = boton(raiz, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -72), Size = UDim2.fromOffset(230, 46), Text = "¡ROMPER EL ACUARIO!", TextSize = 19, BackgroundColor3 = ROJO, Visible = false }, function() enviar("Romper") end)
	for i, n in ipairs({ "Peces", "Huevos", "Batalla" }) do
		local b = boton(raiz, { Position = UDim2.new(0, 8, 0, 8 + (i - 1) * 62), Size = UDim2.fromOffset(60, 56), Text = "", BackgroundColor3 = PANEL }, function() alternar(n) end)
		iconoBoton(b, n)
		texto(b, { Position = UDim2.new(0, 0, 1, -18), Size = UDim2.new(1, 0, 0, 15), Text = n, TextSize = 13 })
	end
	local mov: TextButton
	mov = boton(raiz, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 140), Size = UDim2.fromOffset(104, 26), TextSize = 12, Text = "Movimiento: sí", BackgroundColor3 = PANEL }, function()
		mov.Text = if alReducir() then "Movimiento: no" else "Movimiento: sí"
	end)
	ver = boton(raiz, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 172), Size = UDim2.fromOffset(150, 40), TextSize = 16, Text = "Ver la fuga", BackgroundColor3 = ROJO, Visible = false }, function()
		ver.Visible = false
		if Interfaz.alVer then Interfaz.alVer() end
	end)

	-- Panel lateral
	panel = crear("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 76, 0.5, 0), Size = UDim2.new(0.34, 0, 0.8, 0), BackgroundColor3 = FONDO, BackgroundTransparency = 0.08, Visible = false }, raiz)
	crear("UISizeConstraint", { MinSize = Vector2.new(270, 190), MaxSize = Vector2.new(380, 440) }, panel)
	esquina(panel, 16)
	tituloPanel = texto(panel, { Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -70, 0, 36), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	boton(panel, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(40, 36), Text = "X", BackgroundColor3 = ROJO }, function() alternar(abierto) end)
	lista = crear("ScrollingFrame", { Position = UDim2.fromOffset(10, 50), Size = UDim2.new(1, -20, 1, -60), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, panel)
	crear("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, lista)

	-- Combate
	combate = crear("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(340, 122), BackgroundColor3 = FONDO, BackgroundTransparency = 0.15, Visible = false }, raiz)
	esquina(combate, 16)
	combateTexto = texto(combate, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 54), TextSize = 15, Text = "" })
	for i, p in ipairs(Config.POSTURAS) do
		posturas[p] = boton(combate, { Position = UDim2.new((i - 1) / 3, 6, 0, 64), Size = UDim2.new(1 / 3, -12, 0, 48), Text = p }, function()
			enviar("Postura", p)
			for q, b in pairs(posturas) do b.BackgroundColor3 = if q == p then VERDE else TURQUESA end
		end)
	end

	-- Reto recibido
	reto = crear("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 130), BackgroundColor3 = FONDO, Visible = false, ZIndex = 5 }, raiz)
	esquina(reto, 16)
	retoTexto = texto(reto, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 56), Text = "", ZIndex = 6 })
	local function responder(si: boolean)
		reto.Visible = false
		enviar("Responder", si)
	end
	boton(reto, { Position = UDim2.new(0, 12, 0, 72), Size = UDim2.new(0.5, -18, 0, 46), Text = "¡Pelear!", BackgroundColor3 = VERDE, ZIndex = 6 }, function() responder(true) end)
	boton(reto, { Position = UDim2.new(0.5, 6, 0, 72), Size = UDim2.new(0.5, -18, 0, 46), Text = "No", BackgroundColor3 = ROJO, ZIndex = 6 }, function() responder(false) end)

	saltar = boton(pantalla, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(120, 44), Text = "Saltar", BackgroundColor3 = PANEL, Visible = false }, alSaltar)
end

function refrescarPrincipal()
	local peleando = ultimo ~= nil and (ultimo.estado == "Batalla" or ultimo.estado == "Rompiendo")
	local p = enPesca
	if p then
		principal.Text = p.texto
		principal.BackgroundColor3 = if p.color == "alerta" then ROJO else PANEL
	else
		principal.Text = if zona == "alimentar" then "ALIMENTAR" else "PESCAR"
		principal.BackgroundColor3 = if zona == "alimentar" then VERDE else TURQUESA
	end
	-- En pantallas pequeñas, el panel abierto tiene prioridad: nada queda medio tapado
	local tapado = abierto ~= "" and workspace.CurrentCamera.ViewportSize.X < 1000
	principal.Visible = not peleando and not tapado and (p ~= nil or zona ~= "")
	romper.Visible = puedeRomper and not tapado
	pista.Visible = not tapado
	barra.Position = UDim2.new(if tapado then 0.74 else 0.5, 0, 0, 6) -- la masa sigue a la vista junto al panel
end
-- "pescar" en la orilla, "alimentar" junto al acuario con peces, "" en otro sitio
function Interfaz.zona(z: string)
	if z ~= zona then
		zona = z
		refrescarPrincipal()
	end
end
function Interfaz.pesca(t: string?, color: string?)
	enPesca = if t then { texto = t, color = color or "" } else nil
	refrescarPrincipal()
end
function Interfaz.ofrecerFuga(si: boolean)
	ver.Visible = si
end

function Interfaz.modoCine(si: boolean)
	raiz.Visible = not si
	saltar.Visible = si
end

function Interfaz.estado(e: any)
	ultimo = e
	local n = Reglas.etapa(e.masa)
	local etapa, sig = Config.ETAPAS[n], Config.ETAPAS[n + 1]
	local esp = Config.ESPECIES[e.especie]
	barraNombre.Text = esp.nombre .. " · " .. etapa.nombre .. (if e.mutacion ~= "" then " · " .. e.mutacion else "")
	local k = if sig then (e.masa - etapa.masa) / (sig.masa - etapa.masa) else 1
	TweenService:Create(barraRelleno, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(k, 0, 1), 1) }):Play()
	barraTexto.Text = if sig then `{math.floor(e.masa)} / {sig.masa}` else tostring(math.floor(e.masa))
	filaDieta:ClearAllChildren()
	local total, x = 0, 0
	for _, v in pairs(e.dieta) do total += v end
	if total > 0 then
		for _, el in ipairs(Config.ORDEN_ELEMENTOS) do
			local p = (e.dieta[el] or 0) / total
			crear("Frame", { Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(p, 1), BackgroundColor3 = Config.ELEMENTOS[el].color, BorderSizePixel = 0 }, filaDieta)
			x += p
		end
	end
	local puede = e.estado == "Acuario" and e.masa >= Config.MASA_PARA_ROMPER
	puedeRomper = puede
	pista.Text = if puede then "¡El acuario le queda pequeño! Libéralo"
		elseif e.estado == "Acuario" and next(e.inventario) then "Vuelve al acuario y aliméntalo"
		elseif e.estado == "Acuario" then "Pesca en el muelle para alimentar a tu criatura"
		elseif e.estado == "Oceano" then "Pelea para ganar coronas y ser el rey del océano" else ""
	local pelea = e.estado == "Batalla"
	combate.Visible = pelea
	refrescarPrincipal()
	redibujar()
end

function Interfaz.batallaInicio(d: any)
	combateTexto.Text = `¡Contra {d.rival}! ({d.mutacion})\nMorder > Embestir > Defender > Morder`
	for _, b in pairs(posturas) do b.BackgroundColor3 = TURQUESA end
end
function Interfaz.batallaRonda(d: any)
	combateTexto.Text = `Tú: {d.mia} (-{d.hago})   Rival: {d.suya} (-{d.recibo})\nTu vida {d.miVida}  |  Rival {d.suVida}`
	for _, b in pairs(posturas) do b.BackgroundColor3 = TURQUESA end
end

function Interfaz.reto(d: any)
	retoTexto.Text = `{d.nombre} te reta (masa {math.floor(d.masa)})`
	reto.Visible = true
	local este = retoTexto.Text
	task.delay(14, function()
		if retoTexto.Text == este then reto.Visible = false end
	end)
end

return Interfaz

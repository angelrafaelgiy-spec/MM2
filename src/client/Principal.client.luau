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

local remotos = ReplicatedStorage:WaitForChild("Remotos")
local Accion = remotos:WaitForChild("Accion") :: RemoteEvent
local Evento = remotos:WaitForChild("Evento") :: RemoteEvent

local pescando = false
local reducido = false
local estado = ""

local function enviar(nombre: string, dato: any?)
	Accion:FireServer(nombre, dato)
end

Interfaz.iniciar(enviar, function()
	enviar(if pescando then "Tirar" else "Lanzar")
end, Cinematica.saltar, function()
	reducido = not reducido
	return reducido
end)
Monstruos.iniciar()

local eventos: { [string]: (any) -> () } = {
	Mensaje = function(t) Interfaz.mensaje(t) end,
	Estado = function(e)
		estado = e.estado
		if estado == "Batalla" then
			pescando = false
			Efectos.quitarBoya()
			Interfaz.pesca("PESCAR", "normal")
		end
		Interfaz.estado(e)
	end,
	Lanzado = function()
		pescando = true
		Efectos.lanzarBoya()
		Interfaz.pesca("Espera...", "espera")
	end,
	Pica = function()
		if not pescando then return end
		Efectos.hundirBoya()
		Interfaz.pesca("¡TIRA!", "alerta")
	end,
	Captura = function(d)
		pescando = false
		Efectos.quitarBoya()
		Interfaz.pesca("PESCAR", "normal")
		if d.ok then
			local pez = Peces.catalogo()[d.id]
			local r = Config.RAREZAS[pez.rareza]
			Interfaz.mensaje((if d.perfecta then "¡PERFECTO! " else "") .. d.id .. " (" .. r.nombre .. ")", r.color)
		else
			Interfaz.mensaje(d.texto)
		end
	end,
	Comer = function(d) Efectos.comer(d.ficha, d.desde, d.peces) end,
	Mutacion = function(m)
		if m ~= "" then Interfaz.mensaje("🧬 ¡Mutación: " .. m .. "!", if m == "Quimera" then Config.COLOR_QUIMERA else Config.ELEMENTOS[m].color) end
	end,
	Escape = function(e)
		local mio = e.dueno == Players.LocalPlayer.UserId
		-- Los demás también ven la escena, salvo si pelean, pescan o quitaron el movimiento
		local ver = mio or (estado ~= "Batalla" and not pescando and not reducido)
		if ver then Interfaz.modoCine(true) end
		Interfaz.mensaje("🌊 ¡El monstruo de " .. e.nombre .. " está rompiendo su acuario!")
		Cinematica.escape(e, ver, reducido, function() Interfaz.modoCine(false) end)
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

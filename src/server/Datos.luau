--!strict
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Reglas = require(ReplicatedStorage:WaitForChild("Compartido"):WaitForChild("Reglas"))
local Datos = { pendientes = 0 }

local okStore, store = pcall(function()
	return DataStoreService:GetDataStore("Leviathan_v1")
end)

-- Devuelve los datos y si es seguro guardarlos después.
function Datos.cargar(userId: number): (Reglas.Datos, boolean)
	local datos = Reglas.datosNuevos()
	-- En Studio nunca se toca el guardado real (allí se crece x10)
	if not okStore or RunService:IsStudio() then return datos, false end
	for intento = 1, 3 do
		local ok, r = pcall(function()
			return (store :: any):GetAsync("j_" .. userId)
		end)
		if ok then
			if type(r) == "table" then
				for k, v in pairs(datos :: any) do
					if type(r[k]) == type(v) then (datos :: any)[k] = r[k] end
				end
			end
			return datos, true
		end
		task.wait(intento)
	end
	warn("[Leviathan] No se pudieron cargar los datos; esta sesión no se guardará.")
	return datos, false
end

function Datos.guardar(userId: number, datos: Reglas.Datos)
	Datos.pendientes += 1
	for intento = 1, 3 do
		local ok, err = pcall(function()
			(store :: any):UpdateAsync("j_" .. userId, function()
				return datos
			end)
		end)
		if ok then break end
		warn("[Leviathan] Error al guardar:", err)
		task.wait(intento)
	end
	Datos.pendientes -= 1
end

return Datos

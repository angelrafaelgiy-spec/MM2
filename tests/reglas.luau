-- lune run tests/reglas
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local cache = {}
-- CFrame.lookAt de lune devuelve la rotación traspuesta; esta versión equivale a la de Roblox
local CF = table.clone(roblox.CFrame)
CF.lookAt = function(p, q)
	local z = (p - q).Unit
	local x = roblox.Vector3.yAxis:Cross(z).Unit
	local y = z:Cross(x)
	return roblox.CFrame.new(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
local function req(n)
	if not cache[n] then
		local env = { require = req, script = { Parent = setmetatable({}, { __index = function(_, k) return k end }) },
			Color3 = roblox.Color3, CFrame = CF, Vector3 = roblox.Vector3 }
		cache[n] = luau.load(fs.readFile("src/shared/" .. n .. ".luau"), { debugName = n, environment = env })()
	end
	return cache[n]
end
local C, R, T = req("Config"), req("Reglas"), req("Trayectorias")

-- Crecimiento y etapas
assert(R.etapa(0) == 1 and R.etapa(1000) == 4 and R.etapa(99999) == 6)
for m = 0, 20000, 50 do assert(R.longitud(m + 50) >= R.longitud(m)) end
-- Mutaciones
assert(R.mutacion({}) == "" and R.mutacion({ Fuego = 79 }) == "")
assert(R.mutacion({ Fuego = 90, Hielo = 20 }) == "Fuego")
assert(R.mutacion({ Fuego = 30, Hielo = 30, Abisal = 30, Trueno = 30, Veneno = 30 }) == "Quimera")
-- Cada elemento vence a uno y pierde contra uno
for _, a in C.ORDEN_ELEMENTOS do
	local v = 0
	for _, b in C.ORDEN_ELEMENTOS do if R.ventaja(a, b) > 1 then v += 1 end end
	assert(v == 1)
end
assert(R.golpe(1000, 1000, "Morder", "Embestir", "", "") > R.golpe(1000, 1000, "Morder", "Morder", "", ""))
assert(R.golpe(1000, 1000, "Defender", "Morder", "", "") > R.golpe(1000, 1000, "Embestir", "Morder", "", ""))
-- Rarezas: nunca devuelve una rareza sin peces; la suerte mejora el resultado
for i = 0, 999 do assert(R.rareza(i / 1000, 0.3, { [2] = true, [4] = true }) % 2 == 0) end
local function media(s) local t = 0 for i = 0, 9999 do t += R.rareza(i / 10000, s, { true, true, true, true, true }) end return t / 10000 end
assert(media(0.6) > media(0))
-- El escape es continuo (sin saltos bruscos) y enlaza con acuario y océano
for i = 1, C.PARCELAS do
	local ant = T.escape(i, i, 100, 100, 40)
	assert((ant - T.acuario(i, 100, 40)).Magnitude < 0.1)
	for k = 1, 1600 do
		local p = T.escape(i, i, 100, 100 + k / 100, 40)
		assert((p - ant).Magnitude < 3, `salto en t={k / 100}: {(p - ant).Magnitude}`)
		ant = p
	end
	assert((ant - T.oceano(i, 116)).Magnitude < 1)
end
-- Cada muelle tiene zona válida de pesca y queda dentro del alcance para volver a alimentar
for i = 1, C.PARCELAS do
	local P = C.PARCELA
	for z = P.muelleFin + 4, P.muelleInicio, 4 do
		local p = (T.parcela(i) * CF.new(P.camino, 0, z)).Position
		local r = roblox.Vector3.new(p.X, 0, p.Z).Magnitude
		assert(r >= C.PESCA_RADIO_MIN and r <= C.PESCA_RADIO_MAX, `muelle {i} z={z}: radio {r}`)
	end
	assert((T.aparicion(i).Position - T.parcela(i).Position).Magnitude < 72)
	for _, l in { 10, 20, 42 } do -- la trayectoria base no toca el cristal
		for t = 0, 60, 0.5 do
			local p = T.acuario(i, t, l)
			assert((p - T.dentroAcuario(i, p, 2)).Magnitude < 0.01)
		end
	end
end
-- Ritmo: lances necesarios (sin suerte) para poder romper el acuario
local mediaMasa, peso = 0, 0
for _, r in C.RAREZAS do mediaMasa += r.masa * r.peso; peso += r.peso end
print("Reglas OK. Lances aprox. para romper el acuario:", math.ceil(C.MASA_PARA_ROMPER / (mediaMasa / peso)))

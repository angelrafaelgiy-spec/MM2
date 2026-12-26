--!strict
-- Caña visible para todos, unida a la mano derecha. El sedal y el flotador los dibuja el cliente.
local Cana = {}

function Cana.dar(personaje: Model)
	local vieja = personaje:FindFirstChild("Cana")
	if vieja then vieja:Destroy() end
	local mano = personaje:WaitForChild("RightHand", 4) or personaje:FindFirstChild("Right Arm")
	if not mano or not mano:IsA("BasePart") then return end
	local m = Instance.new("Model")
	m.Name = "Cana"
	local agarre = CFrame.new(0, if mano.Name == "RightHand" then -0.1 else -0.9, 0) * CFrame.Angles(math.rad(-52), 0, 0)
	local function tramo(nombre: string, tam: Vector3, cf: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = nombre, tam, color, Enum.Material.SmoothPlastic
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p.CFrame = mano.CFrame * agarre * cf
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = mano, p, agarre * cf
		w.Parent = p
		p.Parent = m
		return p
	end
	tramo("Mango", Vector3.new(0.34, 1.7, 0.34), CFrame.new(0, 0.2, 0), Color3.fromRGB(60, 44, 40))
	tramo("Carrete", Vector3.new(0.5, 0.7, 0.7), CFrame.new(0, 1.1, -0.45), Color3.fromRGB(246, 186, 52))
	tramo("Vara", Vector3.new(0.2, 3, 0.2), CFrame.new(0, 2.5, 0), Color3.fromRGB(130, 62, 40))
	local punta = tramo("Punta", Vector3.new(0.12, 3, 0.12), CFrame.new(0, 3.9, 0) * CFrame.Angles(math.rad(-7), 0, 0) * CFrame.new(0, 1.5, 0), Color3.fromRGB(170, 90, 56))
	local a = Instance.new("Attachment")
	a.Name, a.Position = "Punta", Vector3.new(0, 1.5, 0)
	a.Parent = punta
	m.Parent = personaje
end

return Cana

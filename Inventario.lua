-- Inventário estilo PC (LocalScript)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local antigo = playerGui:FindFirstChild("InventarioPC")
if antigo then antigo:Destroy() end

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

local gui = Instance.new("ScreenGui")
gui.Name = "InventarioPC"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local conexoes = {}
local function conectar(sinal, funcao)
	table.insert(conexoes, sinal:Connect(funcao))
end

local slots = {}          -- posição -> ferramenta
local selecionado = nil   -- usado para trocar itens de lugar
local TOTAL = 40

local function criar(classe, props, pai)
	local obj = Instance.new(classe)
	for k, v in pairs(props) do obj[k] = v end
	obj.Parent = pai
	return obj
end

local function estilo(obj)
	obj.BackgroundColor3 = Color3.new(0, 0, 0)
	obj.BackgroundTransparency = 0.4
	obj.BorderSizePixel = 0
	criar("UICorner", { CornerRadius = UDim.new(0, 10) }, obj)
	criar("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.75,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, obj)
end

local base = criar("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -8),
	Size = UDim2.fromOffset(644, 50),
	BackgroundTransparency = 1,
}, gui)

local barra = criar("Frame", {
	Position = UDim2.fromOffset(108, 0),
	Size = UDim2.fromOffset(536, 50),
	BackgroundTransparency = 1,
}, base)
criar("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, barra)

local mochila = criar("ScrollingFrame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 0, -8),
	Size = UDim2.fromOffset(550, 170),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
	Visible = false,
}, base)
estilo(mochila)
criar("UIPadding", {
	PaddingTop = UDim.new(0, 6),
	PaddingLeft = UDim.new(0, 6),
}, mochila)
criar("UIGridLayout", {
	CellSize = UDim2.fromOffset(50, 50),
	CellPadding = UDim2.fromOffset(4, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, mochila)

local function botaoLateral(x, texto)
	local b = criar("TextButton", {
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.fromOffset(50, 50),
		Text = texto,
		TextSize = 22,
		TextColor3 = Color3.new(1, 1, 1),
	}, base)
	estilo(b)
	return b
end

local ocultar = botaoLateral(0, "◀")
local abrir = botaoLateral(54, "🎒")

local botoes = {}
local atualizar

local function equipar(tool)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or not tool then return end
	if tool.Parent == char then
		hum:UnequipTools()
	else
		hum:EquipTool(tool)
	end
end

local function clicar(i)
	if mochila.Visible then
		-- mochila aberta: toque em um item e depois no destino
		if selecionado then
			slots[selecionado], slots[i] = slots[i], slots[selecionado]
			selecionado = nil
		elseif slots[i] then
			selecionado = i
		end
		atualizar()
	else
		equipar(slots[i])
	end
end

for i = 1, TOTAL do
	local b = criar("TextButton", {
		LayoutOrder = i,
		Size = UDim2.fromOffset(50, 50),
		TextColor3 = Color3.new(1, 1, 1),
		TextWrapped = true,
		TextSize = 11,
		Text = "",
	}, i <= 10 and barra or mochila)
	estilo(b)
	criar("ImageLabel", {
		Name = "Icone",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, b)
	if i <= 10 then
		criar("TextLabel", {
			Size = UDim2.fromOffset(14, 14),
			BackgroundTransparency = 1,
			TextColor3 = Color3.new(1, 1, 1),
			Text = tostring(i % 10),
		}, b)
	end
	b.Activated:Connect(function() clicar(i) end)
	botoes[i] = b
end

function atualizar()
	local tools, existe = {}, {}
	for _, pai in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		for _, item in ipairs(pai:GetChildren()) do
			if item:IsA("Tool") then
				table.insert(tools, item)
				existe[item] = true
			end
		end
	end

	local guardado = {}
	for i = 1, TOTAL do
		if slots[i] and not existe[slots[i]] then slots[i] = nil end
		if slots[i] then guardado[slots[i]] = true end
	end

	for _, tool in ipairs(tools) do
		if not guardado[tool] then
			for i = 1, TOTAL do
				if not slots[i] then
					slots[i] = tool
					break
				end
			end
		end
	end

	for i, b in ipairs(botoes) do
		local tool = slots[i]
		local icone = tool and tool.TextureId or ""
		b.Icone.Image = icone
		b.Text = (tool and icone == "") and tool.Name or ""
		if selecionado == i then
			b.BackgroundColor3 = Color3.fromRGB(200, 160, 0)
		elseif tool and tool.Parent == player.Character then
			b.BackgroundColor3 = Color3.fromRGB(0, 120, 215)
		else
			b.BackgroundColor3 = Color3.new(0, 0, 0)
		end
	end
end

local pendente = false
local function agendar()
	if pendente then return end
	pendente = true
	task.defer(function()
		pendente = false
		if gui.Parent then atualizar() end
	end)
end

local function observar(obj)
	if not obj then return end
	conectar(obj.ChildAdded, agendar)
	conectar(obj.ChildRemoved, agendar)
	agendar()
end

observar(player:FindFirstChildOfClass("Backpack"))
observar(player.Character)
conectar(player.CharacterAdded, observar)
conectar(player.ChildAdded, function(obj)
	if obj:IsA("Backpack") then observar(obj) end
end)

local function alternar()
	if not barra.Visible then return end
	mochila.Visible = not mochila.Visible
	selecionado = nil
	atualizar()
end
abrir.Activated:Connect(alternar)

ocultar.Activated:Connect(function()
	local mostrar = not barra.Visible
	barra.Visible = mostrar
	abrir.Visible = mostrar
	mochila.Visible = false
	selecionado = nil
	ocultar.Text = mostrar and "◀" or "▶"
	atualizar()
end)

local teclas = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" }
conectar(UIS.InputBegan, function(input, processado)
	if processado then return end
	if input.KeyCode == Enum.KeyCode.Backquote then alternar() return end
	for i, nome in ipairs(teclas) do
		if input.KeyCode == Enum.KeyCode[nome] then equipar(slots[i]) end
	end
end)

-- reduz o tamanho em telas pequenas
local camera = workspace.CurrentCamera
criar("UIScale", { Scale = math.min(1, camera.ViewportSize.X / 660) }, base)

gui.Destroying:Connect(function()
	for _, c in ipairs(conexoes) do c:Disconnect() end
end)

atualizar()

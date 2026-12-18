--[[
	Painel Unificado
	Barra de comandos no centro da tela (tecla do prefixo), com sugestoes enquanto digita.
	Painel com abas: Comandos, Movimento, Teleporte, Visual, Animacoes
	Prefixo padrao: ;
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local AssetService = game:GetService("AssetService")
local AvatarEditorService = game:GetService("AvatarEditorService")

local LP = Players.LocalPlayer
local env = (typeof(getgenv) == "function" and getgenv()) or _G

-- Se ja estiver aberto, fecha o anterior antes de abrir de novo
if type(env.PainelUnificadoFechar) == "function" then pcall(env.PainelUnificadoFechar) end

local PREFIXO = ";"
local conexoes = {}
local function ligar(c) conexoes[#conexoes + 1] = c; return c end

local estado = {
	voar = false, velVoo = 60,
	atravessar = false,
	velocidade = nil, pulo = nil,
	esp = false, claro = false, espTexto = true,
	infjump = false, xray = false, girar = false,
	localizados = {},
	pontos = {},
}

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function personagem() return LP.Character end
local function humanoide()
	local c = personagem()
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function raiz()
	local c = personagem()
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function acharJogador(texto)
	texto = string.lower(tostring(texto or ""))
	if texto == "" then return nil end
	if texto == "me" then return LP end
	if texto == "random" then
		local outros = {}
		for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then outros[#outros + 1] = p end end
		return outros[math.random(1, math.max(#outros, 1))]
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if string.sub(string.lower(p.Name), 1, #texto) == texto
			or string.sub(string.lower(p.DisplayName), 1, #texto) == texto then
			return p
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Interface
----------------------------------------------------------------------
local COR = {
	fundo = Color3.fromRGB(30, 30, 35),
	painel = Color3.fromRGB(40, 40, 45),
	item = Color3.fromRGB(50, 50, 56),
	itemOn = Color3.fromRGB(155, 100, 255),
	texto = Color3.fromRGB(245, 245, 255),
	fraco = Color3.fromRGB(165, 165, 180),
}

local function novo(classe, props, pai)
	local o = Instance.new(classe)
	for k, v in pairs(props or {}) do o[k] = v end
	if pai then o.Parent = pai end
	return o
end
local function canto(o, r) novo("UICorner", {CornerRadius = UDim.new(0, r or 6)}, o) end

local tela = novo("ScreenGui", {Name = "PainelUnificado", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999})
do
	local ok = false
	if typeof(gethui) == "function" then ok = pcall(function() tela.Parent = gethui() end) end
	if not ok then ok = pcall(function() tela.Parent = game:GetService("CoreGui") end) end
	if not ok then tela.Parent = LP:WaitForChild("PlayerGui") end
end

local camera = workspace.CurrentCamera
local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
local L, A = 440, 300
local escala = math.clamp(math.min(vp.X * 0.95 / L, vp.Y * 0.9 / A), 0.5, 1.4)

local janela = novo("Frame", {
	Size = UDim2.fromOffset(L, A), Position = UDim2.new(0.5, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = COR.fundo, BorderSizePixel = 0, Active = true, Visible = false,
}, tela)
canto(janela, 10)
novo("UIStroke", {Color = COR.itemOn, Thickness = 1.5}, janela)
novo("UIScale", {Scale = escala}, janela)

local barra = novo("Frame", {Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = COR.painel, BorderSizePixel = 0, Active = true}, janela)
canto(barra, 10)
novo("TextLabel", {
	Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
	Text = "Painel Unificado", TextColor3 = COR.texto, Font = Enum.Font.GothamBold, TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
}, barra)
local btnFechar = novo("TextButton", {
	Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -30, 0, 4), BackgroundColor3 = Color3.fromRGB(200, 70, 70),
	Text = "X", TextColor3 = COR.texto, Font = Enum.Font.GothamBold, TextSize = 12, BorderSizePixel = 0,
}, barra)
canto(btnFechar)
local btnMin = novo("TextButton", {
	Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -60, 0, 4), BackgroundColor3 = COR.item,
	Text = "-", TextColor3 = COR.texto, Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0,
}, barra)
canto(btnMin)

-- Botao flutuante para reabrir
local btnAbrir = novo("TextButton", {
	Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0, 12, 0.5, -23), BackgroundColor3 = COR.itemOn,
	Text = "PU", TextColor3 = COR.texto, Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0, Visible = true,
}, tela)
canto(btnAbrir, 23)

-- Avisos empilhados no canto inferior direito
local pilhaAvisos = novo("Frame", {
	Size = UDim2.new(0, 260, 1, -20), Position = UDim2.new(1, -10, 1, -10), AnchorPoint = Vector2.new(1, 1), BackgroundTransparency = 1,
}, tela)
novo("UIListLayout", {Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder}, pilhaAvisos)
local ordemAviso = 0
local function avisar(msg)
	ordemAviso += 1
	local cartao = novo("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.1,
		Text = tostring(msg), TextColor3 = COR.texto, Font = Enum.Font.GothamMedium, TextSize = 13, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, LayoutOrder = ordemAviso,
	}, pilhaAvisos)
	canto(cartao, 8)
	novo("UIStroke", {Color = COR.itemOn, Thickness = 1.2}, cartao)
	novo("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, cartao)
	task.delay(3, function()
		pcall(function()
			TweenService:Create(cartao, TweenInfo.new(0.3), {TextTransparency = 1, BackgroundTransparency = 1}):Play()
			task.wait(0.3)
			cartao:Destroy()
		end)
	end)
end

-- Arrastar a janela
do
	local arrastando, inicio, posInicial
	ligar(barra.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			arrastando, inicio, posInicial = true, i.Position, janela.Position
		end
	end))
	ligar(UserInputService.InputChanged:Connect(function(i)
		if arrastando and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - inicio
			janela.Position = UDim2.new(posInicial.X.Scale, posInicial.X.Offset + d.X, posInicial.Y.Scale, posInicial.Y.Offset + d.Y)
		end
	end))
	ligar(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			arrastando = false
		end
	end))
end

-- Abas
local colunaAbas = novo("Frame", {Size = UDim2.new(0, 100, 1, -38), Position = UDim2.fromOffset(6, 34), BackgroundTransparency = 1}, janela)
novo("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, colunaAbas)
local area = novo("Frame", {Size = UDim2.new(1, -118, 1, -40), Position = UDim2.fromOffset(112, 34), BackgroundTransparency = 1}, janela)

local abas = {}
local function mostrarAba(nome)
	for n, a in pairs(abas) do
		a.pagina.Visible = (n == nome)
		a.botao.BackgroundColor3 = (n == nome) and COR.itemOn or COR.item
	end
end
local ordem = 0
local function criarAba(nome)
	ordem += 1
	local botao = novo("TextButton", {
		Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = COR.item, Text = nome, TextColor3 = COR.texto,
		Font = Enum.Font.GothamMedium, TextSize = 12, BorderSizePixel = 0, LayoutOrder = ordem,
	}, colunaAbas)
	canto(botao)
	local pagina = novo("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	}, area)
	novo("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, pagina)
	abas[nome] = {botao = botao, pagina = pagina}
	ligar(botao.MouseButton1Click:Connect(function() mostrarAba(nome) end))
	return pagina
end

local function titulo(pai, texto)
	return novo("TextLabel", {
		Size = UDim2.new(1, -6, 0, 18), BackgroundTransparency = 1, Text = texto, TextColor3 = COR.fraco,
		Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
	}, pai)
end
local function botao(pai, texto, acao)
	local b = novo("TextButton", {
		Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = COR.item, Text = texto, TextColor3 = COR.texto,
		Font = Enum.Font.Gotham, TextSize = 12, BorderSizePixel = 0, AutoButtonColor = true, TextTruncate = Enum.TextTruncate.AtEnd,
	}, pai)
	canto(b)
	if acao then ligar(b.MouseButton1Click:Connect(function() task.spawn(acao) end)) end
	return b
end
local function caixa(pai, dica)
	local t = novo("TextBox", {
		Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = COR.painel, Text = "", PlaceholderText = dica,
		PlaceholderColor3 = COR.fraco, TextColor3 = COR.texto, Font = Enum.Font.Gotham, TextSize = 12,
		BorderSizePixel = 0, ClearTextOnFocus = false,
	}, pai)
	canto(t)
	return t
end

-- Interruptores (ligado/desligado) compartilhados entre botoes e comandos
local interruptores = {}
local function definir(nome, valor)
	local it = interruptores[nome]
	if not it then return end
	if valor == nil then valor = not estado[nome] end
	estado[nome] = valor and true or false
	for _, b in ipairs(it.botoes) do
		b.Text = it.rotulo .. ": " .. (estado[nome] and "LIGADO" or "DESLIGADO")
		b.BackgroundColor3 = estado[nome] and COR.itemOn or COR.item
	end
	task.spawn(it.acao, estado[nome])
end
local function interruptor(pai, nome, rotulo, acao)
	interruptores[nome] = interruptores[nome] or {rotulo = rotulo, acao = acao, botoes = {}}
	local b = botao(pai, rotulo .. ": DESLIGADO", function() definir(nome) end)
	table.insert(interruptores[nome].botoes, b)
	return b
end

----------------------------------------------------------------------
-- Movimento
----------------------------------------------------------------------
local vooForca, vooGiro
local function pararVoo()
	if vooForca then vooForca:Destroy(); vooForca = nil end
	if vooGiro then vooGiro:Destroy(); vooGiro = nil end
	local h = humanoide()
	if h then h.PlatformStand = false end
end
local function acaoVoar(ligado)
	pararVoo()
	if not ligado then return end
	local r, h = raiz(), humanoide()
	if not r or not h then return end
	h.PlatformStand = true
	vooForca = novo("BodyVelocity", {MaxForce = Vector3.new(1, 1, 1) * 1e9, Velocity = Vector3.zero, P = 1e4}, r)
	vooGiro = novo("BodyGyro", {MaxTorque = Vector3.new(1, 1, 1) * 1e9, P = 1e4, CFrame = r.CFrame}, r)
end

ligar(RunService.RenderStepped:Connect(function()
	if not (estado.voar and vooForca and vooGiro and vooForca.Parent) then return end
	local cam, h = workspace.CurrentCamera, humanoide()
	if not cam or not h then return end
	local mov = h.MoveDirection
	local olhar, direita = cam.CFrame.LookVector, cam.CFrame.RightVector
	local frentePlano = Vector3.new(olhar.X, 0, olhar.Z)
	if frentePlano.Magnitude > 0 then frentePlano = frentePlano.Unit end
	local v = olhar * mov:Dot(frentePlano) + direita * mov:Dot(direita)
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then v += Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then v -= Vector3.yAxis end
	end
	vooForca.Velocity = v * estado.velVoo
	vooGiro.CFrame = cam.CFrame
end))

local function acaoAtravessar(ligado)
	if ligado then return end
	local c = personagem()
	if not c then return end
	for _, nome in ipairs({"HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso", "Head"}) do
		local p = c:FindFirstChild(nome)
		if p and p:IsA("BasePart") then p.CanCollide = true end
	end
end
ligar(RunService.Stepped:Connect(function()
	if not estado.atravessar then return end
	local c = personagem()
	if not c then return end
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
	end
end))

local function aplicarVelocidade(n)
	n = tonumber(n)
	if not n then return avisar("Digite um numero") end
	estado.velocidade = n
	local h = humanoide()
	if h then h.WalkSpeed = n end
	avisar("Velocidade: " .. n)
end
local function aplicarPulo(n)
	n = tonumber(n)
	if not n then return avisar("Digite um numero") end
	estado.pulo = n
	local h = humanoide()
	if h then
		if h.UseJumpPower then h.JumpPower = n else h.JumpHeight = n / 7 end
	end
	avisar("Pulo: " .. n)
end

----------------------------------------------------------------------
-- Teleporte
----------------------------------------------------------------------
local function irPara(cf)
	local r = raiz()
	if not r then return avisar("Personagem nao encontrado") end
	r.CFrame = cf
end
local function irAteJogador(texto)
	local p = acharJogador(texto)
	if not p then return avisar("Jogador nao encontrado") end
	local alvo = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not alvo then return avisar(p.Name .. " esta sem personagem") end
	irPara(alvo.CFrame * CFrame.new(0, 0, 3))
	avisar("Teleportado ate " .. p.Name)
end

local atualizarPontos = function() end
local function salvarPonto(nome)
	nome = tostring(nome or "")
	if nome == "" then nome = "ponto" .. (#estado.pontos + 1) end
	local r = raiz()
	if not r then return avisar("Personagem nao encontrado") end
	for i, p in ipairs(estado.pontos) do
		if p.nome == nome then table.remove(estado.pontos, i) break end
	end
	table.insert(estado.pontos, {nome = nome, cf = r.CFrame})
	atualizarPontos()
	avisar("Ponto salvo: " .. nome)
end
local function irAtePonto(nome)
	for _, p in ipairs(estado.pontos) do
		if p.nome == nome then irPara(p.cf); return avisar("Teleportado ate " .. nome) end
	end
	avisar("Ponto nao encontrado")
end
local function apagarPonto(nome)
	for i, p in ipairs(estado.pontos) do
		if p.nome == nome then
			table.remove(estado.pontos, i)
			atualizarPontos()
			return avisar("Ponto apagado: " .. nome)
		end
	end
	avisar("Ponto nao encontrado")
end

----------------------------------------------------------------------
-- Visual
----------------------------------------------------------------------
local marcas = {}
local function removerMarca(p)
	local m = marcas[p]
	if m then
		for _, o in ipairs(m) do pcall(function() o:Destroy() end) end
		marcas[p] = nil
	end
end
local function marcar(p)
	removerMarca(p)
	if p == LP or not (estado.esp or estado.localizados[p]) then return end
	local c = p.Character
	if not c then return end
	local cabeca = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
	local destaque = novo("Highlight", {
		FillColor = COR.itemOn, FillTransparency = 0.7, OutlineColor = Color3.new(1, 1, 1),
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Adornee = c,
	}, tela)
	local lista = {destaque}
	if cabeca and (estado.espTexto or estado.localizados[p]) then
		local placa = novo("BillboardGui", {Adornee = cabeca, Size = UDim2.fromOffset(160, 20), StudsOffset = Vector3.new(0, 2.5, 0), AlwaysOnTop = true}, tela)
		novo("TextLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = p.DisplayName, TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.3, Font = Enum.Font.GothamBold, TextSize = 13,
		}, placa)
		lista[#lista + 1] = placa
	end
	marcas[p] = lista
end
local function acaoEsp(ligado)
	for _, p in ipairs(Players:GetPlayers()) do
		if ligado or estado.localizados[p] then marcar(p) else removerMarca(p) end
	end
end
local function observarJogadorEsp(p)
	ligar(p.CharacterAdded:Connect(function()
		task.wait(0.5)
		if estado.esp or estado.localizados[p] then marcar(p) end
	end))
end
for _, p in ipairs(Players:GetPlayers()) do observarJogadorEsp(p) end
ligar(Players.PlayerAdded:Connect(observarJogadorEsp))
ligar(Players.PlayerRemoving:Connect(function(p) estado.localizados[p] = nil; removerMarca(p) end))

local luzOriginal
local function acaoClaro(ligado)
	if ligado then
		luzOriginal = luzOriginal or {
			Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
			GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		}
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 1e6
		Lighting.GlobalShadows = false
		Lighting.Ambient = Color3.fromRGB(178, 178, 178)
		Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
	elseif luzOriginal then
		for k, v in pairs(luzOriginal) do pcall(function() Lighting[k] = v end) end
		luzOriginal = nil
	end
end

local function pararObservar()
	local cam, h = workspace.CurrentCamera, humanoide()
	if cam and h then cam.CameraSubject = h end
end
local function observar(texto)
	local p = acharJogador(texto)
	if not p then return avisar("Jogador nao encontrado") end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h then return avisar(p.Name .. " esta sem personagem") end
	workspace.CurrentCamera.CameraSubject = h
	avisar("Observando " .. p.Name)
end

----------------------------------------------------------------------
-- Extras
----------------------------------------------------------------------
ligar(UserInputService.JumpRequest:Connect(function()
	if not estado.infjump then return end
	local h = humanoide()
	if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

local function ehDePersonagem(parte)
	local modelo = parte:FindFirstAncestorOfClass("Model")
	while modelo do
		if modelo:FindFirstChildOfClass("Humanoid") then return true end
		modelo = modelo:FindFirstAncestorOfClass("Model")
	end
	return false
end
local function acaoXray(ligado)
	for _, p in ipairs(workspace:GetDescendants()) do
		if p:IsA("BasePart") and not ehDePersonagem(p) then
			p.LocalTransparencyModifier = ligado and 0.6 or 0
		end
	end
end

local giroForca
local function acaoGirar(ligado, vel)
	if giroForca then giroForca:Destroy(); giroForca = nil end
	if not ligado then return end
	local r = raiz()
	if not r then return end
	giroForca = novo("BodyAngularVelocity", {MaxTorque = Vector3.new(0, 1e9, 0), AngularVelocity = Vector3.new(0, tonumber(vel) or 20, 0), P = 1e4}, r)
end

local sentadoEm
ligar(RunService.Heartbeat:Connect(function()
	if not sentadoEm then return end
	local h, r = humanoide(), raiz()
	local cabeca = sentadoEm.Character and sentadoEm.Character:FindFirstChild("Head")
	if not h or not r or not cabeca or not h.Sit then sentadoEm = nil; return end
	r.CFrame = cabeca.CFrame * CFrame.new(0, 1.6, 0.4)
	r.AssemblyLinearVelocity = Vector3.zero
end))

local function renascer()
	local r, h = raiz(), humanoide()
	if not r or not h then return end
	local cf = r.CFrame
	local con
	con = LP.CharacterAdded:Connect(function(c)
		con:Disconnect()
		local nr = c:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.2)
		if nr then nr.CFrame = cf end
	end)
	h.Health = 0
end

local function reentrar()
	avisar("Reentrando...")
	if #Players:GetPlayers() <= 1 then
		TeleportService:Teleport(game.PlaceId, LP)
	else
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
	end
end

local function ferramentaTeleporte()
	local mochila = LP:FindFirstChildOfClass("Backpack")
	if not mochila then return avisar("Mochila nao encontrada") end
	local f = novo("Tool", {Name = "Teleporte", RequiresHandle = false, CanBeDropped = false})
	f.Activated:Connect(function()
		local mouse = LP:GetMouse()
		local r = raiz()
		if r and mouse.Hit then r.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 3, 0)) end
	end)
	f.Parent = mochila
	avisar("Ferramenta de teleporte adicionada")
end

----------------------------------------------------------------------
-- Animacoes
----------------------------------------------------------------------
local faixaAtual
local velAnim = 1

local function carregarObjetos(id)
	local ok, res = pcall(function() return game:GetObjects("rbxassetid://" .. tostring(id)) end)
	if ok and type(res) == "table" then return res end
	return nil
end
local function acharAnimacao(objetos)
	for _, o in ipairs(objetos or {}) do
		if o:IsA("Animation") then return o end
		local d = o:FindFirstChildWhichIsA("Animation", true)
		if d then return d end
	end
	return nil
end

local function pararAnimacao()
	if faixaAtual then
		pcall(function() faixaAtual:Stop(0.2) end)
		faixaAtual = nil
	end
end
local function tocarAnimacaoId(idAnim)
	local h = humanoide()
	if not h then return avisar("Personagem nao encontrado") end
	local animador = h:FindFirstChildOfClass("Animator") or novo("Animator", nil, h)
	pararAnimacao()
	local anim = novo("Animation", {AnimationId = idAnim})
	local ok, faixa = pcall(function() return animador:LoadAnimation(anim) end)
	if not ok or not faixa then return avisar("Nao foi possivel tocar a animacao") end
	faixa.Priority = Enum.AnimationPriority.Action
	faixa.Looped = true
	faixa:Play(0.2)
	faixa:AdjustSpeed(velAnim)
	faixaAtual = faixa
end
-- Aceita o numero de um emote da loja ou de uma animacao
local function tocarPorNumero(id)
	id = tostring(id or ""):match("%d+")
	if not id then return avisar("Digite o numero da animacao") end
	local anim = acharAnimacao(carregarObjetos(id))
	tocarAnimacaoId(anim and anim.AnimationId or ("rbxassetid://" .. id))
end

local function aplicarPacote(idPacote)
	local c = personagem()
	local roteiro = c and c:FindFirstChild("Animate")
	if not roteiro then return avisar("Seu personagem nao tem o script Animate") end
	local ok, detalhes = pcall(function() return AssetService:GetBundleDetailsAsync(idPacote) end)
	if not ok or type(detalhes) ~= "table" then return avisar("Nao foi possivel abrir o pacote") end
	local trocadas = 0
	for _, item in ipairs(detalhes.Items or {}) do
		if item.Type == "Asset" then
			for _, obj in ipairs(carregarObjetos(item.Id) or {}) do
				for _, grupo in ipairs(obj:GetDescendants()) do
					local alvo = grupo:IsA("StringValue") and roteiro:FindFirstChild(grupo.Name)
					if alvo then
						for _, a in ipairs(grupo:GetChildren()) do
							if a:IsA("Animation") then
								local destino = alvo:FindFirstChild(a.Name) or alvo:FindFirstChildOfClass("Animation")
								if destino and destino:IsA("Animation") then
									destino.AnimationId = a.AnimationId
									trocadas += 1
								end
							end
						end
					end
				end
			end
		end
	end
	if trocadas == 0 then return avisar("Nenhuma animacao encontrada nesse pacote") end
	local h = humanoide()
	local animador = h and h:FindFirstChildOfClass("Animator")
	if animador then
		for _, f in ipairs(animador:GetPlayingAnimationTracks()) do f:Stop(0) end
	end
	roteiro.Disabled = true
	task.wait()
	roteiro.Disabled = false
	avisar("Pacote aplicado (" .. trocadas .. " animacoes)")
end

local function buscarLoja(texto, pacotes)
	local params = CatalogSearchParams.new()
	params.SearchKeyword = tostring(texto or "")
	params.Limit = 30
	if pacotes then
		params.BundleTypes = {Enum.BundleType.Animations}
	else
		params.AssetTypes = {Enum.AvatarAssetType.EmoteAnimation}
	end
	local ok, paginas = pcall(function() return AvatarEditorService:SearchCatalog(params) end)
	if not ok or not paginas then return nil end
	local ok2, itens = pcall(function() return paginas:GetCurrentPage() end)
	return ok2 and itens or nil
end

----------------------------------------------------------------------
-- Comandos
----------------------------------------------------------------------
local comandos = {}       -- apelido -> registro
local listaComandos = {}  -- em ordem
local abrirPainel = function() end
local function comando(nomes, args, descricao, acao)
	local reg = {nome = nomes[1], nomes = nomes, args = args or "", descricao = descricao, acao = acao}
	listaComandos[#listaComandos + 1] = reg
	for _, n in ipairs(nomes) do comandos[n] = reg end
end
local function alvoObrigatorio(texto)
	local p = acharJogador(texto)
	if not p then avisar("Jogador nao encontrado") end
	return p
end

-- Movimento
comando({"fly"}, "[velocidade]", "Liga o voo", function(a)
	if tonumber(a[1]) then estado.velVoo = tonumber(a[1]) end
	definir("voar", true)
end)
comando({"unfly"}, "", "Desliga o voo", function() definir("voar", false) end)
comando({"noclip", "nclip", "nc"}, "", "Atravessa paredes", function() definir("atravessar", true) end)
comando({"clip", "unnoclip", "unnc"}, "", "Volta a colidir com paredes", function() definir("atravessar", false) end)
comando({"ws", "speed", "walkspeed"}, "<numero>", "Muda a velocidade ao andar", function(a) aplicarVelocidade(a[1]) end)
comando({"jp", "jumppower"}, "<numero>", "Muda a forca do pulo", function(a) aplicarPulo(a[1]) end)
comando({"infjump", "infinitejump"}, "", "Pulo infinito", function() estado.infjump = true; avisar("Pulo infinito ligado") end)
comando({"uninfjump", "uninfinitejump"}, "", "Desliga o pulo infinito", function() estado.infjump = false; avisar("Pulo infinito desligado") end)
comando({"gravity", "grav"}, "<numero>", "Muda a gravidade (padrao 196.2)", function(a)
	local n = tonumber(a[1]); if not n then return avisar("Digite um numero") end
	workspace.Gravity = n; avisar("Gravidade: " .. n)
end)
comando({"spin"}, "[velocidade]", "Faz o personagem girar", function(a) estado.girar = true; acaoGirar(true, a[1]) end)
comando({"unspin"}, "", "Para de girar", function() estado.girar = false; acaoGirar(false) end)
comando({"sit"}, "", "Senta", function() local h = humanoide(); if h then h.Sit = true end end)
comando({"headsit"}, "<jogador>", "Senta na cabeca de um jogador", function(a)
	local p = alvoObrigatorio(a[1]); if not p or p == LP then return end
	local h = humanoide(); if not h then return end
	h.Sit = true; sentadoEm = p
	avisar("Sentado em " .. p.Name .. " (pule para sair)")
end)
comando({"reset", "die"}, "", "Zera a vida do personagem", function() local h = humanoide(); if h then h.Health = 0 end end)
comando({"respawn", "re"}, "", "Renasce no mesmo lugar", renascer)

-- Teleporte
comando({"goto", "to", "tp", "teleport"}, "<jogador|X,Y,Z>", "Vai ate um jogador ou coordenadas", function(a)
	local x, y, z = table.concat(a, " "):match("^%s*(-?[%d%.]+)[,%s]+(-?[%d%.]+)[,%s]+(-?[%d%.]+)%s*$")
	if x then irPara(CFrame.new(tonumber(x), tonumber(y), tonumber(z))); return avisar("Teleportado") end
	irAteJogador(a[1])
end)
comando({"setwaypoint", "setwp"}, "<nome>", "Salva o lugar onde voce esta", function(a) salvarPonto(a[1]) end)
comando({"gotowaypoint", "gotowp"}, "<nome>", "Vai ate um ponto salvo", function(a) irAtePonto(a[1]) end)
comando({"deletewaypoint", "delwp"}, "<nome>", "Apaga um ponto salvo", function(a) apagarPonto(a[1]) end)
comando({"waypoints", "wp"}, "", "Abre a lista de pontos salvos", function() abrirPainel("Teleporte") end)
comando({"tptool", "clicktptool"}, "", "Ferramenta que teleporta para onde voce clicar", ferramentaTeleporte)
comando({"rejoin", "rj"}, "", "Entra de novo no mesmo servidor", reentrar)

-- Visual
comando({"esp"}, "", "Mostra onde os jogadores estao", function() estado.espTexto = true; definir("esp", true) end)
comando({"chams"}, "", "Igual ao esp, sem os nomes", function() estado.espTexto = false; definir("esp", true) end)
comando({"unesp", "unchams"}, "", "Desliga esp e chams", function() definir("esp", false) end)
comando({"locate"}, "<jogador> ...", "Marca so os jogadores escolhidos", function(a)
	for _, t in ipairs(a) do
		local p = acharJogador(t)
		if p and p ~= LP then estado.localizados[p] = true; marcar(p) end
	end
end)
comando({"unlocate"}, "[jogador] ...", "Tira a marca dos jogadores", function(a)
	if #a == 0 then
		for p in pairs(estado.localizados) do estado.localizados[p] = nil; if not estado.esp then removerMarca(p) end end
		return
	end
	for _, t in ipairs(a) do
		local p = acharJogador(t)
		if p then estado.localizados[p] = nil; if not estado.esp then removerMarca(p) end end
	end
end)
comando({"fullbright", "fullb", "fb"}, "", "Clareia o mapa", function() definir("claro", true) end)
comando({"unfullbright", "unfb"}, "", "Volta a luz original", function() definir("claro", false) end)
comando({"xray", "xrayon"}, "", "Deixa o mapa transparente", function() estado.xray = true; acaoXray(true) end)
comando({"unxray", "xrayoff"}, "", "Desliga o xray", function() estado.xray = false; acaoXray(false) end)
comando({"nofog"}, "", "Tira a neblina", function()
	Lighting.FogEnd = 1e6
	for _, o in ipairs(Lighting:GetChildren()) do if o:IsA("Atmosphere") then o.Density = 0 end end
end)
comando({"day"}, "", "Deixa de dia", function() Lighting.ClockTime = 14 end)
comando({"night"}, "", "Deixa de noite", function() Lighting.ClockTime = 0 end)
comando({"time"}, "<numero>", "Muda a hora do dia (0 a 24)", function(a)
	local n = tonumber(a[1]); if not n then return avisar("Digite um numero") end
	Lighting.ClockTime = n
end)
comando({"fov"}, "<numero>", "Muda o campo de visao (padrao 70)", function(a)
	local n = tonumber(a[1]); if not n then return avisar("Digite um numero") end
	workspace.CurrentCamera.FieldOfView = math.clamp(n, 1, 120)
end)
comando({"maxzoom"}, "<numero>", "Distancia maxima da camera", function(a)
	local n = tonumber(a[1]); if not n then return avisar("Digite um numero") end
	LP.CameraMaxZoomDistance = n
end)
comando({"view", "spectate"}, "<jogador>", "Observa outro jogador", function(a) observar(a[1]) end)
comando({"unview", "unspectate"}, "", "Volta a camera para voce", function() pararObservar() end)

-- Animacoes
comando({"playanim", "anim", "emote"}, "<numero>", "Toca uma animacao ou emote pelo numero", function(a) tocarPorNumero(a[1]) end)
comando({"stopanim", "unanim"}, "", "Para a animacao", function() pararAnimacao() end)
comando({"animspeed"}, "<numero>", "Velocidade da animacao", function(a)
	local n = tonumber(a[1]); if not n then return avisar("Digite um numero") end
	velAnim = n
	if faixaAtual then pcall(function() faixaAtual:AdjustSpeed(n) end) end
end)

-- Painel
comando({"commands", "cmds"}, "", "Abre a lista de comandos", function() abrirPainel("Comandos") end)
comando({"gui", "painel"}, "", "Abre o painel", function() abrirPainel() end)
comando({"prefix"}, "<simbolo>", "Troca o prefixo dos comandos", function(a)
	local novoPrefixo = tostring(a[1] or "")
	if #novoPrefixo ~= 1 or novoPrefixo:match("[%w%s]") then return avisar("Use um simbolo so, ex: . ou !") end
	PREFIXO = novoPrefixo
	avisar("Prefixo trocado para " .. PREFIXO)
end)

local function executar(texto)
	texto = (tostring(texto or ""):gsub("^%s+", ""):gsub("%s+$", ""))
	if string.sub(texto, 1, #PREFIXO) == PREFIXO then texto = string.sub(texto, #PREFIXO + 1) end
	local partes = {}
	for p in string.gmatch(texto, "%S+") do partes[#partes + 1] = p end
	if #partes == 0 then return end
	local nome = string.lower(table.remove(partes, 1))
	local reg = comandos[nome]
	if not reg then return avisar("Comando desconhecido: " .. nome) end
	local ok, erro = pcall(reg.acao, partes)
	if not ok then avisar("Erro: " .. tostring(erro)) end
end

-- Sugestoes: comandos cujo nome ou apelido comeca com o que foi digitado
local function sugerir(texto)
	texto = string.lower((tostring(texto or ""):match("^%s*(%S*)") or ""))
	if string.sub(texto, 1, #PREFIXO) == PREFIXO then texto = string.sub(texto, #PREFIXO + 1) end
	local achados = {}
	if texto == "" then return achados end
	for _, reg in ipairs(listaComandos) do
		for _, n in ipairs(reg.nomes) do
			if string.sub(n, 1, #texto) == texto then
				achados[#achados + 1] = {reg = reg, apelido = n}
				break
			end
		end
		if #achados >= 6 then break end
	end
	return achados
end

----------------------------------------------------------------------
-- Barra de comandos no centro da tela
----------------------------------------------------------------------
local faixa = novo("Frame", {
	Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0.5, 0, 0.5, -20), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = COR.painel, BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false,
}, tela)
novo("UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 205))}, faixa)
local linhaCima = novo("Frame", {Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COR.itemOn, BorderSizePixel = 0}, faixa)
local linhaBaixo = novo("Frame", {Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = COR.itemOn, BorderSizePixel = 0}, faixa)
local entradaBarra = novo("TextBox", {
	Size = UDim2.new(0, 300, 0.8, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1, Text = "", PlaceholderText = "comando", PlaceholderColor3 = COR.fraco,
	TextColor3 = COR.texto, Font = Enum.Font.Roboto, TextSize = 20, ClearTextOnFocus = false,
}, faixa)
local caixaSugestoes = novo("Frame", {
	Size = UDim2.new(0, 320, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.new(0.5, 0, 0, -6),
	AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1,
}, faixa)
novo("UIListLayout", {Padding = UDim.new(0, 3), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder}, caixaSugestoes)
local dica = novo("TextLabel", {
	Size = UDim2.new(0, 320, 0, 22), Position = UDim2.new(0.5, 0, 1, 6), AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = Color3.fromRGB(22, 14, 30), BackgroundTransparency = 0.3, Text = "", TextColor3 = COR.texto,
	Font = Enum.Font.GothamMedium, TextSize = 12, BorderSizePixel = 0, Visible = false, TextTruncate = Enum.TextTruncate.AtEnd,
}, faixa)
canto(dica)

local sugestoesAtuais = {}
local function atualizarSugestoes()
	for _, f in ipairs(caixaSugestoes:GetChildren()) do
		if f:IsA("GuiObject") then f:Destroy() end
	end
	sugestoesAtuais = sugerir(entradaBarra.Text)
	for i, sg in ipairs(sugestoesAtuais) do
		local b = novo("TextButton", {
			Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = COR.item, BackgroundTransparency = 0.3, BorderSizePixel = 0,
			Text = sg.apelido .. (sg.reg.args ~= "" and (" " .. sg.reg.args) or ""),
			TextColor3 = (i == 1) and COR.texto or COR.fraco, Font = Enum.Font.Roboto, TextSize = 17, LayoutOrder = -i,
		}, caixaSugestoes)
		canto(b)
		b.MouseButton1Click:Connect(function()
			entradaBarra.Text = sg.apelido .. " "
			entradaBarra:CaptureFocus()
			entradaBarra.CursorPosition = #entradaBarra.Text + 1
		end)
	end
	local primeiro = sugestoesAtuais[1]
	dica.Visible = primeiro ~= nil
	if primeiro then dica.Text = primeiro.reg.descricao end
end
ligar(entradaBarra:GetPropertyChangedSignal("Text"):Connect(function()
	-- Tab completa com a primeira sugestao
	if string.find(entradaBarra.Text, "\t", 1, true) then
		local limpo = (entradaBarra.Text:gsub("\t", ""))
		local primeiro = sugerir(limpo)[1]
		entradaBarra.Text = primeiro and (primeiro.apelido .. " ") or limpo
		entradaBarra.CursorPosition = #entradaBarra.Text + 1
		return
	end
	atualizarSugestoes()
end))

local function fecharBarra()
	local t = TweenService:Create(faixa, TweenInfo.new(0.15), {Size = UDim2.new(0, 0, 0, 40)})
	t:Play()
	task.delay(0.15, function()
		if not entradaBarra:IsFocused() then faixa.Visible = false end
	end)
end
local function abrirBarra()
	faixa.Size = UDim2.new(0, 0, 0, 40)
	faixa.Visible = true
	TweenService:Create(faixa, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {Size = UDim2.new(1, 0, 0, 40)}):Play()
	entradaBarra.Text = ""
	entradaBarra:CaptureFocus()
	task.wait()
	entradaBarra.Text = "" -- remove o simbolo do prefixo que acabou de ser digitado
end
ligar(entradaBarra.FocusLost:Connect(function(enter)
	local texto = entradaBarra.Text
	entradaBarra.Text = ""
	fecharBarra()
	if enter then task.spawn(executar, texto) end
end))
ligar(UserInputService.InputBegan:Connect(function(i, processado)
	if processado or i.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local ok, tecla = pcall(function() return UserInputService:GetStringForKeyCode(i.KeyCode) end)
	if (ok and tecla == PREFIXO) or (PREFIXO == ";" and i.KeyCode == Enum.KeyCode.Semicolon) then
		abrirBarra()
	end
end))
-- Comandos tambem funcionam pelo chat do jogo
ligar(LP.Chatted:Connect(function(msg)
	if string.sub(msg, 1, #PREFIXO) == PREFIXO then executar(msg) end
end))

----------------------------------------------------------------------
-- Montagem das abas
----------------------------------------------------------------------
-- Comandos
do
	local pg = criarAba("Comandos")
	botao(pg, "Abrir barra de comandos", abrirBarra)
	local busca = caixa(pg, "Procurar comando")
	local lista = novo("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, pg)
	novo("UIListLayout", {Padding = UDim.new(0, 4)}, lista)
	local function montar()
		for _, f in ipairs(lista:GetChildren()) do
			if f:IsA("GuiObject") then f:Destroy() end
		end
		local filtro = string.lower(busca.Text)
		for _, reg in ipairs(listaComandos) do
			local nomes = table.concat(reg.nomes, ", ")
			if filtro == "" or string.find(string.lower(nomes .. " " .. reg.descricao), filtro, 1, true) then
				local b = botao(lista, "", function()
					abrirBarra()
					entradaBarra.Text = reg.nome .. " "
					entradaBarra.CursorPosition = #entradaBarra.Text + 1
				end)
				b.Size = UDim2.new(1, -6, 0, 38)
				b.TextXAlignment = Enum.TextXAlignment.Left
				b.RichText = true
				b.TextWrapped = true
				b.Text = "<b>" .. PREFIXO .. nomes .. "</b> " .. reg.args:gsub("<", "&lt;"):gsub(">", "&gt;") .. "\n<font color=\"#A5A5B4\">" .. reg.descricao .. "</font>"
				novo("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 4)}, b)
			end
		end
	end
	montar()
	ligar(busca:GetPropertyChangedSignal("Text"):Connect(montar))
end

-- Movimento
do
	local pg = criarAba("Movimento")
	interruptor(pg, "voar", "Voar", acaoVoar)
	local cVoo = caixa(pg, "Velocidade do voo (padrao 60)")
	ligar(cVoo.FocusLost:Connect(function()
		local n = tonumber(cVoo.Text)
		if n then estado.velVoo = n; avisar("Velocidade do voo: " .. n) end
	end))
	interruptor(pg, "atravessar", "Atravessar paredes", acaoAtravessar)
	titulo(pg, "ANDAR E PULAR")
	local cVel = caixa(pg, "Velocidade ao andar (padrao 16)")
	botao(pg, "Aplicar velocidade", function() aplicarVelocidade(cVel.Text) end)
	local cPulo = caixa(pg, "Forca do pulo (padrao 50)")
	botao(pg, "Aplicar pulo", function() aplicarPulo(cPulo.Text) end)
end

-- Teleporte
do
	local pg = criarAba("Teleporte")
	titulo(pg, "PONTOS SALVOS")
	local cNome = caixa(pg, "Nome do ponto")
	botao(pg, "Salvar onde estou", function() salvarPonto(cNome.Text); cNome.Text = "" end)
	local listaPontos = novo("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, pg)
	novo("UIListLayout", {Padding = UDim.new(0, 4)}, listaPontos)
	atualizarPontos = function()
		for _, f in ipairs(listaPontos:GetChildren()) do
			if f:IsA("GuiObject") then f:Destroy() end
		end
		for _, p in ipairs(estado.pontos) do
			local linha = novo("Frame", {Size = UDim2.new(1, -6, 0, 28), BackgroundTransparency = 1}, listaPontos)
			local ir = botao(linha, "Ir: " .. p.nome, function() irAtePonto(p.nome) end)
			ir.Size = UDim2.new(1, -34, 1, 0)
			local del = botao(linha, "X", function() apagarPonto(p.nome) end)
			del.Size = UDim2.new(0, 30, 1, 0)
			del.Position = UDim2.new(1, -30, 0, 0)
		end
	end
	titulo(pg, "JOGADORES")
	local listaJog = novo("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, pg)
	novo("UIListLayout", {Padding = UDim.new(0, 4)}, listaJog)
	local function atualizarJogadores()
		for _, f in ipairs(listaJog:GetChildren()) do
			if f:IsA("GuiObject") then f:Destroy() end
		end
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP then
				botao(listaJog, p.DisplayName .. " (@" .. p.Name .. ")", function() irAteJogador(p.Name) end)
			end
		end
	end
	atualizarJogadores()
	ligar(Players.PlayerAdded:Connect(atualizarJogadores))
	ligar(Players.PlayerRemoving:Connect(function() task.defer(atualizarJogadores) end))
end

-- Visual
do
	local pg = criarAba("Visual")
	interruptor(pg, "esp", "Ver jogadores pelas paredes", acaoEsp)
	interruptor(pg, "claro", "Clarear o mapa", acaoClaro)
	titulo(pg, "OBSERVAR JOGADOR")
	local cVer = caixa(pg, "Nome do jogador")
	botao(pg, "Observar", function() observar(cVer.Text) end)
	botao(pg, "Voltar para mim", pararObservar)
end

-- Animacoes
do
	local pg = criarAba("Animacoes")
	local cId = caixa(pg, "Numero da animacao ou emote")
	botao(pg, "Tocar", function() tocarPorNumero(cId.Text) end)
	botao(pg, "Parar animacao", pararAnimacao)
	local cVelA = caixa(pg, "Velocidade da animacao (padrao 1)")
	ligar(cVelA.FocusLost:Connect(function()
		local n = tonumber(cVelA.Text)
		if n then
			velAnim = n
			if faixaAtual then pcall(function() faixaAtual:AdjustSpeed(n) end) end
		end
	end))
	titulo(pg, "BUSCAR NA LOJA")
	local cBusca = caixa(pg, "Buscar (deixe vazio para ver os populares)")
	local resultados
	local function mostrar(itens, pacotes)
		for _, f in ipairs(resultados:GetChildren()) do
			if f:IsA("GuiObject") then f:Destroy() end
		end
		if not itens then return avisar("A busca falhou") end
		if #itens == 0 then return avisar("Nada encontrado") end
		for _, it in ipairs(itens) do
			botao(resultados, tostring(it.Name), function()
				if pacotes then aplicarPacote(it.Id) else tocarPorNumero(it.Id) end
			end)
		end
	end
	botao(pg, "Buscar emotes", function() avisar("Buscando..."); mostrar(buscarLoja(cBusca.Text, false), false) end)
	botao(pg, "Buscar pacotes de animacao", function() avisar("Buscando..."); mostrar(buscarLoja(cBusca.Text, true), true) end)
	resultados = novo("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, pg)
	novo("UIListLayout", {Padding = UDim.new(0, 4)}, resultados)
end

mostrarAba("Comandos")
abrirPainel = function(aba)
	janela.Visible = true
	if aba then mostrarAba(aba) end
end

----------------------------------------------------------------------
-- Renascer, minimizar e fechar
----------------------------------------------------------------------
ligar(LP.CharacterAdded:Connect(function(c)
	local h = c:WaitForChild("Humanoid", 10)
	c:WaitForChild("HumanoidRootPart", 10)
	if not h then return end
	faixaAtual = nil
	if estado.velocidade then h.WalkSpeed = estado.velocidade end
	if estado.pulo then
		if h.UseJumpPower then h.JumpPower = estado.pulo else h.JumpHeight = estado.pulo / 7 end
	end
	if estado.voar then acaoVoar(true) end
	if estado.girar then acaoGirar(true) end
end))

ligar(btnMin.MouseButton1Click:Connect(function() janela.Visible = false end))
ligar(btnAbrir.MouseButton1Click:Connect(function() janela.Visible = not janela.Visible end))

local function fechar()
	for _, nome in ipairs({"voar", "atravessar", "esp", "claro"}) do
		if estado[nome] then
			estado[nome] = false
			pcall(interruptores[nome].acao, false)
		end
	end
	pararAnimacao()
	pcall(pararObservar)
	pcall(acaoGirar, false)
	if estado.xray then pcall(acaoXray, false) end
	for _, c in ipairs(conexoes) do pcall(function() c:Disconnect() end) end
	pcall(function() tela:Destroy() end)
	env.PainelUnificadoFechar = nil
end
env.PainelUnificadoFechar = fechar
ligar(btnFechar.MouseButton1Click:Connect(fechar))

avisar("Carregado. Tecla " .. PREFIXO .. " abre a barra de comandos; " .. PREFIXO .. "cmds mostra a lista.")

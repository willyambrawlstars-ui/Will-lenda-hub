-- WILL TRACKER v8 | by Will
-- Coloca o ID (ou nome), toca em IR PRO SERVIDOR DELE e ele
-- verifica e teleporta sozinho, em qualquer jogo. Delta.

repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer
local BROOKHAVEN_ID = 4924922222

-- carrega a Rayfield (tenta 3 vezes)
local Rayfield
for tentativa = 1, 3 do
	for _, url in ipairs({
		"https://sirius.menu/rayfield",
		"https://raw.githubusercontent.com/shlexware/Rayfield/main/source",
	}) do
		local ok, lib = pcall(function()
			return loadstring(game:HttpGet(url))()
		end)
		if ok and lib then Rayfield = lib break end
	end
	if Rayfield then break end
	task.wait(1)
end
if not Rayfield then
	warn("[Will Tracker] Nao consegui carregar a Rayfield. Executa de novo.")
	return
end

local Window = Rayfield:CreateWindow({
	Name = "Will Tracker | by Will",
	LoadingTitle = "Will Tracker",
	LoadingSubtitle = "by Will",
	Theme = "Amethyst",
	ConfigurationSaving = { Enabled = false },
	KeySystem = false,
})

local Tab = Window:CreateTab("Tracker", "radar")

-- ===== HTTP =====
local function requisicao(metodo, url, corpo)
	local req = (syn and syn.request) or http_request or request
	if req then
		local ok, res = pcall(req, {
			Url = url, Method = metodo,
			Headers = { ["Content-Type"] = "application/json" },
			Body = corpo,
		})
		if ok and res and res.Body then
			local ok2, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
			if ok2 then return data end
		end
	end
	if metodo == "POST" then
		local ok, res = pcall(function()
			return game:HttpPost(url, corpo, false, "application/json")
		end)
		if ok and res then
			local ok2, data = pcall(function() return HttpService:JSONDecode(res) end)
			if ok2 then return data end
		end
	else
		local ok, res = pcall(function() return game:HttpGet(url) end)
		if ok and res then
			local ok2, data = pcall(function() return HttpService:JSONDecode(res) end)
			if ok2 then return data end
		end
	end
	return nil
end

local function httpPost(url, tabela)
	return requisicao("POST", url, HttpService:JSONEncode(tabela))
end

local function httpGet(url)
	return requisicao("GET", url, nil)
end

-- ===== estado =====
local inputText = ""
local jogoInput = ""
local foundPlaceId, foundJobId = nil, nil
local ocupado = false

local statusPara = Tab:CreateParagraph({
	Title = "Status",
	Content = "Coloca o ID ou nome e toca em IR PRO SERVIDOR DELE",
})

local function setStatus(titulo, texto)
	pcall(function() statusPara:Set({ Title = titulo, Content = texto }) end)
	Rayfield:Notify({ Title = titulo, Content = texto, Duration = 5 })
end

Tab:CreateInput({
	Name = "ID ou nome do jogador",
	PlaceholderText = "ex: 123456789 ou nome dele",
	RemoveTextAfterFocusLost = false,
	Callback = function(text)
		inputText = text
		foundPlaceId, foundJobId = nil, nil
	end,
})

Tab:CreateInput({
	Name = "ID do jogo dele (vazio = jogo atual)",
	PlaceholderText = "ex: 4924922222 Brookhaven",
	RemoveTextAfterFocusLost = false,
	Callback = function(text)
		jogoInput = tostring(text or ""):gsub("%s+", "")
	end,
})

-- jogo onde procurar ele se a presenca nao confirmar:
-- o ID que o Will colocou, ou o jogo onde ele esta agora
local function placeEscolhido()
	return tonumber(jogoInput) or game.PlaceId
end

local function resolveUserId(input)
	input = tostring(input or ""):gsub("%s+", "")
	if input == "" then return nil end
	if tonumber(input) then return tonumber(input) end
	local data = httpPost("https://users.roblox.com/v1/usernames/users", {
		usernames = { input }, excludeBannedUsers = false,
	})
	if data and data.data and data.data[1] then
		return data.data[1].id, data.data[1].name
	end
	return nil
end

-- pega nome da conta e data de criacao pelo ID
local function infoDaConta(userId)
	local perfil = httpGet("https://users.roblox.com/v1/users/" .. userId)
	if not perfil or not perfil.name then
		return nil, "ID: " .. userId
	end
	local nome = perfil.displayName or perfil.name
	local linhas = {}
	if perfil.displayName and perfil.displayName ~= perfil.name then
		table.insert(linhas, "Nome: " .. perfil.displayName .. " (@" .. perfil.name .. ")")
	else
		table.insert(linhas, "Nome: @" .. perfil.name)
	end
	table.insert(linhas, "ID: " .. userId)
	if perfil.created then
		local ano, mes, dia = perfil.created:match("^(%d+)-(%d+)-(%d+)")
		if ano then
			ano, mes, dia = tonumber(ano), tonumber(mes), tonumber(dia)
			local dias = math.floor((os.time() - os.time({ year = ano, month = mes, day = dia, hour = 12 })) / 86400)
			local idade
			if dias >= 365 then
				idade = math.floor(dias / 365) .. " anos de conta"
			elseif dias >= 30 then
				idade = math.floor(dias / 30) .. " meses de conta"
			else
				idade = dias .. " dias de conta"
			end
			table.insert(linhas, string.format("Conta criada em: %02d/%02d/%d (%s)", dia, mes, ano, idade))
		end
	end
	if perfil.isBanned then
		table.insert(linhas, "Conta BANIDA")
	end
	return nome, table.concat(linhas, "\n")
end

-- nome do jogo que ele esta jogando
local function nomeDoJogo(p)
	if p.lastLocation and p.lastLocation ~= "" then
		return p.lastLocation
	end
	if p.universeId then
		local data = httpGet("https://games.roblox.com/v1/games?universeIds=" .. p.universeId)
		if data and data.data and data.data[1] and data.data[1].name then
			return data.data[1].name
		end
	end
	if p.placeId == BROOKHAVEN_ID then
		return "Brookhaven RP"
	end
	return "jogo oculto pela privacidade dele"
end

local function nomeDoPlace(placeId)
	if placeId == BROOKHAVEN_ID then return "Brookhaven RP" end
	local uni = httpGet("https://apis.roblox.com/universes/v1/places/" .. placeId .. "/universe")
	if uni and uni.universeId then
		local data = httpGet("https://games.roblox.com/v1/games?universeIds=" .. uni.universeId)
		if data and data.data and data.data[1] and data.data[1].name then
			return data.data[1].name
		end
	end
	return "PlaceId " .. placeId
end

local function pegarPresenca(userId)
	-- A presenca do Roblox pede conta logada e o Delta nao manda o
	-- login, entao tenta primeiro pelo espelho roproxy e depois direto.
	local respostaZero = nil
	for _, url in ipairs({
		"https://presence.roproxy.com/v1/presence/users",
		"https://presence.roblox.com/v1/presence/users",
	}) do
		local data = httpPost(url, { userIds = { userId } })
		local presenca = data and data.userPresences and data.userPresences[1]
		if presenca then
			-- sem login o Roblox costuma responder 0 (offline) mesmo
			-- com a pessoa jogando, entao guarda e tenta a outra rota
			if presenca.userPresenceType ~= 0 then
				return presenca
			end
			respostaZero = presenca
		end
		task.wait(0.3)
	end
	return respostaZero
end

-- procura ele nos servidores publicos de um jogo (sem ser amigo)
-- Compara a FOTO do avatar dele com as fotos dos jogadores de cada
-- servidor. Quando a foto bate, aquele e o servidor dele.
local function procurarNoJogo(userId, placeId)
	local thumb = httpGet("https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=" .. userId .. "&size=150x150&format=Png&isCircular=false")
	local fotoDele = thumb and thumb.data and thumb.data[1] and thumb.data[1].imageUrl
	if not fotoDele then return nil end
	local cursor = ""
	local servidoresVistos = 0
	for pagina = 1, 30 do
		local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Desc&limit=50"
		if cursor ~= "" then url = url .. "&cursor=" .. cursor end
		local data = httpGet(url)
		if not data or not data.data then break end
		-- junta os codigos de foto de todos os jogadores da pagina
		local tokenParaServidor = {}
		local tokens = {}
		for _, server in ipairs(data.data) do
			servidoresVistos = servidoresVistos + 1
			for _, t in ipairs(server.playerTokens or {}) do
				tokenParaServidor[t] = server
				table.insert(tokens, t)
			end
		end
		setStatus("Procurando nos servidores...", servidoresVistos .. " servidores verificados")
		-- pede as fotos em lotes de 100 e compara com a foto dele
		for inicio = 1, #tokens, 100 do
			local payload = {}
			for i = inicio, math.min(inicio + 99, #tokens) do
				local t = tokens[i]
				table.insert(payload, {
					format = "png",
					requestId = "0:" .. t .. ":AvatarHeadshot:150x150:png:regular",
					size = "150x150",
					targetId = 0,
					token = t,
					type = "AvatarHeadShot",
				})
			end
			local res = httpPost("https://thumbnails.roblox.com/v1/batch", payload)
			if res and res.data then
				for _, foto in ipairs(res.data) do
					if foto.imageUrl and foto.imageUrl == fotoDele then
						local t = foto.requestId and foto.requestId:match("^0:([^:]+):")
						if t and tokenParaServidor[t] then
							return tokenParaServidor[t]
						end
					end
				end
			end
			task.wait(0.15)
		end
		cursor = data.nextPageCursor or ""
		if cursor == "" then break end
		task.wait(0.3)
	end
	return nil
end

local function teleportar(placeId, jobId)
	setStatus("Teleportando...", "Indo pro servidor dele, espera")
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(placeId, jobId, LocalPlayer)
	end)
	if not ok then
		setStatus("Nao deu pra entrar", "Servidor cheio, privado ou fechado")
	end
	return ok
end

-- ===== VERIFICAR =====
Tab:CreateButton({
	Name = "VERIFICAR",
	Callback = function()
		if ocupado then return end
		ocupado = true
		foundPlaceId, foundJobId = nil, nil
		setStatus("Procurando...", "Espera um pouquinho")
		local userId, userName = resolveUserId(inputText)
		if not userId then
			setStatus("Nao encontrado", "Confere o ID ou nome do jogador")
			ocupado = false
			return
		end
		local nomePerfil, info = infoDaConta(userId)
		local nome = nomePerfil or userName or ("ID " .. userId)
		if userId == LocalPlayer.UserId then
			foundPlaceId, foundJobId = game.PlaceId, game.JobId
			setStatus(nome .. " esta ONLINE", info .. "\nStatus: ONLINE - JOGANDO\nJogo: " .. (game.PlaceId == BROOKHAVEN_ID and "Brookhaven RP" or ("PlaceId " .. game.PlaceId)) .. "\nID do servidor: " .. tostring(game.JobId))
			ocupado = false
			return
		end
		local p = pegarPresenca(userId)
		if not p or p.userPresenceType == 0 then
			-- presenca nao confirmou: procura ele no jogo antes
			-- de falar qualquer coisa (nunca afirma offline sem confirmar)
			local place = placeEscolhido()
			setStatus("Presenca nao confirmou...", "Procurando ele nos servidores de " .. nomeDoPlace(place))
			local server = procurarNoJogo(userId, place)
			if server then
				foundPlaceId, foundJobId = place, server.id
				setStatus(nome .. " esta ONLINE", info .. "\nStatus: ONLINE - JOGANDO\nJogo: " .. nomeDoPlace(place) .. "\nID do servidor: " .. tostring(server.id) .. "\nToca em IR PRO SERVIDOR DELE")
			else
				setStatus(nome, info .. "\nStatus: NAO CONFIRMADO\nNao achei ele nesse jogo. Pode estar offline, em outro jogo (coloca o ID do jogo dele no painel), em servidor privado ou com a privacidade fechada")
			end
		elseif p.userPresenceType == 2 then
			foundPlaceId, foundJobId = p.placeId, p.gameId
			if foundPlaceId and foundJobId then
				setStatus(nome .. " esta ONLINE", info .. "\nStatus: ONLINE - JOGANDO\nJogo: " .. nomeDoJogo(p) .. "\nID do servidor: " .. tostring(foundJobId) .. "\nToca em IR PRO SERVIDOR DELE")
			else
				setStatus(nome .. " esta ONLINE", info .. "\nStatus: ONLINE - JOGANDO\nJogo: " .. nomeDoJogo(p) .. "\nServidor oculto. Toca em IR que eu procuro nos servidores desse jogo")
			end
		elseif p.userPresenceType == 1 then
			setStatus(nome .. " esta ONLINE", info .. "\nStatus: ONLINE\nEle esta no Roblox, mas nao esta jogando agora")
		elseif p.userPresenceType == 3 then
			setStatus(nome .. " esta ONLINE", info .. "\nStatus: ONLINE - NO STUDIO\nCriando jogo no Roblox Studio")
		else
			setStatus(nome, info .. "\nStatus: NAO CONFIRMADO\nSe ele esta jogando, a privacidade dele esconde. Toca em IR que eu procuro nos servidores do jogo")
		end
		ocupado = false
	end,
})

-- ===== IR PRO SERVIDOR DELE (faz tudo sozinho) =====
Tab:CreateButton({
	Name = "IR PRO SERVIDOR DELE",
	Callback = function()
		if ocupado then return end
		-- ja achou antes? teleporta direto
		if foundPlaceId and foundJobId then
			teleportar(foundPlaceId, foundJobId)
			return
		end
		ocupado = true
		setStatus("Procurando ele...", "Espera um pouquinho")
		local userId, userName = resolveUserId(inputText)
		if not userId then
			setStatus("Nao encontrado", "Coloca o ID ou nome dele primeiro")
			ocupado = false
			return
		end
		local nome = userName or ("ID " .. userId)
		-- 1) tenta pela presenca (funciona se a privacidade dele deixar)
		local p = pegarPresenca(userId)
		if p and p.userPresenceType == 2 and p.placeId and p.gameId then
			foundPlaceId, foundJobId = p.placeId, p.gameId
			setStatus("Achei! " .. nome .. " esta jogando", (p.lastLocation or "") .. "\nID do servidor: " .. tostring(foundJobId))
			ocupado = false
			teleportar(foundPlaceId, foundJobId)
			return
		end
		-- 2) presenca oculta: varre os servidores publicos do jogo
		local place = placeEscolhido()
		setStatus("Status oculto, procurando...", "Varrendo servidores publicos de " .. nomeDoPlace(place))
		local server = procurarNoJogo(userId, place)
		ocupado = false
		if server then
			foundPlaceId, foundJobId = place, server.id
			setStatus("ACHEI ELE!", "Servidor com " .. tostring(server.playing) .. " jogadores\nID do servidor: " .. tostring(server.id))
			teleportar(foundPlaceId, foundJobId)
		elseif p and p.userPresenceType == 1 then
			setStatus(nome .. " esta ONLINE", "Mas nao esta jogando, nao tem servidor pra ir")
		elseif p and p.userPresenceType == 3 then
			setStatus(nome .. " esta no STUDIO", "Nao tem servidor pra ir")
		else
			setStatus("Nao achei ele", "Pode estar off, em outro jogo, servidor privado/cheio ou privacidade fechada")
		end
	end,
})

-- ===== ID do servidor: copiar / colar e ir =====
Tab:CreateButton({
	Name = "COPIAR ID DO SERVIDOR DELE",
	Callback = function()
		if not foundJobId then
			setStatus("Calma", "Procura ele primeiro pra eu achar o servidor")
			return
		end
		if setclipboard then
			setclipboard(tostring(foundJobId))
			setStatus("Copiado!", "ID do servidor dele: " .. tostring(foundJobId))
		else
			setStatus("ID do servidor dele", tostring(foundJobId))
		end
	end,
})

local serverIdInput = ""
Tab:CreateInput({
	Name = "Colar ID de um servidor",
	PlaceholderText = "cola o ID do servidor aqui",
	RemoveTextAfterFocusLost = false,
	Callback = function(text)
		serverIdInput = tostring(text or ""):gsub("%s+", "")
	end,
})

Tab:CreateButton({
	Name = "IR PRA ESSE SERVIDOR (ID colado)",
	Callback = function()
		if serverIdInput == "" then
			setStatus("Calma", "Cola o ID do servidor primeiro")
			return
		end
		foundPlaceId, foundJobId = placeEscolhido(), serverIdInput
		teleportar(foundPlaceId, foundJobId)
	end,
})

Tab:CreateButton({
	Name = "VER ID DO MEU SERVIDOR",
	Callback = function()
		local meu = game.JobId
		if meu == "" then
			setStatus("Meu servidor", "Voce esta em servidor privado ou Studio")
			return
		end
		if setclipboard then setclipboard(meu) end
		setStatus("ID do meu servidor (copiado)", meu)
	end,
})

-- ===== aviso quando entrar online =====
local watching = false
local watchSession = 0
local watchToggle
watchToggle = Tab:CreateToggle({
	Name = "Avisar quando ele entrar online",
	CurrentValue = false,
	Callback = function(state)
		watching = state
		watchSession = watchSession + 1
		local session = watchSession
		if not state then return end
		local userId, userName = resolveUserId(inputText)
		if not userId then
			watching = false
			pcall(function() watchToggle:Set(false) end)
			setStatus("Nao encontrado", "Coloca o ID ou nome antes de ligar o aviso")
			return
		end
		local nome = userName or ("ID " .. userId)
		setStatus("Vigiando " .. nome, "Te aviso quando ele entrar (verifico a cada 30s)")
		task.spawn(function()
			local lastType = nil
			while watching and session == watchSession do
				local p = pegarPresenca(userId)
				if p then
					local tipo = p.userPresenceType
					local deveAvisar = (lastType == nil and tipo ~= 0)
						or (lastType == 0 and tipo ~= 0)
						or (lastType ~= nil and lastType ~= 2 and tipo == 2)
					if deveAvisar then
						if tipo == 2 then
							foundPlaceId, foundJobId = p.placeId, p.gameId
							setStatus(nome .. " TA JOGANDO!", (p.lastLocation or "") .. "\nToca em IR PRO SERVIDOR DELE")
						else
							setStatus(nome .. " TA ONLINE!", "Ele ta no Roblox agora")
						end
					end
					lastType = tipo
				end
				task.wait(30)
			end
		end)
	end,
})

Tab:CreateButton({
	Name = "TESTAR COMIGO (meu ID)",
	Callback = function()
		setStatus("Testando com voce...", "ID " .. LocalPlayer.UserId)
		local jogoAtual = game.PlaceId == BROOKHAVEN_ID and "Brookhaven RP" or ("PlaceId " .. game.PlaceId)
		local p = pegarPresenca(LocalPlayer.UserId)
		if not p then
			setStatus("Voce esta JOGANDO " .. jogoAtual, "Confirmado aqui no jogo. A consulta de presenca deu erro, mas o VERIFICAR procura nos servidores do jogo mesmo assim")
		elseif p.userPresenceType == 2 then
			setStatus("Teste OK: voce esta JOGANDO", (p.lastLocation ~= "" and p.lastLocation) or jogoAtual)
		else
			setStatus("Voce esta JOGANDO " .. jogoAtual, "Confirmado aqui no jogo. A consulta respondeu tipo " .. tostring(p.userPresenceType) .. " (sem login ela esconde), mas o VERIFICAR procura nos servidores do jogo mesmo assim")
		end
	end,
})

Tab:CreateSection("Info")
Tab:CreateParagraph({
	Title = "Will Tracker by Will",
	Content = "Coloca o ID, toca em IR PRO SERVIDOR DELE e pronto. Se o servidor dele for privado, cheio ou a privacidade estiver fechada, o Roblox nao deixa entrar.",
})

TeleportService.TeleportInitFailed:Connect(function(player, result, message)
	if player == LocalPlayer then
		setStatus("Teleporte falhou", tostring(message))
	end
end)

Rayfield:Notify({
	Title = "Will Tracker v8",
	Content = "Painel aberto! Coloca o ID do jogador.",
	Duration = 5,
})

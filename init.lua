local license = ... or {}
if type(license) ~= 'table' then license = {} end
if license.Closet == nil then license.Closet = true end

local FORCE_REFRESH = false
local REPO_OWNER = 'candyzp'
local REPO_NAME = 'sdl-mod'
local REPO_BRANCH = 'bedwars-aether'

local cloneref = cloneref or function(obj)
	return obj
end

local function exists(path)
	local ok, data = pcall(readfile, path)
	return ok and type(data) == 'string' and data ~= ''
end

local function loadingParent()
	if gethui then
		local ok, gui = pcall(gethui)
		if ok and gui then return gui end
	end
	local ok, gui = pcall(function()
		return cloneref(game:GetService('CoreGui'))
	end)
	return ok and gui or nil
end

local isfile = isfile or function(file)
	local suc, res = pcall(function()
		return readfile(file)
	end)
	return suc and res ~= nil and res ~= ''
end

-- // Anti doble-ejecucion: si ya hay una carga en curso (<120s), ignora esta //
do
	local started = shared.AetherLoadingAt
	if type(started) == 'number' and os.clock() - started < 120 then
		return
	end
	shared.AetherLoadingAt = os.clock()
end

-- // Limpia GUIs huerfanas de ejecuciones anteriores (crash sin Uninject) //
pcall(function()
	local containers = {}
	if gethui then
		local ok, h = pcall(gethui)
		if ok and h then table.insert(containers, h) end
	end
	pcall(function() table.insert(containers, cloneref(game:GetService('CoreGui'))) end)
	pcall(function()
		local plr = cloneref(game:GetService('Players')).LocalPlayer
		if plr then table.insert(containers, plr:FindFirstChildOfClass('PlayerGui')) end
	end)
	for _, c in ipairs(containers) do
		if c then
			for _, g in ipairs(c:GetChildren()) do
				if g:IsA('ScreenGui') then
					local stale = g.Name == 'ReaperKeyAuth' or g.Name == 'UraniumLoading'
					if not stale then
						pcall(function() stale = g:GetAttribute('Uranium') == true end)
					end
					if stale and not (shared.vape and g == shared.vape.gui) then
						pcall(function() g:Destroy() end)
					end
				end
			end
		end
	end
end)

local _nativeDelFile = delfile
local function safeDelFile(file)
	if _nativeDelFile then
		pcall(_nativeDelFile, file)
		return
	end
	pcall(writefile, file, '__DELETED_MARKER__')
end

local function fileIsUsable(path)
	local ok, content = pcall(readfile, path)
	if not ok then return false end
	if not content or content == '' then return false end
	if content == '__DELETED_MARKER__' then return false end
	return true, content
end

local function cleanOldCache()
	for _, folder in ipairs({'Uranium/games', 'Uranium/guis', 'Uranium/libraries', 'Uranium/assets'}) do
		if isfolder(folder) then
			for _, f in ipairs(listfiles(folder)) do
				if f:find('loader') or f:find('init') or f:find('commit%.txt') then continue end
				if isfile(f) then
					local ok, c = pcall(readfile, f)
					if not ok or not c or c == '' or c == '__DELETED_MARKER__' then
						safeDelFile(f)
					elseif f:sub(-4) == '.lua' and not c:find('This watermark is used to delete the file if its cached', 1, true) then
						safeDelFile(f)
					end
				end
			end
		end
	end
end

if FORCE_REFRESH then
	cleanOldCache()
end

local function downloadFile(path, func)
	local usable, content = fileIsUsable(path)
	if usable and (not FORCE_REFRESH or path:find('commit%.txt') or path:find('profiles')) then
		return (func or readfile)(path)
	end
	local suc, res = pcall(function()
		local rel = select(1, path:gsub('^Uranium/', ''):gsub('^aetherv2/', ''))
		return game:HttpGet('https://raw.githubusercontent.com/'..REPO_OWNER..'/'..REPO_NAME..'/'..REPO_BRANCH..'/'..rel, true)
	end)
	if not suc or res == '404: Not Found' or type(res) ~= 'string' or #res == 0 then
		if usable then
			return (func or readfile)(path)
		end
		error(res or 'empty response')
	end
	if path:find('.lua') then
		res = '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n'..res
	end
	writefile(path, res)
	return (func or readfile)(path)
end

pcall(function()
	if not isfolder('Uranium/profiles') then makefolder('Uranium/profiles') end
	writefile('Uranium/profiles/commit.txt', REPO_BRANCH)
end)
pcall(function()
	if not isfolder('aetherv2/profiles') then makefolder('aetherv2/profiles') end
	writefile('aetherv2/profiles/commit.txt', REPO_BRANCH)
end)
-- // AUTO-UPDATE: sincroniza archivos cambiados segun el ultimo commit //
pcall(function()
	local body = game:HttpGet('https://raw.githubusercontent.com/candyzp/sdl-mod/bedwars-aether/cache.lua?t='..tostring(os.clock()), true)
	assert(type(body) == 'string' and #body > 50 and not body:find('^%s*404'), 'cache.lua missing')
	assert(loadstring(body, 'cache.lua'))()
end)

local function closeLoadingScreen()
	local screen = _G.UraniumLoadingScreen
	_G.UraniumLoadingScreen = nil
	_G.UraniumCloseLoadingScreen = nil
	_G.UraniumSetLoadingStatus = nil
	if typeof(screen) == 'Instance' then
		local tweenService = game:GetService('TweenService')
		local fade = TweenInfo.new(0.25)
		for _, object in screen:GetDescendants() do
			if object:IsA('ImageLabel') then
				pcall(function()
					tweenService:Create(object, fade, {ImageTransparency = 1}):Play()
				end)
			elseif object:IsA('Frame') then
				pcall(function()
					tweenService:Create(object, fade, {BackgroundTransparency = 1}):Play()
				end)
			end
		end
		task.delay(0.3, function()
			if screen then
				screen:Destroy()
			end
		end)
	end
end

local skipLoading = license.Closet == true
	or (exists('aetherv2/profiles/disableloading.txt') and readfile('aetherv2/profiles/disableloading.txt') == 'true')

if not skipLoading then
	local parent = loadingParent()
	if parent then
		local old = parent:FindFirstChild('UraniumLoading')
		if old then old:Destroy() end
		local screen = Instance.new('ScreenGui')
		screen.Name = 'UraniumLoading'
		screen.IgnoreGuiInset = true
		screen.ResetOnSpawn = false
		screen.DisplayOrder = 2147483647
		screen.Parent = parent

		local scrim = Instance.new('Frame')
		scrim.Name = 'Scrim'
		scrim.Size = UDim2.fromScale(1, 1)
		scrim.BackgroundColor3 = Color3.fromRGB(5, 7, 11)
		scrim.BackgroundTransparency = 0.18
		scrim.BorderSizePixel = 0
		scrim.Parent = screen

		local logo = Instance.new('TextLabel')
		logo.Name = 'Logo'
		logo.AnchorPoint = Vector2.new(0.5, 0.5)
		logo.Position = UDim2.fromScale(0.5, 0.5)
		logo.Size = UDim2.fromOffset(300, 70)
		logo.BackgroundTransparency = 1
		logo.Text = 'URANIUM'
		logo.TextColor3 = Color3.fromRGB(255, 255, 255)
		logo.TextSize = 36
		logo.FontFace = Font.fromEnum(Enum.Font.GothamBold)
		logo.TextTransparency = 1
		logo.Parent = scrim
		game:GetService('TweenService'):Create(logo, TweenInfo.new(0.4), {TextTransparency = 0}):Play()

		_G.UraniumLoadingScreen = screen
		_G.UraniumCloseLoadingScreen = closeLoadingScreen
		_G.UraniumSetLoadingStatus = function() end
		task.wait()
	end
end

-- Trae la ultima GUI solo si cambio (max 1 chequeo cada 10 min para cargar rapido)
pcall(function()
	local lastCheck = tonumber(readfile('aetherv2/profiles/gui_check.txt') or '') or 0
	if os.time() - lastCheck < 600 then return end
	local freshGui = game:HttpGet('https://raw.githubusercontent.com/candyzp/sdl-mod/bedwars-aether/guis/new.lua?t='..tostring(os.time()), true)
	if type(freshGui) == 'string' and #freshGui > 1000 and not freshGui:find('^%s*404') then
		local current = nil
		pcall(function() current = readfile('aetherv2/guis/new.lua') end)
		if type(current) == 'string' then
			current = current:gsub('^%-%-This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n', '')
		end
		if current ~= freshGui then
			if not isfolder('aetherv2/guis') then pcall(makefolder, 'aetherv2/guis') end
			pcall(writefile, 'aetherv2/guis/new.lua', '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n' .. freshGui)
		end
		pcall(writefile, 'aetherv2/profiles/gui_check.txt', tostring(os.time()))
	end
end)

local function fetchFresh(path, fallbackUrl)
	local urls = {}
	local fetch = shared.UraniumFetchSourceUrl
	if type(fetch) == 'function' then
		local fok, u = pcall(fetch, path)
		if fok and type(u) == 'string' and u ~= '' then table.insert(urls, u) end
	end
	table.insert(urls, fallbackUrl .. '?t=' .. tostring(os.time()))
	for _, url in ipairs(urls) do
		local ok, body = pcall(game.HttpGet, game, url, true)
		if ok and type(body) == 'string' and #body > 50 and not body:find('^%s*404') then
			return body
		end
	end
	return nil
end

local body = fetchFresh('main.lua', 'https://raw.githubusercontent.com/candyzp/sdl-mod/bedwars-aether/main.lua')
if body then
	writefile('aetherv2/main.lua', body)
elseif not exists('aetherv2/main.lua') then
	closeLoadingScreen()
	shared.AetherLoadingAt = nil
	error('Could not download aetherv2/main.lua')
end

local ok, result = pcall(function()
	return loadstring(readfile('aetherv2/main.lua'), 'main')(license)
end)
shared.AetherLoadingAt = nil
if not ok then
	closeLoadingScreen()
	error(result)
end


return result
-- Add capitalize function to string library if it doesn't exist
if not string.capitalize then
	function string.capitalize(str)
		if not str or str == "" or str == nil then
			return "Unknown"
		end
		return str:gsub("(%l)(%w*)", function(first, rest)
			return first:upper() .. rest
		end)
	end
end

if not BossCooldown then
	BossCooldown = {
		launchTime = 0,
		lastTick = 0,
		sort = 0,
		search = "",
		cooldown = {},
		widgets = {},
		window = nil,
	}
	BossCooldown.__index = BossCooldown
end

local widgets = {}

function BossCooldown.create()
	BossCooldown.launchTime = 0

	BossCooldown.sort = 0
	BossCooldown.lastTick = 0
	BossCooldown.search = ""

	BossCooldown.cooldown = {}
	BossCooldown.widgets = {}

	BossCooldown.window = openedWindows["bossButton"]

	if not BossCooldown.window then
		return
	end

	-- header (BossTrackingWidget.qml): menu, minimize, close (header-buttons in boss.otui)
	local contextMenuButton = BossCooldown.window:getChildById("contextMenuButton")
	contextMenuButton:setTooltip(tr("Show sorting options"))
	contextMenuButton.onClick = function(widget, mousePos)
		local pos = mousePos or g_window.getMousePosition()
		return onBossExtra(pos)
	end

	local cl = openedWindows["bossButton"]:recursiveGetChildById("clickablePanel")
	if cl then
		cl.onMouseWheel = scrollUIPanel
	end

	-- Set up the event handlers for the search text
	local searchText = BossCooldown.window.contentsPanel.searchText
	if searchText then
		-- Store original handlers
		BossCooldown.originalOnKeyPress = searchText.onKeyPress
		BossCooldown.originalOnTextChange = searchText.onTextChange

		-- Override onKeyPress to unbind movement keys immediately when typing
		searchText.onKeyPress = function(widget, keyCode, keyboardModifiers)
			-- Unbind movement keys when user starts typing
			local gameWalk = modules.game_walk
			if gameWalk then
				gameWalk.unbindWalkKey("W")
				gameWalk.unbindWalkKey("D")
				gameWalk.unbindWalkKey("S")
				gameWalk.unbindWalkKey("A")
				gameWalk.unbindWalkKey("E")
				gameWalk.unbindWalkKey("Q")
				gameWalk.unbindWalkKey("C")
				gameWalk.unbindWalkKey("Z")
				gameWalk.unbindTurnKey("Control+W")
				gameWalk.unbindTurnKey("Control+D")
				gameWalk.unbindTurnKey("Control+S")
				gameWalk.unbindTurnKey("Control+A")
			end

			-- Handle Escape key to clear focus and restore movement
			if keyCode == KeyEscape then
				-- Re-bind movement keys
				local gameWalk = modules.game_walk
				if gameWalk then
					gameWalk.bindWalkKey("W", North)
					gameWalk.bindWalkKey("D", East)
					gameWalk.bindWalkKey("S", South)
					gameWalk.bindWalkKey("A", West)
					gameWalk.bindWalkKey("E", NorthEast)
					gameWalk.bindWalkKey("Q", NorthWest)
					gameWalk.bindWalkKey("C", SouthEast)
					gameWalk.bindWalkKey("Z", SouthWest)
					gameWalk.bindTurnKey("Control+W", North)
					gameWalk.bindTurnKey("Control+D", East)
					gameWalk.bindTurnKey("Control+S", South)
					gameWalk.bindTurnKey("Control+A", West)
				end
				widget:clearFocus()
				return false
			end

			-- Call original handler if it exists
			if BossCooldown.originalOnKeyPress then
				return BossCooldown.originalOnKeyPress(widget, keyCode, keyboardModifiers)
			end
			return false
		end

		-- Set up focus change handler
		searchText.onFocusChange = onBossSearchFocusChange
	end
end

function BossCooldown:reset()
	BossCooldown.launchTime = g_clock.millis()

	BossCooldown.sort = 0
	BossCooldown.lastTick = 0
	BossCooldown.search = ""
	BossCooldown.cooldown = {}

	BossCooldown.widgets = {}

	BossCooldown:updateWindow()
end

-- once a second: filter by the search, redraw the time left and sort again when a boss changes kind
function BossCooldown:checkTicks()
	if self.lastTick - os.time() > 0 then
		return
	end

	local now = os.time()
	self.lastTick = now + 1

	local layout = self.window.contentsPanel.bosses:getLayout()
	local needUpdate = false
	layout:disableUpdates()
	for _, widget in ipairs(self.widgets) do
		widget:setVisible(self.search == "" or string.find(widget.name:lower(), self.search:lower(), 1, true) ~= nil)
		local kind = widget:refresh(now)
		if kind ~= widget.type then
			needUpdate = true
		end
		widget.type = kind
	end
	layout:enableUpdates()
	layout:update()
	if needUpdate then
		BossCooldown.sortWidgets(now)
		self.window.contentsPanel.bosses:reorderChildren(self.widgets)
	end
end

-- "Sort by cooldown" (bosses without one last) or "Sort by name"
function BossCooldown.sortWidgets(now)
	if BossCooldown.sort == 0 then
		table.sort(BossCooldown.widgets, function(a, b)
			local ka, kb = a:getSortKey(now), b:getSortKey(now)
			if ka == kb then
				return a.name < b.name
			end
			return ka < kb
		end)
	else
		table.sort(BossCooldown.widgets, function(a, b)
			return a.name < b.name
		end)
	end
end

-- one TibiaBossCooldownRow (data/styles/components/bosscooldownrow.otui) per boss of the last 0xBD
function BossCooldown:updateWindow()
	local contentsPanel = BossCooldown.window.contentsPanel

	BossCooldown.widgets = {}
	contentsPanel.bosses:destroyChildren()
	contentsPanel.searchText:setText("", false)

	-- BossTrackingWidget.qml: without a boss killed at least once, only the text and no search
	local any = #BossCooldown.cooldown > 0
	contentsPanel.searchText:setVisible(any)
	contentsPanel.noUnlockedBosses:setVisible(not any)

	local now = os.time()
	for _, info in ipairs(BossCooldown.cooldown) do
		local widget = g_ui.createWidget("TibiaBossCooldownRow", contentsPanel.bosses)
		local bossName = info.name
		if not bossName or bossName:trim() == "" then
			bossName = "Boss " .. (info.bossId or "Unknown")
		end
		bossName = string.capitalize(bossName)
		widget:setBoss(info.bossId, bossName, info.outfit)
		widget.type = widget:setCooldownEnd(info.cooldown)
		widget.name = bossName
		widget.bossId = info.bossId
		-- official requestOpenBosstiary(bossRaceId): the boss's entry
		widget.onClick = function()
			local cyclopedia = modules.game_cyclopedia
			if cyclopedia and cyclopedia.Cyclopedia and cyclopedia.Cyclopedia.openTrackedCreature then
				cyclopedia.show("bosstiary")
				cyclopedia.Cyclopedia.openTrackedCreature(1, info.bossId)
			elseif cyclopedia then
				cyclopedia.show("bosstiary")
			end
			return true
		end
		BossCooldown.widgets[#BossCooldown.widgets + 1] = widget
	end

	BossCooldown.sortWidgets(now)
	contentsPanel.bosses:reorderChildren(BossCooldown.widgets)
end

function BossCooldown:setupCooldown(cooldown)
	BossCooldown.cooldown = {}

	for i, cooldownData in pairs(cooldown) do
		local raceData = g_things.getRaceData(cooldownData.bossRaceId)

		local bossEntry = {
			bossId = cooldownData.bossRaceId,
			cooldown = cooldownData.cooldownTime,
			name = raceData and raceData.name or "",
			outfit = raceData and raceData.outfit or nil,
		}

		BossCooldown.cooldown[#BossCooldown.cooldown + 1] = bossEntry
	end

	BossCooldown.widgets = {}
	BossCooldown:updateWindow()
end

function checkBossSearch(text)
	if not text or #text <= 1 then
		BossCooldown.search = ""
	else
		BossCooldown.search = text
	end

	-- Immediately apply the search filter
	if BossCooldown.window and BossCooldown.window.contentsPanel and BossCooldown.window.contentsPanel.bosses then
		local layout = BossCooldown.window.contentsPanel.bosses:getLayout()
		if layout then
			layout:enableUpdates()
			for _, widget in ipairs(BossCooldown.widgets) do
				if BossCooldown.search == "" or string.find(widget.name:lower(), BossCooldown.search:lower(), 1, true) then
					widget:setVisible(true)
				else
					widget:setVisible(false)
				end
			end
			layout:disableUpdates()
			layout:update()
		end
	end
end

function onBossSearchFocusChange(widget, focused)
	if focused then
		-- When gaining focus, unbind movement keys
		local gameWalk = modules.game_walk
		if gameWalk then
			gameWalk.unbindWalkKey("W")
			gameWalk.unbindWalkKey("D")
			gameWalk.unbindWalkKey("S")
			gameWalk.unbindWalkKey("A")
			gameWalk.unbindWalkKey("E")
			gameWalk.unbindWalkKey("Q")
			gameWalk.unbindWalkKey("C")
			gameWalk.unbindWalkKey("Z")
			gameWalk.unbindTurnKey("Control+W")
			gameWalk.unbindTurnKey("Control+D")
			gameWalk.unbindTurnKey("Control+S")
			gameWalk.unbindTurnKey("Control+A")
		end
	else
		-- When losing focus, bind movement keys back
		local gameWalk = modules.game_walk
		if gameWalk then
			gameWalk.bindWalkKey("W", North)
			gameWalk.bindWalkKey("D", East)
			gameWalk.bindWalkKey("S", South)
			gameWalk.bindWalkKey("A", West)
			gameWalk.bindWalkKey("E", NorthEast)
			gameWalk.bindWalkKey("Q", NorthWest)
			gameWalk.bindWalkKey("C", SouthEast)
			gameWalk.bindWalkKey("Z", SouthWest)
			gameWalk.bindTurnKey("Control+W", North)
			gameWalk.bindTurnKey("Control+D", East)
			gameWalk.bindTurnKey("Control+S", South)
			gameWalk.bindTurnKey("Control+A", West)
		end
	end
end
function clearSearch()
	BossCooldown.search = ""
	BossCooldown.window.contentsPanel.searchText:setText("", false)
end

function onBossExtra(mousePosition)
	if cancelNextRelease then
		cancelNextRelease = false
		return false
	end

	local player = g_game.getLocalPlayer()
	if not player then
		return false
	end

	local sortByCooldown = BossCooldown.sort == 0
	local sortByName = BossCooldown.sort == 1

	local menu = g_ui.createWidget("PopupMenu")
	menu:setGameMenu(true)
	menu:addCheckBox(tr("Sort by cooldown"), sortByCooldown, function()
		BossCooldown.sort = 0
		BossCooldown:updateWindow()
	end)
	menu:addCheckBox(tr("Sort by name"), sortByName, function()
		BossCooldown.sort = 1
		BossCooldown:updateWindow()
	end)

	menu:display(mousePosition)
	return true
end

function toggleBossCDFocus(visible)
	local widget = BossCooldown.window:recursiveGetChildById("clickablePanel")
	if widget and visible then
		widget:setPhantom(true)
	elseif widget then
		widget:setPhantom(false)
		widget.onClick = function()
			modules.game_interface.toggleInternalFocus()
			toggleBossCDFocus(not visible)
		end
	end

	modules.game_interface.toggleFocus(visible, "bosscooldown")

	if visible then
		local text = BossCooldown.window.contentsPanel.searchText
		text:focus()
		-- Immediately unbind movement keys when search becomes active
		local gameWalk = modules.game_walk
		if gameWalk then
			gameWalk.unbindWalkKey("W")
			gameWalk.unbindWalkKey("D")
			gameWalk.unbindWalkKey("S")
			gameWalk.unbindWalkKey("A")
			gameWalk.unbindWalkKey("E")
			gameWalk.unbindWalkKey("Q")
			gameWalk.unbindWalkKey("C")
			gameWalk.unbindWalkKey("Z")
			gameWalk.unbindTurnKey("Control+W")
			gameWalk.unbindTurnKey("Control+D")
			gameWalk.unbindTurnKey("Control+S")
			gameWalk.unbindTurnKey("Control+A")
		end
	else
		-- Re-bind movement keys when search becomes inactive
		local gameWalk = modules.game_walk
		if gameWalk then
			gameWalk.bindWalkKey("W", North)
			gameWalk.bindWalkKey("D", East)
			gameWalk.bindWalkKey("S", South)
			gameWalk.bindWalkKey("A", West)
			gameWalk.bindWalkKey("E", NorthEast)
			gameWalk.bindWalkKey("Q", NorthWest)
			gameWalk.bindWalkKey("C", SouthEast)
			gameWalk.bindWalkKey("Z", SouthWest)
			gameWalk.bindTurnKey("Control+W", North)
			gameWalk.bindTurnKey("Control+D", East)
			gameWalk.bindTurnKey("Control+S", South)
			gameWalk.bindTurnKey("Control+A", West)
		end
		BossCooldown.window:setBorderWidth(0)
	end
end

function updateBossFocus()
	scheduleEvent(function()
		if not BossCooldown.window then
			return
		end
		local scrollBar = BossCooldown.window:recursiveGetChildById("miniwindowScrollBar")
		if not scrollBar then
			return
		end
		scrollBar:setValue(1)
	end, 1)
end

function BossCooldown:hasCooldown(raceId)
	for _, info in ipairs(BossCooldown.cooldown) do
		if info.bossId == raceId then
			return info.name, info.cooldown
		end
	end
	return "", -1
end

function BossCooldown:getCooldown(raceId)
	for _, widget in pairs(BossCooldown.widgets) do
		if widget.bossId == raceId and widget:getRemaining() > 0 then
			return widget.bossCooldown:getText()
		end
	end

	return ""
end

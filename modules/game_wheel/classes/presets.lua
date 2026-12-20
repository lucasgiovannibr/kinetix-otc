-- Presets of the Wheel of Destiny: create, rename, delete, import, export, save and load.
-- Split from wheelclass.lua; loaded right after it (see wheel.otmod).
local defaultExportString = WheelOfDestiny.defaultExportString
local normalizeEquipedGems = WheelOfDestiny.normalizeEquipedGems

local function checkValidName(text)
  for _, data in pairs(WheelOfDestiny.internalPreset) do
    if data.presetName == text then
      return false
    end
  end
  return #text > 1
end

-- "Current Preset:" and the name (two TibiaText side by side in SkillWheelDialog.qml)
local function updatePresetLabel(presetName)
  wheelWindow:getChildById("presetLabel"):setText(tr("Current Preset:") .. " " .. presetName)
end

-- buttons of the Manage Presets tab; dirty: the wheel has changes that are not in the current preset
local function setPresetButtons(dirty)
  local manage = wheelWindow:recursiveGetChildById("manage")
  local function set(id, enabled, reason)
    local button = manage:recursiveGetChildById(id)
    button:setEnabled(enabled)
    button:getParent():setTooltip(enabled and "" or reason)
  end
  set("applyPresetChanges", dirty, tr("You haven't made any changes in the Wheel of Destiny."))
  set("renamePreset", not dirty, "")
  set("deletePreset", #WheelOfDestiny.internalPreset > 1, tr("You cannot delete the last preset."))
end

function WheelOfDestiny.showNewPreset(createPreset)
  wheelWindow:hide()
  newPresetWindow:show()

  if not createPreset then
    selectedNewPresetRadio:selectWidget(newPresetWindow.contentPanel.import)
  else
    selectedNewPresetRadio:selectWidget(newPresetWindow.contentPanel.useEmpty)
  end

  newPresetWindow.contentPanel.presetName:clearText()
  newPresetWindow.contentPanel.presetCode:clearText()
  newPresetWindow.contentPanel.copyPreset:setText(tr("Copy preset '%s'", WheelOfDestiny.currentPreset.presetName))
end

function WheelOfDestiny.onImportConfig(base64Data)
  if not base64Data or base64Data == "" then
    return {}
  end

  base64Data = base64Data:gsub("-", "+"):gsub("_", "/")
  local remainder = #base64Data % 4
  if remainder > 0 then
    base64Data = base64Data .. string.rep("=", 4 - remainder)
  end

  -- Avoid invalid base64 code
  if not base64.isValidBase64(base64Data) then
    g_logger.debug(string.format("[WheelOfDestiny.onImportConfig]: Invalid base64 string: %s", base64Data))
    return {}
  end

  local decodedData = base64.decode(base64Data)
  local points = string.unpack_custom("I2", decodedData)

  local pointInvested = {}
  local equipedGems = {}

  local index = 3
	local usedPoints = 0

  local totalPoints = WheelOfDestiny.points

  local importMap = {
    -- TL (Green) - (Top -> Bot)
    15, 14, 9, 13, 8, 3, 7, 2, 1,
    -- TR (Red) - (Right -> Top)
    16, 17, 10, 18, 11, 4, 12, 5, 6,
    -- BR (Purple) - (Right -> Bot)
    22, 23, 28, 24, 29, 34, 30, 35, 36,
    -- BL (Blue) - (Left -> Bot)
    21, 20, 27, 19, 26, 33, 32, 25, 31
  }

  local unsortedPoints = {}
  while index <= #decodedData do
    local value = string.unpack_custom("I1", decodedData:sub(index, index))

    if totalPoints then
      if usedPoints + value > totalPoints then
        value = totalPoints - usedPoints
        if value < 0 then
          value = 0
        end
      end
    end

    table.insert(unsortedPoints, value)
    usedPoints = usedPoints + value 
    index = index + 1

    if index >= 39 then
      break
    end
  end

  for i = 1, 36 do
    pointInvested[i] = 0
  end

  for i, value in ipairs(unsortedPoints) do
    if importMap[i] then
      pointInvested[importMap[i]] = value
    end
  end

  while index <= #decodedData do
    local value = string.unpack_custom("I1", decodedData:sub(index, index))
    -- Convert 255 to -1 (255 means no gem in import format, -1 is used internally)
    -- Note: Gem ID 0 is valid and should not be converted!
    if value == 255 then
      value = -1
    end
    table.insert(equipedGems, value)
    index = index + 1
  end

  equipedGems = normalizeEquipedGems(equipedGems)

  if usedPoints > points then
    return {}
  end

  return { maxPoints = points, usedPoints = usedPoints, pointInvested = pointInvested, equipedGems = equipedGems }
end

function WheelOfDestiny.onImportPreset()
  -- Open the New Preset dialog with Import option pre-selected
  WheelOfDestiny.showNewPreset(false)
  -- Focus keyboard on the import code text field
  newPresetWindow.contentPanel.presetCode:focus()
end

function WheelOfDestiny.onExportPreset()
  if exportCodeWindow then
    exportCodeWindow:destroy()
    exportCodeWindow = nil
  end

  wheelWindow:hide()

  local codeButton = function()
    if exportCodeWindow then
      exportCodeWindow:destroy()
      exportCodeWindow = nil
    end

    wheelWindow:show()
    
    -- Generate and copy the export code to clipboard
    local exportCode = WheelOfDestiny.getExportCode(WheelOfDestiny.currentPreset)
    if exportCode and exportCode ~= "" then
      g_window.setClipboardText(exportCode)
      g_logger.debug(string.format("[WheelOfDestiny] Export code copied to clipboard: %s", exportCode))
    else
      g_logger.debug("[WheelOfDestiny] Failed to generate export code")
    end
    
    return true
  end

  local urlButton = function()
    if exportCodeWindow then
      exportCodeWindow:destroy()
      exportCodeWindow = nil
    end

    wheelWindow:show()
    local url = WheelOfDestiny.getExportUrl(WheelOfDestiny.currentPreset)
    if url ~= "" then
      g_window.setClipboardText(url)
    end
    return true
  end

  local cancelButton = function()
    if exportCodeWindow then
      exportCodeWindow:destroy()
      exportCodeWindow = nil
    end

    wheelWindow:show()
    return false
  end

  exportCodeWindow = displayGeneralBox(tr('Copy to Clipboard'), tr("Copy export code or URL of the planner to clipboard."),
    {
      { text=tr('Code'), callback=codeButton },
      { text=tr('URL'), callback=urlButton },
      { text=tr('Cancel'), callback=cancelButton }
    })
end

-- quick copy button of the footer (SkillWheelDialog.qml requestCopyExportCodeToClipboarClicked): the code of the
-- wheel as it is now, through the same path as the preset export, so it imports back to the same wheel
function WheelOfDestiny.onExportConfig()
  local preset = {
    availablePoints = (WheelOfDestiny.points or 0) + (WheelOfDestiny.extraGemPoints or 0) + (WheelOfDestiny.scrollPoints or 0),
    pointInvested = WheelOfDestiny.pointInvested or {},
    equipedGems = WheelOfDestiny.equipedGems
  }
  local code = WheelOfDestiny.getExportCode(preset, WheelOfDestiny.vocationId)
  if code ~= "" then
    g_window.setClipboardText(code)
  end
  return code
end

-- client.exe 15.40, wheelOfDestinyPlannerDirectUrl: the planner of the website opens with the export code
local PLANNER_URL = "https://www.tibia.com/community/?subtopic=wheelofdestinyplanner&code="

function WheelOfDestiny.getExportUrl(preset, vocationId)
  local code = WheelOfDestiny.getExportCode(preset, vocationId)
  if code == "" then
    return ""
  end
  -- "+", "/" and "=" of base64 have another meaning in an address
  return PLANNER_URL .. code:gsub("[^%w%-_%.~]", function(char)
    return string.format("%%%02X", char:byte())
  end)
end

-- vocationId (optional): the wheel vocation (1 to 5) of the code; without it, the local player's
function WheelOfDestiny.getExportCode(preset, vocationId)
  if not preset or table.empty(preset) then
    return ""
  end

  local points = preset.availablePoints
  local pointInvested = preset.pointInvested or {}
  local dataParts = {}

  local packedHeader = string.pack_custom("I2", points)
  if not packedHeader or packedHeader == "" then
      return ""
  end

  table.insert(dataParts, packedHeader)
  
  -- Export map: converts internal position to export position
  -- This is the INVERSE of importMap used in onImportConfig
  local exportMap = {
    -- TL (Green) - (Top -> Bot)
    15, 14, 9, 13, 8, 3, 7, 2, 1,
    -- TR (Red) - (Right -> Top)
    16, 17, 10, 18, 11, 4, 12, 5, 6,
    -- BR (Purple) - (Right -> Bot)
    22, 23, 28, 24, 29, 34, 30, 35, 36,
    -- BL (Blue) - (Left -> Bot)
    21, 20, 27, 19, 26, 33, 32, 25, 31
  }
  
  -- Convert internal pointInvested array to export order
  local exportPoints = {}
  for i = 1, 36 do
    exportPoints[i] = 0
  end
  
  for exportIndex, internalIndex in ipairs(exportMap) do
    exportPoints[exportIndex] = pointInvested[internalIndex] or 0
  end
  
  -- Pack the points in export order
  for _, value in ipairs(exportPoints) do
      local packedValue = string.pack_custom("I1", value)
      if packedValue and packedValue ~= "" then
          table.insert(dataParts, packedValue)
      end
  end

  -- gem of each vessel; 255 marks an empty one (gem id 0 is valid)
  for _, gemID in ipairs(normalizeEquipedGems(preset.equipedGems)) do
    table.insert(dataParts, string.pack_custom("I1", gemID < 0 and 255 or gemID))
  end

  local data = table.concat(dataParts)
  if not data or data == "" then
      return ""
  end

  local base64Data = base64.encode(data)
  local currentVocation = (vocationId and vocationId ~= 0) and vocationId or nil
  if not currentVocation then
    local player = g_game.getLocalPlayer()
    if not player then
      return ""
    end
    currentVocation = translateWheelVocation(player:getVocation())
  end
  return string.format("%s%s", getVocationSt(currentVocation), base64Data)
end

function WheelOfDestiny.onCancelConfig()
  wheelWindow:show(true)

  newPresetWindow:hide()
end

function WheelOfDestiny.validadeImportCode(code)
	if not code or code == "" or #code < 3 then
		return "Export code does not match a valid Wheel of Destiny."
	end

	local vocationString = code:sub(1, 2)
	local base64Data = code:sub(3)

	if vocationString ~= getVocationSt(WheelOfDestiny.vocationId) then
		return "Export code does not match the character's vocation."
	end

	-- Verify base64Data is not empty
	if not base64Data or base64Data == "" then
		return "Export code does not match a valid Wheel of Destiny."
	end

	local importResult = WheelOfDestiny.onImportConfig(base64Data)
	if not importResult or table.empty(importResult) then
		return "Export code does not match a valid Wheel of Destiny."
	end
	return ""
end

function WheelOfDestiny.onEditCode(text)
  selectedNewPresetRadio:selectWidget(newPresetWindow.contentPanel.import)

	local validate = WheelOfDestiny.validadeImportCode(text)
	if not string.empty(validate) then
      newPresetWindow.contentPanel.importTooltip:setVisible(true)
      newPresetWindow.contentPanel.importTooltip:setTooltip(tr(validate))
      newPresetWindow.contentPanel.ok:setEnabled(false)
      return
  end

  newPresetWindow.contentPanel.importTooltip:setVisible(false)
  
  -- Only enable OK button if both preset name is valid AND code is valid
  local presetName = newPresetWindow.contentPanel.presetName:getText()
  local nameValid = checkValidName(presetName)
  newPresetWindow.contentPanel.ok:setEnabled(nameValid)
end

function WheelOfDestiny.onEditName(text)
  newPresetWindow.contentPanel.presetNameTooltip:setVisible(not checkValidName(text))

	local checkName = checkValidName(text)
	local checkCode = string.empty(WheelOfDestiny.validadeImportCode(newPresetWindow.contentPanel.presetCode:getText()))
  local selectedOption = selectedNewPresetRadio:getSelectedWidget()
  
  -- Check if we have a valid code and name
  if selectedOption == newPresetWindow.contentPanel.import then
    newPresetWindow.contentPanel.ok:setEnabled(checkName and checkCode)
    return
  end

  newPresetWindow.contentPanel.ok:setEnabled(checkName)
	return
end

function WheelOfDestiny.onNewPresetSelectionChange()
  local selectedOption = selectedNewPresetRadio:getSelectedWidget()
  if not selectedOption then
    return true
  end

  local presetName = newPresetWindow.contentPanel.presetName:getText()
  local checkName = checkValidName(presetName)

  if selectedOption == newPresetWindow.contentPanel.import then
    local presetCode = newPresetWindow.contentPanel.presetCode:getText()
    local checkCode = string.empty(WheelOfDestiny.validadeImportCode(presetCode))
    newPresetWindow.contentPanel.ok:setEnabled(checkName and checkCode)
    return
  end

  newPresetWindow.contentPanel.ok:setEnabled(checkName)
end

function WheelOfDestiny.onConfirmCreatePreset()
  local selectedOption = selectedNewPresetRadio:getSelectedWidget()
  if not selectedOption then return true end

  local presetName = newPresetWindow.contentPanel.presetName:getText()
  if not checkValidName(presetName) then return end

  local dataCopy = nil

  if selectedOption == newPresetWindow.contentPanel.import then
    local presetCode = newPresetWindow.contentPanel.presetCode:getText()
    local vocationString = presetCode:sub(1, 2)
    if vocationString ~= getVocationSt(WheelOfDestiny.vocationId) then return end

    local base64Data = presetCode:sub(3)
    local loadedResult = WheelOfDestiny.onImportConfig(base64Data)
    if table.empty(loadedResult) then return end

    dataCopy = {
      presetName = presetName,
      availablePoints = loadedResult.maxPoints,
      usedPoints = loadedResult.usedPoints,
      pointInvested = loadedResult.pointInvested,
      equipedGems = loadedResult.equipedGems
    }

  elseif selectedOption == newPresetWindow.contentPanel.copyPreset then
    dataCopy = table.copy(WheelOfDestiny.currentPreset)
    dataCopy.presetName = presetName

  elseif selectedOption == newPresetWindow.contentPanel.useEmpty then
    local totalPoints = WheelOfDestiny.points + (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)
    dataCopy = {
      presetName = presetName,
      availablePoints = totalPoints,
      usedPoints = 0,
      pointInvested = table.reserve(36, 0),
      equipedGems = normalizeEquipedGems()
    }

  else
    return
  end

  wheelWindow:show(true)
  newPresetWindow:hide()
  
  -- When importing a preset, preserve the character's current gem equipment
  -- Only the skill point distribution should be imported
  -- Store current gems before they're cleared by resetWheel
  local currentEquipedGems = table.copy(WheelOfDestiny.equipedGems)
  local currentAtelierGems = WheelOfDestiny.atelierGems
  local currentBasicMods = WheelOfDestiny.basicModsUpgrade
  local currentSupremeMods = WheelOfDestiny.supremeModsUpgrade
  
  -- Replace imported gems with character's actual gems
  if selectedOption == newPresetWindow.contentPanel.import then
    dataCopy.equipedGems = currentEquipedGems
  end
  
  -- Create the preset (this sets it as current)
  WheelOfDestiny.createPreset(presetName, dataCopy)
  
  -- Save to JSON file
  WheelOfDestiny.saveWheelPresets()
  
  -- Now apply the preset data exactly like switching presets does
  -- This ensures proper UI reload
  local oldPoints = table.copy(dataCopy.pointInvested)
  local oldGems = table.copy(dataCopy.equipedGems)

  resetWheel(true)

  WheelOfDestiny.currentPreset.pointInvested = oldPoints
  WheelOfDestiny.currentPreset.equipedGems = oldGems
  
  -- Calculate base points from current character
  local basePoints = WheelOfDestiny.levelPoints or WheelOfDestiny.points or 0
  local pointsInvested = dataCopy.availablePoints - (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)
  
  -- Use basePoints to let create() calculate properly  -- Always use character's actual gem data, never from imported preset
  WheelOfDestiny.create(WheelOfDestiny.playerId, WheelOfDestiny.canView, WheelOfDestiny.changeState, WheelOfDestiny.vocationId, basePoints, WheelOfDestiny.scrollPoints, dataCopy.pointInvested, WheelOfDestiny.usedPromotionScrolls, dataCopy.equipedGems, currentAtelierGems, currentBasicMods, currentSupremeMods)
  
  -- Update gem atelier vessel panel after create() has set the new gems
  if gemAtelierWindow:isVisible() then
    GemAtelier.refresh()
  end
  
  -- Update preset label
  updatePresetLabel(presetName)
  
  local presetHotCopy = wheelWindow:recursiveGetChildById("hotCopy")
  if presetHotCopy then
    presetHotCopy.onClick = function() 
      WheelOfDestiny.onExportConfig()
    end
  end
  
  setPresetButtons(false)
  
  -- Switch to manage presets tab to show the new preset in the list
  toggleTabBarButtons('managePresetsButton')
  
  -- Rebuild preset list; the new preset is the current one
  scheduleEvent(function()
    WheelOfDestiny.configurePresets()
  end, 100)

end

function WheelOfDestiny.createPreset(presetName, dataCopy)
  WheelOfDestiny.currentPreset = dataCopy
  table.insert(WheelOfDestiny.internalPreset, dataCopy)
end

function WheelOfDestiny.changePresetName(newName)
  for _, data in pairs(WheelOfDestiny.internalPreset) do
    if data.presetName == WheelOfDestiny.currentPreset.presetName then
      data.presetName = newName
    end
  end
end

function WheelOfDestiny.onRenamePreset()
  wheelWindow:hide()
  renamePresetWindow:show()
  renamePresetWindow.contentPanel.presetName:setText(WheelOfDestiny.currentPreset.presetName)
  renamePresetWindow:grabMouse()
  renamePresetWindow:grabKeyboard()
end

function WheelOfDestiny.onPresetNameChange(text)
  local checkName = checkValidName(text)
  local selectedOption = selectedNewPresetRadio:getSelectedWidget()

  renamePresetWindow.contentPanel.presetNameTooltip:setVisible(not checkName)
  renamePresetWindow.contentPanel.ok:setEnabled(checkName)
end

function WheelOfDestiny.onConfirmRenamePreset(cancel)
  if cancel then
    renamePresetWindow:hide()
    wheelWindow:show(true)

    return
  end

  local newName = renamePresetWindow.contentPanel.presetName:getText()
  if not checkValidName(newName) then return end

  WheelOfDestiny.changePresetName(newName)
  WheelOfDestiny.currentPreset.presetName = newName
  renamePresetWindow:hide()
  wheelWindow:show(true)
  WheelOfDestiny.configurePresets()
  WheelOfDestiny.saveWheelPresets()
  wheelWindow:grabMouse()
  wheelWindow:grabKeyboard()
end

function WheelOfDestiny.onDeletePreset()
  if deletePresetWindow then
    deletePresetWindow:destroy()
  end

  wheelWindow:hide()

  local noOption = function()
    deletePresetWindow:destroy()
    deletePresetWindow = nil
    wheelWindow:show(true)

  end

  local yesOption = function()
    WheelOfDestiny.deletePreset()
    wheelWindow:show(true)
    deletePresetWindow:destroy()
    deletePresetWindow = nil
    WheelOfDestiny.configurePresets()
    -- the wheel shows the preset that took the place of the deleted one
    local presetPanel = wheelWindow:recursiveGetChildById("presetList")
    WheelOfDestiny.onPresetClick(presetPanel, presetPanel:getSelectedRow())
    WheelOfDestiny.saveWheelPresets()
  end

  local message = tr("Do you really want to delete the preset '%s'?", WheelOfDestiny.currentPreset.presetName)
  deletePresetWindow = displayGeneralBox(tr("Delete Preset"), message, {
    { text=tr("Yes"), callback=yesOption },
    { text=tr("No"), callback=noOption }
  })
end

function WheelOfDestiny.deletePreset()
  local currentPreset = WheelOfDestiny.currentPreset
  for i, data in pairs(WheelOfDestiny.internalPreset) do
    if data.presetName == currentPreset.presetName then
      table.remove(WheelOfDestiny.internalPreset, i)
      break
    end
  end

  WheelOfDestiny.currentPreset = WheelOfDestiny.internalPreset[1]
end

local configuringPresets = false

-- points spent by a preset: sum of what it invested in every slice
local function getSpentPoints(pointInvested)
	local spent = 0
	for _, value in pairs(pointInvested or {}) do
		spent = spent + (tonumber(value) or 0)
	end
	return spent
end

function WheelOfDestiny.configurePresets()
	if configuringPresets then
		return
	end
	
	configuringPresets = true
	local status, err = pcall(function()
		local presetPanel = wheelWindow:recursiveGetChildById("presetList")
		if not presetPanel then
			configuringPresets = false
			return
		end
		
		if not presetPanel:isVisible() then
			configuringPresets = false
			return
		end

		-- Load presets if not already loaded
		if table.empty(WheelOfDestiny.internalPreset) then
			WheelOfDestiny.loadWheelPresets()
		end

		presetPanel.onSelectionChange = nil
		presetPanel:clearData()

		table.sort(WheelOfDestiny.internalPreset, function(a, b)
			if not a or not a.presetName then return false end
			if not b or not b.presetName then return true end
			return a.presetName:lower() < b.presetName:lower()
		end)

		local current = WheelOfDestiny.currentPreset
		for _, data in ipairs(WheelOfDestiny.internalPreset) do
			local row = presetPanel:addRow({ data.presetName or "Unknown", tostring(getSpentPoints(data.pointInvested)) })
			row.presetData = data
			if current and current.presetName == data.presetName then
				presetPanel:selectRow(row)
			end
		end

		-- only a choice of the player loads a preset; selecting the current one above does not
		presetPanel.onSelectionChange = WheelOfDestiny.onPreparePresetClick
	end)
	
	configuringPresets = false
	
	if not status then
		g_logger.error("[WheelOfDestiny] preset list: " .. tostring(err))
	end
end

function WheelOfDestiny.onPreparePresetClick(list, selection, oldSelection)
  if not selection or not selection.presetData then
    return
  end
  
  if not oldSelection or not oldSelection.presetData then
    WheelOfDestiny.onPresetClick(list, selection, oldSelection)
    return
  end

  local pointsArray = oldSelection.presetData.pointInvested or {}
	local isEqual = table.compare(pointsArray, WheelOfDestiny.pointInvested)

  if isEqual then
    WheelOfDestiny.onPresetClick(list, selection, oldSelection)
    return
  end

  -- Inform that has currently unsaved changes
  if checkSavePresetWindow then
    checkSavePresetWindow:destroy()
  end

  wheelWindow:hide()
  local chosen = selection.presetData

  local yesOption = function()
    if checkSavePresetWindow then
      checkSavePresetWindow:destroy()
      checkSavePresetWindow = nil
    end

    wheelWindow:show(true)
    wheelWindow:grabMouse()
    wheelWindow:grabKeyboard()

    -- saves the old preset and activates the chosen one. Nothing is sent here: the server answers an Apply with the
    -- wheel it has, and that would bring the old preset back. updateCurrentPreset rebuilds the rows of the list.
    WheelOfDestiny.updateCurrentPreset()
    WheelOfDestiny.saveWheelPresets()
    WheelOfDestiny.onPresetClick(list, { presetData = chosen })
    return true
  end

  local noOption = function()
    if checkSavePresetWindow then
      checkSavePresetWindow:destroy()
      checkSavePresetWindow = nil
    end

    wheelWindow:show(true)
    wheelWindow:grabMouse()
    wheelWindow:grabKeyboard()

    WheelOfDestiny.onPresetClick(list, { presetData = chosen })
    return false
  end

  local message = tr("You have not saved the changes you made to preset '%s'.\nDo you want to save your current changes and activate the preset?", WheelOfDestiny.currentPreset.presetName)
  checkSavePresetWindow = displayGeneralBox(tr("Save?"), message, {
    { text=tr("Yes"), callback=yesOption },
    { text=tr("No"), callback=noOption }
  })
end

function WheelOfDestiny.onPresetClick(list, selection, oldSelection)
	if not selection then
		return
	end
	
	if not selection.presetData then
		return
	end
	
	-- create() below rebuilds the list: keep the data of the row
	local presetData = selection.presetData
	
  local player = g_game.getLocalPlayer()
  if player and not player:hasState(PlayerStates.Pz) then
    local managePresetsButton = wheelWindow.mainPanel.wheelMenu.info.presetTabBar:getChildById('managePresetsButton')
    toggleTabBarButtons('informationButton')
    managePresetsButton:setEnabled(false)
    return
  end

  WheelOfDestiny.currentPreset = presetData

  updatePresetLabel(presetData.presetName)

  local presetHotCopy = wheelWindow:recursiveGetChildById("hotCopy")
  presetHotCopy.onClick = function() 
    WheelOfDestiny.onExportConfig()
  end

  setPresetButtons(false)

  local oldPoints = table.copy(WheelOfDestiny.currentPreset.pointInvested)
  local oldGems = table.copy(WheelOfDestiny.currentPreset.equipedGems)

  resetWheel(true)

  WheelOfDestiny.currentPreset.pointInvested = oldPoints
  WheelOfDestiny.currentPreset.equipedGems = oldGems
  local pointsInvested = presetData.availablePoints - (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)

  WheelOfDestiny.create(WheelOfDestiny.playerId, WheelOfDestiny.canView, WheelOfDestiny.changeState, WheelOfDestiny.vocationId, pointsInvested, WheelOfDestiny.scrollPoints, presetData.pointInvested, WheelOfDestiny.usedPromotionScrolls, presetData.equipedGems, WheelOfDestiny.atelierGems, WheelOfDestiny.basicModsUpgrade, WheelOfDestiny.supremeModsUpgrade)
  
  -- Update gem atelier vessel panel after create() has set the new gems
  if gemAtelierWindow:isVisible() then
    GemAtelier.refresh()
  end
end

function WheelOfDestiny.determinateCurrentPreset()
	local localGems = normalizeEquipedGems(WheelOfDestiny.equipedGems)

	-- the preset in use comes first: two presets can hold the same points (a copy of the current one)
	local candidates = {}
	for _, data in ipairs(WheelOfDestiny.internalPreset) do
		table.insert(candidates, data == WheelOfDestiny.currentPreset and 1 or #candidates + 1, data)
	end
	for _, data in ipairs(candidates) do
		local pointsArray = data.pointInvested
		local gemsArray = data.equipedGems

		if table.compare(pointsArray, WheelOfDestiny.pointInvested) and table.compare(gemsArray, localGems) then
			WheelOfDestiny.currentPreset = data
			updatePresetLabel(data.presetName)

			local presetHotCopy = wheelWindow:recursiveGetChildById("hotCopy")
			presetHotCopy.onClick = function() 
				WheelOfDestiny.onExportConfig()
			end

			return
		end
	end

	-- If no matching preset found, initialize to first preset
	if not WheelOfDestiny.currentPreset or table.empty(WheelOfDestiny.currentPreset) then
		if not table.empty(WheelOfDestiny.internalPreset) then
			WheelOfDestiny.currentPreset = WheelOfDestiny.internalPreset[1]
			updatePresetLabel(WheelOfDestiny.currentPreset.presetName)
		end
	end
end

function WheelOfDestiny.updateCurrentPreset()
	if not WheelOfDestiny.currentPreset then
		return
	end

	local player = g_game.getLocalPlayer()
	if not player then
		return
	end

	-- a copy: the wheel changes its own table while points are added, and the preset only changes when it is saved
	WheelOfDestiny.currentPreset.pointInvested = table.copy(WheelOfDestiny.pointInvested or {})
	WheelOfDestiny.currentPreset.equipedGems = normalizeEquipedGems(WheelOfDestiny.equipedGems)
	WheelOfDestiny.currentPreset.usedPoints = WheelOfDestiny.usedPoints or 0

  local points = WheelOfDestiny.points or 0
  local extraGemPoints = WheelOfDestiny.extraGemPoints or 0
  local scrollPoints = WheelOfDestiny.scrollPoints or 0
  local totalPoints = points + (extraGemPoints + scrollPoints)
	WheelOfDestiny.currentPreset.availablePoints = totalPoints

  WheelOfDestiny.currentPreset.extraGemPoints = extraGemPoints
  WheelOfDestiny.currentPreset.presetName = WheelOfDestiny.currentPreset.presetName or "Default-Preset"

	for i, data in pairs(WheelOfDestiny.internalPreset) do
		if data.presetName == WheelOfDestiny.currentPreset.presetName then
			WheelOfDestiny.internalPreset[i] = WheelOfDestiny.currentPreset
			break
		end
	end

	-- Update displayed data
	setPresetButtons(false)
	WheelOfDestiny.configurePresets()
end

-- Live update of the Points column of the active preset while points are being added or removed,
-- without rebuilding the whole list (the saved value is redrawn by configurePresets on Apply).
function WheelOfDestiny.refreshActivePresetPoints()
	local presetPanel = wheelWindow and wheelWindow:recursiveGetChildById("presetList")
	local current = WheelOfDestiny.currentPreset
	if not presetPanel or not current or not current.presetName then
		return
	end

	local row = presetPanel:getSelectedRow()
	if row and row.presetData and row.presetData.presetName == current.presetName then
		row:getChildByIndex(2):setText(tostring(getSpentPoints(WheelOfDestiny.pointInvested)))
	end
end

function WheelOfDestiny.checkApplyButton()
	WheelOfDestiny.refreshActivePresetPoints()
	local pointsArray = WheelOfDestiny.currentPreset.pointInvested or {}
	local hasChanges = table.compare(pointsArray, WheelOfDestiny.pointInvested)

	-- Preset buttons
	setPresetButtons(not hasChanges)

	-- Footer buttons
	WheelOfDestiny.updateFooterButtons()
end

function WheelOfDestiny.loadWheelPresets()
	WheelOfDestiny.externalPreset = {}
	WheelOfDestiny.internalPreset = {}

	local player = g_game.getLocalPlayer()
	if not player then
		return false
	end

	local playerVocation = translateWheelVocation(player:getVocation())
	local defaultData = { presets = {{ exportString = defaultExportString[playerVocation], name = "Default-Preset" }}} -- default data

	local file = "/characterdata/" .. player:getId() .. "/wheelOfDestiny.json"
	
	if g_resources.fileExists(file) then
		local status, result = pcall(function()
			return json.decode(g_resources.readFileContents(file))
		end)

		if not status then
			WheelOfDestiny.externalPreset = defaultData
			WheelOfDestiny.generateInternalPreset()
			return false
		end

    if result["presets"] == nil or #result["presets"] == 0 then
      WheelOfDestiny.externalPreset = defaultData
    else
		  WheelOfDestiny.externalPreset = result
    end
	else
		WheelOfDestiny.externalPreset = defaultData
	end

	-- Validate preset structure
	WheelOfDestiny.generateInternalPreset()
	return true
end

function WheelOfDestiny.generateInternalPreset()
  local player = g_game.getLocalPlayer()
  if not player then
    return
  end
  
  local playerVocation = translateWheelVocation(player:getVocation())

  
	for k, v in pairs(WheelOfDestiny.externalPreset.presets) do
		repeat
		local codeString = v["exportString"]
		local vocationString = codeString:sub(1, 2)
		local base64Data = codeString:sub(3)
		local data = WheelOfDestiny.onImportConfig(base64Data)

		-- Invalid data
		if table.empty(data) or vocationString ~= getVocationSt(playerVocation) then
			table.remove(WheelOfDestiny.externalPreset.presets, k)
      break
		end

		g_logger.debug(string.format("[WheelPresets] Adding preset '%s' with %d points", v.name, data.maxPoints))
		table.insert(WheelOfDestiny.internalPreset, { presetName = v.name, availablePoints = data.maxPoints, usedPoints = data.usedPoints, pointInvested = data.pointInvested, equipedGems = data.equipedGems })

    until true
  end
end

function WheelOfDestiny.saveWheelPresets()
  local player = g_game.getLocalPlayer()
  if not player then
    return false
  end

  if table.empty(WheelOfDestiny.internalPreset) then
    return false
  end

  local savedData = {}
  savedData.presets = {}

  for _, preset in pairs(WheelOfDestiny.internalPreset) do
    local exportStr = WheelOfDestiny.getExportCode(preset)
    if not string.empty(exportStr) and #exportStr < 10 then
      exportStr = defaultExportString[translateWheelVocation(player:getVocation())]
    end

    if not string.empty(exportStr) then
      table.insert(savedData.presets, { exportString = exportStr, name = preset.presetName })
    end
  end

  local directory = "/characterdata/" .. player:getId()
  local file = directory .. "/wheelOfDestiny.json"
  
  
  -- Ensure directory exists
  if not g_resources.directoryExists(directory) then
    local success = g_resources.makeDir(directory)
  else
  end

  local status, result = pcall(function() return json.encode(savedData, 2) end)
  if not status then
    return false
  end

  if result:len() > 100 * 1024 * 1024 then
    return false
  end

  g_resources.writeFileContents(file, result)
  return true
end

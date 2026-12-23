-- Presets of the Wheel of Destiny: create, rename, delete, import, export, save and load.
-- Split from wheelclass.lua; loaded right after it (see wheel.otmod).
local normalizeEquipedGems = WheelOfDestiny.normalizeEquipedGems

-- limits of the official client (client.exe 15.40, 1404afe90 and 1404b0980)
WheelOfDestiny.MAX_PRESETS = 10
WheelOfDestiny.DEFAULT_PRESET = "Default-Preset"

local function checkValidName(text)
  for _, data in pairs(WheelOfDestiny.internalPreset) do
    if data.presetName == text then
      return false
    end
  end
  return text:trim() ~= ""
end

-- "Current Preset:" and the name (two TibiaText side by side in SkillWheelDialog.qml), only while there is a name
local function updatePresetLabel(presetName)
  local label = wheelWindow:getChildById("presetLabel")
  local visible = WheelOfDestiny.isLocalPlayer ~= false and not WheelOfDestiny.isPreview and
    presetName ~= nil and presetName ~= ""
  label:setVisible(visible)
  label:setText(visible and tr("Current Preset:") .. " " .. presetName or "")
end

local function samePoints(first, second)
  for i = 1, #WheelNodes do
    if (first[i] or 0) ~= (second[i] or 0) then
      return false
    end
  end
  return true
end

-- how many vessels hold another gem
local function gemDifferences(first, second)
  local count = 0
  first, second = normalizeEquipedGems(first), normalizeEquipedGems(second)
  for i, gem in ipairs(first) do
    if gem ~= second[i] then
      count = count + 1
    end
  end
  return count
end

-- the wheel on the screen has changes, of points or of gems, that are not in the current preset
function WheelOfDestiny.isPresetDirty()
  local preset = WheelOfDestiny.currentPreset
  if not preset or not preset.presetName then
    return false
  end
  return not samePoints(preset.pointInvested or {}, WheelOfDestiny.pointInvested) or
    gemDifferences(preset.equipedGems, WheelOfDestiny.equipedGems) > 0
end

-- buttons of the Manage Presets tab (SkillWheelPage.qml managePresetsComponent)
local function setPresetButtons(dirty)
  local manage = wheelWindow:recursiveGetChildById("manage")
  local function set(id, enabled, reason, tooltip)
    local button = manage:recursiveGetChildById(id)
    button:setEnabled(enabled)
    button:getParent():setTooltip(enabled and (tooltip or "") or reason)
  end
  local more = #WheelOfDestiny.internalPreset < WheelOfDestiny.MAX_PRESETS
  local full = tr("You have reached the maximum number of presets.")
  set("new", more, full)
  set("import", more, full)
  set("applyPresetChanges", dirty, tr("You haven't made any changes in the Wheel of Destiny."),
    tr("Any changes made to the current preset will be saved and the changed preset will be activated."))
  set("renamePreset", not dirty, "")
  set("deletePreset", #WheelOfDestiny.internalPreset > 1, tr("You cannot delete the last preset."))
end

-- ---------------------------------------------------------------- presets and gems

-- the preset file and the export codes keep the mods of the gem of each vessel: the numbers of the gems change when
-- one of them is dismantled
local function modsOfGems(equipedGems)
  local mods = {}
  for vessel, id in ipairs(normalizeEquipedGems(equipedGems)) do
    local gem = GemAtelier.getGemDataById(id)
    if gem then
      mods[vessel] = {
        gem.lesserBonus,
        gem.gemType >= 1 and gem.regularBonus or nil,
        gem.gemType >= 2 and gem.supremeBonus or nil
      }
    end
  end
  return mods
end

local function gemHasMods(gem, mods)
  local quality = mods[3] and 2 or mods[2] and 1 or 0
  return gem.gemType == quality and gem.lesserBonus == mods[1] and
    (quality < 1 or gem.regularBonus == mods[2]) and (quality < 2 or gem.supremeBonus == mods[3])
end

-- the player's gems with these mods; the gem the vessel has now comes first when two are alike.
-- Returns the gems and whether every one was found.
local function gemsOfMods(mods)
  local gems, used, complete = normalizeEquipedGems(), {}, true
  local current = normalizeEquipedGems(WheelOfDestiny.equipedGems)
  local function take(vessel, gem)
    gems[vessel] = gem.gemID
    used[gem.gemID] = true
  end
  for vessel, quality in ipairs(GemVessels.QUALITY) do
    local gem = GemAtelier.getGemDataById(current[vessel])
    if mods[vessel] and gem and gem.gemType == quality and gemHasMods(gem, mods[vessel]) then
      take(vessel, gem)
    end
  end
  for vessel, quality in ipairs(GemVessels.QUALITY) do
    if mods[vessel] and gems[vessel] < 0 then
      for _, gem in ipairs(WheelOfDestiny.atelierGems or {}) do
        if not used[gem.gemID] and gem.gemType == quality and gemHasMods(gem, mods[vessel]) then
          take(vessel, gem)
          break
        end
      end
      complete = complete and gems[vessel] >= 0
    end
  end
  return gems, complete
end

-- gems given by number (presets written before the official format): only the ones that exist and fit
local function existingGems(ids)
  local gems, complete = normalizeEquipedGems(ids), true
  for vessel, id in ipairs(gems) do
    local gem = GemAtelier.getGemDataById(id)
    if id >= 0 and (not gem or gem.gemType ~= GemVessels.QUALITY[vessel]) then
      gems[vessel], complete = -1, false
    end
  end
  return gems, complete
end

-- ---------------------------------------------------------------- valid points

-- every slice with points has a path of full slices to the centre, and none has more than it takes
function WheelOfDestiny.isValidDistribution(points)
  local reached, changed = {}, true
  while changed do
    changed = false
    for index = 1, #WheelNodes do
      if not reached[index] and (points[index] or 0) > 0 then
        local maximum = WheelBonus[index - 1].maxPoints
        local open = maximum == 50 or #WheelNodes[index].connecteds == 0
        for _, id in ipairs(WheelNodes[index].connecteds) do
          open = open or (reached[id] and points[id] >= WheelBonus[id - 1].maxPoints)
        end
        if points[index] > maximum then
          return false
        end
        if open then
          reached[index], changed = true, true
        end
      end
    end
  end
  for index = 1, #WheelNodes do
    if (points[index] or 0) > 0 and not reached[index] then
      return false
    end
  end
  return true
end

local function getSpentPoints(pointInvested)
  local spent = 0
  for _, value in pairs(pointInvested or {}) do
    spent = spent + (tonumber(value) or 0)
  end
  return spent
end

-- Takes points out until the total fits (client.exe 140e86300): first from the slices that are not full, then from the
-- full ones that no other slice depends on.
-- ASSUMED(15.40): the order in which the client looks at the slices was not read; here the outer ones come first.
function WheelOfDestiny.fitPoints(points, total)
  points = table.copy(points)
  local order = {}
  for index = 1, #WheelNodes do
    order[index] = index
  end
  table.sort(order, function(a, b)
    local first, second = WheelBonus[a - 1].maxPoints, WheelBonus[b - 1].maxPoints
    if first ~= second then
      return first > second
    end
    return a < b
  end)

  local over = getSpentPoints(points) - total
  for _, full in ipairs({ false, true }) do
    local changed = true
    while over > 0 and changed do
      changed = false
      for _, index in ipairs(order) do
        local value = points[index] or 0
        if over > 0 and value > 0 and (value >= WheelBonus[index - 1].maxPoints) == full then
          local removed = math.min(over, value)
          points[index] = value - removed
          if WheelOfDestiny.isValidDistribution(points) then
            over = over - removed
            changed = true
          else
            points[index] = value
          end
        end
      end
    end
  end
  return points
end

function WheelOfDestiny.getTotalPoints()
  return (WheelOfDestiny.points or 0) + (WheelOfDestiny.extraGemPoints or 0) + (WheelOfDestiny.scrollPoints or 0)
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
  newPresetWindow.contentPanel.copyPreset:setText(tr("Copy preset '%s'", WheelOfDestiny.currentPreset.presetName or ""))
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
    }, nil, cancelButton)
end

-- quick copy button of the footer (SkillWheelDialog.qml requestCopyExportCodeToClipboarClicked): the code of the
-- wheel as it is now, through the same path as the preset export, so it imports back to the same wheel
function WheelOfDestiny.onExportConfig()
  local preset = {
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
  return PLANNER_URL .. code
end

-- vocationId (optional): the wheel vocation (1 to 5) of the code; without it, the local player's
function WheelOfDestiny.getExportCode(preset, vocationId)
  if not preset or table.empty(preset) then
    return ""
  end
  if not vocationId or vocationId == 0 then
    local player = g_game.getLocalPlayer()
    if not player then
      return ""
    end
    vocationId = translateWheelVocation(player:getVocation())
  end
  return WheelPresetCodes.encode(vocationId, preset.pointInvested, modsOfGems(preset.equipedGems))
end

function WheelOfDestiny.onCancelConfig()
  wheelWindow:show(true)

  newPresetWindow:hide()
end

-- error of an export code or address of the planner, "" when it is good
function WheelOfDestiny.validadeImportCode(code)
  local data = WheelPresetCodes.decode(code)
  if data and data.vocation ~= WheelOfDestiny.vocationId then
    return "Export code does not match the character's vocation."
  end
  if not data or not WheelOfDestiny.isValidDistribution(data.points) then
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
  local isOldCode = false

  if selectedOption == newPresetWindow.contentPanel.import then
    local presetCode = newPresetWindow.contentPanel.presetCode:getText()
    if WheelOfDestiny.validadeImportCode(presetCode) ~= "" then return end
    local imported = WheelPresetCodes.decode(presetCode)

    dataCopy = {
      presetName = presetName,
      pointInvested = WheelOfDestiny.fitPoints(imported.points, WheelOfDestiny.getTotalPoints()),
      equipedGems = imported.gems and existingGems(imported.gems) or gemsOfMods(imported.mods)
    }
    isOldCode = imported.old

  elseif selectedOption == newPresetWindow.contentPanel.copyPreset then
    dataCopy = {
      presetName = presetName,
      pointInvested = table.copy(WheelOfDestiny.currentPreset.pointInvested),
      equipedGems = table.copy(WheelOfDestiny.currentPreset.equipedGems)
    }

  elseif selectedOption == newPresetWindow.contentPanel.useEmpty then
    dataCopy = {
      presetName = presetName,
      pointInvested = table.reserve(36, 0),
      equipedGems = normalizeEquipedGems()
    }

  else
    return
  end

  wheelWindow:show(true)
  newPresetWindow:hide()

  WheelOfDestiny.createPreset(presetName, dataCopy)
  WheelOfDestiny.saveWheelPresets()
  WheelOfDestiny.showPreset(dataCopy)

  -- the list of the Manage Presets tab with the new preset, which is the current one
  toggleTabBarButtons('managePresetsButton')
  scheduleEvent(function()
    WheelOfDestiny.configurePresets()
  end, 100)

  if isOldCode then
    displayInfoBox(tr('Info'), tr("You have imported an older Wheel of Destiny configuration. Some values may have changed, so please double-check your configuration!"))
  end
end

-- the wheel shows the points and the gems of a preset; nothing is sent before Ok or Apply
function WheelOfDestiny.showPreset(preset)
  WheelOfDestiny.currentPreset = preset
  WheelOfDestiny.rebuildWheel(table.copy(preset.pointInvested), table.copy(preset.equipedGems))
  updatePresetLabel(preset.presetName)
  setPresetButtons(false)
  -- the row of the list, when the preset was not chosen by a click on it
  local row = wheelWindow:recursiveGetChildById("presetList"):getSelectedRow()
  if not row or row.presetData ~= preset then
    WheelOfDestiny.configurePresets()
  end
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
  deletePresetWindow = displayGeneralBox(tr("Warning"), message, {
    { text=tr("Yes"), callback=yesOption },
    { text=tr("No"), callback=noOption }
  }, yesOption, noOption)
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

  if not WheelOfDestiny.isPresetDirty() then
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

  local message = tr("You have not saved the changes you made to preset '%s'.\nDo you want to save your changes and activate the preset?", WheelOfDestiny.currentPreset.presetName)
  checkSavePresetWindow = displayGeneralBox(tr("Save?"), message, {
    { text=tr("Yes"), callback=yesOption },
    { text=tr("No"), callback=noOption }
  }, yesOption, noOption)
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

  WheelOfDestiny.showPreset(presetData)
end

-- ---------------------------------------------------------------- presets and the wheel of the server

-- before the gems of a new 0x5F replace the old ones: the presets keep their gems by the mods
function WheelOfDestiny.detachPresetGems()
  for _, preset in ipairs(WheelOfDestiny.internalPreset) do
    if not preset.exportString then
      preset.mods = modsOfGems(preset.equipedGems)
    end
  end
end

-- After a 0x5F (client.exe 1404afe90): presets that are no longer possible go away, points over the total and gems
-- the player no longer has are taken out. Returns whether something changed.
local function adjustPresets()
  local kept, adjusted = {}, false
  for _, preset in ipairs(WheelOfDestiny.internalPreset) do
    local gems, complete
    if preset.exportString then
      local data = WheelPresetCodes.decode(preset.exportString)
      if data and data.vocation == WheelOfDestiny.vocationId then
        preset.pointInvested = data.points
        if data.gems then
          gems, complete = existingGems(data.gems)
        else
          gems, complete = gemsOfMods(data.mods)
        end
      end
    else
      gems, complete = gemsOfMods(preset.mods or {})
    end

    if gems and #kept < WheelOfDestiny.MAX_PRESETS and WheelOfDestiny.isValidDistribution(preset.pointInvested) then
      if getSpentPoints(preset.pointInvested) > WheelOfDestiny.getTotalPoints() then
        preset.pointInvested = WheelOfDestiny.fitPoints(preset.pointInvested, WheelOfDestiny.getTotalPoints())
        adjusted = true
      end
      preset.equipedGems, preset.exportString, preset.mods = gems, nil, nil
      adjusted = adjusted or not complete
      table.insert(kept, preset)
    else
      adjusted = true
    end
  end
  WheelOfDestiny.internalPreset = kept
  return adjusted
end

-- The preset the wheel of the server belongs to (client.exe 1404b04a0): the current one when it is the same; else the
-- nearest one among those that only have points the wheel has too, first by the points and then by the vessels.
local function findServerPreset()
  local current = WheelOfDestiny.currentPreset
  local candidates = {}
  for _, preset in ipairs(WheelOfDestiny.internalPreset) do
    table.insert(candidates, preset == current and 1 or #candidates + 1, preset)
  end

  local best, bestPoints, bestGems
  for _, preset in ipairs(candidates) do
    local points, fits = 0, true
    for index = 1, #WheelNodes do
      local difference = (WheelOfDestiny.pointInvested[index] or 0) - (preset.pointInvested[index] or 0)
      fits = fits and difference >= 0
      points = points + difference
    end
    if fits then
      local gems = gemDifferences(preset.equipedGems, WheelOfDestiny.equipedGems)
      if not best or points < bestPoints or (points == bestPoints and gems < bestGems) then
        best, bestPoints, bestGems = preset, points, gems
      end
    end
  end
  return best, best ~= nil and bestPoints == 0 and bestGems == 0
end

-- No preset fits (client.exe 1404b0980): the wheel goes to "Default-Preset". With the list full and none of that name,
-- the preset with the fewest points gives its place.
local function takeDefaultPreset()
  local fewest
  for index, preset in ipairs(WheelOfDestiny.internalPreset) do
    if preset.presetName == WheelOfDestiny.DEFAULT_PRESET then
      return preset
    end
    if not fewest or getSpentPoints(preset.pointInvested) <
        getSpentPoints(WheelOfDestiny.internalPreset[fewest].pointInvested) then
      fewest = index
    end
  end
  if #WheelOfDestiny.internalPreset >= WheelOfDestiny.MAX_PRESETS then
    table.remove(WheelOfDestiny.internalPreset, fewest)
  end
  local preset = { presetName = WheelOfDestiny.DEFAULT_PRESET }
  table.insert(WheelOfDestiny.internalPreset, preset)
  return preset
end

-- Called for each 0x5F. The presets belong to the local player's own wheel and only follow a wheel with points.
function WheelOfDestiny.syncPresets()
  if WheelOfDestiny.isLocalPlayer == false or WheelOfDestiny.getTotalPoints() == 0 then
    updatePresetLabel(nil)
    setPresetButtons(false)
    return
  end

  local adjusted = adjustPresets()
  local preset, same = findServerPreset()
  WheelOfDestiny.currentPreset = preset or takeDefaultPreset()
  -- also when the wheel can only be looked at (state 0), where updateCurrentPreset does nothing
  WheelOfDestiny.currentPreset.pointInvested = table.copy(WheelOfDestiny.pointInvested or {})
  WheelOfDestiny.currentPreset.equipedGems = normalizeEquipedGems(WheelOfDestiny.equipedGems)
  WheelOfDestiny.updateCurrentPreset()
  updatePresetLabel(WheelOfDestiny.currentPreset.presetName)

  if adjusted or not same then
    WheelOfDestiny.saveWheelPresets()
    -- ASSUMED(15.40): said once for each login; a gem reshaped or dismantled later also changes the presets, and a
    -- message after each of those clicks would be in the way
    if not WheelOfDestiny.presetsNoticeShown then
      displayInfoBox(tr('Info'), tr("Your presets for the Wheel of Destiny had to be adjusted."))
    end
  end
  WheelOfDestiny.presetsNoticeShown = true
end

function WheelOfDestiny.updateCurrentPreset()
	-- another player's wheel and the preview never reach the presets
	if not WheelOfDestiny.currentPreset or not WheelOfDestiny.canChange() or WheelOfDestiny.isPreview then
		return
	end

	local player = g_game.getLocalPlayer()
	if not player then
		return
	end

	-- a copy: the wheel changes its own table while points are added, and the preset only changes when it is saved
	WheelOfDestiny.currentPreset.pointInvested = table.copy(WheelOfDestiny.pointInvested or {})
	WheelOfDestiny.currentPreset.equipedGems = normalizeEquipedGems(WheelOfDestiny.equipedGems)
	WheelOfDestiny.currentPreset.presetName = WheelOfDestiny.currentPreset.presetName or WheelOfDestiny.DEFAULT_PRESET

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
	setPresetButtons(WheelOfDestiny.isPresetDirty())

	-- Footer buttons
	WheelOfDestiny.updateFooterButtons()
end

-- The names and the codes of the file. The codes wait for the wheel of the server (adjustPresets), which brings the
-- total points and the gems of the player.
function WheelOfDestiny.loadWheelPresets()
  WheelOfDestiny.internalPreset = {}
  WheelOfDestiny.currentPreset = {}
  WheelOfDestiny.presetsNoticeShown = false

  local player = g_game.getLocalPlayer()
  if not player then
    return false
  end

  local file = "/characterdata/" .. player:getId() .. "/wheelOfDestiny.json"
  if not g_resources.fileExists(file) then
    return true
  end

  local status, result = pcall(function()
    return json.decode(g_resources.readFileContents(file))
  end)
  if not status or type(result) ~= "table" then
    return false
  end

  for _, data in ipairs(result.presets or {}) do
    if type(data.name) == "string" and type(data.exportString) == "string" then
      table.insert(WheelOfDestiny.internalPreset, {
        presetName = data.name,
        exportString = data.exportString,
        pointInvested = table.reserve(36, 0)
      })
    end
  end
  return true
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
    local exportStr = preset.exportString or WheelOfDestiny.getExportCode(preset)
    if exportStr ~= "" then
      table.insert(savedData.presets, { exportString = exportStr, name = preset.presetName })
    end
  end

  local directory = "/characterdata/" .. player:getId()
  local file = directory .. "/wheelOfDestiny.json"
  
  
  -- Ensure directory exists
  if not g_resources.directoryExists(directory) then
    g_resources.makeDir(directory)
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

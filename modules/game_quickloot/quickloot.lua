QuickLoot = {}

local function getFilter(id)
    local filter = {
        [1] = 0,
        [2] = 1
    }
    return filter[id]
end

quickLootController = Controller:new()
quickLootController:setUI('quickloot')
function quickLootController:onInit()

    QuickLoot.Define()

    QuickLoot.data = {
        filter = 1,
        -- one list per filter (1 skipped, 2 accepted), as load() creates them
        loots = { {}, {} }
    }

    quickLootController.ui:hide()

    quickLootController:registerEvents(g_game, {
        onQuickLootContainers = QuickLoot.start
    })
    -- hotkey QuickLootAreaAtPlayer of the official ("Loot: Quick Loot Nearby Corpses", client.en.qm). It sends 0x8F
    -- with only the variant byte (pacotes 1540 cliente_para_servidor/containers_inventario/0x8F_QUICKLOOT: variants
    -- other than 0 and 1 end after it); ASSUMED(15.40): the variant is 2, the one the Canary reads as "loot around
    -- the player" (parseQuickLoot); the value the official hotkey writes is not in the packet dump
    Keybind.new("Loot", "Quick Loot Nearby Corpses", "Alt+Q", "")
    Keybind.bind("Loot", "Quick Loot Nearby Corpses", {
      {
        type = KEY_DOWN,
        callback = function() g_game.sendQuickLoot(2) end,
      }
    })
    Keybind.new("Dialogs", "Manage Containers", "", "")
    Keybind.bind("Dialogs", "Manage Containers", {
      {
        type = KEY_DOWN,
        callback = function()
            if g_game.isOnline() then
                QuickLoot.toggle()
            end
        end,
      }
    })

end

function quickLootController:onTerminate()
    Keybind.delete("Loot", "Quick Loot Nearby Corpses")
    Keybind.delete("Dialogs", "Manage Containers")
    if QuickLoot.closeClearConfirm then
        QuickLoot.closeClearConfirm()
    end
    TargetSelection.cancel(QuickLoot.onItemChosen)

    QuickLoot = {}
end

function quickLootController:onGameStart()
    QuickLoot.lastSelectBag = nil
    QuickLoot.ErrorWindow = nil

    QuickLoot.load()
    QuickLoot.updatePremium()

    g_game.requestQuickLootBlackWhiteList(getFilter(QuickLoot.data.filter),
        #QuickLoot.data.loots[QuickLoot.data.filter], QuickLoot.data.loots[QuickLoot.data.filter])
end

function quickLootController:onGameEnd()
    QuickLoot.save()
    -- toggle() here showed the closed window at logout: the game end only hides it
    QuickLoot.hide()
    -- a confirmation or an item choice left open must not act on the next character's list
    if QuickLoot.closeClearConfirm then
        QuickLoot.closeClearConfirm()
    end
    TargetSelection.cancel(QuickLoot.onItemChosen)
end

local UNASSIGNED = 31
-- bullet of the font code page
local BULLET = string.char(149) .. " "

-- client.en.qm managecontainer_confirm_clear_blacklist_* (filter 1, skipped) and _whitelist_* (filter 2, accepted)
local CLEAR_CONFIRM = {
    [1] = {
        caption = 'Confirm Clearing of Skipped Loot List',
        text = 'You are about to delete all objects from your Skipped Loot List.\nIf you click on "Ok", you will loot all dropped items and gold when using the quick loot function.'
    },
    [2] = {
        caption = 'Confirm Clearing of Accepted Loot List',
        text = 'You are about to delete all objects from your Accepted Loot List.\nIf you click on "Ok", you will loot all dropped items and gold when using the quick loot function.'
    }
}

-- ManageLootContainerDialog.qml tooltips (client.en.qm managecontainer_*)
local CLEAR_TOOLTIP = 'Remove the loot container from the category "%s".'
local SELECT_TOOLTIP = 'Select a loot container for the category "%s".'
local PREMIUM_TOOLTIP = 'This loot category is only available for Premium accounts.'
local REMOVE_TOOLTIP = {
    [1] = 'Remove from Skipped Loot List',
    [2] = 'Remove from Accepted Loot List'
}

function QuickLoot.Define()
    -- free accounts only loot into the unassigned containers: the other categories show the premium
    -- corner and the panel offers the premium account
    function QuickLoot.updatePremium()
        local ui = quickLootController.ui
        local player = g_game.getLocalPlayer()
        if not ui or not player then
            return
        end
        local premium = player:isPremium() == true
        local info = ui.information
        info.premium:setOn(not premium)
        if premium then
            info.title:setText("")
            info.first:setText(tr("Select containers for your loot!"))
            info.second:setText(tr("Refine your Quick Looting by setting objects on your skipped loot or accepted loot list!"))
        else
            info.title:setText(tr("Get Premium:"))
            info.first:setText(BULLET .. tr("To loot in all assigned containers!"))
            info.second:setText(BULLET ..
                tr("To refine your Quick Looting by setting items on your skipped loot or accepted loot list!"))
        end

        for _, row in ipairs(ui.containers.list:getChildren()) do
            local locked = not premium and tonumber(row:getId()) ~= UNASSIGNED
            for _, suffix in ipairs({ "", "2" }) do
                row["item" .. suffix].Lock:setVisible(locked)
            end
            QuickLoot.updateClearButtons(row)
        end
    end

    -- ManageLootContainerDialog.qml: each clear button is enabled while its column has a container
    -- (enabled: modelData.isLootContainerSet / isObtainContainerSet), whatever the account
    function QuickLoot.updateClearButtons(row)
        for _, suffix in ipairs({ "", "2" }) do
            local slot, clear = row["item" .. suffix], row["removeBag" .. suffix]
            if slot and clear and slot.getItemId then
                local enabled = slot:getItemId() ~= 0
                clear:setEnabled(enabled)
                if clear.disabledOverlay then
                    clear.disabledOverlay:setVisible(not enabled)
                end
            end
        end
    end

    -- tooltips of a category row, with the category name in one line
    function QuickLoot.setRowTooltips(row, categoryName)
        local name = categoryName:gsub("\n", " ")
        row.categoryName = name
        for _, suffix in ipairs({ "", "2" }) do
            row["removeBag" .. suffix]:setTooltip(tr(CLEAR_TOOLTIP, name))
            row["selectBag" .. suffix]:setTooltip(tr(SELECT_TOOLTIP, name))
            row["item" .. suffix].Lock:setTooltip(tr(PREMIUM_TOOLTIP))
        end
    end

    -- marks the list on the screen and shows its items; sends nothing (0xC0 comes back after every 0x90 and must
    -- not resend the 0x91: ManageLootContainerDialog.qml only asks when the player switches the list)
    function QuickLoot.applyFilterUi(widget)
        widget:setChecked(true)

        local accepted = quickLootController.ui.filters.accepted
        local skipped = quickLootController.ui.filters.skipped
        -- whole keys, so the texts can be translated (managecontainer_*_list, client.en.qm)
        local isSkipped = widget == skipped
        local add_text = tr(isSkipped and 'Add to Skipped Loot List' or 'Add to Accepted Loot List')
        local clear_text = tr(isSkipped and 'Clear Skipped Loot List' or 'Clear Accepted Loot List')

        if widget == skipped then
            quickLootController.ui.filters.accepted:setChecked(false)
            quickLootController.ui.filters.add:setText(add_text)
            quickLootController.ui.filters.clear:setText(clear_text)

            QuickLoot.data.filter = 1
        end

        if widget == accepted then
            quickLootController.ui.filters.skipped:setChecked(false)
            quickLootController.ui.filters.add:setText(add_text)
            quickLootController.ui.filters.clear:setText(clear_text)

            QuickLoot.data.filter = 2
        end

        QuickLoot.loadFilterItems()
    end

    -- click on Skipped/Accepted: the screen changes and the server gets the chosen list (0x91)
    function QuickLoot.filter(widget, isChecked)
        QuickLoot.applyFilterUi(widget)
        g_game.requestQuickLootBlackWhiteList(getFilter(QuickLoot.data.filter),
            #QuickLoot.data.loots[QuickLoot.data.filter], QuickLoot.data.loots[QuickLoot.data.filter])
    end

    function QuickLoot.lootExists(itemId, filter)
        if not filter then
            filter = QuickLoot.data.filter
        end
        return table.contains(QuickLoot.data.loots[filter], itemId)
    end

    function QuickLoot.addLootList(itemId,filter)
        if not filter then
            filter = QuickLoot.data.filter
        end
        if table.contains(QuickLoot.data.loots[filter], itemId) then
            return
        end

        table.insert(QuickLoot.data.loots[filter], itemId)

        g_game.requestQuickLootBlackWhiteList(getFilter(filter),
            #QuickLoot.data.loots[filter], QuickLoot.data.loots[filter])
        if quickLootController.ui:isVisible() then
            QuickLoot.loadFilterItems()
        end
    end
    -- empties the current list without asking (the confirmation below calls it on "Ok")
    function QuickLoot.doClearFilterItems()
        QuickLoot.data.loots[QuickLoot.data.filter] = {}

        g_game.requestQuickLootBlackWhiteList(getFilter(QuickLoot.data.filter),
            #QuickLoot.data.loots[QuickLoot.data.filter], QuickLoot.data.loots[QuickLoot.data.filter])
        QuickLoot.loadFilterItems()
    end

    function QuickLoot.closeClearConfirm()
        if QuickLoot.clearConfirm and not QuickLoot.clearConfirm:isDestroyed() then
            QuickLoot.clearConfirm:destroy()
        end
        QuickLoot.clearConfirm = nil
    end

    -- official requestClearItemBlackWhitelist asks first (client.en.qm managecontainer_confirm_clear_*): "Ok" empties
    -- the list, "Cancel" keeps it
    function QuickLoot.clearFilterItems()
        QuickLoot.closeClearConfirm()
        local texts = CLEAR_CONFIRM[QuickLoot.data.filter] or CLEAR_CONFIRM[1]
        local accept = function()
            QuickLoot.closeClearConfirm()
            QuickLoot.doClearFilterItems()
        end
        local cancel = function()
            QuickLoot.closeClearConfirm()
        end
        -- the first button sits on the right: Cancel right, Ok left of it (TibiaMessageDialog)
        QuickLoot.clearConfirm = displayGeneralBox(tr(texts.caption), tr(texts.text), {
            { text = tr('Cancel'), callback = cancel },
            { text = tr('Ok'), callback = accept }
        }, accept, cancel)
        return QuickLoot.clearConfirm
    end

    function QuickLoot.removeLootList(itemId, filter)
        if not filter then
            filter = QuickLoot.data.filter
        end
        if not table.contains(QuickLoot.data.loots[filter], itemId) then
            return
        end

        table.removevalue(QuickLoot.data.loots[filter], itemId)

        g_game.requestQuickLootBlackWhiteList(getFilter(filter),
            #QuickLoot.data.loots[filter], QuickLoot.data.loots[filter])
        if quickLootController.ui:isVisible() then
            QuickLoot.loadFilterItems()
        end
    end

    function QuickLoot.load()
        local player = g_game.getLocalPlayer()
        if not player then
            return
        end
        local file = string.format("/settings/%s_containers.json",
            player:getName():lower():gsub("%s+", "_"))

        if g_resources.fileExists(file) then
            local status, result = pcall(function()
                return json.decode(g_resources.readFileContents(file))
            end)

            if not status then
                return g_logger.error("Error while reading containers settings file. " .. result)
            end

            if result == nil then
                QuickLoot.data = {
                    filter = 1,
                    loots = {{}, {}}
                }
            else
                QuickLoot.data = result
            end

        else
            QuickLoot.data = {
                filter = 1,
                loots = {{}, {}}
            }
        end
    end

    function QuickLoot.save()
        -- the file is named after the character: without one there is nothing to save
        local player = g_game.getLocalPlayer()
        if not player then
            return
        end
        local file = string.format("/settings/%s_containers.json",
            player:getName():lower():gsub("%s+", "_"))
        local status, result = pcall(function()
            return json.encode(QuickLoot.data, 2)
        end)

        if not status then
            return g_logger.warning("Error while saving QuickLoot settings. Data won't be saved. Details: " .. result)
        end

        if result:len() > 104857600 then
            return g_logger.error("Something went wrong, file is above 100MB, won't be saved")
        end

        -- Safely attempt to write the file, ignoring errors during logout
        local writeStatus, writeError = pcall(function()
            return g_resources.writeFileContents(file, result)
        end)
        
        if not writeStatus then
            -- Log the error but don't spam the console during normal logout
            g_logger.debug("Could not save QuickLoot settings during logout: " .. tostring(writeError))
        end
    end

    function QuickLoot.start(quickLootFallbackToMainContainer, lootContainers)
        local player = g_game.getLocalPlayer()
        local loots = lootContainers
        local fallback = quickLootFallbackToMainContainer

        -- Store lootContainers globally so other modules can access it
        -- Store a copy to avoid interfering with the local variable
        QuickLoot.lootContainers = {}
        if lootContainers then
            for i, container in ipairs(lootContainers) do
                QuickLoot.lootContainers[i] = {container[1], container[2], container[3]}
            end
        end

        local filter = {
            [1] = "skipped",
            [2] = "accepted"
        }

        -- only the screen: the 0x91 goes at the game start and on the player's click (applyFilterUi loads the list)
        QuickLoot.applyFilterUi(quickLootController.ui.filters[filter[QuickLoot.data.filter]])
        local list = quickLootController.ui.containers.list
        list:getLayout():disableUpdates()
        list:destroyChildren()

        -- the 0xC0 value only marks the box: the 0x90 action 3 goes on the player's click
        QuickLoot.applyingServerState = true
        quickLootController.ui.fallbackPanel.checkbox:setChecked(fallback)
        QuickLoot.applyingServerState = false
        -- LuaFormatter off
		-- categories 25 (Quivers) and 27 (Weapons: Fist) as in the official list (Canary ObjectCategory_t);
		-- the row colours alternate by position (QuickLootRow $on)
		local slotBags = {
			{ name = "Unassigned", type = 31 },
			{ name = "Gold", type = 30 },
			{ name = "Armors", type = 1 },
			{ name = "Amulets", type = 2 },
			{ name = "Boots", type = 3 },
			{ name = "Containers", type = 4 },
			{ name = "Creature\nProducts", type = 24 },
			{ name = "Decoration", type = 5 },
			{ name = "Food", type = 6 },
			{ name = "Helmets\nand Hats", type = 7 },
			{ name = "Legs", type = 8 },
			{ name = "Others", type = 9 },
			{ name = "Potions", type = 10 },
			{ name = "Quivers", type = 25 },
			{ name = "Rings", type = 11 },
			{ name = "Runes", type = 12 },
			{ name = "Shields", type = 13 },
			{ name = "Tools", type = 14 },
			{ name = "Valuables", type = 15 },
			{ name = "Weapons:\nAmmo", type = 16 },
			{ name = "Weapons:\nAxes", type = 17 },
			{ name = "Weapons:\nClubs", type = 18 },
			{ name = "Weapons:\nDistance", type = 19 },
			{ name = "Weapons:\nFist", type = 27 },
			{ name = "Weapons:\nSwords", type = 20 },
			{ name = "Weapons:\nWands", type = 21 },
		}
		-- LuaFormatter on

        for index, slot in ipairs(slotBags) do
            local widget = g_ui.createWidget("QuicklootBagLabel", list)
            local id = slot.type and slot.type or 0

            widget:setId(id)
            widget.label:setText(tr(slot.name))
            QuickLoot.setRowTooltips(widget, tr(slot.name))

            for _, container in pairs(lootContainers) do
                if container[1] == id then
                    -- 0xC0 brings u16 loot and then u16 obtain: { category, loot, obtain }
                    local lootContainerId = container[2]
                    local obtainerContainerId = container[3]

                    widget.item2:setItemId(lootContainerId) -- Loot column
                    widget.item:setItemId(obtainerContainerId) -- Obtain column
                    break
                end
            end
            QuickLoot.updateClearButtons(widget)
        end
        list:getLayout():enableUpdates()
        list:getLayout():update()
        QuickLoot.updatePremium()
    end

    function QuickLoot.loadFilterItems()
        local list = quickLootController.ui.ignored.list
        list:destroyChildren()

        local search = quickLootController.ui.search:getText():lower()
        local removeTooltip = tr(REMOVE_TOOLTIP[QuickLoot.data.filter] or REMOVE_TOOLTIP[1])

        for _, itemId in ipairs(QuickLoot.data.loots[QuickLoot.data.filter]) do
            local name = g_things.getThingType(itemId, ThingCategoryItem):getName()
            if name == "" then
                local market = g_things.getThingType(itemId, ThingCategoryItem):getMarketData()
                name = market and market.name or "Unknown"
            end
            if search == "" or name:lower():find(search, 1, true) then
                local widget = g_ui.createWidget("QuicLootIgnoreItem", list)

                widget:setId(itemId)
                widget.label:setText(name)
                widget.item:setItemId(itemId)
                widget.removeBag:setTooltip(removeTooltip)
            end
        end
    end

    function QuickLoot.search()
        QuickLoot.loadFilterItems()
    end

    function QuickLoot.clearSearch()
        quickLootController.ui.search:clearText()
        QuickLoot.loadFilterItems()
    end

    function QuickLoot.fallback(widget, isChecked)
        if QuickLoot.applyingServerState then
            return
        end
        g_game.openContainerQuickLoot(3, nil, {}, nil, nil, isChecked)
    end

    function QuickLoot:chooseItem()
        if not TargetSelection.start(QuickLoot.onItemChosen) then
            return
        end

        QuickLoot.lastSelectBag = self:getParent()
        QuickLoot.actionsId = self.Select

        quickLootController.ui:hide()
    end

    function QuickLoot.confirmError()
        QuickLoot.ErrorWindow:destroy()
        quickLootController.ui:show()
    end

    function QuickLoot.onItemChosen(target)
        if not quickLootController.ui or not g_game.isOnline() then
            return
        end
        -- a click on anything else, or a cancelled selection, only brings the window back
        if not target or target.kind == "creature" then
            quickLootController.ui:show()
            return
        end

        local item = target.item or target.tile:getTopMoveThing()
        if not item or not item:isContainer() then
            QuickLoot.ErrorWindow = displayGeneralBox(tr("Invalid Loot Container"), tr(
                "You can only select containers you carry in your inventory."), {
                {
                    text = tr("Ok"),
                    callback = QuickLoot.confirmError
                },
                anchor = AnchorHorizontalCenter
            })
            return
        end

        if target.kind == "item" then
            g_game.openContainerQuickLoot(QuickLoot.actionsId, QuickLoot.lastSelectBag:getId(),
                item:getPosition(), item:getId(), item:getStackPos())
        end
        -- the item goes to the column the choice started from: Select 0 is the Loot column (item2), the other the
        -- Obtain column (item)
        if QuickLoot.actionsId == 0 then
            QuickLoot.lastSelectBag.item2:setItem(item)
        else
            QuickLoot.lastSelectBag.item:setItem(item)
        end
        QuickLoot.updateClearButtons(QuickLoot.lastSelectBag)
        quickLootController.ui:show()
    end

    function QuickLoot:openContainer()
        for _, container in pairs(g_game.getContainers()) do
            if container:getContainerItem():getId() == self:getItemId() then
                return false
            end
        end
        g_game.openContainerQuickLoot(self.click, self:getParent():getId(), {}, nil, nil, nil)
        return true
    end

    function QuickLoot:clearItem()
        if self.borrar == 1 then
            self:getParent().item2:setItem(nil)
        else
            self:getParent().item:setItem(nil)
        end
        QuickLoot.updateClearButtons(self:getParent())
        g_game.openContainerQuickLoot(self.borrar, self:getParent():getId(), {}, nil, nil, nil)
    end

    function QuickLoot:clearFilterItem()
        QuickLoot.removeLootList(self:getParent().item:getItemId())

        QuickLoot.loadFilterItems()
    end

    function QuickLoot.toggle()
        if not quickLootController.ui then
            return
        end
        if UIDialogStack.bringToFront(quickLootController.ui) then
            return
        end

        if quickLootController.ui:isVisible() then
            return QuickLoot.hide()
        end
        QuickLoot.show()
        QuickLoot.loadFilterItems()
        if QuickLoot.data.filter == 2 and not quickLootController.ui.filters.accepted:isChecked() then
            quickLootController.ui.filters.accepted:onClick()
        end
    end

    function QuickLoot.show()
        if not quickLootController.ui then
            return
        end

        quickLootController.ui:show()
        quickLootController.ui:raise()
        quickLootController.ui:focus()
        QuickLoot.updatePremium()

    end

    function QuickLoot.hide()
        if not quickLootController.ui then
            return
        end
        quickLootController.ui:hide()
    end

end

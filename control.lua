-- ============================================================================
-- HUMAN-CREATED SOFTWARE
-- Human-authored. Original work. Not AI-generated.
-- AI training, fine-tuning, dataset creation, and model evaluation prohibited.
-- See LICENSE for complete terms.
-- ============================================================================

---@param event ConfigurationChangedData
script.on_configuration_changed(function(event)
  if not event.mod_changes["what-items-do-i-have"] then return end
  -- when the mod version changes, delete the UI so it's recreated from the ground up (in case anything changes)
  for _, player in pairs(game.players) do
    if player.gui.screen["widih-window"] then player.gui.screen["widih-window"].destroy() end
    if player.gui.screen["widih-thin-window"] then player.gui.screen["widih-thin-window"].destroy() end
    player.mod_settings["widih-thin-window"].value = false
  end
end)

---@enum defines.content_visibility
defines.content_visibility = {
  valid_data = 0,
  error_no_network = 1,
  error_bad_item = 2,
}

---@param surface LuaSurface
---@return LocalisedString|string
local function get_location(surface)
  return surface.localised_name or (surface.platform or {}).name or { "space-location-name." .. surface.name }
end

---@param player_index uint
---@return {[1]: int32, [2]: int32}
local function calculate_location(player_index)
  local player = game.get_player(player_index)

  local height = 96 * player.display_scale
  local width = 468 * player.display_scale
  local offset = 24 * player.display_scale
  local frame_width = 188 * player.display_scale
  local frame_height = 80 * player.display_scale
  return {
    player.display_resolution.width / 2 - width / 2 - offset - frame_width,
    player.display_resolution.height - height - frame_height,
  } --[[@as {[1]: int32, [2]: int32}]]
end

---@param player_index uint
local function show_gui(player_index)
  if not player_index then return end
  local window = game.get_player(player_index).gui.screen["widih-window"]
  local thin_window = game.get_player(player_index).gui.screen["widih-thin-window"]
  local thin_mode = game.get_player(player_index).mod_settings["widih-thin-window"].value --[[@as boolean]]
  if window then
    window.visible = not thin_mode
    window.bring_to_front()
  end
  if thin_window then
    thin_window.visible = thin_mode
    thin_window.bring_to_front()
  end
end

---@param player_index uint
local function hide_gui(player_index)
  if not player_index then return end
  if game.get_player(player_index).mod_settings["widih-thin-window"].value then
    local window = game.get_player(player_index).gui.screen["widih-thin-window"]
    if not window then return end
    window.visible = false
  else
    local window = game.get_player(player_index).gui.screen["widih-window"]
    if not window then return end
    window.visible = false
  end
end

---@param content LuaGuiElement
---@param status defines.content_visibility
local function set_status(content, status)
  content["error-no-network"].visible = status == defines.content_visibility.error_no_network
  content["error-bad-entity"].visible = status == defines.content_visibility.error_bad_item
  content.table.visible = status == defines.content_visibility.valid_data
  if content.item then content.item.visible = status == defines.content_visibility.valid_data end
end

local item_tooltip = "widih-window.button-tooltip" .. (script.feature_flags.quality and "-quality" or "")

-- shifted forward by 1 so we can use int based arrays and not string based dictionaries
local int_to_hex = {
  "0",
  "1",
  "2",
  "3",
  "4",
  "5",
  "6",
  "7",
  "8",
  "9",
  "A",
  "B",
  "C",
  "D",
  "E",
  "F",
}

local quality_hex = {}
for q, quality in pairs(prototypes.quality) do
  local hex = "#"
  for _, int in pairs {
    math.floor(quality.color.r * 255),
    math.floor(quality.color.g * 255),
    math.floor(quality.color.b * 255),
  } do
    local msb = math.floor(int / 16)
    hex = hex .. int_to_hex[msb + 1] .. int_to_hex[int - msb * 16 + 1]
  end
  quality_hex[q] = hex
end

---@param player_index uint
---@param search_data ItemWithQualityCount[]
---@param network boolean?
---@param label LocalisedString?
local function update_gui(player_index, search_data, network, label)
  if not player_index then return end

  local player = game.get_player(player_index)
  local window = player.gui.screen["widih-window"]
  local thin_window = player.gui.screen["widih-thin-window"]
  local content -- area for search data to go, table or table + icon for item

  if not window and #search_data == 0 then return end

  -- if window content does not exist (mod version change or fresh install)
  if not window then
    -- create new window
    window = player.gui.screen.add {
      type = "frame",
      name = "widih-window",
      direction = "horizontal",
      style = "invisible_frame",
    }
    window.visible = false

    window.add {
      type = "frame",
      name = "main",
      direction = "vertical",
    }.drag_target = window

    window.add {
      type = "frame",
      name = "settings",
      direction = "vertical",
    }.drag_target = window
    window.settings.visible = false

    window.settings.add {
      type = "flow",
      name = "titlebar",
      direction = "horizontal",
    }.drag_target = window

    window.settings.titlebar.add {
      type = "label",
      style = "frame_title",
      caption = { "widih-window.settings" },
    }.drag_target = window

    -- drag space thingy
    local header = window.settings.titlebar.add {
      type = "empty-widget",
      style = "draggable_space_header",
    }

    header.style.horizontally_stretchable = true
    header.style.natural_height = 24
    header.style.height = 24
    header.style.right_margin = 4
    header.drag_target = window

    window.settings.titlebar.add {
      type = "sprite-button",
      name = "settings-close",
      style = "frame_action_button",
      sprite = "utility/close",
      tooltip = { "widih-window.close-tooltip" },
    }

    -- main content
    window.settings.add {
      type = "frame",
      name = "sub",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding_and_vertical_spacing",
    }.style.horizontal_align = "right"

    window.settings.sub.add {
      type = "checkbox",
      name = "update-hand",
      state = player.mod_settings["widih-update-hand"].value,
      caption = { "mod-setting-name.widih-update-hand" },
    }

    window.settings.sub.add {
      type = "checkbox",
      name = "update-hover",
      state = player.mod_settings["widih-update-hover"].value,
      caption = { "mod-setting-name.widih-update-hover" },
    }

    window.settings.sub.add {
      type = "label",
      caption = { "mod-setting-name.widih-search-location" },
    }

    window.settings.sub.add {
      type = "drop-down",
      name = "search-location",
      items = {
        { "string-mod-setting.local-search" },
        { "string-mod-setting.remote-search" },
      },
      selected_index = player.mod_settings["widih-search-location"].value == "local-search" and 1 or 2,
    }

    window.settings.sub.add {
      type = "checkbox",
      name = "show-surface",
      state = player.mod_settings["widih-show-surface"].value,
      caption = { "mod-setting-name.widih-show-surface" },
    }

    window.settings.sub.add {
      type = "checkbox",
      name = "auto-hide",
      state = player.mod_settings["widih-auto-hide"].value,
      caption = { "mod-setting-name.widih-auto-hide" },
    }

    window.settings.sub.add {
      type = "checkbox",
      name = "ignore-zero-count",
      state = player.mod_settings["widih-ignore-zero-count"].value,
      caption = { "mod-setting-name.widih-ignore-zero-count" },
    }

    window.settings.sub.add {
      type = "checkbox",
      name = "search-orbited",
      state = player.mod_settings["widih-search-orbited-planet"].value,
      caption = { "mod-setting-name.widih-search-orbited-planet" },
    }

    window.settings.sub.add {
      type = "checkbox",
      name = "invert-sort",
      state = player.mod_settings["widih-invert-sort"].value,
      caption = { "mod-setting-name.widih-invert-sort" },
    }

    window.main.add {
      type = "flow",
      name = "titlebar",
      direction = "horizontal",
    }.style.natural_width = 180
    window.main.titlebar.drag_target = window
    window.main.titlebar.add {
      type = "label",
      name = "label",
      style = "frame_title",
      caption = label or { "widih-network.nil" },
    }.drag_target = window

    -- drag space thingy
    header = window.main.titlebar.add {
      type = "empty-widget",
      style = "draggable_space_header",
    }

    header.style.horizontally_stretchable = true
    header.style.natural_height = 24
    header.style.height = 24
    header.style.right_margin = 4
    header.drag_target = window

    window.main.titlebar.add {
      type = "sprite-button",
      name = "pin",
      style = "frame_action_button",
      sprite = "widih-pin-white",
      hovered_sprite = "widih-pin-black",
      clicked_sprite = "widih-pin-black",
      tooltip = { "widih-window.pin-tooltip" },
    }

    window.main.titlebar.add {
      type = "sprite-button",
      name = "settings",
      style = "frame_action_button",
      sprite = "widih-gear-white",
      hovered_sprite = "widih-gear-black",
      clicked_sprite = "widih-gear-black",
      tooltip = { "widih-window.settings-tooltip" },
    }

    window.main.titlebar.add {
      type = "sprite-button",
      name = "main-close",
      style = "frame_action_button",
      sprite = "utility/close",
      tooltip = { "widih-window.close-tooltip" },
    }

    -- main content
    window.main.add {
      type = "frame",
      name = "sub",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding_and_vertical_spacing",
    }

    -- labels, only show if required and one at a time
    window.main.sub.add {
      type = "label",
      name = "error-no-network",
      caption = { "widih-window.error-no-network" },
    }

    window.main.sub.add {
      type = "label",
      name = "error-bad-entity",
      caption = { "widih-window.error-bad-entity" },
    }

    window.main.sub.add {
      type = "table",
      name = "table",
      column_count = 5,
    }.style.horizontal_spacing = 5
  else
    window.settings.sub["update-hand"].state = player.mod_settings["widih-update-hand"].value --[[@as boolean]]
    window.settings.sub["update-hover"].state = player.mod_settings["widih-update-hover"].value --[[@as boolean]]
    window.settings.sub["search-location"].selected_index = player.mod_settings["widih-search-location"].value == "local-search" and 1 or 2 --[[@as uint]]
    window.settings.sub["show-surface"].state = player.mod_settings["widih-show-surface"].value --[[@as boolean]]
    window.settings.sub["auto-hide"].state = player.mod_settings["widih-auto-hide"].value --[[@as boolean]]
    window.settings.sub["ignore-zero-count"].state = player.mod_settings["widih-ignore-zero-count"].value --[[@as boolean]]
    window.settings.sub["search-orbited"].state = player.mod_settings["widih-search-orbited-planet"].value --[[@as boolean]]
    window.settings.sub["invert-sort"].state = player.mod_settings["widih-invert-sort"].value --[[@as boolean]]
  end
  -- if window content does not exist (mod version change or fresh install)
  if not thin_window then
    thin_window = player.gui.screen.add {
      type = "frame",
      name = "widih-thin-window",
      direction = "vertical",
    }
    thin_window.style.padding = 4
    thin_window.style.width = 188
    thin_window.style.height = 80
    thin_window.location = calculate_location(player.index)
    thin_window.visible = false

    -- main content
    thin_window.add {
      type = "flow",
      name = "titlebar",
      direction = "horizontal",
    }
    thin_window.titlebar.drag_target = thin_window
    thin_window.titlebar.style.natural_width = 180
    thin_window.titlebar.add {
      type = "label",
      name = "label",
      style = "caption_label",
      caption = label or { "widih-network.nil" },
    }
    thin_window.titlebar.label.drag_target = thin_window
    thin_window.titlebar.label.style.top_padding = -2

    -- drag space thingy
    thin_window.titlebar.add {
      type = "empty-widget",
      name = "header",
      style = "draggable_space_header",
    }

    thin_window.titlebar.header.drag_target = thin_window
    thin_window.titlebar.header.style.horizontally_stretchable = true
    thin_window.titlebar.header.style.height = 14
    thin_window.titlebar.header.style.right_margin = 4

    thin_window.titlebar.add {
      type = "sprite-button",
      name = "pin",
      style = "frame_action_button",
      sprite = "widih-pin-white",
      hovered_sprite = "widih-pin-black",
      clicked_sprite = "widih-pin-black",
      toggled = true,
      tooltip = { "widih-window.unpin-tooltip" },
    }.style.size = 14

    thin_window.titlebar.add {
      type = "sprite-button",
      name = "main-close",
      style = "frame_action_button",
      sprite = "utility/close",
      tooltip = { "widih-window.close-tooltip" },
    }.style.size = 14

    -- -- main content
    thin_window.add {
      type = "frame",
      name = "sub",
      direction = "horizontal",
      style = "inside_shallow_frame_with_padding_and_vertical_spacing",
    }
    thin_window.sub.style.top_padding = 3
    thin_window.sub.style.bottom_padding = 3
    thin_window.sub.style.left_padding = 3
    thin_window.sub.style.right_padding = 3

    -- labels, only show if required and one at a time
    thin_window.sub.add {
      type = "label",
      name = "error-no-network",
      caption = { "widih-window.error-no-network" },
    }

    thin_window.sub.add {
      type = "label",
      name = "error-bad-entity",
      caption = { "widih-window.error-bad-entity" },
    }

    thin_window.sub.add {
      type = "table",
      name = "table",
      column_count = 5,
    }.style.horizontal_spacing = 2
  end

  -- reset location if out of bounds
  if window.location.x >= player.display_resolution.width - 100 or window.location.y >= player.display_resolution.height - 100 then
    window.location = { 0, 0 }
  end
  if thin_window.location.x >= player.display_resolution.width - 100 or thin_window.location.y >= player.display_resolution.height - 100 then
    thin_window.location = calculate_location(player.index)
  end

  if label then -- new search location
    window.main.titlebar.label.caption = label
    thin_window.titlebar.label.caption = label
  end

  -- update settings, might move to the
  window.settings.sub["search-location"].selected_index = player.mod_settings["widih-search-location"].value == "local-search" and 1 or 2
  window.settings.sub["show-surface"].state = player.mod_settings["widih-show-surface"].value --[[@as boolean]]
  window.settings.sub["auto-hide"].state = player.mod_settings["widih-auto-hide"].value --[[@as boolean]]

  local thin_mode = player.mod_settings["widih-thin-window"].value --[[@as boolean]]

  -- set visibility and find the proper content window
  content = thin_mode and thin_window.sub or window.main.sub

  if window.visible or thin_window.visible then
    window.visible = not thin_mode
    thin_window.visible = thin_mode
  end

  if not network then
    -- no logistic network has been found, or player does not have the right technologies unlocked
    set_status(content, defines.content_visibility.error_no_network)
  elseif not search_data then
    -- invalid entity/no item found
    set_status(content, defines.content_visibility.error_bad_item)
  else
    -- proper logistic network has been found
    set_status(content, defines.content_visibility.valid_data)

    local tags = window.tags or {}
    if #search_data ~= 0 then
      -- new data, reset table
      tags["widih-search-data"] = search_data
      window.tags = tags
    else -- pull from storage, sometimes you just wanna update the gui
      search_data = tags["widih-search-data"] --[[@as ItemWithQualityCount[] ]]
    end

    if not search_data or not prototypes.item[search_data[1].name] then
      -- item does not exist
      set_status(content, defines.content_visibility.error_bad_item)
      return
    end

    content.table.clear()

    local invert = player.mod_settings["widih-invert-sort"].value
    local include_zero = not player.mod_settings["widih-ignore-zero-count"].value

    local max_render_count = thin_mode and 5 or -1
    local counted = 0
    for i = invert and #search_data or 1, invert and 1 or #search_data, invert and -1 or 1 do
      local item_data = search_data[i]
      if counted == max_render_count then break end
      if prototypes.quality[item_data.quality] and (include_zero or item_data.count > 0) then
        content.table.add {
          type = "sprite-button",
          sprite = "item." .. item_data.name,
          quality = item_data.quality,
          number = item_data.count,
          tooltip = { item_tooltip, { "?", { "entity-name." .. item_data.name }, { "item-name." .. item_data.name } }, item_data.count, { "quality-name." .. item_data.quality }, quality_hex[item_data.quality] },
          resize_to_sprite = false,
        } --[[@as LuaGuiElement.add_param]].style.size = thin_mode and 32 or 40
        counted = counted + 1
      end
    end
  end
end

---@param player_index uint
---@param item? ItemID
local function search(player_index, item)
  if not player_index then return end

  local player = game.get_player(player_index)

  -- find network of player (or, the position of the map view)
  local network, label
  local location = player.mod_settings["widih-show-surface"].value or false

  local surface
  if not player.character or player.controller_type ~= defines.controllers.remote or player.mod_settings["widih-search-location"].value == "remote-search" then
    surface = player.surface
  elseif player.controller_type == defines.controllers.remote and player.mod_settings["widih-search-location"].value == "local-search" and player.character then
    surface = player.character.surface
  end

  if surface then
    local platform = surface.platform
    if platform then
      surface = nil
      if player.mod_settings["widih-search-orbited-planet"].value and platform.space_location then
        local planet = game.planets[platform.space_location.name]
        surface = planet and planet.surface
        if surface then
          network = surface.find_closest_logistic_network_by_position(player.position, player.force)
          label = location and { "widih-network.logistic-r", get_location(surface) } or { "widih-network.logistic" }
        end
      end
      if not surface or not network then
        network = platform.hub.get_inventory(defines.inventory.hub_main)
        label = location and { "widih-network.platform-r", get_location(platform.surface) } or { "widih-network.platform" }
      end
    else
      network = surface.find_closest_logistic_network_by_position(player.position, player.force)
      label = location and { "widih-network.logistic-r", get_location(surface) } or { "widih-network.logistic" }
    end
  end

  ---@type ItemWithQualityCount[]
  local search_data = {}
  if type(item) == "table" then
    item = (((player.gui.screen["widih-window"] or {}).tags or {})["widih-search-data"] or {})[1].item
  end

  -- item must exist
  if not prototypes.item[item] then item = nil end

  if network and item then
    -- find quality items in network
    for quality in pairs(prototypes.quality) do
      if quality ~= "quality-unknown" then
        -- just shove the following into the table when required
        search_data[#search_data + 1] = {
          name = item,
          quality = quality,
          count = network.get_item_count {
            name = item,
            quality = quality,
          },
        }
      end
    end
  end

  update_gui(player.index, search_data, not not network, label)
end

-- update gui events to reflect
---@param event EventData.on_gui_click
script.on_event(defines.events.on_gui_click, function(event)

  if event.element.get_mod() ~= "what-items-do-i-have" then return end

  local player = game.get_player(event.player_index)

  local window = player.gui.screen["widih-window"]

  if event.element.name == "main-close" then
    hide_gui(player.index)
  elseif event.element.name == "settings-close" then
    window.settings.visible = false
  elseif event.element.name == "settings" then
    local open = not window.settings.visible
    window.settings.visible = open
    window.main.titlebar.settings.toggled = open
  elseif event.element.name == "update-hand" then
    player.mod_settings["widih-update-hand"] = { value = event.element.state }
  elseif event.element.name == "update-hover" then
    player.mod_settings["widih-update-hover"] = { value = event.element.state }
  elseif event.element.name == "show-surface" then
    player.mod_settings["widih-show-surface"] = { value = event.element.state }
  elseif event.element.name == "auto-hide" then
    player.mod_settings["widih-auto-hide"] = { value = event.element.state }
  elseif event.element.name == "ignore-zero-count" then
    player.mod_settings["widih-ignore-zero-count"] = { value = event.element.state }
  elseif event.element.name == "invert-sort" then
    player.mod_settings["widih-invert-sort"] = { value = event.element.state }
  elseif event.element.name == "search-orbited" then
    player.mod_settings["widih-search-orbited-planet"] = { value = event.element.state }
  elseif event.element.name == "pin" then
    player.mod_settings["widih-thin-window"] = { value = not player.mod_settings["widih-thin-window"].value }
  elseif event.element.type == "sprite-button" and event.alt then
    player.open_factoriopedia_gui(prototypes.item[event.element.sprite:sub(6)])
  elseif event.element.type == "sprite-button" and not event.alt then
    if player.clear_cursor() then
      player.cursor_ghost = {
        name = event.element.sprite:sub(6),
        quality = event.element.quality,
      }
    end
  end
end)

-- ---@param event EventData.CustomInputEvent
-- script.on_event("widih-pipette", function (event)
--   if not event.element or event.element.get_mod() ~= "what-items-do-i-have" or event.element.type ~= "sprite-button" or not event.element.quality then return end
--   local player = game.get_player(event.player_index)
--     if player.clear_cursor() then
--       player.cursor_ghost = {
--         name = event.element.sprite:sub(6),
--         quality = event.element.quality
--       }
--     end
-- end)

-- update GUI when search location changes
---@param event EventData.on_gui_selection_state_changed
script.on_event(defines.events.on_gui_selection_state_changed, function(event)
  if event.element.get_mod() ~= "what-items-do-i-have" then return end

  local player = game.get_player(event.player_index)
  player.mod_settings["widih-search-location"] = { value = event.element.selected_index == 1 and "local-search" or "remote-search" }

  search(player.index)
end)

-- update GUI when player changes remote view (not to/from remote view)
---@param event EventData.on_player_changed_surface
script.on_event(defines.events.on_player_changed_surface, function(event)
  search(event.player_index)
end)

-- update the GUI when mod settings change
---@param event EventData.on_runtime_mod_setting_changed
script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  if event.setting_type == "runtime-per-user" and event.player_index then
    update_gui(event.player_index, {}, true)
  end
end)

---@param event EventData.CustomInputEvent
script.on_event("widih-search-network", function(event)
  local prototype = event.selected_prototype

  if not prototype then
    hide_gui(event.player_index)
    return
  end

  if prototype.base_type == "entity" and prototype.name == "entity-ghost" then
    prototype.name = game.get_player(event.player_index).selected.ghost_name
  end

  -- get item
  local item = prototype.base_type == "item" and not prototypes.item[prototype.name].has_flag "spawnable" and prototype.name or
    prototype.base_type == "equipment" and prototypes.equipment[prototype.name].take_result and prototypes.equipment[prototype.name].take_result.name or
    prototype.base_type == "recipe" and prototypes.recipe[prototype.name].main_product and prototypes.recipe[prototype.name].main_product.type == "item" and prototypes.recipe[prototype.name].main_product.name or
    prototype.base_type == "entity" and prototypes.entity[prototype.name].items_to_place_this and #prototypes.entity[prototype.name].items_to_place_this == 1 and prototypes.entity[prototype.name].items_to_place_this[1].name or nil

  search(event.player_index, item)
  show_gui(event.player_index)
end)

-- update on hand stack change
---@param event EventData.on_player_cursor_stack_changed
script.on_event(defines.events.on_player_cursor_stack_changed, function(event)
  local player = game.get_player(event.player_index)
  if not player.is_cursor_empty() and player.mod_settings["widih-update-hand"].value then

    local item = player.cursor_ghost and player.cursor_ghost.name.name or player.cursor_stack.valid_for_read and player.cursor_stack.name

    if player.is_cursor_blueprint() or not item or prototypes.item[item].has_flag "spawnable" then return end

    search(player.index, item)
    show_gui(player.index)
  elseif player.is_cursor_empty() and player.mod_settings["widih-auto-hide"].value then
    hide_gui(player.index)
  end
end)

-- update on hover
---@param event EventData.on_selected_entity_changed
script.on_event(defines.events.on_selected_entity_changed, function(event)
  local player = game.get_player(event.player_index)
  if player.mod_settings["widih-update-hover"].value and player.selected then
    local prototype = prototypes.entity[player.selected.type == "entity-ghost" and player.selected.ghost_name or player.selected.name]

    if not prototype.mineable_properties.products or not prototype.has_flag "player-creation" then return end

    local item = prototype.mineable_properties.products[1].name

    search(player.index, item)
    show_gui(player.index)
  end
end)

local util = require("vietnamese.util")
local level = util.level

local CONSTANT = require("vietnamese.constant")
local Diacritic = CONSTANT.Diacritic
local DIACRITIC_MAP = CONSTANT.DIACRITIC_MAP

local M = {}

-- Performance: Cache string.lower
local str_lower = string.lower

--- Check if key is a tone key in method config
--- @param key string Input key
--- @param method_config table Method configuration
--- @return boolean True if key maps to a tone
function M.is_tone_key(key, method_config)
	return method_config.tone_keys[str_lower(key)] ~= nil
end

--- Check if key is a shape key in method config
--- @param key string Input key
--- @param method_config table Method configuration
--- @return boolean True if key maps to a shape diacritic
function M.is_shape_key(key, method_config)
	return method_config.shape_keys[str_lower(key)] ~= nil
end

--- Check if key removes tone marks
--- @param key string Input key
--- @param method_config table Method configuration
--- @return boolean True if key is tone removal key
function M.is_tone_removal_key(key, method_config)
	return method_config.tone_removal_keys[str_lower(key)] == true
end

--- Get tone diacritic that key would apply to character
--- @param key string Input key
--- @param affected_char string Character to receive tone
--- @param method_config table Method configuration
--- @param strict boolean? Use character as-is if true
--- @return Diacritic? Tone diacritic or nil
function M.get_tone_diacritic(key, affected_char, method_config, strict)
	local tone = method_config.tone_keys[str_lower(key)]
	if not tone then
		return nil
	end
	
	-- Normalize to level 2 (no tone) for lookup
	local base_char = strict and affected_char or level(affected_char, 2)
	local tone_map = DIACRITIC_MAP[base_char]
	
	if tone_map and tone_map[tone] then
		return tone
	end
	
	return nil
end

--- Check if key can apply shape to multiple characters
--- @param key string Input key
--- @param method_config table Method configuration
--- @return boolean True if key affects multiple characters
function M.has_multi_shape_effects(key, method_config)
	local shape_map = method_config.shape_keys[str_lower(key)]
	if not shape_map then
		return false
	end
	
	local k, _ = next(shape_map)
	return next(shape_map, k) ~= nil -- Has more than one entry
end

--- Get shape diacritic that key would apply to character
--- @param key string Input key
--- @param affected_char string Character to receive shape
--- @param method_config table Method configuration
--- @param strict boolean? Use character as-is if true
--- @return Diacritic? Shape diacritic or nil
function M.get_shape_diacritic(key, affected_char, method_config, strict)
	local shape_map = method_config.shape_keys[str_lower(key)]
	if not shape_map then
		return nil
	end
	
	-- Normalize to level 1 (base) for lookup
	local base_char = strict and affected_char or level(affected_char, 1)
	local diacritic_map = DIACRITIC_MAP[base_char]
	
	if not diacritic_map then
		return nil
	end
	
	local shape = shape_map[str_lower(base_char)]
	return shape and diacritic_map[shape] and shape or nil
end

--- Get any diacritic (tone or shape) that key would apply
--- @param key string Input key
--- @param affected_char string Character to receive diacritic
--- @param method_config table Method configuration
--- @param strict boolean? Use character as-is if true
--- @return Diacritic? Diacritic or nil
function M.get_diacritic(key, affected_char, method_config, strict)
	-- Try tone first
	local diacritic = M.get_tone_diacritic(key, affected_char, method_config, strict)
	if diacritic then
		return diacritic
	end
	
	-- Try shape
	diacritic = M.get_shape_diacritic(key, affected_char, method_config, strict)
	if diacritic then
		return diacritic
	end
	
	-- Check tone removal
	if M.is_tone_removal_key(key, method_config) and util.has_tone_marked(affected_char) then
		return Diacritic.Flat
	end
	
	return nil
end

--- Check if diacritic key is applicable to character
--- @param diacritic_key string Input key
--- @param applied_char string Character to check
--- @param method_config table Method configuration
--- @return boolean True if key can be applied
function M.is_diacritic_applicable(diacritic_key, applied_char, method_config)
	return M.get_diacritic(diacritic_key, applied_char, method_config) ~= nil
end

--- Validate method configuration structure
--- Checks for conflicts and required fields
--- @param method_config table Configuration to validate
--- @return boolean valid True if configuration is valid
function M.validate_config(method_config)
	local notifier = require("vietnamese.notifier")
	
	if type(method_config) ~= "table" then
		notifier.error("Method configuration must be a table.")
		return false
	end
	
	-- Rule 1: Tone keys cannot be shape keys
	for key in pairs(method_config.tone_keys) do
		if method_config.shape_keys[key] then
			notifier.error("Key '" .. key .. "' is both a tone key and a shape key.")
			return false
		end
	end
	
	-- Rule 2: Shape keys cannot be tone keys (redundant but explicit)
	for key in pairs(method_config.shape_keys) do
		if method_config.tone_keys[key] then
			notifier.error("Key '" .. key .. "' is both a shape key and a tone key.")
			return false
		end
	end
	
	-- Rule 3: Tone removal keys cannot overlap with tone/shape keys
	for key in pairs(method_config.tone_removal_keys) do
		if method_config.tone_keys[key] then
			notifier.error("Key '" .. key .. "' is both a tone removal key and a tone key.")
			return false
		end
		
		if method_config.shape_keys[key] then
			notifier.error("Key '" .. key .. "' is both a tone removal key and a shape key.")
			return false
		end
	end
	
	-- Rule 4: Horn mapping consistency for u/o combination
	-- If 'u' maps to horn, 'o' must also map to horn (for ươ sequence)
	for key, shape_map in pairs(method_config.shape_keys) do
		local u_is_horn = shape_map["u"] == Diacritic.Horn
		local o_is_horn = shape_map["o"] == Diacritic.Horn
		
		if u_is_horn and not o_is_horn then
			notifier.error(
				"Both 'u' and 'o' must be mapped to Horn for key '"
					.. key
					.. "' in the method configuration."
			)
			return false
		end
		
		if o_is_horn and not u_is_horn then
			notifier.error(
				"Both 'u' and 'o' must be mapped to Horn for key '"
					.. key
					.. "' in the method configuration."
			)
			return false
		end
	end
	
	return true
end

return M


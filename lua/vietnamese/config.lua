-- Performance: Cache global functions
local type = type
local vim_bo = vim.bo
local tbl_contains = vim.list_contains

local M = {}

-- Constants
local METHOD_CONFIG_PATH = "vietnamese.method."
local SUPPORTED_METHODS = {
	"telex",
	"vni",
	"viqr",
}

--- Orthography strategy enum
--- @enum OrthographyStrategy
local OrthographyStrategy = {
	MODERN = "modern", -- Precomputed tone positions
	OLD = "old",       -- Traditional tone placement rules
}

M.OrthographyStrategy = OrthographyStrategy

-- Cache: Store active method config to avoid repeated requires
local active_method_config = nil
-- Lazy load: System IME module loaded only when needed
local system_ime_module = nil

--- Default configuration
--- @type Config
local default_config = {
	enabled = true,
	orthography = OrthographyStrategy.MODERN,
	input_method = "telex",
	excluded = {
		filetypes = {
			"nvimtree",
			"help",
		},
		buftypes = {
			"nowrite",
			"quickfix",
			"prompt",
		},
	},
	custom_methods = {},
}

--- Get current orthography strategy
--- @return string Strategy name ("modern" or "old")
function M.get_orthography_strategy()
	return default_config.orthography
end

--- Set orthography strategy
--- @param strategy string "modern" or "old"
function M.set_orthography_strategy(strategy)
	default_config.orthography = strategy
end

--- Check if Vietnamese input is globally enabled
--- @return boolean
function M.is_enabled()
	return default_config.enabled
end

--- Check if buffer is enabled for Vietnamese input
--- Checks against excluded filetypes and buftypes
--- @param bufnr integer Buffer number
--- @return boolean True if buffer should process Vietnamese input
function M.is_buf_enabled(bufnr)
	local bo = vim_bo[bufnr]
	local filetype, buftype = bo.filetype, bo.buftype
	local excluded = default_config.excluded
	
	-- Performance: Direct numeric loop instead of ipairs
	local excluded_ft = excluded.filetypes
	if excluded_ft then
		for i = 1, #excluded_ft do
			if filetype == excluded_ft[i] then
				return false
			end
		end
	end
	
	local excluded_bt = excluded.buftypes
	if excluded_bt then
		for i = 1, #excluded_bt do
			if buftype == excluded_bt[i] then
				return false
			end
		end
	end
	
	return true
end

--- Set enabled state and manage system IME
--- @param enabled boolean New enabled state
--- @return boolean Returns the new state
function M.set_enabled(enabled)
	default_config.enabled = enabled
	
	-- Lazy load system IME module
	if not system_ime_module then
		system_ime_module = require("vietnamese.system-ime")
	end
	
	-- When Vietnamese input is enabled, disable system IME
	-- When disabled, restore system IME
	if enabled then
		system_ime_module.disable()
	else
		system_ime_module.enable()
	end
	
	return enabled
end

--- Toggle enabled state
--- @return boolean New state after toggle
function M.toggle_enabled()
	return M.set_enabled(not default_config.enabled)
end

--- Get current input method name
--- @return string Method name (e.g., "telex")
function M.get_input_method()
	return default_config.input_method
end

--- Set input method
--- Clears cached method config to force reload
--- @param method string Method name
function M.set_input_method(method)
	default_config.input_method = method or "telex"
	active_method_config = nil -- Clear cache
end

--- Deep merge user config into defaults
--- Handles arrays and dictionaries recursively
--- @param defaults table Base configuration
--- @param overrides table|nil User overrides
--- @return table Merged configuration
local function merge_user_config(defaults, overrides)
	-- Fast paths for nil cases
	if overrides == nil then
		return defaults
	elseif defaults == nil then
		return overrides
	end
	
	local default_type = type(defaults)
	local override_type = type(overrides)
	
	-- Type mismatch: Keep defaults
	if default_type ~= override_type then
		return defaults
	elseif default_type ~= "table" then
		return overrides
	end
	
	-- Array handling: Append overrides to defaults
	if defaults[1] ~= nil then
		local def_len = #defaults
		for i = 1, #overrides do
			defaults[def_len + i] = overrides[i]
		end
		return defaults
	end
	
	-- Dictionary handling: Deep merge
	for key, value in pairs(overrides) do
		defaults[key] = merge_user_config(defaults[key], value)
	end
	
	return defaults
end

--- Apply user configuration
--- @param user_config table User configuration overrides
function M.set_user_config(user_config)
	merge_user_config(default_config, user_config)
end

--- Get entire configuration
--- @return table Configuration object
function M.get_config()
	return default_config
end

--- Get method configuration with caching and fallback
--- Supports both built-in and custom methods
--- @return table Method configuration
function M.get_method_config()
	-- Return cached if available
	if active_method_config then
		return active_method_config
	end
	
	local active_method = default_config.input_method
	
	-- Try built-in method first
	if tbl_contains(SUPPORTED_METHODS, active_method) then
		active_method_config = require(METHOD_CONFIG_PATH .. active_method)
	else
		-- Try custom method
		local custom_config = default_config.custom_methods[active_method]
		local mc_util = require("vietnamese.util.method-config")
		
		if mc_util.validate_config(custom_config) then
			active_method_config = custom_config
		else
			-- Fallback to first supported method
			active_method_config = require(METHOD_CONFIG_PATH .. SUPPORTED_METHODS[1])
		end
	end
	
	return active_method_config
end

--- Check if filetype is excluded
--- @param filetype string Filetype to check
--- @return boolean True if excluded
function M.is_excluded_filetype(filetype)
	if type(filetype) ~= "string" then
		return false
	end
	return tbl_contains(default_config.excluded.filetypes, filetype)
end

--- Check if buftype is excluded
--- @param buftype string Buftype to check
--- @return boolean True if excluded
function M.is_excluded_buftype(buftype)
	if type(buftype) ~= "string" then
		return false
	end
	return tbl_contains(default_config.excluded.buftypes, buftype)
end

--- Get all supported method names
--- Includes built-in and custom methods
--- @return table Array of method names
function M.get_support_methods()
	local methods = vim.deepcopy(SUPPORTED_METHODS)
	local custom_keys = vim.tbl_keys(default_config.custom_methods)
	return vim.list_extend(methods, custom_keys)
end

return M


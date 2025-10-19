local M = {}

-- Method configuration registry
local METHOD_CONFIGS = {
	telex = "vietnamese.method.telex",
	vni = "vietnamese.method.vni",
	viqr = "vietnamese.method.viqr",
}

-- Performance: Cache loaded configs to avoid repeated requires
local loaded_configs = {}

--- Get method configuration with lazy loading and caching
--- @param method_name string Name of the input method
--- @return table|nil config Method configuration or nil if not found
function M.get_config(method_name)
	-- Return cached if available
	if loaded_configs[method_name] then
		return loaded_configs[method_name]
	end
	
	local module_path = METHOD_CONFIGS[method_name]
	if not module_path then
		return nil
	end
	
	-- Handle both string paths and direct table configs
	local config
	if type(module_path) == "string" then
		local ok, result = pcall(require, module_path)
		if not ok then
			return nil
		end
		config = result
	else
		config = module_path
	end
	
	-- Cache for future calls
	loaded_configs[method_name] = config
	return config
end

--- Register custom input method
--- @param name string Method name
--- @param config table Method configuration
--- @return boolean success True if registered successfully
function M.register(name, config)
	local mc_util = require("vietnamese.util.method-config")
	if not mc_util.validate_config(config) then
		return false
	end
	
	METHOD_CONFIGS[name] = config
	loaded_configs[name] = nil -- Clear cache
	
	return true
end

--- Get all available method names
--- @return table names Array of method names
function M.get_all_names()
	local names = {}
	local count = 0
	
	for name in pairs(METHOD_CONFIGS) do
		count = count + 1
		names[count] = name
	end
	
	return names
end

--- Clear all cached configs (for testing/debugging)
function M.clear_cache()
	loaded_configs = {}
end

return M


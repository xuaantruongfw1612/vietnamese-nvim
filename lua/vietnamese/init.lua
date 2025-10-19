local M = {}

--- Setup Vietnamese input plugin
--- Entry point called by users in their Neovim config
--- @param user_config table|nil Optional user configuration overrides
function M.setup(user_config)
	-- Step 1: Load and merge user configuration
	require("vietnamese.config").set_user_config(user_config)
	
	-- Step 2: Setup system IME management (disable conflicting IMEs)
	require("vietnamese.system-ime").setup()
	
	-- Step 3: Setup core input engine (autocmds and processing logic)
	require("vietnamese.engine").setup()
	
	-- Step 4: Register user commands (VietnameseToggle, etc.)
	require("vietnamese.command")
end

return M


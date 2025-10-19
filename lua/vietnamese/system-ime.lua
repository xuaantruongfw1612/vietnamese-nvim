-- Performance: Cache vim functions
local executable = vim.fn.executable
local vim_system = vim.system

-- Constants
local MAX_RETRY = 5 -- Maximum retry attempts for IME commands

--- IME (Input Method Editor) class
--- Manages external system IMEs like Ibus, Fcitx
--- @class IME
--- @field name string IME display name
--- @field enabled_cmd string[] Command to enable IME
--- @field disabled_cmd string[] Command to disable IME
--- @field installed boolean Whether IME is installed on system
--- @field disabled boolean Current IME state
local IME = {}
IME.__index = IME

--- Create new IME instance
--- Checks if IME executables are available on system
--- @param name string IME display name (e.g., "Ibus", "Fcitx5")
--- @param enabled_cmd string[] Command to enable (e.g., {"ibus-daemon", "-drx"})
--- @param disabled_cmd string[] Command to disable (e.g., {"ibus", "exit"})
--- @return IME instance IME object
function IME:new(name, enabled_cmd, disabled_cmd)
	return setmetatable({
		name = name,
		enabled_cmd = enabled_cmd or {},
		disabled_cmd = disabled_cmd or {},
		-- Check if both enable and disable commands are executable
		installed = executable(enabled_cmd[1]) == 1 and executable(disabled_cmd[1]) == 1,
		disabled = false, -- Assume enabled on startup
	}, self)
end

--- Retry command execution with exponential backoff
--- Used for IME commands which may fail due to timing issues
--- @param cmd string[] Command array to execute
--- @param max_retries integer Maximum retry attempts
--- @param on_success function? Callback on successful execution
--- @param on_error function? Callback on error (receives output and attempt number)
--- @param attempt integer? Current attempt number (internal)
local function retry_cmd(cmd, max_retries, on_success, on_error, attempt)
	attempt = attempt or 1
	
	-- Base case: Exceeded max retries
	if attempt > max_retries then
		return
	end
	
	-- Execute command asynchronously
	vim_system(cmd, {}, function(out)
		if out and out.code == 0 then
			-- Success: Execute callback
			if on_success then
				on_success(out)
			end
		else
			-- Failure: Execute error callback and retry
			if on_error then
				on_error(out, attempt)
			end
			-- Recursive retry
			retry_cmd(cmd, max_retries, on_success, on_error, attempt + 1)
		end
	end)
end

--- Enable this IME
--- Restores system IME when leaving Neovim
function IME:enable()
	-- Skip if not installed or already enabled
	if not self.installed or not self.disabled then
		return
	end
	
	local name = self.name
	
	local notified = false
	
	retry_cmd(self.enabled_cmd, MAX_RETRY, function()
		self.disabled = false
		
		if not notified then
			notified = true
			-- ❌ OPTIONAL: Comment out this line to disable all notifications
			-- require("vietnamese.notifier").info(name .. " has been enabled.")
		end
	end)
end

--- Disable this IME
--- Disables system IME when entering Neovim (prevents conflicts)
function IME:disable()
	-- Skip if not installed or already disabled
	if not self.installed or self.disabled then
		return
	end
	
	local name = self.name
	
	local notified = false
	
	retry_cmd(self.disabled_cmd, MAX_RETRY, function()
		self.disabled = true
		
		if not notified then
			notified = true
			-- ❌ OPTIONAL: Comment out this line to disable all notifications
			-- require("vietnamese.notifier").info(name .. " has been disabled.")
		end
	end)
end

--- Supported IME configurations
--- Pre-instantiated to avoid repeated creation
local IME_SUPPORTEDS = {
	-- Ibus: Popular on Fedora, Ubuntu
	IME:new("Ibus", { "ibus-daemon", "-drx" }, { "ibus", "exit" }),
	
	-- Fcitx4: Legacy version
	IME:new("Fcitx4", { "fcitx-remote", "-o" }, { "fcitx-remote", "-c" }),
	
	-- Fcitx5: Modern version (recommended)
	IME:new("Fcitx5", { "fcitx5-remote", "-r" }, { "fcitx5-remote", "-c" }),
}

local M = {}

--- Enable all detected system IMEs
--- Called when leaving Neovim or losing focus
function M.enable()
	for i = 1, #IME_SUPPORTEDS do
		IME_SUPPORTEDS[i]:enable()
	end
end

--- Disable all detected system IMEs
--- Called when entering Neovim or gaining focus
--- Prevents conflicts with plugin's input method
function M.disable()
	for i = 1, #IME_SUPPORTEDS do
		IME_SUPPORTEDS[i]:disable()
	end
end

--- Setup system IME handling with autocmds
--- Manages IME state based on Neovim focus
function M.setup()
	local config = require("vietnamese.config")
	local AUGROUP = require("vietnamese.constant").AUGROUP
	
	-- Disable system IME on plugin startup
	M.disable()
	
	-- Setup focus tracking autocmds
	vim.api.nvim_create_autocmd({
		"FocusGained",  -- Neovim gains focus
		"FocusLost",    -- Neovim loses focus
		"VimLeave",     -- Neovim exits
	}, {
		group = AUGROUP,
		callback = function(args)
			-- Skip if plugin is disabled
			if not config.is_enabled() then
				return
			end
			
			if args.event == "FocusGained" then
				-- Disable system IME when Neovim gains focus
				M.disable()
			else
				-- Re-enable system IME when leaving Neovim
				M.enable()
			end
		end,
	})
end

return M


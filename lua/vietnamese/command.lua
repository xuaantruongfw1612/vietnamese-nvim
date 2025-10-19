-- Performance: Cache API function to avoid repeated lookups
local nvim_create_user_command = vim.api.nvim_create_user_command

-- Lazy load modules to reduce startup time
local config, notifier

--- Get config module with lazy loading
--- @return table config Configuration module
local function get_config()
	if not config then
		config = require("vietnamese.config")
	end
	return config
end

--- Get notifier module with lazy loading
--- @return table notifier Notification module
local function get_notifier()
	if not notifier then
		notifier = require("vietnamese.notifier")
	end
	return notifier
end

--- Toggle Vietnamese input on/off
--- Shows notification with current state
nvim_create_user_command("VietnameseToggle", function()
	local cfg = get_config()
	local enabled = cfg.toggle_enabled()
	
	local notify = get_notifier()
	if enabled then
		notify.info("Vietnamese enabled")
	else
		notify.info("Vietnamese disabled")
	end
end, {})

--- Set input method (telex, vni, viqr, or custom)
--- @param args.args string Method name
nvim_create_user_command("VietnameseMethod", function(args)
	get_config().set_input_method(args.args)
end, {
	nargs = 1,
	complete = function()
		return get_config().get_support_methods()
	end,
})

--- Set tone orthography strategy (modern or old)
--- Modern: Uses precomputed positions
--- Old: Uses traditional rules
nvim_create_user_command("VietnameseToneStrategy", function(args)
	get_config().set_orthography_strategy(args.args)
end, {
	nargs = 1,
	complete = function()
		return vim.tbl_values(get_config().OrthographyStrategy)
	end,
})


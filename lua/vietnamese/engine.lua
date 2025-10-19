-- Performance: Cache global functions
local vim, type = vim, type
local api = vim.api
local v = vim.v

-- Cache Neovim API functions to avoid repeated table lookups
local nvim_win_get_cursor = api.nvim_win_get_cursor
local nvim_win_set_cursor = api.nvim_win_set_cursor
local nvim_buf_set_text = api.nvim_buf_set_text
local nvim_buf_get_text = api.nvim_buf_get_text
local nvim_create_autocmd = api.nvim_create_autocmd
local nvim_create_namespace = api.nvim_create_namespace

local util = require("vietnamese.util")

-- Cache frequently used utility functions
local is_vietnamese_char = util.is_vietnamese_char
local reverse_list = util.reverse_list
local iter_chars = util.iter_chars
local iter_chars_reverse = util.iter_chars_reverse

-- Constants: Prevent processing overly long sequences
local THRESHOLD_WORD_LEN = 8
local WORST_CASE_WORD_LEN = THRESHOLD_WORD_LEN * 2 + 2 -- Account for UTF-8 multi-byte

local M = {}

--- Check if character is a diacritic key for current method
--- Supports custom is_diacritic_pressed function in method config
--- @param char string Input character
--- @param method_config table Method configuration
--- @return boolean True if character triggers diacritic processing
local function is_diacritic_pressed(char, method_config)
	-- Use custom function if provided
	if type(method_config.is_diacritic_pressed) == "function" then
		return method_config.is_diacritic_pressed(char)
	end
	
	-- Default: Check if key is tone, tone removal, or shape key
	local method_util = require("vietnamese.util.method-config")
	return method_util.is_tone_key(char, method_config)
		or method_util.is_tone_removal_key(char, method_config)
		or method_util.is_shape_key(char, method_config)
end

--- Collect Vietnamese characters to the left of cursor
--- Stops at first non-Vietnamese character or threshold
--- @param bufnr integer Buffer number
--- @param row_0based integer Row (0-indexed)
--- @param col_0based integer Column byte offset (0-indexed)
--- @return table left_chars Array of characters (reversed, will be reversed again)
--- @return integer count Number of characters collected
local function collect_left_chars(bufnr, row_0based, col_0based)
	-- Calculate start position with bounds check
	local start_col = col_0based - WORST_CASE_WORD_LEN
	if start_col < 0 then
		start_col = 0
	end
	
	-- Fetch text chunk from buffer
	local text_chunk = nvim_buf_get_text(bufnr, row_0based, start_col, row_0based, col_0based, {})[1]
	
	if not text_chunk or text_chunk == "" then
		return {}, 0
	end
	
	-- Collect characters moving backwards
	local collected = {}
	local count = 0
	
	for _, ch in iter_chars_reverse(text_chunk) do
		if is_vietnamese_char(ch) then
			count = count + 1
			collected[count] = ch
		else
			break -- Stop at boundary (space, punctuation, etc.)
		end
		
		if count == THRESHOLD_WORD_LEN then
			break -- Prevent excessive collection
		end
	end
	
	-- Reverse to get correct order (collected backwards)
	return reverse_list(collected, count), count
end

--- Collect Vietnamese characters to the right of cursor
--- @param bufnr integer Buffer number
--- @param row_0based integer Row (0-indexed)
--- @param col_0based integer Column byte offset (0-indexed)
--- @return table right_chars Array of characters
--- @return integer count Number of characters collected
local function collect_right_chars_from_cursor(bufnr, row_0based, col_0based)
	local text_chunk = nvim_buf_get_text(
		bufnr,
		row_0based,
		col_0based,
		row_0based,
		col_0based + WORST_CASE_WORD_LEN,
		{}
	)[1]
	
	if not text_chunk or text_chunk == "" then
		return {}, 0
	end
	
	local collected = {}
	local count = 0
	
	for _, ch in iter_chars(text_chunk) do
		if is_vietnamese_char(ch) then
			count = count + 1
			collected[count] = ch
		else
			break
		end
		
		if count == THRESHOLD_WORD_LEN then
			break
		end
	end
	
	return collected, count
end

--- Find complete Vietnamese word under cursor
--- Combines left and right character collections
--- @param bufnr integer Buffer number
--- @param row_0based integer Row (0-indexed)
--- @param col_0based integer Column byte offset (0-indexed)
--- @return table|nil word_chars Character array (nil if invalid)
--- @return integer word_len Total word length
--- @return integer inserted_idx Where new character will be inserted (1-based)
local function find_vnword_under_cursor(bufnr, row_0based, col_0based)
	-- Collect from left
	local left_chars, left_len = collect_left_chars(bufnr, row_0based, col_0based)
	
	-- Validation: Must have at least one char and not hit threshold
	if left_len == THRESHOLD_WORD_LEN or left_len < 1 then
		return nil, 0, 0
	end
	
	-- Collect from right
	local right_chars, right_len = collect_right_chars_from_cursor(bufnr, row_0based, col_0based)
	
	local word_len = left_len + right_len
	
	if word_len >= THRESHOLD_WORD_LEN then
		return nil, 0, 0 -- Too long, likely not a single word
	end
	
	-- Merge: Left chars already correct order, append right
	local word_chars = left_chars
	for i = 1, right_len do
		word_chars[left_len + i] = right_chars[i]
	end
	
	-- Insert position is after left chars (before right chars)
	return word_chars, word_len, left_len + 1
end

M.find_vnword_under_cursor = find_vnword_under_cursor

--- Setup engine with autocmds and state management
function M.setup()
	local NAMESPACE = nvim_create_namespace("VietnameseEngine")
	local AUGROUP = require("vietnamese.constant").AUGROUP
	local config = require("vietnamese.config")
	
	-- Optional: Integration with bim.nvim plugin
	local bim_ok, bim_handler = pcall(require, "bim.handler")
	
	-- State: Track insertion process across autocmd events
	local inserted_char = ""        -- Last typed character
	local working_bufnr = -1         -- Buffer being processed
	local cword, cwlen, inserted_idx = nil, 0, 0  -- Word under cursor
	local inserting = false          -- Flag: InsertCharPre -> TextChangedI
	local delete_pressed = false     -- Flag: Backspace/Delete key
	local is_vowel_pressed = false   -- Flag: Typed char is vowel
	local is_diacritic_key_pressed = false  -- Flag: Typed char is diacritic key
	
	--- Reset all state variables
	local function reset_state()
		cword, cwlen, inserted_idx = nil, 0, 0
		is_vowel_pressed, is_diacritic_key_pressed = false, false
	end
	
	--- Register vim.on_key callback
	local function register_onkey(cb)
		vim.on_key(cb, NAMESPACE)
	end
	
	--- Unregister vim.on_key callback
	local function unregister_onkey()
		vim.on_key(nil, NAMESPACE)
	end
	
	--- Detect backspace key (UTF-8 byte sequence)
	--- @param key string Key code
	--- @return boolean
	local function is_backspace(key)
		if #key ~= 3 then
			return false
		end
		local b1, b2, b3 = string.byte(key, 1, 3)
		return b1 == 128 and b2 == 107 and b3 == 98
	end
	
	--- Detect delete key (UTF-8 byte sequence)
	--- @param key string Key code
	--- @return boolean
	local function is_delete(key)
		if #key ~= 3 then
			return false
		end
		local b1, b2, b3 = string.byte(key, 1, 3)
		return b1 == 128 and b2 == 107 and b3 == 68
	end
	
	-- Autocmd: Manage vim.on_key registration based on insert mode
	nvim_create_autocmd({ "InsertEnter", "InsertLeave" }, {
		group = AUGROUP,
		callback = function(args)
			if config.is_enabled() and config.is_buf_enabled(args.buf) and args.event == "InsertEnter" then
				-- Register key tracking on insert enter
				register_onkey(function(_, typed)
					delete_pressed = is_backspace(typed) or is_delete(typed)
					inserted_char = typed
				end)
			else
				-- Unregister on insert leave or disabled buffer
				unregister_onkey()
			end
		end,
	})
	
	-- Autocmd: Main processing logic
	-- InsertCharPre: Detect what's being typed
	-- TextChangedI: Process and transform the word
	nvim_create_autocmd({ "InsertCharPre", "TextChangedI" }, {
		group = AUGROUP,
		callback = function(args)
			local bufnr = args.buf
			
			-- Early exit: Disabled or excluded buffer
			if not config.is_enabled() or not config.is_buf_enabled(bufnr) then
				return
			end
			
			-- Event 1: InsertCharPre (before character inserted)
			if args.event == "InsertCharPre" then
				if v.char == inserted_char then
					inserting = true
					working_bufnr = bufnr
					is_vowel_pressed = util.is_level1_vowel(inserted_char)
					is_diacritic_key_pressed = is_diacritic_pressed(inserted_char, config.get_method_config())
					
					-- Only collect word if relevant key pressed
					if is_diacritic_key_pressed or is_vowel_pressed then
						local pos = nvim_win_get_cursor(0)
						cword, cwlen, inserted_idx = find_vnword_under_cursor(bufnr, pos[1] - 1, pos[2])
						return
					end
				end
				
				reset_state()
				return
			end
			
			-- Event 2: TextChangedI (after character inserted)
			
			-- Validation: Same buffer as InsertCharPre
			if working_bufnr ~= bufnr then
				reset_state()
				return
			end
			
			-- Validation: Must be inserting
			if not inserting then
				if delete_pressed then
					-- TODO: Handle backspace/delete
					return
				end
				return
			end
			
			inserting = false
			
			-- Nothing to process
			if not cword then
				return
			end
			
			local method_config = config.get_method_config()
			if not method_config then
				reset_state()
				return
			end
			
			-- Create word engine instance
			local changed = false
			local WordEngine = require("vietnamese.engine.word-engine")
			local word_engine = WordEngine:new(cword, cwlen, inserted_char, inserted_idx)
			
			-- Try diacritic processing first
			if is_diacritic_key_pressed
				and word_engine:is_potential_diacritic_key(method_config)
				and word_engine:is_potential_vnword()
			then
				changed = word_engine:processes_diacritic(
					method_config,
					config.get_orthography_strategy()
				)
			end
			
			-- Try vowel processing if no change yet
			if not changed and is_vowel_pressed then
				changed = word_engine:processes_new_vowel(
					method_config,
					config.get_orthography_strategy()
				)
			end
			
			-- Nothing changed, exit
			if not changed then
				reset_state()
				return
			end
			
			-- Apply transformation to buffer
			local pos = nvim_win_get_cursor(0)
			local row, col = pos[1], pos[2]
			local row_0based = row - 1
			
			local new_word = word_engine:tostring()
			local wstart, wend = word_engine:col_bounds(col)
			
			-- Replace old word with transformed word
			nvim_buf_set_text(0, row_0based, wstart, row_0based, wend, { new_word })
			
			-- Update cursor position if needed
			local new_cursor_col = word_engine:get_curr_cursor_col(col)
			if col ~= new_cursor_col then
				nvim_win_set_cursor(0, { row, new_cursor_col })
				
				-- Integration: Notify bim.nvim of cursor move
				if bim_ok then
					bim_handler.trigger_cursor_move_accepted()
				end
			end
			
			reset_state()
		end,
	})
end

return M


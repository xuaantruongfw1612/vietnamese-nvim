local M = {}

-- Performance: Lazy load sub-modules to avoid circular dependencies
local _char, _string_util, _table_util

--- Lazy load char module
local function get_char()
	if not _char then
		_char = require("vietnamese.util.char")
	end
	return _char
end

--- Lazy load string module
local function get_string()
	if not _string_util then
		_string_util = require("vietnamese.util.string")
	end
	return _string_util
end

--- Lazy load table module
local function get_table()
	if not _table_util then
		_table_util = require("vietnamese.util.table")
	end
	return _table_util
end

-- Character operations - Forward to char module
function M.lower_char(c)
	return get_char().lower_char(c)
end

function M.upper_char(c)
	return get_char().upper_char(c)
end

function M.is_lower(c)
	return get_char().is_lower(c)
end

function M.is_upper(c)
	return get_char().is_upper(c)
end

function M.level(c, level)
	return get_char().level(c, level)
end

function M.decompose_char(c)
	return get_char().decompose(c)
end

function M.is_vietnamese_vowel(c, strict)
	return get_char().is_vowel(c, strict)
end

function M.is_level1_vowel(c)
	return get_char().is_level1_vowel(c)
end

function M.is_vietnamese_char(char)
	return get_char().is_vietnamese(char)
end

function M.is_d(char)
	return get_char().is_d(char)
end

function M.has_tone_marked(c)
	return get_char().has_tone(c)
end

function M.has_shape(c)
	return get_char().has_shape(c)
end

function M.get_tone_mark(c)
	return get_char().get_tone(c)
end

function M.get_shape(c)
	return get_char().get_shape(c)
end

function M.strip_tone(c)
	return get_char().strip_tone(c)
end

function M.strip_shape(c)
	return get_char().strip_shape(c)
end

function M.strip_diacritics(c)
	return get_char().strip_all(c)
end

function M.merge_tone_lv2(lv2_c, tone)
	return get_char().merge_tone(lv2_c, tone)
end

function M.merge_diacritic(c, diacritic, force)
	return get_char().merge_diacritic(c, diacritic, force)
end

-- String operations - Forward to string module
function M.concat_tight_range(list, i, j, list_size)
	return get_string().concat_range(list, i, j, list_size)
end

function M.str2chars(str)
	return get_string().to_chars(str)
end

function M.iter_chars(str)
	return get_string().iter_chars(str)
end

function M.iter_chars_reverse(str)
	return get_string().iter_chars_reverse(str)
end

function M.lower(word)
	return get_string().lower(word)
end

function M.upper(word)
	return get_string().upper(word)
end

function M.byte_len(chars, chars_size, i, j)
	return get_string().byte_len(chars, chars_size, i, j)
end

-- Table operations - Forward to table module
function M.reverse_list(tbl, len)
	return get_table().reverse(tbl, len)
end

function M.copy_list(list, list_size)
	return get_table().copy(list, list_size)
end

function M.isort_b2(list, list_size, cmp)
	return get_table().insertion_sort(list, list_size, cmp)
end

-- Specialized functions kept in init.lua
local CONSTANT = require("vietnamese.constant")
local VOWEL_PRIORITY = CONSTANT.VOWEL_PRIORITY

--- Find vowel sequence boundaries in character array
--- Locates first and last vowel positions
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @return integer first First vowel index (-1 if not found)
--- @return integer last Last vowel index (-2 if not found)
--- @return boolean is_single True if only one vowel found
function M.find_vowel_seq_bounds(chars, chars_size)
	local first, last = -1, -2
	local char_mod = get_char()
	
	-- Find first vowel
	for i = 1, chars_size do
		if char_mod.is_vowel(chars[i]) then
			first = i
			
			-- Find last vowel (search backwards from end)
			for j = chars_size, i, -1 do
				if char_mod.is_vowel(chars[j]) then
					last = j
					break
				end
			end
			
			break
		end
	end
	
	return first, last, first == last
end

--- Check if character sequence could be a Vietnamese vowel sequence
--- Validates length and structure
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param strict boolean? If true, only base vowels allowed
--- @return boolean True if potential vowel sequence
function M.is_potential_vowel_seq(chars, chars_size, strict)
	local start, stop = M.find_vowel_seq_bounds(chars, chars_size)
	local len = stop - start + 1
	
	if len < 1 or len > 3 then
		return false -- Vietnamese vowel sequences are 1-3 chars
	end
	
	return len == 3 and get_char().is_vowel(chars[start + 1], strict) or true
end

--- Check if array contains at least one vowel
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param strict boolean? Strict vowel checking
--- @return boolean True if contains vowel
function M.some_vowels(chars, chars_size, strict)
	local char_mod = get_char()
	for i = 1, chars_size do
		if char_mod.is_vowel(chars[i], strict) then
			return true
		end
	end
	return false
end

--- Check if all characters in range are vowels
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param strict boolean? Strict vowel checking
--- @param i integer? Start index (default: 1)
--- @param j integer? End index (default: chars_size)
--- @return boolean True if all are vowels
function M.all_vowels(chars, chars_size, strict, i, j)
	local char_mod = get_char()
	for k = i or 1, j or chars_size do
		if not char_mod.is_vowel(chars[k], strict) then
			return false
		end
	end
	return true
end

--- Check if range has exactly one tone-marked character
--- Vietnamese words should have at most one tone mark
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param i integer? Start index
--- @param j integer? End index
--- @return boolean True if at most one tone mark
function M.unique_tone_marked(chars, chars_size, i, j)
	local found = false
	local char_mod = get_char()
	
	for k = i or 1, j or chars_size do
		if char_mod.has_tone(chars[k]) then
			if found then
				return false -- Multiple tone marks
			end
			found = true
		end
	end
	
	return true
end

-- Character repetition validation
-- Some consonants can repeat twice (oo, cc, nn, etc.)
local two_repetition_chars = {
	o = true, u = true, c = true, n = true,
	m = true, g = true, h = true, p = true, t = true,
}

--- Get maximum allowed repetition for a character
--- @param ch string Character
--- @return string lv1_char Level 1 (base) character
--- @return integer max_time Maximum allowed repetitions
local function get_max_repetition_time(ch)
	if not ch or ch == "" then
		return "", 0
	end
	
	local char_mod = get_char()
	local lv1_c = char_mod.lower_char(char_mod.level(ch, 1))
	return lv1_c, two_repetition_chars[lv1_c] and 2 or 1
end

--- Check if character repetitions exceed Vietnamese rules
--- Prevents invalid sequences like "aaa", "nnn"
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param i integer? Start index
--- @param j integer? End index
--- @return boolean True if repetition rules violated
function M.exceeded_repetition_time(chars, chars_size, i, j)
	local times = {}
	
	for k = i or 1, j or chars_size do
		local lv1c, max_time = get_max_repetition_time(chars[k])
		local curr_time = (times[lv1c] or 0) + 1
		
		if curr_time > max_time then
			return true
		end
		
		times[lv1c] = curr_time
	end
	
	return false
end

-- Buffer utilities
local vim = vim
local api = vim.api
local nvim_buf_get_text = api.nvim_buf_get_text

--- Convert column position to byte offset
--- Used for cursor position calculations
--- @param bufnr integer Buffer number
--- @param row0based integer Row (0-indexed)
--- @param col0based integer Column (0-indexed)
--- @return integer Byte offset
function M.col_to_byteoffset(bufnr, row0based, col0based)
	local text = nvim_buf_get_text(bufnr, row0based, 0, row0based, col0based, {})[1]
	return #(text or "")
end

--- Convert column position to cell index (display width)
--- @param bufnr integer Buffer number
--- @param row0based integer Row (0-indexed)
--- @param col0based integer Column (0-indexed)
--- @return integer Cell index
function M.col_to_cell_idx(bufnr, row0based, col0based)
	local text = nvim_buf_get_text(bufnr, row0based, 0, row0based, col0based, {})[1]
	return vim.fn.strdisplaywidth(text or "")
end

--- Calculate distance between two indices
--- @param start_idx integer Start index (1-based)
--- @param end_idx integer End index (1-based)
--- @return integer Distance
function M.calculate_distance(start_idx, end_idx)
	return end_idx - start_idx + 1
end

--- Check if 'u' and 'o' form valid combination
--- Vietnamese has special rules for uo, ươ sequences
--- @param u string Should be 'u' or 'ư'
--- @param o string Should be 'o', 'ơ', or 'ô'
--- @return boolean True if valid uo combination
function M.is_lower_uo(u, o)
	if u == "u" or u == "ư" then
		return o == "o" or o == "ơ" or o == "ô"
	end
	return false
end

--- Benchmark function execution time
--- @param func function Function to benchmark
--- @param ... any Arguments to pass to function
--- @return any Function results
function M.benchmark(func, ...)
	local uv = vim.uv or vim.loop
	local start_time = uv.hrtime()
	local result = { func(...) }
	local end_time = uv.hrtime()
	local elapsed_time = (end_time - start_time) / 1e6
	
	-- Optional: Log benchmark results
	-- vim.notify(string.format("Benchmark: %.2f ms", elapsed_time))
	
	return unpack(result)
end

return M


local analyzer = require("vietnamese.engine.analyzer")
local tone_module = require("vietnamese.engine.tone")
local diacritic_module = require("vietnamese.engine.diacritic")
local util = require("vietnamese.util")
local mc_util = require("vietnamese.util.method-config")

-- Cache commonly used functions
local lower_char = util.lower_char
local concat_tight_range = util.concat_tight_range
local level = util.level
local byte_len = util.byte_len
local tbl_insert = table.insert

--- @enum StructState
local StructState = {
	Unknown = 0,
	ShapeReady = 1,
	Invalid = 2,
	Valid = 3,
}

local StructValid = StructState.Valid
local StructInvalid = StructState.Invalid
local StructUnknown = StructState.Unknown
local StructShapeReady = StructState.ShapeReady

--- @class WordEngine
local WordEngine = {
	StructState = StructState,
}

WordEngine.__index = WordEngine

--- @class PrivateWordEngineFields
local _privates = setmetatable({}, { __mode = "k" })

--- Optimized clone and insert
--- @param chars table
--- @param chars_size integer
--- @param inserted_key string
--- @param inserted_idx integer
--- @return table new_chars
--- @return integer new_size
local function clone_and_insert(chars, chars_size, inserted_key, inserted_idx)
	local new_size = chars_size + 1
	local new_chars = {}
	
	-- Copy prefix
	for i = 1, inserted_idx - 1 do
		new_chars[i] = chars[i]
	end
	
	-- Insert new key
	new_chars[inserted_idx] = inserted_key
	
	-- Copy suffix
	for i = inserted_idx + 1, new_size do
		new_chars[i] = chars[i - 1]
	end
	
	return new_chars, new_size
end

--- Creates a new WordEngine instance
--- @param cword table
--- @param cwlen integer
--- @param inserted_key string
--- @param inserted_idx integer
--- @return WordEngine
function WordEngine:new(cword, cwlen, inserted_key, inserted_idx)
	local obj = setmetatable({}, self)
	local raw, raw_len = clone_and_insert(cword, cwlen, inserted_key, inserted_idx)
	
	_privates[obj] = {
		word = cword,
		wlen = cwlen,
		raw = raw,
		rawlen = raw_len,
		inserted_idx = inserted_idx,
		inserted_key = inserted_key,
		cursor_idx = inserted_idx + 1,
		struct_state = StructUnknown,
		tone_mark = nil,
		tone_mark_idx = -1,
		vowel_start = -1,
		vowel_end = -2,
		vowel_shift = 0,
		vnorms = nil,
	}
	
	return obj
end

--- Iterates over the characters in the word
--- @param use_raw boolean
--- @return fun(): integer|nil, string|nil
function WordEngine:iter_chars(use_raw)
	local p = _privates[self]
	local length = use_raw and p.rawlen or p.wlen
	
	if length < 1 then
		return function()
			return nil, nil
		end
	end
	
	local chars = use_raw and p.raw or p.word
	local i = 0
	
	return function()
		i = i + 1
		if i > length then
			return nil
		end
		return i, chars[i]
	end
end

--- Check if word is potentially Vietnamese
--- @return boolean
function WordEngine:is_potential_vnword()
	local p = _privates[self]
	local word, word_len = p.word, p.wlen
	
	if word_len > 1
		and not util.is_potential_vowel_seq(word, word_len)
		and not util.exceeded_repetition_time(word, word_len)
		and not util.unique_tone_marked(word, word_len)
	then
		return false
	end
	
	return true
end

--- Check if key is potential diacritic key
--- @param method_config table
--- @return boolean
function WordEngine:is_potential_diacritic_key(method_config)
	local p = _privates[self]
	local raw, inserted_key = p.raw, p.inserted_key
	
	for i = p.inserted_idx - 1, 1, -1 do
		if mc_util.get_diacritic(inserted_key, raw[i], method_config) then
			return true
		end
	end
	
	return false
end

--- Get inserted key
--- @return string
function WordEngine:inserted_key()
	return _privates[self].inserted_key
end

--- Process new vowel character
--- @param method_config table
--- @param tone_strategy string
--- @return boolean
function WordEngine:processes_new_vowel(method_config, tone_strategy)
	local p = _privates[self]
	local raw, inidx = p.raw, p.inserted_idx
	
	if (inidx > 1 and util.is_vietnamese_vowel(raw[inidx - 1]))
		or (inidx < p.rawlen and util.is_vietnamese_vowel(raw[inidx + 1]))
	then
		self:input_key()
		return self:update_tone_pos(method_config, tone_strategy)
	end
	
	return false
end

--- Restore raw characters to word
--- @param overrides table|nil
function WordEngine:restore_raw(overrides)
	local p = _privates[self]
	local word, word_len, raw, raw_len = p.word, p.wlen, p.raw, p.rawlen
	local stop = word_len > raw_len and word_len or raw_len
	
	if not overrides or next(overrides) == nil then
		for i = 1, stop do
			word[i] = raw[i]
		end
	else
		for i = 1, stop do
			word[i] = overrides[i] or raw[i]
		end
	end
	
	p.wlen = raw_len
end

--- Insert character at cursor position
function WordEngine:input_key()
	local p = _privates[self]
	local word, wlen = p.word, p.wlen
	
	if wlen < p.rawlen then
		tbl_insert(word, p.inserted_idx, p.inserted_key)
		p.wlen = wlen + 1
		p.struct_state = StructUnknown
	end
end

--- Get word length
--- @param use_raw boolean
--- @return integer
function WordEngine:length(use_raw)
	return use_raw and _privates[self].rawlen or _privates[self].wlen
end

--- Get word characters
--- @param use_raw boolean
--- @return table
function WordEngine:get(use_raw)
	local p = _privates[self]
	return use_raw and p.raw or p.word
end

--- Update tone mark position
--- @param method_config table
--- @param tone_strategy string
--- @return boolean
function WordEngine:update_tone_pos(method_config, tone_strategy)
	if self:analyze_structure() == StructInvalid then
		return false
	end
	
	local p = _privates[self]
	local tidx = p.tone_mark_idx
	
	if tidx < 1 then
		return false
	end
	
	local vowel, new_idx = self:find_tone_pos(tone_strategy, true)
	
	if not vowel or new_idx == tidx then
		return false
	end
	
	local word = p.word
	word[tidx] = level(word[tidx], 2)
	word[new_idx] = util.merge_tone_lv2(vowel, p.tone_mark)
	p.tone_mark_idx = new_idx
	
	return true
end

--- Convert to string
--- @param use_raw boolean
--- @return string
function WordEngine:tostring(use_raw)
	return concat_tight_range(use_raw and _privates[self].raw or _privates[self].word)
end

--- Find tone position
--- @param strategy string
--- @param force_recheck boolean|nil
--- @return string|nil
--- @return integer
function WordEngine:find_tone_pos(strategy, force_recheck)
	if self:analyze_structure() == StructInvalid then
		return nil, -1
	end
	
	local p = _privates[self]
	if p.vowel_start < 0 then
		return nil, -1
	end
	
	local word, vs, ve, tidx = p.word, p.vowel_start, p.vowel_end, p.tone_mark_idx
	
	-- Fast paths
	if vs == ve then
		return word[vs], vs
	elseif not force_recheck and tidx > 0 then
		return word[tidx], tidx
	end
	
	-- Use appropriate strategy
	if strategy == "old" then
		return tone_module.find_old_tone_pos(word, p.wlen, vs, ve, p.vnorms)
	end
	
	return tone_module.find_modern_tone_pos(word, p.wlen, vs, ve, p.vnorms)
end

--- Analyze word structure (optimized with early exits)
--- @param force boolean|nil
--- @return StructState
function WordEngine:analyze_structure(force)
	local p = _privates[self]
	
	if not force and p.struct_state ~= StructUnknown then
		return p.struct_state
	end
	
	local word, wlen = p.word, p.wlen
	local vs, ve = util.find_vowel_seq_bounds(word, wlen)
	
	-- No vowels found
	if vs < 1 then
		if wlen == 1 and util.is_d(word[1]) then
			p.struct_state = StructShapeReady
		else
			p.struct_state = StructInvalid
		end
		return p.struct_state
	end
	
	-- Validate onset
	local onset_end = analyzer.detect_onset(word, vs, ve)
	if onset_end < 0 then
		p.struct_state = StructInvalid
		return p.struct_state
	end
	
	-- Adjust vowel start for eaten vowels
	vs = analyzer.skip_eaten_vowels(onset_end, vs, ve)
	if vs < 1 then
		p.struct_state = StructInvalid
		return p.struct_state
	end
	
	-- Validate vowel sequence
	local status, vnorms = analyzer.detect_vowel_seq(word, wlen, vs, ve, level, lower_char)
	if status == analyzer.VowelSeqStatus.Invalid then
		p.struct_state = StructInvalid
		return p.struct_state
	elseif status == analyzer.VowelSeqStatus.Ambiguous then
		p.struct_state = StructShapeReady
	end
	
	-- Validate coda
	if not analyzer.validate_coda(word, wlen, ve) then
		p.struct_state = StructInvalid
		return p.struct_state
	end
	
	-- Detect tone mark
	p.tone_mark, p.tone_mark_idx = analyzer.detect_tone_mark(word, wlen, vs, ve, util.get_tone_mark)
	p.vowel_shift = vs - onset_end
	p.vowel_start, p.vowel_end = vs, ve
	p.vnorms = vnorms
	p.struct_state = StructValid
	
	return p.struct_state
end

--- Process diacritics
--- @param method_config table
--- @param tone_strategy string
--- @return boolean
function WordEngine:processes_diacritic(method_config, tone_strategy)
	if self:analyze_structure() == StructInvalid then
		return false
	end
	
	local p = _privates[self]
	local inkey = p.inserted_key
	
	if mc_util.is_tone_removal_key(inkey, method_config) then
		return diacritic_module.remove_tone(self, p, level)
		
	elseif mc_util.is_shape_key(inkey, method_config) then
		return diacritic_module.process_shape(
			self, p, method_config, tone_strategy, analyzer, util, mc_util
		)
		
	elseif mc_util.is_tone_key(inkey, method_config) then
		return diacritic_module.process_tone(
			self, p, method_config, tone_strategy, mc_util, util
		)
	end
	
	return false
end

--- Check if valid Vietnamese word
--- @return boolean
function WordEngine:is_valid_vietnamese_word()
	return self:analyze_structure() == StructValid
end

--- Get cell boundaries for cursor
--- @param cursor_cell_idx integer
--- @return integer start
--- @return integer stop
function WordEngine:cell_boundaries(cursor_cell_idx)
	local strdisplaywidth = vim.fn.strdisplaywidth
	local p = _privates[self]
	local raw, csidx = p.raw, p.cursor_idx
	
	local start = cursor_cell_idx - strdisplaywidth(concat_tight_range(raw, 1, csidx - 1))
	local stop = csidx > p.rawlen and cursor_cell_idx
		or cursor_cell_idx + strdisplaywidth(concat_tight_range(raw, csidx, p.rawlen))
	
	return start, stop
end

--- Get column boundaries for cursor
--- @param cursor_col_byteoffset integer
--- @return integer start
--- @return integer stop
function WordEngine:col_bounds(cursor_col_byteoffset)
	local p = _privates[self]
	local raw, rawlen, csidx = p.raw, p.rawlen, p.cursor_idx
	
	local start = cursor_col_byteoffset - byte_len(raw, rawlen, 1, csidx - 1)
	local stop = csidx > rawlen and cursor_col_byteoffset
		or cursor_col_byteoffset + byte_len(raw, rawlen, csidx, rawlen)
	
	return start, stop
end

--- Get current cursor column
--- @param old_col integer
--- @return integer
function WordEngine:get_curr_cursor_col(old_col)
	local p = _privates[self]
	local rawlen, wlen, csidx = p.rawlen, p.wlen, p.cursor_idx
	local start = old_col - byte_len(p.raw, rawlen, 1, csidx - 1)
	
	if wlen == rawlen then
		return start + byte_len(p.word, wlen, 1, csidx - 1)
	elseif wlen < rawlen then
		return start + byte_len(p.word, wlen, 1, p.inserted_idx - 1)
	end
	
	return old_col
end

return WordEngine


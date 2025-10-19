local CONSTANT = require("vietnamese.constant")
local Diacritic = CONSTANT.Diacritic

local M = {}

--- Remove tone mark from word (restore to level 2)
--- Used when tone removal key is pressed
--- @param self table WordEngine instance
--- @param p table Private fields
--- @param level_fn function Character level normalization function
--- @return boolean true if tone was removed
function M.remove_tone(self, p, level_fn)
	local word, tone, tidx = p.word, p.tone_mark, p.tone_mark_idx
	
	if not tone then
		self:input_key() -- No tone to remove, just insert key
		return false
	end
	
	-- Strip tone: restore character to level 2 (shape preserved, tone removed)
	word[tidx] = level_fn(word[tidx], 2)
	p.tone_mark = nil
	p.tone_mark_idx = -1
	return true
end

--- Apply or toggle tone marks
--- Handles tone replacement and removal logic
--- @param self table WordEngine instance
--- @param p table Private fields
--- @param method_config table Input method configuration
--- @param tone_strategy string "modern" or "old" orthography
--- @param mc_util table Method config utilities
--- @param util table General utilities
--- @return boolean true if tone was processed
function M.process_tone(self, p, method_config, tone_strategy, mc_util, util)
	local inserted_key, inserted_idx = p.inserted_key, p.inserted_idx
	
	if not inserted_key then
		return false
	end
	
	-- Find where tone should be placed based on orthography rules
	local main_vowel, tidx = self:find_tone_pos(tone_strategy)
	
	if not main_vowel or inserted_idx <= tidx then
		return false -- Can't apply tone before/at current position
	end
	
	-- Extract current state
	local lv2_vowel, removed_tone = util.strip_tone(main_vowel)
	local applying_tone = mc_util.get_tone_diacritic(inserted_key, lv2_vowel, method_config)
	
	if not applying_tone then
		return false -- Key doesn't map to a tone for this vowel
	elseif removed_tone == applying_tone then
		-- Toggle off: Same tone pressed again, remove it
		p.word[tidx] = lv2_vowel
		self:input_key()
		p.tone_mark = nil
		p.tone_mark_idx = -1
	else
		-- Apply new tone (replaces existing if any)
		p.word[tidx] = util.merge_tone_lv2(lv2_vowel, applying_tone)
		p.tone_mark = applying_tone
		p.tone_mark_idx = tidx
	end
	
	return true
end

--- Collect candidates for shape diacritic application
--- Analyzes which characters can receive the shape mark
--- @param chars table Character array
--- @param vs integer Vowel sequence start
--- @param ve integer Vowel sequence end
--- @param inkey string Inserted key
--- @param inidx integer Insert position
--- @param method_config table Input method config
--- @param util table Utilities
--- @param mc_util table Method config utilities
--- @return table effects Array of effect candidates
--- @return integer ecount Number of candidates
function M.collect_effects(chars, vs, ve, inkey, inidx, method_config, util, mc_util)
	if inidx < 2 then
		return {}, 0 -- Need at least one previous char
	end
	
	local strip_shape = util.strip_shape
	local get_shape_diacritic = mc_util.get_shape_diacritic
	local is_d = util.is_d
	
	local effects = {}
	
	-- Special case: Check đ/Đ (horizontal stroke) first
	local char1 = chars[1]
	local horizontal_stroke = is_d(char1) and get_shape_diacritic(inkey, char1, method_config)
	
	if horizontal_stroke then
		local char_without_shape, existing_shape = strip_shape(char1)
		effects[1] = {
			idx = 1,
			char = char1,
			char_without_shape = char_without_shape,
			existing_shape = existing_shape,
			target_shape = horizontal_stroke,
		}
		return effects, 1
	end
	
	-- Check vowels in sequence for shape marks (â, ă, ơ, ư, etc.)
	local ecount = 0
	local end_idx = ve < inidx and ve or inidx
	
	for i = vs, end_idx do
		local c = chars[i]
		local shape_diacritic = get_shape_diacritic(inkey, c, method_config)
		
		if shape_diacritic then
			local char_without_shape, existing_shape = strip_shape(c)
			ecount = ecount + 1
			effects[ecount] = {
				idx = i,
				char = c,
				char_without_shape = char_without_shape,
				existing_shape = existing_shape,
				target_shape = shape_diacritic,
			}
		end
	end
	
	return effects, ecount
end

--- Process shape diacritics with special case handling
--- Handles: single shapes, dual horn (ươ), and prioritization
--- @param self table WordEngine instance
--- @param p table Private fields
--- @param method_config table Input method config
--- @param tone_strategy string Orthography strategy
--- @param analyzer table Analyzer module
--- @param util table Utilities
--- @param mc_util table Method config utilities
--- @return boolean true if shape was processed
function M.process_shape(self, p, method_config, tone_strategy, analyzer, util, mc_util)
	local word, wlen, vs, ve = p.word, p.wlen, p.vowel_start, p.vowel_end
	local effects, ecount = M.collect_effects(word, vs, ve, p.inserted_key, p.inserted_idx, method_config, util, mc_util)
	
	if ecount == 0 then
		return false
	end
	
	-- Special case: Dual horn for "ươ" sequence
	if ecount > 1 then
		local u, o = effects[1], effects[2]
		local uidx, oidx = u.idx, o.idx
		local lv1u, lv1o = util.level(u.char, 1), util.level(o.char, 1)
		
		-- Check if this is a "uo" combination that should become "ươ"
		local dual_horn = oidx < wlen -- Must have coda after
			and oidx - uidx == 1 -- Must be adjacent
			and (lv1u == "u" or lv1u == "U")
			and (lv1o == "o" or lv1o == "O")
			and (u.target_shape == Diacritic.Horn or o.target_shape == Diacritic.Horn)
		
		if dual_horn then
			if u.existing_shape == Diacritic.Horn and o.existing_shape == Diacritic.Horn then
				-- Toggle off: Remove both horns
				word[uidx] = u.char_without_shape
				word[oidx] = o.char_without_shape
				self:input_key()
				return true
			end
			
			-- Apply horn to both u and o
			word[uidx] = util.merge_diacritic(u.char, Diacritic.Horn)
			word[oidx] = util.merge_diacritic(o.char, Diacritic.Horn, true)
			
			-- Revalidate vowel sequence
			local status, new_vnorms = analyzer.detect_vowel_seq(
				word, wlen, vs, ve, util.level, util.lower_char
			)
			
			if status == analyzer.VowelSeqStatus.Valid then
				p.vnorms = new_vnorms
				p.struct_state = 3 -- StructValid
				self:update_tone_pos(method_config, tone_strategy)
				return true
			end
			
			self:input_key()
			return false
		end
		
		-- Priority: Characters with existing shapes come first
		util.isort_b2(effects, ecount, function(a, b)
			if a.existing_shape and not b.existing_shape then
				return true
			elseif not a.existing_shape and b.existing_shape then
				return false
			end
			return a.idx < b.idx
		end)
	end
	
	-- Try applying shape to each candidate
	for i = 1, ecount do
		local e = effects[i]
		local e_idx = e.idx
		
		if e.existing_shape == e.target_shape then
			-- Toggle off: Remove shape
			word[e_idx] = e.char_without_shape
			self:input_key()
			return true
			
		elseif e_idx < vs or e_idx > ve then
			-- Outside vowel sequence (e.g., đ): Apply directly
			word[e_idx] = util.merge_diacritic(e.char, e.target_shape)
			return true
		end
		
		-- Inside vowel sequence: Must revalidate
		word[e_idx] = util.merge_diacritic(e.char, e.target_shape, true)
		local status, new_vnorms = analyzer.detect_vowel_seq(
			word, wlen, vs, ve, util.level, util.lower_char
		)
		
		if status == analyzer.VowelSeqStatus.Valid then
			p.vnorms = new_vnorms
			p.struct_state = 3 -- StructValid
			self:update_tone_pos(method_config, tone_strategy)
			return true
		end
		
		-- Rollback if invalid
		word[e_idx] = e.char
	end
	
	self:input_key()
	return false
end

return M


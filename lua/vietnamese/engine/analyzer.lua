local CONSTANT = require("vietnamese.constant")
local ONSETS, CODAS, VOWEL_SEQS = CONSTANT.ONSETS, CONSTANT.CODAS, CONSTANT.VOWEL_SEQS

local M = {}

-- Performance: Cache string functions to avoid repeated lookups
local str_lower = string.lower
local tbl_concat = table.concat

--- Status codes for vowel sequence validation
--- @enum VowelSeqStatus
M.VowelSeqStatus = {
	Invalid = 0,
	Valid = 1,
	Ambiguous = 2,
}

local VowelSeqValid = M.VowelSeqStatus.Valid
local VowelSeqInvalid = M.VowelSeqStatus.Invalid
local VowelSeqAmbiguous = M.VowelSeqStatus.Ambiguous

-- Performance: Reusable buffer to avoid repeated table allocations
local seq_buffer = {}

--- Detect onset consonant cluster with early exit optimization
--- Handles special cases: qu, gi (consonant + vowel overlap)
--- @param chars table Character array
--- @param vowel_start integer First vowel position (1-based)
--- @param vowel_end integer Last vowel position (1-based)
--- @return integer onset_end Position where onset ends (-1 if invalid, >=0 if valid)
function M.detect_onset(chars, vowel_start, vowel_end)
	local cluster_len = vowel_start - 1
	
	-- Fast path: no onset
	if cluster_len == 0 then
		return 0
	elseif cluster_len > 3 then
		return -1 -- Vietnamese onsets are max 3 chars (e.g., "ngh")
	end
	
	local c1 = chars[1]
	
	if cluster_len == 1 then
		-- Special case: Check overlap first for "qu", "gi"
		if vowel_end > vowel_start then
			local two_char = (c1 .. chars[2]):lower()
			if ONSETS[two_char] then
				return 2 -- Onset overlaps with vowel (u in "qu", i in "gi")
			end
		end
		return ONSETS[str_lower(c1)] and 1 or -1
		
	elseif cluster_len == 2 then
		local onset = (chars[1] .. chars[2]):lower()
		return ONSETS[onset] and 2 or -1
		
	else -- cluster_len == 3
		local onset = (chars[1] .. chars[2] .. chars[3]):lower()
		return ONSETS[onset] and 3 or -1
	end
end

--- Adjust vowel start position when onset overlaps
--- Example: "qu" -> onset eats 'u', actual vowel starts after
--- @param onset_end integer Where onset ends
--- @param vowel_start integer Original vowel start
--- @param vowel_end integer Original vowel end
--- @return integer new_vowel_start Adjusted position (-1 if no vowels left)
function M.skip_eaten_vowels(onset_end, vowel_start, vowel_end)
	if onset_end < vowel_start then
		return vowel_start -- No overlap
	end
	
	local new_vs = onset_end + 1
	return new_vs > vowel_end and -1 or new_vs
end

--- Validate coda (final consonants) with lookup optimization
--- Vietnamese codas: c, ch, m, n, ng, nh, p, t
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param vowel_end integer Where vowel sequence ends
--- @return boolean true if valid coda or no coda
function M.validate_coda(chars, chars_size, vowel_end)
	local cluster_len = chars_size - vowel_end
	
	-- Fast paths
	if cluster_len == 0 then
		return true -- No coda (valid)
	elseif cluster_len == 1 then
		return CODAS[(chars[vowel_end + 1]):lower()] ~= nil
	elseif cluster_len == 2 then
		local coda = (chars[vowel_end + 1] .. chars[vowel_end + 2]):lower()
		return CODAS[coda] ~= nil
	end
	
	return false -- More than 2 chars = invalid
end

--- Detect and validate vowel sequence with normalization
--- Normalizes vowels to level 2 (no tone) for sequence matching
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param vowel_start integer First vowel position
--- @param vowel_end integer Last vowel position
--- @param level_fn function Normalize to level (1=base, 2=no tone)
--- @param lower_char_fn function Convert to lowercase
--- @return integer status VowelSeqStatus enum value
--- @return table|nil vnorms Normalized vowel mapping (index -> normalized char)
function M.detect_vowel_seq(chars, chars_size, vowel_start, vowel_end, level_fn, lower_char_fn)
	-- Fast path: Single vowel is always valid
	if vowel_start == vowel_end then
		local char = chars[vowel_start]
		local normalized = lower_char_fn(level_fn(char, 2))
		return VowelSeqValid, {[vowel_start] = normalized}
	end
	
	-- Build normalized sequence efficiently
	local vnorms = {}
	local seq_len = 0
	
	for i = vowel_start, vowel_end do
		local normalized = lower_char_fn(level_fn(chars[i], 2))
		vnorms[i] = normalized -- Sparse array: preserve original indices
		seq_len = seq_len + 1
		seq_buffer[seq_len] = normalized -- Dense buffer for concat
	end
	
	-- Performance: table.concat is faster than string concatenation in loops
	local seq_str = tbl_concat(seq_buffer, "", 1, seq_len)
	local seq_map = VOWEL_SEQS[seq_str]
	
	-- VOWEL_SEQS mapping: table = valid, false = ambiguous, nil = invalid
	if seq_map == false then
		return VowelSeqAmbiguous, vnorms -- Transitional sequence (e.g., "uo")
	elseif seq_map == nil then
		return VowelSeqInvalid, vnorms -- Not a Vietnamese sequence
	end
	
	return VowelSeqValid, vnorms
end

--- Find tone mark in vowel sequence with early exit
--- Vietnamese allows only ONE tone mark per word
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param vowel_start integer First vowel position
--- @param vowel_end integer Last vowel position
--- @param get_tone_mark_fn function Extract tone from character
--- @return Diacritic|nil tone Tone mark if found
--- @return integer position Where tone mark is (-1 if not found)
function M.detect_tone_mark(chars, chars_size, vowel_start, vowel_end, get_tone_mark_fn)
	for i = vowel_start, vowel_end do
		local tone = get_tone_mark_fn(chars[i])
		if tone then
			return tone, i -- Early exit on first tone found
		end
	end
	
	return nil, -1
end

return M


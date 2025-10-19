--- Type definitions for Vietnamese input plugin
--- Used for LSP completion and documentation

--- Plugin configuration
--- @class Config
--- @field enabled boolean Whether Vietnamese input is globally enabled
--- @field orthography OrthographyStrategy Tone placement strategy
--- @field input_method string Active input method name (e.g., "telex")
--- @field excluded {filetypes: string[], buftypes: string[]} Excluded buffer types
--- @field custom_methods table<string, MethodConfig> User-defined input methods

--- Input method configuration
--- Defines key mappings and behavior for an input method
--- @class MethodConfig
--- @field tone_keys table<string, Diacritic> Maps keys to tone diacritics (e.g., "s" -> Acute)
--- @field tone_removal_keys table<string, boolean> Keys that remove tone marks (e.g., "z" -> true)
--- @field shape_keys table<string, table<string, Diacritic>> Maps keys to shape effects per character
--- @field char_map table<string, table<string, string>>? Optional character substitution map
--- @field is_diacritic_pressed fun(char: string): boolean? Custom function to detect diacritic keys

--- Orthography strategy enum
--- @alias OrthographyStrategy "modern" | "old"

--- Example custom method config:
--- ```
--- {
---   tone_keys = {
---     ["s"] = Diacritic.Acute,    -- á
---     ["f"] = Diacritic.Grave,    -- à
---     ["r"] = Diacritic.Hook,     -- ả
---     ["x"] = Diacritic.Tilde,    -- ã
---     ["j"] = Diacritic.Dot,      -- ạ
---   },
---   tone_removal_keys = {
---     ["z"] = true,               -- Remove tone
---   },
---   shape_keys = {
---     ["w"] = {                   -- 'w' key effects
---       ["a"] = Diacritic.Circumflex,  -- a -> â
---       ["e"] = Diacritic.Circumflex,  -- e -> ê
---       ["o"] = Diacritic.Circumflex,  -- o -> ô
---       ["u"] = Diacritic.Horn,        -- u -> ư
---     },
---   },
--- }
--- ```

return {}


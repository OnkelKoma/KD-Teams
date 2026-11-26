Locales = Locales or {}

function L(key, ...)
    local lang = Locales[Config.Locale] or Locales.da or {}
    local str = lang[key] or (Locales.da and Locales.da[key]) or key
    if select('#', ...) > 0 then
        local ok, res = pcall(string.format, str, ...)
        if ok then return res end
    end
    return str
end

function LocaleTable()
    local out = {}
    for k, v in pairs(Locales.da or {}) do out[k] = v end
    for k, v in pairs(Locales[Config.Locale] or {}) do out[k] = v end
    return out
end

local _ = require("gettext")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local SensePicker = WidgetContainer:extend{
    name = "sensepicker",
}

function SensePicker:init()
    self:registerDictionaryAction()
end

function SensePicker:registerDictionaryAction()
    local dictionary = self.ui and self.ui.dictionary
    if not dictionary or type(dictionary.addToDictButtons) ~= "function" then
        return
    end

    local plugin = self
    dictionary:addToDictButtons({
        id = "sensepicker_meaning_in_context",
        menu_text = _("Meaning in context"),
        text = _("Meaning in context"),
        insert_first = true,
        show_func = function(dict_popup)
            return not dict_popup.is_wiki
                and type(dict_popup.lookupword) == "string"
                and dict_popup.lookupword ~= ""
        end,
        callback = function(dict_popup)
            plugin:showLookupMessage(dict_popup)
        end,
    })
end

local MAX_CONTEXT_WORDS = 15
local MAX_CONTEXT_CHARS = 600
local MAX_CANDIDATES = 8
local MAX_CANDIDATE_CHARS = 1200

local function normalizeDefinitionText(definition, is_html)
    if type(definition) ~= "string" then
        return nil
    end

    local text = definition
    if is_html then
        text = text:gsub("<[bB][rR] ?/?>", "\n")
            :gsub("</[pP]%s*>", "\n")
            :gsub("</[dD][iI][vV]%s*>", "\n")
            :gsub("<[^>]->", " ")
            :gsub("&nbsp;", " ")
            :gsub("&amp;", "&")
            :gsub("&lt;", "<")
            :gsub("&gt;", ">")
            :gsub("&quot;", '"')
            :gsub("&#39;", "'")
    end

    text = text:gsub("%s+", " "):match("^%s*(.-)%s*$")
    if text == "" then
        return nil
    end
    if #text > MAX_CANDIDATE_CHARS then
        local prefix = text:sub(1, MAX_CANDIDATE_CHARS)
        local scan = #prefix
        while scan > 0 do
            local byte = prefix:byte(scan)
            if byte < 0x80 or byte > 0xBF then
                break
            end
            scan = scan - 1
        end
        if scan > 0 then
            local lead = prefix:byte(scan)
            local expected = lead >= 0xF0 and 4 or lead >= 0xE0 and 3 or lead >= 0xC2 and 2 or 1
            if MAX_CANDIDATE_CHARS - scan + 1 ~= expected then
                prefix = prefix:sub(1, scan - 1)
            end
        end
        local word_boundary = prefix:match("^.*()%s+%S*$")
        if word_boundary then
            prefix = prefix:sub(1, word_boundary - 1)
        end
        text = prefix .. "…"
    end
    return text
end

local function extractSenseCandidates(dict_popup)
    if type(dict_popup) ~= "table" or type(dict_popup.results) ~= "table" then
        return {}
    end

    local candidates = {}
    local seen = {}
    for index, result in ipairs(dict_popup.results) do
        if #candidates >= MAX_CANDIDATES then
            break
        end
        if type(result) == "table" and not result.no_result and not result.lookup_cancelled then
            local text = normalizeDefinitionText(result.definition, result.is_html)
            if text then
                local duplicate_key = text:lower():gsub("%s+", " ")
                if not seen[duplicate_key] then
                    seen[duplicate_key] = true
                    table.insert(candidates, {
                        id = tostring(index),
                        result_index = index,
                        dictionary = type(result.dict) == "string" and result.dict or nil,
                        word = type(result.word) == "string" and result.word or nil,
                        text = text,
                        display_text = result.definition,
                    })
                end
            end
        end
    end
    return candidates
end

local function normalizeContext(word, previous, following)
    local parts = {}
    if type(previous) == "string" and previous ~= "" then
        table.insert(parts, previous)
    end
    if type(word) == "string" and word ~= "" then
        table.insert(parts, word)
    end
    if type(following) == "string" and following ~= "" then
        table.insert(parts, following)
    end

    local context = table.concat(parts, " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if #context > MAX_CONTEXT_CHARS then
        context = context:sub(1, MAX_CONTEXT_CHARS):gsub("%s+%S*$", "") .. "…"
    end
    return context
end

function SensePicker:getReadingContext()
    local highlight = self.ui and self.ui.highlight
    if not highlight or type(highlight.getSelectedWordContext) ~= "function" then
        return nil
    end

    local ok, previous, following = pcall(highlight.getSelectedWordContext, highlight, MAX_CONTEXT_WORDS)
    if not ok then
        return nil
    end
    return previous, following
end

function SensePicker:showLookupMessage(dict_popup)
    local word = dict_popup.lookupword or dict_popup.word or ""
    local candidates = extractSenseCandidates(dict_popup)
    local previous, following = self:getReadingContext()
    local context = normalizeContext(word, previous, following)
    local text
    if context ~= "" then
        text = T(_("Context for “%1”:\n%2"), word, context)
    else
        text = T(_("Could not read surrounding context for “%1”."), word)
    end
    if #candidates == 0 then
        text = text .. "\n\n" .. _("No usable dictionary senses were found.")
    else
        text = text .. "\n\n" .. T(_("Found %1 dictionary sense candidates."), #candidates)
    end
    UIManager:show(InfoMessage:new{ text = text })
end

return SensePicker

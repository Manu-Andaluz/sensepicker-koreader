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
    local previous, following = self:getReadingContext()
    local context = normalizeContext(word, previous, following)
    local text
    if context ~= "" then
        text = T(_("Context for “%1”:\n%2"), word, context)
    else
        text = T(_("Could not read surrounding context for “%1”."), word)
    end
    UIManager:show(InfoMessage:new{ text = text })
end

return SensePicker

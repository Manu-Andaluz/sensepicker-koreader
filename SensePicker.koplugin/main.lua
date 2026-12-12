local _ = require("gettext")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local NetworkMgr = require("ui/network/manager")
local Trapper = require("ui/trapper")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local T = require("ffi/util").template
local Jev = require("jev")

local SensePicker = WidgetContainer:extend{
    name = "sensepicker",
}

function SensePicker:init()
    self:registerDictionaryAction()
    if self.ui and self.ui.menu and self.ui.menu.registerToMainMenu then
        self.ui.menu:registerToMainMenu(self)
    end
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
            plugin:chooseSense(dict_popup)
        end,
    })
end

local MAX_CONTEXT_WORDS = 15
local MAX_CONTEXT_CHARS = 600
local MAX_WORD_CHARS = 120
local MAX_CANDIDATES = 8
local MAX_CANDIDATE_CHARS = 1200
local MIN_CONFIDENCE = 0.65

local function truncateUtf8(text, max_bytes)
    if #text <= max_bytes then
        return text
    end
    local prefix = text:sub(1, max_bytes)
    local scan = #prefix
    while scan > 0 do
        local byte = prefix:byte(scan)
        if byte < 0x80 or byte > 0xBF then
            break
        end
        scan = scan - 1
    end
    if scan == 0 then
        return ""
    end
    local lead = prefix:byte(scan)
    local expected = lead >= 0xF0 and 4 or lead >= 0xE0 and 3 or lead >= 0xC2 and 2 or 1
    if #prefix - scan + 1 ~= expected then
        prefix = prefix:sub(1, scan - 1)
    end
    return prefix
end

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
                        is_html = result.is_html == true,
                    })
                end
            end
        end
    end
    return candidates
end

local function getDisplayText(candidate)
    -- Keep the dictionary's original plain-text formatting for the reader. HTML
    -- entries need the normalized text because InfoMessage does not render HTML.
    local text = candidate.is_html and candidate.text or candidate.display_text
    if type(text) ~= "string" or text == "" then
        return candidate.text
    end
    if #text > MAX_CANDIDATE_CHARS then
        text = truncateUtf8(text, MAX_CANDIDATE_CHARS - #"…") .. "…"
    end
    return text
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
        context = truncateUtf8(context, MAX_CONTEXT_CHARS - #"…"):gsub("%s+%S*$", "") .. "…"
    end
    return context
end

local function hasSurroundingText(previous, following)
    return (type(previous) == "string" and previous:match("%S") ~= nil)
        or (type(following) == "string" and following:match("%S") ~= nil)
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

function SensePicker:addToMainMenu(menu_items)
    menu_items.sensepicker_settings = {
        text = _("SensePicker settings"),
        sub_item_table = {
            {
                text = _("Set TypeSafe API key"),
                callback = function()
                    self:showApiKeyDialog()
                end,
            },
            {
                text = _("Remove TypeSafe API key"),
                enabled_func = function()
                    return G_reader_settings:readSetting("sensepicker_typesafe_api_key") ~= nil
                end,
                callback = function()
                    G_reader_settings:delSetting("sensepicker_typesafe_api_key")
                    UIManager:show(InfoMessage:new{ text = _("TypeSafe API key removed.") })
                end,
            },
        },
    }
end

function SensePicker:showApiKeyDialog()
    local dialog
    dialog = InputDialog:new{
        title = _("TypeSafe API key"),
        input = "",
        text_type = "password",
        buttons = {
            {
                {
                    text = _("Cancel"),
                    id = "close",
                    callback = function()
                        UIManager:close(dialog)
                    end,
                },
                {
                    text = _("Save"),
                    is_enter_default = true,
                    callback = function()
                        local api_key = dialog:getInputText():match("^%s*(.-)%s*$")
                        UIManager:close(dialog)
                        if api_key ~= "" then
                            G_reader_settings:saveSetting("sensepicker_typesafe_api_key", api_key)
                            UIManager:show(InfoMessage:new{ text = _("TypeSafe API key saved in KOReader settings.") })
                        end
                    end,
                },
            },
        },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

local function outcomeMessage(outcome)
    local messages = {
        missing_credentials = _("Set your TypeSafe API key in SensePicker settings to use this feature."),
        missing_context = _("Could not read enough surrounding text for this lookup."),
        word_too_long = _("The selected lookup is too long to send safely. The regular dictionary results remain available."),
        no_candidates = _("No usable dictionary senses were found. The regular lookup is still available."),
        uncertain = _("The sense choice is uncertain. The regular dictionary results remain available."),
        network_error = _("Could not connect to TypeSafe. Check the network and try again."),
        http_error = _("TypeSafe could not complete the request. Check your API key and try again."),
        invalid_choice = _("TypeSafe returned a choice that does not match the dictionary results."),
        invalid_response = _("TypeSafe returned an unreadable response."),
        request_error = _("Could not prepare the TypeSafe request."),
    }
    return messages[outcome] or _("Meaning in context could not be selected. The regular lookup is still available.")
end

function SensePicker:chooseSense(dict_popup)
    local word = dict_popup.lookupword or dict_popup.word or ""
    if #word > MAX_WORD_CHARS then
        UIManager:show(InfoMessage:new{ text = outcomeMessage("word_too_long") })
        return
    end
    local candidates = extractSenseCandidates(dict_popup)
    if #candidates == 0 then
        UIManager:show(InfoMessage:new{ text = outcomeMessage("no_candidates") })
        return
    end

    local previous, following = self:getReadingContext()
    if not hasSurroundingText(previous, following) then
        UIManager:show(InfoMessage:new{ text = outcomeMessage("missing_context") })
        return
    end
    local context = normalizeContext(word, previous, following)

    local api_key = G_reader_settings:readSetting("sensepicker_typesafe_api_key")
    if type(api_key) ~= "string" or api_key == "" then
        UIManager:show(InfoMessage:new{ text = outcomeMessage("missing_credentials") })
        return
    end

    NetworkMgr:runWhenOnline(function()
        Trapper:wrap(function()
            local result, err = Jev.chooseSense(word, context, candidates, api_key)
            if not result then
                UIManager:show(InfoMessage:new{ text = outcomeMessage(err) })
                return
            end
            if result.confidence < MIN_CONFIDENCE then
                UIManager:show(InfoMessage:new{ text = outcomeMessage("uncertain") })
                return
            end
            UIManager:show(InfoMessage:new{
                text = T(_("Meaning of “%1” in this context:\n\n%2"), word, getDisplayText(result.candidate)),
            })
        end)
    end)
end

return SensePicker

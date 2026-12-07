local FONT_MAIN = "Interface\\AddOns\\ClassicUA_Wrath_335_QuestPatch\\fonts\\FRIZQT_UA.ttf"
local FONT_QUEST = "Interface\\AddOns\\ClassicUA_Wrath_335_QuestPatch\\fonts\\Morpheus_UA.ttf"

if DEFAULT_CHAT_FRAME then
    local _, size, flags = DEFAULT_CHAT_FRAME:GetFont()
    DEFAULT_CHAT_FRAME:SetFont(FONT_MAIN, size or 14, flags)
end

local function applyQuestFonts()
    local titleFonts = { QuestInfoTitleHeader, QuestProgressTitleText, QuestRewardTitleText }
    for _, obj in ipairs(titleFonts) do
        if obj and obj.SetFont then obj:SetFont(FONT_QUEST, 18) end
    end
    local textFonts = { 
        QuestInfoDescriptionText, QuestInfoObjectivesText, QuestProgressText, 
        QuestRewardText, QuestInfoRewardText
    }
    for _, obj in ipairs(textFonts) do
        if obj and obj.SetFont then obj:SetFont(FONT_MAIN, 13) end
    end

    -- Підключаємо кириличні шрифти для вікна Immersion
    if _G.ImmersionFrame and _G.ImmersionFrame.TalkBox then
        local tb = _G.ImmersionFrame.TalkBox
        if tb.NameFrame and tb.NameFrame.Name and tb.NameFrame.Name.SetFont then
            local _, sz, fl = tb.NameFrame.Name:GetFont()
            tb.NameFrame.Name:SetFont(FONT_QUEST, sz or 16, fl)
        end
        if tb.TextFrame and tb.TextFrame.Text and tb.TextFrame.Text.SetFont then
            local _, sz, fl = tb.TextFrame.Text:GetFont()
            tb.TextFrame.Text:SetFont(FONT_MAIN, sz or 14, fl)
        end
        if tb.Elements and tb.Elements.Content then
            local content = tb.Elements.Content
            if content.ObjectivesText and content.ObjectivesText.SetFont then
                content.ObjectivesText:SetFont(FONT_MAIN, 13)
            end
        end
    end
end

local byTitle = {}
local byId = {}
local recordCount = 0

local function cleanKey(str)
    if type(str) ~= "string" then return "" end
    str = string.gsub(str, "^%[%d+%+?%]%s*", "")
    str = string.gsub(str, "^%s*(.-)%s*$", "%1")
    return string.lower(str)
end

local function formatText(text)
    if type(text) ~= "string" then return text end
    local playerName = UnitName("player") or ""
    local playerClass = UnitClass("player") or ""
    local playerRace = UnitRace("player") or ""
    local isFemale = (UnitSex("player") == 3)

    text = string.gsub(text, "{\209\150\208\188'\209\143[^}]*}", playerName)
    text = string.gsub(text, "{\208\134\208\188'\209\143[^}]*}", playerName)
    text = string.gsub(text, "{\208\186\208\187\208\176\209\129[^}]*}", playerClass)
    text = string.gsub(text, "{\209\128\208\176\209\129\208\176[^}]*}", playerRace)
    text = string.gsub(text, "{\209\129\209\130\208\176\209\130\209\140:([^:}]+):([^}]+)}", function(male, female)
        return isFemale and female or male
    end)
    return text
end

function ClassicUA_Harvest()
    local tables = { 
        "quest_both", "quest_alliance", "quest_horde",
        "classic_quest_both", "classic_quest_alliance", "classic_quest_horde",
        "tbc_quest_both", "tbc_quest_alliance", "tbc_quest_horde",
        "wrath_quest_both", "wrath_quest_alliance", "wrath_quest_horde"
    }
    for _, name in ipairs(tables) do
        local records = _G[name]
        if type(records) == "table" then
            local side = "both"
            if string.find(name, "alliance") then side = "Alliance"
            elseif string.find(name, "horde") then side = "Horde" end

            for qId, entry in pairs(records) do
                if type(entry) == "table" and type(entry.en) == "string" then
                    entry._side = side
                    if type(qId) == "number" then
                        byId[qId] = entry
                    end
                    local key = cleanKey(entry.en)
                    if key ~= "" then
                        byTitle[key] = byTitle[key] or {}
                        table.insert(byTitle[key], entry)
                        recordCount = recordCount + 1
                    end
                end
            end
            _G[name] = nil
        end
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    ClassicUA_Harvest()
    applyQuestFonts()

    DEFAULT_CHAT_FRAME:AddMessage("|cff33cc66ClassicUA Quest Patch|r loaded; quests: " .. tostring(recordCount))
end)

local function setText(frameName, value)
    local frame = _G[frameName]
    if frame and frame.SetText and type(value) == "string" and value ~= "" then
        frame:SetText(formatText(value))
    end
end

local function findBestEntry(title, questId)
    if questId and byId[questId] then
        return byId[questId]
    end

    local list = byTitle[cleanKey(title)]
    if not list then return nil end
    if #list == 1 then return list[1] end

    local playerFaction = UnitFactionGroup("player")
    local filtered = {}
    for i = 1, #list do
        local e = list[i]
        if e._side == playerFaction or e._side == "both" then
            table.insert(filtered, e)
        end
    end
    if #filtered == 0 then filtered = list end
    if #filtered == 1 then return filtered[1] end

    local hasObjectives = false
    if _G.QuestLogFrame and _G.QuestLogFrame:IsVisible() then
        local numObj = GetNumQuestLeaderBoards and GetNumQuestLeaderBoards() or 0
        hasObjectives = (numObj > 0)
    else
        local objText = GetObjectiveText and GetObjectiveText() or ""
        hasObjectives = (string.find(objText, "%d+/%d+") ~= nil or string.find(objText, "slain") ~= nil)
    end

    for i = 1, #filtered do
        local e = filtered[i]
        local uaObj = e[3] or ""
        local baseHasNumbers = (string.find(uaObj, "%d+") ~= nil)
        if hasObjectives == baseHasNumbers then
            return e
        end
    end

    return filtered[1]
end

-- Переклад вікна аддона Immersion
local function translateImmersion(event)
    if not (_G.ImmersionFrame and _G.ImmersionFrame:IsShown()) then return end
    applyQuestFonts()

    local title = GetTitleText and GetTitleText()
    if not title or title == "" then return end

    local entry = findBestEntry(title, nil)
    if not entry then return end

    local tb = _G.ImmersionFrame.TalkBox
    if not tb then return end

    -- Назва квесту у заголовку Immersion
    if tb.NameFrame and tb.NameFrame.Name and entry[1] then
        tb.NameFrame.Name:SetText(formatText(entry[1]))
    end

    -- Основний текст діалогу (залежить від етапу: взяття, прогрес чи здача)
    local bodyText = entry[2]
    if event == "QUEST_PROGRESS" and entry[4] then
        bodyText = entry[4]
    elseif event == "QUEST_COMPLETE" and entry[5] then
        bodyText = entry[5]
    end

    if tb.TextFrame and tb.TextFrame.Text and bodyText then
        -- Якщо в Immersion увімкнена анімація друку тексту, оновлюємо її через SetText
        tb.TextFrame.Text:SetText(formatText(bodyText))
    end

    -- Цілі завдання в нижній картці Immersion
    if tb.Elements and tb.Elements.Content and tb.Elements.Content.ObjectivesText and entry[3] then
        tb.Elements.Content.ObjectivesText:SetText(formatText(entry[3]))
    end
end

local function translateAll(event)
    applyQuestFonts()

    local title = nil
    local questId = nil

    if _G.QuestLogFrame and _G.QuestLogFrame:IsVisible() then
        local index = GetQuestLogSelection and GetQuestLogSelection()
        if index and index > 0 then
            local qTitle, _, _, _, isHeader = GetQuestLogTitle(index)
            if not isHeader and type(qTitle) == "string" and qTitle ~= "" then
                title = qTitle
            end
            if type(GetQuestLink) == "function" then
                local link = GetQuestLink(index)
                if type(link) == "string" then
                    local idStr = string.match(link, "quest:(%d+)")
                    if idStr then questId = tonumber(idStr) end
                end
            end
        end
    end

    if not title or title == "" then
        title = GetTitleText and GetTitleText()
    end

    if not title or title == "" then return end

    local entry = findBestEntry(title, questId)
    if not entry then return end

    setText("QuestInfoTitleHeader", entry[1])
    setText("QuestInfoDescriptionText", entry[2])
    setText("QuestInfoObjectivesText", entry[3])
    setText("QuestProgressTitleText", entry[1])
    setText("QuestProgressText", entry[4])
    setText("QuestRewardTitleText", entry[1])
    setText("QuestRewardText", entry[5])
    setText("QuestInfoRewardText", entry[5])
end

if type(_G.QuestInfo_Display) == "function" then
    hooksecurefunc("QuestInfo_Display", function() translateAll() end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("QUEST_DETAIL")
frame:RegisterEvent("QUEST_PROGRESS")
frame:RegisterEvent("QUEST_COMPLETE")
frame:SetScript("OnEvent", function(self, event)
    translateAll(event)
    -- Запускаємо переклад Immersion з мікрозатримкою в 1 кадр, щоб Immersion встиг намалювати своє вікно
    local delay = CreateFrame("Frame")
    delay:SetScript("OnUpdate", function(d)
        d:SetScript("OnUpdate", nil)
        translateImmersion(event)
    end)
end)

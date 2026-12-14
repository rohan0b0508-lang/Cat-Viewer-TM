BINDING_HEADER_CAT = "Cat"
BINDING_NAME_CAT_TOGGLE = "Show or hide a cat"

local addonName = ...
local addonPath = "Interface\\AddOns\\" .. addonName .. "\\CatFrames\\"
if type(CatDB) ~= "table" then CatDB = {} end

local defaults = {
    maxImageWidth = math.max(120, (tonumber(CatDB.windowWidth) or 480) - 80),
    maxImageHeight = math.max(120, (tonumber(CatDB.windowHeight) or 540) - 110),
    offsetX = 0,
    offsetY = 0,
    minimapAngle = 220,
    frameDuration = 160,
    killRoulette = false,
    impatientMode = false,
    rouletteSeen = {},
    customAnimations = {},
}
for key, value in pairs(defaults) do
    if type(CatDB[key]) ~= type(value) then CatDB[key] = value end
end
CatDB.maxImageWidth = math.max(120, math.min(900, CatDB.maxImageWidth))
CatDB.maxImageHeight = math.max(120, math.min(900, CatDB.maxImageHeight))
CatDB.frameDuration = math.max(60, math.min(1000, CatDB.frameDuration))
CatDB.customAnimations = type(CatDB.customAnimations) == "table" and CatDB.customAnimations or {}
CatDB.rouletteSeen = type(CatDB.rouletteSeen) == "table" and CatDB.rouletteSeen or {}

local rarityInfo = {
    Common = { weight = 50, color = { 0.78, 0.78, 0.78 } },
    Uncommon = { weight = 35, color = { 0.25, 0.82, 0.35 } },
    Rare = { weight = 10, color = { 0.25, 0.55, 1.00 } },
    Epic = { weight = 4, color = { 0.72, 0.34, 1.00 } },
    Legendary = { weight = 1, color = { 1.00, 0.58, 0.12 } },
}

local builtInAnimations = type(CatGeneratedAnimations) == "table" and CatGeneratedAnimations or {
    { name = "buh", rarity = "Common", count = 30, width = 220, height = 220 },
    { name = "ceoofl9", rarity = "Rare", count = 15, width = 174, height = 163 },
    { name = "chineseleaf", rarity = "Uncommon", count = 33, width = 133, height = 187 },
    { name = "chonker", rarity = "Epic", count = 1, width = 147, height = 215 },
    { name = "cup", rarity = "Uncommon", count = 45, width = 108, height = 145 },
    { name = "fatt", rarity = "Uncommon", count = 50, width = 180, height = 180 },
    { name = "glorp", rarity = "Common", count = 22, width = 220, height = 220 },
    { name = "heart", rarity = "Common", count = 1, width = 180, height = 195 },
    { name = "knucks", rarity = "Rare", count = 1, width = 147, height = 232 },
    { name = "lunaistabby", rarity = "Uncommon", count = 44, width = 125, height = 187 },
    { name = "mimimimimimimi", rarity = "Rare", count = 31, width = 200, height = 249 },
    { name = "noted", rarity = "Legendary", count = 1, width = 169, height = 247 },
    { name = "ohno", rarity = "Uncommon", count = 42, width = 112, height = 112 },
    { name = "sleepy", rarity = "Rare", count = 46, width = 249, height = 249 },
    { name = "stare", rarity = "Common", count = 41, width = 249, height = 140 },
    { name = "stare2", rarity = "Epic", count = 1, width = 220, height = 141 },
    { name = "trapped", rarity = "Common", count = 30, width = 187, height = 249 },
}

local rouletteActive = false
local rouletteStep = 0
local rouletteSteps = 32
local rouletteScroll = 0
local rouletteSequence = {}
local rouletteSlots = 7
local rouletteCenterSlot = 4
local rouletteCardSize = 72
local rouletteStride = 80

local animations = {}
local function rebuildAnimations()
    animations = {}
    local seenNames = {}
    for _, animation in ipairs(builtInAnimations) do
        animations[#animations + 1] = animation
        seenNames[animation.name] = true
    end
    for _, animation in ipairs(CatDB.customAnimations) do
        if type(animation) == "table"
            and type(animation.name) == "string"
            and animation.name:match("^[%w_%-]+$")
            and type(animation.count) == "number" and animation.count >= 1 and animation.count <= 50
            and type(animation.width) == "number" and animation.width >= 1 and animation.width <= 256
            and type(animation.height) == "number" and animation.height >= 1 and animation.height <= 256
            and not seenNames[animation.name] then
            if not rarityInfo[animation.rarity] then animation.rarity = "Common" end
            animations[#animations + 1] = animation
            seenNames[animation.name] = true
        end
    end
end
rebuildAnimations()

local function pickRewardAnimation()
    local roll = math.random(100)
    local rarity = "Common"
    if CatDB.impatientMode then
        if roll <= 15 then
            rarity = "Common"
        elseif roll <= 35 then
            rarity = "Uncommon"
        elseif roll <= 60 then
            rarity = "Rare"
        elseif roll <= 80 then
            rarity = "Epic"
        else
            rarity = "Legendary"
        end
    elseif roll <= 50 then
        rarity = "Common"
    elseif roll <= 85 then
        rarity = "Uncommon"
    elseif roll <= 95 then
        rarity = "Rare"
    elseif roll <= 99 then
        rarity = "Epic"
    else
        rarity = "Legendary"
    end
    local choices = {}
    for _, animation in ipairs(animations) do
        if animation.rarity == rarity then choices[#choices + 1] = animation end
    end
    if #choices == 0 then
        for _, animation in ipairs(animations) do choices[#choices + 1] = animation end
    end
    return choices[math.random(#choices)]
end

local window = CreateFrame("Frame", "CatWindow", UIParent, "BasicFrameTemplateWithInset")
window:SetSize(220, 180)
window:SetPoint("CENTER", UIParent, "CENTER", CatDB.offsetX, CatDB.offsetY)
window:SetFrameStrata("DIALOG")
window:SetClampedToScreen(true)
window:SetMovable(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local centerX, centerY = UIParent:GetCenter()
    CatDB.offsetX = math.floor(x - centerX + 0.5)
    CatDB.offsetY = math.floor(y - centerY + 0.5)
end)

local function setFrameTitle(frame, text, withTrademark)
    local titleText = frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText)
    if titleText then
        titleText:SetText(text)
        titleText:ClearAllPoints()
        titleText:SetPoint("LEFT", frame, "TOPLEFT", 14, -16)
        if withTrademark then
            local trademark = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            trademark:SetText("™")
            trademark:SetTextColor(1, 0.82, 0.15)
            trademark:SetPoint("LEFT", titleText, "RIGHT", 1, 4)
        end
    end
    return titleText
end
local viewerTitle = setFrameTitle(window, "Cat Viewer", true)
local image
local rouletteViewport
local resultLabel
window:SetScript("OnHide", function()
    rouletteActive = false
    if rouletteViewport then rouletteViewport:Hide() end
    if image then image:Show() end
    if resultLabel then resultLabel:Hide() end
    if viewerTitle then viewerTitle:SetText("Cat Viewer") end
end)
local close = window.CloseButton
if close then
    close:SetScript("OnClick", function() window:Hide() end)
end

image = window:CreateTexture(nil, "ARTWORK")
image:SetPoint("TOP", window, "TOP", 0, -48)
resultLabel = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
resultLabel:SetPoint("TOP", image, "BOTTOM", 0, -7)
resultLabel:Hide()

local activeAnimation
local currentFrame = 1
local frameElapsed = 0
local lastAnimation

local loadedAnimation
local function setAtlasFrame(texture, animation, index)
    local columns = math.min(8, animation.count)
    local rows = math.ceil(animation.count / columns)
    local column = (index - 1) % columns
    local row = math.floor((index - 1) / columns)
    local cellWidth = animation.width + 2
    local cellHeight = animation.height + 2
    local atlasWidth = columns * cellWidth
    local atlasHeight = rows * cellHeight
    texture:SetTexCoord(
        (column * cellWidth + 1) / atlasWidth,
        (column * cellWidth + 1 + animation.width) / atlasWidth,
        (row * cellHeight + 1) / atlasHeight,
        (row * cellHeight + 1 + animation.height) / atlasHeight
    )
end

local function showFrame(index)
    if loadedAnimation ~= activeAnimation then
        image:SetTexture(addonPath .. activeAnimation.name .. ".tga")
        loadedAnimation = activeAnimation
    end
    setAtlasFrame(image, activeAnimation, index)
end

rouletteViewport = CreateFrame("Frame", nil, window)
rouletteViewport:SetSize(rouletteSlots * rouletteStride, 96)
rouletteViewport:SetPoint("CENTER", window, "CENTER", 0, -8)
rouletteViewport:SetClipsChildren(true)
rouletteViewport:Hide()
local reelBackground = rouletteViewport:CreateTexture(nil, "BACKGROUND")
reelBackground:SetAllPoints()
reelBackground:SetColorTexture(0.03, 0.025, 0.02, 0.95)

local rouletteCards = {}
for i = 1, rouletteSlots do
    local card = CreateFrame("Frame", nil, rouletteViewport)
    card:SetSize(rouletteCardSize, rouletteCardSize)
    local cardBackground = card:CreateTexture(nil, "BACKGROUND")
    cardBackground:SetAllPoints()
    cardBackground:SetColorTexture(0.12, 0.10, 0.08, 1)
    local cardImage = card:CreateTexture(nil, "ARTWORK")
    cardImage:SetPoint("CENTER", card, "CENTER", 0, 5)
    cardImage:SetSize(56, 56)
    local rarityText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rarityText:SetPoint("BOTTOM", card, "BOTTOM", 0, 1)
    rouletteCards[i] = { frame = card, image = cardImage, background = cardBackground, rarityText = rarityText }
end

local scopeLines = {}
local function addScopeLine(width, height, x, y)
    local line = rouletteViewport:CreateTexture(nil, "OVERLAY")
    line:SetTexture("Interface\\Buttons\\WHITE8X8")
    line:SetSize(width, height)
    line:SetPoint("CENTER", rouletteViewport, "CENTER", x, y)
    line:SetColorTexture(1, 0.34, 0.08, 0.95)
    scopeLines[#scopeLines + 1] = line
end
local scopeCenterX = (rouletteCenterSlot - (rouletteSlots + 1) / 2) * rouletteStride
local scopeEdge = 42
local scopeArm = 12
local scopeThickness = 2
for _, side in ipairs({ -1, 1 }) do
    for _, vertical in ipairs({ -1, 1 }) do
        addScopeLine(scopeArm, scopeThickness, scopeCenterX + side * (scopeEdge - scopeArm / 2), vertical * scopeEdge)
        addScopeLine(scopeThickness, scopeArm, scopeCenterX + side * scopeEdge, vertical * (scopeEdge - scopeArm / 2))
    end
end
addScopeLine(2, 14, scopeCenterX, 0)
addScopeLine(14, 2, scopeCenterX, 0)

local function displayAnimation(choice, isRouletteReward)
    lastAnimation = choice
    activeAnimation = choice
    if isRouletteReward then
        local rarity = rarityInfo[choice.rarity] or rarityInfo.Common
        local resultText = string.upper(choice.rarity or "Common") .. " • " .. choice.name
        resultText = resultText .. "\nCredit: " .. (choice.credit or "Unknown")
        if type(choice.description) == "string" and choice.description ~= "" then
            resultText = resultText .. "\n" .. choice.description
        end
        resultLabel:SetText(resultText)
        resultLabel:SetTextColor(rarity.color[1], rarity.color[2], rarity.color[3])
        resultLabel:Show()
    else
        resultLabel:Hide()
    end

    local maxWidth = CatDB.maxImageWidth
    local maxHeight = CatDB.maxImageHeight
    local scale = math.min(maxWidth / choice.width, maxHeight / choice.height, 1.6)
    local displayWidth = choice.width * scale
    local displayHeight = choice.height * scale
    image:SetSize(displayWidth, displayHeight)
    local resultHeight = 0
    if isRouletteReward then
        resultHeight = (type(choice.description) == "string" and choice.description ~= "") and 138 or 116
        resultLabel:SetWidth(math.max(190, displayWidth + 20))
    end
    window:SetSize(math.max(190, displayWidth + 36), displayHeight + (isRouletteReward and resultHeight or 68))
    currentFrame = 1
    frameElapsed = 0
    showFrame(currentFrame)
end

local function pickAnimation()
    local choice
    repeat
        choice = animations[math.random(#animations)]
    until #animations == 1 or choice ~= lastAnimation
    displayAnimation(choice)
end

local function updateRouletteReel()
    local firstVisible = rouletteStep + 1
    local offset = rouletteScroll * rouletteStride
    for i = 1, rouletteSlots do
        local sequenceIndex = firstVisible + i - 1
        local animation = rouletteSequence[sequenceIndex]
        local card = rouletteCards[i]
        if animation then
            card.frame:Show()
            if card.animation ~= animation then
                card.image:SetTexture(addonPath .. animation.name .. ".tga")
                setAtlasFrame(card.image, animation, 1)
                local rarity = rarityInfo[animation.rarity] or rarityInfo.Common
                card.background:SetColorTexture(rarity.color[1] * 0.24, rarity.color[2] * 0.24, rarity.color[3] * 0.24, 1)
                card.rarityText:SetText(string.upper(animation.rarity or "Common"))
                card.rarityText:SetTextColor(rarity.color[1], rarity.color[2], rarity.color[3])
                card.animation = animation
            end
        else
            card.frame:Hide()
        end
        local x = ((i - 1) - (rouletteSlots - 1) / 2) * rouletteStride - offset
        card.frame:ClearAllPoints()
        card.frame:SetPoint("CENTER", rouletteViewport, "CENTER", x, 0)
    end
end

local function startRoulette()
    if #animations == 0 then return end
    rouletteActive = true
    rouletteStep = 0
    rouletteScroll = 0
    rouletteSequence = {}
    local finalAnimation = pickRewardAnimation()
    local sequenceLength = rouletteSteps + rouletteCenterSlot + 2
    for i = 1, sequenceLength do
        rouletteSequence[i] = pickRewardAnimation()
    end
    rouletteSequence[rouletteSteps + rouletteCenterSlot] = finalAnimation
    if viewerTitle then viewerTitle:SetText("Cat Roulette") end
    resultLabel:Hide()
    image:Hide()
    rouletteViewport:Show()
    window:SetSize(rouletteSlots * rouletteStride + 48, 210)
    updateRouletteReel()
    window:Show()
end

local function applyWindowPosition()
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", CatDB.offsetX, CatDB.offsetY)
end

window:SetScript("OnUpdate", function(_, elapsed)
    if not rouletteActive and activeAnimation and activeAnimation.count > 1 then
        frameElapsed = frameElapsed + elapsed
        local frameDuration = math.max(0.06, CatDB.frameDuration / 1000)
        while frameElapsed >= frameDuration do
            frameElapsed = frameElapsed - frameDuration
            currentFrame = currentFrame % activeAnimation.count + 1
            showFrame(currentFrame)
        end
    end

    if rouletteActive then
        local progress = rouletteStep / rouletteSteps
        local stepDuration = 0.04 + progress * progress * progress * 0.48
        rouletteScroll = rouletteScroll + elapsed / stepDuration
        while rouletteScroll >= 1 and rouletteStep < rouletteSteps do
            rouletteScroll = rouletteScroll - 1
            rouletteStep = rouletteStep + 1
            progress = rouletteStep / rouletteSteps
            stepDuration = 0.04 + progress * progress * progress * 0.48
        end
        if rouletteStep >= rouletteSteps then
            rouletteActive = false
            local finalAnimation = rouletteSequence[rouletteStep + rouletteCenterSlot] or pickRewardAnimation()
            rouletteViewport:Hide()
            image:Show()
            if type(CatDB.rouletteSeen) ~= "table" then CatDB.rouletteSeen = {} end
            CatDB.rouletteSeen[finalAnimation.name] = (tonumber(CatDB.rouletteSeen[finalAnimation.name]) or 0) + 1
            loadedAnimation = nil
            displayAnimation(finalAnimation, true)
            if viewerTitle then viewerTitle:SetText("Cat Viewer") end
        else
            updateRouletteReel()
        end
    end
end)

function Cat_Toggle()
    if window:IsShown() then
        window:Hide()
        return
    end
    pickAnimation()
    window:Show()
end

window:Hide()
table.insert(UISpecialFrames, "CatWindow")

local settings = CreateFrame("Frame", "CatSettingsWindow", UIParent, "BasicFrameTemplateWithInset")
settings:SetSize(440, 490)
settings:SetPoint("CENTER")
settings:SetFrameStrata("DIALOG")
settings:SetClampedToScreen(true)
settings:SetMovable(true)
settings:EnableMouse(true)
settings:RegisterForDrag("LeftButton")
settings:SetScript("OnDragStart", settings.StartMoving)
settings:SetScript("OnDragStop", settings.StopMovingOrSizing)

setFrameTitle(settings, "Cat Viewer Settings", false)
local settingsClose = settings.CloseButton
if settingsClose then
    settingsClose:SetScript("OnClick", function() settings:Hide() end)
end

local function makeLabel(text, x, y, parent)
    local label = (parent or settings):CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", x, y)
    label:SetText(text)
    return label
end

local function makeEditBox(width, x, y, parent)
    local box = CreateFrame("EditBox", nil, parent or settings, "InputBoxTemplate")
    box:SetSize(width, 28)
    box:SetPoint("TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetTextInsets(6, 6, 0, 0)
    return box
end

makeLabel("Max cat width", 24, -58)
local widthInput = makeEditBox(72, 178, -52)
makeLabel("Max cat height", 230, -58)
local heightInput = makeEditBox(72, 344, -52)

makeLabel("Horizontal offset", 24, -100)
local xInput = makeEditBox(72, 178, -94)
makeLabel("Vertical offset", 230, -100)
local yInput = makeEditBox(72, 344, -94)

makeLabel("Animation frame time (ms; higher is slower)", 24, -142)
local speedInput = makeEditBox(72, 344, -136)

local killRouletteCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
killRouletteCheck:SetPoint("TOPLEFT", 24, -173)
killRouletteCheck:SetChecked(CatDB.killRoulette)
local killRouletteLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormal")
killRouletteLabel:SetPoint("LEFT", killRouletteCheck, "RIGHT", 2, 0)
killRouletteLabel:SetText("Solo kill roulette")
killRouletteCheck:SetScript("OnClick", function(self)
    CatDB.killRoulette = self:GetChecked() and true or false
end)

local impatientModeCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
impatientModeCheck:SetPoint("TOPLEFT", 24, -202)
impatientModeCheck:SetChecked(CatDB.impatientMode)
local impatientModeLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormal")
impatientModeLabel:SetPoint("LEFT", impatientModeCheck, "RIGHT", 2, 0)
impatientModeLabel:SetText("Impatient mode (Epic 20%, Legendary 20%)")
impatientModeCheck:SetScript("OnClick", function(self)
    CatDB.impatientMode = self:GetChecked() and true or false
end)

local testRoulette = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
testRoulette:SetSize(116, 26)
testRoulette:SetPoint("TOPLEFT", 300, -232)
testRoulette:SetText("Test roulette")
testRoulette:SetScript("OnClick", function()
    settings:Hide()
    startRoulette()
end)

local catBrowser = CreateFrame("Frame", "CatBrowserWindow", UIParent, "BasicFrameTemplateWithInset")
catBrowser:SetSize(340, 400)
catBrowser:SetPoint("CENTER")
catBrowser:SetFrameStrata("DIALOG")
catBrowser:SetClampedToScreen(true)
catBrowser:SetMovable(true)
catBrowser:EnableMouse(true)
catBrowser:RegisterForDrag("LeftButton")
catBrowser:SetScript("OnDragStart", catBrowser.StartMoving)
catBrowser:SetScript("OnDragStop", catBrowser.StopMovingOrSizing)
setFrameTitle(catBrowser, "Choose a Cat", false)
if catBrowser.CloseButton then
    catBrowser.CloseButton:SetScript("OnClick", function() catBrowser:Hide() end)
end
local browserHelp = catBrowser:CreateFontString(nil, "OVERLAY", "GameFontNormal")
browserHelp:SetPoint("TOPLEFT", 22, -36)
browserHelp:SetText("Click a cat to preview its animation")
local browserScroll = CreateFrame("ScrollFrame", nil, catBrowser, "UIPanelScrollFrameTemplate")
browserScroll:SetPoint("TOPLEFT", 20, -60)
browserScroll:SetPoint("BOTTOMRIGHT", -34, 18)
local browserContent = CreateFrame("Frame", nil, browserScroll)
browserContent:SetWidth(270)
browserScroll:SetScrollChild(browserContent)
local browserButtons = {}

local function refreshCatBrowser()
    table.sort(animations, function(a, b) return a.name:lower() < b.name:lower() end)
    browserContent:SetHeight(math.max(1, #animations * 28))
    for index, animation in ipairs(animations) do
        local chosenAnimation = animation
        local button = browserButtons[index]
        if not button then
            button = CreateFrame("Button", nil, browserContent, "UIPanelButtonTemplate")
            button:SetSize(260, 24)
            browserButtons[index] = button
        end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", 0, -((index - 1) * 28))
        button:SetText(chosenAnimation.name .. "  [" .. (chosenAnimation.rarity or "Common") .. "]")
        button:SetScript("OnClick", function()
            rouletteActive = false
            rouletteViewport:Hide()
            image:Show()
            if viewerTitle then viewerTitle:SetText("Cat Viewer") end
            displayAnimation(chosenAnimation)
            window:Show()
            catBrowser:Hide()
        end)
        button:Show()
    end
    for index = #animations + 1, #browserButtons do
        browserButtons[index]:Hide()
    end
    browserScroll:SetVerticalScroll(0)
end
catBrowser:Hide()
table.insert(UISpecialFrames, "CatBrowserWindow")

local catBrowserButton = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
catBrowserButton:SetSize(140, 26)
catBrowserButton:SetPoint("TOPLEFT", 150, -232)
catBrowserButton:SetText("Browse cats")
catBrowserButton:SetScript("OnClick", function()
    refreshCatBrowser()
    settings:Hide()
    catBrowser:Show()
end)

local saveSettings = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
saveSettings:SetSize(120, 26)
saveSettings:SetPoint("TOPLEFT", 24, -232)
saveSettings:SetText("Apply window")

local function refreshSettingsInputs()
    widthInput:SetText(tostring(CatDB.maxImageWidth))
    heightInput:SetText(tostring(CatDB.maxImageHeight))
    xInput:SetText(tostring(CatDB.offsetX))
    yInput:SetText(tostring(CatDB.offsetY))
    speedInput:SetText(tostring(CatDB.frameDuration))
end
refreshSettingsInputs()

saveSettings:SetScript("OnClick", function()
    local width = tonumber(widthInput:GetText())
    local height = tonumber(heightInput:GetText())
    local x = tonumber(xInput:GetText())
    local y = tonumber(yInput:GetText())
    local speed = tonumber(speedInput:GetText())
    if not width or not height or not x or not y or not speed then
        print("Cat: enter numbers for size, position, and frame time.")
        return
    end
    CatDB.maxImageWidth = math.max(120, math.min(900, math.floor(width)))
    CatDB.maxImageHeight = math.max(120, math.min(900, math.floor(height)))
    CatDB.offsetX = math.max(-2000, math.min(2000, math.floor(x)))
    CatDB.offsetY = math.max(-1200, math.min(1200, math.floor(y)))
    CatDB.frameDuration = math.max(60, math.min(1000, math.floor(speed)))
    applyWindowPosition()
    if activeAnimation then
        local maxWidth = CatDB.maxImageWidth
        local maxHeight = CatDB.maxImageHeight
        local scale = math.min(maxWidth / activeAnimation.width, maxHeight / activeAnimation.height, 1.6)
        local displayWidth = activeAnimation.width * scale
        local displayHeight = activeAnimation.height * scale
        image:SetSize(displayWidth, displayHeight)
        window:SetSize(math.max(190, displayWidth + 36), displayHeight + 68)
    end
    refreshSettingsInputs()
end)

local keyBindingLabel = makeLabel("Key binding", 24, -276)
local function clearCatBindings()
    local keys = { GetBindingKey("CAT_TOGGLE") }
    for _, key in ipairs(keys) do
        SetBinding(key)
    end
end

local function currentBindingText()
    local first, second = GetBindingKey("CAT_TOGGLE")
    if first and second then return first .. ", " .. second end
    return first or second or "Unbound"
end
keyBindingLabel:SetText("Key binding: " .. currentBindingText())

local captureBinding = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
captureBinding:SetSize(150, 26)
captureBinding:SetPoint("TOPLEFT", 24, -300)
captureBinding:SetText("Press to set key")
local captureInput = CreateFrame("EditBox", nil, settings, "InputBoxTemplate")
captureInput:SetSize(1, 1)
captureInput:SetPoint("BOTTOMRIGHT", settings, "BOTTOMRIGHT", -1, 1)
captureInput:SetAutoFocus(false)
captureInput:EnableKeyboard(false)
captureBinding:SetScript("OnClick", function()
    if InCombatLockdown and InCombatLockdown() then
        print("Cat: change key bindings out of combat.")
        return
    end
    captureBinding:SetText("Press a key (Esc cancels)")
    captureInput:EnableKeyboard(true)
    captureInput:SetFocus()
end)
captureInput:SetScript("OnKeyDown", function(self, key)
    if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
    if key == "ESCAPE" then
        self:EnableKeyboard(false)
        self:ClearFocus()
        captureBinding:SetText("Press to set key")
        return
    end
    if key == "BACKSPACE" or key == "DELETE" then
        clearCatBindings()
        SaveBindings(GetCurrentBindingSet())
        keyBindingLabel:SetText("Key binding: " .. currentBindingText())
        self:EnableKeyboard(false)
        self:ClearFocus()
        captureBinding:SetText("Press to set key")
        return
    end
    if key == "SHIFT" or key == "CTRL" or key == "ALT" then return end

    local modifiers = ""
    if IsControlKeyDown() then modifiers = modifiers .. "CTRL-" end
    if IsAltKeyDown() then modifiers = modifiers .. "ALT-" end
    if IsShiftKeyDown() then modifiers = modifiers .. "SHIFT-" end
    local binding = modifiers .. key
    local existingAction = GetBindingAction(binding)
    if existingAction and existingAction ~= "" and existingAction ~= "CAT_TOGGLE" then
        print("Cat: " .. binding .. " is already bound. Choose another key or clear its existing binding first.")
    else
        clearCatBindings()
        SetBinding(binding, "CAT_TOGGLE")
        SaveBindings(GetCurrentBindingSet())
        keyBindingLabel:SetText("Key binding: " .. currentBindingText())
    end
    self:EnableKeyboard(false)
    self:ClearFocus()
    captureBinding:SetText("Press to set key")
end)

local importHelp = makeLabel("Add a converted GIF", 24, -344)
importHelp:SetText("Convert the GIF into a TGA atlas first; see README.")
makeLabel("Name", 24, -376)
local nameInput = makeEditBox(100, 76, -370)
makeLabel("Frames", 190, -376)
local countInput = makeEditBox(52, 242, -370)
makeLabel("Width", 304, -376)
local gifWidthInput = makeEditBox(52, 354, -370)
makeLabel("Height", 24, -410)
local gifHeightInput = makeEditBox(52, 76, -404)

local addAnimation = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
addAnimation:SetSize(100, 26)
addAnimation:SetPoint("TOPLEFT", 144, -402)
addAnimation:SetText("Add GIF")

local removeAnimation = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
removeAnimation:SetSize(116, 26)
removeAnimation:SetPoint("TOPLEFT", 254, -402)
removeAnimation:SetText("Remove GIF")

local animationMessage = makeLabel("", 24, -444)
animationMessage:SetWidth(390)
animationMessage:SetJustifyH("LEFT")

local function validAnimationName(name)
    return name and name:match("^[%w_%-]+$") and not name:match("^%d+$")
end

addAnimation:SetScript("OnClick", function()
    local name = nameInput:GetText()
    local count = tonumber(countInput:GetText())
    local width = tonumber(gifWidthInput:GetText())
    local height = tonumber(gifHeightInput:GetText())
    if not validAnimationName(name) or not count or not width or not height then
        animationMessage:SetText("Enter a safe name plus frame count, width, and height.")
        return
    end
    if count < 1 or count > 50 or width < 1 or width > 256 or height < 1 or height > 256 then
        animationMessage:SetText("Frames: 1–50. Width and height: 1–256.")
        return
    end
    for _, existing in ipairs(animations) do
        if existing.name == name then
            animationMessage:SetText("That name is already in the cat list.")
            return
        end
    end
    CatDB.customAnimations[#CatDB.customAnimations + 1] = {
        name = name,
        count = math.floor(count),
        width = math.floor(width),
        height = math.floor(height),
    }
    rebuildAnimations()
    animationMessage:SetText("Added " .. name .. ". Its TGA atlas must be in CatFrames/.")
    nameInput:SetText("")
    countInput:SetText("")
    gifWidthInput:SetText("")
    gifHeightInput:SetText("")
end)

removeAnimation:SetScript("OnClick", function()
    local name = nameInput:GetText()
    for i, animation in ipairs(CatDB.customAnimations) do
        if animation.name == name then
            table.remove(CatDB.customAnimations, i)
            rebuildAnimations()
            animationMessage:SetText("Removed " .. name .. " from the cat list.")
            nameInput:SetText("")
            return
        end
    end
    animationMessage:SetText("Enter the name of a custom GIF to remove.")
end)

settings:Hide()
table.insert(UISpecialFrames, "CatSettingsWindow")

local function toggleSettings()
    if settings:IsShown() then
        settings:Hide()
    else
        refreshSettingsInputs()
        keyBindingLabel:SetText("Key binding: " .. currentBindingText())
        settings:Show()
    end
end

local minimapButton = CreateFrame("Button", "CatMinimapButton", Minimap)
minimapButton:SetSize(32, 32)
minimapButton:SetFrameStrata("MEDIUM")
minimapButton:SetMovable(true)
minimapButton:EnableMouse(true)
minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
minimapButton:RegisterForDrag("LeftButton")
minimapButton:SetClampedToScreen(true)

local icon = minimapButton:CreateTexture(nil, "ARTWORK")
icon:SetTexture(addonPath .. "minimap.tga")
icon:SetSize(20, 20)
icon:SetPoint("CENTER")

local iconBorder = minimapButton:CreateTexture(nil, "OVERLAY")
iconBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
iconBorder:SetSize(54, 54)
iconBorder:SetPoint("TOPLEFT")

local function updateMinimapButton()
    local angle = math.rad(CatDB.minimapAngle or 220)
    local radius = (Minimap:GetWidth() / 2) + 8
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end
updateMinimapButton()

minimapButton:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local cursorX, cursorY = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        cursorX, cursorY = cursorX / scale, cursorY / scale
        local mapX, mapY = Minimap:GetCenter()
        CatDB.minimapAngle = math.deg(math.atan2(cursorY - mapY, cursorX - mapX))
        updateMinimapButton()
    end)
end)
minimapButton:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
end)
minimapButton:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        Cat_Toggle()
    else
        toggleSettings()
    end
end)
minimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Cat")
    GameTooltip:AddLine("Left-click: settings", 1, 1, 1)
    GameTooltip:AddLine("Right-click: show a cat", 1, 1, 1)
    GameTooltip:Show()
end)
minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

local killEventFrame = CreateFrame("Frame")
killEventFrame:RegisterEvent("PARTY_KILL")
killEventFrame:SetScript("OnEvent", function()
    if not CatDB.killRoulette then return end
    if IsInGroup() or IsInRaid() then return end
    startRoulette()
end)

SLASH_CATWINDOW1 = "/catwindow"
SLASH_CATWINDOW2 = "/catshow"
SlashCmdList.CATWINDOW = Cat_Toggle

SLASH_CATSTATS1 = "/catstats"
SLASH_CATSTATS2 = "/catseen"
SlashCmdList["CATSTATS"] = function()
    local results = {}
    local seen = type(CatDB.rouletteSeen) == "table" and CatDB.rouletteSeen or {}
    for name, count in pairs(seen) do
        count = tonumber(count) or 0
        if count > 0 then
            results[#results + 1] = { name = name, count = count }
        end
    end
    table.sort(results, function(a, b)
        if a.count == b.count then return a.name < b.name end
        return a.count > b.count
    end)
    if #results == 0 then
        print("Cat: no roulette results yet. Use Test roulette to get started.")
        return
    end
    print("Cat roulette results (most landed):")
    for _, result in ipairs(results) do
        print(result.name .. "  " .. result.count)
    end
end
